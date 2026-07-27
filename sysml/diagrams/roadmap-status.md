# Graph Epic Roadmap Status (as of 2026-07-27)

Epic: `docs/superpowers/plans/2026-05-24-Graph-Epic.md` — *Graph-Shaped
Substrate and Seams Reconstruction*. Master checklist: Appendix A of
`docs/exploration/lemongraph-seams-assessment.md`.

```mermaid
flowchart TD
    subgraph P1["Phase 1 — Structural cleanup"]
        PR0["PR-0 observability<br/>MERGED (PR #2, 2026-06-02)<br/>⚠ spec gap: no standalone run_metrics.json;<br/>items_in TODO open; TODO.md unchecked"]
        PRA["PR-A Appendix A override removal<br/>MERGED (PR #3, 8e5f200, 2026-06-07)<br/>7 findings removed · 5 deferred · 3 not-doing"]
        PRB["PR-B audience.yaml single source of truth<br/>🔵 IN PROGRESS — design spec + plan done,<br/>NO CODE (branch pr-B-audience-config;<br/>plan doc untracked)<br/>⚠ plan refs dead prompt + nonexistent stage"]
        PRC["PR-C cap consolidation +<br/>reliability-tier propagation<br/>📋 not started"]
        DEAD["Dead-code removals<br/>✅ briefing_packet (2026-07-27)<br/>📋 _rebalance_categories · assemble Phase-1<br/>fallback · coverage_gaps"]
    end

    subgraph P2["Phase 2 — Substrate"]
        PRD["PR-D connection_hooks inverted index<br/>📋 REQ-SYN-04"]
        PRE["PR-E article clustering<br/>📋 REQ-SYN-05"]
    end

    subgraph P3["Phase 3 — Embedding capability"]
        P3PR["Fireworks /v1/embeddings ×2 call sites<br/>📋 gated on test-run evidence, not counts"]
    end

    subgraph P4["Phase 4 — Seams reconstruction"]
        PRG["PR-G extremity detection + calibrated middle 📋"]
        PRH["PR-H contextual grounding 📋 (only model-sensitive stage)"]
        PRI["PR-I divergence on new substrate + shallow-consensus join 📋"]
    end

    subgraph P5["Phase 5 — Smoke detector"]
        P5A["anomaly absorbs source_health + enrichment provenance 📋"]
        P5B["galaxy-brain + genre-confusion checks 📋"]
        P5C["domain_research keep/simplify/drop decision 📋"]
    end

    PR0 --> PRA
    PR0 --> PRB
    PR0 --> PRC
    PRA --> PRB
    PRB --> P2
    PRC --> P2
    DEAD --> P2
    P2 --> P3 --> P4 --> P5

    DONE{{"Daily delivery resumes<br/>(after Phase 4 or 5)"}}
    P4 --> DONE
    P5 --> DONE

    classDef merged fill:#d1e7dd,stroke:#0f5132;
    classDef active fill:#cfe2ff,stroke:#084298;
    classDef planned fill:#f0f0f0,stroke:#555;
    class PR0,PRA merged;
    class PRB active;
    class PRC,DEAD,PRD,PRE,P3PR,PRG,PRH,PRI,P5A,P5B,P5C planned;
```

## Exit criteria (from the epic)

1. **Zero deterministic overrides** — every Appendix A finding removed or
   explicitly bucketed "not doing on purpose" with a one-line reason.
   *Status: 7 removed (PR-A) · 5 deferred (PR-C/D/E) · 3 not-doing.*
2. **`config/audience.yaml` is the single edit point for personalization.**
   *Status: file exists, loaded by nothing — PR-B not coded.*

## Verification regime while paused

Phases 1–3 ship on spot-checked test-data runs (`--dry-run` over frozen or
fresh pulls), not production diff-matching. Conditional PR gates are decided
by **reasoning over inspected runs**, not production counts. New-vs-old paths
must be **feature-flagged** — note: no feature-flag mechanism exists in
config/code today (`sysml/TODO.md` O-08).
