# Stage Contracts (render of `stageContracts` view)

The artifact items (context keys) flowing between stages. Every key is also
persisted to `output/artifacts/YYYY-MM-DD/<key>.json` by the orchestrator.

```mermaid
flowchart LR
    subgraph producers[" "]
        collect["collect"]
        enrich["enrich_articles"]
        compress["compress"]
        desks["analyze_domain"]
        prep["prepare_* stages"]
        seams["seams"]
        xdom["cross_domain"]
        gaps["~~coverage_gaps~~"]
        asm["assemble"]
        anom["anomaly"]
        send["send"]
    end

    collect -- "raw_sources, collect_diagnostics" --> enrich
    enrich -- "enriched_sources → promoted over raw_sources" --> compress
    compress -- "compressed_transcripts" --> desks
    enrich -- "enriched sources" --> desks
    desks -- "domain_analysis, perspective_framing" --> seams
    desks -- "domain_analysis" --> xdom
    seams -- "seam_data (+ seam_candidates, seam_annotations)" --> xdom
    desks -- "domain_analysis" --> gaps
    xdom -- "cross_domain_plan" --> gaps
    xdom -- "cross_domain_output" --> asm
    prep -- "calendar, weather+weather_html, spiritual, local_items" --> asm
    xdom -- "cross_domain_output" --> anom
    asm -- "html, digest_json, template_data" --> send
    anom -- "anomaly_report" --> log[(artifacts only)]
    gaps -- "coverage_gaps" --> hist[("coverage_gaps_history.jsonl")]

    classDef doomed fill:#f8d7da,stroke:#842029,stroke-dasharray: 5 5;
    class gaps doomed;
```

## Contract discipline (what's good)

- Every stage output key is declared in `pipeline.py::_STAGE_METADATA`
  (`artifact_key`, `context_keys`) and normalized by
  `morning_digest/contracts.py` — normalizers **never raise**; they emit
  `ContractIssue` lists logged via `_log_stage_observability`.
- Tag vocabulary has a single source of truth (`morning_digest/tags.py`) with
  contract tests pinning it across `validate.py`, `cross_domain`, `assemble`,
  `email_template` CSS, and desk configs (`tests/test_contracts.py`).
- Reserved metric keys (`llm_usage`, `override_counts`,
  `domain_research_metrics`) are popped before artifact persistence and folded
  into `run_meta.json` — they never leak into artifacts.

## Contract weaknesses

- The orchestrator context is a **union accumulator**: nothing enforces that a
  stage only reads its declared inputs; the contracts above are conventional,
  not typed (see `sysml/TODO.md` O-12).
- `seam_scan` is a pure alias of `seam_candidates` kept for back-compat;
  `seam_data` is a legacy projection — two compatibility shims to retire when
  consumers are confirmed gone.
