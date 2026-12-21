-- Exploration and zone borders are separate. The final grayscale pass covers
-- neighboring terrain once, regardless of how many discoveries overlap there.
local _, ns = ...
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local base, overlays, masks = {}, {}, {}
local usedBase, usedOverlays, usedMasks = 0, 0, 0
local folder = "Interface\\AddOns\\LakoAtlas\\Boundaries\\"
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
local attached, edges = {}, {}
local function overlay(mask, edge, layer, level, gray)
    usedOverlays = usedOverlays+1
    local t = region(overlays, usedOverlays, false, layer)
    t:SetDrawLayer(layer,level)
    t:SetDesaturated(gray)
    attached[usedOverlays],edges[usedOverlays] = mask,edge
    return t
end

local function bind(i)
    overlays[i]:AddMaskTexture(attached[i])
    if edges[i] then overlays[i]:AddMaskTexture(edges[i]) end
end

local function detach(i)
    if edges[i] then overlays[i]:RemoveMaskTexture(edges[i]) end
    overlays[i]:RemoveMaskTexture(attached[i])
end

function ns.RefreshMasks()
    for i=1,usedOverlays do detach(i) bind(i) end
end

function ns.ClearTerrain()
    for i = 1, usedOverlays do
        detach(i)
        attached[i],edges[i] = nil,nil
        blank(overlays[i])
    end
    for i = 1, usedMasks do blank(masks[i]) end
    for i = 1, usedBase do blank(base[i]) end
    for i = 1, usedBuildings do blank(buildings[i]) end
    if backing then backing:Hide() end
    if ocean then blank(ocean) end
    usedBuildings = 0
    usedBase, usedOverlays, usedMasks = 0, 0, 0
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

local function indexPieces(entries, records, layer)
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
        end
    end
    return seen, pieces, known
end

local function makeMask(file, x, y, w, h)
    usedMasks = usedMasks+1
    local m = region(masks,usedMasks,true)
    place(m,x,y,w,h)
    if m:SetTexture(file,"CLAMP","CLAMP") == false then
        blank(m)
        usedMasks = usedMasks-1
        return nil
    end
    m:SetTexCoord(0,1,0,1)
    if m.Show then m:Show() end
    return m
end

