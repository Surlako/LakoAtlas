-- OpenMapLoc interoperability adapted from OpenMap v0.8.19.2 Map/Friends.lua.
-- Copyright (c) 2026 OpenMap contributors, MIT. See LICENSE-OpenMap.txt.
-- Only names and game account IDs confirmed by the current roster can exchange
-- messages. Neither positions nor addon discovery results go in saved variables.
local _, ns = ...
local PREFIX, TTL = "OpenMapLoc", 150
local roster, live, known, greeted = {}, {}, {}, {}
local pending, order, sent = {}, {}, {}
local guild = {} -- private queue key for the guild channel
local started, last, nextCheck, expiry = false, nil, 0, math.huge

local function secret(v)
    return issecretvalue and issecretvalue(v)
end

local function plain(v)
    if secret(v) then return nil end
    return v
end

local function read(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok then return plain(value) end
end

local function enabled(r)
    return r and ((r.friend and ns.db.friends) or (r.guild and ns.db.guild))
end

function ns.SharedPosition(key)
    local p = live[key]
    if p and enabled(roster[key]) and GetTime()-p.at < TTL then return p end
end

local function online()
    if BNGetInfo and C_BattleNet and C_BattleNet.GetAccountInfoByID then
        local ok, account, _, toon = pcall(BNGetInfo)
        if not ok then return false end
        local info = plain(account) and read(C_BattleNet.GetAccountInfoByID, account)
        if not info and plain(toon) then info=read(C_BattleNet.GetAccountInfoByID, toon) end
        if type(info)=="table" then
            if secret(info.appearOffline) or info.appearOffline or secret(info.gameAccountInfo) then return false end
        else
            info=nil
        end
        local game = info and info.gameAccountInfo
        if not game and plain(toon) then game=read(C_BattleNet.GetGameAccountInfoByID, toon) end
        if type(game)=="table" and (secret(game.isAppearOffline) or game.isAppearOffline) then return false end
        if not (info and info.appearOffline==false) and not (type(game)=="table" and game.isAppearOffline==false) then return false end
    end
    return true
end

local function valid(map, x, y)
    return map and ns.zones[map] and type(x)=="number" and type(y)=="number"
        and x>=0 and x<=1 and y>=0 and y<=1 and (x>0 or y>0)
end

local function here()
    if ns.db.share ~= true or read(IsInInstance) ~= false or not C_Map then return end
    local map = read(C_Map.GetBestMapForUnit, "player")
    if not map or not ns.zones[map] then return end
    local p = read(C_Map.GetPlayerMapPosition, map, "player")
    if not p or not p.GetXY then return end
    local ok, x, y = pcall(p.GetXY, p)
    if ok and valid(map, plain(x), plain(y)) then return map, x, y end
end

-- Coalesce updates per recipient. Read coordinates at dispatch time.
local function queue(key, kind)
    if not pending[key] then order[#order+1] = key end
    pending[key] = kind
end

local function direct(key)
    local r = roster[key]
    return r and r.friend and (r.bn or r.whisper) and not (r.guild and read(IsInGuild))
end

local function check(now, visible)
    if now >= expiry then
        expiry = math.huge
        for key, p in pairs(live) do
            if now-p.at >= TTL then live[key] = nil
            else expiry = math.min(expiry, p.at+TTL) end
        end
        ns.SocialDirty()
    end
    local map, x, y
    if visible then map, x, y = here() end
    if not map then
        last = nil
        for key in pairs(sent) do queue(key, "L0") end
        return
    end
    if last then
        local moved = map ~= last.map or math.abs(x-last.x)>0.002 or math.abs(y-last.y)>0.002
        if now-last.at < (moved and 10 or 60) then return end
    end
    last = {map=map, x=x, y=y, at=now}
    if read(IsInGuild) then queue(guild, "L1") end
    for key in pairs(known) do
        if direct(key) then queue(key, "L1") end
    end
end

local function sendOne(visible)
    local key = table.remove(order, 1)
    if not key then return end
    local text = pending[key]
    pending[key] = nil
    if not visible and text~="L0" then
        if text=="H1" then greeted[key]=nil end -- retry after a roster refresh
        return
    end
    local r = roster[key]
    if key == guild then
        if not read(IsInGuild) then sent[key]=nil return end
    elseif not r or not r.friend then return end
    if text == "L1" then
        if key ~= guild and (not known[key] or not direct(key)) then return end
        -- Recheck consent, instance and position *after* waiting in the queue.
        local map, x, y = here()
        if not map then return end
        local ok, _, class = pcall(UnitClass, "player")
        local level = read(UnitLevel, "player")
        text = ("L1\t%d\t%.4f\t%.4f\t%s\t%d"):format(map,x,y,
            ok and type(plain(class))=="string" and class or "", type(level)=="number" and level or 0)
        sent[key] = true
    elseif text == "L0" then
        if not sent[key] then return end
        sent[key] = nil
    elseif not (ns.db.friends or ns.db.share) then return end
    if r and r.bn then
        if BNSendGameData then pcall(BNSendGameData, r.bn, PREFIX, text) end
    elseif C_ChatInfo and C_ChatInfo.SendAddonMessage and (key==guild or r.whisper) then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, key==guild and "GUILD" or "WHISPER", r and r.whisper)
    end
end

local function tick()
    local now = GetTime()
    if #order==0 and now<nextCheck then return end
    local active=ns.db.share or next(sent) or #order>0
    -- A second sender would conflict with OpenMap's own privacy switch.
    local duplicate=active and read((C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded, "OpenMap")
    local visible=active and not duplicate and online()
    if now >= nextCheck then nextCheck=now+2 check(now,visible) end
    if duplicate then
        pending, order, sent = {}, {}, {}
    elseif #order > 0 then
        sendOne(visible)
    end
end

local function receive(_, event, prefix, text, channel, sender)
    if plain(prefix)~=PREFIX or type(plain(text))~="string" or #text>255 then return end
    channel, sender = plain(channel), plain(sender)
    if event=="BN_CHAT_MSG_ADDON" then
        if type(sender)~="number" then return end
        channel="BN"
    elseif (channel~="WHISPER" and channel~="GUILD") or type(sender)~="string" then return end
    local key, r = ns.FindSender(roster, channel, sender)
    if not key then return end
    local kind = text:match("^([^\t]+)")
    if kind=="H1" or kind=="H2" then
        if channel=="GUILD" or not r.friend or not (ns.db.friends or ns.db.share) then return end
        local now=GetTime()
        -- Repeated hellos cannot force more frequent location updates.
        if known[key] and now-known[key]<10 then return end
        known[key]=now
        if ns.db.share and direct(key) and here() then
            queue(key,"L1") -- the location itself serves as an H2
        elseif kind=="H1" then queue(key,"H2") end
    elseif text=="L0" then
        if live[key] then live[key]=nil ns.SocialDirty() end
    elseif kind=="L1" then
        local m,x,y,class,level = text:match("^L1\t(%d+)\t(%d+%.?%d*)\t(%d+%.?%d*)\t(%u*)\t(%d+)$")
        m,x,y = tonumber(m),tonumber(x),tonumber(y)
        if not valid(m,x,y) or #class>16 or #level>3 then return end
        if r.friend and not known[key] then
            known[key]=GetTime()
            if ns.db.share and direct(key) then queue(key,"L1") end
        end
        if not enabled(r) then return end
        local now=GetTime()
        live[key]={map=m,x=x,y=y,class=class~="" and class or nil,level=tonumber(level),at=now}
        expiry=math.min(expiry,now+TTL)
        ns.SocialDirty()
    end
end

function ns.SyncSharing(current)
    roster = current
    if not started then
        started=true
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        end
        local events=CreateFrame("Frame")
        events:SetScript("OnEvent",receive)
        events:RegisterEvent("CHAT_MSG_ADDON")
        pcall(events.RegisterEvent, events, "BN_CHAT_MSG_ADDON")
        if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5,tick) end
    end
    for key in pairs(live) do if not enabled(roster[key]) then live[key]=nil end end
    for key in pairs(greeted) do
        local r=roster[key]
        if not r or not r.friend or greeted[key]~=(r.bn or r.whisper) then
            greeted[key],known[key],sent[key]=nil,nil,nil
        end
    end
    if ns.db.friends or ns.db.share then
        for key,r in pairs(roster) do
            if r.friend and (r.bn or r.whisper) and not greeted[key] then
                greeted[key]=r.bn or r.whisper
                queue(key,"H1")
            end
        end
    end
    nextCheck=0
end
