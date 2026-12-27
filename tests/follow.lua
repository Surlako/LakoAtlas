-- Drive the real Atlas event loop, including the scroll controller's eased pan.
local data, modules = ...
local clock, playerX, overMap, combat = 0, 0.6, true, false
local focus, owner, hit, events = {}, nil, nil, nil
local function noop() end
local function yes() return true end
local function frame()
    return {SetScript=function(self,key,fn) self[key]=fn end, HookScript=function(self,key,fn) self[key]=fn end,
        RegisterEvent=noop, Hide=noop, Show=noop, SetParent=noop, SetAllPoints=noop,
        ClearAllPoints=noop, EnableMouse=noop, GetFrameLevel=function() return 2003 end,
        GetEffectiveScale=function() return 1 end, GetSize=function() return 668,446 end}
end
function CreateFrame()
    local f=frame()
    events=events or f
    return f
end
function GetTime() return clock end
function InCombatLockdown() return combat end
function GetMouseFoci() return focus end
function issecretvalue(v) return v=="secret" end
GameTooltip={IsShown=function() return owner~=nil end, GetOwner=function() return owner end}
UIParent=frame()
SlashCmdList={}
LakoAtlasDB={follow=true,repairs=false}
C_MapExplorationInfo=nil
C_Map={
    GetMapArtLayers=function() return {{layerWidth=1002,layerHeight=668}} end,
    GetPlayerMapPosition=function() return {GetXY=function() return playerX,0.4 end} end,
}
local calls=0
local sc={Child=frame(), currentScale=2, baseScale=1, targetScale=2,
    currentScrollX=0.5,currentScrollY=0.5,scrollXExtentsMin=0.25,scrollXExtentsMax=0.75,
    scrollYExtentsMin=0.25,scrollYExtentsMax=0.75}
sc.MarkCanvasDirty=noop
MapCanvasPinMixin={CheckMouseButtonPassthrough=noop}
function hooksecurefunc(obj,k,fn)
    assert(obj==sc and k=="MarkCanvasDirty")
    obj[k]=fn
end
function sc:IsMouseOver() return overMap end
function sc:IsPanning() return self.dragging end
function sc:SetPanTarget(x,y)
    assert(not combat)
    calls=calls+1
    self.targetScrollX,self.targetScrollY=x,y
end
local map=frame()
WorldMapFrame=map
map.ScrollContainer=sc
map.IsShown=yes
map.GetMapID=function() return 1434 end
map.GetPinFrameLevelsManager=function() return map end
map.GetValidFrameLevel=function(_,k) return k=="PIN_FRAME_LEVEL_MAP_EXPLORATION" and 2002 or 2007 end
map.GetNormalizedCursorPosition=function() return 0.3,0.6 end
local blob={pinTemplate="QuestBlobPinTemplate",questID=333,IsVisible=yes}
function blob:UpdateMouseOverTooltip(x,y)
    assert(x==0.3 and y==0.6)
    return hit,2
end
function map:EnumeratePinsByTemplate(t)
    assert(t=="QuestBlobPinTemplate")
    return next,{[blob]=true}
end
local icon={GetName=function() return "QuestieFrame123" end,data={},miniMapIcon=false}
local ns={zones=data.zones,CreateControls=noop,ShowControls=noop,UpdateControls=noop,AttachSocial=noop,
    HideNames=noop,DrawNames=noop,ClearTerrain=noop,SyncZoom=noop,RememberZoom=noop,CloseZoom=noop,
    DrawTerrain=function() return {masks=0} end}
modules["Atlas.lua"]("LakoAtlas",ns)
events:OnEvent("ADDON_LOADED","LakoAtlas")
events:OnEvent("PLAYER_LOGIN")
local function step(dt,expected)
    clock=clock+dt
    local before=calls
    events:OnUpdate(dt)
    assert(calls-before==expected,("at %.2f got %d pans, expected %d"):format(clock,calls-before,expected))
end

