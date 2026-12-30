-- ============================================================================
-- 独立主窗口初始化（左上角对齐左上角）
-- ============================================================================
local f = CreateFrame("Frame", "FlatWhoFrame", UIParent)
f:SetWidth(820)
f:SetHeight(630)
f:ClearAllPoints()
f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -40)
f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
f:SetBackdropColor(0.06, 0.06, 0.09, 1)
f:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", function() this:StartMoving() end)
f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
f:SetScript("OnHide", function() GameTooltip:Hide() end)
f:Hide()

table.insert(UISpecialFrames, "FlatWhoFrame")

local currentTab = "WHO"
local showOffline = false
local fullGuildMotd = ""

-- 分别记录 /who 与 公会 两个标签页的排序状态
local sortState = {
    WHO   = { key = "level", asc = false }, -- 默认按等级降序（高->低）
    GUILD = { key = "level", asc = false },
}

local CLASS_COLORS = {
    ["WARRIOR"] = { 0.78, 0.61, 0.43 }, ["战士"] = { 0.78, 0.61, 0.43 },
    ["MAGE"]    = { 0.41, 0.80, 0.94 }, ["法师"] = { 0.41, 0.80, 0.94 },
    ["ROGUE"]   = { 1.00, 0.96, 0.41 }, ["潜行者"] = { 1.00, 0.96, 0.41 }, ["盗贼"] = { 1.00, 0.96, 0.41 },
    ["DRUID"]   = { 1.00, 0.49, 0.04 }, ["德鲁伊"] = { 1.00, 0.49, 0.04 },
    ["HUNTER"]  = { 0.67, 0.83, 0.45 }, ["猎人"] = { 0.67, 0.83, 0.45 },
    ["SHAMAN"]  = { 0.14, 0.35, 1.00 }, ["萨满祭司"] = { 0.14, 0.35, 1.00 }, ["萨满"] = { 0.14, 0.35, 1.00 },
    ["PRIEST"]  = { 1.00, 1.00, 1.00 }, ["牧师"] = { 1.00, 1.00, 1.00 },
    ["WARLOCK"] = { 0.58, 0.51, 0.79 }, ["术士"] = { 0.58, 0.51, 0.79 },
    ["PALADIN"] = { 0.96, 0.55, 0.73 }, ["圣骑士"] = { 0.96, 0.55, 0.73 },
}

-- ============================================================================
-- 顶部标题栏与标签切换
-- ============================================================================
local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -12)
title:SetText("FlatWho & Guild")

local function CreateTabButton(text, anchorFrame, offsetX)
    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetWidth(90)
    btn:SetHeight(22)
    btn:SetPoint("LEFT", anchorFrame, "RIGHT", offsetX, 0)
    btn:SetText(text)

    local bar = btn:CreateTexture(nil, "OVERLAY")
    bar:SetHeight(2)
    bar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 4, 1)
    bar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, 1)
    bar:SetTexture(1.0, 0.82, 0.0, 1.0)
    bar:Hide()
    btn.activeBar = bar

    return btn
end

local tabWhoBtn = CreateTabButton("查询", title, 16)
local tabGuildBtn = CreateTabButton("公会成员", tabWhoBtn, 6)

local function UpdateTabVisuals()
    local isGuild = (currentTab == "GUILD")
    if isGuild then
        tabWhoBtn.activeBar:Hide()
        tabGuildBtn.activeBar:Show()
        if tabWhoBtn.UnlockHighlight then tabWhoBtn:UnlockHighlight() end
        if tabGuildBtn.LockHighlight then tabGuildBtn:LockHighlight() end
    else
        tabWhoBtn.activeBar:Show()
        tabGuildBtn.activeBar:Hide()
        if tabWhoBtn.LockHighlight then tabWhoBtn:LockHighlight() end
        if tabGuildBtn.UnlockHighlight then tabGuildBtn:UnlockHighlight() end
    end
end

local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)

-- ============================================================================
-- 工具栏 1：/who 搜索栏
-- ============================================================================
local whoBar = CreateFrame("Frame", nil, f)
whoBar:SetWidth(780)
whoBar:SetHeight(28)
whoBar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -40)

local editBox = CreateFrame("EditBox", "FlatWhoEditBox", whoBar, "InputBoxTemplate")
editBox:SetWidth(460)
editBox:SetHeight(24)
editBox:SetPoint("LEFT", whoBar, "LEFT", 4, 0)
editBox:SetAutoFocus(false)

