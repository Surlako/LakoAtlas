-- Drive Atlas's own scheduler at 120 Hz without requiring a WoW client.
local data, modules = ...
local now, id, mode = 0, 1413, "missing"
local reads, sizes, clears, draws, rebinds = 0, 0, 0, 0, 0
local events, art, active
local function noop() end
local function set(self,key,fn) self[key]=fn end
local function frame()
    return {SetScript=set, HookScript=set, RegisterEvent=noop, SetParent=noop,
        SetAllPoints=noop, ClearAllPoints=noop, EnableMouse=noop,
        GetEffectiveScale=function() return 1 end, GetFrameLevel=function() return 2003 end,
        Show=function(self) self.shown=true end, Hide=function(self) self.shown=false end}
end
function CreateFrame()
    local f=frame()
    if not events then events=f else art=f end
    return f
end
function GetTime() return now end
function InCombatLockdown() return false end
function hooksecurefunc(obj,key,fn) obj[key]=fn end
UIParent, SlashCmdList, LakoAtlasDB = frame(), {}, {}
C_MapExplorationInfo=nil
C_Map={GetMapArtLayers=function(mapID)
    assert(mapID==id and data.zones[id])
    reads=reads+1
    if mode=="ready" or (mode=="alternate" and reads%2==0) then
        return {{layerWidth=1002,layerHeight=668}}
    elseif mode=="invalid" then
        return {{layerWidth=0,layerHeight=668}}
    end
end}
local child, map = frame(), frame()
local width=668
function child:GetSize() sizes=sizes+1 return width,446 end
WorldMapFrame=map
map.ScrollContainer={Child=child}
map.OnMapChanged=noop
function map:GetMapID() return id end
function map:IsShown() return true end
function map:GetPinFrameLevelsManager() return self end
function map:GetValidFrameLevel(key)
    return key=="PIN_FRAME_LEVEL_MAP_EXPLORATION" and 2002 or 2007
end
local ns={zones=data.zones,CreateControls=noop,ShowControls=noop,UpdateControls=noop,
    AttachSocial=noop,HideNames=noop,DrawNames=noop,SyncZoom=noop,RememberZoom=noop,
    CloseZoom=noop,ClearTerrain=function() clears=clears+1 active=nil end,
    RefreshMasks=function() rebinds=rebinds+1 end,
    DrawTerrain=function(_,zone,w,h)
        assert(zone==id and w==width and h==446)
        active,draws=zone,draws+1
        return {masks=1}
    end}
modules["Atlas.lua"]("LakoAtlas",ns)
events:OnEvent("ADDON_LOADED","LakoAtlas")
events:OnEvent("PLAYER_LOGIN")
local function frames(count)
    for i=1,count do
        now=now+1/120
        events:OnUpdate(1/120)
    end
end

-- One attempt plus six increasingly spaced retries, then wait for a signal.
frames(240)
assert(reads<=5 and clears==1 and draws==0)
frames(1200)
assert(reads==7 and sizes==7)
frames(1200)
assert(reads==7 and sizes==7 and clears==1)
mode="ready"
events:OnEvent("MAP_EXPLORATION_UPDATED")
frames(1)
assert(art.shown and active==id and draws==1)
frames(60)
assert(rebinds==1 and draws==1)

-- A zero-sized or temporarily detached canvas must hide the old overlay.
-- Recover at identical dimensions and still perform a delayed mask rebind.
local before=sizes
width=0
frames(60)
assert(not art.shown and not active and sizes-before<=3)
map.ScrollContainer.Child=nil
frames(60)
assert(not art.shown)
map.ScrollContainer.Child,width=child,668
frames(180)
assert(art.shown and active==id and draws==2 and rebinds==2)

-- A resize at the same instant as a delayed recheck needs new geometry.
map:OnSizeChanged()
frames(1)
before=draws
width=720
now=now+0.4
events:OnUpdate(0.4)
assert(draws==before+1)

-- Map changes take precedence over a running retry, including when only
-- the map ID changes. Never carry detailed art onto a continent.
mode="invalid"
map:OnSizeChanged()
frames(1)
assert(not art.shown)
id,mode=1434,"ready"
map:OnMapChanged()
frames(1)
assert(art.shown and active==1434)
mode="missing"
map:OnSizeChanged()
frames(60)
before=reads
id=1415
frames(120)
assert(not art.shown and not active and reads==before)
id,mode=1413,"ready"
frames(8)
assert(art.shown and active==1413)

-- If every delayed recheck fails, a successful retry must not replenish
-- the retry budget. Reopening or requesting a refresh starts a new one.
reads,mode=0,"alternate"
map:OnSizeChanged()
frames(1800)
assert(reads==13 and not art.shown and not active)
mode="ready"
SlashCmdList.LAKOATLAS("refresh")
frames(1)
assert(art.shown and active==id)
mode="missing"
map:OnSizeChanged()
frames(1)
map:OnHide()
assert(not events.OnUpdate and not art.shown)
mode="ready"
map:OnShow()
frames(1)
assert(art.shown and active==id)
