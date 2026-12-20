-- Project the client's outdoor minimap grid onto a single Blizzard zone map.
local _, ns = ...
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local EMPTY = {}
local lastMap, lastTiles

-- World X increases north, world Y increases west. Grid columns and rows
-- increase east and south. One minimap cell spans 1600/3 yards on both axes.
local function grid(yards)
    local f = 32 - yards * (3 / 1600)
    -- Avoid generating subpixel slivers at rounded DB2 map boundaries.
    local nearest = floor(f + 0.5)
    if math.abs(f - nearest) < 0.000002 then return nearest end
    return f
end

-- Returns a read-only list of source texture and destination rectangles.
-- All coordinates are normalized. Missing cells at sea use the ocean fill.
-- Only the current map is cached, independent of the window size and zoom.
function ns.GetTiles(mapID)
    local zone = ns.zones[mapID]
    if not zone or zone.interior then return EMPTY end
    if mapID == lastMap then return lastTiles end

    local source = ns.terrainIDs[zone.world]
    local left, top = grid(zone.west), grid(zone.north)
    local right, bottom = grid(zone.east), grid(zone.south)
    local width, height = right - left, bottom - top
    local tiles = {}
    for row = floor(top), ceil(bottom) - 1 do
        local y0, y1 = max(row, top), min(row + 1, bottom)
        local y = (y0 - top) / height
        local h = (y1 - top) / height - y
        for col = floor(left), ceil(right) - 1 do
            local file = source[col * 64 + row]
            if file then
                local x0, x1 = max(col, left), min(col + 1, right)
                local x = (x0 - left) / width
                tiles[#tiles + 1] = {
                    id = file, x = x, y = y, w = (x1 - left) / width - x, h = h,
                    u0 = x0 - col, u1 = x1 - col, v0 = y0 - row, v1 = y1 - row,
                }
            end
        end
    end
    lastMap, lastTiles = mapID, tiles
    return tiles
end