local searchBtn = CreateFrame("Button", nil, whoBar, "UIPanelButtonTemplate")
searchBtn:SetWidth(80)
searchBtn:SetHeight(24)
searchBtn:SetPoint("LEFT", editBox, "RIGHT", 8, 0)
searchBtn:SetText("查询")

local function DoSearch()
    local text = editBox:GetText() or ""
    if SetWhoToUI then SetWhoToUI(1) end
    SendWho(text)
    editBox:ClearFocus()
end

searchBtn:SetScript("OnClick", DoSearch)
editBox:SetScript("OnEnterPressed", DoSearch)
editBox:SetScript("OnEscapePressed", function() this:ClearFocus() end)

local resetBtn = CreateFrame("Button", nil, whoBar, "UIPanelButtonTemplate")
resetBtn:SetWidth(80)
resetBtn:SetHeight(24)
resetBtn:SetPoint("LEFT", searchBtn, "RIGHT", 6, 0)
resetBtn:SetText("清空刷新")
resetBtn:SetScript("OnClick", function()
    editBox:SetText("")
    DoSearch()
end)

-- ============================================================================
-- 工具栏 2：公会操作栏（含本地过滤与单行公告悬停）
-- ============================================================================
local guildBar = CreateFrame("Frame", nil, f)
guildBar:SetWidth(780)
guildBar:SetHeight(28)
guildBar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -40)
guildBar:Hide()

local offlineCheck = CreateFrame("CheckButton", "FlatGuildOfflineCheck", guildBar, "UICheckButtonTemplate")
offlineCheck:SetWidth(24)
offlineCheck:SetHeight(24)
offlineCheck:SetPoint("LEFT", guildBar, "LEFT", 0, 0)

local offlineLabel = guildBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
offlineLabel:SetPoint("LEFT", offlineCheck, "RIGHT", 2, 0)
offlineLabel:SetText("显示离线")

local guildRefreshBtn = CreateFrame("Button", nil, guildBar, "UIPanelButtonTemplate")
guildRefreshBtn:SetWidth(58)
guildRefreshBtn:SetHeight(22)
guildRefreshBtn:SetPoint("LEFT", offlineLabel, "RIGHT", 10, 0)
guildRefreshBtn:SetText("刷新")

local filterLabel = guildBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
filterLabel:SetPoint("LEFT", guildRefreshBtn, "RIGHT", 12, 0)
filterLabel:SetText("过滤:")

local guildFilterBox = CreateFrame("EditBox", "FlatGuildFilterBox", guildBar, "InputBoxTemplate")
guildFilterBox:SetWidth(148)
guildFilterBox:SetHeight(22)
guildFilterBox:SetPoint("LEFT", filterLabel, "RIGHT", 6, 0)
guildFilterBox:SetAutoFocus(false)
guildFilterBox:SetScript("OnEscapePressed", function() this:ClearFocus() end)

local motdFrame = CreateFrame("Button", nil, guildBar)
motdFrame:SetPoint("LEFT", guildFilterBox, "RIGHT", 12, 0)
motdFrame:SetWidth(420)
motdFrame:SetHeight(18)

local motdText = motdFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
motdText:SetAllPoints(motdFrame)
motdText:SetJustifyH("LEFT")
motdText:SetHeight(16)
motdText:SetText("")

