-- OpenMapLoc interoperability adapted from OpenMap v0.8.19.2 Map/Friends.lua.
-- Copyright (c) 2026 OpenMap contributors, MIT. See LICENSE-OpenMap.txt.
-- Only names and game account IDs confirmed by the current roster can exchange
-- messages. Neither positions nor addon discovery results go in saved variables.
local _, ns = ...
local PREFIX, TTL = "OpenMapLoc", 150
local roster, live, known, greeted = {}, {}, {}, {}
local pending, order, sent = {}, {}, {}
local guild = {} -- private queue key for the guild channel
local started, last, nextCheck, expiry, sendAfter = false, nil, 0, math.huge, 0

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

local function presence(...)
    -- Forever's SocialUIUtil uses the eighth result for our own presence.
    -- Never fall back on an inaccessible or unknown value in that slot.
    local ok, account, tag, game, _, _, _, _, offline = ...
    if not ok then return false end
    if select("#",...)>=9 then return plain(offline)==false end

    -- Older clients return only seven values. A lookup by an opaque ID
    -- alone is ambiguous. Verify the account locally before trusting it.
    if type(plain(tag))~="string" or tag=="" or not C_BattleNet then return false end
    for _,id in ipairs({plain(account) or false,plain(game) or false}) do
        if type(id)=="number" then
            local info=read(C_BattleNet.GetAccountInfoByID,id)
            if type(info)=="table" and plain(info.battleTag)==tag then
                local character=plain(info.gameAccountInfo)
                return plain(info.appearOffline)==false and type(character)=="table"
                    and plain(character.isAppearOffline)==false
            end
        end
    end
    return false
end

local function online()
    return BNGetInfo and presence(pcall(BNGetInfo))
end

local function foreverClient()
    if not GetBuildInfo then return false end
    local version,_,_,interface=GetBuildInfo()
    return version=="1.60.1" and interface==16001
end

local function canSend()
    if not (Enum and Enum.SendAddonMessageResult and C_ChatInfo)
       or read(InCombatLockdown)~=false
       or read(C_ChatInfo.InChatMessagingLockdown)~=false then return false end
    -- On Forever 16001 the realm flag can stay true outside lockdown.
    -- Only the native API can confirm acceptance. Never switch channels
    -- after a refusal. Unknown status and other clients fail closed.
    local flag=read(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
    return flag==false or (flag==true and foreverClient())
end

function ns.NeedsRoster()
    return ns.db.friends or ns.db.guild or ns.db.share or next(sent)~=nil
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
local function queue(key, kind, retries)
    if pending[key] and pending[key].kind==kind then return end
    if not pending[key] then order[#order+1] = key end
    pending[key] = {kind=kind,retries=retries or 0}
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
    for key,p in pairs(sent) do
        if now-p.at>=TTL then
            sent[key]=nil
        elseif not map and now>=p.retryAt then
            queue(key,"L0")
        end
    end
    if not map then
        last = nil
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

local function sendOne(now)
    local key = table.remove(order, 1)
    if not key then return end
    local message = pending[key]
    pending[key] = nil
    local text = message.kind
    local r = roster[key]
    if key == guild then
        if not read(IsInGuild) then sent[key]=nil return end
    elseif not r or not r.friend then return end
    if text == "L1" then
        if key ~= guild and (not known[key] or not direct(key)) then return end
        if sent[key] and now-sent[key].at<10 then
            queue(key,"L1",message.retries)
            return
        end
        -- Recheck consent, instance and position *after* waiting in the queue.
        local map, x, y = here()
        if not map then return end
        local ok, _, class = pcall(UnitClass, "player")
        local level = read(UnitLevel, "player")
        text = ("L1\t%d\t%.4f\t%.4f\t%s\t%d"):format(map,x,y,
            ok and type(plain(class))=="string" and class or "", type(level)=="number" and level or 0)
    elseif text == "L0" then
        local p=sent[key]
        if not p or now-p.at>=TTL or now<p.retryAt or here() then return end
    elseif not (ns.db.friends or ns.db.share) then return end
    local result
    if r and r.bn then
        result=read(C_BattleNet and C_BattleNet.SendGameData, r.bn, PREFIX, text)
    elseif C_ChatInfo and C_ChatInfo.SendAddonMessage and (key==guild or r.whisper) then
        result=read(C_ChatInfo.SendAddonMessage, PREFIX, text, key==guild and "GUILD" or "WHISPER", r and r.whisper)
    end
    -- A successful pcall alone does not mean Blizzard accepted the packet.
    local status=Enum.SendAddonMessageResult
    if result==status.Success then
        if message.kind=="L1" then sent[key]={at=now,retryAt=0} end
        if message.kind=="L0" then sent[key]=nil end
        return
    end
    local limited=result==status.AddOnMessageLockdown or result==status.AddonMessageThrottle
        or result==status.ChannelThrottle
    if limited then sendAfter=now+5 end
    if message.kind=="L0" then
        -- check() retries removals only while the last accepted dot can exist.
        local p=sent[key]
        p.delay=math.min(30,(p.delay or 2.5)*2)
        p.retryAt=now+p.delay
    elseif limited and message.retries<2 then
        queue(key,message.kind,message.retries+1)
    elseif message.kind=="H1" then
        greeted[key]=nil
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
    elseif #order>0 and visible and not ns.rosterPending and now>=sendAfter and canSend() then
        sendOne(now)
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
    -- Invalidate a queued greeting or update if the character or the
    -- Battle.net destination changed during the roster refresh.
    for key,old in pairs(roster) do
        local r=current[key]
        if old.friend and (not r or not r.friend or (old.bn or old.whisper)~=(r.bn or r.whisper)) then
            greeted[key],known[key],sent[key],pending[key]=nil,nil,nil,nil
        end
    end
    for i=#order,1,-1 do
        if not pending[order[i]] then table.remove(order,i) end
    end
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
    if ns.db.friends or ns.db.share then
        for key,r in pairs(roster) do
            if r.friend and (r.bn or r.whisper) and not greeted[key] then
                greeted[key]=true
                queue(key,"H1")
            end
        end
    end
    nextCheck=0
end
