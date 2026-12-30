local _, chatWise = ...
ChatWiseMuteMapSeek = true
local chat = ChatFrame1
local editBox = chat.editBox
local padding, gap, rowHeight = 5, 3, 18
local checkboxSize, channelSidePadding, columnGap = 13, 3, 2
local channelVerticalPadding, channelRowGap, channelRowHeight = 4, 2, 17
local channelLabelInset = checkboxSize + 2
local checks, footerButtons = {}, {}
local nativeBackground = chat.Background
local refreshQueued = false

if chat:IsMouseWheelEnabled() then
    chat:SetScript("OnMouseWheel", function(frame, delta)
        if frame:GetInsertMode() == SCROLLING_MESSAGE_FRAME_INSERT_MODE_TOP then
            delta = -delta
        end
        frame:ScrollByAmount(delta)
    end)
end

local function Panel(name, owner)
    local panel = CreateFrame("Frame", name, owner)
    panel:SetHeight(rowHeight)
    panel.background = panel:CreateTexture(nil, "BACKGROUND")
    panel.background:SetAllPoints()
    panel.background:SetTexture(owner.Background:GetTexture())
    return panel
end

local incoming = Panel("ChatWiseIncoming", chat)
incoming:SetPoint("BOTTOMLEFT", nativeBackground, "TOPLEFT")
incoming:SetPoint("BOTTOMRIGHT", nativeBackground, "TOPRIGHT")
incoming.separator = incoming:CreateTexture(nil, "BORDER")
incoming.separator:SetColorTexture(0.88, 0.82, 0.71, 0.20)
incoming.separator:SetHeight(1)
incoming.separator:SetPoint("BOTTOMLEFT", incoming, "BOTTOMLEFT", channelSidePadding, 0)
incoming.separator:SetPoint("BOTTOMRIGHT", incoming, "BOTTOMRIGHT", -channelSidePadding, 0)
local outgoing = Panel("ChatWiseOutgoing", chat)
-- The native editor has transparent padding below its visible input border.
outgoing:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", 3, 3)

-- Classic chat hides the entire edit box. Anchor the idle label to it, but
-- parent the label to the footer so it remains visible in either chat style.
local idleDestinationAlpha = 0.40
local editorLeftPadding = 15
local idleDestination = outgoing:CreateFontString("ChatWiseIdleDestination", "OVERLAY", "ChatFontNormal")
idleDestination:SetPoint("LEFT", editBox, "LEFT", editorLeftPadding, 0)
idleDestination:SetPoint("RIGHT", editBox, "CENTER", 0, 0)
idleDestination:SetJustifyH("LEFT")
idleDestination:SetWordWrap(false)
idleDestination:SetAlpha(idleDestinationAlpha)

local function ChannelColor(number)
    return (number and number > 0 and ChatTypeInfo["CHANNEL" .. number]) or ChatTypeInfo.CHANNEL
end

local function MatchChatColor(region, color)
    region:SetTextColor(color.r, color.g, color.b)
end

local nativeLeftInset
local usingSlashColor = false
local bypassingChatFade = false

local function KeepDraftVisible()
    if not editBox:HasFocus() then
        if bypassingChatFade then
            editBox:SetIgnoreParentAlpha(false)
            bypassingChatFade = false
        end
        return
    end
    -- A chat fade can finish after Blizzard has activated the editor.
    if editBox:GetAlpha() < 1 then editBox:SetAlpha(1) end
    if editBox:GetParent() ~= UIParent and editBox:GetEffectiveAlpha() < 0.5 and not editBox:IsIgnoringParentAlpha() then
        editBox:SetIgnoreParentAlpha(true)
        bypassingChatFade = true
    end
    local red, green, blue, alpha = editBox:GetTextColor()
    if alpha < 1 then editBox:SetTextColor(red, green, blue, 1) end
end

local function UpdateDestinationPrefix()
    KeepDraftVisible()
    local header = editBox.header
    local draft = editBox:GetText()
    local startsWithSlash = not issecretvalue(draft) and draft and draft:sub(1, 1) == "/"
    if startsWithSlash or nativeLeftInset then
        local left, right, top, bottom = editBox:GetTextInsets()
        if startsWithSlash then
            -- A native header refresh can change the destination width mid-command.
            if left ~= editorLeftPadding then
                nativeLeftInset = left
                editBox:SetTextInsets(editorLeftPadding, right, top, bottom)
            end
        else
            if left == editorLeftPadding then editBox:SetTextInsets(nativeLeftInset, right, top, bottom) end
            nativeLeftInset = nil
        end
    end
    chatWise.RefreshCaret()
    if editBox.languageHeader then editBox.languageHeader:SetAlpha(startsWithSlash and 0 or 1) end
    if startsWithSlash then
        MatchChatColor(editBox, ChannelColor(C_ChatInfo.GetGeneralChannelLocalID()))
        usingSlashColor = true
        header:SetAlpha(0)
        editBox.headerSuffix:SetAlpha(0)
        idleDestination:Hide()
        return
    end
    if usingSlashColor then
        -- A skin may hide the header with its text alpha. Only copy its RGB.
        local red, green, blue = header:GetTextColor()
        editBox:SetTextColor(red, green, blue, 1)
        usingSlashColor = false
    end
    local focused = editBox:HasFocus()
    local nativeHeaderVisible = editBox:IsShown() and header:IsShown()
    local headerAlpha = nativeHeaderVisible and not focused and idleDestinationAlpha or 1
    header:SetAlpha(headerAlpha)
    editBox.headerSuffix:SetAlpha(headerAlpha)
    idleDestination:Hide()
    if focused or nativeHeaderVisible then return end
    if editBox:IsShown() then
        if editBox.NewcomerHint:IsShown() then return end
        local promptText = editBox.prompt:IsShown() and editBox.prompt:GetText()
        if issecretvalue(promptText) or (promptText and promptText ~= "") then return end
    end

    local text = header:GetText()
    if issecretvalue(text) then return end
    -- Classic can switch back to Say and hide before refreshing its header.
    local chatType = editBox:GetChatType()
    if not issecretvalue(chatType) and chatType == "SAY" then
        text = CHAT_SAY_SEND
        local color = ChatTypeInfo.SAY
        idleDestination:SetTextColor(color.r, color.g, color.b)
    else
        idleDestination:SetTextColor(header:GetTextColor())
    end
    if not text or text == "" then return end
    idleDestination:SetText(text)
    idleDestination:Show()
