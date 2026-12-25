-- DPSMate_UI.lua
-- Minimal pure-Lua UI for DPSMateExact (7 modes: DPS / eHPS / tHPS / 承伤 / 死亡 / 驱散 / 打断)

local E = DPSMate.Exact
local format, sort, floor, max, min = string.format, table.sort, math.floor, math.max, math.min

local ROW_COUNT  = 10
local ROW_HEIGHT = 18
local FRAME_W    = 250
local HEADER_H   = 24
local BAR_TEX    = "Interface\\TargetingFrame\\UI-StatusBar"

local CLASS_COLORS = {
    WARRIOR = {0.78, 0.61, 0.43}, PALADIN = {0.96, 0.55, 0.73},
    HUNTER  = {0.67, 0.83, 0.45}, ROGUE   = {1.00, 0.96, 0.41},
    PRIEST  = {1.00, 1.00, 1.00}, SHAMAN  = {0.00, 0.44, 0.87},
    MAGE    = {0.41, 0.80, 0.94}, WARLOCK = {0.58, 0.51, 0.79},
    DRUID   = {1.00, 0.49, 0.04}, DEFAULT = {0.35, 0.65, 0.95},
}

local MODES = {
    { key = "dmg",      label = "DPS",  perSec = true,  color = {0.85, 0.25, 0.25} },
    { key = "healE",    label = "eHPS", perSec = true,  color = {0.20, 0.85, 0.35} },
    { key = "healT",    label = "tHPS", perSec = true,  color = {0.45, 0.85, 0.55} },
    { key = "dt",       label = "承伤", perSec = true,  color = {0.85, 0.50, 0.20} },
    { key = "death",    label = "死亡", perSec = false, color = {0.60, 0.60, 0.65} },
    { key = "dispel",   label = "驱散", perSec = false, color = {0.30, 0.75, 0.95} },
    { key = "int",      label = "打断", perSec = false, color = {0.90, 0.80, 0.25} },
}

local function fmtNum(n)
    if n >= 1000000 then return format("%.2fm", n / 1000000)
    elseif n >= 1000 then return format("%.1fk", n / 1000)
    else return format("%.0f", n) end
end

local frame = CreateFrame("Frame", "DPSMateFrame", UIParent)
frame:SetWidth(FRAME_W)
frame:SetHeight(HEADER_H + ROW_COUNT * ROW_HEIGHT + 6)
frame:SetPoint("RIGHT", UIParent, "RIGHT", -20, 0)
frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
frame:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:EnableMouseWheel(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function() frame:StartMoving() end)
frame:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local p, _, rp, x, y = frame:GetPoint()
    DPSMateDB = DPSMateDB or {}
    DPSMateDB.pos = { p, rp, x, y }
end)

local titleText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
titleText:SetPoint("LEFT", frame, "TOPLEFT", 8, -12)

local function makeBtn(text, w, x, fn)
    local b = CreateFrame("Button", nil, frame)
    b:SetWidth(w); b:SetHeight(16)
    b:SetPoint("RIGHT", frame, "TOPRIGHT", x, -12)
    b:SetNormalFontObject(GameFontNormalSmall)
    b:SetText(text)
    b:SetScript("OnClick", fn)
    return b
end

local rows = {}
local function refreshUI()
    local mode = MODES[E.modeIdx]
    local seg = E.useTotal and E.total or E.current
    local t = E:SegTime(seg)
    titleText:SetText(format("%s [%s] %ds", mode.label, E.useTotal and "总" or "当", floor(t)))

    local list, sum = {}, 0
    for who, val in pairs(seg[mode.key]) do
        list[#list + 1] = { name = who, val = val }
        sum = sum + val
    end
    sort(list, function(a, b) return a.val > b.val end)

    local maxOff = max(0, #list - ROW_COUNT)
    if E.scrollOffset > maxOff then E.scrollOffset = maxOff end
    local topVal = (list[1] and list[1].val) or 1

    for i = 1, ROW_COUNT do
        local row = rows[i]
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
    end
    E.dirty = false
end

makeBtn("×", 16, -6, function() frame:Hide() end)
makeBtn("清", 18, -24, function() E:ResetAll(); refreshUI() end)
makeBtn("总/当", 34, -44, function() E.useTotal = not E.useTotal; E.scrollOffset = 0; refreshUI() end)
makeBtn("切换", 30, -80, function() E.modeIdx = (E.modeIdx % #MODES) + 1; E.scrollOffset = 0; refreshUI() end)

for i = 1, ROW_COUNT do
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetWidth(FRAME_W - 10)
    bar:SetHeight(ROW_HEIGHT - 2)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -(HEADER_H + (i - 1) * ROW_HEIGHT))
    bar:SetStatusBarTexture(BAR_TEX)
    bar:EnableMouse(true)

    local left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    left:SetPoint("LEFT", bar, "LEFT", 4, 0)
    local right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    right:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    bar.left, bar.right = left, right

    bar:SetScript("OnMouseUp", function()
        if not bar.entryName then return end
        local mode = MODES[E.modeIdx]
        local seg = E.useTotal and E.total or E.current
        if mode.key == "death" then
            local dl = seg.deathLog[bar.entryName]
            if dl then
                DEFAULT_CHAT_FRAME:AddMessage(format("|cff33ccff[DPSMate]|r %s 最后致死: %s 的 %s (%s)",
                    bar.entryName, dl.attacker, dl.ability, fmtNum(dl.amount)))
            end
            return
        end
        local st = seg.spells[mode.key] and seg.spells[mode.key][bar.entryName]
        if not st then return end
        local arr = {}
        for sp, v in pairs(st) do arr[#arr + 1] = { sp = sp, v = v } end
        sort(arr, function(a, b) return a.v > b.v end)
        DEFAULT_CHAT_FRAME:AddMessage(format("|cff33ccff[DPSMate]|r %s - %s:", bar.entryName, mode.label))
        for k = 1, min(5, #arr) do
            DEFAULT_CHAT_FRAME:AddMessage(format("  %d. %s: %s", k, arr[k].sp, fmtNum(arr[k].v)))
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

-- Restore saved position on load
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    if DPSMateDB and DPSMateDB.pos then
        local p = DPSMateDB.pos
        frame:ClearAllPoints()
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    refreshUI()
end)

SLASH_DPSMATE1 = "/dps"
SLASH_DPSMATE2 = "/dm"
SlashCmdList["DPSMATE"] = function(msg)
    local cmd = string.lower(string.match(msg or "", "^(%S*)") or "")
    if cmd == "reset" then E:ResetAll(); refreshUI()
    elseif cmd == "show" then frame:Show(); refreshUI()
    elseif cmd == "hide" then frame:Hide()
    elseif cmd == "mode" then E.modeIdx = (E.modeIdx % #MODES) + 1; refreshUI()
    elseif cmd == "debug" then
        E.debug = not E.debug
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[DPSMate]|r debug = " .. tostring(E.debug))
    else
        if frame:IsShown() then frame:Hide() else frame:Show(); refreshUI() end
    end
end
