#!/usr/bin/env python3
"""Run every A→B operation pair in NIARIM's production-screen regression suites.

The suites intentionally run only their historical guard pairs by default. This
runner divides the complete matrices into PAIRS_A batches so each Flutter test
process exits before the next batch, avoiding the memory growth documented by
the individual test files. It also runs the extra, random-sequence, PC, held-cell,
and narrow-screen modes supported by each suite.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPECS = {
    "test/canvas_operation_pairs_test.dart": 4,
    "test/timeline_operation_pairs_test.dart": 3,
    "test/home_operation_pairs_test.dart": 5,
    "test/community_operation_pairs_test.dart": 3,
    "test/home_tabs_operation_pairs_test.dart": 6,
    "test/project_detail_operation_pairs_test.dart": 4,
    "test/rewards_operation_pairs_test.dart": 4,
    "test/settings_operation_pairs_test.dart": 4,
    "test/export_save_operation_pairs_test.dart": 4,
}
EXPECTED_OPERATION_COUNTS = {
    "test/canvas_operation_pairs_test.dart": 40,
    "test/timeline_operation_pairs_test.dart": 38,
    "test/home_operation_pairs_test.dart": 29,
    "test/community_operation_pairs_test.dart": 40,
    "test/home_tabs_operation_pairs_test.dart": 36,
    "test/project_detail_operation_pairs_test.dart": 22,
    "test/rewards_operation_pairs_test.dart": 19,
    "test/settings_operation_pairs_test.dart": 24,
    "test/export_save_operation_pairs_test.dart": 24,
}
EXPECTED_TOTAL_PAIRS = 8778
RANDOM_SEQUENCE_FILES = {
    "test/canvas_operation_pairs_test.dart": 26001,
    "test/timeline_operation_pairs_test.dart": 26002,
    "test/home_operation_pairs_test.dart": 26003,
    "test/community_operation_pairs_test.dart": 26004,
    "test/project_detail_operation_pairs_test.dart": 26005,
    "test/rewards_operation_pairs_test.dart": 26006,
    "test/settings_operation_pairs_test.dart": 26007,
    "test/export_save_operation_pairs_test.dart": 26008,
}
RANDOM_SEQUENCE_COUNTS = {
    "test/project_detail_operation_pairs_test.dart": 12,
    "test/rewards_operation_pairs_test.dart": 6,
    "test/settings_operation_pairs_test.dart": 8,
    "test/export_save_operation_pairs_test.dart": 6,
}
EXTRA_FILES = {
    "test/canvas_operation_pairs_test.dart",
    "test/timeline_operation_pairs_test.dart",
    "test/home_operation_pairs_test.dart",
}
NARROW_A_OPERATIONS = {
    "test/canvas_operation_pairs_test.dart": [
        "pen", "eraser", "textMove", "textEdit", "textPlace",
        "selectRectMove", "selFreeTransform", "lassoSelect", "selectAll",
        "bucket", "lassoFill", "filterApply", "filterCancel",
        "pinchZoom", "timeline", "panels",
    ],
    "test/home_operation_pairs_test.dart": [
        "openDetail", "rename", "duplicate", "moveToFolder", "createFolder",
        "selectTwo", "selectAll", "copy", "cut", "paste", "trash",
        "undoToast", "search", "favFilter", "sort", "tabs", "drawer", "esc",
    ],
}
COMMUNITY_TABS = ["tabNew", "tabRanking", "tabFollowing", "tabSearch", "tabBookmarks"]

# Focused interaction-sequence smoke passes across supported locales and
# logical viewport sizes. The exhaustive A→B matrix remains in the suite's
# default configuration; these profiles catch responsive/l10n regressions in
# high-risk guard sequences without multiplying every pair by every profile.
PROFILE_SMOKES = [
    ("phone-320-ja", {"PAIRS_WIDTH": "320", "PAIRS_HEIGHT": "740", "PAIRS_LANG": "ja", "PAIRS_SCALE": "1"}),
    ("phone-390-en", {"PAIRS_WIDTH": "390", "PAIRS_HEIGHT": "844", "PAIRS_LANG": "en", "PAIRS_SCALE": "1.25"}),
    ("tablet-600-zh-hant", {"PAIRS_WIDTH": "600", "PAIRS_HEIGHT": "960", "PAIRS_LANG": "zh_Hant", "PAIRS_SCALE": "1.5"}),
    ("tablet-800-ko", {"PAIRS_WIDTH": "800", "PAIRS_HEIGHT": "1024", "PAIRS_LANG": "ko", "PAIRS_SCALE": "1.25"}),
    ("phone-320-es", {"PAIRS_WIDTH": "320", "PAIRS_HEIGHT": "740", "PAIRS_LANG": "es", "PAIRS_SCALE": "1.25"}),
    ("tablet-600-zh", {"PAIRS_WIDTH": "600", "PAIRS_HEIGHT": "960", "PAIRS_LANG": "zh", "PAIRS_SCALE": "1.5"}),
    ("desktop-1280-fr", {"PAIRS_WIDTH": "1280", "PAIRS_HEIGHT": "900", "PAIRS_LANG": "fr", "PAIRS_SCALE": "1"}),
]


def operation_names(relative_path: str) -> list[str]:
    source = (ROOT / relative_path).read_text(encoding="utf-8")
    start = source.find("final ops = <_Op>[")
    if start < 0:
        raise RuntimeError(f"Could not find operation list in {relative_path}")
    end = source.find("// ─── The pairs", start)
    if end < 0:
        raise RuntimeError(f"Could not find the operation-pair section in {relative_path}")
    block = source[start:end]
    # Operations are usually _Op('name', ...), but some suites generate
    # operations from a tuple list, e.g.
    #   for (final (name, target, confirm) in [
    #     ('exchange', 'toneCurve', true), ...
    #   ]) _Op(name, ...)
    # Collect both forms in source order so generated operations are not
    # silently dropped from the matrix batches.
    found: list[tuple[int, str]] = [
        (m.start(), m.group(1))
        for m in re.finditer(r"_Op\(\s*'([^']+)'", block)
    ]
    # Ternary-generated pairs: _Op(horizontal ? 'viewFlipH' : 'viewFlipV', ...)
    for ternary in re.finditer(
        r"_Op\(\s*[A-Za-z_]\w*\s*\?\s*'([^']+)'\s*:\s*'([^']+)'", block
    ):
        found.append((ternary.start(), ternary.group(1)))
        found.append((ternary.start(), ternary.group(2)))
    for loop in re.finditer(
        r"for\s*\(\s*final\s*\(\s*name\b[^)]*\)\s+in\s*\[(.*?)\]\s*\)",
        block,
        re.DOTALL,
    ):
        for entry in re.finditer(r"\(\s*'([^']+)'\s*,", loop.group(1)):
            found.append((loop.start(1) + entry.start(), entry.group(1)))
    names = [name for _, name in sorted(found)]
    if relative_path.endswith("community_operation_pairs_test.dart"):
        names = COMMUNITY_TABS + names
    # Preserve order while protecting the suite from accidentally duplicated names.
    result = list(dict.fromkeys(names))
    if not result:
        raise RuntimeError(f"No operation names parsed from {relative_path}")
    # Guard pairs must name parsed operations; otherwise an operation form
    # this parser does not understand would silently leave the matrix.
    guard = re.search(r"_guardPairs\s*=\s*\{(.*?)\};", source, re.DOTALL)
    if guard:
        known = set(result)
        for pair in re.findall(r"'([^'>]+)>([^']+)'", guard.group(1)):
            missing = [name for name in pair if name not in known]
            if missing:
                raise RuntimeError(
                    f"Guard pair {pair[0]}>{pair[1]} in {relative_path} names "
                    f"operations the matrix parser did not find: {missing}"
                )
    return result


def run_case(relative_path: str, mode: str, values: dict[str, str], index: int) -> bool:
    out = ROOT / "build" / "operation-pair-matrix" / Path(relative_path).stem
    out.mkdir(parents=True, exist_ok=True)
    log_path = out / f"{index:03d}-{mode}.log"
    env = os.environ.copy()
    for key in list(env):
        if key.startswith("PAIRS_"):
            env.pop(key)
    env.update(values)
    command = [
        "flutter", "test", "--no-pub", "--reporter", "expanded",
        "--concurrency=1", relative_path,
    ]
    print(f"\n=== {relative_path}: {mode} {values} ===", flush=True)
    with log_path.open("w", encoding="utf-8") as log:
        result = subprocess.run(
            command, cwd=ROOT, env=env, stdout=log,
            stderr=subprocess.STDOUT, check=False,
        )
    # Keep the terminal output useful without flooding GitHub logs.
    lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()
    summary = next((line for line in reversed(lines) if "All tests passed" in line or "Some tests failed" in line), "")
    if summary:
        print(summary[-700:], flush=True)
    print(f"Log: {log_path.relative_to(ROOT)}", flush=True)
    if result.returncode:
        print(f"FAILED: {relative_path} / {mode} (exit {result.returncode})", flush=True)
        return False
    return True


def run_matrix(relative_path: str, group_size: int, *, held: bool = False, narrow: bool = False) -> bool:
    names = operation_names(relative_path)
    expected_count = EXPECTED_OPERATION_COUNTS[relative_path]
    if len(names) != expected_count:
        raise RuntimeError(
            f"{relative_path}: parsed {len(names)} operations; "
            f"expected {expected_count}. Update the parser before running "
            "the full ordered-pair matrix."
        )
    if narrow:
        selected = NARROW_A_OPERATIONS.get(relative_path)
        if not selected:
            raise RuntimeError(f"No narrow-screen operation set for {relative_path}")
        names = [name for name in names if name in selected]
    groups = [names[i:i + group_size] for i in range(0, len(names), group_size)]
    print(
        f"{relative_path}: {len(names)} operations, {len(names) ** 2} ordered pairs, "
        f"{len(groups)} isolated batches of up to {group_size} A-operations",
        flush=True,
    )
    ok = True
    index = 0
    for group in groups:
        values = {"PAIRS_A": ",".join(group)}
        if held:
            values["PAIRS_HELD"] = "1"
        if narrow:
            values.update({"PAIRS_WIDTH": "320", "PAIRS_SCALE": "2", "PAIRS_LANG": "en"})
        index += 1
        ok = run_case(relative_path, "pairs" + ("-held" if held else "") + ("-narrow" if narrow else ""), values, index) and ok
    return ok


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in SPECS:
        print("Usage: run_operation_pair_matrix.py <one test file from the built-in matrix>")
        return 2
    relative_path = sys.argv[1]
    size = SPECS[relative_path]
    total_pairs = sum(count * count for count in EXPECTED_OPERATION_COUNTS.values())
    if total_pairs != EXPECTED_TOTAL_PAIRS:
        raise RuntimeError(
            f"The ordered-pair total changed: {total_pairs} != "
            f"{EXPECTED_TOTAL_PAIRS}. Review the matrix before running it."
        )
    ok = run_matrix(relative_path, size)

    # Repeat the timeline's entire matrix with a two-cell held-frame fixture.
    if relative_path == "test/timeline_operation_pairs_test.dart":
        ok = run_matrix(relative_path, size, held=True) and ok

    # Stress the narrow-phone + large-text layout for the most gesture-dense screens.
    if relative_path in NARROW_A_OPERATIONS:
        ok = run_matrix(relative_path, size, narrow=True) and ok

    index = 100
    if relative_path in EXTRA_FILES:
        index += 1
        ok = run_case(relative_path, "extra-followups", {"PAIRS_EXTRA": "1"}, index) and ok
    if relative_path == "test/canvas_operation_pairs_test.dart":
        index += 1
        ok = run_case(relative_path, "pc-selection-matrix", {"PAIRS_PC": "all"}, index) and ok
    if relative_path == "test/home_tabs_operation_pairs_test.dart":
        index += 1
        ok = run_case(relative_path, "cross-tab-chains", {"PAIRS_CHAIN": "1"}, index) and ok
    if relative_path in RANDOM_SEQUENCE_FILES:
        index += 1
        seed = str(RANDOM_SEQUENCE_FILES[relative_path])
        count = RANDOM_SEQUENCE_COUNTS.get(relative_path, 20)
        ok = run_case(
            relative_path, f"random-{count}-sequences",
            {
                "PAIRS_SEQ": str(count),
                "PAIRS_SEQ_LEN": "10",
                "PAIRS_SEED": seed,
            },
            index,
        ) and ok

    # Every suite reruns its built-in guard pairs under multiple responsive
    # layouts, scripts, and locale fonts. The normal full pair matrix has
    # already exercised every ordered pair at the default configuration.
    for profile_name, profile_values in PROFILE_SMOKES:
        index += 1
        ok = run_case(
            relative_path, f"profile-{profile_name}", profile_values, index
        ) and ok

    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
