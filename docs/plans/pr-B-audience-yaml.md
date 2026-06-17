# PR-B: audience.yaml as Single Source of Truth — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `config/audience.yaml` the single edit point for personalization — interests/priority tags, voice, source-attitude data, owner, and location — by loading it into the merged config and threading its values into the prompts and stages that currently hardcode them.

**Architecture:** `audience.yaml` joins `CONFIG_PARTS` so its top-level keys deep-merge into the one config dict every stage already receives; a post-merge derivation builds the priority-tag keys (`cross_domain.at_a_glance.primary_tags`, `anomaly.primary_tags`, …) from `interests`, replacing the duplicated lists in `pipeline.yaml` and the in-code defaults. Prompt personalization becomes `${var}` template variables supplied at render time from config. **The mechanical rule of this PR: rendered prompts must be byte-identical to the committed baseline** — `audience.yaml` is populated with *today's exact hardcoded text*, and any editorial improvement to that text is a separate, conscious diff after this PR.

**Tech Stack:** Python 3.12, pytest, ruff, `string.Template` (strict substitution via `utils/prompts.load_prompt`). No new dependencies.

**Verification spine:** `scripts/capture_prompt_baseline.sh` + `scripts/diff_prompt_baseline.py` against the pinned fixture (`output/artifacts/baseline-fixture/`, committed). The committed baseline in `output/prompt_baseline/` covers 8 desk prompts, the seam scan prompt, and the cross_domain plan prompt. Tasks that thread prompts end with a capture+diff; the final task is a full capture that must PASS.

**Reference:** Epic `docs/plans/2026-05-24-Graph-Epic.md` (PR-B section + personalization inventory; note the inventory shrank 2026-06-09 — `cross_domain_system.md`, `perspective_system.md`, `chat_briefer_prompt.md`, `briefing_packet.py` are deleted). Baseline procedure: `docs/prompt-baseline-README.md`.

---

## Environment & conventions

- **Branch:** `pr-B-audience-yaml`, cut from main. Worktree optional; if used, note that `docker compose` mounts only `config/`, `output/`, `tests/`, `cookies/` — **code changes require `docker compose build` before container test runs.**
- **All test/ruff commands run in Docker:**
  ```bash
  docker compose build
  docker compose run --rm --no-deps morning-digest python -m pytest tests/ -q
  docker compose run --rm --no-deps morning-digest ruff check .
  ```
- **Capture runs make real Fireworks calls** (need `FIREWORKS_API_KEY` in `.env`). Each full capture is three pipeline segments (~10 min, a few dollars).
- **Commit cadence:** one commit per task, conventional commits.
- **`$` is live in any prompt rendered with variables.** `load_prompt(name, variables)` uses strict `Template.substitute` — an unknown `$token` raises, a literal `$` must be `$$`. Every task that adds variables to a previously-raw prompt includes a stray-`$` check step.

---

## File map

