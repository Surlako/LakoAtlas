# LakoAtlas

Detailed terrain on individual zone maps in **World of Warcraft Forever**. Open the map with **M** to see terrain at every zoom level. Unexplored areas appear in grayscale and regain color as your character discovers them.

## Follow player in 0.3.2

With **Follow player** enabled, the map stays still while you hover over a Questie icon, a Blizzard quest marker or a blue quest area. Following resumes five seconds after you move away. A hover never cuts short the 20-second pause after dragging the map.

## Ironforge and Undercity

The two underground capitals draw detailed interiors directly over Blizzard’s city map. There is no black backdrop covering the streets if the game is still loading tiles or cannot display them. Use `/latlas status` with the city open to see how many tile requests were accepted.

## Friends and guild

- Hover over a teal count on a continent or next to **Terrain** in a zone to see who's there. The game supplies zone names for online guildmates and friends without an extra addon.
- Class-colored dots show people who share their location through LakoAtlas or OpenMap. Party and raid members keep Blizzard's markers.
- Right-click **Terrain** to toggle friends and guild members separately. **Share my position** is off by default. You can see shared positions without sharing your own.
- Restart WoW after updating to load the new files.

## Install with WowUp

1. Select the **WoW Forever** game client.
2. Open **Get Addons → Install from URL**.
3. Paste `https://github.com/Surlako/LakoAtlas` and choose **Install**.

Use the repository URL so WowUp can check GitHub for new releases. If you previously installed LakoAtlas by hand, install it once through WowUp to connect it to this repository. For a manual installation, extract the `-forever.zip` from the [latest release](https://github.com/Surlako/LakoAtlas/releases/latest) into the Forever client's `Interface/AddOns` folder.

## Using the map

Click **Terrain** in the bottom left to compare with Blizzard's original map. Right-click it or use `/lakoatlas` to change grayscale, place names, extra zoom and player tracking. When tracking is on, dragging the map pauses it for 20 seconds.

The addon uses the terrain installed with the game. It covers 44 outdoor zones and six capitals. Continents, the world and instances keep the original map. For the first run, disable other world map replacements to prevent overlapping terrain.

Read the [full guide](LakoAtlas/README.md) for all commands, coverage and testing notes. For a map issue, include the output of `/lakoatlas status` with that zone open.

## Releases

A push to `main` that changes the addon's files runs the release workflow. Increase `## Version` in [LakoAtlas.toc](LakoAtlas/LakoAtlas.toc) to a new three-part version when an update is ready. The workflow checks the Lua files, builds a single-folder Forever archive and publishes a stable GitHub release. Existing versions are left intact.

The terrain index, underground capitals and social features use work from OpenMap, credited in [LICENSE-OpenMap.txt](LakoAtlas/LICENSE-OpenMap.txt). City placements use data from TerrainWorldMap, credited in [LICENSE-TerrainWorldMap.txt](LakoAtlas/LICENSE-TerrainWorldMap.txt). No game images are bundled.