motdFrame:SetScript("OnEnter", function()
    if fullGuildMotd and fullGuildMotd ~= "" then
        GameTooltip:SetOwner(this, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("公会公告", 1, 0.82, 0)
        GameTooltip:AddLine(fullGuildMotd, 1, 1, 1, 1)
        GameTooltip:Show()
    end
end)
motdFrame:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- ============================================================================
-- 列配置（按从左到右视觉顺序排列，支持自适应宽度的上下限）
-- ============================================================================
local WHO_COLUMNS = {
    { key = "name",  name = "玩家名称", minW = 75,  maxW = 140, width = 120, x = 16,  align = "LEFT" },
    { key = "level", name = "等级",     minW = 44,  maxW = 55,  width = 45,  x = 148, align = "CENTER" },
    { key = "class", name = "职业",     minW = 55,  maxW = 90,  width = 80,  x = 205, align = "LEFT" },
    { key = "race",  name = "种族",     minW = 55,  maxW = 90,  width = 80,  x = 297, align = "LEFT" },
    { key = "guild", name = "所属公会", minW = 75,  maxW = 220, width = 200, x = 389, align = "LEFT" },
    { key = "zone",  name = "所在区域", minW = 90,  maxW = 260, width = 182, x = 601, align = "LEFT" },
}

local GUILD_COLUMNS = {
    { key = "name",  name = "成员名称",            minW = 80,  maxW = 155, width = 120, x = 16,  align = "LEFT" },
    { key = "level", name = "等级",                minW = 44,  maxW = 55,  width = 45,  x = 148, align = "CENTER" },
    { key = "class", name = "职业",                minW = 55,  maxW = 90,  width = 75,  x = 205, align = "LEFT" },
    { key = "rank",  name = "会阶",                minW = 60,  maxW = 120, width = 95,  x = 292, align = "LEFT" },
    { key = "zone",  name = "所在区域 / 离线时间", minW = 115, maxW = 220, width = 180, x = 399, align = "LEFT" },
    { key = "note",  name = "公共备注 / 官员备注", minW = 100, maxW = 300, width = 192, x = 591, align = "LEFT" },
}

-- ============================================================================
-- 通用排序比较器（数字优先按数值比较，文本按字符串比较）
-- ============================================================================
local function CompareEntries(a, b, key, asc)
    local va = a.sortValues and a.sortValues[key]
    local vb = b.sortValues and b.sortValues[key]

    if va == vb then
        local na = tostring(a.playerName or "")
        local nb = tostring(b.playerName or "")
        return na < nb
    end
    if va == nil then return false end
    if vb == nil then return true end

    local na = tonumber(va)
    local nb = tonumber(vb)
    if na and nb then
        if asc then return na < nb else return na > nb end
    end

    local sa = tostring(va)
    local sb = tostring(vb)
    if asc then return sa < sb else return sa > sb end
end

local function SortEntryList(list, tabName)
    local st = sortState[tabName]
    if not st or not st.key then return end
    table.sort(list, function(a, b)
        return CompareEntries(a, b, st.key, st.asc)
    end)
end

-- ============================================================================
-- 文本宽度测量与列宽自适应
-- ============================================================================
local measureFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
measureFS:SetWidth(0)
measureFS:Hide()

local function StripColorCodes(s)
    if not s then return "" end
    s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    return s
end

local function MeasureTextWidth(text)
    measureFS:SetText(StripColorCodes(tostring(text or "")))
    return tonumber(measureFS:GetStringWidth()) or 0
end

-- ============================================================================
-- 表头底栏与可点击表头按钮池（headers[1..6]）
-- ============================================================================
local headerBg = f:CreateTexture(nil, "BACKGROUND")
headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -71)
headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -71)
headerBg:SetHeight(20)
headerBg:SetTexture(0.14, 0.15, 0.20, 0.90)

local RefreshActiveTab
local headers = {}

for i = 1, 6 do
    local btn = CreateFrame("Button", "FlatWhoHeaderBtn"..i, f)
    btn:SetHeight(18)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetAllPoints(btn)
    label:SetJustifyH("LEFT")
    btn.label = label

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")

    btn:SetScript("OnClick", function()
        if not this.colKey then return end
        local st = sortState[currentTab]
        if st.key == this.colKey then
            st.asc = not st.asc
        else
            st.key = this.colKey
            st.asc = (this.colKey ~= "level")
        end
        if RefreshActiveTab then RefreshActiveTab() end
    end)

    headers[i] = btn
end

local function ApplyColumnHeaders(cols)
    local st = sortState[currentTab]
    for i = 1, 6 do
        local col = cols[i]
        local btn = headers[i]
        btn.colKey = col.key
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", col.x, -72)
        btn:SetWidth(col.width)
        btn.label:SetJustifyH(col.align or "LEFT")

        local arrow = ""
        if st and st.key == col.key then
            arrow = st.asc and " ▲" or " ▼"
            btn.label:SetTextColor(1.0, 0.82, 0.0)
        else
            btn.label:SetTextColor(0.75, 0.78, 0.82)
        end
        btn.label:SetText(col.name .. arrow)
    end
end

