-- Nameplates 光环 / 图腾模块（原生 UnitAura，零外部库）
local addon = Nameplates
local cfg = addon.cfg
if not cfg.aurasEnabled then return end

local mod = {}
addon.Auras = mod

local GetTime, floor, ceil, format = GetTime, math.floor, math.ceil, string.format
local tinsert = table.insert
local UnitExists, UnitName, UnitIsFriend, UnitAura = UnitExists, UnitName, UnitIsFriend, UnitAura

local TOTEMS = {
    ['火焰新星图腾'] = 'Spell_Fire_SealOfFire',
    ['灼热图腾']     = 'Spell_Fire_SearingTotem',
    ['熔岩图腾']     = 'Spell_Fire_SelfDestruct',
    ['抗火图腾']     = 'Spell_FireResistanceTotem_01',
    ['火舌图腾']     = 'Spell_Nature_GuardianWard',
    ['石爪图腾']     = 'Spell_Nature_StoneClawTotem',
    ['大地之力图腾'] = 'Spell_Nature_EarthBindTotem',
    ['石肤图腾']     = 'Spell_Nature_StoneSkinTotem',
    ['地缚图腾']     = 'Spell_Nature_StrengthOfEarthTotem02',
    ['战栗图腾']     = 'Spell_Nature_TremorTotem',
    ['抗寒图腾']     = 'Spell_FrostResistanceTotem_01',
    ['疾病净化图腾'] = 'Spell_Nature_DiseaseCleansingTotem',
    ['清毒图腾']     = 'Spell_Nature_PoisonCleansingTotem',
    ['治疗之泉图腾'] = 'INV_Spear_04',
    ['法力之泉图腾'] = 'Spell_Nature_ManaRegenTotem',
    ['远古法力之泉图腾'] = 'Spell_Nature_ManaRegenTotem',
    ['法力之潮图腾'] = 'Spell_Frost_SummonWaterElemental',
    ['根基图腾']     = 'Spell_Nature_GroundingTotem',
    ['抗自然图腾']   = 'Spell_Nature_NatureResistanceTotem',
    ['岗哨图腾']     = 'Spell_Nature_RemoveCurse',
    ['宁静之风图腾'] = 'Spell_Nature_Brilliance',
    ['风之优雅图腾'] = 'Spell_Nature_InvisibilityTotem',
    ['风墙图腾']     = 'Spell_Nature_EarthBind',
    ['风怒图腾']     = 'Spell_Nature_Windfury',
}

local function ArrangeButtons(self)
    local count = 0
    local btnW = self.plate.small and cfg.auraSmallWidth or cfg.auraWidth
    local gap = 2
    for i = 1, #self.buttons do
        local b = self.buttons[i]
        if b:IsShown() then
            count = count + 1
            b:ClearAllPoints()
            b:SetPoint('BOTTOMLEFT', self, 'BOTTOMLEFT', (count - 1) * (btnW + gap), 0)
        end
    end
    if count > 0 then
        self:SetWidth(count * btnW + (count - 1) * gap)
        self:SetHeight(self.plate.small and cfg.auraSmallHeight or cfg.auraHeight)
    end
end

local function OnAuraUpdate(self, dt)
    local exp = self.expirationTime
    if not exp then return end
    self.elapsed = (self.elapsed or 0) - dt
    if self.elapsed > 0 then return end

    local left = exp - GetTime()
    if left <= 0 then
        self.used = nil
        self:Hide()
        return
    end

    local th = cfg.auraThreshold
    if th > -1 and left > th then
        self.time:Hide()
    else
        local text
        if cfg.auraDecimal and left <= 1 then
            text = format('%.1f', left)
        elseif left > 60 then
            text = ceil(left / 60) .. 'm'
        else
            text = floor(left)
        end

        local bucket = (left <= 5) and 1 or ((left <= 20) and 2 or 3)
        if bucket ~= self.lastBucket then
            self.lastBucket = bucket
            if bucket == 1 then
                self.time:SetTextColor(1, 0.2, 0)
            elseif bucket == 2 then
                self.time:SetTextColor(1, 1, 0)
            else
                self.time:SetTextColor(1, 1, 1)
            end
        end
        if text ~= self.lastText then
            self.lastText = text
            self.time:SetText(text)
        end
        self.time:Show()
    end

    self.elapsed = (cfg.auraDecimal and left <= 2) and 0.05 or 0.5
end

local function OnAuraUpdateScript(s, dt)
    OnAuraUpdate(s or this, dt or arg1 or 0)
end

local function OnAuraShow(s)
    local self = s or this
    ArrangeButtons(self:GetParent())
end

local function OnAuraHide(s)
    local self = s or this
    local parent = self:GetParent()
    if self.key and parent.byKey[self.key] == self then
        parent.byKey[self.key] = nil
    end
    self.key = nil
    self.expirationTime = nil
    self.lastText = nil
    self.lastBucket = nil
    self:SetScript('OnUpdate', nil)
    ArrangeButtons(parent)
end

