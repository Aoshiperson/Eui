-- DPSMate_UI.lua
-- Restores classic DPSMate UI behaviors in pure Lua 5.1 (zero XML, zero Ace/Dewdrop, zero ScrollFrame quirks):
--   * Native UIDropDownMenu for Mode switching, Combat Segments, Report channels, and Player right-click menu
--   * Fixed "总计" (Total) summary bar at top
--   * Hover GameTooltip with top 5 abilities + hit/crit % breakdown (or death killer info)
--   * Left-click bar -> chat breakdown with hit/crit/glance/block/miss/parry/dodge/resist
--   * Lock/Unlock drag, Resize grip (dynamic row count), Reset, Mousewheel scroll, Saved position/size/lock

local E = DPSMate.Exact
local format, sort, floor, max, min = string.format, table.sort, math.floor, math.max, math.min

local ROW_HEIGHT = 18
local HEADER_H   = 24
local MIN_W, MAX_W = 220, 420
local MIN_H, MAX_H = HEADER_H + ROW_HEIGHT * 4 + 8, HEADER_H + ROW_HEIGHT * 20 + 8
local BAR_TEX    = "Interface\\TargetingFrame\\UI-StatusBar"
local MAX_ROWS   = 20

local CLASS_COLORS = {
    WARRIOR = {0.78, 0.61, 0.43}, PALADIN = {0.96, 0.55, 0.73},
    HUNTER  = {0.67, 0.83, 0.45}, ROGUE   = {1.00, 0.96, 0.41},
    PRIEST  = {1.00, 1.00, 1.00}, SHAMAN  = {0.00, 0.44, 0.87},
    MAGE    = {0.41, 0.80, 0.94}, WARLOCK = {0.58, 0.51, 0.79},
    DRUID   = {1.00, 0.49, 0.04}, DEFAULT = {0.35, 0.65, 0.95},
}

local MODES = {
    { key = "dmg",      label = "伤害 / DPS",    short = "DPS",  perSec = true,  color = {0.85, 0.25, 0.25} },
    { key = "healE",    label = "有效治疗 / eHPS", short = "eHPS", perSec = true,  color = {0.20, 0.85, 0.35} },
    { key = "healT",    label = "总治疗 / tHPS",  short = "tHPS", perSec = true,  color = {0.45, 0.85, 0.55} },
    { key = "overheal", label = "过量治疗",       short = "过量", perSec = true,  color = {0.20, 0.65, 0.45} },
    { key = "dt",       label = "承受伤害 / DTPS", short = "承伤", perSec = true,  color = {0.85, 0.50, 0.20} },
    { key = "death",    label = "死亡",           short = "死亡", perSec = false, color = {0.60, 0.60, 0.65} },
    { key = "dispel",   label = "驱散",           short = "驱散", perSec = false, color = {0.30, 0.75, 0.95} },
    { key = "int",      label = "打断",           short = "打断", perSec = false, color = {0.90, 0.80, 0.25} },
}

local function fmtNum(n)
    if n >= 1000000 then return format("%.2fm", n / 1000000)
    elseif n >= 1000 then return format("%.1fk", n / 1000)
    else return format("%.0f", n) end
end

local function segLabel()
    if E.segMode == "total" then return "总计"
    elseif type(E.segMode) == "number" and E.segments[E.segMode] then
        return E.segments[E.segMode].label
    else return "当前" end
end

