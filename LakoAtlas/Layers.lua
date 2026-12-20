-- Two passes on the normal Blizzard canvas. A single desaturated terrain layer
-- covers the canvas. A second layer restores color inside the selected zone,
-- optionally restricted to this character's discoveries.
local _, ns = ...
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local base, color, masks = {}, {}, {}
local usedBase, usedColor, usedMasks = 0, 0, 0
local owner, ocean, backing
local buildings, usedBuildings = {}, 0
local pivot = {x=0.5, y=0.5}
local build = tonumber((select(2, GetBuildInfo())))

local function region(pool, index, mask, layer)
    local obj = pool[index]
    if not obj then
        if mask then obj = owner:CreateMaskTexture()
        else obj = owner:CreateTexture(nil, layer) end
        if obj.SetSnapToPixelGrid then obj:SetSnapToPixelGrid(false) end
        if obj.SetTexelSnappingBias then obj:SetTexelSnappingBias(0) end
        pool[index] = obj
    end
    return obj
end

local function place(obj, x, y, w, h)
    obj:ClearAllPoints()
    obj:SetPoint("TOPLEFT", owner, "TOPLEFT", x, -y)
    obj:SetSize(w, h)
end

local function blank(obj)
    if obj.Hide then obj:Hide() end
    obj:SetTexture(nil)
end

-- Detach masks before releasing their textures. Pooled objects hold no game
-- images while the map is closed, even after browsing every zone.
local attached = {}
function ns.RefreshMasks()
    for i=1,usedColor do
        local m = attached[i]
        if m then
            color[i]:RemoveMaskTexture(m)
            color[i]:AddMaskTexture(m)
        end
    end
end

function ns.ClearTerrain()
    for i = 1, usedColor do
        if attached[i] then
            color[i]:RemoveMaskTexture(attached[i])
            attached[i] = nil
        end
        blank(color[i])
    end
    for i = 1, usedMasks do blank(masks[i]) end
    for i = 1, usedBase do blank(base[i]) end
    for i = 1, usedBuildings do blank(buildings[i]) end
    if backing then backing:Hide() end
    if ocean then blank(ocean) end
    usedBuildings = 0
    usedBase, usedColor, usedMasks = 0, 0, 0
end

-- Leave Blizzard's map visible through gaps in underground city art, even
-- when the client cannot supply any of the requested minimap textures.
local function drawBackground(zone, gray)
    if zone.interior then return end
    if not backing then
        backing = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
        backing:SetAllPoints(owner)
        backing:SetColorTexture(0, 0, 0, 1)
    end
    backing:Show()
    -- Match missing offshore cells to the client's actual deep water.
    if zone.world ~= 0 and zone.world ~= 1 then return end
    if not ocean then
        ocean = owner:CreateTexture(nil, "BACKGROUND", nil, -7)
        ocean:SetAllPoints(owner)
    end
    ocean:SetTexture(204585, "CLAMP", "CLAMP", "TRILINEAR")
    ocean:SetDesaturated(gray)
    ocean:Show()
end

-- Draw on the terrain frame itself. Blizzard's scroll container clips the
-- canvas. A nested clipping frame can sort behind the map at the same level.
local function drawCity(tiles, width, height, interior)
    local wrap = interior and "CLAMPTOBLACKADDITIVE" or "CLAMP"
    for _, tile in ipairs(tiles) do
        -- Earlier Forever clients lack these additional Orgrimmar textures.
        if not (build and build <= 70245 and tile.id >= 8529377 and tile.id <= 8529407) then
            local t = region(buildings, usedBuildings+1, false, "ARTWORK")
            if t:SetTexture(tile.id, wrap, wrap, "TRILINEAR") == false then
                blank(t)
            else
                usedBuildings = usedBuildings + 1
                t:SetDrawLayer(tile.level < 16 and "ARTWORK" or "OVERLAY", tile.level % 16 - 8)
                t:ClearAllPoints()
                t:SetPoint("CENTER", owner, "TOPLEFT", (tile.x+tile.w/2)*width, -(tile.y+tile.h/2)*height)
                t:SetSize(tile.w*width, tile.h*height)
                if interior then
                    -- OpenMap's square projection keeps padded edges transparent.
                    t:SetTexCoord(tile.u0,tile.u1,tile.v0,tile.v1)
                    t:SetRotation(tile.rotation)
                else
                    t:SetTexCoord(0,1,1,1,0,0,1,0)
                    t:SetRotation(tile.rotation, pivot)
                end
                t:Show()
            end
        end
    end
end

local function roundedSize(n)
    local size = 16
    while size < n do size = size * 2 end
    return size
end

local function number(v)
    return not (issecretvalue and issecretvalue(v)) and type(v) == "number"
       and v >= 0 and v < 1000000000
end

-- A hovered area is not evidence that the player has been there.
local function completeFiles(v, layer)
    local count = ceil(v.textureWidth / (layer.tileWidth or 256)) * ceil(v.textureHeight / (layer.tileHeight or 256))
    if type(v.fileDataIDs) ~= "table" or count ~= #v.fileDataIDs then return false end
    for i=1,count do
        if not number(v.fileDataIDs[i]) or v.fileDataIDs[i] == 0 then return false end
    end
    return true
end

