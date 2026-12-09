local _, chatWise = ...
local druidFormTokens = {DANCE = true, LAYDOWN = true, SIT = true, SLEEP = true, STAND = true}
local categoryTokens = {
    Social = "APOLOGIZE BECKON BOW BYE CHEER COMMEND CONGRATULATE CUDDLE CURTSEY ENCOURAGE FLIRT GREET HELLO HIGHFIVE HOLDHAND HUG KISS LOVE PAT PEER PET SALUTE SHAKE SOOTHE THANK TRUCE WAVE WELCOME WINK YW",
    Reactions = "AGREE AMAZE ANGRY APPLAUD AWE BASHFUL BLINK BLUSH BORED CACKLE CHUCKLE CLAP CONFUSED COWER CRINGE CRY CURIOUS DISAGREE DOUBT EMBARRASS FACEPALM FROWN GASP GIGGLE GLOWER GRIN GROAN GUFFAW HAPPY IMPRESSED JEALOUS LAUGH MOURN NERVOUS NO NOD OOPS PANIC PITY POUT PROUD PUZZLE REGRET ROLLEYES SAD SCARED SCOFF SCOWL SHIVER SHRUG SHY SIGH SMILE SMIRK SNICKER SOB SURPRISED SUSPICIOUS WHOA WINCE WOW YAWN",
}
local pageSize = 7

local function ReadEmotes()
    local categoryByToken, voiceTokens = {}, {}
    for category, tokens in pairs(categoryTokens) do
        for token in tokens:gmatch("%S+") do categoryByToken[token] = category end
    end
    for _, token in ipairs(TextEmoteSpeechList) do voiceTokens[token] = true end
    local entries, byToken = {}, {}
    -- Forever's indices have gaps, and a few tokens have aliases under multiple indices.
    for index = 1, MAXEMOTEINDEX do
        local prefix = "EMOTE" .. index
        local token = _G[prefix .. "_TOKEN"]
        local command = _G[prefix .. "_CMD1"]
        local factionEmote = token == "FORTHEALLIANCE" or token == "FORTHEHORDE"
        if token and token ~= "UNUSED" and command and command ~= "" and (not factionEmote or voiceTokens[token]) then
            local entry = byToken[token]
            if not entry then
                entry = {token = token, command = command, category = categoryByToken[token] or (voiceTokens[token] and "Voice" or "Actions"),
                    voice = voiceTokens[token], searchText = token:lower()}
                byToken[token] = entry
                entries[#entries + 1] = entry
            end
            local alias = 1
            while command do
                entry.searchText = entry.searchText .. " " .. command:lower()
                alias = alias + 1
                command = _G[prefix .. "_CMD" .. alias]
            end
        end
    end
    table.sort(entries, function(left, right) return left.command < right.command end)
    return entries
end

local function TextButton(parent, label, width, height, alignment)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", button, "LEFT", 5, 0)
    text:SetPoint("RIGHT", button, "RIGHT", -5, 0)
    text:SetJustifyH(alignment)
    text:SetWordWrap(false)
    button:SetFontString(text)
    button:SetText(label)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.09)
    return button
end

