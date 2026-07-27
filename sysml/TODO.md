# SysML Review — Findings & TODO

Findings from constructing the SysML model (review date **2026-07-27**, HEAD
`6d8c751` on branch `pr-B-audience-config`). Each item cites its evidence and
links the requirement IDs from `requirements.sysml`.

Legend: ✅ **GOOD** (keep / replicate) · ⛔ **BLOCKING** (blocks the roadmap or
risks the epic's success criteria) · 🔭 **OPPORTUNITY** (improvement, not urgent)

Priority within each section is top-down.

---

## ⛔ Blocking issues

- [ ] **B-01 — PR-B implementation has not started; Phase 1 cannot close without it.**
  `config/audience.yaml` is loaded by zero Python files (grep `audience` in
  `*.py` → no matches); `morning_digest/audience.py` does not exist; the branch
  `pr-B-audience-config` contains only the design spec (committed) and
  implementation plan (`docs/plans/pr-B-audience-config.md`, **untracked in
  git**). Phases 2–5 are gated on Phase 1 per the epic. *First step: commit the
  plan doc, then Task 1 (load `audience.yaml` into `config["audience"]`).*
  Links: REQ-M-03, REQ-PER-01..04.

- [ ] **B-02 — The PR-B plan contains stale references that will mis-target its execution.**
  The plan (Task file map, line 50) names `stages/perspective.py` as the call
  site for `prompts/perspective_system.md` — **that stage file does not exist**,
  and the prompt file has **no loader anywhere** (the perspective mini-desk runs
  inside `analyze_domain.py` on the shared `analyze_domain_system.md` prompt,
  `analyze_domain.py:637`). The plan also lists `perspective_system.md` among
  the "five live prompts" for voice threading (line 574). Fix the plan before
  executing Tasks 3–4: either delete `prompts/perspective_system.md` as dead
  (like `cross_domain_system.md`) or wire it as the perspective desk's system
  prompt — decide explicitly, don't thread a dead file.
  Links: REQ-PER-04, REQ-ANL-02.

- [ ] **B-03 — Daily delivery is suspended; there is no production feedback loop.**
  Deliberate (TODO.md: "not running daily right now by choice"), and the epic's
  verification regime (spot-checked test runs) is a reasonable substitute — but
  PR-A's output-shape changes have only ever been validated on a handful of
  dry runs, and `output/artifacts/` is ~3 months stale (last run April 2026).
  Risk accepted by design; **exit criteria** are Phase 4 (seams reconstructed)
  or Phase 5 (smoke detector). Keep the suspension visible in TODO.md so it
  doesn't silently become permanent.
  Links: REQ-M-01, REQ-DEL-03.

- [x] **B-04 — Doomed stages burn LLM tokens/CPU on every run.** *(partially
  resolved 2026-07-27)* — `briefing_packet` removed (stage file, manifest
  entry, `_STAGE_METADATA`, and its tests deleted). Remaining: `coverage_gaps`
  (minimax-m2p7, ~15K in / ~3K out per README's cost table, output
  artifacts-only) is still in `config/pipeline.yaml`. The epic already decided
  to delete it; every dry run between now and the deletion PR pays for it.
  Links: REQ-BND-04.

- [ ] **B-05 — PR-0 shipped short of its spec; Phase-1 gates depend on the missing data.**
  (a) The epic specifies a standalone `run_metrics.json` artifact; what merged
  folds metrics into `run_meta.json` (`pipeline.py::_fold_stage_metrics`) — fine
  as a design change, but the spec/TODO were never updated. (b) `items_in`
  counting is an open TODO (`pipeline.py:350`). (c) `TODO.md` still shows PR-0
  unchecked although it merged 2026-06-02 (PR #2). Override firing counts and
  item-flow stats are the evidence base for PR-C/PR-E keep-or-drop calls.
  Links: REQ-QLT-03.

- [ ] **B-06 — Documentation drift now misdescribes the system mid-refactor.**
  All verified against HEAD:
  - `README.md:27` — seams described as "Two-turn adversarial review: scan →
    synthesis"; seams is now a single `annotations` turn whose `seam_candidates`
    artifact is *derived from* annotations (`seams.py` docstring, `pipeline.yaml`
    `seams.turns.annotations`).
  - `README.md` file tree lists `prompts/seam_candidates.md` — file does not exist.
  - `AGENTS.md` "Two-turn stages" — same stale seams claim; also says overrides
    live "in config.yaml" (it's `config/pipeline.yaml`).
  - `Dockerfile:46` — help text references `--stage synthesize`; no such stage.
  - `pipeline.py:711` — load-dir probe looks for `synthesis_output`, an artifact
    key no current stage produces.
  - `analyze_domain.py:1-10` — docstring says "seven" desks; `_DOMAIN_CONFIGS`
    defines eight.
  - `chat_briefer_prompt.md:12` — "four specialist desks" (deletion-bound, but
    noted in the PR-B spec as already drifted).
  During a refactor epic, wrong docs are worse than missing docs — agents and
  future-self navigate by them. Cheap fix, high leverage.
  Links: REQ-M-02 (descriptor accuracy), concern `c_doc_drift` in views.sysml.

- [ ] **B-07 — Personalization config is contradictory *today*, before PR-B even starts.**
  (a) `config/delivery.yaml` `topics.primary/secondary/tertiary` is **dead
  config** — no Python reads it — yet `README.md:285` claims it steers editorial
  selection; it overlaps semantically with `audience.yaml` interests. (b)
  `primary_tags` is duplicated in `config/pipeline.yaml`
  (`cross_domain.at_a_glance.primary_tags` and `anomaly.primary_tags`) plus
  in-code fallbacks. (c) `location:` exists in both `config/sources.yaml:1-6`
  and `config/audience.yaml:62-65`. Until PR-B lands, editing any one of these
  creates silent drift between "what the operator thinks is configured" and
  "what the pipeline does."
  Links: REQ-PER-01..03.

---

## ✅ Good — keep and replicate

- [ ] **G-01 — Test discipline.** 1021 test functions across 57 files, zero
  skip/xfail markers; cross-module contract tests pin shared constants
  (`tests/test_contracts.py` guards the tag vocabulary across 5 surfaces);
  ruff runs as a test (`tests/test_lint.py`); golden fixture for cross_domain.
  Links: REQ-QLT-05.

- [ ] **G-02 — PR-0 observability substrate + prompt baseline.** Per-stage
  model/tokens/latency/retries fold into `run_meta.json`; `--capture-prompts`
  writes exact rendered prompts; a committed byte-baseline
  (`output/prompt_baseline/`, re-captured post-PR-A) makes PR-B's prompt
  threading *mechanically* verifiable instead of editorial. This is the right
  verification harness for the highest-blast-radius PR in Phase 1.
  Links: REQ-QLT-03, REQ-QLT-04.

- [ ] **G-03 — Never-raise contract layer.** `morning_digest/contracts.py`
  normalizers return `(dict, issues)` and never throw; non-critical stages
  substitute empty outputs; the pipeline degrades instead of crashing.
  Links: REQ-COL-04, REQ-SYN-01.

- [ ] **G-04 — Defense-in-depth for untrusted content.** Five numbered
  security layers: L1 input sanitize (`sanitize.py`) → L2
  `<untrusted_sources>` delimiting (`analyze_domain.py:663-669`) → L3 output
  validation + URL allow-list (`validate.py`) → L4 Jinja autoescape + explicit
  `Markup` (`email_template.py`, `assemble.py`) → L5 anomaly self-check
  (`anomaly.py`). Rare maturity for a single-user project.
  Links: REQ-COL-03, REQ-QLT-01.

- [ ] **G-05 — Tag vocabulary single source of truth (PR-A).**
  `morning_digest/tags.py` (`TAG_LABELS`, `label_for_tag`, `desk_tag_set`) with
  everything else deriving from it, documented as a contract in AGENTS.md.
  Model for how PR-B should treat `audience.yaml`.
  Links: REQ-BND-01.

- [ ] **G-06 — Cost engineering discipline.** Cheapest schema-reliable model
  for light stages (minimax-m2p7 for enrich/compress/coverage_gaps), kimi-k2p6
  reserved for heavy synthesis; per-turn model overrides; model selection
  deferred to one post-Phase-4 bakeoff instead of churning per-PR (epic rule 5).
  Links: REQ-QLT-03 (cost visibility).

- [ ] **G-07 — "Honest silence" design direction.** No manufactured fallback
  content post-PR-A; `quiet_day_policy: always_send` documented; non-critical
  stages fail soft; "the honest output is silence" is an explicit operating
  rule. Links: REQ-BND-02.

- [ ] **G-08 — Planning culture.** The epic's "What we are not doing, and why"
  section, per-PR plan docs with dispositions, and the Appendix A audit
  re-validated against HEAD are why this SysML model could be built from docs +
  code alone. Keep the per-PR-doc convention.
  Links: all.

- [ ] **G-09 — Docker-only dependency discipline + AGENTS.md agent rules.**
  Dependencies exist only in-container; tests always run via `docker compose`;
  non-root user; healthcheck. Agents can't accidentally run host Python.
  Links: REQ-OPS-01.

- [ ] **G-10 — Source-quality engineering.** Tiered enrichment budgets per
  feed-health class, 30-day article cache with failure backoff, broken →
  degraded auto-promotion, per-host rate limiting, cookie-based authenticated
  fetch path. Links: REQ-COL-02, REQ-PRE-01.

- [ ] **G-11 — Stable item identity + selection-join.** `_stable_item_id`
  hashing plus PR-A's join means LLM output is *selection + judgment* and
  Python owns *content* — the cleanest expression of the epic's boundary
  principle that exists in code today. Links: REQ-SYN-03, REQ-BND-03.

---

## 🔭 Opportunities

- [ ] **O-01 — Consolidate retry backoff helpers.** `morning_digest/llm.py::
  _retry_loop` and `pipeline.py::_run_with_retry` both implement exponential
  backoff with jitter. (Carried over in root TODO.md; consolidate when retry
  policy is next touched.) Links: REQ-QLT-03.

- [ ] **O-02 — Timezone/date audit.** Confirm `TZ` authority, shared-helper
  adoption (`utils/time.py`), artifact dates, user-visible date formatting.
  Revisit if date drift appears. (Carried over in root TODO.md.)

- [ ] **O-03 — Move `scripts/source_health.py` into the `morning_digest`
  package.** `pipeline.py` imports a stage-lifecycle hook from `scripts/` —
  a layering inversion (scripts should depend on the package, not vice versa).
  Links: REQ-COL-02.

- [ ] **O-04 — Remove vestigial `_STAGE_METADATA[*]["turn_model_overrides"]`.**
  Declared for all 16 stages, always `None`, never consumed (real per-turn
  overrides flow via `stage_cfg["turns"]`). Dead schema weight in the
  orchestrator's core registry.

- [ ] **O-05 — Complete the `items_in` metric.** Open TODO at
  `pipeline.py:350`; needed for item-flow before/after measurements that gate
  PR-C/PR-E decisions. Links: REQ-QLT-03.

- [ ] **O-06 — Decide the fate of orphaned prompt files.**
  `prompts/perspective_system.md` (dead — see B-02), `prompts/cross_domain_system.md`
  (dead; PR-B deletes), `prompts/chat_briefer_prompt.md` (external-only,
  content drifted — and its data source `latest_briefing_packet.json` stopped
  being generated with the briefing_packet removal on 2026-07-27). Either wire,
  delete, or document as external — no fourth state. Also note:
  `prompts/cross_domain_execute.md:81` still tells the LLM that
  `cross_domain_connections` is "metadata for the briefing packet" — stale
  post-removal, but deliberately left to keep the PR-B prompt baseline
  byte-clean; fix when PR-D rewrites the cross_domain prompts.
  Links: REQ-PER-04, REQ-BND-04.

- [ ] **O-07 — Fold residual specialist-gap sources into `config/sources.yaml`
  before deleting `coverage_gaps`.** Recurring gaps (NPT/AI governance, DPRK
  posture, European LNG, maritime insurance, Taiwan Strait) become a sourcing
  question once the stage is gone. (Carried over in root TODO.md.)
  Links: REQ-BND-04.

- [ ] **O-08 — Build the feature-flag mechanism before PR-D.** The epic
  requires every new-vs-old path (PR-D index, PR-E clustering, Phase 3
  embeddings, Phase 4 seams) ship behind a config flag — no flag infrastructure
  exists in config or code today. Land a minimal `features:` config block +
  reader with PR-C or the dead-code PR so Phase 2 isn't blocked inventing it.
  Links: REQ-SYN-04, REQ-SYN-05.

- [ ] **O-09 — Post-Phase-4 model re-test against the reduced schema.** The
  epic shrinks per-stage schemas (PR-A done, PR-D further), which raises the
  floor for cheap models; gpt-oss-120b/-20b deserve a parse-rate re-benchmark
  in the single post-Phase-4 bakeoff. Links: REQ-QLT-03.

- [ ] **O-10 — Add a model-sync contract test.** Pin `config/pipeline.yaml`
  stage list ↔ `sysml/architecture.sysml` part list ↔ README flow diagram in a
  `tests/test_contracts.py`-style test, so the model and docs can't silently
  drift from the manifest. (Cheap: parse YAML + regex the .sysml part defs.)
  Links: REQ-QLT-05, concern `c_doc_drift`.

- [ ] **O-11 — Refresh root `TODO.md` ("Last updated: 2026-05-30").** PR-0
  merged but is unchecked; PR-A merged and checked but its Appendix A
  dispositions live only in the assessment doc; PR-B's plan doc is untracked.
  One bookkeeping commit brings the tracking surface back to trustworthy.
  Links: B-01, B-05.

- [ ] **O-12 — Type the inter-stage context.** Today `context` is a union
  accumulator with conventional keys; a `TypedDict` (or dataclass per stage
  boundary) generated from `_STAGE_METADATA` would make stage contracts
  enforceable by mypy instead of by convention and tests. Keep it lightweight —
  the epic's "no framework" rule applies. Links: stage-contracts diagram.

- [ ] **O-13 — Retire `seam_scan` alias and `seam_data` legacy projection**
  once consumers confirm clean. Two back-compat shims in the seams output
  contract; removing them shrinks the surface PR-D/PR-I must preserve.
  Links: REQ-SYN-01.

---

## How these findings map to requirements

| Finding | Requirements |
|---|---|
| B-01, B-07 | REQ-M-03, REQ-PER-01..04 |
| B-02 | REQ-PER-04, REQ-ANL-02 |
| B-03 | REQ-M-01, REQ-DEL-03 |
| B-04, O-07 | REQ-BND-04 |
| B-05, O-01, O-05, O-09 | REQ-QLT-03 |
| B-06, O-10 | REQ-M-02 / c_doc_drift |
| G-05, G-11 | REQ-BND-01, REQ-BND-03, REQ-SYN-03 |
| O-08 | REQ-SYN-04, REQ-SYN-05 |
| O-13 | REQ-SYN-01 |
