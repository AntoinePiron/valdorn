# Valdorn

City-builder 2D médiéval paisible en **pixel art 16×16** (inspiration *Banished* : saisons, survie hivernale, économie et chaînes de production, villageois autonomes, sans combat), développé avec **Godot 4.8** (`GDScript`).

## Prérequis

- [Godot 4.8](https://godotengine.org/) (`GL Compatibility`)
- Python 3 + Pillow (uniquement pour régénérer les assets pixel art via `tools/`)

## Lancer le projet

```bash
# Ouvrir dans l'éditeur Godot
/Applications/Godot.app/Contents/MacOS/Godot --editor --path .

# Lancer directement le jeu
/Applications/Godot.app/Contents/MacOS/Godot --path .

# Vérification headless (import + smoke test)
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 3
```

## Régénérer les assets

```bash
python3 tools/generate_icon.py
```

## Feuille de route

- [x] **M0** — Fondations, repo GitHub & cadrage
- [ ] **M1** — Monde 2D pixel art & caméra (`TileMapLayer`, génération procédurale, pan/zoom)
- [ ] **M2** — Construction sur grille & ressources (Donjon, Chaumière, Bûcheron, Carrière, Ferme, Entrepôt, Chemins)
- [ ] **M3** — Villageois autonomes & pathfinding (`AStarGrid2D`, métiers, récolte, transport, chantier)
- [ ] **M4** — Saisons, survie & chaînes de production (Bois → Chauffage, Blé → Pain, faim & froid)
- [ ] **M5** — Polish, audio, sauvegarde & export (Web/macOS)
