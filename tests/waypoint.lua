-- Simulate the Forever waypoint provider and the order inside AcquirePin.
-- The live game blocks the mouse setter on an addon-tainted path in combat.
local _, modules = ...
local events, combat, shown, active = nil, false, false, {}
local calls, hooks, acquired = 0, 0, 0
local function noop() end
local template = "WaypointLocationPinTemplate"
local scroll = {MarkCanvasDirty=noop}
local map = {ScrollContainer=scroll, GetPinFrameLevelsManager=noop, HookScript=noop}
function map:IsShown() return shown end
function map:EnumeratePinsByTemplate(name)
    if name~=template then return noop end
    return next, active
end
function CreateFrame()
    events={RegisterEvent=noop, SetScript=function(self,k,f) self[k]=f end}
    return events
end
function hooksecurefunc(object, key, hook)
    assert(object==scroll and key=="MarkCanvasDirty")
    local original=object[key]
    hooks=hooks+1
    object[key]=function(...) original(...) hook(...) end
end
function InCombatLockdown() return combat end
function GetTime() return 1 end
local function setter(self, button)
    assert(not combat,"blocked SetPassThroughButtons")
    assert(self:GetMap()==map)
    self.button=button
    calls=calls+1
end
local function stock(self, button)
    self:SetPassThroughButtons()
    self:SetPassThroughButtons(button)
end
MapCanvasPinMixin={CheckMouseButtonPassthrough=stock}
WaypointLocationPinMixin={CheckMouseButtonPassthrough=stock}
local function pin()
    return {SetPassThroughButtons=setter,CheckMouseButtonPassthrough=stock,
        GetMap=function(self) return self.owningMap end,
        IsForbidden=function(self) return self.forbidden end}
end
local function release(p)
    active[p]=nil
    p.pinTemplate,p.owningMap=nil,nil
    scroll:MarkCanvasDirty()
end
local function acquire(p)
    p.pinTemplate,p.owningMap=template,map
    active[p]=true
    scroll:MarkCanvasDirty()
    acquired=acquired+1
    p:CheckMouseButtonPassthrough("RightButton")
end
local function regen()
    combat=false
    events:OnEvent("PLAYER_REGEN_ENABLED")
end
WorldMapFrame,SlashCmdList,LakoAtlasDB=map,{},{}
local ns={CreateControls=noop,AttachSocial=noop,ShowControls=noop,zones={}}
modules["Atlas.lua"]("LakoAtlas",ns)
events:OnEvent("ADDON_LOADED","LakoAtlas")
events:OnEvent("PLAYER_LOGIN")
events:OnEvent("PLAYER_ENTERING_WORLD")
local old=pin()
acquire(old)
assert(calls==2 and old.button=="RightButton")
release(old)
-- First appearance in a fight, repeated refresh, and release before combat ends.
combat,shown=true,true
local fresh=pin()
acquire(fresh)
release(fresh)
acquire(fresh)
release(fresh)
acquire(old)
assert(hooks==1 and calls==2 and acquired==4)
assert(old.SetPassThroughButtons==setter and MapCanvasPinMixin.CheckMouseButtonPassthrough==stock)
assert(WaypointLocationPinMixin.CheckMouseButtonPassthrough==stock)
shown=false
regen()
assert(calls==4 and old.button=="RightButton" and not fresh.button)
assert(fresh.CheckMouseButtonPassthrough==stock and old.CheckMouseButtonPassthrough==stock)
regen()
assert(calls==4)
-- Only the most recent request should run once, even on a reused pin.
combat,shown=true,true
release(old)
acquire(old)
old:CheckMouseButtonPassthrough("MiddleButton")
assert(calls==4)
regen()
assert(calls==6 and old.button=="MiddleButton")
release(old)
acquire(old)
assert(calls==8 and old.button=="RightButton")
release(old)
-- Respect forbidden frames, unrelated pins and other addons' own handlers.
local other,locked,foreign=pin(),pin(),pin()
locked.forbidden=true
active[locked]=true
other.pinTemplate="QuestPinTemplate"
foreign.CheckMouseButtonPassthrough=noop
combat=true
acquire(foreign)
assert(locked.CheckMouseButtonPassthrough==stock and other.CheckMouseButtonPassthrough==stock)
assert(foreign.CheckMouseButtonPassthrough==noop)
release(foreign)
acquire(old)
old.CheckMouseButtonPassthrough=noop
regen()
assert(calls==8 and old.CheckMouseButtonPassthrough==noop)
