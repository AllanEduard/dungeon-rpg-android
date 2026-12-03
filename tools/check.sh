#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
godot --headless --editor --path . --import 2>&1 | tee build/import.log
godot --headless --path . --script res://tests/run_tests.gd 2>&1 | tee build/tests.log
godot --headless --path . --quit-after 5 2>&1 | tee build/smoke.log
if grep -E '(^ERROR:|SCRIPT ERROR:|Parse Error:)' build/{import,tests,smoke}.log; then
  exit 1
fi
