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

-- 从 Config.lua 读取字体与主题配置（带默认值兜底，防止删减配置项报错）
local CFG = MP.Config or {}
local FCFG = CFG.font or {}
local FONT_PATH = FCFG.path or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local FONT_FLAGS = FCFG.flags or ""
local F_TITLE = FCFG.title or 13
local F_INPUT = FCFG.input or 12
local F_NORMAL = FCFG.normal or 11
local F_SLIDER = FCFG.sliderNo or 10
local WHITE = "Interface\\Buttons\\WHITE8x8"

local DEFAULT_THEME = {
    bgMain        = { 0.06, 0.07, 0.09, 0.95 },
    bgHeader      = { 0.09, 0.11, 0.14, 0.98 },
    bgPanel       = { 0.08, 0.09, 0.12, 0.85 },
    bgCard        = { 0.11, 0.13, 0.16, 0.72 },
    bgInput       = { 0.04, 0.05, 0.07, 0.92 },
    bgBtn         = { 0.14, 0.16, 0.21, 0.95 },
    bgBtnHover    = { 0.20, 0.23, 0.30, 0.98 },
    bgDanger      = { 0.30, 0.11, 0.11, 0.92 },
    bgDangerHover = { 0.48, 0.15, 0.15, 0.98 },
    bgRowAlt      = { 1.00, 1.00, 1.00, 0.03 },
    borderMain    = { 0.22, 0.25, 0.31, 1.00 },
    borderCard    = { 0.19, 0.22, 0.27, 0.85 },
    borderBtn     = { 0.26, 0.30, 0.37, 1.00 },
    borderDanger  = { 0.52, 0.20, 0.20, 1.00 },
    accent        = { 0.95, 0.74, 0.20, 1.00 },
    accentBg      = { 0.95, 0.74, 0.20, 0.14 },
    green         = { 0.24, 0.85, 0.45, 1.00 },
    gray          = { 0.45, 0.48, 0.54, 0.90 },
    textMain      = { 0.93, 0.94, 0.96, 1.00 },
    textDim       = { 0.52, 0.55, 0.60, 1.00 },
}
local C = {}
for k, v in pairs(DEFAULT_THEME) do
    C[k] = (CFG.theme and CFG.theme[k]) or v
end

local function applyFlatBackdrop(frame, bg, border, edgeSize)
    frame:SetBackdrop({
        bgFile = WHITE,
        edgeFile = WHITE,
        edgeSize = edgeSize or 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    if border then
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    else
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

local function createCard(parent, x, y, width, height)
    local card = CreateFrame("Frame", nil, parent)
    card:SetWidth(width)
    card:SetHeight(height)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    applyFlatBackdrop(card, C.bgCard, C.borderCard, 1)
    return card
end

local function createDivider(parent, x, y, width, alpha)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetVertexColor(1, 1, 1, alpha or 0.08)
    line:SetWidth(width)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    return line
end

local function createCheckbox(parent, labelText, x, y, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetWidth(20)
    cb:SetHeight(20)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local text = cb:CreateFontString(nil, "OVERLAY")
    text:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS)          -- 复选框右侧文字字体（大小、描边）
    text:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3]) -- 复选框文字颜色
    text:SetPoint("LEFT", cb, "RIGHT", 3, 0)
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
    fs:SetFont(FONT_PATH, fontSize or F_NORMAL, flags or FONT_FLAGS) -- 通用标签字体（默认小号 11）
    fs:SetTextColor(r or C.accent[1], g or C.accent[2], b or C.accent[3]) -- 通用标签颜色（默认暖金色）
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function createEditBox(parent, width, height, x, y, onSave, smallFont)
    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetWidth(width)
    eb:SetHeight(height or 20)
    eb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    eb:SetAutoFocus(false)
    eb:SetTextInsets(6, 6, 0, 0)
    applyFlatBackdrop(eb, C.bgInput, C.borderMain, 1)
    if smallFont then
        eb:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS)        -- 小号输入框字体（自动回复 / AFK / DND 回复内容框）
    else
        eb:SetFont(FONT_PATH, F_INPUT, FONT_FLAGS)        -- 默认输入框字体（关键词、冷却、过滤名单等）
    end
    eb:SetTextColor(1, 1, 1)
    eb:SetScript("OnEditFocusGained", function(self)
        (self or this):SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
    end)
    eb:SetScript("OnEscapePressed", function(self)
        (self or this):ClearFocus()
    end)
    eb:SetScript("OnEnterPressed", function(self)
        local box = self or this
        if onSave then
            onSave(box:GetText() or "", box)
        end
        box:ClearFocus()
    end)
    eb:SetScript("OnEditFocusLost", function(self)
        local box = self or this
        box:SetBackdropBorderColor(C.borderMain[1], C.borderMain[2], C.borderMain[3], 1)
        if onSave then
            onSave(box:GetText() or "", box)
        end
    end)
    return eb