local line = f:CreateTexture(nil, "ARTWORK")
line:SetHeight(1)
line:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -91)
line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -91)
line:SetTexture(0.5, 0.5, 0.5, 0.5)

-- ============================================================================
-- 滚动框体与 25 行列表项（scrollFrame 置于行下层避免拦截点击/悬停）
-- ============================================================================
local NUM_ROWS = 25
local ROW_HEIGHT = 20
local rows = {}

local scrollFrame = CreateFrame("ScrollFrame", "FlatWhoScrollFrame", f, "FauxScrollFrameTemplate")
scrollFrame:SetWidth(775)
scrollFrame:SetHeight(NUM_ROWS * ROW_HEIGHT)
scrollFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -94)
scrollFrame:SetFrameLevel(f:GetFrameLevel() + 1)

local function ShowRowTooltip(row)
    local data = row and row.entryData
    if not data then return end

    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(data.playerName or "", data.r or 1, data.g or 1, data.b or 1)

    if data.isGuild then
        local info = (data.level or "?") .. "级 " .. (data.class or "")
        GameTooltip:AddLine(info, 0.9, 0.9, 0.9)
        if data.rank and data.rank ~= "" then
            GameTooltip:AddDoubleLine("会阶:", data.rank, 0.7, 0.7, 0.7, 0.95, 0.95, 0.95)
        end
        if data.zone and data.zone ~= "" then
            GameTooltip:AddDoubleLine("区域:", data.zone, 0.7, 0.7, 0.7, 0.6, 0.95, 0.6)
        end
        if not data.online and data.lastOnlineStr and data.lastOnlineStr ~= "" then
            GameTooltip:AddDoubleLine("状态:", "离线 (" .. data.lastOnlineStr .. ")", 0.7, 0.7, 0.7, 0.65, 0.65, 0.65)
        end
        if data.rawNote and data.rawNote ~= "" then
            GameTooltip:AddLine("公共备注: " .. data.rawNote, 0.95, 0.85, 0.6, 1)
        end
        if data.rawOfficerNote and data.rawOfficerNote ~= "" then
            GameTooltip:AddLine("官员备注: " .. data.rawOfficerNote, 0.0, 0.8, 1.0, 1)
        end
    else
        local info = (data.level or "?") .. "级 " .. (data.race or "") .. " " .. (data.class or "")
        GameTooltip:AddLine(info, 0.9, 0.9, 0.9)
        if data.guild and data.guild ~= "" then
            GameTooltip:AddDoubleLine("公会:", "<" .. data.guild .. ">", 0.7, 0.7, 0.7, 0.6, 0.85, 1.0)
        end
        if data.zone and data.zone ~= "" then
            GameTooltip:AddDoubleLine("区域:", data.zone, 0.7, 0.7, 0.7, 0.9, 0.9, 0.9)
        end
    end

    GameTooltip:Show()
end

for i = 1, NUM_ROWS do
    local row = CreateFrame("Button", "FlatWhoRow"..i, f)
    row:SetWidth(775)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -94 - (i - 1) * ROW_HEIGHT)
    row:SetFrameLevel(scrollFrame:GetFrameLevel() + 1)

    -- 隔行斑马纹
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    if math.mod(i, 2) == 0 then
        bg:SetTexture(1.0, 1.0, 1.0, 0.045)
    else
        bg:SetTexture(0.0, 0.0, 0.0, 0.0)
    end
    row.bg = bg

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")

    row.cols = {}
    for cIdx = 1, 6 do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        row.cols[cIdx] = fs
    end

    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function()
        if not this.playerName then return end
        if arg1 == "RightButton1" then
            local inviteFunc = InviteByName or InviteUnit
            if inviteFunc then inviteFunc(this.playerName) end
        else
            ChatFrame_OpenChat("/w " .. this.playerName .. " ")
        end
    end)

    row:SetScript("OnEnter", function() ShowRowTooltip(this) end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)

    rows[i] = row
end

local function LayoutRowColumns(cols)
    for i = 1, NUM_ROWS do
        local row = rows[i]
        for cIdx = 1, 6 do
            local col = cols[cIdx]
            local fs = row.cols[cIdx]
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", row, "LEFT", col.x - 12, 0)
            fs:SetWidth(col.width)
            fs:SetJustifyH(col.align or "LEFT")
        end
    end
end

