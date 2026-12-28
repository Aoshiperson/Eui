MoosePortal = MoosePortal or {}
local MP = MoosePortal
local L = MP.L

local selectedKeywordId = nil
local viewingAutoAccept = false
local activeDetailTab = 1 -- 1 = Rules & Settings, 2 = Filtering
local currentEntryType = MP.ENTRY_TYPES.PLAYER
local uiFrame = nil
local keywordButtons = {}
local filterRows = {}
local sliderCounter = 0

-- 全局字体文件路径（可直接替换为自定义字体，如 "Fonts\\ZYHei.ttf"）
local FONT_PATH = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local function createCheckbox(parent, labelText, x, y, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetWidth(22)
    cb:SetHeight(22)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local text = cb:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT_PATH, 11, "")          -- 复选框右侧文字字体（大小、描边）
    text:SetTextColor(1, 1, 1)               -- 复选框文字颜色（白色）
    text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    text:SetText(labelText)
    cb.label = text
    cb:SetScript("OnClick", function(self)
        local btn = self or this
        if onClick then
            onClick(btn:GetChecked() and true or false)
        end
    end)
    return cb
end

local function createLabel(parent, text, x, y, fontSize, r, g, b, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT_PATH, fontSize or 11, flags or "") -- 通用标签字体（默认小号 11）
    fs:SetTextColor(r or 1, g or 0.82, b or 0)         -- 通用标签颜色（默认金色）
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function createEditBox(parent, width, height, x, y, onSave, smallFont)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetWidth(width)
    eb:SetHeight(height or 20)
    eb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    eb:SetAutoFocus(false)
    if smallFont then
        eb:SetFont(FONT_PATH, 11, "")        -- 小号输入框字体（自动回复 / AFK / DND 回复内容框）
    else
        eb:SetFont(FONT_PATH, 12, "")        -- 默认输入框字体（关键词、冷却、过滤名单等）
    end
    eb:SetScript("OnEscapePressed", function(self)
        (self or this):ClearFocus()
    end)
    if onSave then
        eb:SetScript("OnEnterPressed", function(self)
            local box = self or this
            onSave(box:GetText() or "", box)
            box:ClearFocus()
        end)
        eb:SetScript("OnEditFocusLost", function(self)
            local box = self or this
            onSave(box:GetText() or "", box)
        end)
    end
    return eb
end

