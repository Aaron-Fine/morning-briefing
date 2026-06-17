"""Multi-provider LLM client for the Morning Digest pipeline.

Supports:
  - provider: "fireworks"  — OpenAI-compatible API via Fireworks AI
  - provider: "anthropic"  — Native Anthropic SDK (system prompt as top-level field)

Each stage passes a model_config dict:
  {
    "provider": "fireworks" | "anthropic",
    "model":    "<model id>",
    "max_tokens": int,
    "temperature": float,
  }
"""

import json
import logging
import os
import time
from pathlib import Path
from typing import NamedTuple

from morning_digest import progress

log = logging.getLogger(__name__)


class LLMUsage(NamedTuple):
    model: str
    provider: str
    tokens_in: int | None
    tokens_out: int | None
    tokens_cached: int | None = None   # cached portion of tokens_in (Fireworks prompt_tokens_details)


class LLMResult(NamedTuple):
    value: dict | str
    usage: LLMUsage


# Lazy imports so the package only needs to be installed if that provider is used
_openai_client_cache: dict = {}
_anthropic_client_cache: dict = {}


def _fireworks_client():
    if "client" not in _openai_client_cache:
        import openai

        _openai_client_cache["client"] = openai.OpenAI(
            api_key=os.environ["FIREWORKS_API_KEY"],
            base_url="https://api.fireworks.ai/inference/v1",
            timeout=120.0,  # 2-minute total timeout per request
        )
    return _openai_client_cache["client"]


def _anthropic_client():
    if "client" not in _anthropic_client_cache:
        import anthropic

        _anthropic_client_cache["client"] = anthropic.Anthropic(
            api_key=os.environ["ANTHROPIC_API_KEY"],
            timeout=120.0,  # 2-minute total timeout per request
        )
    return _anthropic_client_cache["client"]


def _capture_prompt(
    capture_dir: str,
    stage: str,
    system_prompt: str,
    user_content: str,
    sublabel: str = "",
) -> None:
    d = Path(capture_dir)
    d.mkdir(parents=True, exist_ok=True)
    # Files are keyed by stage plus sublabel (the desk name in analyze_domain) so
    # parallel desk completion order cannot shuffle filenames between runs; the
    # sequence then numbers calls within that key (a desk's research second pass
    # is its __02). Exclusive create ("x") makes the read+write atomic: desks run
    # concurrently in analyze_domain's ThreadPoolExecutor under the same key, so
    # two callers can compute the same n; on collision we retry with the next
    # number instead of silently overwriting.
    key = f"{stage}__{sublabel}" if sublabel else stage
    content = f"=== SYSTEM ===\n{system_prompt}\n\n=== USER ===\n{user_content}\n"
    n = len(list(d.glob(f"{key}__*.txt"))) + 1
    while True:
        try:
            with open(d / f"{key}__{n:02d}.txt", "x", encoding="utf-8") as f:
                f.write(content)
            return
        except FileExistsError:
            n += 1