end
editBox:HookScript("OnTextChanged", UpdateDestinationPrefix)
editBox:HookScript("OnShow", UpdateDestinationPrefix)
editBox:HookScript("OnHide", UpdateDestinationPrefix)
editBox:HookScript("OnSizeChanged", function(self, width)
    -- Blizzard fits the label to half the editor only when it updates the header.
    -- While typing a command, refresh the inset we will restore on leaving it.
    if not self:HasFocus() or issecretvalue(width) or width <= 0 then return end
    local left = nativeLeftInset or self:GetTextInsets()
    if self.headerSuffix:IsShown() or left - editorLeftPadding > width / 2 then
        self:UpdateHeader()
    end
end)

local languageButton = _G[editBox:GetName() .. "Language"]
chatWise.InitializeDraftControls(languageButton, padding, gap, UpdateDestinationPrefix)

local function Outline(name, owner, top, bottom)
    local outline = CreateFrame("Frame", name, owner, "BackdropTemplate")
    outline:SetPoint("TOPLEFT", top, "TOPLEFT", -1, 1)
    outline:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 1, -1)
    outline:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    outline:SetBackdropBorderColor(0.88, 0.82, 0.71, 0.22)
    return outline
end
local chatOutline = Outline("ChatWiseOutline", chat, incoming, outgoing)

-- Keep the toggle outside the grid so it never changes column widths or wrapping.
local checksCollapsed = false
local checksToggle = CreateFrame("Button", "ChatWiseChecksToggle", chat, "BackdropTemplate")
checksToggle:SetSize(12, 12)
checksToggle:SetFrameLevel(incoming:GetFrameLevel() + 2)
checksToggle:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
checksToggle:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
checksToggle:SetBackdropBorderColor(0.88, 0.82, 0.71, 0.45)
checksToggle:SetAlpha(0.60)
local checksSymbol = checksToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
checksSymbol:SetPoint("CENTER")
checksSymbol:SetTextColor(0.95, 0.9, 0.78)
checksToggle:SetFontString(checksSymbol)
checksToggle:SetText("−")
checksToggle:SetScript("OnEnter", function(self) self:SetAlpha(1) end)
checksToggle:SetScript("OnLeave", function(self) self:SetAlpha(0.60) end)
checksToggle:SetScript("OnClick", function(self)
    checksCollapsed = not checksCollapsed
    incoming:SetShown(not checksCollapsed)
    chatOutline:SetPoint("TOPLEFT", checksCollapsed and nativeBackground or incoming, "TOPLEFT", -1, 1)
    self:SetText(checksCollapsed and "+" or "−")
end)

local combatLog = ChatFrame2
local combatOutline = Outline("ChatWiseCombatOutline", combatLog, combatLog.Background, combatLog.Background)

local function UseCheckboxFont(label)
    local font, size, flags = label:GetFont()
    label:SetFont(font, math.max(7, math.min(8, size - 3)), flags)
end

local function ViewButton(name, parent, targetTab)
    local button = CreateFrame("Button", name, parent)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    button:SetScript("OnClick", function() FCF_Tab_OnClick(targetTab, "LeftButton") end)
    return button
end
local openCombatLog = ViewButton("ChatWiseOpenCombatLog", incoming, ChatFrame2Tab)
openCombatLog.label = openCombatLog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
UseCheckboxFont(openCombatLog.label)
openCombatLog.label:SetPoint("LEFT")
openCombatLog.label:SetText("Combat Log")
openCombatLog.label:SetTextColor(1, 1, 1)

local backToChat = ViewButton("ChatWiseBackToChat", combatLog, ChatFrame1Tab)
backToChat:SetPoint("BOTTOMLEFT", combatLog, "TOPLEFT", 0, 3)
backToChat:SetSize(22, 24)
local backArrow = backToChat:CreateTexture(nil, "ARTWORK")
backArrow:SetPoint("CENTER")
backArrow:SetSize(13, 13)
backArrow:SetAtlas("common-icon-backarrow")

