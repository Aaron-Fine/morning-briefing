#!/usr/bin/env python3
"""Compare a freshly captured prompt set against the committed baseline.

PR-B verification: after threading config/audience.yaml (populated with
today's hardcoded values), re-run scripts/capture_prompt_baseline.sh into a
scratch dir and compare it against output/prompt_baseline/. The rendered
prompts must be byte-identical; any delta is a threading bug.

Desks run in parallel, so analyze_domain__NN sequence numbers are not stable
across runs — comparison is by content (multiset of file bytes per stage),
not by filename.

Usage:
    python scripts/diff_prompt_baseline.py <fresh_dir> [<baseline_dir>]

Exit 0 when the prompt sets match exactly; exit 1 with a report otherwise.
"""

import hashlib
import sys
from collections import Counter
from pathlib import Path


def _stage_of(path: Path) -> str:
    return path.stem.rsplit("__", 1)[0]


def _hashes_by_stage(directory: Path) -> dict[str, Counter]:
    out: dict[str, Counter] = {}
    for f in sorted(directory.glob("*.txt")):
        digest = hashlib.sha256(f.read_bytes()).hexdigest()[:16]
        out.setdefault(_stage_of(f), Counter())[digest] += 1
    return out


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    fresh = Path(sys.argv[1])
    baseline = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("output/prompt_baseline")

    fresh_h = _hashes_by_stage(fresh)
    base_h = _hashes_by_stage(baseline)

    ok = True
    for stage in sorted(set(fresh_h) | set(base_h)):
        fh, bh = fresh_h.get(stage, Counter()), base_h.get(stage, Counter())
        if fh == bh:
            print(f"  OK   {stage}: {sum(bh.values())} prompt(s) identical")
            continue
        ok = False
        missing = bh - fh
        extra = fh - bh
        print(f"  DIFF {stage}: {sum(missing.values())} baseline prompt(s) unmatched, "
              f"{sum(extra.values())} fresh prompt(s) unmatched")
        for h in missing:
            print(f"         baseline-only content hash {h}")
        for h in extra:
            print(f"         fresh-only    content hash {h}")

    if ok:
        print("PASS: rendered prompts are byte-identical to the baseline.")
        return 0
    print("FAIL: prompt deltas found — diff the unmatched files to locate the threading bug.")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