-- Merely focusing the full-map pin is not a hit. Freeze our own pending
-- movement once, then hold indefinitely, even across adjacent icons.
focus={blob}
step(0.1,1)
assert(sc.targetScrollX==0.6)
focus={blob,{GetParent=function() return icon end}}
step(0.1,1)
assert(sc.targetScrollX==0.5 and sc.targetScrollY==0.5)
playerX=0.7
step(22,0)
focus={icon}
step(1,0)
focus={}
step(4.9,0)
step(0.2,1)
assert(sc.targetScrollX==playerX)
-- Naowh Forever's map pins can own the tooltip or have a focused child.
-- Givers stop an in-flight pan. Objectives, path dots and hand-ins share
-- a template. Moving between pins keeps extending the same hover pause.
local giver={pinTemplate="NaowhForeverQuestGiverPinTemplate",IsVisible=yes}
local objective={pinTemplate="NaowhForeverQuestObjectivePinTemplate",IsVisible=yes}
local attune={pinTemplate="NaowhForeverAttunementPinTemplate",IsVisible=yes}
focus={giver}
step(0.1,1)
assert(sc.targetScrollX==sc.currentScrollX and sc.targetScrollY==sc.currentScrollY)
playerX=0.67
step(7,0)
focus={{GetParent=function() return objective end}}
step(6,0)
focus,owner={},objective
step(6,0)
owner=nil
step(4.9,0)
step(0.2,1)
assert(sc.targetScrollX==playerX)
sc.currentScrollX,sc.currentScrollY=sc.targetScrollX,sc.targetScrollY
owner=attune
playerX=0.68
step(0.1,0)
owner=nil
step(4.9,0)
step(0.2,1)
-- The minimap reuses the tooltip handler on a plain button. Non-quest
-- templates and hidden pins must also leave following active.
focus={{pinTemplate="NaowhForeverGatheredPinTemplate"},
       {pinTemplate="NaowhForeverRarePinTemplate"},
       {pinTemplate=giver.pinTemplate,IsVisible=function() return false end}}
owner={quests={123},Icon={}}
playerX=0.69
step(0.1,1)
focus,owner={},nil
-- A native blue area can be under a different tooltip. Do not disturb
-- another addon's target or skip re-centering a stationary player.
sc.targetScrollX=0.45
owner,hit={},4321
step(0.1,0)
assert(sc.targetScrollX==0.45)
step(8,0)
owner,hit=nil,nil
step(4.9,0)
step(0.2,1)
-- A tooltip owner alone also identifies Questie paths and native areas.
sc.currentScrollX,sc.currentScrollY=sc.targetScrollX,sc.targetScrollY
owner=icon
playerX=0.62
step(1,0)
owner=blob
step(9,0)
owner=nil
step(5.1,1)
-- The longer manual delay survives a short hover, and a late hover
-- extends it. Ordinary zoom does not schedule another pause.
sc.dragging=true
sc.targetScrollX=0.53
step(1,0)
sc.dragging=false
step(1,0)
focus={giver}
step(2,0)
focus={}
step(17.9,0)
step(0.2,1)
sc.dragging=true
sc.targetScrollX=0.55
step(1,0)
sc.dragging=false
step(1,0)
focus={icon}
step(19,0)
focus={}
step(4.9,0)
step(0.2,1)
sc.targetScale,sc.targetScrollX=3,0.57
step(1,0)
sc.currentScale=3
step(1,1)
-- Minimap icons, blank terrain, hidden pins, secret values, and non-map
-- hovers must not turn into a pause. A failing API cannot kill terrain.
icon.miniMapIcon=true
focus={icon}
playerX=0.61
step(1,1)
icon.miniMapIcon=false
icon.texture={GetVertexColor=function() return 1,1,1,0 end}
playerX=0.615
step(1,1)
icon.texture=nil
overMap=false
playerX=0.62
step(1,1)
overMap=true
focus={}
blob.IsVisible=function() return false end
hit=4321
playerX=0.625
step(1,1)
blob.IsVisible=yes
hit="secret"
playerX=0.63
step(1,1)
blob.UpdateMouseOverTooltip=function() error("unavailable") end
playerX=0.64
step(1,1)
-- A close or a follow toggle clears pauses and cached targets.
owner=icon
sc.currentScrollX=sc.targetScrollX
step(1,0)
owner=nil
map:OnHide()
sc.targetScrollX,sc.targetScrollY=0.5,0.5
map:OnShow()
step(0.1,1)
focus={{pinTemplate="QuestPinTemplate"}}
step(1,0)
ns.Toggle("follow")
focus={}
playerX=0.65
step(0.1,0)
ns.Toggle("follow")
combat=true
step(0.1,0)
combat=false
step(0.1,1)
-- A saved opt-out survives login. Switching repairs must still redraw on a
-- slow frame, without resetting follow or moving a stationary player.
assert(ns.db.repairs==false)
local draws=0
ns.DrawTerrain=function()
    draws=draws+1
    assert(ns.db.repairs==(draws==1))
    return {masks=0}
end
ns.Toggle("repairs")
step(1,0)
assert(draws==1 and ns.db.follow)
ns.Toggle("repairs")
step(0.1,0)
assert(draws==2 and ns.db.follow)
-- Zooming out to a continent or the world clears our detailed layer. The
-- repairs switch must never redraw it or pan the native map at these levels.
ns.Toggle("repairs")
local clears=0
ns.ClearTerrain=function() clears=clears+1 end
for _,id in ipairs({1415,947,1414}) do
    map.GetMapID=function() return id end
    step(1,0)
    ns.Toggle("repairs")
    step(0.1,0)
    assert(draws==2 and ns.db.follow)
end
assert(clears>0)
