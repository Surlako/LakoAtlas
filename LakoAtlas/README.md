# LakoAtlas 0.2.0

A standalone terrain layer for the WoW Forever 1.60.1 world map. Open **M** and select a zone. You get detailed terrain at all zoom levels. Unexplored areas are grayscale, and places your current character has discovered appear in color.

## Install

1. Exit WoW and extract the ZIP into the Forever client's `Interface/AddOns` folder. Check that the path ends in `Interface/AddOns/LakoAtlas/LakoAtlas.toc`.
2. Enable **LakoAtlas** at character select. For the first run, disable other world map replacements such as OpenMap, LakoMap, LakoTerrainMap and High Fidelity World Map. Leave Questie enabled if you use it.
3. Open a capital or outdoor zone with **M**. Use the mouse wheel to zoom, drag to pan and right-click the map for the normal parent map. No separate texture pack is needed.

This addon has its own settings. You can leave your other addons and their saved files installed.

## Map controls

- Click **Terrain** in the bottom left to compare with the original map. Click **Classic** to return.
- Click the three lines or right-click the button to open the menu. Move the control to the opposite side if it overlaps your UI.
- **Unexplored in grayscale** is on by default. Turn it off for full color. The addon reads the game's discovery data each time you open the map and never changes exploration progress.
- **Area names** uses the client's language. Labels that would overlap are skipped until there is room.
- **Extra zoom** adds steps up to 5× when the native zoom settings are in use. If another addon manages your zoom or you encounter a blocked action, switch off extra zoom and reload.
- **Follow player** is optional and off by default. It centers on you when zoomed into your own zone. Panning pauses it for 20 seconds. It never forces a change of zone. Centering pauses in combat.
- If the gamepad UI is active at login, use the commands below. The addon leaves controller zoom and tracking to the game.

## Commands

Use `/lakoatlas` or `/latlas` with a zone open. The following commands also work without the button.

| Command | Action |
| --- | --- |
| `/lakoatlas on` or `/lakoatlas off` | Select terrain or Blizzard's map |
| `/lakoatlas fog` | Toggle grayscale for undiscovered terrain |
| `/lakoatlas labels` | Toggle area names |
| `/lakoatlas zoom` | Toggle extra zoom |
| `/lakoatlas follow` | Toggle player tracking |
| `/lakoatlas button` | Show or hide the map control |
| `/lakoatlas refresh` | Redraw the current zone |
| `/lakoatlas status` | Show the map ID, tile count and exploration or building counts |

## Coverage and testing

- 44 outdoor zones, including Zephras Isle, Mount Hyjal, Riverglades and Shen'dralas. Beyond the coast in the Eastern Kingdoms and Kalimdor, missing cells use the same deep-water texture as the open sea.
- The six capital maps use the game's building textures. Stormwind, Orgrimmar, Darnassus and Thunder Bluff show buildings over the terrain. Ironforge and Undercity show interior layouts. Open Stormwind's city map to see the Royal Library, War Room and passages around the Keep's grassy courtyard.
- Each city has one fixed view. Overlapping floors cannot all be shown at once. Outdoor zone maps still show the surface. The world, continents, dungeons and battlegrounds keep their original art.
- City maps open in color. An outdoor zone with no discoveries opens in grayscale. Color returns through the game's own exploration shapes. When all known pieces are discovered, the whole zone is shown in color. Edge coverage depends on the client’s exploration textures. The status command counts map pieces, which may differ from achievement criteria.
- Offline Lua 5.1 checks cover tile positions, masks, zone changes, room draw order and label placement. Check the graphics, quest pins and other addons in the game.

## Credits

The Lua addon uses terrain already installed with WoW. No map images are included. Map bounds, exploration geometry and area identifiers are based on Blizzard client tables for Forever 1.60.1.70245. The numeric terrain lookup uses the [OpenMap v0.8.19.2](https://github.com/openmap-world/openmap/releases/tag/v0.8.19.2) minimap index for Eastern Kingdoms and Kalimdor, with Zephras Isle from the client map data. See LICENSE-OpenMap.txt. City placement data and tile exclusions are adapted from [TerrainWorldMap](https://github.com/Dramacydal/TerrainWorldMap) v3.0.1 by Dramacydal. See LICENSE-TerrainWorldMap.txt. World of Warcraft and its artwork belong to Blizzard Entertainment.
