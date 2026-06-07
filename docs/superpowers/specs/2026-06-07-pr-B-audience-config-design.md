# PR-B: `audience.yaml` as single source of truth — Design Spec

**Status:** approved (design); plan to follow via writing-plans.
**Branch:** `pr-B-audience-config` (off `main` after the PR-A merge `8e5f200`).
**Epic:** `docs/superpowers/plans/2026-05-24-Graph-Epic.md`, Phase 1.

## Goal

`config/audience.yaml` already exists as a populated draft (committed during epic
prep, `8808c7f`) but is **not loaded by code** and **not referenced by any
prompt**. PR-B makes it the single edit point for personalization: wire it into
config loading, derive the legacy priority-tag structures from its interest
entries, and thread its voice posture, source attitudes, and location into the
prompt markdown and stages that currently hardcode those values. Changing the
digest's priorities, voice, source attitudes, or location should then require
editing exactly one file.

This is the highest-blast-radius change in Phase 1: config threaded into prompt
templates, where a silently-dropped interest or attitude reads as normal output
and a spot-check won't catch it. Correctness is therefore made *mechanically
checkable* by diffing fully-rendered prompts against the PR-0 baseline (see
Verification).

## Scope

Full personalization inventory in one PR (four layers): priority tags, voice
posture, source attitudes, location. Sequenced as five reviewable commits.

Out of scope: removal of `_ensure_primary_glance_coverage` (that is PR-D's
index work); any graph/index/clustering work; the Phase-5 anomaly rework beyond
the targeted simplifications below.

## Approach: layered by concern (five commits)

1. **Config wiring** — load `audience.yaml` into a dedicated `config["audience"]`
   namespace.
2. **Tag deriver + anomaly simplification** — derive priority-tag structures from
   interests; delete in-code defaults; drop the structures we are retiring.
3. **Voice-posture threading** — into the six analysis/seam prompts.
4. **Source-attitude threading** — consensus-handling prose into prompts;
   reliability weighting read from `audience.yaml` by stages.
5. **Location threading** — city/region/timezone into stages, prompts, and
   reconciled config.

Commit at each boundary (matches the "commit at phase boundaries" workflow
preference and protects against mid-session usage limits). Capture the
verification baseline diff after the prompt-threading commits (3–5).

## Component design

### 1. Config loading

`morning_digest/config.py` currently merges `CONFIG_PARTS = (pipeline, sources,
delivery)` via `_deep_merge` into a flat top-level dict. `audience.yaml` is
**not** added to that deep-merge — its data is cohesive and should not be
scattered across top-level keys. Instead it is loaded into its own namespace so
consumers read `config["audience"]`. The deriver (below) projects the
legacy-shaped keys that existing readers expect.

### 2. Tag deriver + anomaly simplification

A load-time deriver (new helper, natural home alongside PR-A's
`morning_digest/tags.py`) computes, from **primary** interests that carry a
`desk` field:

- `primary_tags` → `{war, ai, defense}` — interests with a `desk`. `local` has
  `source: prepare_local` (no `desk`), so it is correctly excluded, matching
  today's `_DEFAULT_PRIMARY_GLANCE_TAGS` / `_DEFAULT_PRIMARY_TAGS`.
- `primary_domain_tags` → `{geopolitics_events: war, ai_tech: ai,
  defense_space: defense}` (desk → tag).
- `primary_domains` → the set of those desk keys.

Readers repointed at the derived values, in-code defaults deleted:
- `cross_domain/parse.py`: `_primary_glance_tags`, `_primary_domain_tags`
  (drop `_DEFAULT_PRIMARY_GLANCE_TAGS`, `_DEFAULT_PRIMARY_DOMAIN_TAGS`).
- `stages/anomaly.py`: `primary_tags` / `primary_domains` reads
  (drop `_DEFAULT_PRIMARY_TAGS`, `_DEFAULT_PRIMARY_DOMAINS`).

**Retired** (decision: simplify rather than faithfully thread — all are
`anomaly.py`/`parse.py` internals invisible to prompts, so the prompt baseline
is unaffected; their tests are removed/updated):
- Tertiary-tag anomaly check — `_DEFAULT_TERTIARY_TAGS` / `_TERTIARY_TAGS` and
  anomaly check #3 ("tertiary-tag dives when primary-tag candidates existed").
