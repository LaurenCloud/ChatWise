local _, chatWise = ...
local senderDefaults = { showLevel = true, showRace = true, showClassIcon = true, showGuildIcon = true }
local preferences = senderDefaults
local lookupCounts = { completed = 0, throttled = 0, scheduledRefreshes = 0, throttledRefreshes = 0 }

local function GuildBanner()
    local color = ChatTypeInfo.GUILD
    return ("|TInterface\\AddOns\\ChatWise\\GuildBanner.tga:9:9:0:0:32:32:0:32:0:32:%d:%d:%d|t "):format(
        math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5))
end

local function ClassIcon(classToken)
    return CreateAtlasMarkup(GetClassAtlas(classToken:lower()), 10, 10) .. " "
end

-- Inspect only the sender link on demand. A tag in the message body says
-- nothing about what the client was asked to draw beside the player's name.
local function LastPartyBanner()
    for index = ChatFrame1:GetNumMessages(), 1, -1 do
        local text, _, _, _, _, _, _, event = ChatFrame1:GetMessageInfo(index)
        if not issecretvalue(event) and (event == "CHAT_MSG_PARTY" or event == "CHAT_MSG_PARTY_LEADER")
            and not issecretvalue(text) and type(text) == "string" then
            local label = text:match("|Hplayer:[^|]*|h(.-)|h")
            if label and label:find("Interface\\AddOns\\ChatWise\\GuildBanner.tga:", 1, true) then
                local class = label:match("|A:classicon%-(%a+):")
                return class and (class .. " tag present") or "no class tag"
            end
        end
    end
end

local function ShowIconSamples(classToken)
    local lastBanner = LastPartyBanner()
    local banner = GuildBanner()
    local details = "|cffb0b0b042|r |cffb0b0b0Human|r "
    local name = classToken == "HUNTER" and "|cffaadd77Hunter|r" or "|cff69ccf0Mage|r"
    local classIcon = ClassIcon(classToken)
    local texture = CreateTextureMarkup("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES",
        256, 256, 10, 10, unpack(CLASS_ICON_TCOORDS[classToken])) .. " "
    local function Sample(label, group, inside, icon, outside)
        local text = "[" .. inside .. details .. icon .. name .. "]"
        if group then text = GetPlayerLink(UnitName("player"), text, 0, group) end
        ChatFrame1:AddMessage(label .. "  " .. (outside or "") .. text, 0.8, 0.8, 1)
    end
    Sample("Solo", "PARTY", "", classIcon)
    Sample("Party", "PARTY", banner, classIcon)
    Sample("Channel", "CHANNEL", banner, classIcon)
    Sample("Plain", nil, banner, classIcon)
    Sample("Split", "PARTY", "", classIcon, banner)
    Sample("Texture", "PARTY", banner, texture)
    if lastBanner then ChatFrame1:AddMessage("Last Party banner: " .. lastBanner) end
end

function chatWise.InitializeSender()
    ChatWiseSenderSettings = ChatWiseSenderSettings or {}
    for key, defaultValue in pairs(senderDefaults) do
        if ChatWiseSenderSettings[key] == nil then ChatWiseSenderSettings[key] = defaultValue end
    end
    preferences = ChatWiseSenderSettings
    ChatWiseLookupCounts = ChatWiseLookupCounts or lookupCounts
    lookupCounts = ChatWiseLookupCounts
    SLASH_CHATWISE1 = "/chatwise"
    SlashCmdList.CHATWISE = function(command)
        local option = command:lower():match("^%s*(.-)%s*$")
        if option == "icons" or option == "icons hunter" or option == "icons mage" then
            ShowIconSamples(option == "icons mage" and "MAGE" or "HUNTER")
        elseif option == "editor" then
            chatWise.InspectNextDraft()
        elseif option == "click" then
            chatWise.InspectNextClick()
        elseif option == "lookups" then
            local attempts = lookupCounts.completed + lookupCounts.throttled
            local percent = attempts > 0 and 100 * lookupCounts.throttled / attempts or 0
            print(("ChatWise sender lookups on this character: %d attempts, %d throttled (%.1f%%). Five-minute refreshes: %d attempts, %d throttled."):format(
                attempts, lookupCounts.throttled, percent, lookupCounts.scheduledRefreshes, lookupCounts.throttledRefreshes))
        else
            print("Use /chatwise click to check cursor placement, /chatwise editor to check draft visibility, /chatwise lookups for sender counts or /chatwise icons [hunter|mage] for local icon samples.")
        end
    end
