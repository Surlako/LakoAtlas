# LakoAtlas 0.3.10

A standalone terrain layer for the WoW Forever 1.60.1 world map. Open **M** and select a zone. You get detailed terrain at all zoom levels. Neighboring zones always appear in full color. When updating from 0.3.9, use `/reload` after WowUp finishes.

## Install

1. Exit WoW and extract the ZIP into the Forever client's `Interface/AddOns` folder. Check that the path ends in `Interface/AddOns/LakoAtlas/LakoAtlas.toc`.
2. Enable **LakoAtlas** at character select. For the first run, disable other world map replacements such as OpenMap, LakoMap, LakoTerrainMap and High Fidelity World Map. Leave Questie enabled if you use it.
3. Open a capital or outdoor zone with **M**. Use the mouse wheel to zoom, drag to pan and right-click the map for the normal parent map. No separate texture pack is needed.

This addon has its own settings. You can leave your other addons and their saved files installed.

## Map controls

- The compact bar stays visible across map changes. Click **Terrain** in the bottom left to compare with the original map. Click **Classic** to return. On maps without terrain, the bar reads **LakoAtlas** and opens settings.
- Click the three lines or right-click the button to open the menu. Move the control to the opposite side if it overlaps your UI.
- **Terrain repairs** blends nearby terrain across 21 land seams and 7 water seams. This setting starts on. Turn it off to see the original detailed tiles at the same zoom. The effect applies only on outdoor zone maps.
- **Unexplored in grayscale** is on by default and affects only undiscovered areas of the selected zone. Turn it off for full color everywhere. The addon reads the game's discovery data each time you open the map and never changes exploration progress.
- **Area names** uses the client's language. Labels that would overlap are skipped until there is room.
- **Saved zoom** is automatic for supported zones and capitals. Each map remembers its last zoom and center across sessions. Zoom all the way out to clear that zone’s saved view. With Follow player enabled the map recenters on you at the remembered zoom.
- **Extra zoom** adds steps up to 5× when the native zoom settings are in use. Saved zoom also works with the normal wheel steps. If another addon manages your zoom or you encounter a blocked action, switch off extra zoom and reload.
- **Follow player** is optional and off by default. It centers on you when zoomed into your own zone. Hover over a Naowh Forever, Questie or Blizzard quest marker or a blue quest area to pause following. Naowh Forever support includes quest givers, objectives, path dots, turn-ins and attunement quests. Following resumes five seconds after you move away. Dragging pauses it for 20 seconds. If both pauses apply, the longer one wins. Zooming alone adds no delay. Centering pauses in combat and never changes your zone.
- **Map pins in combat** remain visible. On a map affected by addon pan or zoom changes, LakoAtlas defers mouse setup on newly placed native pins, including quest markers and waypoints. Right-click the map beside a pin to zoom out if necessary. After combat, active pins receive their latest settings. Questie and Naowh Forever keep their own mouse handlers.
- **Slow terrain loading** leaves the original map visible while LakoAtlas retries at increasing intervals. After six retries, the next map event, reopening the map or `/latlas refresh` will start a new attempt.
- If the gamepad UI is active at login, use the commands below. The addon leaves controller zoom and tracking to the game.

## Friends and guild

**Friends on map** and **Guild on map** start enabled. The lists include online characters from your guild, your WoW friends and eligible Battle.net friends playing WoW Forever in your realm pool and faction. People who appear on both lists count once. Your own character and current party or raid members keep their native markers.

- **Round teal badges** show a person for one friend or guildmate and a count for groups when only the zone is known. On zone and capital maps the badge sits next to Terrain. On continent and world maps it sits over each zone the game can place. Hover to see up to 25 names, levels and relationships.
- **Class-colored dots** with a light outline show recent coordinates shared by LakoAtlas or OpenMap users. Hover for the name and coordinates. After 150 seconds without an update the dot expires. The roster can still show the zone.
- **Share my position** starts off. Enabling it sends your position, class and level to your guild and compatible online friends, including while the map is closed. This setting applies to all your characters. Position updates pause in instances and battlegrounds. Turning sharing off stops new positions immediately. If WoW declines a removal, the addon retries with increasing delays until the last accepted dot expires.
- LakoAtlas pauses outgoing messages during combat and chat lockdown, while refreshing a changed roster and when Battle.net reports Appear Offline or cannot confirm your status. Removed friends are dropped from the queue. An old dot may remain visible for up to 150 seconds if a removal cannot be delivered.
- LakoAtlas uses the OpenMapLoc protocol. Friends discovery exchanges short addon greetings without coordinates. Turn off both Friends on map and Share my position to disable discovery. The display switches and the Terrain button do not change sharing. No roster or position history is saved. If OpenMap is also loaded, LakoAtlas leaves outgoing messages to OpenMap.

