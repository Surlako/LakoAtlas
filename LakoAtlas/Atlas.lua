-- LakoAtlas • one view per native zone, no map routing or replacement pins.
local addon, ns = ...
local events = CreateFrame("Frame")
local defaults = { enabled=true, fog=true, labels=true, zoom=true, follow=false,
                   button=true, right=false, friends=true, guild=true, share=false }
local map, art, canvas, lastID, width, height, metrics, nameScale, lastProblem
local namePanX, namePanY
local late, dirty, elapsed, failed = 0, true, 0, false
local lastX, lastY, lastZoom, pauseUntil, dragging = nil,nil,nil,0,false

local function tell(s)
    print("|cfff0bf72Lako|rAtlas  " .. s)
end

local function plain(x)
    return not (issecretvalue and issecretvalue(x))
end

local function positive(n)
    return plain(n) and type(n)=="number" and n>0 and n<math.huge
end

local function readID()
    local id = map:GetMapID()
    if positive(id) then return id end
end

local function playerReset()
    lastX,lastY,lastZoom,pauseUntil,dragging = nil,nil,nil,0,false
end

local function centerPlayer(id)
    local sc = map.ScrollContainer
    if not ns.db.follow or not sc.SetPanTarget or InCombatLockdown()
       or (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()) then return end
    local now = GetTime()
    if sc.IsPanning and sc:IsPanning() then
        dragging = true
        return
    elseif dragging then
        pauseUntil,dragging,lastX = now+20,false,nil
    end
    if now < pauseUntil or not positive(sc.currentScale) or not positive(sc.baseScale)
       or sc.currentScale <= sc.baseScale*1.001 or not plain(sc.targetScale)
       or sc.currentScale ~= sc.targetScale then return end
    if not (positive(sc.scrollXExtentsMax) and positive(sc.scrollYExtentsMax)
            and plain(sc.scrollXExtentsMin) and plain(sc.scrollYExtentsMin)
            and sc.scrollXExtentsMin and sc.scrollYExtentsMin) then return end
    local pos = C_Map.GetPlayerMapPosition(id,"player")
    if not plain(pos) or not pos then return end
    local x,y = pos:GetXY()
    if not plain(x) or not plain(y) or type(x)~="number" or type(y)~="number"
       or x<0 or y<0 or x>1 or y>1 or (x==0 and y==0) then return end
    if x==lastX and y==lastY and lastZoom==sc.currentScale then return end
    lastX,lastY,lastZoom=x,y,sc.currentScale
    sc:SetPanTarget(math.max(sc.scrollXExtentsMin,math.min(sc.scrollXExtentsMax,x)),
                    math.max(sc.scrollYExtentsMin,math.min(sc.scrollYExtentsMax,y)))
end

-- Keep all of Blizzard's layers and pins intact. Forever has several free
-- levels between the map exploration drawings and the blue quest areas.
local function canvasLayer(child)
    local manager = map:GetPinFrameLevelsManager()
    if not manager then return end
    local low = manager:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION")
    local high = manager:GetValidFrameLevel("PIN_FRAME_LEVEL_QUEST_BLOB")
    if not positive(low) or not positive(high) or low+1>=high then return end
    if not art then
        art = CreateFrame("Frame",nil,child)
        art:Hide()
        art:EnableMouse(false)
        -- Interior maps, Zephras Isle and loading terrain use a dark backing.
        local backing = art:CreateTexture(nil, "BACKGROUND", nil, -8)
        backing:SetAllPoints(art)
        backing:SetColorTexture(0, 0, 0, 1)
    end
    if child~=canvas then
        canvas = child
        art:SetParent(child)
        art:ClearAllPoints()
        art:SetAllPoints(child)
    end
    if art:GetFrameLevel() ~= low+1 then art:SetFrameLevel(low+1) end
    return art
end

local function clear()
    if art then art:Hide() end
    ns.HideNames()
    ns.ClearTerrain()
    metrics,nameScale = nil,nil
end

local function schedule()
    dirty,failed,late = true,false,GetTime()+0.35
end