end

local function createButton(parent, text, width, height, x, y, onClick, isDanger)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetWidth(width)
    btn:SetHeight(height or 22)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local bg = isDanger and C.bgDanger or C.bgBtn
    local bgH = isDanger and C.bgDangerHover or C.bgBtnHover
    local bd = isDanger and C.borderDanger or C.borderBtn
    applyFlatBackdrop(btn, bg, bd, 1)

    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS)            -- 按钮文字字体
    fs:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3]) -- 按钮文字颜色
    fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
    fs:SetText(text)
    btn.label = fs
    btn._bg = bg
    btn._bgHover = bgH
    btn._border = bd
    btn._selected = false

    btn.SetText = function(self, newText)
        self.label:SetText(newText)
    end
    btn.GetText = function(self)
        return self.label:GetText()
    end
    btn.SetSelected = function(self, selected)
        self._selected = selected and true or false
        if self._selected then
            self:SetBackdropColor(C.accentBg[1], C.accentBg[2], C.accentBg[3], C.accentBg[4])
            self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
            self.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        else
            self:SetBackdropColor(self._bg[1], self._bg[2], self._bg[3], self._bg[4])
            self:SetBackdropBorderColor(self._border[1], self._border[2], self._border[3], self._border[4])
            self.label:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3])
        end
    end
    btn:SetScript("OnEnter", function(self)
        local b = self or this
        if not b._selected then
            b:SetBackdropColor(b._bgHover[1], b._bgHover[2], b._bgHover[3], b._bgHover[4])
            b:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.55)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        local b = self or this
        b:SetSelected(b._selected)
    end)
    btn:SetScript("OnClick", function(self)
        if onClick then onClick(self or this) end
    end)
    return btn
end

local function createFlatTab(parent, text, width, height, x, y, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetWidth(width)
    btn:SetHeight(height)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    applyFlatBackdrop(btn, C.bgHeader, C.borderCard, 1)

    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS)            -- 标签页文字字体
    fs:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
    fs:SetPoint("CENTER", btn, "CENTER", 0, 1)
    fs:SetText(text)
    btn.label = fs

    local bar = btn:CreateTexture(nil, "OVERLAY")
    bar:SetTexture(WHITE)
    bar:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
    bar:SetHeight(2)
    bar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
    bar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    bar:Hide()
    btn.activeBar = bar
    btn._active = false

    btn.SetActive = function(self, active)
        self._active = active and true or false
        if self._active then
            self:SetBackdropColor(C.accentBg[1], C.accentBg[2], C.accentBg[3], 0.16)
            self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.55)
            self.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            self.activeBar:Show()
        else
            self:SetBackdropColor(C.bgHeader[1], C.bgHeader[2], C.bgHeader[3], 0.90)
            self:SetBackdropBorderColor(C.borderCard[1], C.borderCard[2], C.borderCard[3], 0.80)
            self.label:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
            self.activeBar:Hide()
        end
    end
    btn:SetScript("OnEnter", function(self)
        local b = self or this
        if not b._active then
            b:SetBackdropColor(C.bgBtnHover[1], C.bgBtnHover[2], C.bgBtnHover[3], 0.85)
            b.label:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3])
        end
    end)
    btn:SetScript("OnLeave", function(self)
        local b = self or this
        b:SetActive(b._active)
    end)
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
        lowFS:SetFont(FONT_PATH, F_SLIDER, FONT_FLAGS)     -- 滑块最小值数字字体
        lowFS:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
        lowFS:SetText(tostring(minVal))
    end
    if highFS then
        highFS:SetFont(FONT_PATH, F_SLIDER, FONT_FLAGS)    -- 滑块最大值数字字体
        highFS:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
        highFS:SetText(tostring(maxVal))
    end
    if valFS then
        valFS:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS)     -- 滑块当前值数字字体
        valFS:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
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

local function setCheckboxState(cb, enabled)
    if enabled then
        cb:Enable()
        cb:SetAlpha(1)
        cb.label:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3])
    else
        cb:Disable()
        cb:SetAlpha(0.55)
        cb.label:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
    end
end

