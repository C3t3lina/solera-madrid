#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
cd "$ROOT"
"$GODOT" --headless --path "$ROOT" --import --quit || true
"$GODOT" --headless --path "$ROOT" -s res://tests/run_tests.gd
if [[ -f tools/osm/test_import.py ]]; then
  python3 tools/osm/test_import.py
fi