def call_llm(
    system_prompt: str,
    user_content: str,
    model_config: dict,
    max_retries: int = 2,
    json_mode: bool = True,
    stream: bool = True,
) -> "LLMResult":
    """Call an LLM and return parsed response with usage metadata.

    Args:
        system_prompt: The system/instruction prompt.
        user_content:  The user turn content.
        model_config:  Dict with provider, model, max_tokens, temperature.
        max_retries:   Number of retry attempts on transient errors.
        json_mode:     If True, request JSON output and parse it; otherwise return raw text.
        stream:        If True, use streaming (better for long responses).

    Returns:
        LLMResult(value, usage) — value is parsed dict if json_mode=True, raw string otherwise;
        usage is an LLMUsage NamedTuple with token counts.

    Raises:
        On non-retryable API errors or after all retries exhausted.
    """
    provider = model_config.get("provider", "fireworks")

    # Observability context rides in a single namespaced, read-only key set by the
    # runner. It is never popped or splatted into a provider call, so it cannot leak
    # into the SDK. (Not three scattered keys, not contextvars — see spec Component 5.)
    obs = model_config.get("_obs") or {}
    stage = obs.get("stage", "llm")
    sublabel = obs.get("sublabel")
    model = model_config.get("model", "?")
    label = f"{stage}:{sublabel} {model}" if sublabel else f"{stage} {model}"
    with progress.track(label):
        capture_dir = obs.get("capture_dir")
        if capture_dir:
            # Prompt capture is a dev/baseline tool and must be best-effort:
            # a disk-full / permission OSError should never fail a real run.
            try:
                _capture_prompt(
                    capture_dir, stage, system_prompt, user_content,
                    sublabel=str(sublabel or ""),
                )
            except OSError as exc:
                log.warning("prompt capture failed for stage %s: %s", stage, exc)
        if provider == "anthropic":
            return _call_anthropic(
                system_prompt, user_content, model_config, max_retries, json_mode, stream
            )
        return _call_fireworks(
            system_prompt, user_content, model_config, max_retries, json_mode, stream
        )


def _call_fireworks(
    system_prompt: str,
    user_content: str,
    model_config: dict,
    max_retries: int,
    json_mode: bool,
    stream: bool,
) -> "LLMResult":
    import openai

    client = _fireworks_client()
    model = model_config.get("model")
    if not model:
        raise ValueError("Fireworks model_config must include model")
    max_tokens = model_config.get("max_tokens", 12000)
    temperature = model_config.get("temperature", 0.4)

    # Fireworks requires stream=True for max_tokens > 4096 on most models
    if max_tokens > 4096:
        stream = True

    create_kwargs = dict(
        model=model,
        max_tokens=max_tokens,
        temperature=temperature,
        messages=[
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_content},
        ],
    )
    if json_mode:
        create_kwargs["response_format"] = {"type": "json_object"}

    retryable = (
        openai.APIStatusError,
        openai.APIConnectionError,
        openai.APITimeoutError,
    )
    raw, tokens_in, tokens_out, tokens_cached = _retry_loop(
        lambda: _fireworks_call(client, create_kwargs, stream),
        max_retries,
        retryable,
        model,
    )
    return LLMResult(
        _parse_response(raw, json_mode, model),
        LLMUsage(model, "fireworks", tokens_in, tokens_out, tokens_cached),
    )


def _usage_tuple(usage):
    """Extract (tokens_in, tokens_out, tokens_cached) from a Fireworks usage object.

    Verified live 2026-05-30: usage.prompt_tokens / completion_tokens, and
    usage.prompt_tokens_details.cached_tokens (cached_tokens=0 when none).
    """
    if not usage:
        return None, None, None
    details = getattr(usage, "prompt_tokens_details", None)
    cached = getattr(details, "cached_tokens", None) if details else None
    return (
        getattr(usage, "prompt_tokens", None),
        getattr(usage, "completion_tokens", None),
        cached,
    )


def _fireworks_call(client, create_kwargs: dict, stream: bool):
    if stream:
        kwargs = {**create_kwargs, "stream": True, "stream_options": {"include_usage": True}}
        content_chunks: list[str] = []
        saw_reasoning_content = False
        empty_count = 0
        tokens_in = tokens_out = tokens_cached = None
        with client.chat.completions.create(**kwargs) as resp:
            for chunk in resp:
                # usage arrives on a FINAL chunk with choices == []; intermediate
                # chunks carry usage == null. Read BEFORE the empty-choices guard.
                if getattr(chunk, "usage", None):
                    tokens_in, tokens_out, tokens_cached = _usage_tuple(chunk.usage)
                if not chunk.choices:
                    empty_count += 1
                    if empty_count > 500:
                        log.warning("Fireworks stream: >500 empty chunks, breaking")
                        break
                    continue
                empty_count = 0
                delta = chunk.choices[0].delta
                if getattr(delta, "content", None):
                    content_chunks.append(delta.content)
                elif getattr(delta, "reasoning_content", None):
                    # Fireworks exposes internal thinking in reasoning_content.
                    # This must never be surfaced as the user-visible answer.
                    saw_reasoning_content = True
        text = "".join(content_chunks).strip()
        if not text and saw_reasoning_content:
            log.warning(
                "Fireworks stream: reasoning_content received without assistant content; "
                "ignoring reasoning trace"
            )
        return text, tokens_in, tokens_out, tokens_cached
    else:
        kwargs = {**create_kwargs, "stream": False}
        resp = client.chat.completions.create(**kwargs)
        text = (resp.choices[0].message.content or "").strip()
        tokens_in, tokens_out, tokens_cached = _usage_tuple(getattr(resp, "usage", None))
        return text, tokens_in, tokens_out, tokens_cached