local function createButton(parent, text, width, height, x, y, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetWidth(width)
    btn:SetHeight(height or 22)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn:SetText(text)
    local btnFS = btn.GetFontString and btn:GetFontString()
    if btnFS then
        btnFS:SetFont(FONT_PATH, 11, "")     -- 按钮文字字体
    end
    btn:SetScript("OnClick", function(self)
        if onClick then onClick(self or this) end
    end)
    return btn
end

local function createSlider(parent, minVal, maxVal, step, width, x, y, onChange)
    sliderCounter = sliderCounter + 1
    local name = "MoosePortalSlider" .. sliderCounter
    local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    s:SetWidth(width)
    s:SetHeight(16)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    s:SetMinMaxValues(minVal, maxVal)
    s:SetValueStep(step)
    local lowFS = getglobal(name .. "Low")
    local highFS = getglobal(name .. "High")
    local valFS = getglobal(name .. "Text")
    if lowFS then
        lowFS:SetFont(FONT_PATH, 10, "")     -- 滑块最小值数字字体
        lowFS:SetText(tostring(minVal))
    end
    if highFS then
        highFS:SetFont(FONT_PATH, 10, "")    -- 滑块最大值数字字体
        highFS:SetText(tostring(maxVal))
    end
    if valFS then
        valFS:SetFont(FONT_PATH, 11, "")     -- 滑块当前值数字字体
        valFS:SetText("")
    end
    s.valueText = valFS
    s:SetScript("OnValueChanged", function(self)
        local sl = self or this
        if sl._ignoreChange then return end
        local val = math.floor((sl:GetValue() or minVal) + 0.5)
        if sl.valueText then
            sl.valueText:SetText(tostring(val))
        end
        if onChange then
            onChange(val)
        end
    end)
    return s
end

function MP:CreateUI()
    if uiFrame then return uiFrame end

    local f = CreateFrame("Frame", "MoosePortalConfigFrame", UIParent)
    f:SetWidth(660)
    f:SetHeight(560)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) (self or this):StartMoving() end)
    f:SetScript("OnDragStop", function(self) (self or this):StopMovingOrSizing() end)
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    f:Hide()
    table.insert(UISpecialFrames, "MoosePortalConfigFrame")

    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT_PATH, 13, "")         -- 主窗口顶部标题字体
    title:SetTextColor(1, 0.82, 0)           -- 主窗口标题颜色（金色）
    title:SetPoint("TOP", f, "TOP", 0, -16)
    title:SetText(L["ADDON_TITLE"])

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)

    -- Left Panel: Scrollable Keywords List
    local leftBox = CreateFrame("Frame", nil, f)
    leftBox:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -40)
    leftBox:SetWidth(195)
    leftBox:SetHeight(500)
    leftBox:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    leftBox:SetBackdropColor(0.05, 0.05, 0.05, 0.7)
    leftBox:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
    f.leftBox = leftBox

    createLabel(leftBox, L["KEYWORDS_LIST"], 10, -10, 12)       -- 左侧“关键词列表”标题字体
    f.ebNewKeyword = createEditBox(leftBox, 118, 20, 12, -32)
    local function doAddKeyword()
        local newId = MP:AddKeyword(f.ebNewKeyword:GetText())
        f.ebNewKeyword:SetText("")
        f.ebNewKeyword:ClearFocus()
        if newId then
            selectedKeywordId = newId
            viewingAutoAccept = false
        end
        MP:RefreshUI()
    end
    createButton(leftBox, L["ADD_KEYWORD"], 48, 20, 136, -32, doAddKeyword)
    f.ebNewKeyword:SetScript("OnEnterPressed", doAddKeyword)

    local kwScroll = CreateFrame("ScrollFrame", "MoosePortalKeywordScrollFrame", leftBox, "UIPanelScrollFrameTemplate")
    kwScroll:SetPoint("TOPLEFT", leftBox, "TOPLEFT", 8, -58)
    kwScroll:SetPoint("BOTTOMRIGHT", leftBox, "BOTTOMRIGHT", -28, 36)
    local kwChild = CreateFrame("Frame", nil, kwScroll)
    kwChild:SetWidth(155)
    kwChild:SetHeight(1)
    kwScroll:SetScrollChild(kwChild)
    f.kwScroll = kwScroll
    f.kwChild = kwChild

    f.btnAutoAccept = createButton(leftBox, L["AUTO_ACCEPT_TAB"], 179, 24, 8, -468, function()
        viewingAutoAccept = not viewingAutoAccept
        MP:RefreshUI()
    end)

    -- Right Panel: Keyword Detail + 2 Tabs
    local rightBox = CreateFrame("Frame", nil, f)
    rightBox:SetPoint("TOPLEFT", leftBox, "TOPRIGHT", 8, 0)
    rightBox:SetWidth(421)
    rightBox:SetHeight(500)
    rightBox:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    rightBox:SetBackdropColor(0.05, 0.05, 0.05, 0.7)
    rightBox:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
    f.rightBox = rightBox

    f.emptyHint = rightBox:CreateFontString(nil, "OVERLAY")
    f.emptyHint:SetFont(FONT_PATH, 12, "")   -- 右侧未选中关键词时的空状态提示字体
    f.emptyHint:SetTextColor(0.5, 0.5, 0.5)  -- 空状态提示颜色（灰色）
    f.emptyHint:SetPoint("CENTER", rightBox, "CENTER", 0, 0)
    f.emptyHint:SetText(L["NO_KEYWORD_SELECTED"])

    local detail = CreateFrame("Frame", nil, rightBox)
    detail:SetAllPoints(rightBox)
    f.detail = detail

    -- Header inside Detail: Keyword text edit + Delete + 2 Tabs
    createLabel(detail, L["KW_TEXT"], 12, -14, 11)             -- 右侧顶部“关键词:”标签字体
    f.ebKwText = createEditBox(detail, 175, 20, 72, -10, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            local prev = MP.db.keywords[selectedKeywordId].name
            MP:UpdateKeywordText(selectedKeywordId, text)
            if MP.db.keywords[selectedKeywordId].name ~= prev then
                MP:RefreshUI()
            end
        end
    end)

    createButton(detail, L["DELETE_KEYWORD"], 115, 20, 294, -10, function()
        if selectedKeywordId then
            MP:DeleteKeyword(selectedKeywordId)
            selectedKeywordId = nil
            MP:RefreshUI()
        end
    end)

    f.tabBtn1 = createButton(detail, L["TAB_GENERAL"], 192, 22, 12, -38, function()
        activeDetailTab = 1
        MP:RefreshUI()
    end)
    f.tabBtn2 = createButton(detail, L["TAB_FILTER"], 192, 22, 214, -38, function()
        activeDetailTab = 2
        MP:RefreshUI()
    end)

    -- Tab 1: Rules, Channels, Group & Status Protection
    local tab1 = CreateFrame("Frame", nil, detail)
    tab1:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -64)
    tab1:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 0)
    f.tab1 = tab1

    f.cbKwActive = createCheckbox(tab1, L["KW_ACTIVE"], 12, -4, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].active = c
            MP:RegisterAllChannels()
            MP:RefreshUI()
        end
    end)
    f.cbCase = createCheckbox(tab1, L["CASE_SENSITIVE"], 200, -4, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].caseSensitive = c
            MP:UpdateKeywordCase(selectedKeywordId)
        end
    end)
    f.cbFullMatch = createCheckbox(tab1, L["FULL_MATCH"], 12, -28, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].fullMatch = c
            MP:RefreshUI()
        end
    end)
    f.cbPlainMatch = createCheckbox(tab1, L["PLAIN_MATCH"], 200, -28, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].plainMatch = c
        end
    end)

    createLabel(tab1, L["MAX_GROUP_SIZE"], 14, -64)
    f.sliderMaxSize = createSlider(tab1, 2, 40, 1, 230, 145, -62, function(val)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].maxGroupSize = val
        end
    end)

    createLabel(tab1, L["CHANNELS"], 14, -104, 11)             -- “监听频道”小标题字体
    f.channelCheckboxes = {}
    local chCols = { 12, 135, 258 }
    for idx, ch in ipairs(MP.SUPPORTED_CHANNELS) do
        local chName = ch
        local col = ((idx - 1) % 3) + 1
        local row = math.floor((idx - 1) / 3)
        local cx = chCols[col]
        local cy = -122 - row * 22
        f.channelCheckboxes[chName] = createCheckbox(tab1, L[chName], cx, cy, function(c)
            if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
                MP.db.keywords[selectedKeywordId].channels[chName] = c
                MP:RegisterAllChannels()
            end
        end)
    end

    -- Friends-only option placed beside Public Channels on row 3
    f.cbFriendsOnly = createCheckbox(tab1, L["FRIENDS_ONLY"], 135, -166, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].friendsOnly = c
        end
    end)

    -- Group & Status Protection inside Tab 1
    f.cbAutoConvert = createCheckbox(tab1, L["AUTO_CONVERT"], 12, -192, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].convertGroupToRaid = checked
        end
    end)
    createLabel(tab1, L["INVITE_THROTTLE"], 202, -197)
    f.ebThrottle = createEditBox(tab1, 50, 20, 310, -193, function(text)
        local val = tonumber(text)
        if val and val >= 0 and selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].inviteThrottleTime = val
        end
    end)

    -- Trigger Actions
    createLabel(tab1, L["ACTIONS_TITLE"], 14, -220, 11)        -- “触发动作”小标题字体
    f.cbDoInvite = createCheckbox(tab1, L["ACTION_INVITE"], 12, -236, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doInvite = c
        end
    end)
    f.cbDoGuildInvite = createCheckbox(tab1, L["ACTION_GUILD_INVITE"], 135, -236, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doGuildInvite = c
        end
    end)
    f.cbDoPlaySound = createCheckbox(tab1, L["ACTION_PLAY_SOUND"], 265, -236, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPlaySound = c
        end
    end)

    f.cbDoPromoteAssist = createCheckbox(tab1, L["ACTION_PROMOTE_ASSIST"], 12, -258, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPromoteAssist = c
        end
    end)
    f.cbDoPromoteLeader = createCheckbox(tab1, L["ACTION_PROMOTE_LEADER"], 135, -258, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPromoteLeader = c
        end
    end)
    f.cbDoReply = createCheckbox(tab1, L["ACTION_REPLY"], 265, -258, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doReply = c
            MP:RefreshUI()
        end
    end)

    createLabel(tab1, L["REPLY_MSG"], 14, -287)
    f.ebReplyMsg = createEditBox(tab1, 315, 20, 80, -283, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].replyMessage = text
        end
    end, true)

    -- AFK / DND Protection
    f.cbAFK = createCheckbox(tab1, L["AFK_PROTECTION"], 12, -312, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.blockInvites = checked
        end
    end)
    f.cbAFKReply = createCheckbox(tab1, L["SEND_REPLY"], 200, -312, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.sendMessage = checked
        end
    end)
    f.ebAFKMsg = createEditBox(tab1, 375, 20, 20, -336, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.returnMessage = text
        end
    end, true)

    f.cbDND = createCheckbox(tab1, L["DND_PROTECTION"], 12, -364, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.blockInvites = checked
        end
    end)
    f.cbDNDReply = createCheckbox(tab1, L["SEND_REPLY"], 200, -364, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.sendMessage = checked
        end
    end)
    f.ebDNDMsg = createEditBox(tab1, 375, 20, 20, -388, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.returnMessage = text
        end
    end, true)

    -- Tab 2: Filtering & Block Message
    local tab2 = CreateFrame("Frame", nil, detail)
    tab2:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -64)
    tab2:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 0)
    f.tab2 = tab2

    createLabel(tab2, L["FILTER_MODE"], 14, -10)
    f.btnFilterMode = createButton(tab2, "", 190, 20, 100, -6, function()
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            local kw = MP.db.keywords[selectedKeywordId]
            kw.listType = (kw.listType == MP.LIST_TYPES.BLOCK) and MP.LIST_TYPES.ALLOW or MP.LIST_TYPES.BLOCK
            MP:RefreshUI()
        end
    end)
    createButton(tab2, L["CLEAN_CACHE"], 100, 20, 304, -6, function()
        MP:CleanUpCache()
    end)

    f.cbShowBlock = createCheckbox(tab2, L["SHOW_BLOCK_MSG"], 12, -34, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].showInviteBlockMessage = c
            MP:RefreshUI()
        end
    end)
    createLabel(tab2, L["CUSTOM_BLOCK_MSG"], 14, -64)
    f.ebBlockMsg = createEditBox(tab2, 280, 20, 120, -60, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].customBlockMessage = text
        end
    end)

    f.btnEntryType = createButton(tab2, L["TYPE_PLAYER"], 76, 20, 14, -90, function()
        if currentEntryType == MP.ENTRY_TYPES.PLAYER then
            currentEntryType = MP.ENTRY_TYPES.GUILD
        elseif currentEntryType == MP.ENTRY_TYPES.GUILD then
            currentEntryType = MP.ENTRY_TYPES.REALM
        else
            currentEntryType = MP.ENTRY_TYPES.PLAYER
        end
        MP:RefreshUI()
    end)

    f.ebFilterEntry = createEditBox(tab2, 236, 20, 98, -90)
    local function doAddFilter()
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            local val = string.gsub(f.ebFilterEntry:GetText() or "", "^%s*(.-)%s*$", "%1")
            if val ~= "" then
                MP.db.keywords[selectedKeywordId].list[val] = currentEntryType
                f.ebFilterEntry:SetText("")
                f.ebFilterEntry:ClearFocus()
                MP:RefreshUI()
            end
        end
    end
    createButton(tab2, L["ADD_FILTER"], 60, 20, 344, -90, doAddFilter)
    f.ebFilterEntry:SetScript("OnEnterPressed", doAddFilter)

    local filterScroll = CreateFrame("ScrollFrame", "MoosePortalFilterScrollFrame", tab2, "UIPanelScrollFrameTemplate")
    filterScroll:SetPoint("TOPLEFT", tab2, "TOPLEFT", 12, -118)
    filterScroll:SetPoint("BOTTOMRIGHT", tab2, "BOTTOMRIGHT", -32, 10)
    local filterChild = CreateFrame("Frame", nil, filterScroll)
    filterChild:SetWidth(370)
    filterChild:SetHeight(1)
    filterScroll:SetScrollChild(filterChild)
    f.filterScroll = filterScroll
    f.filterChild = filterChild

    -- Right Panel: Global Auto-Accept Settings
    local autoPanel = CreateFrame("Frame", nil, rightBox)
    autoPanel:SetAllPoints(rightBox)
    autoPanel:Hide()
    f.autoPanel = autoPanel

    createLabel(autoPanel, L["AUTO_ACCEPT_TITLE"], 14, -14, 13) -- 自动接受面板标题字体

    f.cbAutoInvite = createCheckbox(autoPanel, L["AUTO_ACCEPT_INVITE"], 14, -44, function(c)
        MP.db.autoAccept.invite = c
        MP:RefreshUI()
    end)
    f.cbAutoInviteFriends = createCheckbox(autoPanel, L["AUTO_ACCEPT_INVITE_FRIENDS"], 36, -70, function(c)
        MP.db.autoAccept.inviteFriendsOnly = c
    end)
    f.cbAutoInviteGuild = createCheckbox(autoPanel, L["AUTO_ACCEPT_INVITE_GUILD"], 160, -70, function(c)
        MP.db.autoAccept.inviteGuildOnly = c
    end)

    f.cbAutoSummon = createCheckbox(autoPanel, L["AUTO_ACCEPT_SUMMON"], 14, -110, function(c)
        MP.db.autoAccept.summon = c
        MP:RefreshUI()
    end)
    f.cbAutoSummonOOC = createCheckbox(autoPanel, L["AUTO_ACCEPT_SUMMON_OOC"], 36, -136, function(c)
        MP.db.autoAccept.summonOutOfCombat = c
    end)

    f.cbAutoRes = createCheckbox(autoPanel, L["AUTO_ACCEPT_RES"], 14, -176, function(c)
        MP.db.autoAccept.resurrect = c
        MP:RefreshUI()
    end)
    f.cbAutoResOOC = createCheckbox(autoPanel, L["AUTO_ACCEPT_RES_OOC"], 36, -202, function(c)
        MP.db.autoAccept.resurrectOutOfCombat = c
    end)

    local tip = autoPanel:CreateFontString(nil, "OVERLAY")
    tip:SetFont(FONT_PATH, 10, "")           -- 自动接受面板底部说明文字字体
    tip:SetTextColor(0.55, 0.55, 0.55)       -- 说明文字颜色（浅灰）
    tip:SetPoint("TOPLEFT", autoPanel, "TOPLEFT", 16, -250)
    tip:SetWidth(388)
    tip:SetJustifyH("LEFT")
    tip:SetText(L["AUTO_ACCEPT_TIP"])

    uiFrame = f
    return f
