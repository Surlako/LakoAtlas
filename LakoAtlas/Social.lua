-- Friends and guild on the normal Blizzard maps. The roster gives us a zone,
-- never a point within it. Only a fresh, authorized OpenMapLoc update gets a dot.
-- Adapted from OpenMap Map/Friends.lua (MIT, see LICENSE-OpenMap.txt).
local _, ns = ...
local de = GetLocale()=="deDE"
local friend, guild = de and "Freund" or "Friend", de and "Gilde" or "Guild"
local map, plane, canvas, dock, lastID
local roster, byName, zoneNames, pins = {}, {}, {}, {}
local used, exact, listed = 0, 0, 0
local dirty, nextAsk, nextDraw, refresh = true, 0, 0, 0
local sw, sh, factor

local function plain(x)
    return not (issecretvalue and issecretvalue(x))
end

local function number(x)
    return plain(x) and type(x)=="number" and x==x and math.abs(x)<math.huge
end

local function lookupZones()
    for id,zone in pairs(ns.zones) do
        if not zoneNames[id] then
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            if info and plain(info.name) and info.name and info.name~="" then
                zoneNames[id],byName[info.name] = info.name,id
            end
            byName[zone.name] = id
        end
    end
end

-- MapRectOnMap uses the actual Blizzard layout, including the world map's
-- different scales. Reject another continent's zero or out-of-bounds box.
local function project(id,zone,x,y)
    if id==zone then return x,y end
    if not C_Map.GetMapRectOnMap then return end
    local world=ns.zones[zone].world
    if (id==1414 and world~=1) or (id==1415 and world~=0) then return end
    local ok,l,r,t,b = pcall(C_Map.GetMapRectOnMap,zone,id)
    if ok and number(l) and number(r) and number(t) and number(b) and r>l and b>t then
        x,y = l+(r-l)*x,t+(b-t)*y
        if x>=0 and x<=1 and y>=0 and y<=1 then return x,y end
    end
end

local function leave(pin)
    if GameTooltip:IsOwned(pin) then GameTooltip:Hide() end
end

