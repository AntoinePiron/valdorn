#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

resolve_godot_bin() {
  local candidate
  for candidate in "${GODOT_BIN:-}" "${GODOT4_BIN:-}" "${GODOT4:-}"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
      echo "$candidate"
      return 0
    fi
  done

  for candidate in godot godot4; do
    if command -v "$candidate" >/dev/null 2>&1; then
      command -v "$candidate"
      return 0
    fi
  done

  local macos_default="/Applications/Godot.app/Contents/MacOS/Godot"
  if [ -x "$macos_default" ]; then
    echo "$macos_default"
    return 0
  fi

  return 1
}

if ! GODOT_BIN="$(resolve_godot_bin)"; then
  echo "ERROR: Could not find an executable Godot 4 binary." >&2
  echo "Install Godot 4.8 or set GODOT_BIN=/path/to/godot before running this script." >&2
  exit 1
fi

LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT

run_checked() {
  local label="$1"
  shift
  local status=0
  "$@" >"$LOG_FILE" 2>&1 || status=$?
  cat "$LOG_FILE"
  if [ "$status" -ne 0 ]; then
    echo "ERROR: ${label} exited with status ${status}" >&2
    exit "$status"
  fi
  if grep -Eq '^(SCRIPT ERROR:|USER SCRIPT ERROR:|ERROR:)' "$LOG_FILE"; then
    echo "ERROR: ${label} emitted Godot engine or script errors!" >&2
    exit 1
  fi
}

echo "==> Using Godot binary: $GODOT_BIN"

echo "==> [1/3] Importing Godot project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

echo "==> [2/3] Running unit tests..."
run_checked "Unit tests" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script res://tests/run_tests.gd

echo "==> [3/3] Headless smoke boot..."
run_checked "Headless smoke boot" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit-after 5

echo "==> All checks passed!"