end

function MP:RefreshUI()
    if not uiFrame or not uiFrame:IsShown() then return end
    local f = uiFrame

    -- Render Scrollable Keyword List
    for _, btn in ipairs(keywordButtons) do
        btn:Hide()
    end

    local sortedIds = {}
    for id in pairs(self.db.keywords) do
        table.insert(sortedIds, id)
    end
    table.sort(sortedIds)

    if selectedKeywordId and not self.db.keywords[selectedKeywordId] then
        selectedKeywordId = nil
    end
    if not selectedKeywordId and #sortedIds > 0 then
        selectedKeywordId = sortedIds[1]
    end

    for i, id in ipairs(sortedIds) do
        local btn = keywordButtons[i]
        if not btn then
            btn = CreateFrame("Button", nil, f.kwChild, "UIPanelButtonTemplate")
            btn:SetWidth(150)
            btn:SetHeight(22)
            btn:SetPoint("TOPLEFT", f.kwChild, "TOPLEFT", 2, -(i - 1) * 24)
            local btnFS = btn.GetFontString and btn:GetFontString()
            if btnFS then
                btnFS:SetFont(FONT_PATH, 11, "") -- 左侧关键词列表按钮文字字体
            end
            keywordButtons[i] = btn
        end
        local data = self.db.keywords[id]
        local statusTag = data.active and "|cff00ff00*|r " or "|cff888888x|r "
        btn:SetText(statusTag .. data.name)
        if not viewingAutoAccept and id == selectedKeywordId then
            btn:LockHighlight()
        else
            btn:UnlockHighlight()
        end
        local kwId = id
        btn:SetScript("OnClick", function()
            viewingAutoAccept = false
            selectedKeywordId = kwId
            MP:RefreshUI()
        end)
        btn:Show()
    end
    f.kwChild:SetHeight(math.max(1, #sortedIds * 24))

    -- Render Right Panel (Auto-Accept or Keyword Detail)
    if viewingAutoAccept then
        f.btnAutoAccept:LockHighlight()
        f.emptyHint:Hide()
        f.detail:Hide()
        f.autoPanel:Show()

        local aa = self.db.autoAccept or {}
        f.cbAutoInvite:SetChecked(aa.invite and true or false)
        f.cbAutoInviteFriends:SetChecked(aa.inviteFriendsOnly and true or false)
        f.cbAutoInviteGuild:SetChecked(aa.inviteGuildOnly and true or false)
        if aa.invite then
            f.cbAutoInviteFriends:Enable()
            f.cbAutoInviteGuild:Enable()
        else
            f.cbAutoInviteFriends:Disable()
            f.cbAutoInviteGuild:Disable()
        end

        f.cbAutoSummon:SetChecked(aa.summon and true or false)
        f.cbAutoSummonOOC:SetChecked(aa.summonOutOfCombat and true or false)
        if aa.summon then
            f.cbAutoSummonOOC:Enable()
        else
            f.cbAutoSummonOOC:Disable()
        end

        f.cbAutoRes:SetChecked(aa.resurrect and true or false)
        f.cbAutoResOOC:SetChecked(aa.resurrectOutOfCombat and true or false)
        if aa.resurrect then
            f.cbAutoResOOC:Enable()
        else
            f.cbAutoResOOC:Disable()
        end
        return
    end

    f.btnAutoAccept:UnlockHighlight()
    f.autoPanel:Hide()

    local kw = selectedKeywordId and self.db.keywords[selectedKeywordId]
    if not kw then
        f.emptyHint:Show()
        f.detail:Hide()
        return
    end

    f.emptyHint:Hide()
    f.detail:Show()
    f.ebKwText:SetText(kw.name or "")

    f.tabBtn1:UnlockHighlight()
    f.tabBtn2:UnlockHighlight()
    f.tab1:Hide()
    f.tab2:Hide()

    if activeDetailTab == 1 then
        f.tabBtn1:LockHighlight()
        f.tab1:Show()
    else
        f.tabBtn2:LockHighlight()
        f.tab2:Show()
    end

    -- Tab 1 data (Rules, Channels, Group & Protection)
    f.cbKwActive:SetChecked(kw.active)
    f.cbCase:SetChecked(kw.caseSensitive)
    f.cbFullMatch:SetChecked(kw.fullMatch)
    f.cbPlainMatch:SetChecked(kw.plainMatch)
    if kw.fullMatch then
        f.cbPlainMatch:Disable()
    else
        f.cbPlainMatch:Enable()
    end

    local maxSize = kw.maxGroupSize or 40
    f.sliderMaxSize._ignoreChange = true
    f.sliderMaxSize:SetValue(maxSize)
    if f.sliderMaxSize.valueText then
        f.sliderMaxSize.valueText:SetText(tostring(maxSize))
    end
    f.sliderMaxSize._ignoreChange = false

    for ch, cb in pairs(f.channelCheckboxes) do
        cb:SetChecked(kw.channels and kw.channels[ch] and true or false)
    end
    f.cbFriendsOnly:SetChecked(kw.friendsOnly and true or false)

    f.cbAutoConvert:SetChecked(kw.convertGroupToRaid)
    f.ebThrottle:SetText(tostring(kw.inviteThrottleTime or 10))

    f.cbDoInvite:SetChecked(kw.doInvite and true or false)
    f.cbDoGuildInvite:SetChecked(kw.doGuildInvite and true or false)
    f.cbDoPromoteAssist:SetChecked(kw.doPromoteAssist and true or false)
    f.cbDoPromoteLeader:SetChecked(kw.doPromoteLeader and true or false)
    f.cbDoPlaySound:SetChecked(kw.doPlaySound and true or false)
    f.cbDoReply:SetChecked(kw.doReply and true or false)
    f.ebReplyMsg:SetText(kw.replyMessage or "")
    if kw.doReply then
        f.ebReplyMsg:EnableMouse(true)
        f.ebReplyMsg:SetTextColor(1, 1, 1)
    else
        f.ebReplyMsg:EnableMouse(false)
        f.ebReplyMsg:SetTextColor(0.5, 0.5, 0.5)
    end
    f.cbAFK:SetChecked(kw.statusProtection.AFK.blockInvites)
    f.cbAFKReply:SetChecked(kw.statusProtection.AFK.sendMessage)
    f.ebAFKMsg:SetText(kw.statusProtection.AFK.returnMessage or "")
    f.cbDND:SetChecked(kw.statusProtection.DND.blockInvites)
    f.cbDNDReply:SetChecked(kw.statusProtection.DND.sendMessage)
    f.ebDNDMsg:SetText(kw.statusProtection.DND.returnMessage or "")

    -- Tab 2 data (Filtering)
    f.btnFilterMode:SetText(kw.listType == MP.LIST_TYPES.ALLOW and L["MODE_ALLOW"] or L["MODE_BLOCK"])
    if currentEntryType == MP.ENTRY_TYPES.GUILD then
        f.btnEntryType:SetText(L["TYPE_GUILD"])
    elseif currentEntryType == MP.ENTRY_TYPES.REALM then
        f.btnEntryType:SetText(L["TYPE_REALM"])
    else
        f.btnEntryType:SetText(L["TYPE_PLAYER"])
    end

    f.cbShowBlock:SetChecked(kw.showInviteBlockMessage)
    f.ebBlockMsg:SetText(kw.customBlockMessage or "")
    if kw.showInviteBlockMessage then
        f.ebBlockMsg:EnableMouse(true)
        f.ebBlockMsg:SetTextColor(1, 1, 1)
    else
        f.ebBlockMsg:EnableMouse(false)
        f.ebBlockMsg:SetTextColor(0.5, 0.5, 0.5)
    end

    -- Scrollable Filter Entries
    for _, row in ipairs(filterRows) do
        row:Hide()
    end
    local sortedEntries = {}
    if type(kw.list) == "table" then
        for entryName in pairs(kw.list) do
            table.insert(sortedEntries, entryName)
        end
        table.sort(sortedEntries)
    end

    for i, entryName in ipairs(sortedEntries) do
        local entryType = kw.list[entryName]
        local row = filterRows[i]
        if not row then
            row = CreateFrame("Frame", nil, f.filterChild)
            row:SetWidth(365)
            row:SetHeight(20)
            row:SetPoint("TOPLEFT", f.filterChild, "TOPLEFT", 2, -(i - 1) * 22)
            row.text = row:CreateFontString(nil, "OVERLAY")
            row.text:SetFont(FONT_PATH, 11, "") -- 黑白名单列表条目文字字体
            row.text:SetTextColor(1, 1, 1)      -- 名单条目文字颜色（白色）
            row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.delBtn:SetWidth(22)
            row.delBtn:SetHeight(18)
            row.delBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            row.delBtn:SetText("X")
            local delFS = row.delBtn.GetFontString and row.delBtn:GetFontString()
            if delFS then
                delFS:SetFont(FONT_PATH, 10, "") -- 名单条目右侧删除按钮 "X" 字体
            end
            filterRows[i] = row
        end
        local typeLabel = L["TYPE_PLAYER"]
        if entryType == MP.ENTRY_TYPES.GUILD then
            typeLabel = L["TYPE_GUILD"]
        elseif entryType == MP.ENTRY_TYPES.REALM then
            typeLabel = L["TYPE_REALM"]
        end
        row.text:SetText("[" .. typeLabel .. "] " .. entryName)
        local targetEntry = entryName
        row.delBtn:SetScript("OnClick", function()
            kw.list[targetEntry] = nil
            MP:RefreshUI()
        end)
        row:Show()
    end
    f.filterChild:SetHeight(math.max(1, #sortedEntries * 22))
end

function MP:ToggleUI()
    local f = self:CreateUI()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        self:RefreshUI()
    end
end

function MP:CreateMinimapButton()
    if self.minimapButton then return self.minimapButton end

    local btn = CreateFrame("Button", "MoosePortalMinimapButton", Minimap)
    btn:SetWidth(32)
    btn:SetHeight(32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    local angle = math.rad(210)
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * 80, math.sin(angle) * 80)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetWidth(20)
    bg:SetHeight(20)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\Spell_Nature_MoonGlow")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetWidth(20)
    icon:SetHeight(20)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 1)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetWidth(52)
    border:SetHeight(52)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:RegisterForClicks("LeftButtonUp")
    btn:SetScript("OnClick", function()
        MP:ToggleUI()
    end)
    btn:SetScript("OnEnter", function(self)
        local target = self or this
        GameTooltip:SetOwner(target, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cff209f9bMoosePortal|r")
        local activeCount, totalCount = MP:GetKeywordCounts()
        GameTooltip:AddLine(string.format(L["MINIMAP_STATUS"], activeCount, totalCount), 0.2, 1, 0.2)
        GameTooltip:AddLine(L["MINIMAP_TIP"], 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.minimapButton = btn
    return btn
end