## Commands

Use `/lakoatlas` or `/latlas` with the map open. The following commands also work without the button.

| Command | Action |
| --- | --- |
| `/lakoatlas on` or `/lakoatlas off` | Select terrain or Blizzard's map |
| `/lakoatlas repairs` | Toggle terrain repairs and save your choice |
| `/lakoatlas fog` | Toggle grayscale for undiscovered terrain in the selected zone |
| `/lakoatlas labels` | Toggle area names |
| `/lakoatlas zoom` | Toggle extra zoom |
| `/lakoatlas follow` | Toggle player tracking |
| `/lakoatlas friends` | Toggle the friends display |
| `/lakoatlas guild` | Toggle the guild display |
| `/lakoatlas share` | Toggle sending your own coordinates to guildmates and friends |
| `/lakoatlas social` | Show visible counts and your sharing setting without changing it |
| `/lakoatlas button` | Show or hide the map control |
| `/lakoatlas refresh` | Redraw the current zone |
| `/lakoatlas status` | Show the map ID, tile count and exploration or building counts |

## Coverage and testing

- 44 outdoor zones, including Zephras Isle, Mount Hyjal, Riverglades and Shen'dralas. Beyond the coast in the Eastern Kingdoms and Kalimdor, missing cells use the same deep-water texture as the open sea.
- The six capital maps use the game's building textures. Stormwind, Orgrimmar, Darnassus and Thunder Bluff show buildings over the terrain. Ironforge and Undercity draw their interiors directly over the original city maps. When a tile is missing the original map stays visible underneath. The city status line shows accepted tile requests out of the available total. This count cannot confirm what appeared on screen. Open Stormwind's city map to see the Royal Library, War Room and passages around the Keep's grassy courtyard.
- Each city has one fixed view. Overlapping floors cannot all be shown at once. Outdoor zone maps still show the surface. The world, continents, dungeons and battlegrounds keep their original art.
- City maps open in color. Exploration shading fades out inside the selected outdoor zone, so neighboring terrain stays in color even on a new character. Color returns through the game's own exploration shapes as you travel. The status command counts map pieces, which may differ from achievement criteria.
- Offline Lua 5.1 checks cover rendering, loading retries, map controls, follow pauses, saved views, native pin reuse, delayed roster changes, chat restrictions and privacy settings. Check live combat by zooming in with a waypoint and quests visible, closing the map, then reopening it during combat. After combat, check pin clicks and saved zoom again.

## Credits

The Lua addon uses terrain already installed with WoW. The packaged masks contain only opacity data for borders, discoveries and local repairs. Map bounds, exploration geometry and area identifiers are based on Blizzard client tables for Forever 1.60.1.70245. The numeric terrain lookup uses the [OpenMap v0.8.19.2](https://github.com/openmap-world/openmap/releases/tag/v0.8.19.2) minimap index for Eastern Kingdoms and Kalimdor, with Zephras Isle from the client map data. The roster, location protocol and social markers are adapted from [OpenMap's Friends.lua](https://github.com/openmap-world/openmap/blob/v0.8.19.2/OpenMap/Map/Friends.lua). Ironforge and Undercity use OpenMap’s indoor tile layout from Data/Forever/CaveMinimap.lua and its projection from Map/Close.lua. See LICENSE-OpenMap.txt. Outdoor city placement data and tile exclusions are adapted from [TerrainWorldMap](https://github.com/Dramacydal/TerrainWorldMap) v3.0.1 by Dramacydal. The zone masks are generated from TerrainWorldMap’s [Forever terrain cells](https://github.com/Dramacydal/TerrainWorldMap/blob/90b5187aa796f4ef67d5ce40d6eb44f30e298d4a/Data_Forever/mapdata_area_grid.lua) and [zone lookup](https://github.com/Dramacydal/TerrainWorldMap/blob/90b5187aa796f4ef67d5ce40d6eb44f30e298d4a/Data_Forever/mapdata_continents.lua). See LICENSE-TerrainWorldMap.txt. World of Warcraft and its artwork belong to Blizzard Entertainment.