local function AutoFitColumns(cols, entries, startX, gap, totalMaxWidth)
    startX = startX or 16
    gap = gap or 12
    totalMaxWidth = totalMaxWidth or 767

    local usedX = startX
    local lastIdx = table.getn(cols)

    for i = 1, lastIdx do
        local col = cols[i]
        local maxW = MeasureTextWidth(col.name .. " ▲") + 6

        for j = 1, table.getn(entries) do
            local cell = entries[j].cellData and entries[j].cellData[col.key]
            if cell and cell.text then
                local w = MeasureTextWidth(cell.text)
                if w > maxW then maxW = w end
            end
        end

        local minW = col.minW or 40
        local maxCap = col.maxW or 260
        if maxW < minW then maxW = minW end
        if maxW > maxCap then maxW = maxCap end

        col.x = math.floor(usedX + 0.5)
        if i == lastIdx then
            local remain = (startX + totalMaxWidth) - col.x
            if remain < minW then remain = minW end
            col.width = math.floor(remain + 0.5)
        else
            col.width = math.floor(maxW + 0.5)
        end

        usedX = usedX + col.width + gap
    end

    ApplyColumnHeaders(cols)
    LayoutRowColumns(cols)
end

local function RenderRowByColumns(row, cols, cellData)
    for cIdx, col in ipairs(cols) do
        local fs = row.cols[cIdx]
        local item = cellData[col.key]
        if item then
            fs:SetText(item.text or "")
            fs:SetTextColor(item.r or 1, item.g or 1, item.b or 1)
        else
            fs:SetText("")
        end
    end
end

-- ============================================================================
-- 底部状态栏
-- ============================================================================
local statusLine = f:CreateTexture(nil, "ARTWORK")
statusLine:SetHeight(1)
statusLine:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -598)
statusLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -598)
statusLine:SetTexture(0.5, 0.5, 0.5, 0.4)

local countText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
countText:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -605)
countText:SetTextColor(0.85, 0.85, 0.85)
countText:SetText("")

local hintText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hintText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -605)
hintText:SetText("点表头排序 / 左键密语 / ESC 关闭")

-- ============================================================================
-- 渲染逻辑 1：收集并排序 /who 列表
-- ============================================================================
local function UpdateWhoList()
    local numWhos, totalCount = GetNumWhoResults()
    countText:SetText(string.format("[/who] 显示 %d / 总计 %d 人", numWhos or 0, totalCount or 0))

    local entries = {}
    for index = 1, (numWhos or 0) do
        local name, guild, level, race, class, zone, classFile = GetWhoInfo(index)
        local color = (classFile and CLASS_COLORS[classFile]) or (class and CLASS_COLORS[class]) or { 1, 1, 1 }
        local r, g, b = color[1], color[2], color[3]
        local guildDisplay = (guild and guild ~= "") and ("<" .. guild .. ">") or "-"

        table.insert(entries, {
            isGuild = false,
            playerName = name,
            level = level,
            race = race,
            class = class,
            guild = guild,
            zone = zone,
            r = r, g = g, b = b,
            sortValues = {
                level = tonumber(level) or 0,
                name  = name or "",
                class = class or "",
                race  = race or "",
                guild = guild or "",
                zone  = zone or "",
            },
            cellData = {
                level = { text = level or "", r = 1, g = 0.82, b = 0 },
                name  = { text = name or "",  r = r, g = g, b = b },
                class = { text = class or "", r = r, g = g, b = b },
                race  = { text = race or "",  r = 0.9, g = 0.9, b = 0.9 },
                guild = { text = guildDisplay, r = 0.6, g = 0.85, b = 1.0 },
                zone  = { text = zone or "",  r = 0.85, g = 0.85, b = 0.85 },
            }
        })
    end

    SortEntryList(entries, "WHO")
    AutoFitColumns(WHO_COLUMNS, entries, 16, 12, 767)

    local count = table.getn(entries)
    FauxScrollFrame_Update(scrollFrame, count, NUM_ROWS, ROW_HEIGHT)
    local offset = FauxScrollFrame_GetOffset(scrollFrame) or 0

    for i = 1, NUM_ROWS do
        local pos = offset + i
        local row = rows[i]
        if pos <= count then
            local item = entries[pos]
            row.playerName = item.playerName
            row.entryData = item
            RenderRowByColumns(row, WHO_COLUMNS, item.cellData)
            row:Show()
        else
            row.playerName = nil
            row.entryData = nil
            row:Hide()
        end
    end
