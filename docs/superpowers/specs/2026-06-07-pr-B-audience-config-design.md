# PR-B: `audience.yaml` as single source of truth — Design Spec

**Status:** approved (design); plan to follow via writing-plans.
**Branch:** `pr-B-audience-config` (off `main` after the PR-A merge `8e5f200`).
**Epic:** `docs/superpowers/plans/2026-05-24-Graph-Epic.md`, Phase 1.

## Goal

`config/audience.yaml` already exists as a populated draft (committed during epic
prep, `8808c7f`) but is **not loaded by code** and **not referenced by any
prompt**. PR-B makes it the single edit point for personalization: wire it into
config loading, derive the legacy priority-tag structures from its interest
entries, and thread its voice posture, source attitudes, location, and identity
into the prompt markdown and stages that currently hardcode those values.
Changing the digest's priorities, voice, source attitudes, identity, or location
should then require editing exactly one file.

This is the highest-blast-radius change in Phase 1: config threaded into prompt
templates, where a silently-dropped interest or attitude reads as normal output
and a spot-check won't catch it. Correctness is therefore made *mechanically
checkable* by diffing fully-rendered prompts against the PR-0 baseline (see
Verification).

A prompt audit (2026-06-07) found the hardcoding is broader than the epic's
original four-layer inventory. The expanded scope below folds in the audit's five
findings.

## Scope

Full personalization inventory plus the audit findings, in one PR, sequenced as
reviewable commits:

1. **Priority tags** — derive from interests; delete in-code defaults; retire the
   structures we are dropping.
2. **Voice posture** — thread into the live analysis/seam prompts.
3. **Source attitudes** — consensus-handling prose into prompts; reliability
   weighting read from `audience.yaml`.
