#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-$PROJECT_DIR/screenshots}"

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
  exit 1
fi

LOG_FILE="$(mktemp)"
trap 'rm -f "$LOG_FILE"' EXIT

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR"/01_initial_keep.png "$OUT_DIR"/02_village_and_build_preview.png

echo "==> Ensuring Godot project is imported..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

echo "==> Capturing rendered screenshots into: $OUT_DIR"
export VALDORN_FIXED_WINDOW=1
export VALDORN_SCREENSHOT_DIR="$OUT_DIR"

status=0
if [ "$(uname -s)" = "Linux" ] && [ -z "${DISPLAY:-}" ]; then
  LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" \
    "$GODOT_BIN" --rendering-driver opengl3 --audio-driver Dummy --windowed --resolution 1280x720 \
    --path "$PROJECT_DIR" --script res://tools/capture_screenshots.gd >"$LOG_FILE" 2>&1 || status=$?
else
  "$GODOT_BIN" --rendering-driver opengl3 --audio-driver Dummy --windowed --resolution 1280x720 \
    --path "$PROJECT_DIR" --script res://tools/capture_screenshots.gd >"$LOG_FILE" 2>&1 || status=$?
fi
cat "$LOG_FILE"

if [ "$status" -ne 0 ]; then
  echo "ERROR: Screenshot capture exited with status ${status}" >&2
  exit "$status"
fi

if grep -Eq '^(SCRIPT ERROR:|USER SCRIPT ERROR:|ERROR:)' "$LOG_FILE"; then
  echo "ERROR: Screenshot capture emitted Godot engine or script errors!" >&2
  exit 1
fi

for file in "$OUT_DIR/01_initial_keep.png" "$OUT_DIR/02_village_and_build_preview.png"; do
  if [ ! -s "$file" ]; then
    echo "ERROR: Expected screenshot was not created or is empty: $file" >&2
    exit 1
  fi
done

echo "==> Screenshots verified:"
ls -lh "$OUT_DIR"/*.png