| File | Change |
|------|--------|
| `morning_digest/config.py` | Add `audience.yaml` to `CONFIG_PARTS`; add `_derive_editorial_keys` post-merge step. |
| `config/audience.yaml` | Rewrite: encode today's actual values (interests with tags/desks ordered war→ai→defense, tertiary list, headline keywords, owner, work_context, analytical_rules verbatim, spiritual_audience, location block). Draft voice posture survives as a commented "candidate revision". |
| `config/sources.yaml` | Delete `location:` block (moves to audience.yaml). |
| `config/pipeline.yaml` | Delete `cross_domain.at_a_glance.primary_tags`/`primary_domain_tags` and `anomaly.primary_tags`/`tertiary_tags`/`primary_domains`/`primary_headline_keywords` (now derived). |
| `cross_domain/parse.py` | Delete `_DEFAULT_PRIMARY_GLANCE_TAGS`/`_DEFAULT_PRIMARY_DOMAIN_TAGS`; readers require config. |
| `stages/anomaly.py` | Delete `_DEFAULT_PRIMARY_TAGS`/`_DEFAULT_TERTIARY_TAGS`/`_DEFAULT_PRIMARY_DOMAINS`/`_DEFAULT_PRIMARY_HEADLINE_KEYWORDS` and module-level `_PRIMARY_TAGS`/`_TERTIARY_TAGS`; readers require config. |
| `prompts/cross_domain_plan.md`, `prompts/cross_domain_execute.md` | `Aaron` → `${owner}`; plan line 24 interest summary → `${primary_interest_summary}`. |
| `cross_domain/prompt.py` | Supply `owner`/`primary_interest_summary` vars; take `config` through `plan_prompt`/`execute_prompt`. |
| `prompts/seam_annotations.md` | `Aaron` → `${owner}`; escape stray `$`. |
| `stages/seams.py` | Render annotation prompt at runtime with `owner` var (drop import-time `_ANNOTATION_PROMPT`). |
| `prompts/analyze_domain_system.md` | `Aaron` → `${owner}`. |
| `stages/analyze_domain.py` | Pass `owner`; `_SHARED_RULES` analytical-voice block and the desk work-context line come from config. |
| `prompts/prepare_spiritual_weekly.md`, `prompts/generate_spiritual_weekly_guide.md` | `Aaron` → `${owner}`; audience line → `${spiritual_audience}`. |
| `stages/prepare_spiritual_weekly.py` | Render both prompts at runtime with vars. |
| `tests/` | New `tests/test_audience_config.py`; update `tests/test_stages.py` (anomaly constant imports), `tests/test_anomaly*`/`tests/test_cross_domain.py` default-dependent tests, `tests/test_config.py`. |
| `docs/prompt-baseline-README.md`, `TODO.md` | Verification record; check off PR-B. |

---

## Task 1: Load audience.yaml into merged config

**Files:**
- Modify: `morning_digest/config.py`
- Test: `tests/test_audience_config.py` (new)

- [ ] **Step 1: Write the failing test**

```python
# tests/test_audience_config.py
"""audience.yaml loading + editorial-key derivation (PR-B)."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from morning_digest.config import load_config


def test_audience_yaml_is_merged_into_config():
    config = load_config()
    assert "interests" in config, "audience.yaml not merged"
    assert config["voice"]["analytical_rules"].startswith("ANALYTICAL VOICE")
    assert config["owner"] == "Aaron"
    # location moved here from sources.yaml (Task 3) — merged view unchanged
    assert config["location"]["city"] == "Logan"


def test_editorial_keys_derived_from_interests():
    config = load_config()
    glance = config["cross_domain"]["at_a_glance"]
    assert glance["primary_tags"] == ["war", "ai", "defense"]
    assert glance["primary_domain_tags"] == {
        "geopolitics_events": "war",
        "ai_tech": "ai",
        "defense_space": "defense",
    }
    anomaly = config["anomaly"]
    assert anomaly["primary_tags"] == ["war", "ai", "defense"]
    assert anomaly["tertiary_tags"] == ["local", "science", "tech"]
    assert anomaly["primary_domains"] == ["geopolitics_events", "ai_tech", "defense_space"]
    assert "war" in anomaly["primary_headline_keywords"]


def test_explicit_config_beats_derivation():
    # if pipeline.yaml ever sets primary_tags explicitly, derivation must not clobber it
    from morning_digest.config import _derive_editorial_keys
    merged = {
        "interests": {"primary": [{"tag": "war", "desk": "geopolitics_events"}]},
        "cross_domain": {"at_a_glance": {"primary_tags": ["econ"]}},
    }
    out = _derive_editorial_keys(merged)
    assert out["cross_domain"]["at_a_glance"]["primary_tags"] == ["econ"]
```

- [ ] **Step 2: Run to verify it fails** — `docker compose run --rm --no-deps morning-digest python -m pytest tests/test_audience_config.py -q` → FAIL (`interests` not in config). (Rebuild not needed yet for the test file itself; needed after Step 3.)