end

function chatWise.RegisterSenderSettings(category)
    local function AddCheckbox(key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(category, "ChatWise_" .. key, key, preferences, Settings.VarType.Boolean, label, senderDefaults[key])
        Settings.CreateCheckbox(category, setting, tooltip)
    end
    AddCheckbox("showLevel", "Show player level", "Show the sender's level when available on new chat messages.")
    AddCheckbox("showRace", "Show race", "Show the sender's race on new chat messages.")
    AddCheckbox("showClassIcon", "Show class icon", "Show the sender's class icon next to their name on new chat messages.")
    AddCheckbox("showGuildIcon", "Show guildmate icon", "Mark guildmates outside Guild and Officer chat with a banner in your Guild chat color.")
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

local guildMembers, guildRosterChanged, nextGuildRosterRequest = {}, true, 0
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

local function GuildMember(guid, now)
    if not IsInGuild() then return end
    if now >= nextGuildRosterRequest then
        nextGuildRosterRequest = now + levelRefreshSeconds
        C_GuildInfo.GuildRoster()
    end
    if guildRosterChanged then
        wipe(guildMembers)
        for index = 1, GetNumGuildMembers() do
            local _, _, _, level, _, _, _, _, _, _, _, _, _, _, _, _, memberGUID = GetGuildRosterInfo(index)
            -- A missing level still confirms membership.
            if ReadableString(memberGUID) then guildMembers[memberGUID] = ReadableLevel(level) or false end
        end
        guildRosterChanged = false
    end
    local level = guildMembers[guid]
    if level == nil then return false end
    -- Keep the marker while waiting for fresh levels from the same guild.
    if now - guildRosterUpdatedAt >= levelRefreshSeconds then return true end
    return true, level
end

local function SenderLevel(guid, entry, now, guildLevel)
    local unit = UnitTokenFromGUID(guid)
    local level
    if ReadableString(unit) then
        level = ReadableLevel(UnitLevel(unit))
    end
    level = level or guildLevel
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
        entry.icon = ClassIcon(classToken)
    end
    return entry
end

ChatFrameUtil.AddSenderNameFilter(function(event, decoratedName, ...)
    if not playerEvents[event] or not ReadableString(decoratedName) then return end
    local showDetails = preferences.showLevel or preferences.showRace or preferences.showClassIcon
    local showGuildIcon = preferences.showGuildIcon and event ~= "CHAT_MSG_GUILD" and event ~= "CHAT_MSG_GUILD_DISCORD"
        and event ~= "CHAT_MSG_OFFICER" and event ~= "CHAT_MSG_WHISPER_INFORM"
    if not (showDetails or showGuildIcon) then return end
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
    local isMember, guildLevel
    if preferences.showLevel or showGuildIcon then isMember, guildLevel = GuildMember(guid, now) end
    local marker
    if showGuildIcon and isMember then
        local playerGUID = UnitGUID("player")
        if ReadableString(playerGUID) and guid ~= playerGUID then marker = GuildBanner() end
    end
    local entry = showDetails and SenderIdentity(guid, now)
    local level = preferences.showLevel and SenderLevel(guid, entry, now, guildLevel)
    local race = preferences.showRace and entry and entry.race
    local icon = preferences.showClassIcon and entry and entry.icon
    if marker or level or race or icon then
        return (marker or "") .. (level and ("|cffb0b0b0" .. level .. "|r ") or "") .. (race and ("|cffb0b0b0" .. race .. "|r ") or "") .. (icon or "") .. decoratedName
    end
end)