end

-- ============================================================================
-- 渲染逻辑 2：收集、过滤并排序公会成员列表
-- ============================================================================
local function MatchGuildFilter(kw, name, class, rank, zone, note, officerNote)
    if kw == "" then return true end
    local hay = string.lower((name or "") .. " " .. (class or "") .. " " .. (rank or "") .. " " .. (zone or "") .. " " .. (note or "") .. " " .. (officerNote or ""))
    return string.find(hay, kw, 1, true) ~= nil
end

local function UpdateGuildList()
    if not IsInGuild() then
        countText:SetText("[公会] 当前未加入任何公会")
        fullGuildMotd = ""
        motdText:SetText("")
        AutoFitColumns(GUILD_COLUMNS, {}, 16, 12, 767)
        FauxScrollFrame_Update(scrollFrame, 0, NUM_ROWS, ROW_HEIGHT)
        for i = 1, NUM_ROWS do
            rows[i].playerName = nil
            rows[i].entryData = nil
            rows[i]:Hide()
        end
        return
    end

    local totalMembers, onlineMembers = GetNumGuildMembers()
    local guildName = GetGuildInfo("player") or "我的公会"
    local motd = GetGuildRosterMOTD() or ""
    fullGuildMotd = motd
    motdText:SetText(motd ~= "" and ("公告: " .. string.gsub(motd, "[\r\n]+", " ")) or "")

    local kw = string.lower(guildFilterBox:GetText() or "")
    local entries = {}

    for idx = 1, (totalMembers or 0) do
        local name, rank, rankIndex, level, class, zone, note, officerNote, online, status, classFile = GetGuildRosterInfo(idx)
        if name and (showOffline or online) and MatchGuildFilter(kw, name, class, rank, zone, note, officerNote) then
            local color = (classFile and CLASS_COLORS[classFile]) or (class and CLASS_COLORS[class]) or { 1, 1, 1 }
            local r, g, b = color[1], color[2], color[3]
            if not online then
                r, g, b = r * 0.5, g * 0.5, b * 0.5
            end

            local displayName = name or ""
            if status and status ~= "" then
                displayName = displayName .. " " .. status
            end

            local locText = zone or "未知"
            local lastStr = ""
            local offlineSortKey = 0
            if not online and GetGuildRosterLastOnline then
                local years, months, days, hours = GetGuildRosterLastOnline(idx)
                lastStr = "刚刚离线"
                if years and years > 0 then lastStr = years .. "年前"
                elseif months and months > 0 then lastStr = months .. "月前"
                elseif days and days > 0 then lastStr = days .. "天前"
                elseif hours and hours > 0 then lastStr = hours .. "小时前"
                end
                locText = locText .. " (" .. lastStr .. ")"
                offlineSortKey = (years or 0) * 8760 + (months or 0) * 720 + (days or 0) * 24 + (hours or 0) + 1
            end

            local fullNote = (note and note ~= "") and note or ""
            if officerNote and officerNote ~= "" then
                local offStr = "|cff00ccff[官: " .. officerNote .. "]|r"
                fullNote = (fullNote ~= "") and (fullNote .. "  " .. offStr) or offStr
            end
            if fullNote == "" then fullNote = "-" end

            table.insert(entries, {
                isGuild = true,
                playerName = name,
                level = level,
                class = class,
                rank = rank,
                zone = zone,
                online = online,
                lastOnlineStr = lastStr,
                rawNote = note,
                rawOfficerNote = officerNote,
                r = color[1], g = color[2], b = color[3],
                sortValues = {
                    level = tonumber(level) or 0,
                    name  = name or "",
                    class = class or "",
                    rank  = tonumber(rankIndex) or 999,
                    zone  = (not online and offlineSortKey > 0) and ("zzz_" .. string.format("%06d", offlineSortKey) .. "_" .. (zone or "")) or (zone or ""),
                    note  = fullNote,
                },
                cellData = {
                    level = { text = level or "", r = online and 1 or 0.5, g = online and 0.82 or 0.4, b = 0 },
                    name  = { text = displayName, r = r, g = g, b = b },
                    class = { text = class or "", r = r, g = g, b = b },
                    rank  = { text = rank or "",  r = online and 0.9 or 0.5, g = online and 0.9 or 0.5, b = online and 0.9 or 0.5 },
                    zone  = { text = locText,     r = online and 0.6 or 0.45, g = online and 0.95 or 0.45, b = online and 0.6 or 0.45 },
                    note  = { text = fullNote,    r = online and 0.95 or 0.5, g = online and 0.85 or 0.5, b = online and 0.6 or 0.4 },
                }
            })
        end
    end

    SortEntryList(entries, "GUILD")
    AutoFitColumns(GUILD_COLUMNS, entries, 16, 12, 767)

    local displayCount = table.getn(entries)
    local filterTip = (kw ~= "") and (" [过滤中]") or ""
    countText:SetText(string.format("<%s> 在线 %d / 总计 %d 人  (显示 %d)%s", guildName, onlineMembers or 0, totalMembers or 0, displayCount, filterTip))

    FauxScrollFrame_Update(scrollFrame, displayCount, NUM_ROWS, ROW_HEIGHT)
    local offset = FauxScrollFrame_GetOffset(scrollFrame) or 0

    for i = 1, NUM_ROWS do
        local pos = offset + i
        local row = rows[i]
        if pos <= displayCount then
            local item = entries[pos]
            row.playerName = item.playerName
            row.entryData = item
            RenderRowByColumns(row, GUILD_COLUMNS, item.cellData)
            row:Show()
        else
            row.playerName = nil
            row.entryData = nil
            row:Hide()
        end
    end
