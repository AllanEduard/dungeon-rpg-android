# Asset credits

The project uses original pixel artwork drawn by the game scripts, an original launcher icon, and original synthesized sound effects and ambience in `assets/`. The private playtest uses the supplied Flavia Regular by Rautan Studio for UI text. Godot’s bundled font supplies symbols absent from Flavia.

Godot is distributed under its [MIT license](https://godotengine.org/license/). The exported engine contains its third-party components and license notices.

The 0.2.0 actor frames and item icons in `assets/actors.png` and `assets/items.png` are original. Their editable generator is `tools/draw_pixel_art.py`. It uses Pillow only at development time and produces bundled PNGs. The supplied visual references guided the style and layout.

The village, interior, and chest artwork in `assets/village_world.png`, `assets/village_interiors.png` and `assets/dungeon_chests.png` is original for this project. The editable generator is `tools/draw_world_art.py`. It uses Pillow and `data/world_layout.json` during development. The game uses the bundled textures offline.

For 0.9.0, the supplied six pages of class skill concepts guided the timing, silhouettes, and colors of the original in-game art. The project uses original reusable sprites built by `tools/draw_animation_art.py`, `tools/draw_pixel_art.py`, `tools/draw_guild_art.py`, and `tools/draw_consumables.py`. `tools/draw_animation_art.py` regenerates both directional actor atlases, item and rarity atlases, and both chest states. Combat effects are drawn by the game.

The original 0.9.1 combat control icons and ice projectile share `assets/combat_icons.png`. The editable generator is `tools/draw_combat_icons.py`.

The 0.9.3 title illustrations, emblem, and launcher artwork were generated for this game with the attached Beneath the Village concepts as visual references. The startup lighting, weather layers, and small interface symbols are original. Startup audio uses the existing synthesized village ambience and selection sound.

The 0.9.4 playtest uses newly generated original illustrations for class outfits, residents, enemies, equipment, supplies, coins, loot, village buildings and room furnishings. The bundled PNG atlases are the runtime masters. Earlier procedural art generators recreate earlier artwork. The masonry patterns are original. The supplied reference images are not distributed as game textures.
