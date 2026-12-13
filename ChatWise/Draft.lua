local _, chatWise = ...
local chat = ChatFrame1
local editBox = chat.editBox

-- OpenChat schedules text and an optional cursor position together for
-- the next native OnUpdate. Cancel both without rewriting the live buffer.
function chatWise.CancelQueuedText()
    editBox.setText = 0
    editBox.desiredCursorPosition = nil
end

function chatWise.SelectDraftDestination(chatType, target)
    chatWise.CancelCursorClick("destination selected")
    -- Activation can reset the chat type on show. Set the destination afterwards.
    -- Leave the native text buffer, including links and the cursor, in place.
    ChatFrameUtil.ActivateChat(editBox)
    if chatType == "CHANNEL" then
        editBox:SetChannelTarget(target)
    elseif target then
        editBox:SetTellTarget(target)
    end
    editBox:SetChatType(chatType)
    editBox:SetStickyType(chatType)
    editBox:UpdateHeader()
end

function chatWise.RememberDraftDestination()
    local destination = editBox:GetChatType()
    if not issecretvalue(destination) and destination then editBox:SetStickyType(destination) end
end

function chatWise.PauseDraft()
    chatWise.CancelCursorClick("draft paused")
    chatWise.RememberDraftDestination()
    editBox:ClearFocus()
end

-- Keep the actual buffer, including item links, selection and tell target.
-- Blizzard's normal Escape path calls ClearChat even for a nonempty draft.
local nativeEscapePressed = editBox:GetScript("OnEscapePressed")
editBox:SetScript("OnEscapePressed", function(self)
    if not self:HasText() then return nativeEscapePressed(self) end
    if not AutoCompleteEditBox_OnEscapePressed(self) then chatWise.PauseDraft() end
end)

local discardDraft = CreateFrame("Button", "ChatWiseDiscardDraft", editBox, "BackdropTemplate")
discardDraft:SetSize(24, 22)
discardDraft:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
discardDraft:SetBackdropColor(0.15, 0.12, 0.08, 0.95)
discardDraft:SetBackdropBorderColor(0.94, 0.77, 0.43, 0.8)
discardDraft:RegisterForClicks("LeftButtonDown")
local cross = discardDraft:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
cross:SetPoint("CENTER")
cross:SetText("×")
cross:SetTextColor(1, 0.92, 0.72)
discardDraft:SetScript("OnEnter", function() discardDraft:SetBackdropColor(0.38, 0.27, 0.12, 1) end)
discardDraft:SetScript("OnLeave", function() discardDraft:SetBackdropColor(0.15, 0.12, 0.08, 0.95) end)

local function DiscardDraft()
    -- The global press and the button click can both arrive for one press.
    if not discardDraft:IsVisible() then return end
    chatWise.CancelCursorClick("draft discarded")
    discardDraft:Hide()
    chatWise.RememberDraftDestination()
    -- Discard even if OpenChat has queued an initial slash for the next frame.
    chatWise.CancelQueuedText()
    editBox:ClearChat()
    if editBox:HasFocus() then editBox:ClearFocus() end
end
discardDraft:SetScript("OnClick", DiscardDraft)

-- A native control can consume its own mouse scripts. Route each global
-- press to at most one action, leaving focus and dragging to the client.
local mouseEvents = CreateFrame("Frame")
mouseEvents:RegisterEvent("GLOBAL_MOUSE_DOWN")
mouseEvents:RegisterEvent("GLOBAL_MOUSE_UP")
mouseEvents:SetScript("OnEvent", function(_, event, button)
    if button ~= "LeftButton" then return end
    if event == "GLOBAL_MOUSE_UP" then return chatWise.FinishCursorClick() end

    if discardDraft:IsVisible() and discardDraft:IsMouseOver() and GetMouseFoci()[1] == discardDraft then
        return DiscardDraft()
    end
    chatWise.BeginCursorClick()
end)

function chatWise.InitializeDraftControls(languageButton, padding, gap, updateDestinationPrefix)
    local previousRightOffset = 8
    local function UsesNativeRightAnchor()
        local _, relative, point, offset, vertical = editBox:GetPointByName("RIGHT")
        if issecretvalue(relative) or issecretvalue(point) or issecretvalue(offset) or issecretvalue(vertical) then return false end
        return relative == chat.ScrollBar and point == "RIGHT" and vertical == 0
            and (math.abs(offset - 8) < 0.01 or math.abs(offset - previousRightOffset) < 0.01)
    end

    local function LayoutFocusControl()
        local focused = editBox:HasFocus()
        local neighbor = languageButton:IsShown() and languageButton or editBox
        -- The native right anchor is eight units beyond the scrollbar. The language
        -- button, when present, overlaps the editor by eight units at its left edge.
        local reservedWidth = 0
        if focused then
            reservedWidth = discardDraft:GetWidth() + gap + padding
            if languageButton:IsShown() then reservedWidth = reservedWidth + languageButton:GetWidth() - 8 end
        end
        -- Don't add a conflicting anchor when another addon has moved the editor.
        if UsesNativeRightAnchor() then
            previousRightOffset = 8 - reservedWidth
            editBox:SetPoint("RIGHT", chat.ScrollBar, "RIGHT", previousRightOffset, 0)
        end
        discardDraft:SetPoint("LEFT", neighbor, "RIGHT", gap, 0)
        discardDraft:SetShown(focused)
    end

    local function UpdateFocusControl()
        -- Focus can leave before the mouse press reaches ×. Keep its hit area
        -- in place for that press, then lay out using the current focus state.
        if not editBox:HasFocus() and discardDraft:IsVisible() and discardDraft:IsMouseOver() then
            C_Timer.After(0, LayoutFocusControl)
        else
            LayoutFocusControl()
        end
        updateDestinationPrefix()
    end
    editBox:HookScript("OnEditFocusGained", UpdateFocusControl)
    editBox:HookScript("OnEditFocusLost", UpdateFocusControl)
    languageButton:HookScript("OnShow", UpdateFocusControl)
    languageButton:HookScript("OnHide", UpdateFocusControl)
    UpdateFocusControl()
end
