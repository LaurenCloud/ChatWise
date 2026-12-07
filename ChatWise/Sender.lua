local _, chatWise = ...
local preferences = { showLevel = true, showRace = true, showClassIcon = true }
local lookupCounts = { completed = 0, throttled = 0, scheduledRefreshes = 0, throttledRefreshes = 0 }

function chatWise.InitializeSenderSettings()
    ChatWiseSenderSettings = ChatWiseSenderSettings or {}
    preferences = ChatWiseSenderSettings
    ChatWiseLookupCounts = ChatWiseLookupCounts or lookupCounts
    lookupCounts = ChatWiseLookupCounts
    SLASH_CHATWISE1 = "/chatwise"
    SlashCmdList.CHATWISE = function(command)
        if command:lower():match("^%s*lookups%s*$") then
            local attempts = lookupCounts.completed + lookupCounts.throttled
            local percent = attempts > 0 and 100 * lookupCounts.throttled / attempts or 0
            print(("ChatWise sender lookups on this character: %d attempts, %d throttled (%.1f%%). Five-minute refreshes: %d attempts, %d throttled."):format(
                attempts, lookupCounts.throttled, percent, lookupCounts.scheduledRefreshes, lookupCounts.throttledRefreshes))
        else
            print("Use /chatwise lookups to see this character's sender lookup counts.")
        end
    end
    local category = Settings.RegisterVerticalLayoutCategory("ChatWise")
    local function AddCheckbox(key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(category, "ChatWise_" .. key, key, preferences, Settings.VarType.Boolean, label, true)
        Settings.CreateCheckbox(category, setting, tooltip)
    end
    AddCheckbox("showLevel", "Show player level", "Show the sender's level when available on new chat messages.")
    AddCheckbox("showRace", "Show race", "Show the sender's race on new chat messages.")
    AddCheckbox("showClassIcon", "Show class icon", "Show the sender's class icon next to their name on new chat messages.")
    Settings.RegisterAddOnCategory(category)
    return category
end

local maximumEntries, maximumBurst, lookupsPerSecond = 2048, 20, 10
local missingFieldRetrySeconds, levelRefreshSeconds = 30, 300
local entries, insertionOrder, nextSlot = {}, {}, 1
local tokens, lastRefill = maximumBurst, GetTime()

local playerEvents = {
    CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_CHANNEL = true,
    CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true,
    CHAT_MSG_GUILD = true, CHAT_MSG_GUILD_DISCORD = true, CHAT_MSG_OFFICER = true,
    CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
    CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
    CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true,
}

local function ReadableString(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= ""
end

local function ReadableLevel(value)
    if not issecretvalue(value) and type(value) == "number" and value > 0 then return value end
end

local guildLevels, guildRosterChanged, nextGuildRosterRequest = {}, true, 0
local guildRosterUpdatedAt = GetTime()
local rosterEvents = CreateFrame("Frame")
rosterEvents:RegisterEvent("GUILD_ROSTER_UPDATE")
rosterEvents:RegisterEvent("PLAYER_GUILD_UPDATE")
rosterEvents:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_GUILD_UPDATE" then
        if issecretvalue(unit) or (unit and unit ~= "player") then return end
        nextGuildRosterRequest = 0
    end
    guildRosterChanged = true
    guildRosterUpdatedAt = GetTime()
end)

local function GuildLevel(guid, now)
    if not IsInGuild() then return end
    if now >= nextGuildRosterRequest then
        nextGuildRosterRequest = now + levelRefreshSeconds
        C_GuildInfo.GuildRoster()
    end
    if now - guildRosterUpdatedAt >= levelRefreshSeconds then return end
    if guildRosterChanged then
        wipe(guildLevels)
        for index = 1, GetNumGuildMembers() do
            local _, _, _, level, _, _, _, _, _, _, _, _, _, _, _, _, memberGUID = GetGuildRosterInfo(index)
            if ReadableString(memberGUID) then guildLevels[memberGUID] = ReadableLevel(level) end
        end
        guildRosterChanged = false
    end
    return guildLevels[guid]
end

local function SenderLevel(guid, entry, now)
    local unit = UnitTokenFromGUID(guid)
    local level
    if ReadableString(unit) then
        level = ReadableLevel(UnitLevel(unit))
    end
    level = level or GuildLevel(guid, now)
    if level then
        if entry then entry.confirmedLevel = level end
        return level
    end
    -- A GUID lookup can keep returning an older level after the unit disappears
    -- or while the next guild roster is in flight.
    if entry and entry.level and now - entry.checkedAt < levelRefreshSeconds then
        if not entry.confirmedLevel or entry.level >= entry.confirmedLevel then return entry.level end
    end
end

local function SenderIdentity(guid, now)
    local entry = entries[guid]
    local scheduledRefresh = false
    if entry then
        local missingField = (preferences.showLevel and not entry.level) or (preferences.showRace and not entry.race) or (preferences.showClassIcon and not entry.icon)
        if not missingField and not preferences.showLevel then return entry end
        local refreshSeconds = missingField and missingFieldRetrySeconds or levelRefreshSeconds
        if now - entry.checkedAt < refreshSeconds then return entry end
        scheduledRefresh = not missingField
    end

    tokens = math.min(maximumBurst, tokens + math.max(0, now - lastRefill) * lookupsPerSecond)
    lastRefill = now
    if scheduledRefresh then lookupCounts.scheduledRefreshes = lookupCounts.scheduledRefreshes + 1 end
    if tokens < 1 then
        lookupCounts.throttled = lookupCounts.throttled + 1
        if scheduledRefresh then lookupCounts.throttledRefreshes = lookupCounts.throttledRefreshes + 1 end
        return entry
    end
    lookupCounts.completed = lookupCounts.completed + 1
    tokens = tokens - 1
    if not entry then
        local expired = insertionOrder[nextSlot]
        if expired then entries[expired] = nil end
        entry = {}
        entries[guid] = entry
        insertionOrder[nextSlot] = guid
        nextSlot = nextSlot % maximumEntries + 1
    end
    local _, classToken, race, _, _, _, _, level = GetPlayerInfoByGUID(guid)
    entry.checkedAt = now
    entry.level = ReadableLevel(level)
    if ReadableString(race) then
        entry.race = race:match(" (Skyborne)$") or race
    end
    if ReadableString(classToken) and CLASS_ICON_TCOORDS[classToken] then
        entry.icon = CreateAtlasMarkup(GetClassAtlas(classToken:lower()), 10, 10) .. " "
    end
    return entry
end

ChatFrameUtil.AddSenderNameFilter(function(event, decoratedName, ...)
    if not playerEvents[event] or not ReadableString(decoratedName) then return end
    if not (preferences.showLevel or preferences.showRace or preferences.showClassIcon) then return end
    local guid = select(12, ...)
    if event == "CHAT_MSG_GUILD" or event == "CHAT_MSG_GUILD_DISCORD" then
        -- GetDecoratedSenderName forwards DiscordChatInfo in slot 15, after isMobile.
        local discordInfo = select(15, ...)
        if issecretvalue(discordInfo) then return end
        if type(discordInfo) == "table" then
            if not canaccesstable(discordInfo) then return end
            local userID = discordInfo.userID
            if issecretvalue(userID) then return end
            if userID and userID ~= 0 then guid = discordInfo.lastOnlineGUID end
        end
    end
    if not ReadableString(guid) or not guid:match("^Player%-") then return end
    local now = GetTime()
    local entry = SenderIdentity(guid, now)
    local level = preferences.showLevel and SenderLevel(guid, entry, now)
    local race = preferences.showRace and entry and entry.race
    local icon = preferences.showClassIcon and entry and entry.icon
    if level or race or icon then
        return (level and ("|cffb0b0b0" .. level .. "|r ") or "") .. (race and ("|cffb0b0b0" .. race .. "|r ") or "") .. (icon or "") .. decoratedName
    end
end)