end

RefreshActiveTab = function()
    if currentTab == "GUILD" then
        UpdateGuildList()
    else
        UpdateWhoList()
    end
end

scrollFrame:SetScript("OnVerticalScroll", function()
    FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, RefreshActiveTab)
end)

guildFilterBox:SetScript("OnTextChanged", function()
    if currentTab == "GUILD" then
        FauxScrollFrame_SetOffset(scrollFrame, 0)
        UpdateGuildList()
    end
end)

-- ============================================================================
-- 标签页切换与交互事件绑定
-- ============================================================================
local function SwitchTab(tabName)
    currentTab = tabName
    UpdateTabVisuals()
    FauxScrollFrame_SetOffset(scrollFrame, 0)
    GameTooltip:Hide()

    if tabName == "GUILD" then
        whoBar:Hide()
        guildBar:Show()
        offlineCheck:SetChecked(showOffline)
        if SetGuildRosterShowOffline then
            SetGuildRosterShowOffline(showOffline)
        end
        if IsInGuild() and GuildRoster then
            GuildRoster()
        end
        UpdateGuildList()
    else
        guildBar:Hide()
        whoBar:Show()
        UpdateWhoList()
    end
end

tabWhoBtn:SetScript("OnClick", function() SwitchTab("WHO") end)
tabGuildBtn:SetScript("OnClick", function() SwitchTab("GUILD") end)

offlineCheck:SetScript("OnClick", function()
    showOffline = (this:GetChecked() == 1 or this:GetChecked() == true)
    if SetGuildRosterShowOffline then
        SetGuildRosterShowOffline(showOffline)
    end
    FauxScrollFrame_SetOffset(scrollFrame, 0)
    if GuildRoster then GuildRoster() end
    UpdateGuildList()
end)

guildRefreshBtn:SetScript("OnClick", function()
    if GuildRoster then GuildRoster() end
    UpdateGuildList()
end)

f:RegisterEvent("WHO_LIST_UPDATE")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:SetScript("OnEvent", function()
    if not f:IsShown() then return end
    if event == "WHO_LIST_UPDATE" and currentTab == "WHO" then
        UpdateWhoList()
    elseif event == "GUILD_ROSTER_UPDATE" and currentTab == "GUILD" then
        UpdateGuildList()
    end
end)

SLASH_FLATWHO1 = "/fwho"
SlashCmdList["FLATWHO"] = function(msg)
    f:Show()
    SwitchTab("WHO")
    if msg and msg ~= "" then
        editBox:SetText(msg)
        DoSearch()
    end
end

SLASH_FLATGUILD1 = "/fguild"
SlashCmdList["FLATGUILD"] = function()
    f:Show()
    SwitchTab("GUILD")
end

UpdateTabVisuals()
ApplyColumnHeaders(WHO_COLUMNS)
LayoutRowColumns(WHO_COLUMNS)