local function MatchBackground(panel, background)
    local function MatchColor() panel.background:SetVertexColor(background:GetVertexColor()) end
    local function MatchAlpha() panel.background:SetAlpha(background:GetAlpha()) end
    MatchColor()
    MatchAlpha()
    hooksecurefunc(background, "SetVertexColor", MatchColor)
    hooksecurefunc(background, "SetAlpha", MatchAlpha)
end

local function JoinedZoneChannels(...)
    local channels = {}
    for index = 1, select("#", ...), 3 do
        local number, name, disabled = select(index, ...)
        local info = C_ChatInfo.GetChannelInfoFromIdentifier(name)
        if not disabled and number > 0 and info and info.channelType == Enum.PermanentChatChannelType.Zone and info.zoneChannelID then
            local _, displayName = GetChannelName(number)
            channels[#channels + 1] = { name = name, label = displayName or info.name, zoneID = info.zoneChannelID, number = number }
        end
    end
    return channels
end

local function NewCheck(label, filterKey)
    local check = CreateFrame("CheckButton", nil, incoming)
    check.filterKey = filterKey
    check:SetAlpha(0.86)
    local mark = check:CreateTexture(nil, "ARTWORK")
    mark:SetSize(checkboxSize, checkboxSize)
    mark:SetPoint("LEFT")
    mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    local tick = check:CreateTexture(nil, "OVERLAY")
    tick:SetAllPoints(mark)
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetCheckedTexture(tick)
    check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UseCheckboxFont(check.label)
    check.label:SetWordWrap(true)
    check.label:SetNonSpaceWrap(true)
    check.label:SetPoint("LEFT", mark, "RIGHT", 1, 0)
    check.label:SetJustifyH("LEFT")
    if label then check.label:SetText(label) end
    check:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    check:SetScript("OnClick", function(self)
        local channel = self.channel
        if channel then
            local info = C_ChatInfo.GetChannelInfoFromIdentifier(channel.name)
            if not info or info.channelType ~= Enum.PermanentChatChannelType.Zone or info.zoneChannelID ~= channel.zoneID then
                self:SetChecked(not ChatWiseHiddenChannels[self.filterKey])
                return
            end
        end
        chatWise.SetChannelHidden(self.filterKey, not self:GetChecked())
    end)
    return check
end

local guildCheck = NewCheck("Guild", "GUILD")
local raidCheck = NewCheck("Raid", "RAID")

local function RaidType()
    if IsInRaid(LE_PARTY_CATEGORY_HOME) then return "RAID" end
    if IsInRaid(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
end

local function PlaceCheck(check, column, cellWidth, top)
    check.label:SetWidth(math.max(1, cellWidth - channelLabelInset))
    local height = math.max(channelRowHeight, math.ceil(check.label:GetStringHeight()) + 4)
    check:SetSize(cellWidth, height)
    check:ClearAllPoints()
    check:SetPoint("TOPLEFT", incoming, "TOPLEFT", channelSidePadding + column * (cellWidth + columnGap), -top)
    check:Show()
    return height
end

local function LayoutChecks(width, channels)
    local widest = 1
    for index, channel in ipairs(channels) do
        local check = checks[index] or NewCheck()
        checks[index] = check
        check.channel = channel
        check.filterKey = channel.zoneID
        check.label:SetWidth(0)
        check.label:SetText(channel.label)
        widest = math.max(widest, math.ceil(check.label:GetStringWidth()) + channelLabelInset)
        check:SetChecked(chatWise.TrackJoinedChannel(channel))
    end
    for index = #channels + 1, #checks do checks[index]:Hide() end
    local available = math.max(1, width - 2 * channelSidePadding)
    -- Let long localized names wrap once a column has 112 UI units to work with.
    local preferredWidth = math.min(widest, 112)
    local columns = math.max(1, math.min(3, math.floor((available + columnGap) / (preferredWidth + columnGap))))
    local cellWidth = (available - (columns - 1) * columnGap) / columns
    local top, lineHeight = channelVerticalPadding, channelRowHeight
    for index = 1, #channels do
        local column = (index - 1) % columns
        lineHeight = math.max(lineHeight, PlaceCheck(checks[index], column, cellWidth, top))
        if column == columns - 1 or index == #channels then
            top = top + lineHeight + channelRowGap
            lineHeight = channelRowHeight
        end
    end
    local inGuild = IsInGuild()
    local raidType = RaidType()
    local controlCount = (inGuild and 1 or 0) + (raidType and 1 or 0) + (openCombatLog:IsShown() and 1 or 0)
    local rowColumns = math.max(columns, controlCount)
    local rowCellWidth = (available - (rowColumns - 1) * columnGap) / rowColumns
    local column = 0
    lineHeight = 0
    if inGuild then
        guildCheck:SetChecked(not ChatWiseHiddenChannels.GUILD)
        MatchChatColor(guildCheck.label, ChatTypeInfo.GUILD)
        lineHeight = PlaceCheck(guildCheck, column, rowCellWidth, top)
        column = column + 1
    else
        guildCheck:Hide()
    end
    if raidType then
        raidCheck:SetChecked(not ChatWiseHiddenChannels.RAID)
        MatchChatColor(raidCheck.label, ChatTypeInfo[raidType])
        lineHeight = math.max(lineHeight, PlaceCheck(raidCheck, column, rowCellWidth, top))
        column = column + 1
    else
        raidCheck:Hide()
    end
    local roomForToggle = false
    if openCombatLog:IsShown() then
        if column > 0 and rowCellWidth < openCombatLog.label:GetStringWidth() then
            top = top + lineHeight + channelRowGap
            column, rowCellWidth, lineHeight = 0, available, 0
        end
        local left = channelSidePadding + column * (rowCellWidth + columnGap)
        roomForToggle = width - left - openCombatLog.label:GetStringWidth() >= checksToggle:GetWidth() + channelSidePadding
        lineHeight = math.max(lineHeight, channelRowHeight)
        openCombatLog:SetPoint("TOPLEFT", incoming, "TOPLEFT", left, -top)
        openCombatLog:SetSize(rowCellWidth, lineHeight)
    elseif lineHeight == 0 and #channels > 0 then
        top = top - channelRowGap
    end
    incoming:SetHeight(top + lineHeight + channelVerticalPadding)
    -- If the last label could reach the corner, sit just beyond the border.
    local rightOffset = roomForToggle and -1 or checksToggle:GetWidth() + 1
    checksToggle:SetPoint("BOTTOMRIGHT", nativeBackground, "TOPRIGHT", rightOffset, 1)
end

local function PartyType()
    if IsInGroup(LE_PARTY_CATEGORY_HOME) then return "PARTY" end
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInRaid(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
end

local function ReplyTarget()
    local target, chatType = ChatFrameUtil.GetLastTellTarget()
    if not issecretvalue(target) and not issecretvalue(chatType) and target and target ~= "" and (chatType == "WHISPER" or chatType == "BN_WHISPER") then
        return target, chatType
    end
end

local function SelectDestination(tab)
    local chatType = tab.chatType
    local target
    if chatType == "CHANNEL" then
        -- Travel can reassign a channel number before the queued layout refresh.
        for _, channel in ipairs(JoinedZoneChannels(GetChannelList())) do
            if channel.zoneID == tab.zoneID then
                target = channel.number
                break
            end
        end
        if not target then return end
    elseif chatType == "REPLY" then
        target, chatType = ReplyTarget()
        if not target then return end
    elseif chatType == "PARTY" then
        chatType = PartyType()
        if not chatType then return end
    elseif chatType == "RAID" then
        chatType = RaidType()
        if not chatType then return end
    elseif chatType == "GUILD" and not IsInGuild() then
        return
    end
    chatWise.SelectDraftDestination(chatType, target)
    return true
end

local function NewFooterButton(label, chatType, zoneID, shownByDefault)
    local tab = CreateFrame("Button", nil, outgoing)
    tab.chatType = chatType
    tab.zoneID = zoneID
    tab.destination = zoneID or chatType
    tab.shownByDefault = shownByDefault ~= false
    local text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.label = text
    text:SetPoint("CENTER", tab, "CENTER", 0, 1)
    tab:SetFontString(text)
    if chatType == "PARTY" then
        tab:SetNormalFontObject("GameFontHighlightSmall")
        tab:SetHighlightFontObject("GameFontNormalSmall")
        tab:SetDisabledFontObject("GameFontDisableSmall")
    else
        local highlight = tab:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.08)
    end
    tab:SetText(label)
    tab:SetSize(math.ceil(text:GetStringWidth()) + 18, rowHeight)
    footerButtons[#footerButtons + 1] = tab
    if not chatType then return tab end
    tab.underline = tab:CreateTexture(nil, "ARTWORK")
    tab.underline:SetColorTexture(0.94, 0.77, 0.43, 0.86)
    tab.underline:SetHeight(1)
    tab.underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 5, 1)
    tab.underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -5, 1)
    tab.underline:Hide()
    tab:SetScript("OnClick", SelectDestination)
    return tab
end

local collapse = NewFooterButton("−")
collapse:SetWidth(22)
collapse:RegisterForClicks("LeftButtonDown")
collapse:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Minimize chat")
    GameTooltip:Show()
end)
collapse:SetScript("OnLeave", function() GameTooltip:Hide() end)

