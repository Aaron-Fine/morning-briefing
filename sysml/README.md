# Morning Digest — SysML v2 Model

This folder contains a SysML v2 model of the Morning Digest pipeline, reverse-
engineered from the codebase (HEAD of branch `pr-B-audience-config`, last commit
`6d8c751`, 2026-06-07) plus the roadmap documents (`TODO.md`,
`docs/superpowers/plans/2026-05-24-Graph-Epic.md`, `docs/plans/pr-*.md`).

Review date: **2026-07-27**.

## Why this model exists

The repo is mid-refactor (the *Graph-Shaped Substrate and Seams Reconstruction*
epic) with the daily pipeline deliberately paused. The model captures:

1. **What is built today** — the 15-stage pipeline (the 16th, `briefing_packet`,
   was removed in the same branch that adds this model), its stage contracts,
   and its quality/security machinery, as *implemented* (not as the README
   describes it).
2. **What is in flight** — requirement statuses reflect the epic's PRs
   (PR-0 merged, PR-A merged, PR-B planned-not-coded, PR-C and Phases 2–5 pending).
3. **Findings** — `TODO.md` here records what is good, what is blocking, and what
   are opportunities, each linked to requirement IDs.

## Files

| File | Content |
|------|---------|
| `requirements.sysml` | Requirement definitions and requirements with status, evidence, and verification attributes |
| `architecture.sysml` | Item defs (artifacts), part defs (stages), ports/connections (stage contracts), action flow, requirement allocations |
| `views.sysml` | Viewpoints, views, and stakeholder concerns framing the review findings |
| `diagrams/requirements-tree.md` | Mermaid render of the requirement tree with statuses |
| `diagrams/pipeline-flow.md` | Mermaid render of the 15-stage sequence (LLM vs deterministic, criticality, doomed stages) |
| `diagrams/stage-contracts.md` | Mermaid render of artifact flow between stages |
| `diagrams/roadmap-status.md` | Mermaid render of the Graph Epic phases / PR status |
| `diagrams/personalization-map.md` | Mermaid render of PR-B threading scope (audience.yaml → prompts/stages) |
| `TODO.md` | Review findings: good / blocking / opportunities |

## Notation conventions

- **SysML v2 textual syntax** per the OMG SysML v2 specification (Kernel
  Modeling Language + Systems Modeling Language), as consumed by the SysML v2
  Pilot Implementation. The files have been hand-checked against the spec's
  grammar patterns but **not machine-validated** — no SysML v2 tooling is wired
  into this repo. The Mermaid diagrams are the immediately-renderable views.
- The three `.sysml` files are **one model**: load them into a single root
  namespace (packages `MorningDigestRequirements`, `MorningDigestArchitecture`,
  `MorningDigestViews` cross-import each other).
- Requirement IDs: `REQ-<category>-<NN>`; categories: `M` mission, `COL`
  collection, `PRE` preprocessing, `ANL` analysis, `SYN` synthesis, `BND`
  Python/LLM boundary, `PER` personalization, `QLT` quality, `DEL` delivery,
  `OPS` operability.
- Every requirement carries:
  - `status : ReqStatus` — `satisfied | partial | inProgress | planned |
    degraded | deferred | dropped`
  - `evidence` — file:line or doc pointer backing the status call
  - `verification` — how the requirement is (or will be) checked
- Stage contract keys in `architecture.sysml` match the actual `context` keys in
  `pipeline.py::_STAGE_METADATA` and each stage's `run()` outputs.
- The Mermaid diagrams are **views of the same model**, not independent
  documents. If the `.sysml` files change, regenerate the diagrams to match.

## Ground rules used for statuses

- A requirement is `satisfied` only if the behavior exists in code *and* is
  covered by tests or a documented verification path.
- `degraded` is used for capabilities that work but are intentionally suspended
  (daily delivery) or partially stale (docs).
- `planned` means a committed roadmap item (named PR/phase in the epic) with no
  code yet.
- `violated` means the codebase today contradicts the requirement (e.g.
  personalization single-source).
