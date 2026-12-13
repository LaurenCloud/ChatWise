local _, chatWise = ...
local editBox = ChatFrame1.editBox
local blinkSeconds = 0.5
local elapsedSeconds = 0
local cursorPosition, cursorOffset, cursorHeight

-- Reinforce the native caret at small UI scales. Use the client's rendered
-- offset so links, multibyte characters and horizontal scrolling stay native.
local caret = CreateFrame("Frame", "ChatWiseCaret", editBox)
caret:EnableMouse(false)
caret:Hide()
local bar = caret:CreateTexture(nil, "OVERLAY")
bar:SetAllPoints()
bar:SetColorTexture(1, 0.94, 0.68, 1)
caret:SetScript("OnUpdate", function(self, elapsed)
    elapsedSeconds = elapsedSeconds + elapsed
    if elapsedSeconds < blinkSeconds then return end
    elapsedSeconds = elapsedSeconds % blinkSeconds
    self:SetAlpha(self:GetAlpha() == 0 and 1 or 0)
end)

-- A click can focus the field without moving its insertion point. Measure only
-- on a click, using the same font and the text inset visible at mouse-down.
local measurement = editBox:CreateFontString()
measurement:Hide()
local function CursorStops(text)
    local stops = {0}
    local index = 1
    while index <= #text do
        if text:sub(index, index) == "|" then
            -- Keep an entire item link, including its optional color, indivisible.
            -- Leave other escape sequences to WoW.
            local _, colorEnd = text:find("^|c%x%x%x%x%x%x%x%x", index)
            local _, linkEnd = text:find("^|H.-|h.-|h", colorEnd and colorEnd + 1 or index)
            if not linkEnd then return end
            index = linkEnd + 1
            if colorEnd and text:sub(index, index + 1) == "|r" then index = index + 2 end
        else
            -- EditBox cursor positions are byte offsets. Skip UTF-8 continuation bytes.
            index = text:find("[^\128-\191]", index + 1) or #text + 1
        end
        stops[#stops + 1] = index - 1
    end
    return stops
end

local function MeasureClick(offset)
    local text, position = editBox:GetText(), editBox:GetCursorPosition()
    if issecretvalue(text) or issecretvalue(position) then return nil, "restricted draft" end
    if not text or text == "" then return nil, "empty field" end
    if editBox:IsInIMECompositionMode() then return nil, "input method active" end
    local width = editBox:GetWidth()
    if issecretvalue(width) then return nil, "restricted layout" end
    local left, right = editBox:GetTextInsets()
    local stops = CursorStops(text)
    if not stops then return nil, "native markup" end
    local font, height, flags = editBox:GetFont()
    if not font or not height then return nil, "missing font" end
    measurement:SetFont(font, height, flags)
    local function WidthTo(byteOffset)
        if byteOffset == 0 then return 0 end
        return measurement:GetUnboundedStringWidthForText(text:sub(1, byteOffset))
    end
    -- For a scrolled draft, use the last rendered caret to locate the visible slice.
    local scroll = 0
    if WidthTo(#text) > width - left - right then
        if cursorPosition ~= position or not cursorOffset then return nil, "unknown scroll position" end
        scroll = math.max(0, WidthTo(position) - cursorOffset)
    end
    local target = offset + scroll
    local low, high = 1, #stops
    while high - low > 1 do
        local middle = math.floor((low + high) / 2)
        if WidthTo(stops[middle]) < target then low = middle else high = middle end
    end
    local before, after = WidthTo(stops[low]), WidthTo(stops[high])
    local useBefore = target < (before + after) / 2
    return useBefore and stops[low] or stops[high], (useBefore and before or after) - scroll, text
end

local pendingClick
local inspectClick = false
function chatWise.InspectNextClick()
    inspectClick = true
    print("ChatWise will check the next left click. Type a few words, then click between them.")
end

local function ReportClick(reason)
    if not inspectClick then return end
    inspectClick = false
    print("ChatWise click — " .. reason)
end

function chatWise.CancelCursorClick(reason)
    if pendingClick then ReportClick(reason) end
    pendingClick = nil
end

-- Cursor and focus updates can also cause text notifications. Only the
-- original, readable buffer is eligible for this click, even at equal lengths.
local function SameDraft(click)
    local text = editBox:GetText()
    return not issecretvalue(text) and text == click.text
end

local function ApplyClick(click)
    if not editBox:HasFocus() or not editBox:IsVisible() then return "field lost focus" end
    if editBox:IsInIMECompositionMode() then return chatWise.CancelCursorClick("input method active") end
    if not SameDraft(click) then return "draft changed or restricted" end
    local position = editBox:GetCursorPosition()
    if issecretvalue(position) then return "restricted cursor" end
    if position ~= click.position then
        if editBox:HasAnyForbiddenAspects(Enum.ForbiddenAspect.ScriptedInput) then return "cursor changes blocked" end
        editBox:SetCursorPosition(click.position)
    end
    local actual = editBox:GetCursorPosition()
    if issecretvalue(actual) or actual ~= click.position then return "cursor did not move" end
    if cursorPosition ~= actual then
        cursorPosition, cursorOffset = actual, click.offset
    end
    chatWise.RefreshCaret()
    return position == actual and "matched" or "corrected"
end

-- Use the text and glyph boundaries visible at press time. An incidental
-- focus change is allowed, but deliberate actions invalidate both passes.
function chatWise.BeginCursorClick()
    chatWise.CancelCursorClick("superseded by another press")
    if not editBox:IsVisible() or not editBox:IsMouseOver() then return ReportClick("outside the editor") end
    if IsModifierKeyDown() then return ReportClick("modifier held") end
    local target = GetMouseFoci()[1]
    if target ~= editBox and target ~= editBox.header and target ~= editBox.headerSuffix then
        if inspectClick then
            local name = target and not target:IsForbidden() and target:GetName()
            ReportClick("mouse target " .. (name or "unknown"))
        end
        return
    end
    local left = editBox:GetLeft()
    if issecretvalue(left) or not left then return ReportClick("editor bounds unavailable") end
    local x, y = GetCursorPosition()
    local offset = x / editBox:GetEffectiveScale() - left - editBox:GetTextInsets()
    local position, renderedOffset, text = MeasureClick(offset)
    if not position then return ReportClick(renderedOffset) end
    pendingClick = {x = x, y = y, position = position, offset = renderedOffset, requestedOffset = offset,
        text = text, unchanged = 0, focusLosses = 0, hides = 0}
end

function chatWise.FinishCursorClick()
    local click = pendingClick
    if not click then return end
    local x, y = GetCursorPosition()
    if IsModifierKeyDown() or math.abs(x - click.x) > 4 or math.abs(y - click.y) > 4 then
        pendingClick = nil
        return ReportClick("drag or modified click")
    end
    -- A changed position alone doesn't mean WoW put the cursor at the click.
    -- Check once after mouse-up unless the player has already moved on.
    local first = ApplyClick(click)
    if pendingClick ~= click then return end
    C_Timer.After(0, function()
        if pendingClick ~= click then return end
        local final = ApplyClick(click)
        if pendingClick ~= click then return end
        pendingClick = nil
        if inspectClick then
            ReportClick(("mouse-up %s, next frame %s, click %.1f, nearest boundary %.1f, unchanged %d, focus losses %d, hides %d"):format(
                first, final, click.requestedOffset, click.offset, click.unchanged, click.focusLosses, click.hides))
        end
    end)
end

editBox:HookScript("OnTextChanged", function()
    if not pendingClick then return end
    if not SameDraft(pendingClick) then return chatWise.CancelCursorClick("draft changed or restricted") end
    pendingClick.unchanged = pendingClick.unchanged + 1
end)
editBox:HookScript("OnArrowPressed", function() chatWise.CancelCursorClick("arrow key pressed") end)

function chatWise.RefreshCaret()
    if not editBox:HasFocus() or not editBox:IsVisible() then
        caret:Hide()
        return
    end
    local position = editBox:GetCursorPosition()
    if issecretvalue(position) or (position ~= 0 and position ~= cursorPosition) then
        caret:Hide()
        return
    end
    local left, right, top, bottom = editBox:GetTextInsets()
    local offset = position == 0 and 0 or cursorOffset
    local editorWidth = editBox:GetWidth()
    if issecretvalue(editorWidth) or not offset or offset < 0 or offset > editorWidth - left - right then
        caret:Hide()
        return
    end
    local _, fontHeight = editBox:GetFont()
    local width = PixelUtil.GetNearestPixelSize(1.5, editBox:GetEffectiveScale(), 2)
    caret:SetSize(width, cursorHeight or fontHeight or 12)
    caret:SetPoint("LEFT", editBox, "LEFT", left + offset, (bottom - top) / 2)
    elapsedSeconds = 0
    caret:SetAlpha(1)
    caret:Show()
end

editBox:HookScript("OnCursorChanged", function(self, x, _, _, height)
    local position = self:GetCursorPosition()
    if issecretvalue(position) or issecretvalue(x) or issecretvalue(height) then
        cursorPosition, cursorOffset, cursorHeight = nil, nil, nil
        caret:Hide()
        return
    end
    cursorPosition, cursorOffset, cursorHeight = position, x, height and height > 0 and height or nil
    chatWise.RefreshCaret()
end)
-- Let WoW move the insertion point, including across links and UTF-8 text.
local previousAltArrowKeyMode
editBox:HookScript("OnEditFocusGained", function(self)
    self:SetMouseClickEnabled(true)
    if previousAltArrowKeyMode == nil then previousAltArrowKeyMode = self:GetAltArrowKeyMode() end
    self:SetAltArrowKeyMode(false)
    self:SetBlinkSpeed(blinkSeconds)
end)
editBox:HookScript("OnEditFocusLost", function(self)
    caret:Hide()
    -- Focus can return within the same mouse gesture. ApplyClick checks it
    -- at release and again next frame without ever taking focus itself.
    if pendingClick then pendingClick.focusLosses = pendingClick.focusLosses + 1 end
    if previousAltArrowKeyMode ~= nil then
        self:SetAltArrowKeyMode(previousAltArrowKeyMode)
        previousAltArrowKeyMode = nil
    end
end)
editBox:HookScript("OnHide", function()
    if pendingClick then pendingClick.hides = pendingClick.hides + 1 end
    caret:Hide()
end)

-- Take one local reading after other addons have handled the keystroke.
-- Never record the draft, the recipient or the cursor position.
local reportNextDraft = false
function chatWise.InspectNextDraft()
    reportNextDraft = true
    print("ChatWise will check the next draft in the main chat window. Escape keeps your draft.")
end

local function ReportEditor()
    local left, right = editBox:GetTextInsets()
    local red, green, blue, alpha = editBox:GetTextColor()
    local _, fontHeight = editBox:GetFont()
    local width = editBox:GetWidth()
    if issecretvalue(width) then
        print("ChatWise cannot read the editor layout right now.")
        return
    end
    print(("ChatWise editor  visible %s  focused %s  opacity %.2f  text RGBA %.2f %.2f %.2f %.2f  typing width %.1f/%.1f  font %.1f  scale %.2f  caret %s"):format(
        tostring(editBox:IsVisible()), tostring(editBox:HasFocus()), editBox:GetEffectiveAlpha(), red, green, blue, alpha,
        width - left - right, width, fontHeight or 0, editBox:GetEffectiveScale(), caret:IsShown() and "reinforced" or "native"))
end
editBox:HookScript("OnTextChanged", function(self, userInput)
    if reportNextDraft and userInput and self:HasFocus() then
        reportNextDraft = false
        C_Timer.After(0, ReportEditor)
    end
end)