local function indexPieces(entries, records, layer, fog)
    local live, seen, pieces, known = {}, {}, {}, 0
    for _, v in ipairs(records or {}) do
        if not (issecretvalue and issecretvalue(v.isShownByMouseOver)) and not v.isShownByMouseOver
           and number(v.offsetX) and number(v.offsetY) and number(v.textureWidth)
           and number(v.textureHeight) and v.textureWidth > 0 and v.textureHeight > 0
           and completeFiles(v, layer) then
            local key = ("%d:%d:%d:%d"):format(v.textureWidth, v.textureHeight, v.offsetX, v.offsetY)
            live[key] = v
        end
    end
    for _, a in ipairs(entries) do
        local v = live[a[1]]
        if v then
            seen[a[1]] = true
            known = known + 1
            pieces[#pieces+1] = v
        elseif not fog then
            -- Fill the rest of this zone only. The static mask IDs are
            -- never used as evidence of this character's exploration.
            local w,h,x,y = a[1]:match("^(%d+):(%d+):(%d+):(%d+)$")
            local piece = {textureWidth=tonumber(w), textureHeight=tonumber(h),
                offsetX=tonumber(x), offsetY=tonumber(y), fileDataIDs=a[5]}
            if completeFiles(piece, layer) then pieces[#pieces+1] = piece end
        end
    end
    return seen, pieces, known
end

-- A file is padded out to a power of two. Use its complete alpha channel for
-- the mask, but clip the color geometry to the actual (unpadded) rectangle.
local function paint(layer, tiles, w, h, v)
    local tw, th = layer.tileWidth or 256, layer.tileHeight or 256
    local lw, lh = layer.layerWidth, layer.layerHeight
    local cols = ceil(v.textureWidth / tw)
    for i, file in ipairs(v.fileDataIDs) do
        local dx, dy = (i-1) % cols * tw, floor((i-1) / cols) * th
        local pw, ph = min(tw,v.textureWidth-dx), min(th,v.textureHeight-dy)
        if number(file) and file > 0 and pw > 0 and ph > 0 then
            local left, top = (v.offsetX+dx)/lw, (v.offsetY+dy)/lh
            local right, bottom = left+pw/lw, top+ph/lh
            local mask
            for _, tile in ipairs(tiles) do
                local x0, x1 = max(tile.x,left), min(tile.x+tile.w,right)
                local y0, y1 = max(tile.y,top), min(tile.y+tile.h,bottom)
                if (x1-x0)*w > 0.001 and (y1-y0)*h > 0.001 then
                    if not mask then
                        usedMasks = usedMasks + 1
                        mask = region(masks, usedMasks, true)
                        place(mask, left*w, top*h, roundedSize(pw)*w/lw, roundedSize(ph)*h/lh)
                        mask:SetTexture(file, "CLAMP", "CLAMP")
                        mask:SetTexCoord(0, 1, 0, 1)
                        if mask.Show then mask:Show() end
                    end
                    local du, dv = (tile.u1-tile.u0)/tile.w, (tile.v1-tile.v0)/tile.h
                    usedColor = usedColor + 1
                    local t = region(color, usedColor, false, "ARTWORK")
                    place(t, x0*w, y0*h, (x1-x0)*w, (y1-y0)*h)
                    t:SetTexture(tile.id, "CLAMP", "CLAMP", "TRILINEAR")
                    t:SetTexCoord(tile.u0+(x0-tile.x)*du, tile.u0+(x1-tile.x)*du,
                                  tile.v0+(y0-tile.y)*dv, tile.v0+(y1-tile.y)*dv)
                    t:AddMaskTexture(mask)
                    attached[usedColor] = mask
                    t:Show()
                end
            end
        end
    end
end

function ns.DrawTerrain(parent, mapID, width, height, explored, layer, desaturate)
    ns.ClearTerrain()
    if owner ~= parent then
        base, color, masks, owner = {}, {}, {}, parent
        buildings, ocean, backing = {}, nil, nil
    end
    local tiles = ns.GetTiles(mapID)
    local entries = ns.areas[mapID] or {}
    local seen, pieces, known = indexPieces(entries, explored, layer, desaturate)
    -- Keep neighboring terrain gray even with a fully explored zone or fog
    -- turned off. Capitals have no zone masks and retain their original color.
    local outside = #entries > 0 and parent.CreateMaskTexture ~= nil
    local gray = outside and desaturate and known < #entries or false
    drawBackground(ns.zones[mapID], outside)
    for i, tile in ipairs(tiles) do
        local t = region(base, i, false, "BACKGROUND")
        usedBase = i
        place(t, tile.x*width, tile.y*height, tile.w*width, tile.h*height)
        t:SetTexture(tile.id, "CLAMP", "CLAMP", "TRILINEAR")
        t:SetTexCoord(tile.u0, tile.u1, tile.v0, tile.v1)
        t:SetDesaturated(outside)
        t:Show()
    end
    if outside then
        for _, piece in ipairs(pieces) do paint(layer, tiles, width, height, piece) end
    end
    local structures = ns.cityTiles[mapID]
    if structures then drawCity(structures, width, height, ns.zones[mapID].interior) end
    return {tiles=usedBase+usedBuildings, buildings=usedBuildings, masks=usedMasks, colored=usedColor, gray=gray,
            outside=outside, known=known, total=#entries, seen=seen}
end