local function describe(pin)
    local list = pin.people
    if not list then return end
    local p,zone = pin.place,pin.zone
    GameTooltip:SetOwner(pin,"ANCHOR_RIGHT")
    GameTooltip:AddLine(zoneNames[zone] or ns.zones[zone].name,1,0.84,0.5)
    for i,r in ipairs(list) do
        if i>25 then
            GameTooltip:AddLine(("... +%d"):format(#list-25),0.7,0.7,0.7)
            break
        end
        local class = (p and p.class) or r.class
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        local level = (p and p.level and p.level>0) and p.level or r.level
        local title = level and level>0 and (r.name.."  "..level) or r.name
        local tag = r.friend and r.guild and (friend.." + "..guild) or (r.friend and friend or guild)
        GameTooltip:AddDoubleLine(title,tag,c and c.r or 1,c and c.g or 1,c and c.b or 1,0.55,0.88,0.82)
    end
    if p then
        GameTooltip:AddLine(("%.1f, %.1f"):format(100*p.x,100*p.y),1,1,1)
        local age=math.floor(GetTime()-p.at)
        if age>=20 then
            GameTooltip:AddLine((de and "Vor %d Sek. aktualisiert" or "Updated %d s ago"):format(age),0.7,0.7,0.7)
        end
    else
        GameTooltip:AddLine(de and "Nur Gebiet bekannt" or "Zone only",0.7,0.7,0.7)
    end
    GameTooltip:Show()
end

local function widget(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetScript("OnEnter",describe)
    f:SetScript("OnLeave",leave)
    f:SetScript("OnHide",leave)
    -- Hover without intercepting panning, right-click navigation or quests.
    f:EnableMouse(false)
    if f.SetMouseMotionEnabled then f:SetMouseMotionEnabled(true) end
    if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
    f.edge=f:CreateTexture(nil,"BACKGROUND")
    f.edge:SetAllPoints()
    f.center=f:CreateTexture(nil,"ARTWORK")
    f.center:SetPoint("TOPLEFT",1.5,-1.5)
    f.center:SetPoint("BOTTOMRIGHT",-1.5,1.5)
    f.count=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.count:SetPoint("CENTER")
    return f
end

local function circle(tex,r,g,b)
    if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("WhiteCircle-RaidBlips") then
        tex:SetAtlas("WhiteCircle-RaidBlips",false)
        tex:SetVertexColor(r,g,b)
    else
        tex:SetColorTexture(r,g,b,1)
    end
end

local function display(pin,zone,list,p)
    pin.zone,pin.people,pin.place = zone,list,p
    if p then
        local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class or list[1].class]
        pin:SetSize(13,13)
        circle(pin.edge,0.02,0.02,0.02)
        circle(pin.center,c and c.r or 1,c and c.g or 1,c and c.b or 1)
        pin.count:SetText("")
    else
        table.sort(list,function(a,b) return a.name<b.name end)
        pin:SetSize(math.max(22,12+7*#tostring(#list)),19)
        for _,tex in ipairs({pin.edge,pin.center}) do
            tex:SetVertexColor(1,1,1)
            tex:SetTexCoord(0,1,0,1)
        end
        pin.edge:SetColorTexture(0.33,0.80,0.69,1)
        pin.center:SetColorTexture(0.03,0.09,0.11,0.96)
        pin.count:SetText(tostring(#list))
    end
    pin:Show()
    if GameTooltip:IsOwned(pin) then describe(pin) end
end

local function free(pin)
    pin:Hide()
    pin.people,pin.place=nil,nil
end

local function clear()
    for i=1,used do free(pins[i]) end
    if dock then free(dock) end
    if plane then plane:Hide() end
    used,exact,listed=0,0,0
end

local function onCanvas(zone,x,y,list,p)
    used=used+1
    local pin=pins[used]
    if not pin then
        pin=widget(plane)
        pins[used]=pin
    end
    pin:SetFrameLevel(plane:GetFrameLevel())
    pin.u,pin.v=x,y
    display(pin,zone,list,p)
end

-- Keep the zone-only count next to the controls. Placing it over the
-- center of the current zone would suggest a precise position.
local function atControls(zone,list)
    if not dock then dock=widget(map) end
    local side=ns.db.right and "BOTTOMRIGHT" or "BOTTOMLEFT"
    local x=ns.db.button and 125 or 10
    dock:SetFrameLevel(math.max(map:GetFrameLevel()+99,3099))
    dock:ClearAllPoints()
    dock:SetPoint(side,map.ScrollContainer,side,ns.db.right and -x or x,38)
    display(dock,zone,list)
end

local function draw(id)
    lookupZones()
    local old, zones = used, {}
    used,exact,listed=0,0,0
    for key,r in pairs(roster) do
        if ((r.friend and ns.db.friends) or (r.guild and ns.db.guild)) and not ns.InGroup(r) then
            local p=ns.SharedPosition(key)
            local zone=p and p.map or byName[r.area]
            if zone and (zone==id or not ns.zones[id]) then
                if p then
                    local x,y=project(id,zone,p.x,p.y)
                    if x then
                        onCanvas(zone,x,y,{r},p)
                        exact=exact+1
                    end
                else
                    local list=zones[zone] or {}
                    list[#list+1]=r
                    zones[zone]=list
                end
            end
        end
    end
    if dock and not zones[id] then free(dock) end
    for zone,list in pairs(zones) do
        if zone==id then
            atControls(zone,list)
            listed=listed+#list
        else
            local x,y=project(id,zone,0.5,0.5)
            if x then
                onCanvas(zone,x,y,list)
                listed=listed+#list
            end
        end
    end
    for i=used+1,old do free(pins[i]) end
end

local function scan()
    roster=ns.ScanRoster()
    ns.SyncSharing(roster)
    dirty=true
end

function ns.SocialDirty() dirty=true end

function ns.RefreshSocial()
    if not ns.db then return end
    if not ns.db.friends and not ns.db.guild then clear() end
    -- Retain the current recipients long enough to revoke any shared dots,
    -- including when all three settings have just been switched off.
    scan()
end

function ns.SocialStatus()
    return ("%d shared pins  •  %d zone-only  •  %s %s"):format(exact,listed,
        ns.caption.share,ns.db.share and "ON" or "OFF")
end

local function update()
    if not ns.db.friends and not ns.db.guild then return end
    local id = map:GetMapID()
    if not number(id) then id=nil end
    if id~=lastID then clear() lastID,dirty=id,true end
    if not ns.zones[id] and id~=1414 and id~=1415 and id~=947 then return end
    local child = map.GetCanvas and map:GetCanvas() or map.ScrollContainer.Child
    if not child then return end
    local w,h = child:GetSize()
    local scale = child:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if not number(w) or not number(h) or not number(scale) or w<=0 or h<=0 or scale<=0 then return end
    if canvas~=child then
        canvas,dirty=child,true
        if not plane then
            plane=CreateFrame("Frame",nil,child)
            plane:EnableMouse(false)
        else
            plane:SetParent(child)
            plane:ClearAllPoints()
        end
        plane:SetPoint("TOPLEFT",child,"TOPLEFT")
    end
    local now=GetTime()
    if now>=nextAsk then
        nextAsk=now+30
        ns.AskRosters()
        scan()
    end
    local redraw=dirty or now>=nextDraw
    if redraw then
        local levels=map:GetPinFrameLevelsManager()
        local level=levels and levels:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION")
        if not number(level) then return end
        plane:SetFrameLevel(level+2)
        draw(id)
        nextDraw,dirty=now+10,false
    end
    if redraw or scale~=factor or w~=sw or h~=sh then
        factor,sw,sh=scale,w,h
        plane:SetScale(1/scale)
        plane:SetSize(w*scale,h*scale)
        for i=1,used do
            local pin=pins[i]
            pin:ClearAllPoints()
            pin:SetPoint("CENTER",plane,"TOPLEFT",pin.u*w*scale,-pin.v*h*scale)
        end
    end
    plane:Show()
end

local events=CreateFrame("Frame")
local queued=false
local function changed(_,event)
    if event=="PLAYER_LOGIN" then
        ns.RefreshSocial()
    elseif event=="GROUP_ROSTER_UPDATE" then
        dirty=true
    elseif ns.db and (ns.db.friends or ns.db.guild or ns.db.share) and not queued then
        queued=true
        C_Timer.After(1,function()
            queued=false
            ns.RefreshSocial()
        end)
    end
end
events:SetScript("OnEvent",changed)
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GUILD_ROSTER_UPDATE","PLAYER_GUILD_UPDATE",
    "FRIENDLIST_UPDATE","BN_FRIEND_INFO_CHANGED","BN_FRIEND_ACCOUNT_ONLINE","BN_FRIEND_ACCOUNT_OFFLINE",
    "GROUP_ROSTER_UPDATE"}) do
    pcall(events.RegisterEvent,events,event)
end

function ns.AttachSocial(frame)
    map=frame
    local watcher=CreateFrame("Frame",nil,map)
    local function opened()
        dirty=true
        refresh=0
        if (ns.db.friends or ns.db.guild) and GetTime()<nextAsk then scan() end
    end
    map:HookScript("OnShow",opened)
    map:HookScript("OnHide",function() lastID=nil clear() end)
    if map:IsShown() then opened() end
    watcher:SetScript("OnUpdate",function(_,dt)
        refresh=refresh-dt
        if refresh>0 then return end
        -- Reposition dots smoothly during zoom, coalesce roster bursts.
        refresh=0.05
        update()
    end)
end
