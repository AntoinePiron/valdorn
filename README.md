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

# Headless verification (import + smoke test)
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 3
```

## Regenerating Assets

```bash
python3 tools/generate_icon.py
```

## Roadmap

- [x] **M0** — Foundations, GitHub repo & project framing
- [ ] **M1** — 2D pixel-art world & camera (`TileMapLayer`, procedural generation, pan/zoom)
- [ ] **M2** — Grid building & resources (Keep, Cottage, Woodcutter, Quarry, Farm, Storage, Paths)
- [ ] **M3** — Autonomous villagers & pathfinding (`AStarGrid2D`, jobs, harvesting, hauling, construction)
- [ ] **M4** — Seasons, survival & production chains (Wood → Firewood, Wheat → Bread, hunger & cold)
- [ ] **M5** — Polish, audio, save/load & export (Web/macOS)
