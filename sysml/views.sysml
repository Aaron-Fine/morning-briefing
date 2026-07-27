/*
 * Morning Digest — Views, Viewpoints, and Concerns (SysML v2 textual notation)
 *
 * The concerns below frame the review findings (see sysml/TODO.md). Each view
 * exposes a slice of the model relevant to one concern. Mermaid renderings of
 * these views live in sysml/diagrams/ for immediate use.
 */

package MorningDigestViews {

    import MorningDigestRequirements::*;
    import MorningDigestArchitecture::*;
    import Views::*;

    /* ------------------------------------------------------------------ */
    /* STAKEHOLDERS                                                        */
    /* ------------------------------------------------------------------ */

    part def Owner {
        doc /* The single reader/maintainer of the digest ('Aaron' in current
             config — itself a personalization-hardcoding symptom). */
    }
    part def FutureMaintainer {
        doc /* Any agent or human resuming work after a gap; relies on docs
             and artifacts being truthful about the system's actual state. */
    }

    /* ------------------------------------------------------------------ */
    /* CONCERNS — review findings framed as stakeholder concerns           */
    /* ------------------------------------------------------------------ */

    concern c_delivery_paused {
        doc /* Daily delivery is intentionally suspended until Graph Epic
             Phase 4/5; verification relies on inspected test runs only. */
        stakeholder owner : Owner;
    }

    concern c_personalization_scattered {
        doc /* Priorities, voice, source attitudes, identity, and location are
             hardcoded across ~a dozen prompts/stages and two duplicate config
             blocks while config/audience.yaml sits loaded by nothing.
             Related: req_m_03, req_per_01..04. */
        stakeholder owner : Owner;
    }

    concern c_doc_drift {
        doc /* README, AGENTS.md, Dockerfile help text, and pipeline.py's
             load-dir probe describe seams/stage names that no longer exist —
             hazardous mid-refactor. */
        stakeholder maintainer : FutureMaintainer;
    }

    concern c_dead_cost {
        doc /* coverage_gaps consumes LLM tokens every run with no consumer;
             removal is queued but unexecuted. (briefing_packet, the second
             such stage, was removed 2026-07-27.) Related: req_bnd_04. */
        stakeholder owner : Owner;
    }

    concern c_observability_gap {
        doc /* PR-0's standalone run_metrics.json never shipped (metrics fold
             into run_meta.json); items_in unimplemented; Phase-1 keep/drop
             gates depend on this data. Related: req_qlt_03. */
        stakeholder maintainer : FutureMaintainer;
    }

    /* ------------------------------------------------------------------ */
    /* VIEWPOINTS                                                          */
    /* ------------------------------------------------------------------ */

    viewpoint def StructureViewpoint {
        doc /* How the pipeline decomposes into stages and what flows between
             them. */
        frame concern c_doc_drift;
        frame concern c_dead_cost;
    }

    viewpoint def RequirementsViewpoint {
        doc /* What the system must do and how well it currently does it. */
        frame concern c_delivery_paused;
        frame concern c_personalization_scattered;
        frame concern c_observability_gap;
    }

    viewpoint def FlowViewpoint {
        doc /* The daily run as an ordered action flow with artifact flows. */
        frame concern c_delivery_paused;
    }

    /* ------------------------------------------------------------------ */
    /* VIEWS — Mermaid renderings in sysml/diagrams/ mirror these          */
    /* ------------------------------------------------------------------ */

    view requirementsTree : RequirementsViewpoint {
        doc /* Full requirement set with statuses.
             Render: diagrams/requirements-tree.md */
        expose MorningDigestRequirements::**;
        render asTree;
    }

    view pipelineStructure : StructureViewpoint {
        doc /* The 15 stages with LLM/deterministic and critical/non-critical
             marking, plus the doomed stage.
             Render: diagrams/pipeline-flow.md */
        expose MorningDigestArchitecture::Pipeline::**;
        render asInterconnection;
    }

    view stageContracts : StructureViewpoint {
        doc /* Artifact items flowing between stage parts.
             Render: diagrams/stage-contracts.md */
        expose MorningDigestArchitecture::Pipeline::**;
        render asInterconnection;
    }

    view dailyRunFlow : FlowViewpoint {
        doc /* Succession of run actions for one daily execution.
             Render: diagrams/pipeline-flow.md */
        expose MorningDigestArchitecture::DailyRun::**;
        render asActionFlow;
    }

    view requirementAllocations : RequirementsViewpoint {
        doc /* Which stage parts satisfy which requirements. */
        expose MorningDigestArchitecture::Allocations::**;
        render asTree;
    }
}
