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

# Headless verification (import + world check + smoke test)
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/verify_world.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 5
```

## Controls (M1)

- **Pan**: `WASD` / `ZQSD` / Arrow keys / Middle- or Right-click drag (exact 1:1) / Trackpad pan
- **Zoom**: Mouse wheel / Pinch gesture / `+` and `-` (integer levels: `1.0×`–`6.0×`, default `3.0×`)
- **Inspect tile**: Hover any tile to see coordinates, terrain type, buildability, and resource yield
- **New map**: `R` key or the `New Map` button in the top bar
- **Fullscreen**: `F` key

## Regenerating Assets

```bash
python3 tools/generate_icon.py
python3 tools/generate_tileset.py
```

## Roadmap

- [x] **M0** — Foundations, GitHub repo & project framing
- [x] **M1** — 2D pixel-art world & camera (`TileMapLayer`, procedural generation, pan/zoom, hover cursor)
- [ ] **M2** — Grid building & resources (Keep, Cottage, Woodcutter, Quarry, Farm, Storage, Paths)
- [ ] **M3** — Autonomous villagers & pathfinding (`AStarGrid2D`, jobs, harvesting, hauling, construction)
- [ ] **M4** — Seasons, survival & production chains (Wood → Firewood, Wheat → Bread, hunger & cold)
- [ ] **M5** — Polish, audio, save/load & export (Web/macOS)
