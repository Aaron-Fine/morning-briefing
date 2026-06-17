# PR-B prompt baseline

`output/prompt_baseline/` holds the **rendered-prompt baseline**: the exact
prompts the pipeline sends to the LLM, rendered from the pinned fixture in
`output/artifacts/baseline-fixture/` (both committed via `git add -f`;
`output/` is otherwise gitignored). PR-B (audience.yaml threading) re-runs
the identical capture and diffs against this baseline: with
`config/audience.yaml` populated to today's values, the prompts must be
**byte-identical**. Any unintended delta is a threading bug.

## How to capture / verify

```bash
# (re)create the baseline in output/prompt_baseline/
bash scripts/capture_prompt_baseline.sh

# PR-B verification: capture to a scratch dir, then compare
bash scripts/capture_prompt_baseline.sh output/prompt_capture_check
python3 scripts/diff_prompt_baseline.py output/prompt_capture_check
```

Runs happen in Docker with real Fireworks calls (`FIREWORKS_API_KEY` in
`.env`); a full capture is three pipeline segments, ~10 minutes.

## What the baseline contains, and why three runs

| File(s) | Rendered by | Frozen inputs |
|---------|-------------|---------------|
| `analyze_domain__<desk>__01.txt` (8 desks) | run A: `--stage analyze_domain` | enriched_sources, compressed_transcripts |
| `prepare_spiritual_weekly__01.txt` (when the weekly artifact regenerates) | run A | repo guide + raw CFM |
| `seams__01.txt` (scan turn) | run B: `--stage seams` | domain_analysis, perspective_framing, sources, transcripts |
| `cross_domain__01.txt` (plan turn) | run C: `--stage cross_domain` | domain_analysis, seam_data, sources |

Each LLM stage's prompt must be rendered from **frozen** upstream artifacts,
not from a fresh LLM response produced earlier in the same run — that is why
the script re-stages the fixture between runs and starts each capture at the
stage being captured. Two earlier procedure bugs are worth remembering:

- The original PR-0 baseline captured `cross_domain__01` from a `--stage
  seams` run, but the plan prompt embeds `seam_data` — so it silently
  depended on a fresh seams response. Run C fixes that.
- `perspective_framing` is a seams input *produced by analyze_domain*; run A
  overwrites it, so runs B/C re-stage it from the fixture.

## What is deliberately NOT in the baseline

- **Turn-2 prompts** (seam synthesis, cross_domain execute): assembled from a
  same-run LLM response — non-reproducible by construction.
- **Desk research-pass prompts** (`analyze_domain__<desk>__02+`): the
  domain_research second pass embeds article text fetched live at capture
  time.

Capture filenames are keyed by desk sublabel (`analyze_domain__econ__01.txt`)
so parallel desk completion order cannot shuffle names between runs;
`scripts/diff_prompt_baseline.py` additionally compares content multisets per
stage rather than trusting filenames.

## The fixture

`output/artifacts/baseline-fixture/` is a copy of the 2026-05-01 artifacts
(complete, 51/51 desk items with item_ids): `raw_sources`,
`enriched_sources`, `compressed_transcripts`, `domain_analysis`,
`perspective_framing`, `seam_data`, plus `cross_domain_output` — the last is
staged into *yesterday's* dated dir because `_load_previous_cross_domain`
reads the most recent prior day, and that "yesterday's headlines" block is
part of the pinned prompt input.

The capture script stages the fixture into today's dated artifact dir
(marked with a `.baseline-staged` sentinel; it refuses to clobber a real
run's artifacts) and the pipeline's `--stage <name>` resume loads it from
there.

## History

- **2026-06-16:** PR-B (audience.yaml single source of truth) verified — a
  full capture diffed byte-identical to the committed baseline (all 10
  prompts: 8 desks, seams, cross_domain). The baseline itself is unchanged by
  construction: PR-B moves hardcoded prompt text into `config/audience.yaml`
  verbatim, so rendered output is identical. Single-edit-point confirmed by
  flipping `owner` and re-rendering.
- **2026-06-10:** fixture pinned and baseline re-captured from scratch; the
  original PR-0-era baseline (and its 2026-06-06 PR-A refresh) was rendered
  from a since-deleted fixture that predated `item_id` (every `Item ID:`
  empty) and is gone from history — see git log for the audit trail.