function MP:CreateUI()
    if uiFrame then return uiFrame end

    -- 主窗口（扁平 1px 边框 + 深炭灰底色）
    local f = CreateFrame("Frame", "MoosePortalConfigFrame", UIParent)
    f:SetWidth(660)
    f:SetHeight(556)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) (self or this):StartMoving() end)
    f:SetScript("OnDragStop", function(self) (self or this):StopMovingOrSizing() end)
    f:SetFrameStrata("DIALOG")
    applyFlatBackdrop(f, C.bgMain, C.borderMain, 1)
    f:Hide()
    table.insert(UISpecialFrames, "MoosePortalConfigFrame")

    -- 顶部标题栏
    local header = CreateFrame("Frame", nil, f)
    header:SetHeight(34)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    applyFlatBackdrop(header, C.bgHeader, nil, 0)

    local accentTop = header:CreateTexture(nil, "OVERLAY")
    accentTop:SetTexture(WHITE)
    accentTop:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
    accentTop:SetHeight(2)
    accentTop:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
    accentTop:SetPoint("TOPRIGHT", header, "TOPRIGHT", 0, 0)

    createDivider(header, 0, -33, 658, 0.12)

    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT_PATH, F_TITLE, FONT_FLAGS)         -- 主窗口顶部标题字体
    title:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) -- 主窗口标题颜色（暖金色）
    title:SetPoint("LEFT", header, "LEFT", 14, -1)
    title:SetText(L["ADDON_TITLE"])

    local closeBtn = createButton(header, "×", 24, 22, 628, -6, function()
        f:Hide()
    end, true)
    closeBtn.label:SetFont(FONT_PATH, F_TITLE + 1, FONT_FLAGS) -- 右上角关闭按钮字体

    -- 左侧面板：关键词列表
    local leftBox = CreateFrame("Frame", nil, f)
    leftBox:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -44)
    leftBox:SetWidth(205)
    leftBox:SetHeight(500)
    applyFlatBackdrop(leftBox, C.bgPanel, C.borderCard, 1)
    f.leftBox = leftBox

    createLabel(leftBox, L["KEYWORDS_LIST"], 10, -10, 11) -- 左侧“关键词列表”标题字体
    f.ebNewKeyword = createEditBox(leftBox, 128, 22, 10, -30)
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
    createButton(leftBox, L["ADD_KEYWORD"], 52, 22, 143, -30, doAddKeyword)
    f.ebNewKeyword:SetScript("OnEnterPressed", doAddKeyword)

    createDivider(leftBox, 8, -59, 189, 0.08)

    local kwScroll = CreateFrame("ScrollFrame", "MoosePortalKeywordScrollFrame", leftBox, "UIPanelScrollFrameTemplate")
    kwScroll:SetPoint("TOPLEFT", leftBox, "TOPLEFT", 8, -66)
    kwScroll:SetPoint("BOTTOMRIGHT", leftBox, "BOTTOMRIGHT", -28, 42)
    local kwChild = CreateFrame("Frame", nil, kwScroll)
    kwChild:SetWidth(165)
    kwChild:SetHeight(1)
    kwScroll:SetScrollChild(kwChild)
    f.kwScroll = kwScroll
    f.kwChild = kwChild

    createDivider(leftBox, 8, -460, 189, 0.08)

    f.btnAutoAccept = createButton(leftBox, L["AUTO_ACCEPT_TAB"], 189, 26, 8, -466, function()
        viewingAutoAccept = not viewingAutoAccept
        MP:RefreshUI()
    end)

    -- 右侧面板：规则详情 / 自动接受
    local rightBox = CreateFrame("Frame", nil, f)
    rightBox:SetPoint("TOPLEFT", leftBox, "TOPRIGHT", 10, 0)
    rightBox:SetWidth(421)
    rightBox:SetHeight(500)
    applyFlatBackdrop(rightBox, C.bgPanel, C.borderCard, 1)
    f.rightBox = rightBox

    f.emptyHint = rightBox:CreateFontString(nil, "OVERLAY")
    f.emptyHint:SetFont(FONT_PATH, F_INPUT, FONT_FLAGS)   -- 右侧未选中关键词时的空状态提示字体
    f.emptyHint:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3]) -- 空状态提示颜色
    f.emptyHint:SetPoint("CENTER", rightBox, "CENTER", 0, 0)
    f.emptyHint:SetText(L["NO_KEYWORD_SELECTED"])

    local detail = CreateFrame("Frame", nil, rightBox)
    detail:SetAllPoints(rightBox)
    f.detail = detail

    -- 顶部：关键词编辑 + 删除 + 标签页
    createLabel(detail, L["KW_TEXT"], 12, -15, 11) -- 右侧顶部“关键词:”标签字体
    f.ebKwText = createEditBox(detail, 195, 22, 68, -10, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            local prev = MP.db.keywords[selectedKeywordId].name
            MP:UpdateKeywordText(selectedKeywordId, text)
            if MP.db.keywords[selectedKeywordId].name ~= prev then
                MP:RefreshUI()
            end
        end
    end)

    createButton(detail, L["DELETE_KEYWORD"], 110, 22, 301, -10, function()
        if selectedKeywordId then
            MP:DeleteKeyword(selectedKeywordId)
            selectedKeywordId = nil
            MP:RefreshUI()
        end
    end, true)

    f.tabBtn1 = createFlatTab(detail, L["TAB_GENERAL"], 198, 24, 10, -40, function()
        activeDetailTab = 1
        MP:RefreshUI()
    end)
    f.tabBtn2 = createFlatTab(detail, L["TAB_FILTER"], 198, 24, 213, -40, function()
        activeDetailTab = 2
        MP:RefreshUI()
    end)

    -- ========================================================================
    -- Tab 1: 分区卡片布局（匹配规则 / 监听频道 / 触发动作 / 状态保护）
    -- ========================================================================
    local tab1 = CreateFrame("Frame", nil, detail)
    tab1:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -70)
    tab1:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 0)
    f.tab1 = tab1

    -- 卡片 1：匹配规则
    local cardMatch = createCard(tab1, 10, -2, 401, 56)
    f.cbKwActive = createCheckbox(cardMatch, L["KW_ACTIVE"], 10, -6, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].active = c
            MP:RegisterAllChannels()
            MP:RefreshUI()
        end
    end)
    f.cbCase = createCheckbox(cardMatch, L["CASE_SENSITIVE"], 200, -6, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].caseSensitive = c
            MP:UpdateKeywordCase(selectedKeywordId)
        end
    end)
    f.cbFullMatch = createCheckbox(cardMatch, L["FULL_MATCH"], 10, -30, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].fullMatch = c
            MP:RefreshUI()
        end
    end)
    f.cbPlainMatch = createCheckbox(cardMatch, L["PLAIN_MATCH"], 200, -30, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].plainMatch = c
        end
    end)

    -- 卡片 2：监听频道与通用触发过滤（所有动作共用）
    local cardCh = createCard(tab1, 10, -65, 401, 96)
    createLabel(cardCh, L["CHANNELS"], 12, -8, 11) -- “监听频道”小标题字体
    f.channelCheckboxes = {}
    local chCols = { 10, 132, 254 }
    for idx, ch in ipairs(MP.SUPPORTED_CHANNELS) do
        local chName = ch
        local col = ((idx - 1) % 3) + 1
        local row = math.floor((idx - 1) / 3)
        local cx = chCols[col]
        local cy = -26 - row * 22
        f.channelCheckboxes[chName] = createCheckbox(cardCh, L[chName], cx, cy, function(c)
            if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
                MP.db.keywords[selectedKeywordId].channels[chName] = c
                MP:RegisterAllChannels()
            end
        end)
    end

    f.cbFriendsOnly = createCheckbox(cardCh, L["FRIENDS_ONLY"], 132, -70, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].friendsOnly = c
        end
    end)
    createLabel(cardCh, L["INVITE_THROTTLE"], 254, -74, 11, C.textMain[1], C.textMain[2], C.textMain[3]) -- “触发冷却(秒):”标签字体
    f.ebThrottle = createEditBox(cardCh, 44, 20, 344, -70, function(text)
        local val = tonumber(text)
        if val and val >= 0 and selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].inviteThrottleTime = val
        end
    end)

    -- 卡片 3：触发动作与附属参数
    local cardAct = createCard(tab1, 10, -168, 401, 132)
    createLabel(cardAct, L["ACTIONS_TITLE"], 12, -8, 11) -- “触发动作”小标题字体
    f.cbDoInvite = createCheckbox(cardAct, L["ACTION_INVITE"], 10, -26, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doInvite = c
            MP:RefreshUI()
        end
    end)
    f.cbDoGuildInvite = createCheckbox(cardAct, L["ACTION_GUILD_INVITE"], 132, -26, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doGuildInvite = c
        end
    end)
    f.cbDoPlaySound = createCheckbox(cardAct, L["ACTION_PLAY_SOUND"], 258, -26, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPlaySound = c
        end
    end)

    f.cbDoPromoteAssist = createCheckbox(cardAct, L["ACTION_PROMOTE_ASSIST"], 10, -48, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPromoteAssist = c
        end
    end)
    f.cbDoPromoteLeader = createCheckbox(cardAct, L["ACTION_PROMOTE_LEADER"], 132, -48, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doPromoteLeader = c
        end
    end)
    f.cbDoReply = createCheckbox(cardAct, L["ACTION_REPLY"], 258, -48, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].doReply = c
            MP:RefreshUI()
        end
    end)

    createDivider(cardAct, 10, -72, 381, 0.08)

    -- 邀请专属设置（取消勾选“组队邀请”时联动置灰）
    f.lblMaxSize = createLabel(cardAct, L["MAX_GROUP_SIZE"], 12, -83) -- “最大团队人数:”标签字体
    f.sliderMaxSize = createSlider(cardAct, 2, 40, 1, 132, 106, -82, function(val)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].maxGroupSize = val
        end
    end)
    f.cbAutoConvert = createCheckbox(cardAct, L["AUTO_CONVERT"], 250, -78, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].convertGroupToRaid = checked
        end
    end)

    -- 密语回复内容（取消勾选“密语回复”时联动置灰）
    f.lblReplyMsg = createLabel(cardAct, L["REPLY_MSG"], 12, -110) -- “回复内容:”标签字体
    f.ebReplyMsg = createEditBox(cardAct, 314, 20, 74, -106, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].replyMessage = text
        end
    end, true)

    -- 卡片 4：AFK / DND 状态保护（仅拦截组队邀请）
    local cardStatus = createCard(tab1, 10, -307, 401, 110)
    f.cbAFK = createCheckbox(cardStatus, L["AFK_PROTECTION"], 10, -8, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.blockInvites = checked
            MP:RefreshUI()
        end
    end)
    f.cbAFKReply = createCheckbox(cardStatus, L["SEND_REPLY"], 200, -8, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.sendMessage = checked
            MP:RefreshUI()
        end
    end)
    f.ebAFKMsg = createEditBox(cardStatus, 376, 20, 12, -31, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.AFK.returnMessage = text
        end
    end, true)

    f.cbDND = createCheckbox(cardStatus, L["DND_PROTECTION"], 10, -59, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.blockInvites = checked
            MP:RefreshUI()
        end
    end)
    f.cbDNDReply = createCheckbox(cardStatus, L["SEND_REPLY"], 200, -59, function(checked)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.sendMessage = checked
            MP:RefreshUI()
        end
    end)
    f.ebDNDMsg = createEditBox(cardStatus, 376, 20, 12, -82, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].statusProtection.DND.returnMessage = text
        end
    end, true)

    -- ========================================================================
    -- Tab 2: 名单过滤与拦截提示
    -- ========================================================================
    local tab2 = CreateFrame("Frame", nil, detail)
    tab2:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -70)
    tab2:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", 0, 0)
    f.tab2 = tab2

    local cardFilterTop = createCard(tab2, 10, -2, 401, 86)
    createLabel(cardFilterTop, L["FILTER_MODE"], 12, -13) -- “过滤模式:”标签字体
    f.btnFilterMode = createButton(cardFilterTop, "", 190, 22, 92, -8, function()
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            local kw = MP.db.keywords[selectedKeywordId]
            kw.listType = (kw.listType == MP.LIST_TYPES.BLOCK) and MP.LIST_TYPES.ALLOW or MP.LIST_TYPES.BLOCK
            MP:RefreshUI()
        end
    end)
    createButton(cardFilterTop, L["CLEAN_CACHE"], 99, 22, 290, -8, function()
        MP:CleanUpCache()
    end)

    f.cbShowBlock = createCheckbox(cardFilterTop, L["SHOW_BLOCK_MSG"], 10, -35, function(c)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].showInviteBlockMessage = c
            MP:RefreshUI()
        end
    end)
    f.lblBlockMsg = createLabel(cardFilterTop, L["CUSTOM_BLOCK_MSG"], 12, -62) -- “自定义提示:”标签字体
    f.ebBlockMsg = createEditBox(cardFilterTop, 276, 20, 113, -58, function(text)
        if selectedKeywordId and MP.db.keywords[selectedKeywordId] then
            MP.db.keywords[selectedKeywordId].customBlockMessage = text
        end
    end)

    local cardFilterAdd = createCard(tab2, 10, -95, 401, 38)
    f.btnEntryType = createButton(cardFilterAdd, L["TYPE_PLAYER"], 76, 22, 10, -8, function()
        if currentEntryType == MP.ENTRY_TYPES.PLAYER then
            currentEntryType = MP.ENTRY_TYPES.GUILD
        elseif currentEntryType == MP.ENTRY_TYPES.GUILD then
            currentEntryType = MP.ENTRY_TYPES.REALM
        else
            currentEntryType = MP.ENTRY_TYPES.PLAYER
        end
        MP:RefreshUI()
    end)

    f.ebFilterEntry = createEditBox(cardFilterAdd, 232, 22, 92, -8)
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
    createButton(cardFilterAdd, L["ADD_FILTER"], 60, 22, 330, -8, doAddFilter)
    f.ebFilterEntry:SetScript("OnEnterPressed", doAddFilter)

    local cardFilterList = createCard(tab2, 10, -140, 401, 278)
    local filterScroll = CreateFrame("ScrollFrame", "MoosePortalFilterScrollFrame", cardFilterList, "UIPanelScrollFrameTemplate")
    filterScroll:SetPoint("TOPLEFT", cardFilterList, "TOPLEFT", 8, -8)
    filterScroll:SetPoint("BOTTOMRIGHT", cardFilterList, "BOTTOMRIGHT", -28, 8)
    local filterChild = CreateFrame("Frame", nil, filterScroll)
    filterChild:SetWidth(360)
    filterChild:SetHeight(1)
    filterScroll:SetScrollChild(filterChild)
    f.filterScroll = filterScroll
    f.filterChild = filterChild

    -- ========================================================================
    -- 全局自动接受设置面板
    -- ========================================================================
    local autoPanel = CreateFrame("Frame", nil, rightBox)
    autoPanel:SetAllPoints(rightBox)
    autoPanel:Hide()
    f.autoPanel = autoPanel

    createLabel(autoPanel, L["AUTO_ACCEPT_TITLE"], 14, -14, F_TITLE) -- 自动接受面板标题字体
    createDivider(autoPanel, 10, -38, 401, 0.12)

    local aaCard1 = createCard(autoPanel, 10, -50, 401, 62)
    f.cbAutoInvite = createCheckbox(aaCard1, L["AUTO_ACCEPT_INVITE"], 12, -10, function(c)
        MP.db.autoAccept.invite = c
        MP:RefreshUI()
    end)
    f.cbAutoInviteFriends = createCheckbox(aaCard1, L["AUTO_ACCEPT_INVITE_FRIENDS"], 34, -34, function(c)
        MP.db.autoAccept.inviteFriendsOnly = c
    end)
    f.cbAutoInviteGuild = createCheckbox(aaCard1, L["AUTO_ACCEPT_INVITE_GUILD"], 166, -34, function(c)
        MP.db.autoAccept.inviteGuildOnly = c
    end)

    local aaCard2 = createCard(autoPanel, 10, -120, 401, 62)
    f.cbAutoSummon = createCheckbox(aaCard2, L["AUTO_ACCEPT_SUMMON"], 12, -10, function(c)
        MP.db.autoAccept.summon = c
        MP:RefreshUI()
    end)
    f.cbAutoSummonOOC = createCheckbox(aaCard2, L["AUTO_ACCEPT_SUMMON_OOC"], 34, -34, function(c)
        MP.db.autoAccept.summonOutOfCombat = c
    end)

    local aaCard3 = createCard(autoPanel, 10, -190, 401, 62)
    f.cbAutoRes = createCheckbox(aaCard3, L["AUTO_ACCEPT_RES"], 12, -10, function(c)
        MP.db.autoAccept.resurrect = c
        MP:RefreshUI()
    end)
    f.cbAutoResOOC = createCheckbox(aaCard3, L["AUTO_ACCEPT_RES_OOC"], 34, -34, function(c)
        MP.db.autoAccept.resurrectOutOfCombat = c
    end)

    local tip = autoPanel:CreateFontString(nil, "OVERLAY")
    tip:SetFont(FONT_PATH, F_SLIDER, FONT_FLAGS)           -- 自动接受面板底部说明文字字体
    tip:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3]) -- 说明文字颜色（浅灰）
    tip:SetPoint("TOPLEFT", autoPanel, "TOPLEFT", 14, -266)
    tip:SetWidth(392)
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
            btn = CreateFrame("Button", nil, f.kwChild)
            btn:SetWidth(161)
            btn:SetHeight(24)
            btn:SetPoint("TOPLEFT", f.kwChild, "TOPLEFT", 1, -(i - 1) * 26)
            applyFlatBackdrop(btn, C.bgBtn, C.borderCard, 1)

            local accentBar = btn:CreateTexture(nil, "OVERLAY")
            accentBar:SetTexture(WHITE)
            accentBar:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
            accentBar:SetWidth(3)
            accentBar:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
            accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
            accentBar:Hide()
            btn.accentBar = accentBar

            local dot = btn:CreateTexture(nil, "OVERLAY")
            dot:SetTexture(WHITE)
            dot:SetWidth(6)
            dot:SetHeight(6)
            dot:SetPoint("LEFT", btn, "LEFT", 9, 0)
            btn.dot = dot

            local label = btn:CreateFontString(nil, "OVERLAY")
            label:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS) -- 左侧关键词列表项文字字体
            label:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3])
            label:SetPoint("LEFT", dot, "RIGHT", 7, 0)
            label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
            label:SetJustifyH("LEFT")
            btn.label = label
            btn._selected = false

            btn:SetScript("OnEnter", function(self)
                local b = self or this
                if not b._selected then
                    b:SetBackdropColor(C.bgBtnHover[1], C.bgBtnHover[2], C.bgBtnHover[3], 0.9)
                end
            end)
            btn:SetScript("OnLeave", function(self)
                local b = self or this
                if not b._selected then
                    b:SetBackdropColor(C.bgBtn[1], C.bgBtn[2], C.bgBtn[3], 0.72)
                end
            end)
            keywordButtons[i] = btn
        end
        local data = self.db.keywords[id]
        btn.label:SetText(data.name)
        if data.active then
            btn.dot:SetVertexColor(C.green[1], C.green[2], C.green[3], 1)
        else
            btn.dot:SetVertexColor(C.gray[1], C.gray[2], C.gray[3], 0.9)
        end

        if not viewingAutoAccept and id == selectedKeywordId then
            btn._selected = true
            btn:SetBackdropColor(C.accentBg[1], C.accentBg[2], C.accentBg[3], 0.16)
            btn:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.65)
            btn.accentBar:Show()
            btn.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        else
            btn._selected = false
            btn:SetBackdropColor(C.bgBtn[1], C.bgBtn[2], C.bgBtn[3], 0.72)
            btn:SetBackdropBorderColor(C.borderCard[1], C.borderCard[2], C.borderCard[3], 0.75)
            btn.accentBar:Hide()
            if data.active then
                btn.label:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3])
            else
                btn.label:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
            end
        end

        local kwId = id
        btn:SetScript("OnClick", function()
            viewingAutoAccept = false
            selectedKeywordId = kwId
            MP:RefreshUI()
        end)
        btn:Show()
    end
    f.kwChild:SetHeight(math.max(1, #sortedIds * 26))

    -- Render Right Panel (Auto-Accept or Keyword Detail)
    if viewingAutoAccept then
        f.btnAutoAccept:SetSelected(true)
        f.emptyHint:Hide()
        f.detail:Hide()
        f.autoPanel:Show()

        local aa = self.db.autoAccept or {}
        f.cbAutoInvite:SetChecked(aa.invite and true or false)
        f.cbAutoInviteFriends:SetChecked(aa.inviteFriendsOnly and true or false)
        f.cbAutoInviteGuild:SetChecked(aa.inviteGuildOnly and true or false)
        setCheckboxState(f.cbAutoInviteFriends, aa.invite)
        setCheckboxState(f.cbAutoInviteGuild, aa.invite)

        f.cbAutoSummon:SetChecked(aa.summon and true or false)
        f.cbAutoSummonOOC:SetChecked(aa.summonOutOfCombat and true or false)
        setCheckboxState(f.cbAutoSummonOOC, aa.summon)

        f.cbAutoRes:SetChecked(aa.resurrect and true or false)
        f.cbAutoResOOC:SetChecked(aa.resurrectOutOfCombat and true or false)
        setCheckboxState(f.cbAutoResOOC, aa.resurrect)
        return
    end

    f.btnAutoAccept:SetSelected(false)
    f.autoPanel:Hide()

    if not selectedKeywordId or not self.db.keywords[selectedKeywordId] then
        f.emptyHint:Show()
        f.detail:Hide()
        return
    end

    f.emptyHint:Hide()
    f.detail:Show()

    local kw = self.db.keywords[selectedKeywordId]
    f.ebKwText:SetText(kw.name or "")

    -- Active Tab Switch
    f.tabBtn1:SetActive(activeDetailTab == 1)
    f.tabBtn2:SetActive(activeDetailTab == 2)
    if activeDetailTab == 1 then
        f.tab1:Show()
        f.tab2:Hide()
    else
        f.tab1:Hide()
        f.tab2:Show()
    end

    -- Tab 1 data
    f.cbKwActive:SetChecked(kw.active)
    f.cbCase:SetChecked(kw.caseSensitive)
    f.cbFullMatch:SetChecked(kw.fullMatch)
    f.cbPlainMatch:SetChecked(kw.plainMatch)
    setCheckboxState(f.cbPlainMatch, not kw.fullMatch)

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

    local inviteOn = kw.doInvite and true or false
    f.cbDoInvite:SetChecked(inviteOn)
    f.cbDoGuildInvite:SetChecked(kw.doGuildInvite and true or false)
    f.cbDoPromoteAssist:SetChecked(kw.doPromoteAssist and true or false)
    f.cbDoPromoteLeader:SetChecked(kw.doPromoteLeader and true or false)
    f.cbDoPlaySound:SetChecked(kw.doPlaySound and true or false)
    f.cbDoReply:SetChecked(kw.doReply and true or false)

    -- 组队邀请子项联动（最大人数、自动转团）
    if inviteOn then
        f.lblMaxSize:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        f.sliderMaxSize:EnableMouse(true)
        f.sliderMaxSize:SetAlpha(1)
    else
        f.lblMaxSize:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
        f.sliderMaxSize:EnableMouse(false)
        f.sliderMaxSize:SetAlpha(0.4)
    end
    setCheckboxState(f.cbAutoConvert, inviteOn)

    -- 密语回复子项联动
    f.ebReplyMsg:SetText(kw.replyMessage or "")
    if kw.doReply then
        f.lblReplyMsg:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        f.ebReplyMsg:EnableMouse(true)
        f.ebReplyMsg:SetTextColor(1, 1, 1)
    else
        f.lblReplyMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
        f.ebReplyMsg:EnableMouse(false)
        f.ebReplyMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
    end

    -- AFK / DND 状态保护联动（仅在开启组队邀请时生效）
    local afkBlock = kw.statusProtection.AFK.blockInvites and true or false
    local afkSend = kw.statusProtection.AFK.sendMessage and true or false
    local dndBlock = kw.statusProtection.DND.blockInvites and true or false
    local dndSend = kw.statusProtection.DND.sendMessage and true or false

    f.cbAFK:SetChecked(afkBlock)
    f.cbAFKReply:SetChecked(afkSend)
    f.ebAFKMsg:SetText(kw.statusProtection.AFK.returnMessage or "")
    f.cbDND:SetChecked(dndBlock)
    f.cbDNDReply:SetChecked(dndSend)
    f.ebDNDMsg:SetText(kw.statusProtection.DND.returnMessage or "")

    setCheckboxState(f.cbAFK, inviteOn)
    setCheckboxState(f.cbDND, inviteOn)

    local afkReplyOn = inviteOn and afkBlock
    setCheckboxState(f.cbAFKReply, afkReplyOn)
    if afkReplyOn and afkSend then
        f.ebAFKMsg:EnableMouse(true)
        f.ebAFKMsg:SetTextColor(1, 1, 1)
    else
        f.ebAFKMsg:EnableMouse(false)
        f.ebAFKMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
    end

    local dndReplyOn = inviteOn and dndBlock
    setCheckboxState(f.cbDNDReply, dndReplyOn)
    if dndReplyOn and dndSend then
        f.ebDNDMsg:EnableMouse(true)
        f.ebDNDMsg:SetTextColor(1, 1, 1)
    else
        f.ebDNDMsg:EnableMouse(false)
        f.ebDNDMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
    end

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
        f.lblBlockMsg:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        f.ebBlockMsg:EnableMouse(true)
        f.ebBlockMsg:SetTextColor(1, 1, 1)
    else
        f.lblBlockMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
        f.ebBlockMsg:EnableMouse(false)
        f.ebBlockMsg:SetTextColor(C.textDim[1], C.textDim[2], C.textDim[3])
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
            row:SetWidth(356)
            row:SetHeight(22)
            row:SetPoint("TOPLEFT", f.filterChild, "TOPLEFT", 2, -(i - 1) * 23)
            local rowBg = row:CreateTexture(nil, "BACKGROUND")
            rowBg:SetAllPoints(row)
            rowBg:SetTexture(WHITE)
            if i % 2 == 0 then
                rowBg:SetVertexColor(C.bgRowAlt[1], C.bgRowAlt[2], C.bgRowAlt[3], C.bgRowAlt[4])
            else
                rowBg:SetVertexColor(0, 0, 0, 0)
            end
            row.text = row:CreateFontString(nil, "OVERLAY")
            row.text:SetFont(FONT_PATH, F_NORMAL, FONT_FLAGS) -- 黑白名单列表条目文字字体
            row.text:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3]) -- 名单条目文字颜色
            row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.delBtn = createButton(row, "×", 22, 18, 332, -2, nil, true)
            row.delBtn.label:SetFont(FONT_PATH, F_INPUT, FONT_FLAGS) -- 名单条目右侧删除按钮字体
            filterRows[i] = row
        end
        local typeLabel = L["TYPE_PLAYER"]
        if entryType == MP.ENTRY_TYPES.GUILD then
            typeLabel = L["TYPE_GUILD"]
        elseif entryType == MP.ENTRY_TYPES.REALM then
            typeLabel = L["TYPE_REALM"]
        end
        row.text:SetText("|cfff2bd33[" .. typeLabel .. "]|r " .. entryName)
        local targetEntry = entryName
        row.delBtn:SetScript("OnClick", function()
            kw.list[targetEntry] = nil
            MP:RefreshUI()
        end)
        row:Show()
    end
    f.filterChild:SetHeight(math.max(1, #sortedEntries * 23))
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