def _call_anthropic(
    system_prompt: str,
    user_content: str,
    model_config: dict,
    max_retries: int,
    json_mode: bool,
    stream: bool = True,
) -> "LLMResult":
    import anthropic

    client = _anthropic_client()
    model = model_config.get("model")
    if not model:
        raise ValueError("Anthropic model_config must include model")
    max_tokens = model_config.get("max_tokens", 8192)
    temperature = model_config.get("temperature", 0.3)

    # Opus 4.7 removed sampling parameters (temperature, top_p, top_k)
    _no_sampling = model.startswith("claude-opus-4-7")

    create_kwargs = dict(
        model=model,
        max_tokens=max_tokens,
        system=system_prompt,
        messages=[{"role": "user", "content": user_content}],
    )
    if not _no_sampling:
        create_kwargs["temperature"] = temperature

    def _do_call():
        if stream:
            with client.messages.stream(**create_kwargs) as s:
                text = s.get_final_text().strip()
                msg = s.get_final_message()
                u = getattr(msg, "usage", None)
                return text, getattr(u, "input_tokens", None), getattr(u, "output_tokens", None)
        else:
            resp = client.messages.create(**create_kwargs)
            u = getattr(resp, "usage", None)
            return resp.content[0].text.strip(), getattr(u, "input_tokens", None), getattr(u, "output_tokens", None)

    retryable = (
        anthropic.APIStatusError,
        anthropic.APIConnectionError,
        anthropic.APITimeoutError,
    )
    raw, tokens_in, tokens_out = _retry_loop(
        _do_call,
        max_retries,
        retryable,
        model,
    )
    return LLMResult(
        _parse_response(raw, json_mode, model),
        LLMUsage(model=model, provider="anthropic", tokens_in=tokens_in, tokens_out=tokens_out),
    )


def _retry_loop(fn, max_retries: int, retryable_errors: tuple, model: str):
    for attempt in range(max_retries + 1):
        try:
            return fn()
        except retryable_errors as e:
            log.warning(f"LLM error (attempt {attempt + 1}): {e}")
            # Don't retry on 4xx client errors (bad request, auth, etc.)
            status = getattr(e, "status_code", None)
            if status and 400 <= status < 500:
                raise
            if attempt == max_retries:
                raise
            wait = 2 ** (attempt + 1) * 5  # 10s, 20s
            log.info(
                f"Retrying in {wait}s (attempt {attempt + 2}/{max_retries + 1})..."
            )
            time.sleep(wait)
    # Unreachable: loop always returns or raises. Safety sentinel for type checkers.
    raise RuntimeError("Retry loop exhausted without returning")


def _parse_response(raw: str, json_mode: bool, model: str) -> dict | str:
    if not json_mode:
        return raw

    # Strip markdown fences if model returned them despite json_mode
    text = raw
    if text.startswith("```"):
        lines = text.split("\n")
        text = "\n".join(lines[1:-1] if lines[-1].strip() == "```" else lines[1:])

    try:
        return json.loads(text)
    except json.JSONDecodeError as e:
        log.error(f"Failed to parse LLM response as JSON: {e}")
        log.error(f"Raw response (first 500 chars): {raw[:500]}")
        raise
