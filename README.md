# LakoAtlas

Detailed terrain on individual zone maps in **World of Warcraft Forever**. Open the map with **M** to see terrain at every zoom level.

## Combat and sharing fixes in 0.3.10

- The map keeps showing waypoints and Blizzard quest pins during combat. When WoW restricts mouse settings, LakoAtlas defers their setup until combat ends. Right-click beside a newly added pin to zoom out in the meantime.
- Saved zoom and Follow player use the same combat checks. Closing the map releases LakoAtlas's extra wheel steps as soon as combat allows. Each zone still remembers its view.
- Sharing pauses during combat and chat lockdown, when Battle.net shows you offline or when your status is unavailable. LakoAtlas checks the refreshed friends list before sending queued coordinates and uses the current Battle.net messaging API.
- If WoW rejects a request to remove a dot, LakoAtlas retries while the dot can still be visible. A previous position expires after 150 seconds without updates.
- If terrain loads slowly, LakoAtlas shows the native map while it retries. Reopen the map or use `/latlas refresh` to try again.

From 0.3.9, update through WowUp and type `/reload`. Your saved settings carry over.

## Neighboring zones in 0.3.7

Neighboring zones always appear in full color, including on a fresh character. **Unexplored in grayscale** now applies only to the zone you open. Turn it off for full color everywhere. Restart WoW after updating to load the new exploration masks.

## Terrain repairs in 0.3.6

LakoAtlas softens 21 land seams and 7 water seams on detailed outdoor maps, including the stepped terrain south of Zul’Gurub and the water near Jaguero Isle. Each repair blends a small sample of nearby terrain over the original tiles. The world, continents, capitals and instances keep their existing maps.

Restart WoW after updating so the client sees the new mask files. To compare the two views, right-click **Terrain** and toggle **Terrain repairs** or type `/lakoatlas repairs`. Repairs start enabled and LakoAtlas remembers your choice.

## Map controls

The compact **Terrain** bar stays visible while you browse the map. On the world, continents and other maps with Blizzard artwork, it reads **LakoAtlas**. Click the three lines to open settings from any map.

## Saved zoom and social markers in 0.3.3

LakoAtlas remembers your zoom and map center separately for each supported zone and capital. Close and reopen the map with **M** to return to the same view. With **Follow player** on, the map follows you at the saved zoom. Zoom all the way out to clear the saved view for that zone.

## Follow player

With **Follow player** enabled, the map stays still while you hover over a quest marker from Naowh Forever, Questie or Blizzard, or a blue quest area. Naowh Forever support includes quest givers, objectives, path dots, turn-ins and attunement quests. Following resumes five seconds after you move away. A hover never cuts short the 20-second pause after dragging the map.

## Ironforge and Undercity

The two underground capitals draw detailed interiors directly over Blizzard’s city map. There is no black backdrop covering the streets if the game is still loading tiles or cannot display them. Use `/latlas status` with the city open to see how many tile requests were accepted.

## Friends and guild

- A round teal badge shows a person for one friend or guildmate and a number for groups. Hover to see who's in that zone. The game supplies zone names without an extra addon.
- Class-colored dots with a light outline show shared positions from LakoAtlas or OpenMap. Party and raid members keep Blizzard's markers.
- Right-click **Terrain** to toggle friends and guild members separately. **Share my position** is off by default. You can see shared positions without sharing your own.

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

To build locally, install `lupa==2.9` and run `python scripts/package.py`. Use the resulting ZIP under `dist/`. The build generates exploration masks from `scripts/zone_rows.json` and repair masks from `LakoAtlas/Data/Repairs.lua`. A copy of the source folder alone lacks these files.

The terrain index, underground capitals and social features use work from OpenMap, credited in [LICENSE-OpenMap.txt](LakoAtlas/LICENSE-OpenMap.txt). City placements and zone borders use data from TerrainWorldMap, credited in [LICENSE-TerrainWorldMap.txt](LakoAtlas/LICENSE-TerrainWorldMap.txt). No game images are bundled.