local function GetButton(auras, key)
    local b = auras.byKey[key]
    if b then return b end
    for i = 1, #auras.buttons do
        if not auras.buttons[i].used then
            return auras.buttons[i]
        end
    end

    b = CreateFrame('Frame', nil, auras)
    local bg = b:CreateTexture(nil, 'BACKGROUND')
    bg:SetTexture(addon.SOLID_TEXTURE)
    bg:SetVertexColor(0, 0, 0, 1)
    bg:SetAllPoints(b)

    local icon = b:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('TOPLEFT', b, 'TOPLEFT', 1, -1)
    icon:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon = icon

    local tm = b:CreateFontString(nil, 'OVERLAY')
    tm:SetFont(STANDARD_TEXT_FONT, 8, 'OUTLINE')
    tm:SetPoint('CENTER', b, 'CENTER', 0, 0)
    b.time = tm

    local ct = b:CreateFontString(nil, 'OVERLAY')
    ct:SetFont(STANDARD_TEXT_FONT, 7, 'OUTLINE')
    ct:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 1, -1)
    ct:Hide()
    b.count = ct

    b:SetScript('OnShow', OnAuraShow)
    b:SetScript('OnHide', OnAuraHide)
    tinsert(auras.buttons, b)
    return b
end

local function ShowAura(auras, key, texture, count, duration, exp)
    local b = GetButton(auras, key)
    local p = auras.plate

    if p.totem then
        b:SetWidth(cfg.totemSize)
        b:SetHeight(cfg.totemSize)
    elseif p.small then
        b:SetWidth(cfg.auraSmallWidth)
        b:SetHeight(cfg.auraSmallHeight)
    else
        b:SetWidth(cfg.auraWidth)
        b:SetHeight(cfg.auraHeight)
    end

    b.icon:SetTexture(texture)
    if count and count > 1 and not p.small then
        b.count:SetText(count)
        b.count:Show()
    else
        b.count:Hide()
    end

    if duration and duration > 0 and exp and exp > 0 then
        b.expirationTime = exp
        b.elapsed = 0
        b.lastText = nil
        b.lastBucket = nil
        b:SetScript('OnUpdate', OnAuraUpdateScript)
    else
        b.expirationTime = nil
        b:SetScript('OnUpdate', nil)
        b.time:Hide()
    end

    b.key = key
    b.used = true
    auras.byKey[key] = b
    b:Show()
end

function mod:Create(p)
    local auras = CreateFrame('Frame', nil, p.overlay)
    auras:SetWidth(cfg.width)
    auras:SetHeight(cfg.auraHeight)
    auras:SetPoint('BOTTOM', p.bar, 'TOP', 0, cfg.auraYOffset or 14)
    auras:Hide()

    auras.plate = p
    auras.buttons = {}
    auras.byKey = {}
    auras:SetScript('OnHide', function(s)
        local self = s or this
        for i = 1, #self.buttons do
            self.buttons[i].used = nil
            self.buttons[i]:Hide()
        end
    end)

    p.auras = auras
end

function mod:UpdateUnit(unit, p)
    if not unit or not UnitExists(unit) then return end
    if not p then
        local uname = UnitName(unit)
        if not uname then return end
        for i = 1, #addon.plates do
            local pl = addon.plates[i]
            if pl:IsShown() and pl.nameText == uname then
                if (unit == 'target' and pl.isTarget) or (unit == 'mouseover' and pl.hovered) then
                    p = pl
                    break
                end
            end
        end
    end
    if not p or not p.auras then return end

    local auras = p.auras
    local totemIcon = TOTEMS[p.nameText]
    if totemIcon then
        p.totem = true
        for i = 1, #auras.buttons do
            auras.buttons[i].used = nil
            auras.buttons[i]:Hide()
        end
        ShowAura(auras, 'totem', 'Interface\\Icons\\' .. totemIcon, 0, 0, 0)
        auras:Show()
        return
    end
    p.totem = false

    for i = 1, #auras.buttons do
        auras.buttons[i].used = nil
    end

    local filter = UnitIsFriend('player', unit) and 'HELPFUL' or 'HARMFUL'
    local shown = false
    if UnitAura then
        for i = 1, 16 do
            local name, _, icon, count, _, duration, exp = UnitAura(unit, i, filter)
            if not name then break end
            if icon then
                ShowAura(auras, name .. i, icon, count or 0, duration or 0, exp or 0)
                shown = true
            end
        end
    end

    for i = 1, #auras.buttons do
        local b = auras.buttons[i]
        if not b.used and b:IsShown() then
            b:Hide()
        end
    end

    if shown then
        ArrangeButtons(auras)
        auras:Show()
    else
        auras:Hide()
    end
end

function mod:Init()
    addon:RegisterEvent('UNIT_AURA', function(_, unit)
        unit = unit or arg1
        if unit == 'target' or unit == 'mouseover' then
            mod:UpdateUnit(unit)
        end
    end)
    addon:RegisterEvent('UPDATE_MOUSEOVER_UNIT', function()
        mod:UpdateUnit('mouseover')
    end)

    for i = 1, #addon.plates do
        local p = addon.plates[i]
        if not p.auras then self:Create(p) end
    end
end
