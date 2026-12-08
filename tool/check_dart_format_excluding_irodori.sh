#!/usr/bin/env bash
set -euo pipefail

mapfile -t all_dart_files < <(
  find lib test tool -type f -name '*.dart' -print | LC_ALL=C sort
)

dart_files=()
for path in "${all_dart_files[@]}"; do
  case "$path" in
    lib/services/irodori_tts_service.dart|test/irodori_audio_project_roundtrip_test.dart|test/irodori_tts_service_test.dart|test/timeline_read_aloud_dialog_test.dart|tool/prepare_irodori_release_profile.dart)
      continue
      ;;
  esac
  dart_files+=("$path")
done

dart format --output=none --set-exit-if-changed "${dart_files[@]}"
