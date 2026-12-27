-- Simulate Blizzard rebuilding or reusing its wheel steps before resetting
-- to the fitted map. Run the timer only after the open/resize has finished.
local _,modules=...
local ns={db={}}
local id,shown,combat,pad,regen=1434,true,false,false,nil
local timer,restores=nil,0
local sc={}
local map={ScrollContainer=sc,GetMapID=function() return id end,IsShown=function() return shown end}
function ns.CanEditView(frame,scroll)
    return not combat and frame==map and scroll==map.ScrollContainer
end
function ns.BeginViewChange(frame,scroll)
    assert(ns.CanEditView(frame,scroll))
    return true
end
C_Map={GetMapArtLayers=function() return {{minScale=1,maxScale=2}} end}
C_Timer={After=function(_,fn) assert(not timer) timer=fn end}
InputUtil={IsGamepadUIEnabled=function() return pad end}
function InCombatLockdown() return combat end
function hooksecurefunc(obj,k,fn)
    local original=obj[k]
    obj[k]=function(...) original(...) fn(...) end
end
function CreateFrame()
    regen={RegisterEvent=function() end,UnregisterEvent=function() end,
        SetScript=function(self,k,fn) self[k]=fn end}
    return regen
end
function sc:CreateZoomLevels()
    self.zoomLevels={{scale=self.baseScale,layerIndex=1},{scale=2*self.baseScale,layerIndex=1}}
end
function sc:SetZoomTarget(s) self.targetScale=s end
function sc:InstantPanAndZoom(s,x,y,instant)
    assert(not combat and shown)
    assert(instant and s>=self.baseScale and s<=self.zoomLevels[#self.zoomLevels].scale)
    self.currentScale,self.targetScale=s,s
    self.currentScrollX,self.currentScrollY=x,y
    self.targetScrollX,self.targetScrollY=x,y
    restores=restores+1
end
local function run()
    local fn=timer
    timer=nil
    if fn then fn() end
end
local function reset(base)
    if base then sc.baseScale=base sc:CreateZoomLevels() end
    sc.currentScale,sc.targetScale=sc.baseScale,sc.baseScale
    sc.currentScrollX,sc.currentScrollY=0.5,0.5
    sc.targetScrollX,sc.targetScrollY=0.5,0.5
end
local function open(zone,base,extra)
    id,shown=zone,true
    reset(base)
    ns.SyncZoom(map,id,extra~=false)
    ns.RememberZoom(id)
end
local function close()
    shown=false
    sc.currentScale,sc.currentScrollX,sc.currentScrollY=nil,nil,nil
    ns.CloseZoom(id)
end
modules["Zoom.lua"]("LakoAtlas",ns)
open(1434,0.6)
run()
assert(restores==0 and sc.zoomLevels[#sc.zoomLevels].scale==3)
-- Close during the wheel animation, after the child has cleared its state.
sc.targetScale,sc.targetScrollX,sc.targetScrollY=3,0.27,0.66
close()
open(1434)
run()
assert(sc.currentScale==3 and sc.currentScrollX==0.27 and sc.currentScrollY==0.66)
ns.RememberZoom(id)
ns.SyncZoom(map,id,true)
run()
assert(restores==1)
reset(0.8)
run()
assert(sc.currentScale==4 and restores==2)
-- Switching zones must not apply the previous zone's value.
open(1455,1)
run()
assert(sc.currentScale==1)
sc.currentScale,sc.targetScale=2,2
ns.RememberZoom(id)
open(1434,1)
run()
assert(sc.currentScale==5)
close()
open(1455,0.5,false)
run()
assert(sc.currentScale==1 and #sc.zoomLevels==2)
close()
-- A rapid close before the pending restore cannot overwrite the saved zoom.
open(1434,1)
close()
run()
assert(ns.db.views[1434].factor==5)
-- A fresh Lua session loads the saved factor. Respect combat and a
-- different zoom target set by the user or a quest before the timer.
modules["Zoom.lua"]("LakoAtlas",ns)
combat=true
open(1434,0.7)
run()
assert(sc.currentScale==0.7 and regen)
combat=false
regen:OnEvent()
assert(sc.currentScale==3.5)
close()
open(1434)
sc.targetScale=1.4
run()
assert(sc.targetScale==1.4)
sc.targetScale=sc.baseScale
close()
assert(not ns.db.views[1434])
open(1434)
run()
assert(sc.currentScale==sc.baseScale)
-- Ignore a controller or a foreign zoom range, preserving saved preferences.
pad=true
open(1455,1)
run()
close()
pad=false
open(1455,1)
sc.zoomLevels[3]={scale=3,layerIndex=1}
run()
assert(sc.currentScale==1 and #sc.zoomLevels==3 and ns.db.views[1455].factor==2)
