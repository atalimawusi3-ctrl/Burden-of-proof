#!/usr/bin/env bash
# Runs the headless test suite. Set GODOT to the Godot 4.8 binary if it is not "godot".
set -euo pipefail
cd "$(dirname "$0")"
GODOT_BIN="${GODOT:-godot}"
# Import assets first (a no-op once imported) so models and textures are available.
"$GODOT_BIN" --headless --path . --import > /dev/null 2>&1 || true
"$GODOT_BIN" --headless --path . --script res://tests/run_tests.gd