local function CreateEmoteMenu(launcher)
    local menu = CreateFrame("Frame", "ChatWiseEmoteMenu", launcher, "BackdropTemplate")
    menu:Hide()
    menu:SetSize(254, 212)
    menu:SetPoint("BOTTOMRIGHT", launcher, "TOPRIGHT", 0, 3)
    menu:SetClampedToScreen(true)
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    local white = "Interface\\Buttons\\WHITE8X8"
    menu:SetBackdrop({bgFile = white, edgeFile = white, edgeSize = 1})
    menu:SetBackdropColor(0.055, 0.05, 0.045, 0.97)
    menu:SetBackdropBorderColor(0.88, 0.82, 0.71, 0.45)

    local search = CreateFrame("EditBox", "ChatWiseEmoteSearch", menu, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -7)
    search:SetSize(209, 23)
    local close = TextButton(menu, "×", 23, 23, "CENTER")
    close:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -5, -7)
    close:SetScript("OnClick", function() menu:Hide() end)

    local entries = ReadEmotes()
    local rows, matches, categoryMarkers = {}, {}, {}
    local category, page = "All", 1
    local empty = menu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", menu, "TOPLEFT", 91, -40)
    empty:SetText("No matching emotes")
    local previous = TextButton(menu, "‹", 27, 20, "CENTER")
    previous:SetPoint("BOTTOMLEFT", menu, "BOTTOMLEFT", 86, 5)
    local nextPage = TextButton(menu, "›", 27, 20, "CENTER")
    nextPage:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -6, 5)
    local counter = menu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    counter:SetPoint("BOTTOM", menu, "BOTTOM", 40, 10)

    local function ShowPage(requestedPage)
        local pages = math.ceil(#matches / pageSize)
        page = math.max(1, math.min(requestedPage, pages))
        for index, row in ipairs(rows) do
            row.entry = matches[(page - 1) * pageSize + index]
            row:SetShown(row.entry ~= nil)
            if row.entry then row:SetText(row.entry.command) end
        end
        empty:SetShown(pages == 0)
        previous:SetShown(page > 1)
        nextPage:SetShown(page < pages)
        counter:SetShown(pages > 1)
        counter:SetText(page .. " / " .. pages)
    end

    local function Filter()
        local query = (search:GetText() or ""):lower():match("^%s*/?(.-)%s*$")
        matches = {}
        for _, entry in ipairs(entries) do
            local matchesCategory = category == "All" or entry.category == category
                or (category == "Voice" and entry.voice) or (category == "In Form" and druidFormTokens[entry.token])
            if matchesCategory and entry.searchText:find(query, 1, true) then
                matches[#matches + 1] = entry
            end
        end
        for name, marker in pairs(categoryMarkers) do marker:SetShown(name == category) end
        ShowPage(1)
    end

    local categories = {"All", "Social", "Reactions", "Actions", "Voice"}
    local _, playerClass = UnitClass("player")
    if playerClass == "DRUID" then categories[#categories + 1] = "In Form" end
    for index, name in ipairs(categories) do
        local button = TextButton(menu, name, 75, 21, "LEFT")
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", 7, -36 - (index - 1) * 21)
        local marker = button:CreateTexture(nil, "ARTWORK")
        marker:SetPoint("LEFT")
        marker:SetSize(2, 13)
        marker:SetColorTexture(0.94, 0.77, 0.43, 0.86)
        categoryMarkers[name] = marker
        button:SetScript("OnClick", function() category = name; Filter() end)
    end
    for index = 1, pageSize do
        local row = TextButton(menu, "", 162, 21, "LEFT")
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 86, -36 - (index - 1) * 21)
        row:SetScript("OnClick", function(self)
            C_ChatInfo.PerformEmote(self.entry.token)
            menu:Hide()
        end)
        rows[index] = row
    end
    previous:SetScript("OnClick", function() ShowPage(page - 1) end)
    nextPage:SetScript("OnClick", function() ShowPage(page + 1) end)
    menu:SetScript("OnMouseWheel", function(_, delta) ShowPage(page - delta) end)
    search:HookScript("OnTextChanged", Filter)
    search:HookScript("OnEscapePressed", function() menu:Hide() end)
    table.insert(UISpecialFrames, menu:GetName())
    menu:SetScript("OnShow", function()
        category = "All"
        search:SetText("")
        Filter()
        search:SetFocus()
        menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnEvent", function()
        if not menu:IsMouseOver() and not launcher:IsMouseOver() then menu:Hide() end
    end)
    menu:SetScript("OnHide", function()
        menu:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        search:ClearFocus()
    end)
    launcher:HookScript("OnHide", function() menu:Hide() end)
    return menu
end

local emoteMenu
function chatWise.ToggleEmoteMenu(launcher)
    emoteMenu = emoteMenu or CreateEmoteMenu(launcher)
    emoteMenu:SetShown(not emoteMenu:IsShown())
end