local function getSortedList(seg, key)
    local list, sum = {}, 0
    for who, val in pairs(seg[key]) do
        list[#list + 1] = { name = who, val = val }
        sum = sum + val
    end
    sort(list, function(a, b) return a.val > b.val end)
    return list, sum
end

local function getSpellBreakdown(seg, key, who)
    local st = seg.spells[key] and seg.spells[key][who]
    if not st then return {}, 0 end
    local arr, sum = {}, 0
    for sp, v in pairs(st) do
        arr[#arr + 1] = { sp = sp, v = v }
        sum = sum + v
    end
    sort(arr, function(a, b) return a.v > b.v end)
    return arr, sum
end

local function fmtHitCrit(seg, key, who, sp)
    local sb = seg.stats[key] and seg.stats[key][who] and seg.stats[key][who][sp]
    if not sb then return "" end
    local total = sb.hit + sb.crit + sb.miss + sb.parry + sb.dodge + sb.resist + sb.glance + sb.block
    if total <= 0 then return "" end
    local parts = {}
    if sb.crit > 0 then parts[#parts + 1] = format("暴%.0f%%", sb.crit * 100 / total) end
    if sb.glance > 0 then parts[#parts + 1] = format("偏%d", sb.glance) end
    if sb.block > 0 then parts[#parts + 1] = format("格%d", sb.block) end
    if sb.miss > 0 then parts[#parts + 1] = format("未%d", sb.miss) end
    if sb.dodge > 0 then parts[#parts + 1] = format("闪%d", sb.dodge) end
    if sb.parry > 0 then parts[#parts + 1] = format("招%d", sb.parry) end
    if sb.resist > 0 then parts[#parts + 1] = format("抵%d", sb.resist) end
    if #parts == 0 then return "" end
    return " [" .. table.concat(parts, " ") .. "]"
end

-- ---------- Main Frame ----------
local frame = CreateFrame("Frame", "DPSMateFrame", UIParent)
frame:SetWidth(260)
frame:SetHeight(HEADER_H + ROW_HEIGHT * 10 + 8)
frame:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
frame:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
frame:SetMovable(true)
frame:SetResizable(true)
frame:SetMinResize(MIN_W, MIN_H)
frame:SetMaxResize(MAX_W, MAX_H)
frame:EnableMouse(true)
frame:EnableMouseWheel(true)
frame:RegisterForDrag("LeftButton")

local function saveLayout()
    DPSMateDB = DPSMateDB or {}
    local p, _, rp, x, y = frame:GetPoint()
    DPSMateDB.pos = { p, rp, x, y }
    DPSMateDB.w = frame:GetWidth()
    DPSMateDB.h = frame:GetHeight()
    DPSMateDB.locked = E.locked
end

frame:SetScript("OnDragStart", function()
    if not E.locked then frame:StartMoving() end
end)
frame:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    saveLayout()
end)

-- Resize grip (bottom-right)
local resizer = CreateFrame("Button", nil, frame)
resizer:SetWidth(12); resizer:SetHeight(12)
resizer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
local resTex = resizer:CreateTexture(nil, "OVERLAY")
resTex:SetAllPoints(resizer)
resTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
resizer:SetScript("OnMouseDown", function()
    if not E.locked then frame:StartSizing("BOTTOMRIGHT") end
end)
resizer:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    saveLayout()
    E.dirty = true
end)

-- Native UIDropDownMenu (no Dewdrop/Ace dependency)
local dropDown = CreateFrame("Frame", "DPSMateDropDown", UIParent, "UIDropDownMenuTemplate")

local function sendReport(channel, target, lineLimit)
    local mode = MODES[E.modeIdx]
    local seg = E:GetActiveSeg()
    local t = E:SegTime(seg)
    local list, sum = getSortedList(seg, mode.key)
    local header = format("DPSMate - %s [%s] (%ds):", mode.label, segLabel(), floor(t))
    local out = { header }
    for i = 1, min(lineLimit or 10, #list) do
        local e = list[i]
        if mode.perSec then
            local pct = sum > 0 and (e.val * 100 / sum) or 0
            out[#out + 1] = format("%d. %s: %s (%s, %.0f%%)", i, e.name, fmtNum(e.val), fmtNum(e.val / t), pct)
        else
            out[#out + 1] = format("%d. %s: %s", i, e.name, fmtNum(e.val))
        end
    end
    for _, line in ipairs(out) do
        if channel == "LOCAL" then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff" .. line .. "|r")
        else
            SendChatMessage(line, channel, nil, target)
        end
    end
end

local function reportPlayer(channel, target, who)
    local mode = MODES[E.modeIdx]
    local seg = E:GetActiveSeg()
    local arr, sum = getSpellBreakdown(seg, mode.key, who)
    if #arr == 0 then return end
    local lines = { format("DPSMate - %s %s [%s]:", who, mode.label, segLabel()) }
    for k = 1, min(5, #arr) do
        local pct = sum > 0 and (arr[k].v * 100 / sum) or 0
        lines[#lines + 1] = format("%d. %s: %s (%.0f%%)%s",
            k, arr[k].sp, fmtNum(arr[k].v), pct, fmtHitCrit(seg, mode.key, who, arr[k].sp))
    end
    for _, line in ipairs(lines) do
        if channel == "LOCAL" then
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff" .. line .. "|r")
        else
            SendChatMessage(line, channel, nil, target)
        end
    end
end

local function openModeMenu()
    UIDropDownMenu_Initialize(dropDown, function()
        for i, m in ipairs(MODES) do
            local idx = i
            UIDropDownMenu_AddButton({
                text = m.label,
                checked = (E.modeIdx == idx),
                func = function() E.modeIdx = idx; E.scrollOffset = 0; E.dirty = true end,
            })
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, dropDown, "cursor", 0, 0)
end

local function openSegMenu()
    UIDropDownMenu_Initialize(dropDown, function()
        UIDropDownMenu_AddButton({
            text = "当前战斗",
            checked = (E.segMode == "current"),
            func = function() E.segMode = "current"; E.scrollOffset = 0; E.dirty = true end,
        })
        UIDropDownMenu_AddButton({
            text = "总计",
            checked = (E.segMode == "total"),
            func = function() E.segMode = "total"; E.scrollOffset = 0; E.dirty = true end,
        })
        for i, seg in ipairs(E.segments) do
            local idx = i
            UIDropDownMenu_AddButton({
                text = format("%d. %s (%ds)", idx, seg.label, floor(seg.elapsed)),
                checked = (E.segMode == idx),
                func = function() E.segMode = idx; E.scrollOffset = 0; E.dirty = true end,
            })
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, dropDown, "cursor", 0, 0)
end

local function openReportMenu()
    UIDropDownMenu_Initialize(dropDown, function()
        local chans = {
            { "本地显示 (仅自己)", "LOCAL" },
            { "说 (Say)",         "SAY" },
            { "小队 (Party)",     "PARTY" },
            { "团队 (Raid)",      "RAID" },
            { "团队通知 (RW)",    "RAID_WARNING" },
            { "公会 (Guild)",     "GUILD" },
        }
        for _, c in ipairs(chans) do
            local ch = c[2]
            UIDropDownMenu_AddButton({
                text = c[1],
                notCheckable = 1,
                func = function() sendReport(ch, nil, 10) end,
            })
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, dropDown, "cursor", 0, 0)
end

local function openPlayerMenu(who)
    UIDropDownMenu_Initialize(dropDown, function()
        UIDropDownMenu_AddButton({ text = who, isTitle = 1, notCheckable = 1 })
        UIDropDownMenu_AddButton({ text = "输出到本地聊天框", notCheckable = 1, func = function() reportPlayer("LOCAL", nil, who) end })
        UIDropDownMenu_AddButton({ text = "报告到小队", notCheckable = 1, func = function() reportPlayer("PARTY", nil, who) end })
        UIDropDownMenu_AddButton({ text = "报告到团队", notCheckable = 1, func = function() reportPlayer("RAID", nil, who) end })
        local tgt = UnitName("target")
        if tgt then
            UIDropDownMenu_AddButton({ text = "密语目标: " .. tgt, notCheckable = 1, func = function() reportPlayer("WHISPER", tgt, who) end })
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, dropDown, "cursor", 0, 0)
end

-- Header title button (click opens mode menu; drag moves window)
local titleBtn = CreateFrame("Button", nil, frame)
titleBtn:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -4)
titleBtn:SetWidth(120); titleBtn:SetHeight(18)
titleBtn:RegisterForDrag("LeftButton")
titleBtn:SetScript("OnDragStart", function() if not E.locked then frame:StartMoving() end end)
titleBtn:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); saveLayout() end)
titleBtn:SetScript("OnClick", openModeMenu)
titleBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(titleBtn, "ANCHOR_TOPLEFT")
    GameTooltip:SetText("DPSMate")
    GameTooltip:AddLine("左键点击：切换统计模式", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("拖动：移动窗口", 0.9, 0.9, 0.9)
    GameTooltip:Show()
end)
titleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local titleText = titleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
titleText:SetPoint("LEFT", titleBtn, "LEFT", 2, 0)

local function makeHeaderBtn(text, w, x, tip, fn)
    local b = CreateFrame("Button", nil, frame)
    b:SetWidth(w); b:SetHeight(16)
    b:SetPoint("RIGHT", frame, "TOPRIGHT", x, -12)
    b:SetNormalFontObject(GameFontNormalSmall)
    b:SetText(text)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(tip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local lockBtn
local function updateLockIcon()
    if lockBtn then lockBtn:SetText(E.locked and "锁" or "解") end
    if E.locked then resizer:Hide() else resizer:Show() end
end

makeHeaderBtn("×", 16, -6, "隐藏窗口 (/dps 显示)", function() frame:Hide() end)
lockBtn = makeHeaderBtn("解", 18, -22, "锁定 / 解锁窗口位置与大小", function()
    E.locked = not E.locked
    updateLockIcon()
    saveLayout()
end)
makeHeaderBtn("清", 18, -40, "重置全部统计数据", function() E:ResetAll(); E.dirty = true end)
makeHeaderBtn("报", 18, -58, "报告当前榜单到聊天频道", openReportMenu)
local segBtn = makeHeaderBtn("当", 26, -78, "切换当前战斗 / 总计 / 历史分段", openSegMenu)

-- Fixed Total summary bar (original DPSMate top row)
local totalBar = CreateFrame("StatusBar", nil, frame)
totalBar:SetHeight(ROW_HEIGHT - 2)
totalBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -HEADER_H)
totalBar:SetStatusBarTexture(BAR_TEX)
totalBar:SetStatusBarColor(0.22, 0.22, 0.28, 0.90)
totalBar:SetMinMaxValues(0, 1); totalBar:SetValue(1)
totalBar.left = totalBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
totalBar.left:SetPoint("LEFT", totalBar, "LEFT", 4, 0)
totalBar.right = totalBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
totalBar.right:SetPoint("RIGHT", totalBar, "RIGHT", -4, 0)

-- Dynamic player rows pool
local rows = {}
local function visibleRowCount()
    local usable = frame:GetHeight() - HEADER_H - ROW_HEIGHT - 8
    return max(1, min(MAX_ROWS, floor(usable / ROW_HEIGHT)))
end

local function refreshUI()
    local mode = MODES[E.modeIdx]
    local seg = E:GetActiveSeg()
    local t = E:SegTime(seg)
    local w = frame:GetWidth()
    titleText:SetText(format("%s %ds", mode.short, floor(t)))
    segBtn:SetText(E.segMode == "total" and "总" or (type(E.segMode) == "number" and ("#" .. E.segMode) or "当"))

    totalBar:SetWidth(w - 10)
    local list, sum = getSortedList(seg, mode.key)
    totalBar.left:SetText(format("总计 [%s]", segLabel()))
    if mode.perSec then
        totalBar.right:SetText(format("%s (%s, 100%%)", fmtNum(sum), fmtNum(sum / t)))
    else
        totalBar.right:SetText(fmtNum(sum))
    end

    local nVis = visibleRowCount()
    local maxOff = max(0, #list - nVis)
    if E.scrollOffset > maxOff then E.scrollOffset = maxOff end
    local topVal = (list[1] and list[1].val) or 1

    for i = 1, MAX_ROWS do
        local row = rows[i]
        if i <= nVis then
            row:SetWidth(w - 10)
            local entry = list[i + E.scrollOffset]
            if entry then
                row.entryName = entry.name
                row:SetMinMaxValues(0, topVal)
                row:SetValue(entry.val)
                local cls = E.roster[entry.name]
                local c = (cls and CLASS_COLORS[cls]) or mode.color
                row:SetStatusBarColor(c[1], c[2], c[3], 0.85)
                row.left:SetText(format("%d. %s", i + E.scrollOffset, entry.name))
                if mode.perSec then
                    local pct = sum > 0 and (entry.val * 100 / sum) or 0
                    row.right:SetText(format("%s (%s, %.0f%%)", fmtNum(entry.val), fmtNum(entry.val / t), pct))
                else
                    row.right:SetText(fmtNum(entry.val))
                end
                row:Show()
            else
                row.entryName = nil
                row:Hide()
            end
        else
            row.entryName = nil
            row:Hide()
        end
    end
    E.dirty = false
end

for i = 1, MAX_ROWS do
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetWidth(250)
    bar:SetHeight(ROW_HEIGHT - 2)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -(HEADER_H + i * ROW_HEIGHT))
    bar:SetStatusBarTexture(BAR_TEX)
    bar:EnableMouse(true)

    local left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    left:SetPoint("LEFT", bar, "LEFT", 4, 0)
    local right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    right:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    bar.left, bar.right = left, right

    bar:SetScript("OnEnter", function()
        if not bar.entryName then return end
        local mode = MODES[E.modeIdx]
        local seg = E:GetActiveSeg()
        GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
        GameTooltip:SetText(format("%s - %s [%s]", bar.entryName, mode.label, segLabel()))
        if mode.key == "death" then
            local dl = seg.deathLog[bar.entryName]
            if dl then
                GameTooltip:AddLine(format("最后致死: %s 的 %s (%s)", dl.attacker, dl.ability, fmtNum(dl.amount)), 1, 0.4, 0.4)
            end
        else
            local arr, sum = getSpellBreakdown(seg, mode.key, bar.entryName)
            for k = 1, min(5, #arr) do
                local pct = sum > 0 and (arr[k].v * 100 / sum) or 0
                GameTooltip:AddDoubleLine(
                    format("%d. %s%s", k, arr[k].sp, fmtHitCrit(seg, mode.key, bar.entryName, arr[k].sp)),
                    format("%s (%.0f%%)", fmtNum(arr[k].v), pct),
                    1, 1, 1, 0.85, 0.85, 0.85
                )
            end
        end
        GameTooltip:AddLine("左键输出详情 / 右键报告", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)

    bar:SetScript("OnMouseUp", function(self, button)
        if not bar.entryName then return end
        local btn = button or arg1
        if btn == "RightButton" then
            openPlayerMenu(bar.entryName)
            return
        end
        local mode = MODES[E.modeIdx]
        local seg = E:GetActiveSeg()
        if mode.key == "death" then
            local dl = seg.deathLog[bar.entryName]
            if dl then
                DEFAULT_CHAT_FRAME:AddMessage(format("|cff33ccff[DPSMate]|r %s 最后致死: %s 的 %s (%s)",
                    bar.entryName, dl.attacker, dl.ability, fmtNum(dl.amount)))
            end
            return
        end
        local arr, sum = getSpellBreakdown(seg, mode.key, bar.entryName)
        DEFAULT_CHAT_FRAME:AddMessage(format("|cff33ccff[DPSMate]|r %s - %s [%s]:", bar.entryName, mode.label, segLabel()))
        for k = 1, min(8, #arr) do
            local pct = sum > 0 and (arr[k].v * 100 / sum) or 0
            DEFAULT_CHAT_FRAME:AddMessage(format("  %d. %s: %s (%.0f%%)%s",
                k, arr[k].sp, fmtNum(arr[k].v), pct, fmtHitCrit(seg, mode.key, bar.entryName, arr[k].sp)))
        end
    end)
    bar:Hide()
    rows[i] = bar
end

frame:SetScript("OnMouseWheel", function(self, delta)
    local d = delta or arg1 or 0
    if d > 0 then E.scrollOffset = max(0, E.scrollOffset - 1)
    elseif d < 0 then E.scrollOffset = E.scrollOffset + 1 end
    E.dirty = true
end)

local acc = 0
frame:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or arg1 or 0
    acc = acc + dt
    if acc >= 0.25 then
        acc = 0
        if E.dirty or E.inCombat then refreshUI() end
    end
end)

-- Restore saved layout on login
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if DPSMateDB then
        if DPSMateDB.pos then
            local p = DPSMateDB.pos
            frame:ClearAllPoints()
            frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        end
        if DPSMateDB.w and DPSMateDB.h then
            frame:SetWidth(max(MIN_W, min(MAX_W, DPSMateDB.w)))
            frame:SetHeight(max(MIN_H, min(MAX_H, DPSMateDB.h)))
        end
        if DPSMateDB.locked ~= nil then E.locked = DPSMateDB.locked end
    end
    updateLockIcon()
    refreshUI()
end)

SLASH_DPSMATE1 = "/dps"
SLASH_DPSMATE2 = "/dm"
SlashCmdList["DPSMATE"] = function(msg)
    local cmd = string.lower(string.match(msg or "", "^(%S*)") or "")
    if cmd == "reset" then E:ResetAll(); refreshUI()
    elseif cmd == "show" then frame:Show(); refreshUI()
    elseif cmd == "hide" then frame:Hide()
    elseif cmd == "lock" then E.locked = not E.locked; updateLockIcon(); saveLayout()
    elseif cmd == "mode" then E.modeIdx = (E.modeIdx % #MODES) + 1; E.scrollOffset = 0; refreshUI()
    elseif cmd == "report" then sendReport("LOCAL", nil, 10)
    elseif cmd == "debug" then
        E.debug = not E.debug
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[DPSMate]|r debug = " .. tostring(E.debug))
    else
        if frame:IsShown() then frame:Hide() else frame:Show(); refreshUI() end
    end
end
