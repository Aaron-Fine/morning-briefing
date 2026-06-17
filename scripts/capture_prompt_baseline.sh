#!/usr/bin/env bash
# Capture the PR-B rendered-prompt baseline against the pinned fixture.
#
# Produces output/prompt_baseline/ containing only DETERMINISTIC prompts —
# each one byte-reproducible from the committed fixture plus the repo's
# prompt templates:
#
#   analyze_domain__NN.txt           desk prompts        (run A)
#   prepare_spiritual_weekly__NN.txt weekly guide prompt (run A, if it fires)
#   seams__01.txt                    seam scan prompt    (run B)
#   cross_domain__01.txt             editor plan prompt  (run C)
#
# Three runs are required because each LLM stage's prompt must be rendered
# from FROZEN upstream artifacts, not from a fresh LLM response produced
# earlier in the same run:
#   run A: --stage analyze_domain  (desk prompts from frozen sources)
#   run B: --stage seams           (scan prompt from frozen domain_analysis)
#   run C: --stage cross_domain    (plan prompt from frozen seam_data)
# Turn-2 prompts (seam synthesis, cross_domain execute) embed a same-run LLM
# response and are inherently non-reproducible; they are not kept.
#
# The fixture dir is committed (git add -f) at output/artifacts/baseline-fixture/.
# The previous-day cross_domain_output is part of the pinned input: it is
# staged into yesterday's dated dir so _load_previous_cross_domain finds it.
#
# Requires FIREWORKS_API_KEY in .env (runs make real LLM calls).
set -euo pipefail
cd "$(dirname "$0")/.."

FIXTURE=output/artifacts/baseline-fixture
BASELINE=${1:-output/prompt_baseline}
COMPOSE=(docker compose run --rm --no-deps morning-digest)

RUN_DATE=$("${COMPOSE[@]}" python -c 'from utils.time import artifact_date; print(artifact_date())' | tr -d '[:space:]' | tail -c 10)
PREV_DATE=$(date -d "$RUN_DATE - 1 day" +%F)
TODAY_DIR=output/artifacts/$RUN_DATE
PREV_DIR=output/artifacts/$PREV_DATE
echo "Staging fixture into $TODAY_DIR (previous-day pin: $PREV_DIR)"

if [ -e "$TODAY_DIR/raw_sources.json" ] && [ ! -e "$TODAY_DIR/.baseline-staged" ]; then
    echo "ERROR: $TODAY_DIR already holds a real run; refusing to clobber." >&2
    exit 1
fi

stage() { # stage <artifact-name>...
    mkdir -p "$TODAY_DIR"
    touch "$TODAY_DIR/.baseline-staged"
    for name in "$@"; do
        cp "$FIXTURE/$name.json" "$TODAY_DIR/$name.json"
    done
}

mkdir -p "$PREV_DIR"
cp "$FIXTURE/cross_domain_output.json" "$PREV_DIR/cross_domain_output.json"

capture() { # capture <stage> <tmpdir>
    rm -rf "$2"
    mkdir -p "$2"
    "${COMPOSE[@]}" python pipeline.py --stage "$1" --dry-run --capture-prompts "$2"
}

rm -rf "$BASELINE"
mkdir -p "$BASELINE"

# Run A: desk prompts (+ spiritual weekly if it fires).
# Captures are keyed analyze_domain__<desk>__NN; only each desk's __01 (the
# first pass over frozen sources) is deterministic. A desk's __02+ is the
# domain_research second pass over live-fetched articles — never kept.
stage raw_sources enriched_sources compressed_transcripts
capture analyze_domain "$BASELINE/run-A"
cp "$BASELINE"/run-A/analyze_domain__*__01.txt "$BASELINE/"
cp "$BASELINE"/run-A/prepare_spiritual_weekly__01.txt "$BASELINE/" 2>/dev/null || true

# Run B: seam scan prompt. perspective_framing is a seams input produced by
# analyze_domain, so it must be re-pinned (run A just overwrote it).
stage raw_sources enriched_sources compressed_transcripts domain_analysis perspective_framing
capture seams "$BASELINE/run-B"
cp "$BASELINE/run-B/seams__01.txt" "$BASELINE/"

# Run C: cross_domain plan prompt (frozen domain_analysis + seam_data)
stage raw_sources enriched_sources compressed_transcripts domain_analysis perspective_framing seam_data
capture cross_domain "$BASELINE/run-C"
cp "$BASELINE/run-C/cross_domain__01.txt" "$BASELINE/"

rm -rf "$BASELINE/run-A" "$BASELINE/run-B" "$BASELINE/run-C"
echo "Baseline captured:"
ls -la "$BASELINE"
