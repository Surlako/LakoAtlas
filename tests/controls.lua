-- Drive the real map hooks and buttons without waiting for terrain to load.
local data,modules=...
local events,id=nil,1434
local function noop() end
local widget={SetColorTexture=noop,SetAllPoints=noop,SetPoint=noop,SetSize=noop,
    SetTextColor=noop,ClearAllPoints=noop,EnableMouse=noop,RegisterEvent=noop}
widget.__index=widget
function widget:SetScript(key,fn) self[key]=fn end
widget.HookScript=widget.SetScript
function widget:SetFrameLevel(level) self.level=level end
function widget:GetFrameLevel() return self.level or 1 end
function widget:CreateTexture() return setmetatable({},widget) end
function widget:CreateFontString() self.label=self:CreateTexture() return self.label end
function widget:SetText(text) self.text=text end
function widget:RegisterForClicks(...) self.clicks={...} end
function widget:IsShown() return self.shown end
function widget:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function widget:Show() self.shown=true if self.OnShow then self:OnShow() end end
-- Hiding a parent fires OnHide on its children but preserves their shown flags.
local function hidden(f)
    if f.OnHide then f:OnHide() end
    for _,child in ipairs(f) do if child.shown then hidden(child) end end
end
function widget:Hide()
    local visible=self:IsVisible()
    self.shown=false
    if visible then hidden(self) end
end
function CreateFrame(_,_,parent)
    local f=setmetatable({parent=parent,shown=true},widget)
    if parent then table.insert(parent,f) else events=f end
    return f
end
function GetLocale() return "enUS" end
function GetTime() return 0 end
function hooksecurefunc(obj,key,fn) obj[key]=fn end
local map=CreateFrame()
map.ScrollContainer={}
map.GetMapID=function() return id end
map.GetPinFrameLevelsManager,map.OnMapChanged=noop,noop
WorldMapFrame,SlashCmdList,LakoAtlasDB,InputUtil=map,{},{},nil
local ns={zones=data.zones,AttachSocial=noop,SocialDirty=noop,CloseZoom=noop,
    HideNames=noop,ClearTerrain=noop}
modules["Controls.lua"]("LakoAtlas",ns)
modules["Atlas.lua"]("LakoAtlas",ns)
events:OnEvent("ADDON_LOADED","LakoAtlas")
events:OnEvent("PLAYER_LOGIN")
local bar=map[1]
local main,more,menu=unpack(bar)
assert(bar:IsVisible() and main.label.text=="Terrain" and not menu:IsShown())
assert(main.clicks[1]=="LeftButtonUp" and main.clicks[2]=="RightButtonUp")
main:OnClick("LeftButton")
assert(bar:IsVisible() and not ns.db.enabled and main.label.text=="Classic")
main:OnClick("RightButton")
assert(menu:IsVisible() and not ns.db.enabled)
local repairs=menu[3] -- close button, detailed terrain, terrain repairs
assert(ns.db.repairs and repairs.label.text=="On")
repairs:OnClick("LeftButton")
assert(not ns.db.repairs and repairs.label.text=="Off" and not ns.db.enabled)
assert(LakoAtlasDB.repairs==false and ns.db.fog)
more:OnClick("LeftButton")
assert(not menu:IsShown())
main:OnClick("LeftButton")
id=1415
map:OnMapChanged()
assert(bar:IsVisible() and main.label.text=="LakoAtlas")
main:OnClick("LeftButton")
assert(menu:IsVisible() and ns.db.enabled)
local chat,write=nil,print
print=function(s) chat=s end
SlashCmdList.LAKOATLAS("repairs")
print=write
assert(chat:find("Terrain repairs",1,true))
assert(ns.db.repairs and repairs.label.text=="On" and main.label.text=="LakoAtlas")
main:OnClick("RightButton")
assert(not menu:IsShown() and ns.db.enabled)
more:OnClick("LeftButton")
assert(menu:IsVisible())
map:Hide()
assert(not bar:IsVisible() and not ns.ToggleMenu())
map:Show()
assert(bar:IsVisible() and not menu:IsShown())
ns.Toggle("button")
assert(not bar:IsVisible() and not ns.ToggleMenu())
id=1434
map:OnMapChanged()
assert(not bar:IsVisible())
ns.Toggle("button")
assert(bar:IsVisible() and main.label.text=="Terrain")
