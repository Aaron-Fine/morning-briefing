/*
 * Morning Digest — Architecture (SysML v2 textual notation)
 *
 * Models the 15-stage pipeline as implemented (briefing_packet removed
 * 2026-07-27; coverage_gaps remains slated for deletion):
 *   - item defs for the artifacts that flow between stages (context keys)
 *   - part defs for stages with their input/output ports
 *   - the Pipeline composite with data connections
 *   - the DailyRun action flow (successions)
 *   - allocations (satisfy) from stage parts to requirements
 *
 * Stage order and criticality come from config/pipeline.yaml and
 * pipeline.py::_STAGE_METADATA. LLM model assignments are per-stage from
 * config/pipeline.yaml (defaults minimax-m2p7 light / kimi-k2p6 heavy).
 */

package MorningDigestArchitecture {

    import ScalarValues::*;
    import MorningDigestRequirements::*;

    /* ------------------------------------------------------------------ */
    /* ITEMS — artifacts flowing between stages (context keys)             */
    /* ------------------------------------------------------------------ */

    item def RawSources {
        doc /* collect: all fetched source data, sanitized (Security L1).
             Context key: raw_sources. */
    }
    item def CollectDiagnostics {
        doc /* Per-source status/count/elapsed. Context key: collect_diagnostics. */
    }
    item def EnrichedSources {
        doc /* enrich_articles: raw_sources with canonical sanitized summaries.
             Context key: enriched_sources (promoted over raw_sources). */
    }
    item def CompressedTranscripts {
        doc /* compress: YouTube transcripts reduced to bounded summaries.
             Context key: compressed_transcripts. */
    }
    item def DomainAnalysis {
        doc /* analyze_domain: per-desk schema-validated items (item_id, tag,
             facts, analysis, links, connection_hooks, source_depth).
             Context key: domain_analysis. */
    }
    item def PerspectiveFraming {
        doc /* analyze_domain: contested-framing candidates from the
             perspective mini-desk. Context key: perspective_framing. */
    }
    item def CalendarData        { doc /* prepare_calendar. Key: calendar. */ }
    item def WeatherHtml         { doc /* prepare_weather. Keys: weather, weather_html. */ }
    item def SpiritualWeekly     { doc /* prepare_spiritual_weekly. Key: spiritual_weekly. */ }
    item def SpiritualDaily      { doc /* prepare_spiritual. Key: spiritual. */ }
    item def LocalItems          { doc /* prepare_local. Keys: local_items, regional_items. */ }
    item def SeamCandidates {
        doc /* seams: derived candidate artifact (also aliased as seam_scan).
             Keys: seam_candidates, seam_scan. */
    }
    item def SeamAnnotations {
        doc /* seams: per-item divergence annotations with pipeline-supplied
             evidence links. Key: seam_annotations. */
    }
    item def SeamData {
        doc /* seams: legacy projection for downstream consumers. Key: seam_data. */
    }
    item def CrossDomainPlan {
        doc /* cross_domain Turn 1: editorial decisions (connections, deep-dive
             and worth-reading selection, rejected alternatives).
             Key: cross_domain_plan. */
    }
    item def CrossDomainOutput {
        doc /* cross_domain Turn 2: at_a_glance (selection-join), deep_dives,
             worth_reading. Key: cross_domain_output. */
    }
    item def CoverageGaps {
        doc /* coverage_gaps: diagnostic blind-spot report, artifacts-only.
             DOOMED: stage slated for deletion (Graph Epic Phase 1). */
    }
    item def DigestHtml {
        doc /* assemble: rendered email-safe HTML. Key: html (+ digest_json,
             template_data). */
    }
    item def AnomalyReport       { doc /* anomaly: 5 behavioral checks. Key: anomaly_report. */ }
    item def SendResult          { doc /* send: {success, timestamp}. Key: send_result. */ }
    item def RunMeta {
        doc /* Orchestrator: timings, stage failures, PR-0 metrics fold
             (per-stage usage/cost, override counts, item flow).
             output/artifacts/YYYY-MM-DD/run_meta.json. */
    }

    /* ------------------------------------------------------------------ */
    /* PARTS — stages                                                      */
    /* ------------------------------------------------------------------ */

    part def Stage {
        attribute critical : Boolean;
        attribute llmStage : Boolean;
        attribute removalPlanned : Boolean = false;
    }

    part def CollectStage :> Stage {
        doc /* Fetches 12+ sources; sanitizes (Security L1). Critical. */
        port out_sources { out item raw : RawSources; out item diag : CollectDiagnostics; }
    }
    part def EnrichArticlesStage :> Stage {
        doc /* Canonical summaries; tiered fetch budgets; 30d cache. LLM assist. */
        port in_sources { in item raw : RawSources; }
        port out_enriched { out item enriched : EnrichedSources; }
    }
    part def CompressStage :> Stage {
        doc /* YouTube transcript compression (minimax-m2p7). */
        port in_sources { in item raw : RawSources; }
        port out_compressed { out item transcripts : CompressedTranscripts; }
    }
    part def AnalyzeDomainStage :> Stage {
        doc /* 8 desks in parallel (kimi-k2p6); perspective mini-desk; optional
             bounded research loop; untrusted-source delimiting (Security L2).
             Critical. */
        port in_enriched { in item enriched : EnrichedSources; }
        port in_compressed { in item transcripts : CompressedTranscripts; }
        port out_analysis { out item analysis : DomainAnalysis; out item framing : PerspectiveFraming; }
    }
    part def PrepareCalendarStage :> Stage {
        doc /* Merges holidays/church/econ/launches; chronological cap. Critical. */
        port in_sources { in item raw : RawSources; }
        port out_calendar { out item cal : CalendarData; }
    }
    part def PrepareWeatherStage :> Stage {
        doc /* Email-safe weather chart (Gmail-safe table layout). */
        port in_sources { in item raw : RawSources; }
        port out_weather { out item wx : WeatherHtml; }
    }
    part def PrepareSpiritualWeeklyStage :> Stage {
        doc /* Durable weekly study artifact (kimi-k2p6 fallback generation). */
        port out_weekly { out item weekly : SpiritualWeekly; }
    }
    part def PrepareSpiritualStage :> Stage {
        doc /* Selects today's daily unit from the weekly artifact (no LLM). */
        port in_sources { in item raw : RawSources; }
        port out_daily { out item daily : SpiritualDaily; }
    }
    part def PrepareLocalStage :> Stage {
        doc /* Filters Cache-Valley-local and regional-west items. */
        port in_sources { in item raw : RawSources; }
        port out_local { out item local : LocalItems; }
    }
    part def SeamsStage :> Stage {
        doc /* Per-item divergence annotations, ≥2-source evidence gate
             (kimi-k2p6, single 'annotations' turn). Never raises. */
        port in_analysis { in item analysis : DomainAnalysis; in item framing : PerspectiveFraming; }
        port in_sources { in item raw : RawSources; }
        port out_seams { out item candidates : SeamCandidates; out item annotations : SeamAnnotations; out item legacy : SeamData; }
    }
    part def CrossDomainStage :> Stage {
        doc /* Editor-in-chief two-turn synthesis plan→execute (kimi-k2p6,
             per-turn overrides); selection-join in parse. Critical. */
        port in_analysis { in item analysis : DomainAnalysis; }
        port in_seams { in item legacy : SeamData; }
        port out_synthesis { out item plan : CrossDomainPlan; out item output : CrossDomainOutput; }
    }
    part def CoverageGapsStage :> Stage {
        doc /* Diagnostic blind-spot detection (minimax-m2p7). Artifacts-only,
             no consumer. DOOMED (epic dead-code removals). */
        port in_analysis { in item analysis : DomainAnalysis; in item plan : CrossDomainPlan; }
        port out_gaps { out item gaps : CoverageGaps; }
    }
    part def AssembleStage :> Stage {
        doc /* Renders HTML from cross_domain_output; per-outlet source caps;
             inline seam annotation per glance item; Security L4. Critical. */
        port in_all { in item output : CrossDomainOutput; }
        port out_html { out item html : DigestHtml; }
    }
    part def AnomalyStage :> Stage {
        doc /* 5 post-assembly behavioral checks (Security L5), exception-isolated. */
        port in_output { in item output : CrossDomainOutput; }
        port out_report { out item report : AnomalyReport; }
    }
    part def SendStage :> Stage {
        doc /* SMTP STARTTLS delivery + failure notification. Critical. */
        port in_html { in item html : DigestHtml; }
        port out_result { out item result : SendResult; }
    }

    /* ------------------------------------------------------------------ */
    /* PIPELINE composite                                                  */
    /* ------------------------------------------------------------------ */

    part def Pipeline {
        doc /* The staged orchestrator (pipeline.py). Stage order comes from
             config/pipeline.yaml pipeline.stages; context is a union
             accumulator; every output key persists as a dated artifact. */

        part collect               : CollectStage;
        part enrich_articles       : EnrichArticlesStage;
        part compress              : CompressStage;
        part analyze_domain        : AnalyzeDomainStage;
        part prepare_calendar      : PrepareCalendarStage;
        part prepare_weather       : PrepareWeatherStage;
        part prepare_spiritual_weekly : PrepareSpiritualWeeklyStage;
        part prepare_spiritual     : PrepareSpiritualStage;
        part prepare_local         : PrepareLocalStage;
        part seams                 : SeamsStage;
        part cross_domain          : CrossDomainStage;
        part coverage_gaps         : CoverageGapsStage;
        part assemble              : AssembleStage;
        part anomaly               : AnomalyStage;
        part send                  : SendStage;

        flow collect.out_sources.raw to enrich_articles.in_sources.raw;
        flow enrich_articles.out_enriched.enriched to analyze_domain.in_enriched.enriched;
        flow compress.out_compressed.transcripts to analyze_domain.in_compressed.transcripts;
        flow analyze_domain.out_analysis.analysis to seams.in_analysis.analysis;
        flow analyze_domain.out_analysis.framing to seams.in_analysis.framing;
        flow seams.out_seams.legacy to cross_domain.in_seams.legacy;
        flow analyze_domain.out_analysis.analysis to cross_domain.in_analysis.analysis;
        flow cross_domain.out_synthesis.output to assemble.in_all.output;
        flow cross_domain.out_synthesis.output to anomaly.in_output.output;
        flow assemble.out_html.html to send.in_html.html;
    }

    part pipeline : Pipeline {
        attribute :>> collect.llmStage = false;
        attribute :>> collect.critical = true;
        attribute :>> enrich_articles.llmStage = true;
        attribute :>> enrich_articles.critical = false;
        attribute :>> compress.llmStage = true;
        attribute :>> compress.critical = false;
        attribute :>> analyze_domain.llmStage = true;
        attribute :>> analyze_domain.critical = true;
        attribute :>> prepare_calendar.critical = true;
        attribute :>> prepare_weather.critical = false;
        attribute :>> prepare_spiritual_weekly.llmStage = true;
        attribute :>> prepare_spiritual.critical = false;
        attribute :>> prepare_local.critical = false;
        attribute :>> seams.llmStage = true;
        attribute :>> seams.critical = false;
        attribute :>> cross_domain.llmStage = true;
        attribute :>> cross_domain.critical = true;
        attribute :>> coverage_gaps.llmStage = true;
        attribute :>> coverage_gaps.critical = false;
        attribute :>> coverage_gaps.removalPlanned = true;
        attribute :>> assemble.critical = true;
        attribute :>> anomaly.critical = false;
        attribute :>> send.critical = true;
    }

    /* ------------------------------------------------------------------ */
    /* ACTION FLOW — a daily run                                           */
    /* ------------------------------------------------------------------ */

    action def DailyRun {
        doc /* Stage succession for one pipeline run. prepare_* run after
             analyze_domain per manifest order (they are independent of it;
             the orchestrator is sequential, desks are the parallel unit). */

        action runCollect : Collect {
            out item raw_sources : RawSources;
        }
        then action runEnrich : EnrichArticles {
            in item raw_sources : RawSources;
            out item enriched : EnrichedSources;
        }
        then action runCompress : Compress {
            out item transcripts : CompressedTranscripts;
        }
        then action runDesks : AnalyzeDomains {
            in item enriched : EnrichedSources;
            in item transcripts : CompressedTranscripts;
            out item analysis : DomainAnalysis;
        }
        then action runPrepare : PrepareAll {
            out item cal : CalendarData;
            out item wx : WeatherHtml;
            out item weekly : SpiritualWeekly;
            out item daily : SpiritualDaily;
            out item local : LocalItems;
        }
        then action runSeams : DetectSeams {
            in item analysis : DomainAnalysis;
            out item seams : SeamAnnotations;
        }
        then action runSynthesis : CrossDomainSynthesize {
            in item analysis : DomainAnalysis;
            out item plan : CrossDomainPlan;
            out item output : CrossDomainOutput;
        }
        then action runAssemble : Assemble {
            in item output : CrossDomainOutput;
            out item html : DigestHtml;
        }
        then action runAnomaly : CheckAnomalies {
            out item report : AnomalyReport;
        }
        then action runSend : Send {
            in item html : DigestHtml;
            out item result : SendResult;
        }

        flow runCollect.raw_sources to runEnrich.raw_sources;
        flow runEnrich.enriched to runDesks.enriched;
        flow runCompress.transcripts to runDesks.transcripts;
        flow runDesks.analysis to runSeams.analysis;
        flow runDesks.analysis to runSynthesis.analysis;
        flow runSynthesis.output to runAssemble.output;
        flow runAssemble.html to runSend.html;
    }

    action def Collect;
    action def EnrichArticles;
    action def Compress;
    action def AnalyzeDomains;
    action def PrepareAll;
    action def DetectSeams;
    action def CrossDomainSynthesize;
    action def Assemble;
    action def CheckAnomalies;
    action def Send;

    /* ------------------------------------------------------------------ */
    /* ALLOCATIONS — stages satisfy requirements                           */
    /* ------------------------------------------------------------------ */

    package Allocations {
        satisfy req_col_01_multi_source_collection by Pipeline::collect;
        satisfy req_col_03_input_sanitization by Pipeline::collect;
        satisfy req_col_04_graceful_source_degradation by Pipeline::collect;
        satisfy req_pre_01_canonical_summaries by Pipeline::enrich_articles;
        satisfy req_pre_02_transcript_compression by Pipeline::compress;
        satisfy req_anl_01_parallel_desk_analysis by Pipeline::analyze_domain;
        satisfy req_anl_02_perspective_framing_candidates by Pipeline::analyze_domain;
        satisfy req_anl_03_bounded_domain_research by Pipeline::analyze_domain;
        satisfy req_anl_04_preparation_passes by Pipeline::prepare_calendar;
        satisfy req_anl_04_preparation_passes by Pipeline::prepare_weather;
        satisfy req_anl_04_preparation_passes by Pipeline::prepare_spiritual;
        satisfy req_anl_04_preparation_passes by Pipeline::prepare_local;
        satisfy req_syn_01_seam_annotations by Pipeline::seams;
        satisfy req_syn_02_two_turn_editor_synthesis by Pipeline::cross_domain;
        satisfy req_syn_03_selection_join by Pipeline::cross_domain;
        satisfy req_qlt_02_anomaly_self_check by Pipeline::anomaly;
        satisfy req_del_01_email_safe_rendering by Pipeline::assemble;
        satisfy req_del_02_smtp_delivery_with_failure_notice by Pipeline::send;
        satisfy req_del_03_scheduled_execution by Pipeline::send;
    }
}
