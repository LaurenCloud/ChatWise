local _, sleekChat = ...

function sleekChat.CreateMinimapButton(category)
    local button = CreateFrame("Button", "SleekChatMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\SleekChat\\Icon.tga")
    icon:SetSize(20, 20)
    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    button.icon = icon
    icon:SetPoint("CENTER", background, "CENTER", 0, 0)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)

    local angle = tonumber(SleekChatMinimapAngle) or 155
    local function IsOnMinimapRim()
        if button:GetParent() ~= Minimap then return false end
        if button:GetNumPoints() == 0 then return true end
        local point, relative, relativePoint = button:GetPoint(1)
        return point == "CENTER" and relative == Minimap and relativePoint == "CENTER"
    end
    local function PositionOnRim()
        if not IsOnMinimapRim() then return end
        local radians = math.rad(angle)
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(radians) * (Minimap:GetWidth() / 2 + 5), math.sin(radians) * (Minimap:GetHeight() / 2 + 5))
    end
    local function FollowCursor()
        local centerX, centerY = Minimap:GetCenter()
        if not centerX or not centerY then return end
        local cursorX, cursorY = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
        SleekChatMinimapAngle = angle
        PositionOnRim()
    end
    PositionOnRim()
    Minimap:HookScript("OnSizeChanged", PositionOnRim)
    local dragged = false
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnMouseDown", function() dragged = false end)
    button:SetScript("OnDragStart", function()
        if not IsOnMinimapRim() then return end
        dragged = true
        GameTooltip:Hide()
        FollowCursor()
        button:SetScript("OnUpdate", FollowCursor)
    end)
    button:SetScript("OnDragStop", function() button:SetScript("OnUpdate", nil) end)
    button:SetScript("OnHide", function() button:SetScript("OnUpdate", nil) end)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function()
        if not dragged then Settings.OpenToCategory(category:GetID()) end
    end)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:SetText("SleekChat")
        GameTooltip:AddLine("Click for settings. Drag to move.", 0.8, 0.85, 0.9)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
