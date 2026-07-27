# Requirements Tree (render of `requirementsTree` view)

Statuses: ✅ satisfied · 🟡 partial · 🔵 in-progress · 📋 planned · 🟠 degraded · 🔴 violated · ⏸️ deferred · ⛔ dropped

```mermaid
flowchart TD
    ROOT[Morning Digest<br/>Requirements]

    ROOT --> M[Mission]
    M --> M01["REQ-M-01 Daily digest delivery 🟠"]
    M --> M02["REQ-M-02 Content breadth ✅"]
    M --> M03["REQ-M-03 Single audience definition 🔵"]
    M --> M04["REQ-M-04 Contested + connected coverage 🟡"]

    ROOT --> COL[Collection]
    COL --> C01["REQ-COL-01 Multi-source collection ✅"]
    COL --> C02["REQ-COL-02 Source health lifecycle ✅"]
    COL --> C03["REQ-COL-03 Input sanitization ✅"]
    COL --> C04["REQ-COL-04 Graceful source degradation ✅"]

    ROOT --> PRE[Preprocessing]
    PRE --> P01["REQ-PRE-01 Canonical summaries ✅"]
    PRE --> P02["REQ-PRE-02 Transcript compression ✅"]

    ROOT --> ANL[Analysis]
    ANL --> A01["REQ-ANL-01 Parallel desk analysis ×8 ✅"]
    ANL --> A02["REQ-ANL-02 Perspective framing candidates ✅"]
    ANL --> A03["REQ-ANL-03 Bounded domain research 🟡"]
    ANL --> A04["REQ-ANL-04 Preparation passes ✅"]

    ROOT --> SYN[Synthesis]
    SYN --> S01["REQ-SYN-01 Seam annotations ✅"]
    SYN --> S02["REQ-SYN-02 Two-turn editor synthesis ✅"]
    SYN --> S03["REQ-SYN-03 Selection-join ✅ PR-A"]
    SYN --> S04["REQ-SYN-04 Hook inverted index 📋 PR-D"]
    SYN --> S05["REQ-SYN-05 Article clustering 📋 PR-E"]
    SYN --> S06["REQ-SYN-06 Shallow-consensus join 📋 PR-I"]
    SYN --> S07["REQ-SYN-07 Calibrated middle + grounding 📋 PR-G/H"]

    ROOT --> BND[Python/LLM Boundary]
    BND --> B01["REQ-BND-01 No deterministic overrides 🟡 PR-A done, PR-C/D/E left"]
    BND --> B02["REQ-BND-02 No manufactured content 🟡 _rebalance_categories lives"]
    BND --> B03["REQ-BND-03 Code is the cap ✅ PR-A"]
    BND --> B04["REQ-BND-04 Diagnostic stages drive action 🟡 2 doomed stages run"]

    ROOT --> PER[Personalization]
    PER --> PE01["REQ-PER-01 audience.yaml loaded 🔴"]
    PER --> PE02["REQ-PER-02 Priority tags derived 🔵"]
    PER --> PE03["REQ-PER-03 Single location source 🔴"]
    PER --> PE04["REQ-PER-04 Voice posture threaded 🔵"]

    ROOT --> QLT[Quality]
    QLT --> Q01["REQ-QLT-01 Output validation ✅"]
    QLT --> Q02["REQ-QLT-02 Anomaly self-check ✅"]
    QLT --> Q03["REQ-QLT-03 Run observability 🟡"]
    QLT --> Q04["REQ-QLT-04 Prompt baseline diffing ✅"]
    QLT --> Q05["REQ-QLT-05 Test + lint gate ✅ 1021 tests"]

    ROOT --> DEL[Delivery]
    DEL --> D01["REQ-DEL-01 Email-safe rendering ✅"]
    DEL --> D02["REQ-DEL-02 SMTP + failure notice ✅"]
    DEL --> D03["REQ-DEL-03 Scheduled execution 🟠 paused"]

    ROOT --> OPS[Operability]
    OPS --> O01["REQ-OPS-01 Docker-only environment ✅"]
    OPS --> O02["REQ-OPS-02 Artifacts + stage resumption ✅"]
    OPS --> O03["REQ-OPS-03 30-day retention ✅"]
    OPS --> O04["REQ-OPS-04 Dry-run / sources-only modes ✅"]

    classDef violated fill:#f8d7da,stroke:#842029;
    classDef partial fill:#fff3cd,stroke:#664d03;
    PE01:::violated
    PE03:::violated
    B01:::partial
    B02:::partial
    B04:::partial
    A03:::partial
    M04:::partial
    Q03:::partial
```
