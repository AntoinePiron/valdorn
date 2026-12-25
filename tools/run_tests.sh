#!/usr/bin/env bash
set -euo pipefail

GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> [1/3] Importing Godot project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

echo "==> [2/3] Running unit tests..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --script res://tests/run_tests.gd

echo "==> [3/3] Headless smoke boot..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit-after 5

echo "==> All checks passed!"