local say = NewFooterButton("Say", "SAY")
local party = NewFooterButton("Party", "PARTY")
local guild = NewFooterButton("Guild", "GUILD")
local raid = NewFooterButton("Raid", "RAID")
-- Permanent zone channel IDs stay the same across cities and local slot changes.
NewFooterButton("General", "CHANNEL", 1)
NewFooterButton("OOC", "CHANNEL", 47)
NewFooterButton("LookingForGroup", "CHANNEL", 26)
NewFooterButton("WorldDefense", "CHANNEL", 23)
NewFooterButton("LocalDefense", "CHANNEL", 22, false)
NewFooterButton("Trade", "CHANNEL", 2, false)
NewFooterButton("Trade (Services)", "CHANNEL", 42, false)
NewFooterButton("Trade (Local)", "CHANNEL", 46, false)
local reply = NewFooterButton("Reply", "REPLY")
local emotes = NewFooterButton("Emotes")
emotes:SetScript("OnClick", function(self)
    if editBox:HasFocus() then chatWise.RememberDraftDestination() end
    chatWise.ToggleEmoteMenu(self)
end)

local function NewCollapsedControl(name)
    local control = CreateFrame("Button", name, chat, "BackdropTemplate")
    control:SetIgnoreParentAlpha(true)
    control:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    control:SetBackdropColor(0.06, 0.05, 0.04, 0.8)
    control:SetBackdropBorderColor(0.88, 0.82, 0.71, 0.35)
    control:Hide()
    return control