- [ ] **Step 3: Implement in `morning_digest/config.py`**

```python
CONFIG_PARTS = ("pipeline.yaml", "sources.yaml", "delivery.yaml", "audience.yaml")


def _derive_editorial_keys(merged: dict) -> dict:
    """Derive priority-tag config from audience interests (PR-B).

    interests.primary entries that carry BOTH a desk and a tag define the
    editorial priority set; interests.tertiary entries define tertiary tags;
    interests.headline_keywords passes through. Explicit values already in
    config win — derivation only fills gaps.
    """
    interests = merged.get("interests") or {}
    primary = [e for e in interests.get("primary", []) or [] if isinstance(e, dict)]
    desked = [e for e in primary if e.get("desk") and e.get("tag")]
    tags = [str(e["tag"]) for e in desked]
    domain_tags = {str(e["desk"]): str(e["tag"]) for e in desked}
    tertiary = [
        str(e["tag"]) for e in interests.get("tertiary", []) or []
        if isinstance(e, dict) and e.get("tag")
    ]
    keywords = [str(k) for k in interests.get("headline_keywords", []) or []]

    if not desked:
        return merged

    glance = merged.setdefault("cross_domain", {}).setdefault("at_a_glance", {})
    glance.setdefault("primary_tags", tags)
    glance.setdefault("primary_domain_tags", domain_tags)

    anomaly = merged.setdefault("anomaly", {})
    anomaly.setdefault("primary_tags", tags)
    anomaly.setdefault("tertiary_tags", tertiary)
    anomaly.setdefault("primary_domains", list(domain_tags))
    anomaly.setdefault("primary_headline_keywords", keywords)
    return merged
```

and at the end of `load_config`, just before `return merged`:

```python
    merged = _derive_editorial_keys(merged)
```

- [ ] **Step 4: Tests still fail** (audience.yaml content not yet rewritten — Task 2 supplies it). Run only the explicit-beats-derivation test to confirm the function works: `pytest tests/test_audience_config.py::test_explicit_config_beats_derivation -q` → PASS.

- [ ] **Step 5: Commit** — `git add morning_digest/config.py tests/test_audience_config.py && git commit -m "feat(config): merge audience.yaml; derive priority-tag keys from interests (PR-B)"`

---

## Task 2: Rewrite config/audience.yaml with today's actual values

**Files:**
- Modify: `config/audience.yaml`

