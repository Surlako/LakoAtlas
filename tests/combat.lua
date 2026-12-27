-- Real view and pin guards with the call order of Forever's AcquirePin.
-- Model a secure first open, then reject protected calls on a dirty map.
local data,modules=...
local locked,dirty,shown,unsafe=false,false,false,nil
local now,id=1,1434
local function noop() end
local frames,timers,pools={},{},{}
local function frame()
    return {SetScript=function(self,k,fn) self[k]=fn end,RegisterEvent=noop,UnregisterEvent=noop,
        HookScript=function(self,k,fn) self[k]=fn end,IsForbidden=function(self) return self.forbidden end}
end
function CreateFrame()
    local f=frame()
    frames[#frames+1]=f
    return f
end
function hooksecurefunc(obj,k,fn)
    local orig=assert(obj[k])
    obj[k]=function(...) orig(...) fn(...) end
end
function InCombatLockdown() return locked end
function GetTime() return now end
local sc,map=frame(),frame()
sc.MarkCanvasDirty=noop
map.ScrollContainer,WorldMapFrame,SlashCmdList=sc,map,{}
map.GetPinFrameLevelsManager=noop
map.UnregisterPin=noop
function map:GetMapID() return id end
function map:IsShown() return shown end
function map:GetNumActivePinsByTemplate(t) return pools[t] and pools[t].count or 0 end
local enumerations=0
function map:EnumeratePinsByTemplate(t)
    enumerations=enumerations+1
    return next,pools[t].active
end
function issecurevariable(obj,key)
    assert(obj==sc)
    return not dirty and key~=unsafe
end
function issecretvalue() return false end
InputUtil=nil
C_Timer={After=function(seconds,fn) assert(seconds==0) timers[#timers+1]=fn end}
local function run()
    local todo=timers
    timers={}
    for _,fn in ipairs(todo) do fn() end
end
C_Map={GetMapArtLayers=function() return {{minScale=1,maxScale=2}} end}
function sc:CreateZoomLevels()
    self.zoomLevels={{scale=1,layerIndex=1},{scale=2,layerIndex=1}}
    self.baseScale,self.currentScale,self.targetScale=1,1,1
end
function sc:SetZoomTarget(_) error("unnecessary target write") end
function sc:InstantPanAndZoom(s,x,y,instant)
    assert(not locked and shown and instant)
    self.currentScale,self.targetScale=s,s
    self.currentScrollX,self.currentScrollY=x,y
    dirty=true
end
local passCalls,propCalls=0,0
local function guard(p)
    assert(p.owningMap==map and not p.forbidden)
    assert(not (locked and (dirty or unsafe)),"protected mouse input in combat")
end
local function buttons(p,button)
    guard(p)
    p.button=button
    passCalls=passCalls+1
end
local function clicks(p,value)
    guard(p)
    p.propagate=value
    propCalls=propCalls+1
end
local function pass(p,button)
    p:SetPassThroughButtons()
    p:SetPassThroughButtons(button)
end
local function propagate(p) p:SetPropagateMouseClicks(p.allow) end
MapCanvasPinMixin={CheckMouseButtonPassthrough=pass}
SuperTrackablePinMixin={UpdateMousePropagation=propagate}
local function makePin()
    local p=frame()
    p.CheckMouseButtonPassthrough,p.UpdateMousePropagation=pass,propagate
    p.SetPassThroughButtons,p.SetPropagateMouseClicks=buttons,clicks
    function p:IsShown() return self.shown end
    function p:GetMap() return self.owningMap end
    function p:IsProtected() return self.protected end
    return p
end
local function acquire(p,t,track,skip)
    local pool=pools[t] or {count=0,active={}}
    pools[t]=pool
    pool.active[p],pool.count=true,pool.count+1
    p.owningMap,p.pinTemplate=map,t
    sc:MarkCanvasDirty()
    p.shown=true
    if skip then return end
    if track then p:UpdateMousePropagation() end
    p:CheckMouseButtonPassthrough("RightButton")
end
local function release(p)
    local pool=pools[p.pinTemplate]
    pool.active[p],pool.count=nil,pool.count-1
    map:UnregisterPin(p)
    p.shown,p.owningMap,p.pinTemplate=false,nil,nil
    sc:MarkCanvasDirty()
end
LakoAtlasDB={views={[id]={factor=5,x=0.36,y=0.51}}}
local ns={zones=data.zones,CreateControls=noop,ShowControls=noop,AttachSocial=noop,
          HideNames=noop,ClearTerrain=noop}
modules["Zoom.lua"]("LakoAtlas",ns)
modules["Atlas.lua"]("LakoAtlas",ns)
local events=frames[1]
events:OnEvent("ADDON_LOADED","LakoAtlas")
events:OnEvent("PLAYER_LOGIN")
local function combat(v)
    locked=v
    events:OnEvent(v and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    if not v and frames[2] then frames[2]:OnEvent("PLAYER_REGEN_ENABLED") end
end
local offer,quest=makePin(),makePin()
local q,o="QuestPinTemplate","QuestOfferPinTemplate"
-- A clean canvas in combat keeps its native handlers and click behavior.
combat(true)
acquire(offer,o,true)
assert(passCalls==2 and propCalls==1 and offer.UpdateMousePropagation==propagate)
release(offer)
-- Already changed current values also flow through MarkCanvasDirty.
unsafe="currentScrollX"
acquire(quest,q)
assert(passCalls==2)
combat(false)
assert(passCalls==4 and quest.button=="RightButton")
unsafe=nil
release(quest)
-- Saved zoom actually affects the next refresh. Do not rely solely on
-- issecurevariable to spot addon view changes.
shown=true
sc:CreateZoomLevels()
ns.SyncZoom(map,id,true)
run()
assert(dirty and sc.currentScale==5 and sc.currentScrollX==0.36)
dirty=false
function issecurevariable() return true end
combat(true)
assert(not ns.CanEditView(map,sc))
acquire(quest,q)
dirty=true
acquire(offer,o,true)
local scans=enumerations
for i=1,100 do sc:MarkCanvasDirty() end
assert(scans==enumerations)
for _,name in ipairs({"NaowhForeverQuestObjectivePinTemplate","NaowhForeverQuestGiverPinTemplate",
    "NaowhForeverAttunementPinTemplate","QuestieFrame1","GroupMembersPinTemplate","ForeignPinTemplate"}) do
    local p=makePin()
    acquire(p,name,false,true)
    assert(p.CheckMouseButtonPassthrough==pass and p.UpdateMousePropagation==propagate)
end
for _,field in ipairs({"forbidden","protected"}) do
    local p=makePin()
    p[field]=true
    acquire(p,q,false,true)
    assert(p.CheckMouseButtonPassthrough==pass and p.UpdateMousePropagation==propagate)
end
assert(scans+2==enumerations)
local other=makePin()
other.CheckMouseButtonPassthrough,other.UpdateMousePropagation=noop,noop
acquire(other,o,true)
assert(other.CheckMouseButtonPassthrough==noop and other.UpdateMousePropagation==noop)
-- One reused offer no longer requests propagation. Another one needs it.
local tracked=makePin()
tracked.allow=false
acquire(tracked,o,true)
tracked.allow=true
release(offer)
acquire(offer,o,false)
release(quest)
assert(passCalls==4 and propCalls==1)
local extended=#sc.zoomLevels
assert(extended>2)
shown=false
map:OnHide()
assert(#sc.zoomLevels==extended)
combat(false)
assert(#sc.zoomLevels==2 and ns.db.views[id].factor==5)
assert(passCalls==8 and propCalls==2 and tracked.propagate==true)
for _,p in ipairs({quest,offer,tracked}) do
    assert(p.CheckMouseButtonPassthrough==pass and p.UpdateMousePropagation==propagate)
    assert(p.SetPassThroughButtons==buttons and p.SetPropagateMouseClicks==clicks)
end
assert(MapCanvasPinMixin.CheckMouseButtonPassthrough==pass and SuperTrackablePinMixin.UpdateMousePropagation==propagate)
-- Closing mid-combat and reopening in the next fight preserves the view.
combat(true)
shown=true
sc:CreateZoomLevels()
ns.SyncZoom(map,id,true)
run()
assert(#sc.zoomLevels==2 and sc.currentScale==1)
combat(false)
assert(sc.currentScale==5 and sc.currentScrollY==0.51)
shown=false
map:OnHide()
assert(#sc.zoomLevels==2)
-- A stale timer must never write through a replaced controller.
shown=true
sc:CreateZoomLevels()
ns.SyncZoom(map,id,true)
map.ScrollContainer=frame()
run()
assert(sc.currentScale==1 and #sc.zoomLevels==2)
map.ScrollContainer=sc
assert(ns.CanEditView(map,sc))
sc.forbidden=true
assert(not ns.CanEditView(map,sc))
issecurevariable=nil
