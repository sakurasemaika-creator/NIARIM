#!/usr/bin/env bash
# Run two independent Google Play / Android static-compliance scanners.
# Third-party tools are fetched into a temporary directory and are never copied
# into the NIARIM APK or committed to this repository.
set -uo pipefail

usage() {
  cat <<'USAGE'
Usage:
  bash scripts/google_play_compliance_scan.sh [PROJECT_ROOT] [--output-dir DIR] [--enforce]

Options:
  --output-dir DIR  Directory for text/JSON reports
  --enforce         Return exit code 1 when either scanner reports policy findings
  -h, --help        Show this help

Requirements:
  git, bash, python3, Go 1.22 or newer, and network access to GitHub / Go modules
USAGE
}

ROOT_ARG="."
OUTPUT_DIR=""
ENFORCE=0
while (($#)); do
  case "$1" in
    --output-dir)
      if (($# < 2)); then echo "Missing value for --output-dir" >&2; exit 2; fi
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --enforce)
      ENFORCE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      if [[ "$ROOT_ARG" != "." ]]; then
        echo "Only one project root may be supplied." >&2
        exit 2
      fi
      ROOT_ARG="$1"
      shift
      ;;
  esac
done

ROOT="$(cd "$ROOT_ARG" 2>/dev/null && pwd -P)" || {
  echo "Project root does not exist: $ROOT_ARG" >&2
  exit 2
}

for command_name in git python3 go; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "Required command not found: $command_name" >&2
    exit 2
  fi
done

if ! find "$ROOT" -type d \( -name .git -o -name build -o -name .dart_tool -o -name .pub-cache \) -prune -o -type f -name AndroidManifest.xml -print -quit 2>/dev/null | grep -q .; then
  echo "No AndroidManifest.xml found under: $ROOT" >&2
  exit 2
fi

if [[ -z "$OUTPUT_DIR" ]]; then
  OUTPUT_DIR="$ROOT/build/google-play-compliance"
elif [[ "$OUTPUT_DIR" != /* ]]; then
  OUTPUT_DIR="$PWD/$OUTPUT_DIR"
fi
mkdir -p "$OUTPUT_DIR" || {
  echo "Cannot create report directory: $OUTPUT_DIR" >&2
  exit 2
}
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd -P)"

# Pinned immutable source commits. The tag names are also checked below so a
# moved or unexpectedly retagged release cannot silently change the scanner.
ASC_REF="v2.5.7"
ASC_COMMIT="f6cb4a7de70c08f76599d7fe1536b8597481343a"
PLAYCHECK_REF="v0.1.0"
PLAYCHECK_COMMIT="d8c9ab72102d383ee4d609735732bdcaefd310ad"

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/niarim-play-compliance.XXXXXX")" || {
  echo "Could not create a temporary work directory." >&2
  exit 2
}
cleanup() {
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

clone_pinned_release() {
  local url="$1"
  local ref="$2"
  local expected_commit="$3"
  local destination="$4"
  if ! git clone --quiet --depth 1 --single-branch --branch "$ref" "$url" "$destination"; then
    echo "Failed to download $url at $ref" >&2
    return 1
  fi
  local actual_commit
  actual_commit="$(git -C "$destination" rev-parse HEAD 2>/dev/null)" || return 1
  if [[ "$actual_commit" != "$expected_commit" ]]; then
    echo "Pinned revision mismatch for $url ($ref): expected $expected_commit, got $actual_commit" >&2
    return 1
  fi
}

ASC_DIR="$TMP_ROOT/app-store-compliance"
PLAYCHECK_DIR="$TMP_ROOT/playcheck"
BIN_DIR="$TMP_ROOT/bin"
APP_SCAN_ROOT="$TMP_ROOT/niarim-android-app"
mkdir -p "$BIN_DIR" "$APP_SCAN_ROOT"

# Give both scanners only Android/Flutter source. This avoids unrelated iOS,
# website, backend, generated build output, tests and internal audit material
# elsewhere in the monorepo being misreported as Google Play findings.
if [[ ! -d "$ROOT/android" || ! -d "$ROOT/lib" || ! -d "$ROOT/assets" ]]; then
  echo "Required Android/Flutter app directories are missing." >&2
  exit 2
fi

# playcheck expects the Android Gradle project root to contain app/src/main.
# Flatten android/ into APP_SCAN_ROOT rather than nesting it as android/app.
cp -a "$ROOT/android/." "$APP_SCAN_ROOT/"
cp -a "$ROOT/lib" "$APP_SCAN_ROOT/lib"
cp -a "$ROOT/assets" "$APP_SCAN_ROOT/assets"

# playcheck v0.1.0 reads targetSdkVersion only from AndroidManifest.xml and
# does not evaluate Gradle Kotlin DSL. The real app config sets a minimum floor
# in build.gradle.kts; mirror that verified floor into the temporary scan copy
# so the scanner can validate the effective policy baseline without changing
# NIARIM's source manifest or pretending the source contains a uses-sdk tag.
python3 - "$ROOT/android/app/build.gradle.kts" "$APP_SCAN_ROOT/app/src/main/AndroidManifest.xml" <<'PY'
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

gradle_path, manifest_path = map(Path, sys.argv[1:3])
gradle = gradle_path.read_text(encoding="utf-8")
match = re.search(
    r"targetSdk\s*=\s*maxOf\s*\(\s*flutter\.targetSdkVersion\s*,\s*(\d+)\s*\)",
    gradle,
)
if not match:
    raise SystemExit("Could not derive a targetSdk floor from android/app/build.gradle.kts")

target_sdk_floor = int(match.group(1))
namespace = "{http://schemas.android.com/apk/res/android}"
ET.register_namespace("android", namespace[1:-1])
tree = ET.parse(manifest_path)
root = tree.getroot()
uses_sdk = root.find("uses-sdk")
if uses_sdk is None:
    uses_sdk = ET.Element("uses-sdk")
    root.insert(0, uses_sdk)
uses_sdk.set(namespace + "targetSdkVersion", str(target_sdk_floor))
tree.write(manifest_path, encoding="utf-8", xml_declaration=True)
print(f"playcheck temporary manifest: targetSdkVersion floor {target_sdk_floor} derived from Gradle Kotlin DSL")
PY
if [[ -f "$ROOT/.app-review-readiness.json" ]]; then
  cp -a "$ROOT/.app-review-readiness.json" "$APP_SCAN_ROOT/.app-review-readiness.json"
fi

for source_file in pubspec.yaml pubspec.lock analysis_options.yaml l10n.yaml; do
  if [[ -f "$ROOT/$source_file" ]]; then cp -a "$ROOT/$source_file" "$APP_SCAN_ROOT/$source_file"; fi
done

if ! clone_pinned_release \
  "https://github.com/mjmirza/app-store-compliance.git" \
  "$ASC_REF" "$ASC_COMMIT" "$ASC_DIR"; then
  exit 2
fi

if ! clone_pinned_release \
  "https://github.com/kotaroyamazaki/playcheck.git" \
  "$PLAYCHECK_REF" "$PLAYCHECK_COMMIT" "$PLAYCHECK_DIR"; then
  exit 2
fi

echo "Building playcheck $PLAYCHECK_REF ($PLAYCHECK_COMMIT)..."
if ! (cd "$PLAYCHECK_DIR" && go build -trimpath -buildvcs=false -o "$BIN_DIR/playcheck" ./cmd/playcheck); then
  echo "Could not build the pinned playcheck release." >&2
  exit 2
fi

ASC_LOG="$OUTPUT_DIR/app-store-compliance.log"
PLAYCHECK_LOG="$OUTPUT_DIR/playcheck.log"
PLAYCHECK_JSON="$OUTPUT_DIR/playcheck.json"
BASICS_LOG="$OUTPUT_DIR/niarim-release-basics.log"

echo "Running app-store-compliance $ASC_REF against Android/Flutter source slice ..."
if bash "$ASC_DIR/agent-os/hooks/app-store-compliance-guard.sh" "$APP_SCAN_ROOT" >"$ASC_LOG" 2>&1; then
  ASC_STATUS=0
else
  ASC_STATUS=$?
fi

echo "Running playcheck $PLAYCHECK_REF against Android/Flutter source slice ..."
if "$BIN_DIR/playcheck" scan "$APP_SCAN_ROOT" --format json --output "$PLAYCHECK_JSON" >"$PLAYCHECK_LOG" 2>&1; then
  PLAYCHECK_STATUS=0
else
  PLAYCHECK_STATUS=$?
fi

case "$ASC_STATUS" in
  0) ASC_RESULT="No critical findings reported" ;;
  2) ASC_RESULT="Critical findings reported (review the detailed log)" ;;
  *) ASC_RESULT="Scan incomplete or execution error (review the detailed log)" ;;
esac

case "$PLAYCHECK_STATUS" in
  0) PLAYCHECK_RESULT="No critical/error findings reported" ;;
  1) PLAYCHECK_RESULT="Critical/error findings reported (review the JSON report)" ;;
  *) PLAYCHECK_RESULT="Execution error (review the detailed log)" ;;
esac

echo "Running NIARIM-specific release readiness checks ..."
if python3 "$ROOT/scripts/verify_google_play_release_basics.py" --root "$ROOT" >"$BASICS_LOG" 2>&1; then
  BASICS_STATUS=0
  BASICS_RESULT="All repository-level release basics passed"
else
  BASICS_STATUS=$?
  BASICS_RESULT="One or more repository-level release basics failed"
fi

cat > "$OUTPUT_DIR/summary.md" <<SUMMARY
NIARIM Android / Google Play compliance scan

Project: $ROOT

| Scanner | Pinned version | Result | Raw exit code |
|---|---|---|---:|
| app-store-compliance | $ASC_REF ($ASC_COMMIT) | $ASC_RESULT | $ASC_STATUS |
| playcheck | $PLAYCHECK_REF ($PLAYCHECK_COMMIT) | $PLAYCHECK_RESULT | $PLAYCHECK_STATUS |
| NIARIM release basics | repository checks | $BASICS_RESULT | $BASICS_STATUS |

Reports:
- $ASC_LOG
- $PLAYCHECK_LOG
- $PLAYCHECK_JSON (when generated)
- $BASICS_LOG

This is a static preflight, not Google Play approval or a substitute for Play Console,
runtime, purchase, account-deletion, privacy-label, and store-listing verification.
SUMMARY


if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  cat "$OUTPUT_DIR/summary.md" >> "$GITHUB_STEP_SUMMARY"
fi

echo
echo "=== app-store-compliance verdict ==="
grep -E '^(Rule pack\.|BLOCKED\.|CLEAR\.|NOT CHECKED\.)' "$ASC_LOG" | tail -n 12 || tail -n 12 "$ASC_LOG"

echo
echo "=== playcheck output ==="
cat "$PLAYCHECK_LOG"

echo "=== NIARIM release basics ==="
cat "$BASICS_LOG"

echo
echo "Report directory: $OUTPUT_DIR"

# Scanner findings are intentionally non-blocking until the first baseline is
# reviewed for false positives. --enforce opts into gating on findings.
SCAN_ERROR=0
FINDINGS=0
if [[ "$ASC_STATUS" -eq 2 || "$PLAYCHECK_STATUS" -eq 1 || "$BASICS_STATUS" -eq 1 ]]; then FINDINGS=1; fi
if [[ "$ASC_STATUS" -ne 0 && "$ASC_STATUS" -ne 2 ]]; then SCAN_ERROR=1; fi
if [[ "$PLAYCHECK_STATUS" -gt 1 || "$BASICS_STATUS" -gt 1 ]]; then SCAN_ERROR=1; fi
if [[ ! -s "$PLAYCHECK_JSON" ]]; then SCAN_ERROR=1; fi

if [[ "$FINDINGS" -eq 1 ]]; then
  echo "::warning::Google Play compliance findings were reported. Review the uploaded scan artifact."
fi
if [[ "$SCAN_ERROR" -eq 1 ]]; then
  echo "::error::At least one compliance scanner did not complete successfully."
  exit 2
fi
if [[ "$ENFORCE" -eq 1 && "$FINDINGS" -eq 1 ]]; then
  echo "Compliance findings are blocking because --enforce was supplied." >&2
  exit 1
fi

exit 0
