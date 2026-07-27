# Personalization Map — PR-B threading scope vs. current reality

`config/audience.yaml` (exists, populated, **loaded by nothing**) and where its
values must flow per `docs/plans/pr-B-audience-config.md`. Red edges = drift or
dead config found during this review.

```mermaid
flowchart TD
    AUD["config/audience.yaml<br/><i>the intended single edit point</i><br/>⚠ zero Python readers today"]

    AUD -->|interests → derive primary_tags /<br/>primary_domain_tags / primary_domains| TAGS["morning_digest/audience.py<br/>(TO CREATE) deriver"]
    TAGS --> XD["cross_domain/parse.py<br/>_primary_glance_tags / _primary_domain_tags<br/>(currently: pipeline.yaml + in-code defaults)"]
    TAGS --> ANOM["stages/anomaly.py<br/>(currently: pipeline.yaml + _DEFAULT_*<br/>+ tertiary + headline-keyword fallback)"]

    AUD -->|voice.posture + voice.avoid<br/>$voice_posture / $voice_avoid| P1["prompts/analyze_domain_system.md"]
    AUD -->|voice| P2["prompts/cross_domain_plan.md"]
    AUD -->|voice| P3["prompts/cross_domain_execute.md"]
    AUD -->|voice| P4["prompts/seam_annotations.md"]
    AUD -->|voice| P5["prompts/perspective_system.md<br/>⚠ DEAD FILE — no loader exists;<br/>PR-B plan treats it as live"]

    AUD -->|identity.owner / digest_name<br/>$owner / $digest_name| P1
    AUD -->|identity| P2
    AUD -->|identity| P3

    AUD -->|source_attitudes.consensus_handling<br/>$consensus_handling| P4
    AUD -->|source_attitudes.reliability_weighting| STAGES["analyze_domain.py / seams.py<br/>(repoint readers)"]

    AUD -->|location (city/region/timezone)| LOC["stages: analyze_domain,<br/>prepare_calendar, prepare_local"]
    AUD -->|spiritual.* + location| SP["prepare_spiritual_weekly.py<br/>(module-level loads → per-call render)"]

    DEAD1["config/sources.yaml location: block<br/>⚠ DUPLICATE of audience.yaml<br/>(PR-B Task 6 removes)"] -.drift.-> AUD
    DEAD2["config/delivery.yaml topics:<br/>⚠ DEAD CONFIG — no Python reader,<br/>yet README claims it steers selection"] -.drift.-> AUD
    DEAD3["config/pipeline.yaml<br/>cross_domain.at_a_glance.primary_tags<br/>+ anomaly.primary_tags (duplicated lists)"] -.drift.-> TAGS
    DEAD4["prompts/cross_domain_system.md<br/>dead single-turn prompt<br/>(PR-B Task 3 deletes)"] -.drift.-> P2

    classDef dead fill:#f8d7da,stroke:#842029,stroke-dasharray: 5 5;
    class P5,DEAD1,DEAD2,DEAD3,DEAD4 dead;
```

## Hardcoded literals found in prompts (PR-B must replace)

| Literal | Where |
|---|---|
| "Aaron's Morning Digest" | `analyze_domain_system.md:1`, `cross_domain_plan.md:1`, `cross_domain_execute.md:1`, `seam_annotations.md:1`, `cross_domain_system.md:1` (dead), `prepare_spiritual_weekly.md:1` |
| "seven event-analysis desks" roster | `cross_domain_plan.md:1`, `cross_domain_execute.md:1`, `coverage_gaps.md:4` (deletion-bound), `cross_domain_system.md:1` (dead) |
| "Aaron's primary interests: defense/space technology, AI and national security, geopolitical shifts affecting US posture" | `cross_domain_plan.md:24`, `cross_domain_system.md:24` (dead) |
| "30 days" source-material window | `analyze_domain_system.md:11`, `cross_domain_plan.md:78`, `cross_domain_execute.md:85`, `seam_annotations.md:76` — must read `enrich_articles.cache_ttl_days` |
| "2026" | `generate_spiritual_weekly_guide.md:46` → `$current_year` |
| "A practicing Latter-day Saint in Utah" | `generate_spiritual_weekly_guide.md:53` → `spiritual.audience_descriptor` |
| "briefer for Aaron" + "four specialist desks" | `chat_briefer_prompt.md:3,12` — external-only prompt, drifted, deletion-bound |

## Verification gate

PR-B is correct only if the fully-rendered prompts at today's `audience.yaml`
values **byte-match** `output/prompt_baseline/` (re-captured post-PR-A), per
`docs/prompt-baseline-README.md`. Turn-2 cross_domain prompts additionally need
the pinned Turn-1 response workflow (PR-B plan Task 7).
