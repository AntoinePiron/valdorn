# Valdorn

> **AI Benchmark Project**: This project is 100% coded using **Gemini** on **Antigravity**.

A peaceful 2D medieval city-builder in **16×16 pixel art** (*Banished*-inspired: seasons, winter survival, economy and production chains, autonomous villagers, no combat), built with **Godot 4.8** (`GDScript`).

## Prerequisites

- [Godot 4.8](https://godotengine.org/) (`GL Compatibility`)
- Python 3 + Pillow (only needed to regenerate pixel-art assets via `tools/`)

## Running the Project

```bash
# Open in the Godot editor
/Applications/Godot.app/Contents/MacOS/Godot --editor --path .

# Run the game directly
/Applications/Godot.app/Contents/MacOS/Godot --path .

# Run full headless verification (import + unit tests + smoke boot)
./tools/run_tests.sh

# Override the Godot executable if it is not on PATH or at the default macOS path
GODOT_BIN=/path/to/godot ./tools/run_tests.sh

# Run unit tests directly (requires running --import at least once on a fresh clone)
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd
```

## Testing & Branch Workflow

- Unit tests live in `tests/unit/test_*.gd`, extend `ValdornTestSuite` (`tests/test_suite.gd`), and run headlessly via `tests/run_tests.gd`.
- Runtime `ERROR:` / `SCRIPT ERROR:` / `SHADER ERROR:` messages are intercepted by `Logger` inside `run_tests.gd` and also checked by `tools/run_tests.sh` so errors never silently pass.
- GitHub Actions (`.github/workflows/tests.yml`) runs `./tools/run_tests.sh` automatically on every PR and push to `main` using `appsinacup/setup-godot-action@v1.0.2`.
- All changes are developed on feature branches and opened as Pull Requests against `main` — never pushed directly to `main`.
- Always run `./tools/run_tests.sh` before opening or merging a PR.

## Controls (M4)

- **Pan**: `WASD` / `ZQSD` / Arrow keys / Middle- or Right-click drag (exact 1:1) / Trackpad pan
- **Zoom**: Mouse wheel / Pinch gesture / `+` and `-` (integer levels: `1.0×`–`6.0×`, default `3.0×`)
- **Speed / Pause**: `Space` toggles pause, or click `||` / `1×` / `2×` / `4×` in the top bar (advances the day/season clock)
- **Jobs**: Use the top-right **Jobs** panel (`-` / `+`) to assign/unassign Builders, Woodcutters, Splitters, Miners, Gatherers, Farmers, and Bakers
- **Build**: Keys `1`–`9` (or bottom build toolbar) + Left-click to place a construction site (paths build instantly; `8` = Woodshed, `9` = Bakery)
- **Demolish**: Key `X` (or `Demolish` button) + Left-click a building (100% refund on untouched sites, 50% once started/built; Keep cannot be demolished)
- **Cancel mode**: `Esc` returns to inspect mode
- **Inspect**: Hover any tile to inspect villagers (name, job, action, food/warmth), buildings (construction or crop stage), terrain, or resource yield
- **New map**: `R` key or the `New Map` button in the top bar
- **Fullscreen**: `F` key

## Regenerating Assets

Requires Python 3 with Pillow installed:

```bash
python3 tools/generate_icon.py
python3 tools/generate_tileset.py
python3 tools/generate_buildings.py
python3 tools/generate_villagers.py
```

## Roadmap

- [x] **M0** — Foundations, GitHub repo & project framing
- [x] **M1** — 2D pixel-art world & camera (`TileMapLayer`, procedural generation, pan/zoom, hover cursor)
- [x] **M2** — Grid building & resources (Keep, Cottage, Woodcutter, Quarry, Gatherer, Farm, Storage, Paths, ghost preview, demolish refund)
- [x] **M3** — Autonomous villagers & pathfinding (`AStarGrid2D`, jobs, harvesting, hauling, construction, speed controls)
- [x] **M4** — Seasons, survival & production chains (4 seasonal tilesets + leaves/snow, Wood → Firewood, Wheat → Bread, hunger & warmth, shortage alerts)
- [ ] **M5** — Polish, UI overhaul, audio, save/load & export (Web/macOS)
