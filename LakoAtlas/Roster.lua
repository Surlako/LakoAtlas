-- Roster and realm handling adapted from OpenMap v0.8.19.2, Map/Friends.lua.
-- Copyright (c) 2026 OpenMap contributors. See LICENSE-OpenMap.txt.
local _, ns = ...
local indexes = setmetatable({}, {__mode="k"})
local classes = {}
for _, names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
    for file, name in pairs(names) do classes[name] = file end
end

local function value(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function text(v)
    v = value(v)
    if type(v)=="string" and v~="" then return v end
    return nil
end

local function call(fn, ...)
    if fn then
        local ok, v = pcall(fn, ...)
        if ok then return value(v) end
    end
    return nil
end

local function plain(s)
    return (s:gsub("[%s%-']", "")):lower()
end

-- Forever shards in the same region and ruleset have a common map.
local function pool(s)
    return (s:gsub("^camwow(%a+)%d+realm%d+", "camwow%1realm"))
end

local function realm()
    local name = text(call(GetNormalizedRealmName))
    if not name and UnitFullName then
        local ok, _, r = pcall(UnitFullName, "player")
        if ok then name = text(r) end
    end
    return name or text(call(GetRealmName)) or ""
end

-- The roster separates first and last names with a space, chat with a dash.
local function identity(name, server, home)
    local who, suffix = name:match("^(.+)%-([^%-]+)$")
    if not who or (server and plain(suffix)~=plain(server)) then who, suffix = name, server end
    local character = who:gsub("%-", " ")
    local r = suffix and plain(suffix) or home
    return character:lower().."-"..r, character, r
end

local function remember(t, k, key)
    -- An ambiguous alias cannot identify a sender.
    if t[k]==nil then t[k]=key elseif t[k]~=key then t[k]=false end
end

function ns.ScanRoster()
    local roster, names = {}, {}
    local idx = {GUILD={}, WHISPER={}, BN={}, shards={}, home=plain(realm())}
    indexes[roster] = idx
    local home = idx.home
    local mine = text(call(UnitName,"player"))
    local selfGUID = text(call(UnitGUID,"player"))
    local faction = text(call(UnitFactionGroup,"player"))
    local function add(name, server, guid, level, area, class, guild, bn)
        name, guid = text(name), text(guid)
        if not name or (guid and selfGUID==guid) then return end
        local full, who, r = identity(name,server,home)
        if mine and who==mine and (r==home or r==plain(text(call(GetRealmName)) or "")) then return end
        local alias = names[full]
        local row = alias and roster[alias]
        if row and row.guid and guid and row.guid~=guid then row=nil end
        if not guild and pool(r)~=pool(home) and not (row and row.guild) then return end
        local key = row and alias or guid or full
        row = row or roster[key]
        if not row then
            local display = who
            if r~=home then display=display..(FOREIGN_SERVER_LABEL or " (*)") end
            row={name=display, full=full, unit=r==home and who or name}
            roster[key]=row
        end
        remember(names,full,key)
        row.guid = row.guid or guid
        row.level = row.level or tonumber(value(level))
        row.area = row.area or text(area)
        class = text(class)
        row.class = row.class or classes[class] or (class and class:match("^%u+$"))
        if guild then
            row.guild=true
            remember(idx.GUILD,full,key)
            remember(idx.shards,who:lower().."-"..pool(r),key)
            -- A guild sender may omit the realm and dash a known surname.
            -- Never infer this spelling for private whispers. A conflicting
            -- Name-Realm in the guild makes the spelling ambiguous.
            if who:find(" ",1,true) and pool(r)==pool(home) then
                remember(idx.GUILD, (who:lower():gsub(" ","-")), key)
            end
        else
            row.friend=true
            if bn then
                row.bn=bn
                remember(idx.BN,bn,key)
            else
                row.whisper=name
            end
            remember(idx.WHISPER,full,key)
        end
    end

    if call(IsInGuild) and GetGuildRosterInfo then
        for i=1,tonumber(call(GetNumGuildMembers)) or 0 do
            local ok,name,_,_,level,localized,area,_,_,online,_,file,_,_,_,_,_,guid = pcall(GetGuildRosterInfo,i)
            if ok and value(online) then add(name,nil,guid,level,area,text(file) or localized,true) end
        end
    end
    local list=C_FriendList
    if list and list.GetFriendInfoByIndex then
        for i=1,tonumber(call(list.GetNumFriends)) or 0 do
            local f=call(list.GetFriendInfoByIndex,i)
            if type(f)=="table" and value(f.connected) then
                add(f.name,nil,f.guid,f.level,f.area,f.className)
            end
        end
    end
    if faction and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i=1,tonumber(call(BNGetNumFriends)) or 0 do
            local a=call(C_BattleNet.GetFriendAccountInfo,i)
            local g=type(a)=="table" and value(a.gameAccountInfo)
            if type(g)=="table" and value(g.isOnline) and text(g.clientProgram)==(BNET_CLIENT_WOW or "WoW")
               and (not WOW_PROJECT_ID or value(g.wowProjectID)==WOW_PROJECT_ID) and text(g.factionName)==faction then
                local id,server=value(g.gameAccountID),text(g.realmName)
                if type(id)=="number" and id>0 and server then
                    add(g.characterName,server,g.playerGuid,g.characterLevel,g.areaName,g.className,false,id)
                end
            end
        end
    end
    return roster
end

function ns.FindSender(roster, channel, sender)
    local idx=indexes[roster]
    if not idx or not text(channel) then return end
    local key
    if channel=="BN" and type(value(sender))=="number" then
        key=idx.BN[sender]
    elseif (channel=="GUILD" or channel=="WHISPER") and text(sender) then
        local full,who,r=identity(sender,nil,idx.home)
        key=idx[channel][full]
        if channel=="GUILD" and key==nil then
            key=idx.shards[who:lower().."-"..pool(r)]
        end
    end
    if key and roster[key] then return key, roster[key] end
end

function ns.InGroup(row)
    if not call(IsInGroup) then return false end
    if row.guid then
        local grouped=call(C_PartyInfo and C_PartyInfo.IsGUIDInGroup,row.guid)
        if grouped~=nil then return grouped end
    end
    return not not (call(UnitInParty,row.unit) or call(UnitInRaid,row.unit))
end

function ns.AskRosters()
    if call(IsInGuild) then call(C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster) end
    call(C_FriendList and C_FriendList.ShowFriends)
end