4. **Location** — city/region/timezone into stages, prompts, reconciled config.
5. **Identity** — owner / digest name (audit #1).
6. **Interests-as-prose** — the duplicated interest sentence in the editor prompts
   (audit #1).
7. **Spiritual tradition** — religion/manual/translation/location for the weekly
   guide (audit #1).
8. **Desk roster** — derive from `analyze_domain._DOMAIN_CONFIGS`; thread into
   prompts; fix the existing drift (audit #2).
9. **Tag vocabulary + "Cap at N"** — resolved by deleting the dead
   `cross_domain_system.md` (audit #2, #4).
10. **Source-material boilerplate** — single shared note, window from config
    (audit #3).
11. **Hardcoded year** — date-derived variable, not config (audit #5).

Out of scope: removal of `_ensure_primary_glance_coverage` (PR-D's index work);
per-outlet cap *enforcement* consolidation (PR-C); any graph/index/clustering
work; threading the deletion-bound prompts `chat_briefer_prompt.md` and
`coverage_gaps.md` (their stages — `briefing_packet`, `coverage_gaps` — are slated
for Phase-1 removal, so they are deliberately left untouched).

## Approach: layered by concern (commits)

1. **Config wiring** — load `audience.yaml` into a dedicated `config["audience"]`
   namespace; add new fields (identity, spiritual).
2. **Tag deriver + anomaly simplification** — derive priority-tag structures;
   delete in-code defaults; drop retired structures.
3. **Prompt structural cleanup** — delete dead `cross_domain_system.md`; thread
   desk roster, identity, interests-prose, and the shared source-material note;
   fix the hardcoded year.
4. **Voice-posture threading** — the five live analysis/seam prompts.
5. **Source-attitude threading** — consensus prose + reliability weighting.
6. **Location + spiritual-tradition threading** — stages, spiritual prompts,
   reconciled config.

Commit at each boundary (matches the "commit at phase boundaries" workflow
preference and protects against mid-session usage limits). Capture the
verification baseline diff after each prompt-touching commit.

## Component design

### 1. Config loading

`morning_digest/config.py` merges `CONFIG_PARTS = (pipeline, sources, delivery)`
into a flat dict. `audience.yaml` is loaded into its own `config["audience"]`
namespace (not deep-merged), keeping the personalization data cohesive. A
load-time deriver projects the legacy-shaped keys existing readers expect.

New `audience.yaml` fields (indicative shape; finalized in the plan):

```yaml
identity:
  owner: "Aaron"
  digest_name: "Aaron's Morning Digest"

spiritual:                       # weekly-guide personalization axis
  tradition: "Latter-day Saint"
  scripture_focus: "Old Testament"
  manual: "Come, Follow Me"
  translation: "Joseph Smith Translation"
  audience_descriptor: "A practicing Latter-day Saint in Utah"
```

The spiritual `audience_descriptor` location ("in Utah") reconciles against
`location.region`/state — single source wins.

### 2. Tag deriver + anomaly simplification

A load-time deriver (natural home alongside PR-A's `morning_digest/tags.py`)
computes, from **primary** interests that carry a `desk` field:

- `primary_tags` → `{war, ai, defense}` (interests with a `desk`; `local` has
  `source:` not `desk:`, so it is correctly excluded, matching today).
- `primary_domain_tags` → `{geopolitics_events: war, ai_tech: ai,
  defense_space: defense}`.
- `primary_domains` → the set of those desk keys.

Readers repointed, in-code defaults deleted: `cross_domain/parse.py`
(`_primary_glance_tags`, `_primary_domain_tags`); `stages/anomaly.py`
(`primary_tags`/`primary_domains`).

**Retired** (simplify rather than thread — all are `anomaly.py`/`parse.py`
internals invisible to prompts, so the prompt baseline is unaffected; their tests
are removed/updated): the tertiary-tag anomaly check (`_DEFAULT_TERTIARY_TAGS`,
check #3); the primary-headline-keyword fallback
(`_DEFAULT_PRIMARY_HEADLINE_KEYWORDS`); the bare `geopolitics → war`
backward-compat alias.

### 3. Prompt structural cleanup

- **Delete `prompts/cross_domain_system.md`** — confirmed unused (no `load_prompt`
  references; the live flow loads `cross_domain_plan.md`/`cross_domain_execute.md`
  via `cross_domain/prompt.py`). Deleting it resolves the inline tag-vocabulary
  enum and the literal "Cap at 7 items" with no threading. (Plan step: confirm no
  test/doc references first.)
- **Desk roster** — *"seven event-analysis desks (geopolitics_events, …)"* is
  hardcoded in 4 prompts and has already drifted (`chat_briefer_prompt.md` says
  "four specialist desks"). Render the roster once from
  `analyze_domain._DOMAIN_CONFIGS` and substitute via a `$desk_roster` variable.
  (chat_briefer is deletion-bound and left as-is.)
- **Identity** — replace literal "Aaron" / "Aaron's Morning Digest" with
  `$owner` / `$digest_name` from `config["audience"].identity` across the live
  prompts.
- **Interests-as-prose** — the sentence *"stories aligned with Aaron's primary
  interests: defense/space technology, AI and national security, geopolitical
  shifts affecting US posture"* (in `cross_domain_plan.md` and the dead
  `cross_domain_system.md`) is rendered from `audience.yaml interests` and
  substituted, so it cannot drift from the structured list.
- **Source-material note** — the verbatim block duplicated across 5 prompts is
  rendered once (its "30 days" window read from `pipeline.yaml: cache_ttl_days`)
  and substituted via `$source_material_note`. Single definition; window no longer
  drifts from the actual cache TTL.
- **Hardcoded year** — `generate_spiritual_weekly_guide.md:46` "navigate life in
  2026" becomes a date-derived `$current_year` (dynamic, not config).

### 4. Voice-posture threading

Add `$voice_posture` (and `$voice_avoid` where the avoid-list is inline)
placeholders to the **five live** prompts: `analyze_domain_system.md`,
`cross_domain_plan.md`, `cross_domain_execute.md`, `perspective_system.md`,
`seam_annotations.md`. (The epic listed `cross_domain_system.md` too, but it is
dead and deleted in commit 3.) Substituted text must reproduce today's hardcoded
prose **byte-identical** where it was inline — proven by the baseline diff.

### 5. Source-attitude threading

- `consensus_handling` prose → threaded into the seam / cross_domain prompts that
  carry that guidance inline.
- `reliability_weighting` (tier → weight) → read by the relevant stages from
  `config["audience"]`, reconciling any duplicate in `config/sources.yaml`.
  Single source wins; no duplicated literals.

### 6. Location + spiritual-tradition threading

- `city`/`region`/`timezone` → `stages/analyze_domain.py`,
  `stages/prepare_calendar.py`, `stages/prepare_local.py`, and reconciled against
  `config/delivery.yaml` / `config/sources.yaml`. One authoritative location
  definition; precise per-file sites enumerated in the plan.
- **Spiritual prompts** (`generate_spiritual_weekly_guide.md`,
  `prepare_spiritual_weekly.md`) currently load at module level with no
  variables. Convert to per-call rendering and substitute the `spiritual.*` and
  location fields (tradition, scripture_focus, manual, translation,
  audience_descriptor, region).

## Verification

Center of gravity is prompt-template threading, so verification is load-bearing:

1. **Deterministic prompt baseline diff.** Re-run the frozen fixture with
   `--capture-prompts` and **byte-diff** every deterministic rendered prompt
   (seams, single-turn stages, cross_domain Turn 1) against the PR-0 baseline
   re-captured by PR-A (`output/prompt_baseline/`). With `audience.yaml` at
   today's values the text must be byte-identical; any unexpected delta is a
   threading bug.

2. **Multi-turn prompts require multi-step validation.** `cross_domain` is a
   two-turn stage (plan → execute) where Turn 2's prompt is assembled from Turn
   1's response. Because changing Turn 1's prompt changes Turn 1's *output* — and
   therefore Turn 2's *input* — the pinned response cannot be captured once up
   front. The workflow is:
   1. Update the Turn-1 prompt (`cross_domain_plan.md`); verify Turn 1 renders
      byte-identical to baseline.
   2. Re-run and **pin the updated Turn-1 response** as the fixture (the old
      pinned response is now stale).
   3. Update the Turn-2 prompt (`cross_domain_execute.md`) against the newly
      pinned response.
   4. **Test both turns:** Turn 1 by byte-diff, Turn 2 by rendering against the
      pinned response and diffing/asserting.

3. **Semantic equivalence where restructuring is benign.** Where threading
   introduces unavoidable whitespace/ordering deltas (e.g. a rendered
   `$desk_roster` or `$source_material_note`), fall back to substring/structural
   assertions that the threaded values are present, rather than forcing
   byte-identity.

4. **Regression.** Full `pytest` and `ruff` green; a dry-run inspection of the
   rendered output. All tests run inside Docker (`morning-digest-dev`, worktree
   mounted over `/app`), never host conda.

## Success criterion

Editing `config/audience.yaml` is the only edit required to change the digest's
priorities, voice, source attitudes, identity, or location; the desk roster and
source-material window can no longer drift from their single sources; the rendered
prompts at today's values match the PR-0 baseline (byte-identical for
deterministic prompts, semantically equivalent where noted); full test + lint
suite green.

## Coordination & risks

- **PR-A is merged** into `main`; this branch is rebased onto it. PR-A reshaped
  `cross_domain/parse.py` and added `morning_digest/tags.py` (the natural home for
  the audience deriver). `anomaly.py` was untouched, so the retired structures are
  intact.
- **PR-C overlap is minimal.** The literal prompt caps live only in the dead
  `cross_domain_system.md` (deleted here); the live two-turn prompts already
  template their counts. PR-C still owns per-outlet cap *enforcement*
  consolidation.
- **Deletion-bound prompts left untouched** by design: `chat_briefer_prompt.md`,
  `coverage_gaps.md`.
- **Highest blast radius in Phase 1.** The baseline diff and the multi-turn
  validation workflow are the guards; keep commits atomic so a dropped
  interest/attitude is caught in review.
- The per-PR implementation plan (`docs/plans/pr-B-audience-config.md`) is written
  next via writing-plans, per the epic's per-PR-doc convention.
