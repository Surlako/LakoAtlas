-- Simulate both ends of OpenMapLoc with no real game connection.
local ns,modules=...
local now,instance,offline,grouped=10,false,false,false
local frames,handlers,tickers,sent={},{},{},{}
local widget={}
widget.__index=widget
function CreateFrame(_,_,parent)
    local f=setmetatable({parent=parent},widget)
    frames[#frames+1]=f
    return f
end
local function noop() end
for _,k in ipairs({"SetColorTexture","SetAllPoints","ClearAllPoints","SetTextColor","SetTexCoord",
    "EnableMouse","SetMouseMotionEnabled","SetScale"}) do widget[k]=noop end
function widget:SetMouseClickEnabled(v) assert(not v) end
function widget:SetFrameLevel(level) self.level=level end
function widget:GetFrameLevel() return self.level or 0 end
function widget:Show() self.shown=true end
function widget:Hide() self.shown=false end
function widget:CreateTexture() return CreateFrame() end
function widget:SetTexture(file) self.file=file end
function widget:SetAtlas(atlas) self.atlas=atlas end
function widget:SetVertexColor(r,g,b) self.r,self.g,self.b=r,g,b end
function widget:CreateFontString() return CreateFrame() end
function widget:SetText(t) self.text=t end
function widget:SetPoint(_,_,_,x,y) self.x,self.y=x,y end
function widget:SetSize(w,h) self.width,self.height=w,h end
function widget:GetSize() return self.width,self.height end
function widget:GetHeight() return self.height end
function widget:SetScript(k,f) self[k]=f end
function widget:IsShown() return self.shown end
function widget:GetEffectiveScale() return self.scale or 1 end
widget.HookScript=widget.SetScript
function widget:RegisterEvent(name) handlers[name]=self end
local function fire(event,...) handlers[event]:OnEvent(event,...) end
function GetTime() return now end
function GetLocale() return "deDE" end
function IsInGuild() return true end
function IsInInstance() return instance end
function GetNormalizedRealmName() return "CAMWOWEU1Realm4PvP" end
function UnitName() return "Self" end
function UnitGUID() return "Player-1" end
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Druide","DRUID" end
function UnitLevel() return 60 end
function IsInGroup() return grouped end
C_PartyInfo={IsGUIDInGroup=function(id) return id=="Player-2" end}
LOCALIZED_CLASS_NAMES_MALE={MAGE="Magier",DRUID="Druide"}
local area="Schlingendorntal"
local guild={"Self","Blue Moon","Away","Guildie"}
function GetNumGuildMembers() return #guild end
function GetGuildRosterInfo(i)
    return guild[i],nil,nil,60,"Magier",area,nil,nil,i~=3,nil,"MAGE",nil,nil,nil,nil,nil,"Player-"..i
end
local friends={
    {name="Blue Moon",guid="Player-2",connected=true,area=area},
    {name="Tree",guid="Player-5",connected=true,area=area,className="Druide",level=55},
}
C_FriendList={GetNumFriends=function() return #friends end,GetFriendInfoByIndex=function(i) return friends[i] end}
WOW_PROJECT_ID=100
function BNGetNumFriends() return 2 end
function BNGetInfo() return nil,"",555 end
C_BattleNet={
    GetAccountInfoByID=function(id) assert(id==555) return {appearOffline=offline} end,
    GetFriendAccountInfo=function(i) return {gameAccountInfo={characterName="Bn"..i,areaName=area,
        realmName="CAMWOWEU3Realm8PvP",gameAccountID=i+100,clientProgram="WoW",wowProjectID=100,
        isOnline=true,factionName=i==1 and "Alliance" or "Horde"}} end
}
C_Timer={NewTicker=function(_,fn) tickers[#tickers+1]=fn end,After=function(_,fn) fn() end}
local function send(prefix,text,channel,target)
    assert(prefix=="OpenMapLoc")
    sent[#sent+1]={text=text,channel=channel,target=target}
end
function BNSendGameData(id,prefix,text) send(prefix,text,"BN",id) end
C_ChatInfo={RegisterAddonMessagePrefix=noop,SendAddonMessage=send}
C_Map={
    GetMapInfo=function(id) return {name=id==1434 and area or ns.zones[id].name} end,
    GetBestMapForUnit=function() return 1434 end,
    GetPlayerMapPosition=function() return {GetXY=function() return 0.248,0.567 end} end,
    GetMapRectOnMap=function(id,view)
        if id==1434 and view==1415 then return 0.2,0.4,0.6,0.8 end
    end
}
GameTooltip={IsOwned=function() return false end,SetOwner=noop,Show=noop,AddLine=noop,
    AddDoubleLine=function(self,title) self.title=title end}
UIParent=CreateFrame()
local map=CreateFrame()
map.id=1434
map.ScrollContainer=CreateFrame()
local child=CreateFrame()
child:SetSize(1000,668)
function map:GetMapID() return self.id end
function map:GetCanvas() return child end
function map:GetPinFrameLevelsManager() return self end
function map:GetValidFrameLevel() return 2002 end
ns.db={friends=true,guild=true,share=false,button=true}
ns.caption={share="Share"}
for _,file in ipairs({"Roster.lua","Sharing.lua","Social.lua"}) do modules[file]("LakoAtlas",ns) end
fire("PLAYER_LOGIN")
ns.AttachSocial(map)
map:Show()
map:OnShow()
local function step(n)
    for i=1,n or 1 do
        now=now+0.5
        for _,fn in ipairs(tickers) do fn() end
        for _,f in ipairs(frames) do if f.OnUpdate then f:OnUpdate(0.5) end end
    end
end
local function verify(dots,people)
    step()
    local a,b,one,badge=0,0
    for _,f in ipairs(frames) do
        if f.shown and f.people then
            assert(f.width==f.height)
            assert(f.edge.atlas=="WhiteCircle-RaidBlips" or f.edge.file==1523129)
            local solo=not f.place and #f.people==1
            assert(f.head.shown==solo and f.shoulders.shown==solo)
            assert(f.count.text==((f.place or solo) and "" or tostring(#f.people)))
            if f.place then a,one=a+1,f else b,badge=b+#f.people,f end
        end
    end
    assert(a==dots and b==people,("got %d dots and %d listed, expected %d and %d"):format(a,b,dots,people))
    return one,badge
end
local function messages(kind)
    local n=0
    for _,msg in ipairs(sent) do if msg.text:sub(1,2)==kind then n=n+1 end end
    return n
end
local function hear(name,text,channel)
    fire(type(name)=="number" and "BN_CHAT_MSG_ADDON" or "CHAT_MSG_ADDON","OpenMapLoc",text,channel or "WHISPER",name)
end
local _,badge=verify(0,4) -- guild/friend overlap, self, offline and opposite faction
assert(badge.edge.file==1523129 and badge.count.text=="4")
C_Texture={GetAtlasInfo=function() return {} end}
RAID_CLASS_COLORS={DRUID={r=1,g=0.49,b=0.04}}
step(4)
assert(messages("H1")==3 and messages("L1")==0)
local packet="L1\t1434\t0.2500\t0.5000\tDRUID\t60"
hear("Stranger",packet)
hear("Tree",packet,"GUILD")
hear("Tree","L1\t1434\t4\t0.5\tMAGE\t60")
hear(102,packet)
verify(0,4)
hear("Blue-Moon",packet,"GUILD")
local dot=verify(1,3)
assert(dot.x==250 and dot.y==-334)
assert(dot.edge.atlas=="WhiteCircle-RaidBlips" and dot.center.g==0.49)
dot:OnEnter()
assert(dot.edge.b==0.44)
dot:OnLeave()
assert(dot.edge.b==0.89)
assert(GameTooltip.title:find("Blue Moon"))
child.scale=2
verify(1,3)
assert(dot.x==500 and dot.y==-668)
child.scale=1
map.id=1415
dot=verify(1,3)
assert(math.abs(dot.x-250)<0.001 and math.abs(dot.y+467.6)<0.001)
map.id=1414
verify(0,0)
map.id=1434
grouped=true
fire("GROUP_ROSTER_UPDATE")
verify(0,3)
grouped=false
fire("GROUP_ROSTER_UPDATE")
hear("Tree",packet)
hear(101,packet)
_,badge=verify(3,1)
assert(badge.head.shown and badge.count.text=="")
hear("Blue Moon","L0","GUILD")
verify(2,2)
ns.db.friends=false
ns.RefreshSocial()
verify(0,2)
ns.db.friends,ns.db.guild=true,false
ns.RefreshSocial()
verify(0,3)
hear("Tree",packet)
verify(1,2)
now=now+151
verify(0,3)
assert(messages("L1")==0)
ns.db.share=true
ns.RefreshSocial()
step(8)
assert(messages("L1")==3) -- guild, one friend, one Battle.net friend
instance=true
step(8)
assert(messages("L0")==3 and messages("L1")==3)
instance,offline=false,true
step(8)
assert(messages("L1")==3)
offline=false
step(8)
assert(messages("L1")==6)
ns.db.share,ns.db.friends=false,false
ns.RefreshSocial()
step(8)
assert(messages("L0")==6 and messages("L1")==6)
verify(0,0)
map:OnHide()