end

-- Classic chat hides its idle editor. Keep a click target at the same anchors
-- for that case, and leave the real editor and draft in place in IM style.
local collapsedInput = NewCollapsedControl("ChatWiseCollapsedInput")
collapsedInput:SetAllPoints(editBox)
local inputHint = collapsedInput:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
inputHint:SetPoint("LEFT", collapsedInput, "LEFT", 15, 0)
inputHint:SetText("Open chat")

local expandButton = NewCollapsedControl("ChatWiseExpandButton")
expandButton:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", 3 + padding, -1)
expandButton:SetSize(collapse:GetWidth(), rowHeight)
local plus = expandButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
plus:SetPoint("CENTER")
expandButton:SetFontString(plus)
expandButton:SetHighlightFontObject("GameFontNormalSmall")
expandButton:SetText("+")

local collapsed = false
local expandedAlpha, languageAlpha, editorIgnoredParentAlpha
local suspendedMouse = {}

-- Alpha leaves invisible links, scrollbar buttons and resize handles clickable.
-- Keep native show/hide state intact as messages arrive and the dock updates.
local function SuspendMouse(frame)
    local clicks, motion, wheel = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled(), frame:IsMouseWheelEnabled()
    if clicks or motion or wheel then
        suspendedMouse[frame] = {clicks, motion, wheel}
        frame:EnableMouse(false)
        frame:EnableMouseWheel(false)
    end
end

local function SuspendMouseTree(frame)
    if frame:IsForbidden() then return end
    SuspendMouse(frame)
    for _, child in ipairs({frame:GetChildren()}) do SuspendMouseTree(child) end
end

local function UpdateCollapsedInput()
    collapsedInput:SetShown(collapsed and not editBox:IsShown())
end
editBox:HookScript("OnShow", UpdateCollapsedInput)
editBox:HookScript("OnHide", UpdateCollapsedInput)

local function ExpandChat()
    if not collapsed then return end
    collapsed = false
    expandButton:Hide()
    collapsedInput:Hide()
    chat:SetAlpha(expandedAlpha)
    chat:ResetAllFadeTimes()
    editBox:SetIgnoreParentAlpha(editorIgnoredParentAlpha)
    KeepDraftVisible()
    for frame, mouse in pairs(suspendedMouse) do
        frame:SetMouseClickEnabled(mouse[1])
        frame:SetMouseMotionEnabled(mouse[2])
        frame:EnableMouseWheel(mouse[3])
    end
    wipe(suspendedMouse)
    languageButton:SetAlpha(languageAlpha)
    incoming:SetShown(not checksCollapsed)
    checksToggle:Show()
    outgoing:Show()
end

collapse:SetScript("OnClick", function()
    if collapsed then return end
    GameTooltip:Hide()
    if editBox:HasFocus() then chatWise.PauseDraft() end
    ChatFrameUtil.SetLastActiveWindow(editBox)
    expandedAlpha, languageAlpha = chat:GetAlpha(), languageButton:GetAlpha()
    editorIgnoredParentAlpha = editBox:IsIgnoringParentAlpha()
    collapsed = true
    incoming:Hide()
    checksToggle:Hide()
    outgoing:Hide()
    SuspendMouse(chat)
    for _, key in ipairs({"FontStringContainer", "ScrollBar", "ScrollToBottomButton", "ResizeButton", "buttonFrame", "clickAnywhereButton"}) do
        if chat[key] then SuspendMouseTree(chat[key]) end
    end
    editBox:SetIgnoreParentAlpha(true)
    SuspendMouse(languageButton)
    languageButton:SetAlpha(0)
    chat:SetAlpha(0)
    UpdateCollapsedInput()
    expandButton:Show()
end)

expandButton:SetScript("OnClick", ExpandChat)
collapsedInput:SetScript("OnClick", function()
    ExpandChat()
    ChatFrameUtil.ActivateChat(editBox)
end)
editBox:HookScript("OnEditFocusGained", function()
    -- OpenChat queues its initial text after focus is gained. Let its hook
    -- handle Enter first, then cover other native ways to focus the editor.
    if collapsed then C_Timer.After(0, function() if editBox:HasFocus() then ExpandChat() end end) end
end)
hooksecurefunc(ChatFrameUtil, "OpenChat", function(text)
    if not editBox:HasFocus() then return end
    -- Enter queues a blank replacement for the next frame. Explicit commands
    -- and other nonempty initial text still belong to the native editor.
    if not issecretvalue(text) and text == "" and (collapsed or editBox:HasText()) then chatWise.CancelQueuedText() end
    if collapsed then ExpandChat() end
end)
chat:HookScript("OnHide", function()
    if not chat:IsShown() then ExpandChat() end
end)

