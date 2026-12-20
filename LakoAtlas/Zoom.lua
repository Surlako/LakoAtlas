-- Remember each zone's view and optionally add extra wheel stops.
-- Never replace the wheel, click, map-selection or pin handlers.
local _, ns = ...
local map, container, wanted, pending, afterCombat
local applied, owned, extra, restoring, ready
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

local function extend(levels,base)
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

local function gamepad()
    return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
end

local function coord(v)
    if not (issecretvalue and issecretvalue(v)) and type(v)=="number" and v>=0 and v<=1 then return v end
end

-- Save the requested wheel stop relative to the fitted map. The scroll
-- controller clears currentScale and the current center when it hides.
function ns.RememberZoom(id)
    if not id or id~=wanted or not ready or ready~=container.zoomLevels or restoring or gamepad() then return end
    local base,scale=container.baseScale,container.targetScale
    if not positive(scale) then scale=container.currentScale end
    if not positive(base) or not positive(scale) or not ready[1] or not positive(ready[1].scale) then return end
    if scale<=ready[1].scale+0.00001 then
        ns.db.views[id]=nil
        return
    end
    local view=ns.db.views[id]
    if type(view)~="table" then view={} ns.db.views[id]=view end
    view.factor=scale/base
    view.x=coord(container.currentScrollX) or coord(container.targetScrollX) or 0.5
    view.y=coord(container.currentScrollY) or coord(container.targetScrollY) or 0.5
end

function ns.CloseZoom(id)
    ns.RememberZoom(id)
    wanted,ready,restoring=nil,nil,nil
end

local function restore(levels,base,view)
    if type(view)~="table" or not positive(view.factor) or not container.InstantPanAndZoom then return end
    -- Blizzard resets to the first stop on open. A different target means
    -- the user or a quest link already requested a view. Leave it alone.
    local scale=levels[1].scale
    if not positive(scale) or not positive(container.targetScale)
       or math.abs(container.targetScale-scale)>0.00001
       or (container.IsPanning and container:IsPanning()) then return end
    local desired=view.factor*base
    for _,level in ipairs(levels) do
        if positive(level.scale) and math.abs(level.scale-desired)<math.abs(scale-desired) then
            scale=level.scale
        end
    end
    if scale==levels[1].scale then return end
    if container.SetZoomTarget then container:SetZoomTarget(scale) end
    container:InstantPanAndZoom(scale,coord(view.x) or 0.5,coord(view.y) or 0.5,true)
end

local function refresh()
    pending = false
    if not map:IsShown() then return end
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
    ready=nil
    if type(levels) ~= "table" or #levels == 0 then return end
    local id = map:GetMapID()
    if not wanted or (issecretvalue and issecretvalue(id)) or id~=wanted or gamepad() then
        withdraw(levels)
        return
    end
    local base=container.baseScale
    if not positive(base) then return end
    if not extra then withdraw(levels) end
    if not applied and not stock(levels,id,base) then return end
    if extra and not applied then extend(levels,base) end
    if restoring then
        restoring=false
        restore(levels,base,ns.db.views[id])
    end
    ready=levels
end

-- Wait until the native SetMapID/RefreshDetailLayers/pin pass finishes.
local function queue()
    if pending or not (wanted or applied) then return end
    pending = true
    C_Timer.After(0, refresh)
end

function ns.SyncZoom(frame, mapID, enabled)
    if not container then
        if not mapID then return end
        local scroll = frame and frame.ScrollContainer
        if not (scroll and scroll.CreateZoomLevels and C_Map and C_Map.GetMapArtLayers
                and hooksecurefunc and C_Timer and C_Timer.After) then return end
        map, container = frame, scroll
        hooksecurefunc(container, "CreateZoomLevels", function()
            -- A resize builds a new scale range and resets the view.
            ready,restoring=nil,true
            queue()
        end)
        if map.InitializeGamepad then hooksecurefunc(map, "InitializeGamepad", queue) end
        if map.UninitializeGamepad then hooksecurefunc(map, "UninitializeGamepad", queue) end
    end
    if frame ~= map then return end
    if type(ns.db.views)~="table" then ns.db.views={} end
    if wanted~=mapID then ready,restoring=nil,true end
    wanted,extra = mapID,enabled
    queue()
end
