# Pipeline Flow (render of `pipelineStructure` / `dailyRunFlow` views)

Stage order from `config/pipeline.yaml` (15 stages; `briefing_packet` removed
2026-07-27). Markings:

- 🤖 LLM stage (model in parentheses) · ⚙️ deterministic
- **Bold border** = critical stage (failure aborts run) · thin = non-critical (fails soft)
- ~~Strike~~ = doomed stage (Graph Epic Phase 1 dead-code removals, still in manifest)

```mermaid
flowchart TD
    collect["collect ⚙️<br/><b>CRITICAL</b> · sanitize L1"]
    enrich["enrich_articles 🤖 minimax-m2p7<br/>canonical summaries + tiered fetch budgets"]
    compress["compress 🤖 minimax-m2p7<br/>YouTube transcripts → bounded summaries"]
    desks["analyze_domain 🤖 kimi-k2p6<br/><b>CRITICAL</b> · 8 desks parallel ×4 workers<br/>untrusted-source delimiting L2"]
    cal["prepare_calendar ⚙️<br/><b>CRITICAL</b>"]
    wx["prepare_weather ⚙️<br/>Gmail-safe HTML chart"]
    spw["prepare_spiritual_weekly 🤖 kimi-k2p6<br/>durable weekly artifact"]
    spd["prepare_spiritual ⚙️<br/>daily unit select (no LLM)"]
    loc["prepare_local ⚙️"]
    seams["seams 🤖 kimi-k2p6<br/>per-item annotations · ≥2-source gate<br/>never raises"]
    xdom["cross_domain 🤖 kimi-k2p6<br/><b>CRITICAL</b> · two-turn plan → execute<br/>selection-join parse"]
    gaps["~~coverage_gaps~~ 🤖 minimax-m2p7<br/>DOOMED: artifacts-only, no consumer"]
    asm["assemble ⚙️<br/><b>CRITICAL</b> · source caps · seam inline<br/>Jinja autoescape L4"]
    anom["anomaly ⚙️<br/>5 behavioral checks L5, isolated"]
    send["send ⚙️<br/><b>CRITICAL</b> · SMTP + failure notice"]

    collect --> enrich --> compress --> desks
    desks --> cal --> wx --> spw --> spd --> loc --> seams --> xdom --> gaps --> asm --> anom --> send

    classDef llm fill:#e7f1ff,stroke:#084298;
    classDef det fill:#f0f0f0,stroke:#555;
    classDef doomed fill:#f8d7da,stroke:#842029,stroke-dasharray: 5 5;
    class enrich,compress,desks,spw,seams,xdom llm;
    class collect,cal,wx,spd,loc,asm,anom,send det;
    class gaps doomed;
```

## Notes

- The orchestrator is **sequential** across stages; only desk analysis,
  enrichment fetches, and compressions parallelize internally
  (`ThreadPoolExecutor`, `pipeline.concurrency.*`).
- `prepare_*` stages are manifest-ordered after `analyze_domain` but depend
  only on `raw_sources` — an easy parallelization target that the epic does
  **not** pursue (operating rule: keep it stupidly simple).
- Per-turn model overrides exist for `seams.turns.annotations` and
  `cross_domain.turns.{plan,execute}` (`config/pipeline.yaml`).
- Docs claiming seams is a "two-turn scan → synthesis" stage are **stale** —
  it is a single annotation turn whose `seam_candidates` artifact is *derived
  from* the annotations (see `sysml/TODO.md` B-06).