- [ ] **Step 1: Rewrite the file.** Rules: every value that threads into a prompt must be the **verbatim current text** (byte-identity); ordering of primary interests is war → ai → defense to reproduce today's `primary_tags` list order; the draft's aspirational voice posture is preserved as data (`voice.posture`) and as a commented candidate where it conflicts. Concretely:

  - `owner: Aaron`
  - `interests.primary`: reorder to geopolitics(war) → ai_tech(ai) → defense_space(defense), keeping descriptions; the `local` entry (no `desk:`) stays but moves after the desked three; keep `secondary` and `recurring_concerns` as-is.
  - `interests.tertiary`: new — `[{tag: local}, {tag: science}, {tag: tech}]` (today's `anomaly.tertiary_tags`).
  - `interests.headline_keywords`: move the full `anomaly.primary_headline_keywords` list from `config/pipeline.yaml` **verbatim** (it begins `- war`; copy every entry).
  - `interests.work_context`: move the literal desk work-context string from `stages/analyze_domain.py` (the lines beginning `- Flag stories relevant to Aaron's work context: UARC/FFRDC news, DoD` through `…Utah defense industry (Hill AFB, Northrop …)` — cut the exact string, including its trailing `\n`).
  - `voice.analytical_rules`: the **verbatim** `ANALYTICAL VOICE:` block from `stages/analyze_domain.py::_SHARED_RULES` (from `ANALYTICAL VOICE:` up to but not including `SOURCE DEPTH DISCIPLINE:`), as a YAML literal block (`|`). Trailing newlines matter — match the original exactly.
  - `editorial.primary_interest_summary`: `"defense/space technology, AI and national security, geopolitical shifts affecting US posture"` (verbatim from `prompts/cross_domain_plan.md` line 24).
  - `spiritual.audience`: the **verbatim** Audience sentence from `prompts/generate_spiritual_weekly_guide.md:53` (the text after `Audience: `).
  - `location:`: the full block from `config/sources.yaml` (city/state/region/latitude/longitude) — verbatim move.
  - Keep `source_attitudes` as-is. **It is data-only in this PR** (numeric weights and consensus_handling have no consumer until PR-C/PR-I); add a comment saying so.

- [ ] **Step 2: Run the Task 1 tests** — `pytest tests/test_audience_config.py -q` → the two derivation tests PASS; the location assertion still FAILS (sources.yaml also defines `location`, but values are identical so it actually passes — confirm). Expected: 3 passed.

- [ ] **Step 3: Commit** — `git add config/audience.yaml && git commit -m "feat(config): populate audience.yaml with today's hardcoded personalization values (PR-B)"`

---

## Task 3: Move location out of sources.yaml

**Files:**
- Modify: `config/sources.yaml` (delete `location:` block, lines 1–6)
- Test: `tests/test_audience_config.py` (assertion already exists), `tests/test_config.py`

- [ ] **Step 1: Delete the `location:` block from `config/sources.yaml`.**
- [ ] **Step 2: Verify nothing else read it from sources.yaml specifically** — `grep -rn '"location"' --include='*.py' stages/ sources/ morning_digest/ utils/ | grep -v __pycache__`; all consumers go through the merged `config["location"]`, which audience.yaml now supplies. Expected: no consumer references `sources.yaml` by name for location.
- [ ] **Step 3: Run** `pytest tests/test_audience_config.py tests/test_config.py tests/test_weather*.py tests/test_prepare_local.py -q` (weather + local are the location consumers) → PASS.
- [ ] **Step 4: Commit** — `git add config/sources.yaml && git commit -m "refactor(config): location lives in audience.yaml only (PR-B)"`

---

## Task 4: Delete duplicated priority-tag config and in-code defaults

**Files:**
- Modify: `config/pipeline.yaml` (delete `cross_domain.at_a_glance.primary_tags`, `primary_domain_tags`, and `anomaly.primary_tags`/`tertiary_tags`/`primary_domains`/`primary_headline_keywords`)
- Modify: `cross_domain/parse.py:14-21` (delete `_DEFAULT_PRIMARY_GLANCE_TAGS`/`_DEFAULT_PRIMARY_DOMAIN_TAGS`; `_primary_glance_tags`/`_primary_domain_tags` readers fall back to `()` / `{}`)
- Modify: `stages/anomaly.py:26-50` (delete the four `_DEFAULT_*` constants and module-level `_PRIMARY_TAGS`/`_TERTIARY_TAGS`; `_cfg_set` callers fall back to `set()`)
- Test: `tests/test_stages.py` (imports `_PRIMARY_TAGS`/`_TERTIARY_TAGS` — rewire to pass explicit config), `tests/test_cross_domain.py`, `tests/test_anomaly*` if present

- [ ] **Step 1: Write the failing test** (in `tests/test_audience_config.py`):

```python
def test_no_in_code_priority_tag_defaults_remain():
    import cross_domain.parse as parse
    import stages.anomaly as anomaly
    for name in ("_DEFAULT_PRIMARY_GLANCE_TAGS", "_DEFAULT_PRIMARY_DOMAIN_TAGS"):
        assert not hasattr(parse, name), f"{name} still hardcoded in parse.py"
    for name in ("_DEFAULT_PRIMARY_TAGS", "_DEFAULT_TERTIARY_TAGS",
                 "_DEFAULT_PRIMARY_DOMAINS", "_DEFAULT_PRIMARY_HEADLINE_KEYWORDS"):
        assert not hasattr(anomaly, name), f"{name} still hardcoded in anomaly.py"
```

- [ ] **Step 2: Run to verify it fails** → FAIL (constants exist).
- [ ] **Step 3: Delete the constants; empty fallbacks.** In `cross_domain/parse.py` change `_glance_cfg(config).get("primary_tags", _DEFAULT_PRIMARY_GLANCE_TAGS)` → `.get("primary_tags", ())` and the domain-tags reader → `.get("primary_domain_tags", {})`. In `stages/anomaly.py` change each `_cfg_set(config, "primary_tags", _DEFAULT_PRIMARY_TAGS)`-style call to default `set()`, and delete `_PRIMARY_TAGS = …`/`_TERTIARY_TAGS = …`. Fix `tests/test_stages.py` imports: replace `_PRIMARY_TAGS`/`_TERTIARY_TAGS` usage with explicit config dicts passed to the checks (e.g. `config={"anomaly": {"primary_tags": ["war", "ai", "defense"]}}`).
- [ ] **Step 4: Delete the duplicated lists from `config/pipeline.yaml`** (the derivation now supplies them; `test_editorial_keys_derived_from_interests` is the guard that values are unchanged).
- [ ] **Step 5: Full suite** — `docker compose build && docker compose run --rm --no-deps morning-digest python -m pytest tests/ -q` → PASS. Fix any test that depended on the in-code defaults by passing explicit config (do not re-add defaults).
- [ ] **Step 6: Commit** — `git add -u && git commit -m "refactor: priority tags derive from audience interests; delete in-code defaults and pipeline.yaml duplicates (PR-B)"`

---

## Task 5: Thread cross_domain prompts (owner + interest summary)

**Files:**
- Modify: `prompts/cross_domain_plan.md` (line 1 `Aaron` → `${owner}`; line 24 → `  3. stories aligned with ${owner}'s primary interests: ${primary_interest_summary}`)
- Modify: `prompts/cross_domain_execute.md` (line 1 `Aaron` → `${owner}`)
- Modify: `cross_domain/prompt.py` (`plan_prompt`/`execute_prompt` gain a `config` parameter; add `"owner"` and `"primary_interest_summary"` to the variables dicts; delete the unused import-time `_PLAN_PROMPT`/`_EXECUTE_PROMPT` constants if nothing references them — verify with grep)
- Modify: `cross_domain/stage.py` (pass `config` into the two prompt builders)
- Test: `tests/test_cross_domain_two_turn.py`

- [ ] **Step 1: Check for stray `$`** — `grep -n '[$]' prompts/cross_domain_plan.md prompts/cross_domain_execute.md`. These prompts already render with variables, so any existing `$` is already a template var; expected: only `${…}` tokens.
- [ ] **Step 2: Write the failing test**

```python
# tests/test_cross_domain_two_turn.py
def test_prompts_thread_owner_and_interests_from_config():
    from cross_domain.prompt import plan_prompt, execute_prompt
    config = {
        "owner": "Aaron",
        "editorial": {"primary_interest_summary": "defense/space technology, AI and national security, geopolitical shifts affecting US posture"},
    }
    plan = plan_prompt(deep_dive_count=2, worth_reading_count=3, connection_count=3, config=config)
    assert "Aaron's Morning Digest" in plan
    assert "Aaron's primary interests: defense/space technology" in plan
    execute = execute_prompt(deep_dive_count=2, worth_reading_count=3, config=config)
    assert "Aaron's Morning Digest" in execute
```

- [ ] **Step 3: Run to verify it fails** → TypeError (no `config` kwarg).
- [ ] **Step 4: Implement.** In `cross_domain/prompt.py`:

```python
def _audience_vars(config: dict) -> dict:
    return {
        "owner": str((config or {}).get("owner", "the reader")),
        "primary_interest_summary": str(
            ((config or {}).get("editorial") or {}).get("primary_interest_summary", "")
        ),
    }


def plan_prompt(deep_dive_count: int, worth_reading_count: int, connection_count: int, config: dict | None = None) -> str:
    return load_prompt(
        "cross_domain_plan.md",
        {
            "deep_dive_count": deep_dive_count,
            "worth_reading_count": worth_reading_count,
            "connection_count": connection_count,
            **_audience_vars(config or {}),
        },
    )
```

(mirror for `execute_prompt`; update `cross_domain/stage.py` call sites to pass `config`). Edit the two `.md` lines as listed in Files.
- [ ] **Step 5: Run** `pytest tests/test_cross_domain_two_turn.py tests/test_cross_domain.py -q` → PASS.
- [ ] **Step 6: Byte-identity spot check** — `bash scripts/capture_prompt_baseline.sh output/prompt_capture_check && python3 scripts/diff_prompt_baseline.py output/prompt_capture_check` → `OK cross_domain` (the seams/desk rows still OK — nothing else changed).
- [ ] **Step 7: Commit** — `git add -u && git commit -m "feat(cross_domain): thread owner + interest summary from audience.yaml (PR-B)"`

---

## Task 6: Thread seam_annotations prompt (owner; runtime render)

**Files:**
- Modify: `prompts/seam_annotations.md` (line 1 `Aaron` → `${owner}`)
- Modify: `stages/seams.py` (replace import-time `_ANNOTATION_PROMPT = load_prompt("seam_annotations.md")` with a runtime `_annotation_prompt(config)` that passes `{"owner": …}`; update its single use)
- Test: `tests/test_seams.py`

- [ ] **Step 1: Stray-`$` check** — `grep -n '[$]' prompts/seam_annotations.md`. This file currently renders RAW (no variables). Every literal `$` found must become `$$` in the same edit that introduces `${owner}`. Expected from current content: none, but verify.
- [ ] **Step 2: Write the failing test**

```python
# tests/test_seams.py
def test_annotation_prompt_threads_owner():
    from stages.seams import _annotation_prompt
    text = _annotation_prompt({"owner": "Aaron"})
    assert "adversarial review on Aaron's Morning Digest" in text
```

- [ ] **Step 3: Run to verify it fails** → ImportError (`_annotation_prompt` undefined).
- [ ] **Step 4: Implement**

```python
def _annotation_prompt(config: dict) -> str:
    return load_prompt(
        "seam_annotations.md",
        {"owner": str((config or {}).get("owner", "the reader"))},
    )
```

Replace the module constant's use inside `run()` with `_annotation_prompt(config)`; delete the constant. Edit the `.md` line 1.
- [ ] **Step 5: Run** `pytest tests/test_seams.py -q` → PASS.
- [ ] **Step 6: Commit** — `git add -u && git commit -m "feat(seams): thread owner into annotation prompt from audience.yaml (PR-B)"`

---

## Task 7: Thread analyze_domain (owner, voice rules, work context)

**Files:**
- Modify: `prompts/analyze_domain_system.md` (line 1 → `You are a ${label} analyst for ${owner}'s Morning Digest.`)
- Modify: `stages/analyze_domain.py`:
  - the `load_prompt("analyze_domain_system.md", {...})` variables dict (around line 637) gains `"owner"`,
  - `_SHARED_RULES` loses its `ANALYTICAL VOICE:` block; a new `_shared_rules(config)` returns `config["voice"]["analytical_rules"] + _SHARED_RULES_STATIC` so the rendered text is byte-identical,
  - the **defense_space** desk's work-context line (the `- Flag stories relevant to Aaron's work context: …` bullet under its `ANALYTICAL PRIORITIES:`) is replaced by a `{work_context}` placeholder filled from `config["interests"]["work_context"]` at prompt-build time.
- Test: `tests/test_analyze_domain.py`

- [ ] **Step 1: Write the failing test**

```python
# tests/test_analyze_domain.py
def test_shared_rules_compose_voice_from_config():
    from stages.analyze_domain import _shared_rules
    config = {"voice": {"analytical_rules": "ANALYTICAL VOICE:\n- Test rule.\n"}}
    rules = _shared_rules(config)
    assert rules.startswith("\nANALYTICAL VOICE:\n- Test rule.")
    assert "SOURCE DEPTH DISCIPLINE:" in rules  # static remainder intact
```

- [ ] **Step 2: Run to verify it fails** → ImportError.
- [ ] **Step 3: Implement.** Cut the voice block out of `_SHARED_RULES` (rename remainder `_SHARED_RULES_STATIC`, beginning at `SOURCE DEPTH DISCIPLINE:`); add:

```python
def _shared_rules(config: dict) -> str:
    voice = str(((config or {}).get("voice") or {}).get("analytical_rules", ""))
    return "\n" + voice + "\n" + _SHARED_RULES_STATIC
```

Wire it where `"shared_rules": _SHARED_RULES` is passed (line ~641) → `"shared_rules": _shared_rules(config)`, and add `"owner": str(config.get("owner", "the reader"))` to the same variables dict. **Byte-identity warning:** the exact leading/trailing newlines of the original `_SHARED_RULES` string must be reproduced — diff the rendered desk prompt against the baseline before committing (Step 5) and adjust the composition (not audience.yaml) if whitespace drifts. For the work-context line: replace the literal in the geopolitics `domain_instructions` string with `{work_context}` and apply `.format(work_context=…)` where domain_instructions are assembled into the prompt (find the assembly at the `load_prompt` call; pass `config["interests"]["work_context"]`).
- [ ] **Step 4: Run** `pytest tests/test_analyze_domain.py -q` → PASS.
- [ ] **Step 5: Byte-identity check** — `docker compose build && bash scripts/capture_prompt_baseline.sh output/prompt_capture_check && python3 scripts/diff_prompt_baseline.py output/prompt_capture_check` → all rows OK. Any `analyze_domain` DIFF is a whitespace bug in the composition; diff the unmatched files (`diff output/prompt_baseline/analyze_domain__geopolitics_events__01.txt output/prompt_capture_check/analyze_domain__geopolitics_events__01.txt`) and fix.
- [ ] **Step 6: Commit** — `git add -u && git commit -m "feat(analyze_domain): voice rules, work context, and owner come from audience.yaml (PR-B)"`

---

## Task 8: Thread spiritual prompts (owner + audience line)

**Files:**
- Modify: `prompts/prepare_spiritual_weekly.md` (line 1 `Aaron's` → `${owner}'s`)
- Modify: `prompts/generate_spiritual_weekly_guide.md` (line 53 → `Audience: ${spiritual_audience}`)
- Modify: `stages/prepare_spiritual_weekly.py` (replace import-time `_SYSTEM_PROMPT`/`_GUIDE_SYSTEM_PROMPT` constants with runtime renders passing `owner`/`spiritual_audience` from config)
- Test: `tests/test_prepare_spiritual_weekly.py` (or wherever that stage's tests live — `grep -l prepare_spiritual_weekly tests/`)

- [ ] **Step 1: Stray-`$` check on both prompt files** (they currently render raw): every literal `$` becomes `$$`.
- [ ] **Step 2: Write the failing test**

```python
def test_spiritual_prompts_thread_owner_and_audience():
    from stages.prepare_spiritual_weekly import _system_prompt, _guide_system_prompt
    config = {"owner": "Aaron", "spiritual": {"audience": "A practicing reader."}}
    assert "Aaron's user-authored study guide" in _system_prompt(config)
    assert "Audience: A practicing reader." in _guide_system_prompt(config)
```

- [ ] **Step 3: Run to verify it fails** → ImportError.
- [ ] **Step 4: Implement** (mirror Task 6's pattern: two small functions calling `load_prompt` with the vars; replace the constants' uses inside the stage; delete the constants).
- [ ] **Step 5: Run** the stage's tests → PASS.
- [ ] **Step 6: Commit** — `git add -u && git commit -m "feat(spiritual): thread owner + audience line from audience.yaml (PR-B)"`

---

## Task 9: Full regression + byte-identity verification

**Files:** none (verification).

- [ ] **Step 1:** `docker compose build && docker compose run --rm --no-deps morning-digest python -m pytest tests/ -q && docker compose run --rm --no-deps morning-digest ruff check .` → all green.
- [ ] **Step 2: The PR-B acceptance gate** — full capture + diff:

```bash
rm -rf output/prompt_capture_check
bash scripts/capture_prompt_baseline.sh output/prompt_capture_check
python3 scripts/diff_prompt_baseline.py output/prompt_capture_check
```

Expected: `PASS: rendered prompts are byte-identical to the baseline.` Any DIFF row is a threading bug — diff the unmatched files and fix before proceeding. Note: `prepare_spiritual_weekly__01.txt` only exists if the weekly artifact regenerates during capture; if it appears on one side only, re-run after deleting the container-local weekly state, or exclude it explicitly and note why in the PR description.
- [ ] **Step 3: Single-edit-point demonstration** (the epic's success criterion): change `owner: Aaron` → `owner: Test` in `config/audience.yaml`, re-run one capture segment, confirm the rendered prompts show `Test's Morning Digest`; revert. Record in the PR description.
- [ ] **Step 4: Commit any fixups.**

---

## Task 10: Docs + PR

**Files:**
- Modify: `docs/prompt-baseline-README.md` (record that PR-B verification ran and passed; baseline stays as-is — prompts unchanged by construction)
- Modify: `TODO.md` (check off PR-B)
- Modify: `docs/plans/2026-05-24-Graph-Epic.md` (PR-B inventory: mark threaded items done; note `source_attitudes` remains data-only until PR-C/PR-I)

- [ ] **Step 1: Make the doc edits.**
- [ ] **Step 2: Commit** — `git add -u && git commit -m "docs: record PR-B verification; check off PR-B (audience.yaml single source of truth)"`
- [ ] **Step 3: Push and open the PR** — `git push -u origin pr-B-audience-yaml`; open via Gitea with the byte-identity PASS output and the single-edit-point demonstration in the body.

---

## Explicitly out of scope (record in PR description)

- **Editorial voice changes.** The draft posture text now sits in `voice.posture` (data-only). Applying it to prompts is a deliberate post-PR-B editorial diff, evaluated by reading output — not part of mechanical threading.
- **`source_attitudes` consumers.** Reliability weights → PR-C (tier propagation); consensus_handling → PR-I (shallow-consensus join).
- **Desk `domain_instructions` beyond the work-context line.** Desk editorial framing is desk design, not personalization; moving it wholesale into audience.yaml would couple desk redesign (Phase 2+) to this PR. The location-bearing work-context line is the one fragment threaded.
- **Secondary/recurring-concern interests as prompt content.** No current prompt consumes them; adding them would break byte-identity. They become available to PR-D+ (e.g., candidate boosting) as structured data.

## Self-review checklist

- **Spec coverage:** epic PR-B = create audience.yaml ✓(T2, pre-existing), thread priority tags ✓(T1,T4), voice ✓(T7), source attitudes → data-only with named consumers (out-of-scope note), location ✓(T3), prompt-diff verification ✓(T9). Inventory files all touched: parse.py/anomaly.py (T4), analyze_domain_system/cross_domain_plan/execute/seam_annotations (T5–T7), generate_spiritual_weekly_guide (T8), sources.yaml/delivery.yaml location (T3; delivery.yaml has only a display string — leave), prepare_calendar/prepare_local read merged `config["location"]` (T3, no code change).
- **Placeholder scan:** all steps carry code or exact commands; verbatim-move steps name exact anchors. ✓
- **Type consistency:** `_audience_vars`/`plan_prompt(config=)`(T5), `_annotation_prompt`(T6), `_shared_rules`(T7), `_system_prompt`/`_guide_system_prompt`(T8) used as defined. ✓
