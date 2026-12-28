local E = MailPost
local W, H = 640, 520
local C = { gold = {1, 0.82, 0.22}, text = {0.9, 0.9, 0.92}, muted = {0.62, 0.62, 0.66},
    green = {0.42, 0.9, 0.2}, red = {1, 0.4, 0.35}, line = {0.25, 0.25, 0.28}, panel = {0.12, 0.12, 0.13} }
local serial = 0
local function name(prefix) serial = serial + 1; return "MailPost" .. prefix .. serial end

-- ============================================================================
-- 基础控件与绘图工具
-- ============================================================================

local function place(f, parent, x, y, w, h)
    if f.SetFrameLevel then
        f:SetFrameLevel(parent:GetFrameLevel() + 1)
        f:SetFrameStrata(parent:GetFrameStrata())
    end
    f:SetWidth(w); f:SetHeight(h); f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return f
end

local function rect(parent, x, y, w, h, color, alpha, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    place(t, parent, x, y, w, h)
    t:SetTexture(color[1], color[2], color[3], alpha or 1)
    return t
end

local function border(parent, w, h, color)
    local lines = { rect(parent, 0, 0, w, 1, color, 1, "BORDER"), rect(parent, 0, h-1, w, 1, color, 1, "BORDER"),
        rect(parent, 0, 0, 1, h, color, 1, "BORDER"), rect(parent, w-1, 0, 1, h, color, 1, "BORDER") }
    return lines
end

local function tint(lines, r, g, b)
    for _, line in ipairs(lines) do line:SetTexture(r, g, b, 1) end
end

local function privateFont(size)
    local font = CreateFont(name("Font"))
    local source = size <= 14 and (GameFontHighlightSmall or GameFontNormalSmall) or GameFontNormal
    if source or GameFontNormal then font:SetFontObject(source or GameFontNormal) end
    -- 优先使用客户端当前本地化字体，避免硬编码英文字体导致中文显示为方框或问号。
    local fontPath = STANDARD_TEXT_FONT or (source and source:GetFont()) or (GameFontNormal and GameFontNormal:GetFont()) or "Fonts\\ARIALN.TTF"
    font:SetFont(fontPath, size)
    return font
end

local function text(parent, x, y, w, h, value, size, color, justify)
    local holder = place(CreateFrame("Frame", name("Label"), parent), parent, x, y, w, h)
    holder:EnableMouse(false)
    local fs = holder:CreateFontString(name("Text"), "OVERLAY")
    local font = privateFont(size or 12)
    fs:SetFontObject(font)
    fs:SetWidth(0); fs:SetHeight(0)
    fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
    color = color or C.text
    fs:SetTextColor(color[1], color[2], color[3], 1)
    local anchor = justify == "RIGHT" and "RIGHT" or justify == "CENTER" and "CENTER" or "LEFT"
    fs:SetPoint(anchor, holder, anchor, 0, 0)
    local label = { raw = fs, holder = holder, font = font, maxWidth = w, maxHeight = h }
    function label:SetText(v)
        local s = E.Display(v):gsub("[\r\n]", " ")
        if label.lastText == s then return end
        label.lastText = s
        fs:SetText(s)
        if fs:GetStringWidth() > w then
            local lo, hi, best = 0, #s, ""
            while lo <= hi do
                local mid = math.floor((lo + hi) / 2)
                local cand = E.Clip(s, mid)
                fs:SetText(cand .. "...")
                if fs:GetStringWidth() <= w then
                    best = cand .. "..."
                    lo = mid + 1
                else
                    hi = mid - 1
                end
            end
            fs:SetText(best)
        end
    end
    function label:GetText() return fs:GetText() end
    function label:GetStringWidth() return fs:GetStringWidth() end
    function label:SetTextColor(...) fs:SetTextColor(...) end
    function label:Show() fs:Show() end
    function label:Hide() fs:Hide() end
    function label:IsShown() return fs:IsShown() end
    function label:IsVisible() return fs:IsVisible() end
    label:SetText(value or "")
    return label
end

local function fit(fs, value, maxWidth)
    if fs.raw then fs:SetText(value); return end
    value = E.Display(value):gsub("[\r\n]", " ")
    fs:SetText(value)
    if fs:GetStringWidth() <= maxWidth then return end
    while #value > 0 do
        value = E.Clip(value, #value - 1)
        fs:SetText(value .. "...")
        if fs:GetStringWidth() <= maxWidth then return end
    end
    fs:SetText("...")
end

local function button(parent, x, y, w, h, label, action, accent)
    local b = place(CreateFrame("Button", name("Button"), parent), parent, x, y, w, h)
    b.accent = accent
    b:EnableMouse(true); b:RegisterForClicks("LeftButtonUp")
    b.fill = rect(b, 0, 0, w, h, accent and {0.24, 0.24, 0.27} or {0.16, 0.16, 0.18})
    b.edges = border(b, w, h, C.line)
    b.label = text(b, 4, 0, w-8, h, label, 12, accent and C.gold or C.text, "CENTER")
    b:SetScript("OnClick", function() if b:IsEnabled() == 1 then action() end end)
    b:SetScript("OnEnter", function() if b:IsEnabled() == 1 then b.fill:SetTexture(0.3, 0.3, 0.33, 1) end end)
    b:SetScript("OnLeave", function() local v = b.accent and 0.24 or 0.16; b.fill:SetTexture(v, v, v+0.02, 1) end)
    return b
end

local function setAccent(b, on)
    b.accent = on
    local v = on and 0.24 or 0.16
    b.fill:SetTexture(v, v, v+0.02, 1)
    tint(b.edges, unpack(on and C.gold or C.line))
end

local function enabled(b, on)
    if on then b:Enable(); b.label:SetTextColor(unpack(b.accent and C.gold or C.text))
    else b:Disable(); b.label:SetTextColor(0.42, 0.42, 0.45) end
end

local function edit(parent, x, y, w, h, maxBytes, multi)
    local box = place(CreateFrame("EditBox", name("Edit"), parent), parent, x, y, w, h)
    if not multi then rect(box, 0, 0, w, h, {0.055, 0.055, 0.06}); border(box, w, h, C.line) end
    local font = privateFont(12)
    box:SetFontObject(font)
    box:SetTextColor(unpack(C.text)); box:SetTextInsets(8, 8, 5, 5)
    box:SetMaxBytes(maxBytes); box:SetMaxLetters(maxBytes); box:SetAutoFocus(false)
    box:SetMultiLine(not not multi); box:SetJustifyH("LEFT"); box:SetJustifyV(multi and "TOP" or "CENTER")
    box:EnableMouse(true); box:SetText("")
    box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
    box:SetScript("OnTextChanged", function() E.dirty = true end)
    return box
end

local function icon(parent, x, y, size, action)
    local b = button(parent, x, y, size, size, "", action)
    b.image = b:CreateTexture(nil, "ARTWORK")
    place(b.image, b, 4, 4, size-8, size-8)
    b.image:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    b.count = text(b, 4, size-22, size-9, 18, "", 14, C.text, "RIGHT")
    local restoreFill = b:GetScript("OnLeave")
    b:SetScript("OnLeave", function()
        restoreFill(b)
        if GameTooltip then GameTooltip:Hide() end
    end)
    return b
end

local function setIcon(b, item)
    if item and item.texture and item.texture ~= "" then
        b.image:SetTexture(item.texture); b.image:Show()
        b.count:SetText(item.count and item.count > 1 and tostring(item.count) or "")
        local r, g, bl = 0.22, 0.3, 0.28
        if item.quality and item.quality >= 2 then r, g, bl = GetItemQualityColor(item.quality) end
        tint(b.edges, r, g, bl)
    else
        b.image:Hide(); b.count:SetText(""); tint(b.edges, unpack(C.line))
    end
end

-- ============================================================================
-- 界面状态、收件人数据与位置/Esc 管理
-- ============================================================================

function E:TooltipBag(b, item)
    if not GameTooltip or not item then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if self:SameBagItem(item, true) then GameTooltip:SetBagItem(item.bag, item.slot)
    else GameTooltip:SetText("物品已被移动或数量变化", 1, 0.4, 0.3) end
    GameTooltip:Show()
end

function E:SwitchTab(tab)
    if self:Busy() then return end
    self.tab = tab; self.dirty = true
    if tab == "send" then self.readerIndex = nil else self.recipientOpen = false; self.bagOpen = false end
end

function E:RequestFriendsRefresh()
    if not ShowFriends then return end
    local now = GetTime()
    if now >= (self.nextFriendsQuery or 0) then
        self.nextFriendsQuery = now + (self.rosterThrottle or 8.0)
        ShowFriends()
    end
end

function E:RequestGuildRefresh()
    if not GuildRoster then return end
    local inGuild = (IsInGuild and IsInGuild()) or (GetGuildInfo and GetGuildInfo("player") ~= nil)
    if not inGuild then return end
    local now = GetTime()
    if now >= (self.nextGuildQuery or 0) then
        self.nextGuildQuery = now + (self.rosterThrottle or 8.0)
        GuildRoster()
    end
end

function E:SetRecipientSource(source)
    self.recipientSource = source or "friends"
    if self.settings then self.settings.recipientSource = self.recipientSource end
    self.recipientPage = 1
    if self.recipientSource == "friends" then self:RequestFriendsRefresh() end
    if self.recipientSource == "guild" then self:RequestGuildRefresh() end
    self.dirty = true
end

function E:OpenRecipientPicker(source)
    if self:Busy() then return end
    if self.recipientOpen and self.recipientSource == source then
        self.recipientOpen = false
        self.dirty = true
    else
        self.recipientOpen = true
        self.bagOpen = false
        self:SetRecipientSource(source or self.recipientSource or "friends")
    end
end

function E:GetRecipientEntries(source)
    local entries = {}
    local selfName = string.lower(UnitName("player") or "")
    if source == "recent" then
        for _, n in ipairs(self.settings and self.settings.recent or {}) do
            if n and n ~= "" and string.lower(n) ~= selfName then
                table.insert(entries, { name = n, online = true, kind = "recent" })
            end
        end
        return entries
    elseif source == "friends" then
        local count = GetNumFriends and GetNumFriends() or 0
        for i = 1, count do
            local fname, level, class, area, connected, status = GetFriendInfo(i)
            if fname and fname ~= "" and string.lower(fname) ~= selfName then
                table.insert(entries, {
                    name = fname, level = level, class = class, area = area,
                    online = not not connected, status = status, kind = "friends"
                })
            end
        end
    elseif source == "guild" then
        local inGuild = (IsInGuild and IsInGuild()) or (GetGuildInfo and GetGuildInfo("player") ~= nil)
        if inGuild and GetNumGuildMembers then
            local count = GetNumGuildMembers(true) or 0
            for i = 1, count do
                local gname, rank, _, level, class, zone, note, _, online, status = GetGuildRosterInfo(i)
                if gname and gname ~= "" and string.lower(gname) ~= selfName then
                    table.insert(entries, {
                        name = gname, rank = rank, level = level, class = class,
                        area = zone, note = note, online = not not online, status = status, kind = "guild"
                    })
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.online ~= b.online then return a.online end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return entries
end

function E:SavePosition()
    local point, relative, rp, x, y = self.ui.frame:GetPoint(1)
    if point and x and y then
        self.settings.position = { point = point, relativePoint = rp, x = x, y = y }
    end
end

function E:RestorePosition(reset)
    local f = self.ui.frame
    local sw, sh = GetScreenWidth() or 0, GetScreenHeight() or 0
    local scale = self.settings.scale or self.defaultScale
    if sw > 100 and sh > 100 then
        scale = math.min((sw - 24) / W, (sh - 24) / H, scale)
    end
    f:SetScale(math.max(0.4, scale))
    f:ClearAllPoints()
    local p = not reset and self.settings.position
    if type(p) == "table" and type(p.point) == "string" and type(p.relativePoint) == "string" and type(p.x) == "number" and type(p.y) == "number" then
        f:SetPoint(p.point, UIParent, p.relativePoint, p.x, p.y)
    else
        f:SetPoint("LEFT", UIParent, "LEFT", 0, 0)
    end
end

function E:ClearEscapeRegistration()
    if type(UISpecialFrames) ~= "table" then return end
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == "MailPostFrame" then
            table.remove(UISpecialFrames, i)
        end
    end
end

function E:RegisterEscape()
    if type(UISpecialFrames) ~= "table" then return end
    self:ClearEscapeRegistration()
    table.insert(UISpecialFrames, "MailPostFrame")
end

function E:HandleEscapeLayer()
    if not self.open or self.hidingOwn then return end
    local f = self.ui and self.ui.frame
    if not f then return end
    local function keepOpen()
        self.hidingOwn = true; f:Show(); self.hidingOwn = false
        self:RegisterEscape()
        self.dirty = true
    end
    if self.confirmAction then
        self.confirmAction = nil; self.ui.modal:Hide(); keepOpen(); return
    end
    if self.bagOpen then
        self.bagOpen = false; keepOpen(); return
    end
    if self.recipientOpen then
        self.recipientOpen = false; keepOpen(); return
    end
    if self.readerIndex then
        self.readerIndex = nil; keepOpen(); return
    end
    self:CloseMailbox()
end

function E:SetInputState(active)
    local ui = self.ui
    if not ui then return end
    active = not not (active and self.open and not self.nativeMode and ui.frame:IsVisible())
    for _, box in ipairs({ui.search, ui.to, ui.subject, ui.body, ui.gold, ui.silver, ui.copper}) do
        local on = not not (active and box:IsVisible() and (box ~= ui.search or not self.readerIndex))
        if box.mailPostInputEnabled ~= on then
            box:EnableMouse(on); box:EnableKeyboard(on)
            box.mailPostInputEnabled = on
        end
        if not on then box:ClearFocus() end
    end
end

-- ============================================================================
-- 构建主界面与各子面板
-- ============================================================================

function E:BuildUI()
    local ui = {}; self.ui = ui
    local f = place(CreateFrame("Frame", "MailPostFrame", UIParent), UIParent, 0, 0, W, H)
    ui.frame = f
    f:Hide(); f:SetFrameStrata("DIALOG"); f:SetFrameLevel(20); f:EnableMouse(true)
    f:SetMovable(true); f:SetClampedToScreen(true); f:SetToplevel(true)
    rect(f, -4, -4, W+8, H+8, {0, 0, 0}, 0.4)
    rect(f, 0, 0, W, H, C.panel, 0.98)
    border(f, W, H, C.line); rect(f, 1, 1, W-2, 2, {0.5, 0.42, 0.18})
    local header = place(CreateFrame("Frame", name("Header"), f), f, 2, 2, 152, 36)
    header:EnableMouse(true)
    header:SetScript("OnMouseDown", function(_, mouse) if (mouse or arg1) == "LeftButton" then f:StartMoving() end end)
    header:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); E:SavePosition() end)
    ui.title = text(header, 10, 2, 138, 32, "MailPost", 20, C.gold)
    local closeSize = self.isAndroid and 30 or 26
    ui.close = button(f, W-closeSize-10, self.isAndroid and 6 or 8, closeSize, closeSize, "X", function() E:CloseMailbox() end)
    ui.close.label:SetTextColor(unpack(C.red))
    ui.inboxTab = button(f, 162, 8, 68, 26, "收件箱", function() E:SwitchTab("inbox") end, true)
    ui.sendTab = button(f, 236, 8, 68, 26, "发邮件", function() E:SwitchTab("send") end)
    ui.balance = text(f, 314, 8, 190, 26, "", 12, C.gold, "RIGHT")
    ui.native = button(f, 516, 8, 78, 26, "原生界面", function() E:NativeMailbox() end)
    ui.inboxPanel = place(CreateFrame("Frame", name("InboxPanel"), f), f, 10, 44, 620, 426)
    ui.sendPanel = place(CreateFrame("Frame", name("SendPanel"), f), f, 10, 44, 620, 426)
    self:BuildInbox(ui.inboxPanel)
    self:BuildSend(ui.sendPanel)
    ui.progressBG = rect(f, 10, 470, W-20, 2, C.line)
    ui.progress = {}
    for i = 1, 21 do
        ui.progress[i] = rect(f, 10+(i-1)*(W-20)/21, 470, (W-20)/21, 2, C.gold, 0.8, "ARTWORK")
    end
    ui.status = text(f, 10, 478, 538, 20, "", 11, C.muted)
    ui.stop = button(f, 556, 477, 74, 24, "停止", function() E:Stop("已被你手动停止，已完成的操作无法撤销。") end)
    ui.footer = text(f, 10, 502, 620, 14, "/mailpost debug 日志     /mailpost help 帮助", 10, C.muted, "CENTER")
    f:SetScript("OnHide", function() if E.open and not E.hidingOwn then E:HandleEscapeLayer() end end)
    self:ClearEscapeRegistration()
    self.scanOwner = CreateFrame("Frame", "MailPostScanOwner", UIParent); self.scanOwner:Hide()
    local okTip, tip = pcall(CreateFrame, "GameTooltip", "MailPostScanTooltip", self.scanOwner, "GameTooltipTemplate")
    self.scanTooltip = okTip and tip or CreateFrame("GameTooltip", "MailPostScanTooltip", self.scanOwner)
    self.scanTooltip:Hide()
    self:BuildConfirmation()
    self:RestorePosition()
    self:SetInputState(false)
