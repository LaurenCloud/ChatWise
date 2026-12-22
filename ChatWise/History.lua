local _, chatWise = ...
local chat = ChatFrame1
-- SUSPENDED is the automatic zone departure. An explicit leave sends YOU_LEFT.
-- Filter before formatting so the notice never enters either chat history.
ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE", function(frame, event, notice, playerName, language, channelName, targetName, flags, zoneChannelID)
    return frame == chat and not issecretvalue(notice) and (notice == "YOU_CHANGED" or notice == "SUSPENDED")
        and not issecretvalue(zoneChannelID) and type(zoneChannelID) == "number" and zoneChannelID > 0
end)

local hidden, history
local filtering, restoring = false, false
local visibleCount = 0
local messageFilters = {
    CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_GUILD_DISCORD = "GUILD",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
}

-- Instance parties and raids share event names. Remember the roster at arrival
-- using the formatter's per-message payload, which survives native backfill.
local instanceRaidPayloads = setmetatable({}, {__mode = "k"})
local function IsInstanceChat(event)
    return event == "CHAT_MSG_INSTANCE_CHAT" or event == "CHAT_MSG_INSTANCE_CHAT_LEADER"
end

-- The native formatter stores the original CHAT_MSG_CHANNEL payload after the
-- history IDs. Field seven identifies General, Trade, etc. across slot changes.
local function HiddenMessage(text, red, green, blue, chatTypeID, accessID, typeID, event, payload)
    if issecretvalue(event) then return false end
    if IsInstanceChat(event) then
        return hidden.RAID == true and not issecretvalue(payload) and instanceRaidPayloads[payload] == true
    end
    if event ~= "CHAT_MSG_CHANNEL" then return hidden[messageFilters[event]] == true end
    if issecretvalue(payload) or type(payload) ~= "table" or not canaccesstable(payload) then return false end
    local channelID = payload[7]
    return not issecretvalue(channelID) and hidden[channelID] == true
end

-- Backfill copies already-formatted lines, including links, event arguments and
-- censorship callbacks. It does not dispatch chat events or AddMessage observers.
local function RestoreVisibleHistory(readingIndex)
    local offset = readingIndex and 0 or chat:GetScrollOffset()
    -- Clear also moves the native scrollbar to the bottom mid-rebuild.
    chat:RemoveMessagesByPredicate(function() return true end)
    local function BackfillIfVisible(index, ...)
        if not HiddenMessage(...) then
            chat:BackFillMessage(...)
            if readingIndex and index > readingIndex then offset = offset + 1 end
        end
    end
    for index = history:GetNumMessages(), 1, -1 do
        BackfillIfVisible(index, history:GetMessageInfo(index))
    end
    visibleCount = chat:GetNumMessages()
    offset = math.min(offset, chat:GetMaxScrollRange())
    if chat:GetScrollOffset() ~= offset then chat:SetScrollOffset(offset) end
end

local function ModifyDisplay(action, ...)
    restoring = true
    local success, message = pcall(action, ...)
    restoring = false
    if not success then error(message) end
end

-- Keep formatted text and the fields needed for display and filtering. Native
-- access IDs, event payloads and moderation callbacks belong to the old UI.
local function ReadReloadLine(source, index)
    local text, red, green, blue, chatTypeID, _, _, event, payload = source:GetMessageInfo(index)
    if issecretvalue(text) or type(text) ~= "string" or issecretvalue(event) or issecretvalue(payload) then return end
    if issecretvalue(red) or issecretvalue(green) or issecretvalue(blue) or issecretvalue(chatTypeID) then return end
    local line = {
        text = text,
        red = type(red) == "number" and red or nil,
        green = type(green) == "number" and green or nil,
        blue = type(blue) == "number" and blue or nil,
        chatTypeID = type(chatTypeID) == "number" and chatTypeID or nil,
    }
    if event == "CHAT_MSG_CHANNEL" and type(payload) == "table" then
        if not canaccesstable(payload) then return end
        local channelID = payload[7]
        if issecretvalue(channelID) then return end
        if type(channelID) == "number" then
            line.event = event
            line.channelID = channelID
        end
    elseif IsInstanceChat(event) then
        line.event = event
        line.instanceRaid = instanceRaidPayloads[payload]
    elseif messageFilters[event] then
        line.event = event
    end
    return line
end