-- A file is padded out to a power of two. Use its complete alpha channel for
-- the mask, but clip the color geometry to the actual (unpadded) rectangle.
local function paint(layer, tiles, w, h, v, fixes)
    local tw, th = layer.tileWidth or 256, layer.tileHeight or 256
    local lw, lh = layer.layerWidth, layer.layerHeight
    local cols = ceil(v.textureWidth / tw)
    -- One soft edge around the whole discovery, never between its tiles.
    local edge = makeMask(folder.."Reveal.tga", v.offsetX*w/lw,v.offsetY*h/lh,
                          v.textureWidth*w/lw,v.textureHeight*h/lh)
    for i, file in ipairs(v.fileDataIDs) do
        local dx, dy = (i-1) % cols * tw, floor((i-1) / cols) * th
        local pw, ph = min(tw,v.textureWidth-dx), min(th,v.textureHeight-dy)
        if number(file) and file > 0 and pw > 0 and ph > 0 then
            local left, top = (v.offsetX+dx)/lw, (v.offsetY+dy)/lh
            local right, bottom = left+pw/lw, top+ph/lh
            local mask
            for index=1,#tiles+#fixes do
                local fix = fixes[index-#tiles]
                local tile = tiles[index] or fix.tile
                local x0, x1 = max(tile.x,left), min(tile.x+tile.w,right)
                local y0, y1 = max(tile.y,top), min(tile.y+tile.h,bottom)
                if (x1-x0)*w > 0.001 and (y1-y0)*h > 0.001 then
                    if not mask then
                        mask = makeMask(file,left*w,top*h,roundedSize(pw)*w/lw,roundedSize(ph)*h/lh)
                        if not mask then break end
                    end
                    local du, dv = (tile.u1-tile.u0)/tile.w, (tile.v1-tile.v0)/tile.h
                    -- Keep the client's discovery shape on every sample. On
                    -- repairs the second mask is the local feathered outline.
                    local t = overlay(mask,fix and fix.mask or edge,
                                      #fixes>0 and "BORDER" or "ARTWORK",
                                      fix and tile.level or 0,false)
                    place(t, x0*w, y0*h, (x1-x0)*w, (y1-y0)*h)
                    t:SetTexture(tile.id, "CLAMP", "CLAMP", "TRILINEAR")
                    t:SetTexCoord(tile.u0+(x0-tile.x)*du, tile.u0+(x1-tile.x)*du,
                                  tile.v0+(y0-tile.y)*dv, tile.v0+(y1-tile.y)*dv)
                    bind(usedOverlays)
                    t:Show()
                end
            end
        end
    end
end

local function terrainTile(t,tile,w,h)
    place(t,tile.x*w,tile.y*h,tile.w*w,tile.h*h)
    local ok = t:SetTexture(tile.id,"CLAMP","CLAMP","TRILINEAR")
    t:SetTexCoord(tile.u0,tile.u1,tile.v0,tile.v1)
    return ok~=false
end

-- Texture regions only. No new frames, mouse handlers or map providers.
-- Leave the native tile visible if a mask or source texture is unavailable.
local function drawRepairs(id,w,h,gray)
    local fixes = {}
    if not (ns.db and ns.db.repairs and owner.CreateMaskTexture) then return fixes end
    local list = ns.GetRepairs(id)
    if not list then return fixes end
    for _,tile in ipairs(list) do
        local mask = makeMask(tile.path,tile.mx*w,tile.my*h,tile.mw*w,tile.mh*h)
        if mask then
            local t = overlay(mask,nil,"BACKGROUND",tile.level,gray)
            if terrainTile(t,tile,w,h) then
                bind(usedOverlays)
                t:Show()
                fixes[#fixes+1] = {tile=tile,mask=mask}
            else
                blank(t)
                blank(mask)
                attached[usedOverlays] = nil
                usedOverlays,usedMasks = usedOverlays-1,usedMasks-1
            end
        end
    end
    return fixes
end

-- A single mask in canvas coordinates keeps the transition continuous across
-- terrain tiles and through the offshore fill at every pan and zoom level.
local function shadeNeighbors(id,tiles,w,h,gray,fixes)
    local border = makeMask(folder..id..".tga",0,0,w,h)
    if not border then return false end
    local world = ns.zones[id].world
    if not gray and (world==0 or world==1) then
        local sea = overlay(border,nil,"BACKGROUND",-6,true)
        place(sea,0,0,w,h)
        sea:SetTexture(204585,"CLAMP","CLAMP","TRILINEAR")
        sea:SetTexCoord(0,1,0,1)
        bind(usedOverlays)
        sea:Show()
    end
    for _,tile in ipairs(tiles) do
        local t = overlay(border,nil,"ARTWORK",1,true)
        terrainTile(t,tile,w,h)
        bind(usedOverlays)
        t:Show()
    end
    for _,fix in ipairs(fixes) do
        local t = overlay(border,fix.mask,"ARTWORK",1+fix.tile.level,true)
        terrainTile(t,fix.tile,w,h)
        bind(usedOverlays)
        t:Show()
    end
    return true
end

function ns.DrawTerrain(parent, mapID, width, height, explored, layer, desaturate)
    ns.ClearTerrain()
    if owner ~= parent then
        base, overlays, masks, owner = {}, {}, {}, parent
        buildings, ocean, backing = {}, nil, nil
    end
    local tiles = ns.GetTiles(mapID)
    local entries = ns.areas[mapID] or {}
    local seen, pieces, known = indexPieces(entries, explored, layer)
    local outside = #entries > 0 and parent.CreateMaskTexture ~= nil
    local gray = outside and desaturate and known < #entries or false
    drawBackground(ns.zones[mapID], gray)
    for i, tile in ipairs(tiles) do
        local t = region(base, i, false, "BACKGROUND")
        usedBase = i
        terrainTile(t,tile,width,height)
        t:SetDesaturated(gray)
        t:Show()
    end
    local fixes = drawRepairs(mapID,width,height,gray)
    if gray then
        for _, piece in ipairs(pieces) do paint(layer, tiles, width, height, piece, fixes) end
    end
    local colored = gray and (usedOverlays-#fixes) or usedBase
    if outside and colored>0 then
        outside = shadeNeighbors(mapID,tiles,width,height,gray,fixes)
    end
    local structures = ns.cityTiles[mapID]
    if structures then drawCity(structures, width, height, ns.zones[mapID].interior) end
    return {tiles=usedBase+usedBuildings, repairs=#fixes, buildings=usedBuildings, masks=usedMasks, colored=colored, gray=gray,
            outside=outside, known=known, total=#entries, seen=seen}
end