local function update()
    local id = readID()
    local now = GetTime()
    if id ~= lastID then
        clear()
        playerReset()
        lastID = id
        schedule()
    end
    if late>0 and now>=late then
        dirty,late = true,0
    end
    if failed then return end
    local zone = ns.zones[id]
    if not zone or not ns.db.enabled then
        if dirty then
            clear()
            ns.SyncZoom(map,id,false)
            ns.ShowControls(zone~=nil)
            dirty = false
        end
        return
    end
    local sc = map.ScrollContainer
    local child = map.GetCanvas and map:GetCanvas() or sc.Child
    if not child then return end
    local w,h = child:GetSize()
    if not positive(w) or not positive(h) then return end
    if dirty or child~=canvas or width~=w or height~=h then
        local layers = C_Map.GetMapArtLayers(id)
        local layer = layers and layers[1]
        if not (layer and positive(layer.layerWidth) and positive(layer.layerHeight)) then
            clear()
            return
        end
        if not canvasLayer(child) then error("Missing exploration or quest layer") end
        local revealed
        if not zone.city and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures then
            revealed = C_MapExplorationInfo.GetExploredMapTextures(id)
        end
        width,height = w,h
        -- A second read after opening handles the client's delayed exploration
        -- data. Never retain one character's discoveries in saved variables.
        if not dirty or late>0 or not metrics or metrics.readCount~=(revealed and #revealed or 0) then
            metrics = ns.DrawTerrain(art,id,w,h,revealed,layer,ns.db.fog)
            metrics.readCount = revealed and #revealed or 0
            nameScale = nil
        elseif metrics.masks>0 then
            -- Delayed load of an alpha channel can leave the first reveal
            -- rectangular. Rebind once without unloading any streamed file.
            ns.RefreshMasks()
        end
        art:Show()
        ns.ShowControls(true)
        ns.SyncZoom(map,id,ns.db.zoom)
        dirty,lastProblem = false,nil
    end
    local scale = child:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local px = positive(sc.currentScrollX) and sc.currentScrollX or 0.5
    local py = positive(sc.currentScrollY) and sc.currentScrollY or 0.5
    if positive(scale) and (not nameScale or math.abs(scale-nameScale)>0.001
        or (ns.db.labels and not zone.city and
            (math.abs(px-namePanX)*w*scale>1 or math.abs(py-namePanY)*h*scale>1))) then
        nameScale, namePanX, namePanY = scale, px, py
        ns.DrawNames(art,id,w,h,scale,metrics,sc)
    end
    centerPlayer(id)
end

-- Run outside Blizzard's map/quest callbacks. Poll only while M is open.
-- The terrain follows the canvas natively and is not rebuilt when scrolling.
local function tick(_, dt)
    elapsed=elapsed+dt
    if not dirty and elapsed<0.05 then return end
    elapsed=0
    local ok,err = pcall(update)
    if not ok then
        failed,dirty,late = true,false,0
        if art then art:Hide() end
        ns.SyncZoom(map,lastID,false)
        local detail = tostring(err)
        if detail~=lastProblem then
            lastProblem = detail
            tell("Blizzard map restored. " .. detail)
        end
    end
end

local function opened()
    schedule()
    events:SetScript("OnUpdate",tick)
end

local function closed()
    events:SetScript("OnUpdate",nil)
    clear()
    ns.ShowControls(false)
    lastID = nil
    playerReset()
end

local function changeMap()
    if map:IsShown() then
        if art and readID()~=lastID then art:Hide() end
        schedule()
    end
end

local function attach()
    if map then return end
    local frame = WorldMapFrame
    if not (frame and frame.ScrollContainer and frame.GetPinFrameLevelsManager) then return end
    map = frame
    ns.CreateControls(map)
    map:HookScript("OnShow",opened)
    map:HookScript("OnHide",closed)
    map:HookScript("OnSizeChanged",schedule)
    if map.OnMapChanged then hooksecurefunc(map,"OnMapChanged",changeMap) end
    if map:IsShown() then opened() end
    ns.AttachSocial(map)
end

function ns.Toggle(key)
    if defaults[key]==nil then return end
    ns.db[key] = not ns.db[key]
    if key=="follow" or key=="enabled" then playerReset() end
    ns.UpdateControls()
    if key=="friends" or key=="guild" or key=="share" then
        ns.RefreshSocial()
        return
    end
    if key=="button" then ns.SocialDirty() end
    if map and map:IsShown() then
        ns.ShowControls(ns.zones[readID()]~=nil)
        schedule()
    end
end

local function command(msg)
    local key = (msg or ""):lower():match("^%s*(%S*)")
    if key=="" then
        if ns.ToggleMenu() then return end
    elseif key=="social" then
        tell(ns.SocialStatus())
        return
    elseif key=="status" then
        if lastProblem then tell(lastProblem) return end
        local zone = ns.zones[lastID]
        if not zone or not metrics then
            tell("Blizzard map. Open a zone or capital with M. Terrain is " .. (ns.db.enabled and "on." or "off."))
            return
        end
        if zone.city then
            tell(("%s (%d)  •  %d terrain tiles  •  %d building tiles"):format(
                zone.name,lastID,metrics.tiles-metrics.buildings,metrics.buildings))
            return
        end
        tell(("%s (%d)  •  %d tiles  •  %d/%d map pieces explored  •  %d masks  •  %s"):format(
            zone.name,lastID,metrics.tiles,metrics.known,metrics.total,metrics.masks,
            metrics.gray and "grayscale on" or "full color"))
        return
    elseif key=="refresh" then
        schedule()
        return
    elseif key=="on" or key=="off" then
        if ns.db.enabled~=(key=="on") then ns.Toggle("enabled") end
        tell("Terrain " .. key)
        return
    elseif defaults[key]~=nil then
        ns.Toggle(key)
        tell((ns.caption[key] or key) .. (ns.db[key] and "  |cff65dfbdON|r" or "  OFF"))
        return
    end
    tell("Open a zone with M. /lakoatlas  on | off | fog | labels | zoom | follow | friends | guild | share | social | button | status | refresh")
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("ZONE_CHANGED")
events:RegisterEvent("MAP_EXPLORATION_UPDATED")
events:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" and name==addon then
        if type(LakoAtlasDB)~="table" then LakoAtlasDB={} end
        ns.db = LakoAtlasDB
        for k,v in pairs(defaults) do
            if type(ns.db[k])~="boolean" then ns.db[k]=v end
        end
        SLASH_LAKOATLAS1, SLASH_LAKOATLAS2 = "/lakoatlas", "/latlas"
        SlashCmdList.LAKOATLAS = command
    elseif event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD"
        or (event=="ADDON_LOADED" and name=="Blizzard_WorldMap" and ns.db) then
        attach()
        schedule()
    elseif event~="ADDON_LOADED" and map and map:IsShown() then
        schedule()
    end
end)