end

function E:BuildInbox(p)
    local ui = self.ui
    ui.search = edit(p, 0, 0, 296, 28, 100)
    ui.searchHint = text(ui.search, 9, 0, 278, 28, "搜索发件人、主题、物品...", 12, C.muted)
    ui.filterButtons = {}
    local filters = {
        { key = "all", label = "全部", x = 302, w = 44 },
        { key = "item", label = "附件", x = 350, w = 44 },
        { key = "money", label = "金币", x = 398, w = 44 },
        { key = "cod", label = "COD", x = 446, w = 46 },
    }
    for _, def in ipairs(filters) do
        local key = def.key
        local fb = button(p, def.x, 0, def.w, 28, def.label, function()
            if not E:Busy() then E.inboxFilter = key; E.page = 1; E.dirty = true end
        end)
        ui.filterButtons[key] = fb
    end
    ui.refresh = button(p, 500, 0, 120, 28, "刷新邮箱", function() if not E:Busy() then CheckInbox(); E:SetStatus("已请求刷新收件箱（客户端缓存限制：60 秒一次）。") end end)
    rect(p, 0, 36, 620, 290, {0.015, 0.015, 0.018})
    rect(p, 0, 36, 620, 24, {0.17, 0.17, 0.19})
    text(p, 28, 36, 342, 24, "物品 / 主题", 11, C.muted)
    text(p, 384, 36, 76, 24, "剩余时间", 11, C.muted)
    text(p, 474, 36, 134, 24, "金币 / COD", 11, C.muted, "RIGHT")
    rect(p, 376, 36, 1, 290, C.line); rect(p, 466, 36, 1, 290, C.line)
    ui.rows = {}
    for n = 1, 11 do
        local row = button(p, 0, 62+(n-1)*24, 620, 24, "", function() end)
        row.fill:SetTexture(0.025, 0.025, 0.03, 1)
        for _, edge in ipairs(row.edges) do edge:Hide() end
        rect(row, 376, 0, 1, 24, C.line); rect(row, 466, 0, 1, 24, C.line)
        local chkSize = self.isAndroid and 20 or 16
        local chkY = self.isAndroid and 2 or 4
        row.check = button(row, 3, chkY, chkSize, chkSize, "", function()
            if not E:Busy() and row.index then E.selected[row.index] = not E.selected[row.index]; E.dirty = true end
        end)
        row.subject = text(row, 28, 0, 340, 24, "", 12, C.text)
        row.amount = text(row, 474, 0, 134, 24, "", 11, C.green, "RIGHT")
        row.days = text(row, 384, 0, 76, 24, "", 11, C.green)
        row:SetScript("OnClick", function() if row.index then E:ReadLetter(row.index) end end)
        row:SetScript("OnEnter", function()
            local m = row.index and E.inbox[row.index]
            if not m or not GameTooltip then return end
            row.fill:SetTexture(0.13, 0.13, 0.15, 1)
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            if m.hasItem then GameTooltip:SetInboxItem(row.index) else GameTooltip:SetText(E.Display(m.subject)) end
            GameTooltip:AddLine("类型：" .. E.Display(m.categoryDetail), 1, 0.82, 0.22)
            GameTooltip:AddLine("发件人：" .. E.Display(m.sender), 0.8, 0.8, 0.8)
            GameTooltip:AddLine(E.Display(m.subject), 0.8, 0.8, 0.8)
            if m.money > 0 then GameTooltip:AddLine("附带金币：" .. E.Money(m.money), 1, 0.83, 0.26) end
            if m.cod > 0 then GameTooltip:AddLine("货到付款：" .. E.Money(m.cod), 1, 0.4, 0.35) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() row.fill:SetTexture(0.025, 0.025, 0.03, 1); if GameTooltip then GameTooltip:Hide() end end)
        ui.rows[n] = row
    end
    ui.empty = text(p, 20, 166, 580, 44, "你的收件箱是空的。", 14, C.muted, "CENTER")
    ui.summary = text(p, 0, 330, 620, 22, "", 11, C.muted, "CENTER")
    ui.selectAll = button(p, 0, 360, 96, 26, "全选本页", function()
        if E:Busy() then return end
        local all = true
        for _, row in ipairs(ui.rows) do if row.index and not E.selected[row.index] then all = false end end
        for _, row in ipairs(ui.rows) do if row.index then E.selected[row.index] = not all end end
        E.dirty = true
    end)
    ui.prev = button(p, 104, 360, 26, 26, "<", function() E.page = math.max(1, E.page-1); E.dirty = true end)
    ui.pageLabel = text(p, 134, 360, 130, 26, "", 11, C.muted, "CENTER")
    ui.next = button(p, 268, 360, 26, 26, ">", function() E.page = E.page+1; E.dirty = true end)
    ui.collect = button(p, 306, 360, 156, 26, "收取选中", function() E:StartCollect(false, E.cleanup) end)
    ui.cleanup = button(p, 470, 360, 150, 26, "[ ] 删除空信", function()
        if not E:Busy() then
            E.cleanup = not E.cleanup
            if E.settings then E.settings.cleanup = E.cleanup end
            E.dirty = true
        end
    end)
    ui.collectAll = button(p, 0, 396, 620, 30, "全部收取（自动跳过 COD 货到付款）", function() E:StartCollect(true, E.cleanup) end, true)
    ui.reader = place(CreateFrame("Frame", name("Reader"), p), p, 0, 0, 620, 426)
    local r = ui.reader
    r:SetFrameLevel(50); r:EnableMouse(true)
    rect(r, 0, 0, 620, 426, C.panel)
    ui.readerBack = button(r, 0, 0, 100, 28, "< 返回列表", function() if not E:Busy() then E.readerIndex = nil; E.dirty = true end end)
    ui.readerTitle = text(r, 112, 0, 508, 28, "", 14, C.gold)
    ui.readerSender = text(r, 0, 38, 620, 22, "", 12, C.text)
    ui.readerAttachment = icon(r, 0, 64, 54, function() E:SingleAction("item") end)
    local attachmentLeave = ui.readerAttachment:GetScript("OnLeave")
    ui.readerAttachment:SetScript("OnEnter", function(slot)
        local m = E.readerIndex and E.inbox[E.readerIndex]
        if not m or m.key ~= E.readerKey or not m.hasItem or not GameTooltip then return end
        slot.fill:SetTexture(0.3, 0.3, 0.33, 1)
        GameTooltip:SetOwner(slot, "ANCHOR_RIGHT")
        GameTooltip:SetInboxItem(E.readerIndex)
        GameTooltip:AddLine(m.cod > 0 and "点击确认并支付 COD 取件。" or "点击取出该物品。", 1, 0.82, 0.22)
        GameTooltip:Show()
    end)
    ui.readerAttachment:SetScript("OnLeave", attachmentLeave)
    ui.readerItemName = text(r, 66, 64, 554, 26, "", 13, C.gold)
    ui.readerNote = text(r, 66, 92, 554, 22, "", 11, C.muted)
    ui.readerPlainNote = text(r, 0, 64, 620, 54, "", 11, C.muted)
    rect(r, 0, 126, 620, 172, {0.04, 0.04, 0.045})
    ui.bodyLines = {}
    for i = 1, 8 do ui.bodyLines[i] = text(r, 10, 131+(i-1)*20, 600, 20, "", 12, C.text) end
    ui.bodyPageLabel = text(r, 38, 308, 544, 24, "", 11, C.muted, "CENTER")
    ui.bodyPrev = button(r, 0, 308, 28, 24, "<", function() E.bodyPage = math.max(1, (E.bodyPage or 1)-1); E.dirty = true end)
    ui.bodyNext = button(r, 592, 308, 28, 24, ">", function() E.bodyPage = (E.bodyPage or 1)+1; E.dirty = true end)
    ui.takeItem = button(r, 0, 350, 124, 28, "取出物品", function() E:SingleAction("item") end, true)
    ui.takeMoney = button(r, 132, 350, 124, 28, "取出金币", function() E:SingleAction("money") end)
    ui.reply = button(r, 264, 350, 112, 28, "回复", function()
        if E:Busy() then return end
        local m = E.inbox[E.readerIndex or 0]
        if m and m.key == E.readerKey and m.reply and m.sender ~= "" then
            E:SwitchTab("send"); ui.to:SetText(m.sender); ui.subject:SetText(E.Clip("Re: " .. m.subject, 64)); ui.body:SetFocus()
        end
    end)
    ui.returnMail = button(r, 384, 350, 112, 28, "退回", function() E:SingleAction("return") end)
    ui.delete = button(r, 504, 350, 116, 28, "删除", function() E:SingleAction("delete") end)
    ui.copy = button(r, 0, 396, 620, 30, "将信件保存为背包物品", function() E:SingleAction("copy") end)
    r:Hide()
