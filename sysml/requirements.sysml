/*
 * Morning Digest — Requirements (SysML v2 textual notation)
 *
 * Reverse-engineered from HEAD (branch pr-B-audience-config, 2026-06-07) and the
 * Graph-Shaped Substrate and Seams Reconstruction epic. Review date 2026-07-27.
 *
 * Status semantics:
 *   satisfied  — implemented, tested or verifiable today
 *   partial    — implemented but known gaps remain
 *   inProgress — active roadmap item with work started (plan/branch exists)
 *   planned    — committed roadmap item (named PR/phase), no code yet
 *   degraded   — works, but intentionally suspended or documentation-stale
 *   deferred   — consciously postponed within the epic
 *   dropped    — consciously rejected (epic "not doing" list)
 */

package MorningDigestRequirements {

    import ScalarValues::*;

    /* ------------------------------------------------------------------ */
    /* Status vocabulary and requirement categories                        */
    /* ------------------------------------------------------------------ */

    enum def ReqStatus {
        satisfied;
        partial;
        inProgress;
        planned;
        degraded;
        deferred;
        dropped;
    }

    requirement def DigestRequirement {
        attribute status : ReqStatus;
        attribute evidence : String;
        attribute verification : String;
    }

    requirement def MissionRequirement         :> DigestRequirement;
    requirement def CollectionRequirement      :> DigestRequirement;
    requirement def PreprocessingRequirement   :> DigestRequirement;
    requirement def AnalysisRequirement        :> DigestRequirement;
    requirement def SynthesisRequirement       :> DigestRequirement;
    requirement def BoundaryRequirement        :> DigestRequirement;
    requirement def PersonalizationRequirement :> DigestRequirement;
    requirement def QualityRequirement         :> DigestRequirement;
    requirement def DeliveryRequirement        :> DigestRequirement;
    requirement def OperabilityRequirement     :> DigestRequirement;

    /* ------------------------------------------------------------------ */
    /* MISSION                                                             */
    /* ------------------------------------------------------------------ */

    requirement req_m_01_daily_digest : MissionRequirement {
        doc /* The system shall generate a personalized morning briefing and
             deliver it by email once per day at the configured time
             (default 06:00 local, cron `0 6 * * *`). */
        attribute :>> status = ReqStatus::degraded;
        attribute :>> evidence =
            "Delivery suspended by choice pending Graph Epic Phase 4/5 "
            "(TODO.md 'Active plan'); scheduler intact in entrypoint.py.";
        attribute :>> verification =
            "entrypoint.py cron loop + send stage SMTP result; resume after "
            "seams reconstruction (Phase 4) or smoke detector (Phase 5).";
    }

    requirement req_m_02_content_breadth : MissionRequirement {
        doc /* The digest shall cover geopolitics, defense/space, AI/tech,
             energy/materials, culture/structural, science/biotech, and
             economics desks, plus local news, weather, calendar, markets,
             and a daily spiritual unit. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "8 desk configs in stages/analyze_domain.py::_DOMAIN_CONFIGS; "
            "prepare_* stages; sources/ modules.";
        attribute :>> verification =
            "tests/test_new_desks.py; dry-run inspection of last_digest.html.";
    }

    requirement req_m_03_single_audience_definition : MissionRequirement {
        doc /* Changing the digest's priorities, voice, source attitudes,
             identity, or location shall require editing exactly one file:
             config/audience.yaml. */
        attribute :>> status = ReqStatus::inProgress;
        attribute :>> evidence =
            "config/audience.yaml exists (populated draft) but is loaded by "
            "zero Python files; personalization is hardcoded across ~a dozen "
            "prompts/stages. PR-B plan: docs/plans/pr-B-audience-config.md.";
        attribute :>> verification =
            "PR-B Task 7: byte-diff rendered prompts against "
            "output/prompt_baseline/; full pytest+ruff green.";
    }

    requirement req_m_04_contested_and_connected_coverage : MissionRequirement {
        doc /* The digest shall surface contested framings, calibrated-middle
             positions, omitted context, and cross-desk connections — not
             merely summarize each desk's news. */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "Current seams detects 4 divergence types only (stages/seams.py); "
            "connection_hooks are produced but barely consumed "
            "(docs/exploration/lemongraph-seams-assessment.md §1).";
        attribute :>> verification =
            "Phase 4 (PR-G/H/I) editorial spot-checks: 'do these annotations "
            "feel useful' per epic verification section.";
    }

    /* ------------------------------------------------------------------ */
    /* COLLECTION                                                          */
    /* ------------------------------------------------------------------ */

    requirement req_col_01_multi_source_collection : CollectionRequirement {
        doc /* Each run shall collect all configured sources: 70+ categorized
             RSS feeds, YouTube analysis-channel transcripts (yt-dlp), weather
             (NWS primary, Open-Meteo fallback, AirNow AQI), Finnhub markets,
             space launches, holidays, economic calendar, Come Follow Me,
             local news, and misc interest feeds. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "stages/collect.py (12+ source fetches, ThreadPoolExecutor); "
            "config/sources.yaml (76 feeds in 20 categories).";
        attribute :>> verification =
            "tests/test_collect.py; --sources-only dump inspection; "
            "collect_diagnostics.json artifact.";
    }

    requirement req_col_02_source_health_lifecycle : CollectionRequirement {
        doc /* Each RSS source shall carry a health classification
             (active | low_frequency | enrichment_required | headline_radar |
             degraded | broken) that controls fetch/enrichment handling, and
             per-run health transitions shall be visible in artifacts. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "health: fields in config/sources.yaml (46 active / 12 low_frequency "
            "/ 11 enrichment_required / 4 headline_radar / 3 broken); "
            "scripts/source_health.py; source_health.json artifact.";
        attribute :>> verification = "tests/test_source_health.py.";
    }

    requirement req_col_03_input_sanitization : CollectionRequirement {
        doc /* All external content shall be sanitized before reaching any LLM
             prompt: injection-prefix/substring stripping, HTML stripping,
             structural escape mapping, and length caps. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "morning_digest/sanitize.py (Security Layer 1); applied in "
            "stages/collect.py::sanitize_all_sources.";
        attribute :>> verification = "tests/test_sanitize.py (50 tests).";
    }

    requirement req_col_04_graceful_source_degradation : CollectionRequirement {
        doc /* Failure of any individual source shall not fail the run;
             collect shall record per-source status and continue. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "collect.py per-source diagnostics {status, item_count, error}; "
            "default empty keys guaranteed (collect.py:254-267).";
        attribute :>> verification = "tests/test_collect.py.";
    }

    /* ------------------------------------------------------------------ */
    /* PREPROCESSING                                                       */
    /* ------------------------------------------------------------------ */

    requirement req_pre_01_canonical_summaries : PreprocessingRequirement {
        doc /* RSS items shall be normalized to one canonical sanitized
             summary per item, choosing best native RSS text first and
             fetching article HTML only per feed policy, with tiered fetch
             budgets, per-host rate limits, a 30-day cache, and fetch-failure
             backoff. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "stages/enrich_articles/ (run.py, canonical.py, fetch.py, "
            "scheduling.py); tier_caps in config/pipeline.yaml.";
        attribute :>> verification = "tests/test_enrich_articles.py.";
    }

    requirement req_pre_02_transcript_compression : PreprocessingRequirement {
        doc /* YouTube transcripts shall be pre-compressed to bounded
             summaries (~300–1200 words) in parallel, with deterministic
             truncation fallback on LLM failure. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence = "stages/compress.py (min 300 / max 1200 words).";
        attribute :>> verification = "tests/test_stages.py compress tests.";
    }

    /* ------------------------------------------------------------------ */
    /* ANALYSIS (desks + preparation)                                      */
    /* ------------------------------------------------------------------ */

    requirement req_anl_01_parallel_desk_analysis : AnalysisRequirement {
        doc /* Eight analysis desks (geopolitics_events, perspective,
             defense_space, ai_tech, energy_materials, culture_structural,
             science_biotech, econ) shall run in parallel, each producing
             schema-validated items with stable item_ids, desk-vocabulary
             tags, connection_hooks, source links, and source_depth. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "stages/analyze_domain.py::_DOMAIN_CONFIGS (8 desks) + "
            "ThreadPoolExecutor(analyze_desks=4); stable item_id hashing; "
            "morning_digest/contracts.py normalizers.";
        attribute :>> verification =
            "tests/test_analyze_domain.py, tests/test_new_desks.py.";
    }

    requirement req_anl_02_perspective_framing_candidates : AnalysisRequirement {
        doc /* A perspective mini-desk shall extract contested-framing and
             contrarian candidates from opinion/Substack sources and expose
             them separately from event desks. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "analyze_domain.py:907-942 pops 'perspective' desk output into "
            "perspective_framing.";
        attribute :>> verification = "tests/test_analyze_domain.py.";
    }

    requirement req_anl_03_bounded_domain_research : AnalysisRequirement {
        doc /* Desks may request bounded follow-up article fetches
             (max_requests_per_desk=1, max_requests_total=3) and re-run with
             the fetched material; the loop's value shall be measurable. */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "_run_domain_research in analyze_domain.py:1069; keep/simplify/drop "
            "decision deferred to Phase 5 informed by run metrics.";
        attribute :>> verification =
            "domain_research_metrics in run_meta.json (PR-0); Phase 5 decision.";
    }

    requirement req_anl_04_preparation_passes : AnalysisRequirement {
        doc /* Deterministic preparation stages shall produce calendar,
             email-safe weather HTML, spiritual weekly/daily units, and
             filtered local/regional news for the digest. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "stages/prepare_calendar.py, prepare_weather.py, "
            "prepare_spiritual_weekly.py, prepare_spiritual.py, "
            "prepare_local.py; modules/weather_display.py.";
        attribute :>> verification =
            "tests/test_prepare_*.py, test_weather_display.py (85 tests).";
    }

    /* ------------------------------------------------------------------ */
    /* SYNTHESIS                                                           */
    /* ------------------------------------------------------------------ */

    requirement req_syn_01_seam_annotations : SynthesisRequirement {
        doc /* The seams stage shall attach per-item divergence annotations
             (framing, selection, causal, magnitude) gated on ≥2 distinct
             sources with usable excerpts, keyed by stable item_id, and never
             fail the run. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "stages/seams.py (evidence gate _evidence_passes_gate; never-raise "
            "fallback); pipeline.yaml seams.turns.annotations.";
        attribute :>> verification =
            "tests/test_seams.py, tests/test_seam_annotations.py.";
    }

    requirement req_syn_02_two_turn_editor_synthesis : SynthesisRequirement {
        doc /* The cross_domain stage shall make editorial decisions in a
             planning turn (connections, deep-dive/worth-reading selection,
             rejected alternatives) and execute the plan in a second turn,
             producing at_a_glance, deep dives, and worth_reading. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "cross_domain/stage.py two-turn plan→execute; per-turn model "
            "overrides via pipeline.yaml cross_domain.turns.";
        attribute :>> verification = "tests/test_cross_domain_two_turn.py.";
    }

    requirement req_syn_03_selection_join : SynthesisRequirement {
        doc /* The execute turn shall emit only a selection of item_ids plus
             per-item cross_domain_notes; Python shall join headline, facts,
             analysis, links, connection_hooks, tag (from desk-of-origin),
             and tag_label (from tag). */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "cross_domain/parse.py::_join_at_a_glance (PR-A, merged 8e5f200).";
        attribute :>> verification = "tests/test_cross_domain.py join tests.";
    }

    requirement req_syn_04_hook_inverted_index : SynthesisRequirement {
        doc /* Cross-desk connection candidates shall be generated by
             querying inverted indexes over connection_hooks
             (entity/theme/policy/region/outlet → item_ids), not by asking the
             LLM to find connections across a full desk dump. */
        attribute :>> status = ReqStatus::planned;
        attribute :>> evidence = "Graph Epic PR-D (Phase 2); no code exists.";
        attribute :>> verification =
            "PR-D plan doc; index/candidate stats appended to run metrics.";
    }

    requirement req_syn_05_article_clustering : SynthesisRequirement {
        doc /* RSS items covering the same event shall be clustered
             (title-shingle Jaccard, later unioned with embedding cosine)
             before desk analysis, so wire-syndicated stories count once and
             source_depth reflects distinct clusters. */
        attribute :>> status = ReqStatus::planned;
        attribute :>> evidence = "Graph Epic PR-E (Phase 2); no code exists.";
        attribute :>> verification =
            "cluster_log.json diagnostic artifact; source_depth before/after "
            "in run metrics.";
    }

    requirement req_syn_06_shallow_consensus_join : SynthesisRequirement {
        doc /* When widely-reported source_depth coincides with a seam
             annotation on the same item, the digest shall mark the consensus
             shallow and render a badge. */
        attribute :>> status = ReqStatus::planned;
        attribute :>> evidence = "Graph Epic PR-I (Phase 4).";
        attribute :>> verification = "PR-I plan doc; render inspection.";
    }

    requirement req_syn_07_calibrated_middle_and_grounding : SynthesisRequirement {
        doc /* The pipeline shall synthesize calibrated-middle positions for
             bimodal clusters (while permitting 'one side is right') and
             supply falsifiable historical/structural context that daily
             reporting strips away. */
        attribute :>> status = ReqStatus::planned;
        attribute :>> evidence = "Graph Epic PR-G / PR-H (Phase 4).";
        attribute :>> verification = "Phase 4 editorial spot-checks.";
    }

    /* ------------------------------------------------------------------ */
    /* PYTHON / LLM BOUNDARY (epic operating principle)                    */
    /* ------------------------------------------------------------------ */

    requirement req_bnd_01_no_deterministic_overrides : BoundaryRequirement {
        doc /* Python may derive values, drop/truncate/reorder items, and
             validate schema — but shall never rewrite the semantic content
             of a field the LLM emitted. */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "PR-A removed Appendix A findings #1-#5, #10, #12 (merged 8e5f200); "
            "residuals: _ensure_primary_glance_coverage (PR-D), "
            "_recompute_source_depth (PR-E), per-outlet caps ×3 (PR-C).";
        attribute :>> verification =
            "override firing counts in run_meta.json must read zero across "
            "test runs; regex sweep for _normalize_*/_validate_* patterns.";
    }

    requirement req_bnd_02_no_manufactured_content : BoundaryRequirement {
        doc /* The pipeline shall not synthesize content where evidence does
             not support it — including manufactured fallback items when a
             desk comes up empty. The honest output is silence. */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "_rebalance_categories in analyze_domain.py:760 still manufactures "
            "fallback items (category_rebalance blocks still in "
            "config/pipeline.yaml desks); flagged for dead-code removal "
            "(TODO.md).";
        attribute :>> verification = "Removal PR; dry-run inspection.";
    }

    requirement req_bnd_03_code_is_the_cap : BoundaryRequirement {
        doc /* Quotas and caps shall be enforced in code only; prompts state
             ceilings ('up to N'), never exact quotas the code then fixes. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "PR-A Tasks 2-3: plan/execute/seam prompts relaxed; truncation in "
            "code is the cap.";
        attribute :>> verification = "tests/test_cross_domain.py quota tests.";
    }

    requirement req_bnd_04_diagnostic_stages_must_drive_action : BoundaryRequirement {
        doc /* A stage whose output is consumed by neither code nor humans
             shall be dropped; the consolidated smoke detector is the sole
             exception (pipeline self-check). */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "briefing_packet removed 2026-07-27 (stage, manifest, metadata, "
            "tests). coverage_gaps (LLM cost/run, artifacts-only) still in "
            "pipeline.yaml manifest; deletion listed in TODO.md Phase 1 but "
            "not executed.";
        attribute :>> verification = "Dead-code removal PR; manifest diff.";
    }

    /* ------------------------------------------------------------------ */
    /* PERSONALIZATION                                                     */
    /* ------------------------------------------------------------------ */

    requirement req_per_01_audience_yaml_loaded : PersonalizationRequirement {
        doc /* config/audience.yaml shall be loaded into a dedicated
             config['audience'] namespace and consumed by code. */
        attribute :>> status = ReqStatus::violated;
        attribute :>> evidence =
            "grep 'audience' across all *.py: zero matches; "
            "morning_digest/audience.py does not exist (PR-B Task 1-2).";
        attribute :>> verification =
            "tests/test_config.py::test_audience_loaded_under_namespace "
            "(specified in PR-B plan).";
    }

    requirement req_per_02_priority_tags_derived : PersonalizationRequirement {
        doc /* primary_tags / primary_domain_tags / primary_domains shall be
             derived from audience.yaml interest entries, with in-code
             defaults deleted. */
        attribute :>> status = ReqStatus::inProgress;
        attribute :>> evidence =
            "Today the same lists are duplicated in config/pipeline.yaml "
            "(cross_domain.at_a_glance.primary_tags AND anomaly.primary_tags) "
            "with in-code fallbacks; PR-B Task 2 derives them from interests.";
        attribute :>> verification = "tests/test_audience.py (specified).";
    }

    requirement req_per_03_single_location_source : PersonalizationRequirement {
        doc /* City/region/timezone shall be defined once (audience.yaml) and
             read by every stage and prompt that needs them. */
        attribute :>> status = ReqStatus::violated;
        attribute :>> evidence =
            "location: blocks exist in BOTH config/sources.yaml:1-6 and "
            "config/audience.yaml:62-65; PR-B Task 6 removes the duplicate.";
        attribute :>> verification =
            "grep for config['location'] readers repointed to "
            "audience.location(config).";
    }

    requirement req_per_04_voice_posture_threaded : PersonalizationRequirement {
        doc /* The voice posture and avoid-list shall live in audience.yaml
             and be substituted into every analysis/synthesis prompt. */
        attribute :>> status = ReqStatus::inProgress;
        attribute :>> evidence =
            "audience.yaml voice.posture text appears in zero prompts; prompts "
            "carry their own divergent voice blocks "
            "(cross_domain_execute.md:5-11, seam_annotations.md:60-65). "
            "PR-B Task 4.";
        attribute :>> verification =
            "PR-B Task 7 baseline byte-diff (decision: update posture to match "
            "current prompt voice first).";
    }

    /* ------------------------------------------------------------------ */
    /* QUALITY                                                             */
    /* ------------------------------------------------------------------ */

    requirement req_qlt_01_output_validation : QualityRequirement {
        doc /* LLM output shall be validated before rendering: URL allow-list
             against collected sources, HTML tag allow-list, and per-section
             schema checks; validation never raises. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "morning_digest/validate.py (Security Layer 3) + contracts.py.";
        attribute :>> verification = "tests/test_validate.py (84 tests).";
    }

    requirement req_qlt_02_anomaly_self_check : QualityRequirement {
        doc /* Post-assembly behavioral checks (category skew, source
             absence, unusual deep dives, length drift, repeated phrases)
             shall run each pipeline execution, exception-isolated. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence = "stages/anomaly.py (5 checks, each isolated).";
        attribute :>> verification =
            "tests/test_anomaly*.py; anomaly_report.json artifact.";
    }

    requirement req_qlt_03_run_observability : QualityRequirement {
        doc /* Each run shall emit a per-run observability record: per-stage
             model/tokens/latency/retries/cost, override firing counts,
             item-flow counts, and domain_research loop stats. */
        attribute :>> status = ReqStatus::partial;
        attribute :>> evidence =
            "PR-0 merged: metrics fold into run_meta.json (pipeline.py:313). "
            "Gaps: standalone run_metrics.json artifact never shipped; "
            "items_in unimplemented (pipeline.py:350 TODO).";
        attribute :>> verification = "tests/test_pr0_instrumentation.py.";
    }

    requirement req_qlt_04_prompt_baseline_diffing : QualityRequirement {
        doc /* Fully-rendered prompts shall be capturable
             (--capture-prompts) and byte-diffable against a committed
             baseline, so prompt-text refactors are mechanically verifiable. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "pipeline.py --capture-prompts → llm._capture_prompt; committed "
            "output/prompt_baseline/ (re-captured post-PR-A); "
            "docs/prompt-baseline-README.md.";
        attribute :>> verification = "PR-B Task 7 workflow.";
    }

    requirement req_qlt_05_test_and_lint_gate : QualityRequirement {
        doc /* The suite (1000+ tests incl. cross-module contract tests and
             ruff-as-test) shall pass inside Docker before merge. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "1021 test functions across 57 files, zero skips; "
            "tests/test_contracts.py, tests/test_lint.py; AGENTS.md Docker rule.";
        attribute :>> verification =
            "docker compose run --rm --no-deps morning-digest "
            "python -m pytest tests/ -v --tb=short.";
    }

    /* ------------------------------------------------------------------ */
    /* DELIVERY                                                            */
    /* ------------------------------------------------------------------ */

    requirement req_del_01_email_safe_rendering : DeliveryRequirement {
        doc /* The digest shall render as HTML that survives Gmail-class
             sanitizers: table layout, inline styles, CSS custom properties
             with hardcoded light fallbacks, no SVG/absolute positioning. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "templates/email_template.py + digest.css (--tag-* vars for all "
            "12 tags); modules/weather_display.py design notes.";
        attribute :>> verification =
            "tests/test_email_template.py; tests/test_contracts.py tag-CSS sync.";
    }

    requirement req_del_02_smtp_delivery_with_failure_notice : DeliveryRequirement {
        doc /* Delivery shall use SMTP STARTTLS with env-var credentials;
             on pipeline failure a plain-text failure notification shall be
             sent instead of silence. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence = "stages/send.py:70-103.";
        attribute :>> verification = "tests/test_send.py.";
    }

    requirement req_del_03_scheduled_execution : DeliveryRequirement {
        doc /* The container shall run the pipeline daily per schedule.cron,
             with a 30-minute retry that does not mark the day done on
             failure. */
        attribute :>> status = ReqStatus::degraded;
        attribute :>> evidence =
            "entrypoint.py scheduler works but daily delivery intentionally "
            "paused (TODO.md active plan).";
        attribute :>> verification = "tests/test_entrypoint.py.";
    }

    /* ------------------------------------------------------------------ */
    /* OPERABILITY                                                         */
    /* ------------------------------------------------------------------ */

    requirement req_ops_01_docker_only_environment : OperabilityRequirement {
        doc /* All runtime dependencies (yt-dlp, Python packages, browser
             fetch) shall exist only inside the Docker image; the container
             runs non-root with a healthcheck. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "Dockerfile (USER app, HEALTHCHECK, crawl4ai-setup); AGENTS.md.";
        attribute :>> verification = "docker compose build; tests run inside.";
    }

    requirement req_ops_02_artifacts_and_stage_resumption : OperabilityRequirement {
        doc /* Every stage output shall persist as a dated JSON artifact, and
             the pipeline shall support re-running from any stage
             (--stage) and reusing a same-day plan (--from-plan). */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "pipeline.py artifact save/load + _find_most_recent_artifact_dir; "
            "--stage/--from-plan flags.";
        attribute :>> verification = "tests/test_pipeline_advanced.py.";
    }

    requirement req_ops_03_retention : OperabilityRequirement {
        doc /* Artifacts and rendered HTML older than 30 days shall be
             pruned; logs rotate daily with 30 backups. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence =
            "pipeline.py::_prune_artifacts(keep_days=30); "
            "TimedRotatingFileHandler(backupCount=30).";
        attribute :>> verification = "tests/test_pipeline.py prune tests.";
    }

    requirement req_ops_04_inspection_modes : OperabilityRequirement {
        doc /* The pipeline shall support --dry-run (no email) and
             --sources-only (collect + dump, no LLM) modes for inspection. */
        attribute :>> status = ReqStatus::satisfied;
        attribute :>> evidence = "pipeline.py:760-764, 887-894; README.";
        attribute :>> verification = "Manual run commands in README.";
    }
}
