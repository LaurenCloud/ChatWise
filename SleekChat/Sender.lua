local _, sleekChat = ...
local preferences = { showLevel = true, showRace = true, showClassIcon = true }

function sleekChat.InitializeSenderSettings()
    SleekChatSenderSettings = SleekChatSenderSettings or {}
    preferences = SleekChatSenderSettings
    local category = Settings.RegisterVerticalLayoutCategory("SleekChat")
    local function AddCheckbox(key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(category, "SleekChat_" .. key, key, preferences, Settings.VarType.Boolean, label, true)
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

local function SenderIdentity(guid)
    local entry = entries[guid]
    local now = GetTime()
    if entry then
        local missingField = (preferences.showLevel and not entry.level) or (preferences.showRace and not entry.race) or (preferences.showClassIcon and not entry.icon)
        if not missingField and not preferences.showLevel then return entry end
        local refreshSeconds = missingField and missingFieldRetrySeconds or levelRefreshSeconds
        if now - entry.checkedAt < refreshSeconds then return entry end
    end

    tokens = math.min(maximumBurst, tokens + math.max(0, now - lastRefill) * lookupsPerSecond)
    lastRefill = now
    if tokens < 1 then return entry end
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
    entry.level = nil
    if not issecretvalue(level) and type(level) == "number" and level > 0 then
        entry.level = level
    end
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
    local entry = SenderIdentity(guid)
    if not entry then return end
    local level = preferences.showLevel and entry.level
    local race = preferences.showRace and entry.race
    local icon = preferences.showClassIcon and entry.icon
    if level or race or icon then
        return (level and ("|cffb0b0b0" .. level .. "|r ") or "") .. (race and ("|cffb0b0b0" .. race .. "|r ") or "") .. (icon or "") .. decoratedName
    end
end)