function chatWise.SaveReloadHistory()
    local source = filtering and history or chat
    local lines = {}
    for index = 1, source:GetNumMessages() do
        local line = ReadReloadLine(source, index)
        if line then lines[#lines + 1] = line end
    end
    ChatWiseReloadHistory = lines
end

function chatWise.RestoreReloadHistory(isReloadingUI)
    local lines = ChatWiseReloadHistory
    ChatWiseReloadHistory = nil
    if not isReloadingUI or type(lines) ~= "table" then return end

    -- Backfill the complete buffer once, newest first. Startup messages take
    -- priority, including those already hidden by the character's checkboxes.
    local destination = filtering and history or chat
    local available = destination:GetMaxLines() - destination:GetNumMessages()
    local oldestIndex = math.max(1, #lines - available + 1)
    for index = #lines, oldestIndex, -1 do
        local line = lines[index]
        local payload
        if line.channelID then payload = {[7] = line.channelID} end
        if line.instanceRaid then
            payload = {}
            instanceRaidPayloads[payload] = true
        end
        destination:BackFillMessage(line.text, line.red, line.green, line.blue, line.chatTypeID, nil, nil, line.event, payload)
    end
    if filtering then ModifyDisplay(RestoreVisibleHistory) end
end

-- Native offsets count visible messages from newest to oldest. Resolve the
-- position against the old filter before changing which messages count.
local function GetReadingIndex()
    local offset = chat:GetScrollOffset()
    if offset == 0 then return end
    if not filtering then return chat:GetNumMessages() - offset end
    for index = history:GetNumMessages(), 1, -1 do
        if not HiddenMessage(history:GetMessageInfo(index)) then
            if offset == 0 then return index end
            offset = offset - 1
        end
    end
end

local function ApplyVisibility(readingIndex)
    if not filtering then
        if not next(hidden) then return end
        if not history then
            history = CreateFrame("ScrollingMessageFrame")
            history:Hide()
        end
        history:SetMaxLines(chat:GetMaxLines())
        for index = 1, chat:GetNumMessages() do history:AddMessage(chat:GetMessageInfo(index)) end
        filtering = true
    end
    ModifyDisplay(RestoreVisibleHistory, readingIndex)
    if not next(hidden) then
        filtering = false
        history:Clear()
    end
end

function chatWise.SetChannelHidden(channelID, hide)
    if (hidden[channelID] == true) == hide then return end
    local readingIndex = GetReadingIndex()
    hidden[channelID] = hide or nil
    ApplyVisibility(readingIndex)
end

function chatWise.TrackJoinedChannel(channel)
    -- Migrate a native window exclusion from the previous ChatWise once. WoW must
    -- deliver the channel to this window to retain lines received while hidden.
    if not chat:ContainsChannel(channel.name) then
        for _, nativeID in pairs(chat.zoneChannelList) do
            if nativeID == channel.zoneID then return not hidden[channel.zoneID] end
        end
        chatWise.SetChannelHidden(channel.zoneID, true)
        chat:SetChannelEnabled(channel.name, true)
    end
    return not hidden[channel.zoneID]
end

function chatWise.InitializeHistory()
    ChatWiseHiddenChannels = ChatWiseHiddenChannels or {}
    hidden = ChatWiseHiddenChannels
    hidden.WHISPER = nil
    -- Keep Guild delivery enabled so its checkbox can restore hidden arrivals.
    if not chat:ContainsMessageGroup("GUILD") then
        hidden.GUILD = true
        chat:AddMessageGroup("GUILD")
    end
    if not chat:ContainsMessageGroup("RAID") then
        hidden.RAID = true
        chat:AddMessageGroup("RAID")
    end
    if not chat:ContainsMessageGroup("RAID_LEADER") then chat:AddMessageGroup("RAID_LEADER") end
    hooksecurefunc(chat, "AddMessage", function(_, ...)
        local event, payload = select(8, ...)
        if not issecretvalue(event) and IsInstanceChat(event) and IsInRaid(LE_PARTY_CATEGORY_INSTANCE)
            and not issecretvalue(payload) and type(payload) == "table" then
            instanceRaidPayloads[payload] = true
        end
        if not filtering or restoring then return end
        local limit = history:GetMaxLines()
        local evictVisible = history:GetNumMessages() == limit and visibleCount < limit and not HiddenMessage(history:GetMessageInfo(1))
        history:AddMessage(...)
        local incomingHidden = HiddenMessage(...)
        if evictVisible or incomingHidden then
            -- Forever evaluates removal predicates oldest first. Account for an
            -- eviction even when hidden lines left free slots in the visible feed.
            ModifyDisplay(chat.RemoveMessagesByPredicate, chat, function(...)
                if evictVisible then
                    evictVisible = false
                    return true
                end
                return HiddenMessage(...)
            end)
            local offset = chat:GetScrollOffset()
            if offset > 0 then
                chat:SetScrollOffset(math.min(chat:GetMaxScrollRange(), offset - (incomingHidden and 1 or 0)))
            end
        end
        visibleCount = chat:GetNumMessages()
    end)
    hooksecurefunc(chat, "Clear", function()
        if filtering and not restoring then
            history:Clear()
            visibleCount = 0
        end
    end)
    -- Native moderation, color changes, backfill, and retention changes apply
    -- to the retained history too. A subsequent checkbox click cannot undo them.
    for _, method in ipairs({"BackFillMessage", "TransformMessages", "AdjustMessageColors", "RemoveMessagesByPredicate", "SetMaxLines"}) do
        hooksecurefunc(chat, method, function(_, ...)
            if filtering and not restoring then
                history[method](history, ...)
                ModifyDisplay(RestoreVisibleHistory)
            end
        end)
    end
    ApplyVisibility(GetReadingIndex())
end