local function ActiveDestination()
    local chatType = editBox:GetChatType()
    if issecretvalue(chatType) or not chatType then return end
    if chatType == "CHANNEL" then
        local target = editBox:GetAttribute("channelTarget")
        if issecretvalue(target) or not target then return end
        local number = GetChannelName(target)
        if issecretvalue(number) or not number or number <= 0 then return end
        for _, channel in ipairs(JoinedZoneChannels(GetChannelList())) do
            if channel.number == number then return channel.zoneID end
        end
    elseif chatType == "WHISPER" or chatType == "BN_WHISPER" then
        local recipient = editBox:GetTellTarget()
        local latest, latestType = ReplyTarget()
        if latest and not issecretvalue(recipient) and recipient == latest and chatType == latestType then return "REPLY" end
    elseif chatType == RaidType() then
        return "RAID"
    elseif chatType == PartyType() then
        return "PARTY"
    else
        return chatType
    end
end

-- Handle Tab before native completion can replace a draft or switch tell targets.
-- Use the same order and availability checks as the visible footer, even when it wraps.
local nativeTabPressed = editBox:GetScript("OnTabPressed")
editBox:SetScript("OnTabPressed", function(self, ...)
    if not self:HasFocus() or not outgoing:IsVisible() then
        if nativeTabPressed then return nativeTabPressed(self, ...) end
        return
    end
    local destination = ActiveDestination()
    local currentIndex = 0
    for index, tab in ipairs(footerButtons) do
        if tab.destination and tab.destination == destination then
            currentIndex = index
            break
        end
    end
    for step = 1, #footerButtons do
        local tab = footerButtons[(currentIndex + step - 1) % #footerButtons + 1]
        -- Membership or the reply target can disappear before the queued layout refresh.
        if tab.destination and tab:IsShown() and tab:IsEnabled() then
            AutoComplete_HideIfAttachedTo(self)
            if SelectDestination(tab) then return end
        end
    end
    if nativeTabPressed then return nativeTabPressed(self, ...) end
end)

local function UpdateTabSelection()
    local destination = ActiveDestination()
    for _, tab in ipairs(footerButtons) do
        if tab.underline then tab.underline:SetShown(tab:IsShown() and tab.destination == destination) end
    end
end

local function LayoutTabs(width, channels)
    local channelNumbers = {}
    for _, channel in ipairs(channels) do channelNumbers[channel.zoneID] = channel.number end
    say:SetShown(say.setting:GetValue())
    party:SetShown(party.setting:GetValue() and PartyType() ~= nil)
    local raidType = RaidType()
    raid:SetShown(raid.setting:GetValue() and raidType ~= nil)
    if raidType then MatchChatColor(raid.label, ChatTypeInfo[raidType]) end
    guild:SetShown(guild.setting:GetValue() and IsInGuild())
    reply:SetShown(reply.setting:GetValue())
    emotes:SetShown(emotes.setting:GetValue())
    local recipient, whisperType = ReplyTarget()
    reply:SetEnabled(recipient ~= nil)
    reply.label:SetAlpha(recipient and 1 or 0.45)
    MatchChatColor(say.label, ChatTypeInfo.SAY)
    MatchChatColor(guild.label, ChatTypeInfo.GUILD)
    MatchChatColor(reply.label, ChatTypeInfo[whisperType or "WHISPER"])
    if usingSlashColor then MatchChatColor(editBox, ChannelColor(C_ChatInfo.GetGeneralChannelLocalID())) end
    local left, top = padding, 0
    for _, tab in ipairs(footerButtons) do
        if tab.zoneID then
            local number = channelNumbers[tab.zoneID]
            tab:SetShown(tab.setting:GetValue() and number ~= nil)
            if tab:IsShown() then MatchChatColor(tab.label, ChannelColor(number)) end
        end
        if tab:IsShown() then
            local requiredWidth = tab:GetWidth()
            if tab == guild and raid:IsShown() then
                local pairWidth = requiredWidth + gap + raid:GetWidth()
                if pairWidth + 2 * padding <= width then requiredWidth = pairWidth end
            end
            if left > padding and left + requiredWidth + padding > width then
                left = padding
                top = top + rowHeight + gap
            end
            tab:ClearAllPoints()
            if tab == emotes then
                tab:SetPoint("TOPRIGHT", outgoing, "TOPRIGHT", -padding, -top)
            else
                tab:SetPoint("TOPLEFT", outgoing, "TOPLEFT", left, -top)
            end
            left = left + tab:GetWidth() + gap
        end
    end
    outgoing:SetSize(width, top + rowHeight + 1)
    UpdateTabSelection()
end

local function Refresh()
    refreshQueued = false
    local width = nativeBackground:GetWidth()
    local channels = JoinedZoneChannels(GetChannelList())
    LayoutChecks(width, channels)
    LayoutTabs(width, channels)
end

local function QueueRefresh()
    if not refreshQueued then
        refreshQueued = true
        C_Timer.After(0, Refresh)
    end
end

local observedTabs = {}
local function UsesChatWiseTabs()
    local selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    return selected == chat or (selected == combatLog and combatLog.isDocked)
end

local combatEditor = combatLog.editBox
local editorSuppressed = false
local previousDisableActivate
combatEditor:HookScript("OnShow", function(self)
    if editorSuppressed then self:Hide() end
end)

local function SetCombatEditorSuppressed(suppressed)
    if editorSuppressed == suppressed then return end
    editorSuppressed = suppressed
    if suppressed then
        previousDisableActivate = combatEditor.disableActivate
        combatEditor.disableActivate = true
        combatEditor:Hide()
    else
        combatEditor.disableActivate = previousDisableActivate
    end
end

local nativeFilterLayout
local function LayoutCombatFilters(docked)
    local filters = combatLog.CombatLogQuickButtonFrame
    if not filters or docked == (nativeFilterLayout ~= nil) then return end
    local progress = CombatLogQuickButtonFrame_CustomProgressBar
    local background = CombatLogQuickButtonFrame_CustomTexture
    if docked then
        nativeFilterLayout = {parent = filters:GetParent(), scale = filters:GetScale(), anchors = {},
            progressAlpha = progress:GetAlpha(), backgroundAlpha = background:GetAlpha()}
        for index = 1, filters:GetNumPoints() do
            nativeFilterLayout.anchors[index] = {filters:GetPoint(index)}
        end
        progress:SetAlpha(0)
        background:SetAlpha(0)
        filters:SetParent(combatLog)
        local scale = 0.75
        local height = filters:GetHeight()
        backToChat:SetHeight(height)
        -- WoW reserves the unscaled row height above the messages. Center the
        -- scaled native tabs and overflow control in that row alongside the arrow.
        local bottom = (3 + height * (1 - scale) / 2) / scale
        local scrollbarWidth = combatLog.ScrollBar and combatLog.ScrollBar:GetWidth() or 0
        filters:ClearAllPoints()
        filters:SetScale(scale)
        filters:SetPoint("BOTTOMLEFT", combatLog, "TOPLEFT", (backToChat:GetWidth() + gap) / scale, bottom)
        filters:SetPoint("BOTTOMRIGHT", combatLog, "TOPRIGHT", scrollbarWidth / scale, bottom)
    else
        filters:SetParent(nativeFilterLayout.parent)
        filters:ClearAllPoints()
        filters:SetScale(nativeFilterLayout.scale)
        for _, anchor in ipairs(nativeFilterLayout.anchors) do filters:SetPoint(unpack(anchor)) end
        progress:SetAlpha(nativeFilterLayout.progressAlpha)
        background:SetAlpha(nativeFilterLayout.backgroundAlpha)
        nativeFilterLayout = nil
    end
end

local function FitCombatLogToChat()
    local _, topAnchor, _, topX, topY = combatLog:GetPointByName("TOPLEFT")
    local _, bottomAnchor, _, bottomX, bottomY = combatLog:GetPointByName("BOTTOMRIGHT")
    local filters = combatLog.CombatLogQuickButtonFrame
    if combatLog.isDocked and filters then
        local _, _, _, leftInset = combatLog.Background:GetPointByName("TOPLEFT")
        local _, _, _, rightInset, bottomInset = combatLog.Background:GetPointByName("BOTTOMRIGHT")
        -- Forever reapplies this top offset after dock updates. Its three-unit
        -- background padding puts the log just above the channel header.
        local filterHeight = filters:GetHeight()
        if topAnchor ~= incoming or topX ~= -leftInset or topY ~= -filterHeight then
            combatLog:SetPoint("TOPLEFT", incoming, "TOPLEFT", -leftInset, -filterHeight)
        end
        if bottomAnchor ~= outgoing or bottomX ~= -rightInset or bottomY ~= -bottomInset then
            combatLog:SetPoint("BOTTOMRIGHT", outgoing, "BOTTOMRIGHT", -rightInset, -bottomInset)
        end
    else
        -- Release only anchors that still belong to ChatWise when a window floats.
        if topAnchor == incoming then combatLog:SetPoint("TOPLEFT", chat, "TOPLEFT", 0, 0) end
        if bottomAnchor == outgoing then combatLog:SetPoint("BOTTOMRIGHT", chat, "BOTTOMRIGHT", 0, 0) end
    end
end

local function HideTabStrip()
    -- Keep the dock manager running. It handles native frame sizing and selection.
    local docked = not not combatLog.isDocked
    if openCombatLog:IsShown() ~= docked then QueueRefresh() end
    openCombatLog:SetShown(docked)
    backToChat:SetShown(docked)
    combatOutline:SetShown(docked)
    SetCombatEditorSuppressed(docked)
    LayoutCombatFilters(docked)
    FitCombatLogToChat()
    for _, frame in ipairs(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES) do
        local tab = _G[frame:GetName() .. "Tab"]
        if not observedTabs[tab] then
            tab:HookScript("OnShow", function(self)
                if frame.isDocked and UsesChatWiseTabs() then self:Hide() end
            end)
            observedTabs[tab] = true
        end
        if UsesChatWiseTabs() then tab:Hide() end
    end
    if UsesChatWiseTabs() then GENERAL_CHAT_DOCK.overflowButton:Hide() end
end

local function InitializeTabSettings(category, layout)
    ChatWiseTabSettings = ChatWiseTabSettings or {}
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Tabs below chat"))
    for _, tab in ipairs(footerButtons) do
        if tab ~= collapse then
            local key = tab.zoneID and "channel" .. tab.zoneID or tab.chatType or "EMOTES"
            local label = "Show " .. tab:GetText() .. " tab"
            local setting = Settings.RegisterAddOnSetting(category, "ChatWise_tab_" .. key, key, ChatWiseTabSettings, Settings.VarType.Boolean, label, tab.shownByDefault)
            tab.setting = setting
            setting:SetValueChangedCallback(QueueRefresh)
            Settings.CreateCheckbox(category, setting, "Show this tab below the chat editor when available. This does not change incoming messages.")
        end
    end
end

local function InitializeFadeSettings(category)
    ChatWiseFadeSettings = ChatWiseFadeSettings or {}
    local enabled = Settings.RegisterAddOnSetting(category, "ChatWise_fadeMessages", "fadeMessages", ChatWiseFadeSettings, Settings.VarType.Boolean, "Fade chat messages", chat:GetFading())
    Settings.CreateCheckbox(category, enabled, "Uncheck to keep messages visible in the General window until they scroll out of view.")
    local function IsEnabled()
        return enabled:GetValue()
    end

    local function AddSecondsSlider(key, label, tooltip, defaultSeconds, maximumSeconds)
        local setting = Settings.RegisterAddOnSetting(category, "ChatWise_" .. key, key, ChatWiseFadeSettings, Settings.VarType.Number, label, defaultSeconds)
        local options = Settings.CreateSliderOptions(1, maximumSeconds, 1)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(seconds) return ("%d s"):format(seconds) end)
        local slider = Settings.CreateSlider(category, setting, options, tooltip)
        -- Settings search reads parentInitializer across categories. Keep the
        -- dependency local to the slider and reevaluate it on checkbox changes.
        slider:AddModifyPredicate(IsEnabled)
        slider:AddEvaluateStateCVar(enabled:GetVariable())
        return setting
    end

    local delay = AddSecondsSlider("delaySeconds", "Delay before fading", "How long messages stay fully visible before fading begins.", chat:GetTimeVisible(), 300)
    local duration = AddSecondsSlider("durationSeconds", "Fade duration", "How long messages take to fade from fully visible to invisible.", chat:GetFadeDuration(), 30)
    local function ApplyFadeSettings()
        chat:SetTimeVisible(delay:GetValue())
        chat:SetFadeDuration(duration:GetValue())
        chat:SetFading(IsEnabled())
    end
    local function RestartFading()
        ApplyFadeSettings()
        chat:ResetAllFadeTimes()
    end
    enabled:SetValueChangedCallback(RestartFading)
    delay:SetValueChangedCallback(RestartFading)
    duration:SetValueChangedCallback(RestartFading)
    ApplyFadeSettings()

    -- WoW turns fading back on when gamepad focus leaves chat.
    if chat.UnfocusGamepad then
        hooksecurefunc(chat, "UnfocusGamepad", function()
            if not IsEnabled() then chat:SetFading(false) end
        end)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, isInitialLogin, isReloadingUI)
    if event == "PLAYER_LOGOUT" then
        chatWise.SaveReloadHistory()
        return
    end
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        -- Forever 1.60 prints a battleground roster summary before clearing its
        -- restricted player tables. After chat history changes, that clear can
        -- fail every frame. Leave ordinary system lines and world cleanup intact.
        if BattlegroundChatFilters and BattlegroundChatFilters.StartBGChatFilter then
            BattlegroundChatFilters:UnregisterEvent("PLAYER_ENTERING_BATTLEGROUND")
        end
        chatWise.InitializeSender()
        chatWise.InitializeHistory()
        self:RegisterEvent("PLAYER_LOGOUT")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        -- Keep receiving messages while Forever builds its native settings.
        -- Register our controls only after that pass, including on /reload.
        self:RegisterEvent("SETTINGS_LOADED")
        return
    elseif event == "SETTINGS_LOADED" then
        self:UnregisterEvent("SETTINGS_LOADED")
        local category, layout = Settings.RegisterVerticalLayoutCategory("ChatWise")
        chatWise.RegisterSenderSettings(category)
        InitializeFadeSettings(category)
        InitializeTabSettings(category, layout)
        Settings.RegisterAddOnCategory(category)
        chatWise.CreateMinimapButton(category)
        MatchBackground(incoming, nativeBackground)
        MatchBackground(outgoing, nativeBackground)
        hooksecurefunc(editBox, "UpdateHeader", UpdateTabSelection)
        hooksecurefunc(editBox, "UpdateHeader", UpdateDestinationPrefix)
        hooksecurefunc(editBox, "UpdateNewcomerEditBoxHint", UpdateDestinationPrefix)
        UpdateDestinationPrefix()
        HideTabStrip()
        hooksecurefunc("FCFDock_UpdateTabs", HideTabStrip)
        hooksecurefunc("FCFDock_ForceReanchoring", FitCombatLogToChat)
        chat:HookScript("OnSizeChanged", QueueRefresh)
        hooksecurefunc(ChatFrameUtil, "SetLastTellTarget", QueueRefresh)
        for _, name in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE",
            "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS", "UPDATE_CHAT_COLOR", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "UI_SCALE_CHANGED" }) do
            self:RegisterEvent(name)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        chatWise.RestoreReloadHistory(isReloadingUI)
        if not say.setting then return end
    end
    QueueRefresh()
end)