- Primary-headline-keyword fallback — `_DEFAULT_PRIMARY_HEADLINE_KEYWORDS` and
  its `primary_headline_keywords` reader path.
- Bare `geopolitics → war` backward-compat alias in `_DEFAULT_PRIMARY_DOMAIN_TAGS`
  / `_DEFAULT_PRIMARY_DOMAINS` (serves only stale artifacts; the live desk is
  `geopolitics_events`).

### 3. Voice-posture threading

Prompts load via `utils/prompts.load_prompt(name, variables)` with strict
`string.Template` `$var` substitution (missing keys raise). Add placeholders for
the voice posture (and the avoid-list where it is currently spelled out inline)
to the six prompts the epic names:
`analyze_domain_system.md`, `cross_domain_system.md`, `cross_domain_plan.md`,
`cross_domain_execute.md`, `perspective_system.md`, `seam_annotations.md`.
The substituted text must reproduce today's hardcoded prose **byte-identical**
where it was inline — proven by the baseline diff.

### 4. Source-attitude threading

- `consensus_handling` prose → threaded into the seam / cross_domain /
  chat_briefer prompts that currently carry that guidance inline.
- `reliability_weighting` (tier → weight) → read by the relevant stages from
  `config["audience"]`, reconciling any duplicate that currently lives in
  `config/sources.yaml`. Single source wins; no duplicated literals.

### 5. Location threading

`city` / `region` / `timezone` → threaded into `stages/analyze_domain.py`,
`stages/prepare_calendar.py`, `stages/prepare_local.py`, and
`prompts/generate_spiritual_weekly_guide.md`, and reconciled against existing
location/timezone settings in `config/delivery.yaml` and `config/sources.yaml`.
Design commitment: exactly one authoritative location definition; the precise
per-file edit sites are enumerated in the implementation plan (file-level detail
belongs there, not here).

## Verification

Center of gravity is prompt-template threading, so verification is load-bearing:

1. **Deterministic prompt baseline diff.** Re-run the frozen fixture with
   `--capture-prompts` and **byte-diff** every deterministic rendered prompt
   (seams, cross_domain Turn 1, and the single-turn stages) against the PR-0
   baseline re-captured by PR-A (`output/prompt_baseline/`). With `audience.yaml`
   at today's values the text must be byte-identical; any unexpected delta is a
   threading bug.
2. **Turn-2 determinism.** `cross_domain` Turn 2's prompt is assembled from a
   non-deterministic Turn-1 LLM response. Pin a recorded Turn-1 response fixture
   so Turn 2 becomes reproducible, then extend the baseline diff to
   `cross_domain__02.txt`.
3. **Semantic equivalence where restructuring is benign.** Where threading
   introduces unavoidable whitespace/ordering deltas, fall back to
   substring/structural assertions that the threaded audience values are present,
   rather than forcing byte-identity.
4. **Regression.** Full `pytest` and `ruff` green; a dry-run inspection of the
   rendered output.

All tests run inside Docker (`morning-digest-dev` image, worktree mounted over
`/app`), never host conda.

## Success criterion

Editing `config/audience.yaml` is the only edit required to change the digest's
priorities, voice, source attitudes, or location; the rendered prompts at today's
values match the PR-0 baseline (byte-identical for deterministic prompts,
semantically equivalent where noted); full test + lint suite green.

## Coordination & risks

- **PR-A is merged** into `main`; this branch is rebased onto it. PR-A reshaped
  `cross_domain/parse.py` and added `morning_digest/tags.py` (the natural home
  for the audience deriver). `anomaly.py` was untouched by PR-A, so the retired
  structures are intact.
- **Highest blast radius in Phase 1.** The baseline diff is the guard; keep the
  five commits atomic so a dropped interest/attitude is caught in review.
- The per-PR implementation plan (`docs/plans/pr-B-audience-config.md`) is
  written next via writing-plans, per the epic's per-PR-doc convention.
