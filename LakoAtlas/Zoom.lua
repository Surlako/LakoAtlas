-- Optional extra wheel stops for WoW Forever's existing WorldMapFrame.
-- Never replace the wheel, click, map-selection or pin handlers.
local _, ns = ...
local map, container, wanted, pending, afterCombat
local applied, owned
local MAX_FACTOR = 5

local function positive(v)
    return not (issecretvalue and issecretvalue(v))
        and type(v) == "number" and v > 0 and v < math.huge
end

-- Undo only entries we can identify by reference, preserving anything added
-- later by a different addon. Blizzard allocates a new array on each resize.
local function withdraw(levels)
    if levels ~= applied then return end
    for i = #levels, 1, -1 do
        if owned[levels[i]] then table.remove(levels, i) end
    end
    applied, owned = nil, nil
    local ceiling = levels[#levels] and levels[#levels].scale
    if not positive(ceiling) then return end
    local current = container.currentScale
    if positive(current) and current > ceiling and container.InstantPanAndZoom then
        container:InstantPanAndZoom(ceiling, container.currentScrollX or 0.5,
                                    container.currentScrollY or 0.5, true)
    elseif positive(container.targetScale) and container.targetScale > ceiling and container.SetZoomTarget then
        container:SetZoomTarget(ceiling)
    end
end

-- A foreign zoom controller may already own the scale range. In that case
-- leave its choices alone, even if its limit is below ours.
local function stock(levels, id, base)
    local layers = C_Map.GetMapArtLayers(id)
    if not layers or #layers == 0 then return false end
    local count = 0
    for _, layer in ipairs(layers) do
        if not (positive(layer.minScale) and positive(layer.maxScale)) then return false end
        count = count + (layer.maxScale > layer.minScale and 2 + (layer.additionalZoomSteps or 0) or 1)
    end
    local last = levels[#levels]
    return #levels == count and last.layerIndex == #layers and positive(last.scale)
        and math.abs(last.scale / base - layers[#layers].maxScale) < 0.001
end

local function refresh()
    pending = false
    if InCombatLockdown() then
        if not afterCombat then
            afterCombat = CreateFrame("Frame")
            afterCombat:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                refresh()
            end)
        end
        afterCombat:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local levels = container.zoomLevels
    if applied ~= levels then applied, owned = nil, nil end
    if type(levels) ~= "table" or #levels == 0 then return end
    local id = map:GetMapID()
    if not wanted or (issecretvalue and issecretvalue(id)) or id ~= wanted
       or (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()) then
        withdraw(levels)
        return
    end
    if applied or not map:IsShown() then return end
    local base = container.baseScale
    if not positive(base) or not stock(levels, id, base) then return end
    local last, cap = levels[#levels], base * MAX_FACTOR
    if last.scale >= cap then return end

    -- Keep the most detailed art layer and the same canvas coordinates.
    -- Geometric spacing prevents the final wheel step becoming a tiny nudge.
    local count = math.min(12, math.ceil(math.log(cap / last.scale) / math.log(1.25)))
    applied, owned = levels, {}
    for i = 1, count do
        local scale = i == count and cap or last.scale * (cap / last.scale) ^ (i / count)
        local entry = { scale = scale, layerIndex = last.layerIndex }
        owned[entry] = true
        levels[#levels + 1] = entry
    end
end

-- Wait until the native SetMapID/RefreshDetailLayers/pin pass finishes.
local function queue()
    if pending or not (wanted or applied) then return end
    pending = true
    C_Timer.After(0, refresh)
end

function ns.SyncZoom(frame, mapID, enabled)
    if not container then
        if not enabled then return end
        local scroll = frame and frame.ScrollContainer
        if not (scroll and scroll.CreateZoomLevels and C_Map and C_Map.GetMapArtLayers
                and hooksecurefunc and C_Timer and C_Timer.After) then return end
        map, container = frame, scroll
        hooksecurefunc(container, "CreateZoomLevels", queue)
        if map.InitializeGamepad then hooksecurefunc(map, "InitializeGamepad", queue) end
        if map.UninitializeGamepad then hooksecurefunc(map, "UninitializeGamepad", queue) end
    end
    if frame ~= map then return end
    wanted = enabled and mapID or nil
    queue()
end