end

function E:BuildSend(p)
    local ui = self.ui
    text(p, 0, 0, 58, 28, "收件人", 12, C.muted)
    ui.to = edit(p, 60, 0, 316, 28, 48)
    ui.recent = button(p, 382, 0, 74, 28, "最近", function() E:OpenRecipientPicker("recent") end)
    ui.friends = button(p, 462, 0, 74, 28, "好友", function() E:OpenRecipientPicker("friends") end)
    ui.guild = button(p, 542, 0, 78, 28, "公会", function() E:OpenRecipientPicker("guild") end)
    text(p, 0, 36, 58, 28, "主题", 12, C.muted)
    ui.subject = edit(p, 60, 36, 560, 28, 64)
    ui.subjectHint = text(p, 60, 67, 560, 18, "", 11, C.muted)
    text(p, 0, 90, 152, 20, "附件队列", 12, C.gold)
    ui.attachmentCount = text(p, 160, 90, 156, 20, "0 / 21 组", 11, C.muted, "RIGHT")
    ui.slots = {}
    for i = 1, 21 do
        local index = i
        local b = icon(p, ((i-1)%7)*46, 114+math.floor((i-1)/7)*46, 40, function()
            if CursorHasItem() then E:DropAttachment() else E:RemoveAttachment(index) end
        end)
        b:SetScript("OnReceiveDrag", function() E:DropAttachment() end)
        b:SetScript("OnEnter", function() E:TooltipBag(b, E.attachments[index]) end)
        ui.slots[i] = b
    end
    text(p, 0, 252, 620, 20, "每组物品单独发一封信；右键点击或拖入背包物品加入，点击队列图标可移除。", 11, C.muted)
    text(p, 340, 90, 280, 20, "信件正文", 12, C.gold)
    local scroll = place(CreateFrame("ScrollFrame", name("BodyScroll"), p), p, 340, 114, 280, 132)
    ui.bodyScroll = scroll
    rect(scroll, 0, 0, 280, 132, {0.055, 0.055, 0.06}); border(scroll, 280, 132, C.line)
    ui.body = edit(scroll, 0, 0, 276, 132, 5000, true)
    ui.bodyMeasure = text(scroll, 0, 0, 260, 20, "", 12, C.text); ui.bodyMeasure:Hide()
    ui.bodyScrollMax = 0
    scroll:SetScrollChild(ui.body); scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        scroll:SetVerticalScroll(math.max(0, math.min(ui.bodyScrollMax, scroll:GetVerticalScroll() - (delta or arg1 or 0)*32)))
    end)
    ui.body:SetScript("OnCursorChanged", function(_, x, y, width, height)
        y = math.abs(tonumber(y) or 0); height = tonumber(height) or 16
        local current = scroll:GetVerticalScroll()
        if y < current then scroll:SetVerticalScroll(y)
        elseif y + height > current + 128 then scroll:SetVerticalScroll(math.min(ui.bodyScrollMax, y + height - 128)) end
    end)
    ui.send = button(p, 0, 386, 620, 40, "核对并发送", function()
        local amount, why = E.Amount(ui.gold:GetText(), ui.silver:GetText(), ui.copper:GetText())
        if not amount then E:SetStatus(why, true); return end
        E:StartSend({ to = ui.to:GetText(), subject = ui.subject:GetText(), body = ui.body:GetText(), amount = amount, cod = E.cod })
    end, true)
    ui.clear = button(p, 132, 344, 120, 30, "清空草稿", function()
        if E:Busy() then return end
        E:Confirm("清空草稿？", "确定清空已队列的附件和信件内容？\n背包中的物品不会被删除。", function() E:ClearComposer(); E:SetStatus("草稿已清空。") end)
    end)
    ui.postage = text(p, 264, 344, 356, 30, "", 12, C.muted, "RIGHT")
    ui.cod = button(p, 0, 282, 120, 28, "[ ] 货到付款", function()
        if E:Busy() then return end
        if not E.cod and #E.attachments > 1 then
            E:SetStatus("货到付款每次仅支持 1 组物品，请先移除多余附件。", true)
            return
        end
        E.cod = not E.cod; E.dirty = true
    end)
    text(p, 140, 282, 40, 28, "金", 11, C.gold)
    ui.gold = edit(p, 188, 282, 112, 28, 6)
    text(p, 320, 282, 44, 28, "银", 11, C.muted)
    ui.silver = edit(p, 372, 282, 68, 28, 2)
    text(p, 460, 282, 64, 28, "铜", 11, C.muted)
    ui.copper = edit(p, 532, 282, 88, 28, 2)
    ui.gold:SetTextInsets(4, 4, 5, 5)
    ui.silver:SetTextInsets(3, 3, 5, 5); ui.copper:SetTextInsets(3, 3, 5, 5)
    ui.moneyNote = text(p, 0, 314, 620, 20, "货到付款仅限 1 组物品；附带金币仅随第一封邮件寄出。", 11, C.muted)
    ui.addItems = button(p, 0, 344, 120, 30, "添加物品", function()
        if not E:Busy() then
            E.bagOpen = not E.bagOpen
            if E.bagOpen then E.recipientOpen = false end
            E.dirty = true
        end
    end)
    local inputs = { ui.to, ui.subject, ui.body, ui.gold, ui.silver, ui.copper }
    for i, box in ipairs(inputs) do
        local index = i
        box:SetScript("OnTabPressed", function()
            box:ClearFocus()
            local nextIndex = IsShiftKeyDown() and ((index-2)%#inputs)+1 or index%#inputs+1
            inputs[nextIndex]:SetFocus()
        end)
        if box ~= ui.body then box:SetScript("OnEnterPressed", function() box:ClearFocus(); inputs[index%#inputs+1]:SetFocus() end) end
    end
    self:BuildBagPicker(p)
    self:BuildRecipientPicker(p)
end

function E:BuildBagPicker(parent)
    local ui = self.ui
    local p = place(CreateFrame("Frame", name("BagPicker"), parent), parent, 0, 78, 620, 348)
    ui.bagPicker = p; p:SetFrameLevel(60); p:EnableMouse(true)
    rect(p, 0, 0, 620, 348, C.panel); border(p, 620, 348, C.line)
    text(p, 14, 10, 540, 25, "背包物品  /  点击加入队列，Shift+点击添加同名全部", 13, C.gold)
    button(p, 578, 10, 28, 25, "X", function() E.bagOpen = false; E.dirty = true end)
    ui.bagSlots = {}
    for i = 1, 32 do
        local b
        b = icon(p, 14+((i-1)%8)*75, 49+math.floor((i-1)/8)*60, 50, function()
            if b.item then
                if IsShiftKeyDown() then E:AddSameNameAttachments(b.item.bag, b.item.slot)
                else E:AddAttachment(b.item.bag, b.item.slot) end
            end
        end)
        b:SetScript("OnEnter", function() E:TooltipBag(b, b.item) end)
        ui.bagSlots[i] = b
    end
    ui.bagPrev = button(p, 14, 307, 34, 26, "<", function() E.bagPage = math.max(1, E.bagPage-1); E.dirty = true end)
    ui.bagNext = button(p, 572, 307, 34, 26, ">", function() E.bagPage = E.bagPage+1; E.dirty = true end)
    ui.bagPageLabel = text(p, 61, 307, 498, 26, "", 11, C.muted, "CENTER")
end

function E:BuildRecipientPicker(parent)
    local ui = self.ui
    local p = place(CreateFrame("Frame", name("RecipientPicker"), parent), parent, 0, 78, 620, 348)
    ui.recipientPicker = p; p:SetFrameLevel(60); p:EnableMouse(true)
    rect(p, 0, 0, 620, 348, C.panel); border(p, 620, 348, C.line)
    ui.recipientTitle = text(p, 14, 10, 250, 25, "选择收件人", 13, C.gold)
    ui.recTabRecent = button(p, 280, 10, 88, 25, "最近联系", function() E:SetRecipientSource("recent") end)
    ui.recTabFriends = button(p, 374, 10, 88, 25, "好友列表", function() E:SetRecipientSource("friends") end)
    ui.recTabGuild = button(p, 468, 10, 88, 25, "公会成员", function() E:SetRecipientSource("guild") end)
    button(p, 578, 10, 28, 25, "X", function() E.recipientOpen = false; E.dirty = true end)
    ui.recipientButtons = {}
    for i = 1, 24 do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local b
        b = button(p, 14 + col * 200, 46 + row * 31, 192, 26, "", function()
            if b.entry then
                ui.to:SetText(b.entry.name)
                E.recipientOpen = false
                E:SetStatus("已选择收件人：" .. E.Display(b.entry.name))
                E.dirty = true
                ui.subject:SetFocus()
            end
        end)
        b.label = text(b, 8, 0, 176, 26, "", 12, C.text, "LEFT")
        b:SetScript("OnEnter", function()
            if b:IsEnabled() == 1 then b.fill:SetTexture(0.3, 0.3, 0.33, 1) end
            if b.entry and GameTooltip then
                local e = b.entry
                GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
                GameTooltip:SetText(E.Display(e.name), 1, 0.82, 0.22)
                if e.kind == "recent" then
                    GameTooltip:AddLine("最近成功发送过邮件的收件人", 0.8, 0.8, 0.8)
                else
                    local statusText = e.online and "在线" or "离线"
                    if e.level and e.class then
                        GameTooltip:AddLine(string.format("%d级 %s（%s）", e.level, E.Display(e.class), statusText), 0.9, 0.9, 0.9)
                    else
                        GameTooltip:AddLine(statusText, 0.9, 0.9, 0.9)
                    end
                    if e.rank and e.rank ~= "" then GameTooltip:AddLine("会阶：" .. E.Display(e.rank), 0.75, 0.75, 0.75) end
                    if e.area and e.area ~= "" then GameTooltip:AddLine("位置：" .. E.Display(e.area), 0.75, 0.75, 0.75) end
                    if e.note and e.note ~= "" then GameTooltip:AddLine("备注：" .. E.Display(e.note), 0.65, 0.85, 0.65) end
                end
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function()
            local v = b.accent and 0.24 or 0.16
            b.fill:SetTexture(v, v, v+0.02, 1)
            if GameTooltip then GameTooltip:Hide() end
        end)
        ui.recipientButtons[i] = b
    end
    ui.recipientEmpty = text(p, 20, 155, 580, 40, "", 13, C.muted, "CENTER")
    ui.recipientPrev = button(p, 14, 307, 34, 26, "<", function() E.recipientPage = math.max(1, (E.recipientPage or 1)-1); E.dirty = true end)
    ui.recipientNext = button(p, 572, 307, 34, 26, ">", function() E.recipientPage = (E.recipientPage or 1)+1; E.dirty = true end)
    ui.recipientPageLabel = text(p, 61, 307, 498, 26, "", 11, C.muted, "CENTER")
    p:Hide()
end

function E:BuildConfirmation()
    local ui = self.ui
    local shade = place(CreateFrame("Frame", name("Modal"), ui.frame), ui.frame, 0, 0, W, H)
    ui.modal = shade; shade:SetFrameLevel(100); shade:EnableMouse(true)
    rect(shade, 0, 0, W, H, {0, 0, 0}, 0.78)
    local p = place(CreateFrame("Frame", name("Dialog"), shade), shade, 40, 98, 560, 312)
    rect(p, 0, 0, 560, 312, C.panel); border(p, 560, 312, C.line)
    ui.modalTitle = text(p, 22, 16, 516, 32, "", 18, C.gold)
    ui.modalLines = {}
    for i = 1, 9 do ui.modalLines[i] = text(p, 22, 62+(i-1)*20, 516, 20, "", 12, C.text) end
    ui.confirm = button(p, 306, 260, 110, 30, "确认", function()
        local action = E.confirmAction
        E.confirmAction = nil; shade:Hide()
        if action and E.open then action() end
        E.dirty = true
    end, true)
    ui.cancel = button(p, 428, 260, 110, 30, "取消", function() E.confirmAction = nil; shade:Hide(); E.dirty = true end)
    shade:Hide()
end

-- ============================================================================
-- 文本换行、确认弹窗与草稿清理
-- ============================================================================

function E:Wrap(value, measure, width)
    measure = measure.raw or measure
    local result = {}
    value = self.Display(value):gsub("\r", "")
    for paragraph in (value .. "\n"):gmatch("(.-)\n") do
        local current = ""
        for word in paragraph:gmatch("%S+") do
            measure:SetText(current == "" and word or current .. " " .. word)
            if measure:GetStringWidth() > width and current ~= "" then table.insert(result, current); current = "" end
            while #word > 0 do
                measure:SetText(word)
                if measure:GetStringWidth() <= width then break end
                local part = word
                repeat part = self.Clip(part, #part-1); measure:SetText(part) until #part == 0 or measure:GetStringWidth() <= width
                if part == "" then break end
                table.insert(result, part); word = word:sub(#part+1)
            end
            if word ~= "" then current = current == "" and word or current .. " " .. word end
        end
        table.insert(result, current)
    end
    return result
end

function E:Confirm(title, message, action)
    if self.confirmAction or self.job then return end
    local lines = self:Wrap(message, self.ui.modalLines[1], 516)
    if #lines > #self.ui.modalLines then self:SetStatus("确认文本过长，无法安全显示，请使用原生邮箱处理此邮件。", true); return end
    self.confirmAction = action
    self.ui.modalTitle:SetText(title)
    for i, line in ipairs(self.ui.modalLines) do line:SetText(lines[i] or "") end
    self.ui.modal:Show(); self.dirty = true
end

function E:ClearComposer()
    self.attachments, self.cod, self.bagOpen, self.recipientOpen = {}, false, false, false
    for _, box in ipairs({ self.ui.to, self.ui.subject, self.ui.body, self.ui.gold, self.ui.silver, self.ui.copper }) do box:SetText(""); box:ClearFocus() end
    self.ui.bodyScroll:SetVerticalScroll(0)
    self.dirty = true
end

-- ============================================================================
-- 界面渲染
-- ============================================================================

function E:RenderReader()
    local ui = self.ui
    local m = self.readerIndex and self.inbox[self.readerIndex]
    if m and m.key ~= self.readerKey then m = nil end
    local idle = self.open and not self:Busy()
    if m then ui.reader:Show() else ui.reader:Hide() end
    enabled(ui.readerBack, idle)
    fit(ui.readerTitle, m and (self.MailCategoryPrefix(m, true) .. m.subject) or "", 508)
    fit(ui.readerSender, m and ("发件人：" .. (m.sender ~= "" and m.sender or "未知发件人")) or "", 620)
    if m and m.hasItem then
        ui.readerAttachment:Show(); ui.readerItemName:Show(); ui.readerNote:Show(); ui.readerPlainNote:Hide()
        setIcon(ui.readerAttachment, m)
        ui.readerItemName:SetText(m.itemName ~= "" and m.itemName or "正在加载物品信息...")
        local details = m.count > 0 and ("数量：" .. m.count) or "附件缓存加载中"
        if m.cod > 0 then details = details .. "  |  货到付款：" .. self.Money(m.cod)
        elseif m.money > 0 then details = details .. "  |  金币：" .. self.Money(m.money) end
        ui.readerNote:SetText(details .. "  |  点击图标即可取出。")
    else
        ui.readerAttachment:Hide(); ui.readerItemName:Hide(); ui.readerNote:Hide(); ui.readerPlainNote:Show()
        ui.readerPlainNote:SetText(m and (m.money > 0 and ("无物品附件  |  金币：" .. self.Money(m.money)) or "无物品附件。") or "")
    end
    if m and self.readerNeedsRefresh then
        self.readerNeedsRefresh = nil
        local body, _, copy, invoice = GetInboxText(self.readerIndex)
        self.readerBody = body or self.readerBody; self.canCopy, self.isInvoice = copy, invoice
        self.readerLines = self:Wrap(self.readerBody, ui.bodyLines[1], 600)
        if invoice then
            local kind, itemName, playerName, bid, buyout, deposit, fee = GetInboxInvoiceInfo(self.readerIndex)
            if kind then
                self.readerLines = self:Wrap((body or "") .. "\n\n拍卖单据（" .. kind .. "）：" .. (itemName or "") .. "\n" .. (playerName or "") .. "\n竞拍价：" .. self.Money(bid) .. "\n一口价：" .. self.Money(buyout) .. "\n保证金：" .. self.Money(deposit) .. "\n手续费：" .. self.Money(fee), ui.bodyLines[1], 600)
            end
        end
    end
    local lines = m and self.readerLines or {}
    local perPage = #ui.bodyLines
    local pages = math.max(1, math.ceil(#lines/perPage))
    self.bodyPage = math.min(self.bodyPage or 1, pages)
    for i, line in ipairs(ui.bodyLines) do line:SetText(lines[(self.bodyPage-1)*perPage+i] or "") end
    ui.bodyPageLabel:SetText(m and string.format("正文 第 %d / %d 页", self.bodyPage, pages) or "")
    enabled(ui.bodyPrev, m and self.bodyPage > 1); enabled(ui.bodyNext, m and self.bodyPage < pages)
    ui.takeItem.label:SetText(m and m.cod > 0 and "支付 COD..." or "取出物品")
    enabled(ui.readerAttachment, idle and m and m.hasItem)
    enabled(ui.takeItem, idle and m and m.hasItem)
    enabled(ui.takeMoney, idle and m and m.money > 0)
    enabled(ui.reply, idle and m and m.reply and m.sender ~= "")
    enabled(ui.returnMail, idle and m and m.reply and not m.returned and not m.gm and (m.hasItem or m.money > 0))
    enabled(ui.delete, idle and m and not m.hasItem and m.money == 0 and m.cod == 0 and InboxItemCanDelete(self.readerIndex))
    enabled(ui.copy, idle and m and self.canCopy and not m.copied)
end

function E:Render()
    local ui, idle = self.ui, self.open and not self:Busy()
    local body = ui.body:GetText()
    if body ~= ui.lastBody then
        ui.lastBody = body
        local lines = self:Wrap(self.Clip(body, 5000), ui.bodyMeasure, 260)
        local height = math.max(132, #lines * 20 + 20)
        ui.body:SetHeight(height); ui.bodyScrollMax = height - 132
        if ui.bodyScroll.UpdateScrollChildRect then ui.bodyScroll:UpdateScrollChildRect() end
        ui.bodyScroll:SetVerticalScroll(math.min(ui.bodyScrollMax, ui.bodyScroll:GetVerticalScroll()))
    end
    ui.balance:SetText(self.Money(GetMoney()))
    fit(ui.status, self.status, 538)
    setAccent(ui.inboxTab, self.tab == "inbox")
    setAccent(ui.sendTab, self.tab == "send")
    enabled(ui.stop, self.job ~= nil); enabled(ui.inboxTab, not self:Busy()); enabled(ui.sendTab, not self:Busy())
    enabled(ui.native, idle)
    if self.tab == "inbox" then ui.inboxPanel:Show(); ui.sendPanel:Hide() else ui.inboxPanel:Hide(); ui.sendPanel:Show() end
    self:SetInputState(idle)
    local unread, coins, chosen, stacks = 0, 0, 0, 0
    for i, m in ipairs(self.inbox) do
        if not m.read then unread = unread + 1 end
        coins = coins + m.money
        if m.hasItem then stacks = stacks + 1 end
        if self.selected[i] then chosen = chosen+1 end
    end
    local filter = self.inboxFilter or "all"
    for key, fb in pairs(ui.filterButtons) do
        setAccent(fb, key == filter)
        enabled(fb, idle)
    end
    local matches, query = {}, string.lower(self.Trim(ui.search:GetText()))
    for i, m in ipairs(self.inbox) do
        local passFilter = (filter == "all")
            or (filter == "item" and m.hasItem)
            or (filter == "money" and m.money > 0)
            or (filter == "cod" and m.cod > 0)
        if passFilter and (query == "" or string.find(string.lower(m.sender .. " " .. m.subject .. " " .. m.itemName .. " " .. m.category .. " " .. m.categoryDetail), query, 1, true)) then
            table.insert(matches, i)
        end
    end
    if query == "" then ui.searchHint:Show() else ui.searchHint:Hide() end
    ui.summary:SetText(string.format("显示 %d / %d 封  |  %d 未读  |  %d 组物品  |  总金币：%s", #matches, #self.inbox, unread, stacks, self.Money(coins)))
    local rowsPerPage = #ui.rows
    local pages = math.max(1, math.ceil(#matches/rowsPerPage)); self.page = math.max(1, math.min(self.page, pages))
    for n, row in ipairs(ui.rows) do
        local index = matches[(self.page-1)*rowsPerPage+n]; local m = index and self.inbox[index]
        row.index = index
        if m then
            row:Show()
            local itemTitle = m.hasItem and m.itemName ~= ""
            local title = itemTitle and (m.itemName .. (m.count > 1 and " (" .. m.count .. ")" or "")) or m.subject
            row.subject:SetText((m.read and "" or "* ") .. self.MailCategoryPrefix(m, not itemTitle) .. title)
            row.check.label:SetText(self.selected[index] and "x" or "")
            local amount = m.cod > 0 and ("COD " .. self.Money(m.cod)) or m.money > 0 and self.Money(m.money) or ""
            row.amount:SetText(amount); row.amount:SetTextColor(unpack(m.cod > 0 and C.red or C.green))
            row.days:SetText(m.days < 1 and "< 1 天" or string.format("%d 天", math.ceil(m.days)))
            row.days:SetTextColor(unpack(m.days < 3 and C.red or C.green))
            enabled(row.check, idle)
        else row:Hide() end
    end
    if #matches == 0 then ui.empty:Show(); ui.empty:SetText(query == "" and "你的收件箱是空的。" or "没有匹配的邮件。") else ui.empty:Hide() end
    ui.pageLabel:SetText(string.format("%d/%d 页 | 已选 %d", self.page, pages, chosen))
    enabled(ui.prev, self.page > 1); enabled(ui.next, self.page < pages)
    enabled(ui.refresh, idle); enabled(ui.selectAll, idle and #matches > 0)
    enabled(ui.collect, idle and chosen > 0); enabled(ui.collectAll, idle and #self.inbox > 0)
    enabled(ui.cleanup, idle); ui.cleanup.label:SetText((self.cleanup and "[x]" or "[ ]") .. " 删除空信")
    self:RenderReader()
    local first = self.attachments[1]
    local rawSubject = self.Trim(ui.subject:GetText())
    local subjectBytes = #rawSubject
    if rawSubject == "" then
        ui.subjectHint:SetText("自动主题：" .. (first and first.name or "[无主题]") .. "  |  上限 64 字节（中文约 21 字）")
        ui.subjectHint:SetTextColor(unpack(C.muted))
    else
        ui.subjectHint:SetText(string.format("%d / 64 字节  |  多组物品将自动编号分封发送", subjectBytes))
        ui.subjectHint:SetTextColor(unpack(subjectBytes > 56 and C.red or C.muted))
    end
    ui.attachmentCount:SetText(#self.attachments .. " / 21 组")
    for i, b in ipairs(ui.slots) do
        local item = self.attachments[i]; setIcon(b, item)
        if item then
            local valid = self:SameBagItem(item, true)
            b.image:SetDesaturated(not valid)
            if not valid then tint(b.edges, unpack(C.red)) end
        end
    end
    ui.cod.label:SetText((self.cod and "[x]" or "[ ]") .. " 货到付款")
    enabled(ui.send, idle); enabled(ui.clear, idle); enabled(ui.addItems, idle); enabled(ui.cod, idle)
    enabled(ui.recent, idle); enabled(ui.friends, idle); enabled(ui.guild, idle)
    ui.postage:SetText("邮资：" .. self.Money(GetSendMailPrice()*math.max(1, #self.attachments)))
    if self.bagOpen and self.tab == "send" and idle then
        ui.bagPicker:Show()
        if self.bagCacheDirty or not self.bagCache then
            local items = {}
            for bag = 0, 4 do for slot = 1, GetContainerNumSlots(bag) do
                local item = self:BagItem(bag, slot); if item then table.insert(items, item) end
            end end
            self.bagCache = items
            self.bagCacheDirty = false
        end
        local items = self.bagCache
        local bagPages = math.max(1, math.ceil(#items/32)); self.bagPage = math.max(1, math.min(self.bagPage, bagPages))
        for i, b in ipairs(ui.bagSlots) do
            b.item = items[(self.bagPage-1)*32+i]; setIcon(b, b.item)
            if b.item then b.image:SetDesaturated(self:Reserved(b.item.bag, b.item.slot) or b.item.locked) end
        end
        enabled(ui.bagPrev, self.bagPage > 1); enabled(ui.bagNext, self.bagPage < bagPages)
        ui.bagPageLabel:SetText(string.format("第 %d / %d 页   -   已队列 %d 组物品", self.bagPage, bagPages, #self.attachments))
    else ui.bagPicker:Hide() end
    if self.recipientOpen and self.tab == "send" and idle then
        ui.recipientPicker:Show()
        local src = self.recipientSource or "friends"
        setAccent(ui.recTabRecent, src == "recent")
        setAccent(ui.recTabFriends, src == "friends")
        setAccent(ui.recTabGuild, src == "guild")
        enabled(ui.recTabRecent, true); enabled(ui.recTabFriends, true); enabled(ui.recTabGuild, true)
        local entries = self:GetRecipientEntries(src)
        local recPages = math.max(1, math.ceil(#entries/24))
        self.recipientPage = math.max(1, math.min(self.recipientPage or 1, recPages))
        for i, b in ipairs(ui.recipientButtons) do
            local entry = entries[(self.recipientPage-1)*24+i]
            b.entry = entry
            if entry then
                b:Show()
                local tag = entry.kind ~= "recent" and (entry.online and "[在线] " or "[离线] ") or ""
                b.label:SetText(tag .. entry.name)
                b:Enable()
                b.label:SetTextColor(unpack(entry.online and C.text or C.muted))
            else
                b:Hide()
            end
        end
        if #entries == 0 then
            ui.recipientEmpty:Show()
            if src == "recent" then
                ui.recipientEmpty:SetText("暂无最近收件人记录，成功发送邮件后会自动保存在这里。")
            elseif src == "friends" then
                ui.recipientEmpty:SetText("好友列表为空或正在加载中。")
            else
                local inGuild = (IsInGuild and IsInGuild()) or (GetGuildInfo and GetGuildInfo("player") ~= nil)
                ui.recipientEmpty:SetText(inGuild and "公会成员列表正在加载中，或暂无其他成员。" or "你当前未加入任何公会。")
            end
        else
            ui.recipientEmpty:Hide()
        end
        enabled(ui.recipientPrev, self.recipientPage > 1)
        enabled(ui.recipientNext, self.recipientPage < recPages)
        ui.recipientPageLabel:SetText(string.format("第 %d / %d 页   -   共 %d 人", self.recipientPage, recPages, #entries))
    else ui.recipientPicker:Hide() end
    local job = self.job
    local completed = job and math.floor(21*(job.confirmed or job.pos-1)/math.max(1, job.total)) or 0
    for i, segment in ipairs(ui.progress) do if i <= completed then segment:Show() else segment:Hide() end end
end
