-- Nameplates 连击点模块（仅盗贼 / 德鲁伊）
do
    local _, class = UnitClass('player')
    if class ~= 'ROGUE' and class ~= 'DRUID' then return end
end

local addon = Nameplates
local cfg = addon.cfg
if not cfg.comboEnabled then return end

local mod = {}
addon.ComboPoints = mod

local COLORS = {
    { 1.0, 0.2, 0.2 },
    { 1.0, 0.5, 0.2 },
    { 1.0, 0.8, 0.1 },
    { 0.6, 0.9, 0.2 },
    { 0.2, 1.0, 0.2 },
}

local lastPoints = -1
local targetPlate = nil

function mod:Create(p)
    local holder = CreateFrame('Frame', nil, p.overlay)
    holder:SetWidth(50)
    holder:SetHeight(6)
    holder:SetPoint('TOP', p.bar, 'BOTTOM', 0, -2)
    holder:Hide()

    holder.dots = {}
    for i = 1, 5 do
        local dot = holder:CreateTexture(nil, 'OVERLAY')
        dot:SetTexture(addon.SOLID_TEXTURE)
        dot:SetWidth(8)
        dot:SetHeight(4)
        dot:SetVertexColor(COLORS[i][1], COLORS[i][2], COLORS[i][3], 1)
        dot:SetPoint('LEFT', holder, 'LEFT', (i - 1) * 10, 0)
        dot:Hide()
        holder.dots[i] = dot
    end

    p.combo = holder
end

function mod:Hide(p)
    if p and p.combo then
        p.combo:Hide()
    end
    if targetPlate == p then
        targetPlate = nil
        lastPoints = -1
    end
end

function mod:UpdateTarget(p)
    if not p or not p.combo then return end
    local pts = GetComboPoints('player', 'target') or 0
    if p == targetPlate and pts == lastPoints then return end

    targetPlate = p
    lastPoints = pts

    if pts > 0 then
        for i = 1, 5 do
            if i <= pts then
                p.combo.dots[i]:Show()
            else
                p.combo.dots[i]:Hide()
            end
        end
        p.combo:Show()
    else
        p.combo:Hide()
    end
end

function mod:OnTarget()
    if targetPlate and targetPlate.combo then
        targetPlate.combo:Hide()
    end
    targetPlate = nil
    lastPoints = -1
    for i = 1, #addon.plates do
        local p = addon.plates[i]
        if p.isTarget then
            self:UpdateTarget(p)
            return
        end
    end
end

function mod:Init()
    addon:RegisterEvent('PLAYER_COMBO_POINTS', function()
        if targetPlate then
            mod:UpdateTarget(targetPlate)
        else
            mod:OnTarget()
        end
    end)
end
