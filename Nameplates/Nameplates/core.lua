-- Nameplates 核心逻辑（Emberveil 1.12.1 + Lua 5.1 原生精简架构）
local addon = Nameplates
local cfg = addon.cfg

local pairs, unpack = pairs, unpack
local floor = math.floor
local strupper = string.upper
local tinsert, tremove = table.insert, table.remove

local WorldFrame, UIParent = WorldFrame, UIParent
local GetTime = GetTime
local UnitExists, UnitName, UnitClass = UnitExists, UnitName, UnitClass
local UnitCanAttack, UnitIsTapped, UnitIsTappedByPlayer =
    UnitCanAttack, UnitIsTapped, UnitIsTappedByPlayer

local isAndroid = IsAndroidClient and (IsAndroidClient() == 1) or false

addon.plates = {}
addon.numChildren = 0

----------------------------------------------------------------- 工具与缓存 --
local function GetClassColor(class)
    if not class then return nil end
    local key = strupper(class)
    return (RAID_CLASS_COLORS and RAID_CLASS_COLORS[key]) or addon.CLASS_COLORS[key]
end
addon.GetClassColor = GetClassColor

-- 职业缓存：Emberveil 无姓名板 GUID，需选中或悬停过一次后记住
local knownClass, knownOrder = {}, {}
local MAX_CLASSES = 150

local function CacheUnitClass(unit)
    if not unit or not UnitExists(unit) then return nil end
    local name = UnitName(unit)
    if not name then return nil end
    local _, class = UnitClass(unit)
    if class and GetClassColor(class) then
        if not knownClass[name] then
            tinsert(knownOrder, name)
            if #knownOrder > MAX_CLASSES then
                knownClass[tremove(knownOrder, 1)] = nil
            end
        end
        knownClass[name] = class
        return name, class
    end
    return name, nil
end

function addon:GetCachedClass(name)
    return name and knownClass[name]
end

---------------------------------------------------------------- 事件与定时器 --
local eventFrame = CreateFrame('Frame', 'NameplatesEventFrame', UIParent)
local eventHandlers = {}

eventFrame:SetScript('OnEvent', function(self, ev, a1)
    local e = ev or event
    local list = eventHandlers[e]
    if not list then return end
    local v1 = a1 or arg1
    for i = 1, #list do
        local h = list[i]
        if h.obj then
            h.fn(h.obj, e, v1)
        else
            h.fn(e, v1)
        end
    end
end)

function addon:RegisterEvent(ev, fn, obj)
    if not fn then return end
    local list = eventHandlers[ev]
    if not list then
        list = {}
        eventHandlers[ev] = list
        eventFrame:RegisterEvent(ev)
    end
    tinsert(list, { fn = fn, obj = obj })
end

local timerFrame = CreateFrame('Frame', 'NameplatesTimerFrame', UIParent)
timerFrame:Show()
local timers = {}

timerFrame:SetScript('OnUpdate', function(self, dt)
    local elapsed = dt or arg1 or 0
    for i = 1, #timers do
        local tm = timers[i]
        tm.elapsed = tm.elapsed + elapsed
        if tm.elapsed >= tm.interval then
            tm.elapsed = tm.elapsed - tm.interval
            if tm.obj then
                tm.fn(tm.obj)
            else
                tm.fn()
            end
        end
    end
end)

function addon:ScheduleRepeating(interval, fn, obj)
    if not fn then return end
    tinsert(timers, { interval = interval, elapsed = 0, fn = fn, obj = obj })
end

------------------------------------------------------------------ 目标状态 --
local hasTarget = false
local targetName = nil
local mouseoverName = nil

local function UpdateMouseoverCache()
    if UnitExists('mouseover') then
        mouseoverName = CacheUnitClass('mouseover')
    else
        mouseoverName = nil
    end
end

local function UpdateTargetCache()
    if UnitExists('target') then
        hasTarget = true
        targetName = CacheUnitClass('target')
    else
        hasTarget = false
        targetName = nil
    end
    if addon.Auras then addon.Auras:UpdateUnit('target') end
    if addon.ComboPoints then addon.ComboPoints:OnTarget() end
end

------------------------------------------------------------------ 姓名板判定 --
local function IsNameplate(frame)
    if not frame or not frame.GetRegions then return false end
    local region = frame:GetRegions()
    return region and region.GetTexture and
        region:GetTexture() == 'Interface\\Tooltips\\Nameplate-Border'
end

------------------------------------------------------------------ 刷新函数 --
local function ApplyLayout(p)
    local w = p.small and cfg.smallWidth or cfg.width
    local h = p.small and cfg.smallHeight or cfg.height
    local b = cfg.borderSize or 1

    p:SetWidth(w)
    p:SetHeight(h)
    p.bar:SetWidth(w)
    p.bar:SetHeight(h)

    p.bg:ClearAllPoints()
    p.bg:SetPoint('TOPLEFT', p.bar, 'TOPLEFT', -b, b)
    p.bg:SetPoint('BOTTOMRIGHT', p.bar, 'BOTTOMRIGHT', b, -b)

    if p.targetBorder then
        p.targetBorder:ClearAllPoints()
        p.targetBorder:SetPoint('TOPLEFT', p.bar, 'TOPLEFT', -b - 1, b + 1)
        p.targetBorder:SetPoint('BOTTOMRIGHT', p.bar, 'BOTTOMRIGHT', b + 1, -b - 1)
    end

    p.name:ClearAllPoints()
    p.name:SetPoint('BOTTOM', p.bar, 'TOP', 0, cfg.nameYOffset or 1)
    p.name:SetWidth(w * 2)

    if p.level then
        p.level:ClearAllPoints()
        p.level:SetPoint('BOTTOMRIGHT', p.bar, 'TOPRIGHT', 0, cfg.nameYOffset or 1)
    end

    p.hp:ClearAllPoints()
    p.hp:SetPoint('RIGHT', p.bar, 'RIGHT', -2, 0)

    if p.pct then
        p.pct:ClearAllPoints()
        p.pct:SetPoint('RIGHT', p.hp, 'LEFT', -3, 0)
    end

    if p.tot then
        p.tot:ClearAllPoints()
        p.tot:SetPoint('LEFT', p.bar, 'LEFT', 2, 0)
        p.tot:SetPoint('RIGHT', p.pct or p.hp, 'LEFT', -2, 0)
    end
end

local function UpdateBorder(p)
    if not p.targetBorder then return end
    if p.isTarget then
        p.targetBorder:SetVertexColor(unpack(cfg.targetGlowColor))
        p.targetBorder:Show()
    elseif p.hovered then
        p.targetBorder:SetVertexColor(unpack(cfg.hoverBorderColor))
        p.targetBorder:Show()
    else
        p.targetBorder:Hide()
    end
end

local function UpdateName(p)
    local name = p.oldName and p.oldName:GetText() or ''
    p.nameText = name
    local display = name
    if p.isTarget and name ~= '' then
        display = (cfg.targetNamePrefix or '') .. name .. (cfg.targetNameSuffix or '')
    end
    if display ~= p.displayName then
        p.displayName = display
        p.name:SetText(display)
    end
end

local function KillOldLevel(reg)
    if not reg then return end
    reg:Hide()
    reg:SetAlpha(0)
    if reg.SetFont then
        reg:SetFont(STANDARD_TEXT_FONT, 0.001, '')
    end
    reg:ClearAllPoints()
    reg:SetPoint('BOTTOM', UIParent, 'TOP', 0, 5000)
end

local function UpdateLevel(p)
    KillOldLevel(p.oldLevel)
    if not p.level then return end
    if p.small then
        p.level:Hide()
        return
    end
    if p.oldBoss and p.oldBoss:IsVisible() then
        p.level:SetText('Boss')
        p.level:SetTextColor(1, 0.2, 0.2)
        p.level:Show()
    elseif p.oldLevel then
        local txt = p.oldLevel:GetText()
        if txt and txt ~= '' then
            local lr, lg, lb = p.oldLevel:GetTextColor()
            p.level:SetText(txt)
            p.level:SetTextColor(lr or 1, lg or 1, lb or 0)
            p.level:Show()
        else
            p.level:Hide()
        end
    else
        p.level:Hide()
    end
end

local function UpdateTargetOfTarget(p, unit)
    if not p.tot then return end
    if not unit or not UnitExists(unit) then
        if p.lastTotText ~= '' then
            p.lastTotText = ''
            p.tot:SetText('')
            p.tot:Hide()
        end
        return
    end

    local tt = unit .. 'target'
    if not UnitExists(tt) then
        if p.lastTotText ~= '' then
            p.lastTotText = ''
            p.tot:SetText('')
            p.tot:Hide()
        end
        return
    end

    local ttName = UnitName(tt) or ''
    if ttName == '' then
        if p.lastTotText ~= '' then
            p.lastTotText = ''
            p.tot:SetText('')
            p.tot:Hide()
        end
        return
    end

    local _, ttClass = UnitClass(tt)
    local cc = GetClassColor(ttClass)
    local r, g, b = 1, 1, 1
    if cc then r, g, b = cc.r, cc.g, cc.b end

    local text = (cfg.totPrefix or '') .. ttName .. (cfg.totSuffix or '')
    if text ~= p.lastTotText then
        p.lastTotText = text
        p.tot:SetText(text)
    end
    if r ~= p.lastTotR or g ~= p.lastTotG or b ~= p.lastTotB then
        p.lastTotR, p.lastTotG, p.lastTotB = r, g, b
        p.tot:SetTextColor(r, g, b)
    end
    p.tot:Show()
end

local function UpdateColor(p)
    local r, g, b
    local cc = GetClassColor(knownClass[p.nameText])
    if cc then
        r, g, b = cc.r, cc.g, cc.b
    else
        local sr, sg, sb = p.oldBar:GetStatusBarColor()
        sr, sg, sb = sr or 1, sg or 0, sb or 0
        local rc = cfg.reactionColors
        if p.tapped then
            r, g, b = unpack(rc.tapped)
        elseif sg > 0.9 and sr == 0 and sb == 0 then
            r, g, b = unpack(rc.friendly)
        elseif sb > 0.9 and sr == 0 and sg == 0 then
            r, g, b = unpack(rc.player)
        elseif sr > 0.9 and sg == 0 and sb == 0 then
            r, g, b = unpack(rc.hostile)
        elseif (sr + sg) > 1.8 and sb == 0 then
            r, g, b = unpack(rc.neutral)
        elseif sr < 0.6 and sr == sg and sg == sb then
            r, g, b = unpack(rc.tapped)
        else
            r, g, b = sr, sg, sb
        end
    end

    if r ~= p.lastR or g ~= p.lastG or b ~= p.lastB then
        p.lastR, p.lastG, p.lastB = r, g, b
        p.bar:SetStatusBarColor(r, g, b)
    end
end

local function UpdateHP(p, curr)
    local minv, maxv = p.oldBar:GetMinMaxValues()
    minv, maxv = minv or 0, maxv or 0
    curr = curr or p.oldBar:GetValue() or 0

    p.bar:SetMinMaxValues(minv, maxv)
    p.bar:SetValue(curr)

    local rc = floor(curr + 0.5)
    local rm = floor(maxv + 0.5)
    if rc ~= p.lastCurr or rm ~= p.lastMax then
        p.lastCurr, p.lastMax = rc, rm
        p.hp:SetText(rc .. '/' .. rm)
        if p.pct then
            if maxv > 0 and curr < maxv then
                p.pct:SetText(floor(curr / maxv * 100) .. '%')
            else
                p.pct:SetText('')
            end
        end
    end
end

local function PositionRaidIcon(p)
    if not cfg.showRaidIcon or not p.oldIcon then return end
    p.oldIcon:SetParent(p.overlay)
    p.oldIcon:SetWidth(cfg.raidIconSize)
    p.oldIcon:SetHeight(cfg.raidIconSize)
    p.oldIcon:ClearAllPoints()
    local side = cfg.raidIconSide
    if side == 'LEFT' then
        p.oldIcon:SetPoint('RIGHT', p.bar, 'LEFT', -6, 0)
    elseif side == 'TOP' then
        p.oldIcon:SetPoint('BOTTOM', p.bar, 'TOP', 0, 12)
    elseif side == 'BOTTOM' then
        p.oldIcon:SetPoint('TOP', p.bar, 'BOTTOM', 0, -6)
    else
        p.oldIcon:SetPoint('LEFT', p.bar, 'RIGHT', 6, 0)
    end
end

------------------------------------------------------------------ 钩子回调 --
local function OnPlateShow(bar)
    local p = bar.np
    if not p then return end

    p.small = (bar:GetScale() or 1) < 1
    p.tapped = false
    p.lastR, p.lastG, p.lastB = nil, nil, nil
    p.lastCurr, p.lastMax = nil, nil
    p.lastAlpha = nil
    p.displayName = nil
    p.lastTotText = nil
    p.lastTotR, p.lastTotG, p.lastTotB = nil, nil, nil
    if p.tot then p.tot:Hide() end
    p.isTarget = false
    p.plateHovered = false
    p.hovered = false
    p.slowElap = 0
    if p.oldName then p.oldName:SetAlpha(0) end
    KillOldLevel(p.oldLevel)
    UpdateBorder(p)

    ApplyLayout(p)
    UpdateName(p)
    UpdateLevel(p)
    UpdateHP(p)
    UpdateColor(p)
    p:Show()
end

local function OnPlateHide(bar)
    local p = bar.np
    if not p then return end
    p.isTarget = false
    p.plateHovered = false
    p.hovered = false
    UpdateBorder(p)
    UpdateTargetOfTarget(p, nil)
    if addon.ComboPoints then addon.ComboPoints:Hide(p) end
    if p.auras then p.auras:Hide() end
    p:Hide()
end

local function OnPlateEnter(frame)
    local p = frame.np
    if not p then return end
    p.plateHovered = true
    p.hovered = true
    UpdateBorder(p)
    if UnitName('mouseover') == p.nameText then
        CacheUnitClass('mouseover')
        p.tapped = (not UnitIsTappedByPlayer('mouseover') and UnitIsTapped('mouseover') and UnitCanAttack('player', 'mouseover')) and true or false
        UpdateColor(p)
        UpdateTargetOfTarget(p, 'mouseover')
        if addon.Auras then addon.Auras:UpdateUnit('mouseover', p) end
    end
end

local function OnPlateLeave(frame)
    local p = frame.np
    if not p then return end
    p.plateHovered = false
    p.hovered = (mouseoverName ~= nil and p.nameText == mouseoverName and UnitExists('mouseover')) and true or false
    UpdateBorder(p)
    if not p.isTarget and not p.hovered then
        UpdateTargetOfTarget(p, nil)
    end
end

local function OnPlateUpdate(bar, dt)
    local p = bar.np
    if not p then return end
    local frame = bar.npParent
    local alpha = frame:GetAlpha() or 1

    local isHov = p.plateHovered or (mouseoverName ~= nil and p.nameText == mouseoverName and UnitExists('mouseover'))
    if not isHov and mouseoverName ~= nil and not UnitExists('mouseover') then
        mouseoverName = nil
    end

    local isTgt = hasTarget and alpha == 1 and p.nameText == targetName
    local stateChanged = false
    if isHov ~= p.hovered then
        p.hovered = isHov and true or false
        stateChanged = true
    end
    if isTgt ~= p.isTarget then
        p.isTarget = isTgt
        stateChanged = true
        UpdateName(p)
        if isTgt then
            p.tapped = (not UnitIsTappedByPlayer('target') and UnitIsTapped('target') and UnitCanAttack('player', 'target')) and true or false
            UpdateColor(p)
            UpdateTargetOfTarget(p, 'target')
            if addon.Auras then addon.Auras:UpdateUnit('target', p) end
            if addon.ComboPoints then addon.ComboPoints:OnTarget() end
        else
            UpdateTargetOfTarget(p, p.hovered and 'mouseover' or nil)
            if addon.ComboPoints then addon.ComboPoints:UpdateTarget(p) end
        end
    elseif isTgt and addon.ComboPoints then
        addon.ComboPoints:UpdateTarget(p)
    end
    if stateChanged then
        UpdateBorder(p)
    end

    local desiredAlpha = 1
    if cfg.fadeOthers and hasTarget and not isTgt and not p.hovered then
        desiredAlpha = cfg.fadedAlpha or 0.5
    end
    if desiredAlpha ~= p.lastAlpha then
        p.lastAlpha = desiredAlpha
        p:SetAlpha(desiredAlpha)
    end

    p.slowElap = (p.slowElap or 0) - dt
    if p.slowElap <= 0 then
        p.slowElap = 0.25
        UpdateName(p)
        UpdateLevel(p)
        UpdateColor(p)
        if p.isTarget then
            UpdateTargetOfTarget(p, 'target')
        elseif p.hovered then
            UpdateTargetOfTarget(p, 'mouseover')
        end
    end
end

local function OnValueChanged(bar, val)
    local p = bar.np
    if p then UpdateHP(p, val) end
end

------------------------------------------------------------------ 点击控制 --
local emulRightClick
if not isAndroid and cfg.clickThrough == 2 then
    emulRightClick = CreateFrame('Frame', nil, UIParent)
    emulRightClick:Hide()
    emulRightClick:SetScript('OnUpdate', function(s)
        local self = s or this
        if not self.time or not self.frame then
            self:Hide()
            return
        end
        if not IsMouselooking() and self.time + 0.5 < GetTime() then
            self:Hide()
            return
        end
        if not IsMouselooking() then
            self.frame:Click('LeftButton')
            self:Hide()
        end
    end)
end

local function SetupClick(frame)
    if cfg.clickThrough <= 0 then
        frame:EnableMouse(false)
        return
    end
    frame:EnableMouse(true)
    if not isAndroid and cfg.clickThrough == 2 and not frame:GetScript('OnMouseDown') then
        frame:SetScript('OnMouseDown', function(s, btn)
            local button = btn or arg1
            if button == 'RightButton' then
                MouselookStart()
                emulRightClick.time = GetTime()
                emulRightClick.frame = s or this
                emulRightClick:Show()
            end
        end)
    end
end

------------------------------------------------------------------ 创建框体 --
local function CreatePlate(frame)
    local healthBar = frame:GetChildren()
    local border, glow, nameReg, levelReg, bossReg, iconReg = frame:GetRegions()

    -- 隐藏原生元素（healthBar 用 SetAlpha(0) 避免 UE5 蓝块且保留钩子/GetStatusBarColor）
    if border then border:SetTexture(nil) end
    if glow then glow:SetTexture(nil) end
    if bossReg then bossReg:SetTexture(nil) end
    if nameReg then
        nameReg:Hide()
        nameReg:SetAlpha(0)
    end
    KillOldLevel(levelReg)
    healthBar:SetStatusBarTexture('')
    healthBar:SetAlpha(0)

    local p = CreateFrame('Frame', nil, WorldFrame)
    p:SetPoint(cfg.anchor or 'CENTER', frame, cfg.anchor or 'CENTER', 0, cfg.yOffset or 0)
    p:SetFrameStrata('BACKGROUND')
    p:SetFrameLevel(1)

    p.oldBar   = healthBar
    p.oldName  = nameReg
    p.oldLevel = levelReg
    p.oldBoss  = bossReg
    p.oldIcon  = iconReg
    p.nameText = ''

    -- 血条
    p.bar = CreateFrame('StatusBar', nil, p)
    p.bar:SetPoint('CENTER', p, 'CENTER', 0, 0)
    p.bar:SetStatusBarTexture(cfg.barTexture or addon.SOLID_TEXTURE)

    -- 纯色背景与边框
    p.bg = p:CreateTexture(nil, 'BACKGROUND')
    p.bg:SetTexture(addon.SOLID_TEXTURE)
    p.bg:SetVertexColor(unpack(cfg.bgColor))

    if cfg.targetGlow then
        p.targetBorder = p:CreateTexture(nil, 'BORDER')
        p.targetBorder:SetTexture(addon.SOLID_TEXTURE)
        p.targetBorder:SetVertexColor(unpack(cfg.targetGlowColor))
        p.targetBorder:Hide()
    end

    -- 覆盖层（放文字、高亮、团队标记）
    p.overlay = CreateFrame('Frame', nil, p)
    p.overlay:SetAllPoints(p.bar)
    p.overlay:SetFrameLevel(p.bar:GetFrameLevel() + 1)

    -- 名字（独立 SetFont）
    p.name = p.overlay:CreateFontString(nil, 'ARTWORK')
    p.name:SetFont(cfg.nameFont, cfg.nameFontSize, cfg.nameFontFlags)
    p.name:SetJustifyH('CENTER')

    -- 血量（独立 SetFont，显示 当前/最大）
    p.hp = p.overlay:CreateFontString(nil, 'ARTWORK')
    p.hp:SetFont(cfg.hpFont, cfg.hpFontSize, cfg.hpFontFlags)
    p.hp:SetJustifyH('RIGHT')

    if cfg.showPercent then
        p.pct = p.overlay:CreateFontString(nil, 'ARTWORK')
        p.pct:SetFont(cfg.hpFont, cfg.hpFontSize - 1, cfg.hpFontFlags)
        p.pct:SetJustifyH('RIGHT')
        p.pct:SetAlpha(0.8)
    end

    if cfg.showLevel then
        p.level = p.overlay:CreateFontString(nil, 'ARTWORK')
        p.level:SetFont(cfg.levelFont, cfg.levelFontSize, cfg.levelFontFlags)
        p.level:SetJustifyH('RIGHT')
    end

    if cfg.showTargetOfTarget then
        p.tot = p.overlay:CreateFontString(nil, 'ARTWORK')
        p.tot:SetFont(cfg.totFont, cfg.totFontSize, cfg.totFontFlags)
        p.tot:SetJustifyH('LEFT')
        p.tot:Hide()
    end

    PositionRaidIcon(p)
    SetupClick(frame)

    frame.np = p
    healthBar.np = p
    healthBar.npParent = frame

    healthBar:HookScript('OnShow',         function(s) OnPlateShow(s or this) end)
    healthBar:HookScript('OnHide',         function(s) OnPlateHide(s or this) end)
    healthBar:HookScript('OnUpdate',       function(s, dt) OnPlateUpdate(s or this, dt or arg1 or 0) end)
    healthBar:HookScript('OnValueChanged', function(s, val) OnValueChanged(s or this, val or arg1) end)
    frame:HookScript(    'OnEnter',        function(s) OnPlateEnter(s or this) end)
    frame:HookScript(    'OnLeave',        function(s) OnPlateLeave(s or this) end)

    if addon.ComboPoints then addon.ComboPoints:Create(p) end
    if addon.Auras then addon.Auras:Create(p) end

    tinsert(addon.plates, p)
    if healthBar:IsVisible() then
        OnPlateShow(healthBar)
    else
        p:Hide()
    end
end

------------------------------------------------------------------ 扫描与入口 --
local function ScanWorldFrame()
    local count = WorldFrame:GetNumChildren()
    if count == addon.numChildren then return end
    local children = { WorldFrame:GetChildren() }
    for i = 1, count do
        local f = children[i]
        if f and not f.np and IsNameplate(f) then
            CreatePlate(f)
        end
    end
    addon.numChildren = count
end

local function ApplyNameplateVisibility()
    if cfg.showEnemyPlates then
        if ShowNameplates then ShowNameplates() end
    else
        if HideNameplates then HideNameplates() end
    end
    if cfg.showFriendlyPlates then
        if ShowFriendNameplates then ShowFriendNameplates() end
    else
        if HideFriendNameplates then HideFriendNameplates() end
    end
end

local pendingApply = nil
local function ApplyVisibilityDelayed()
    if not pendingApply then return end
    pendingApply = pendingApply - 0.1
    if pendingApply <= 0 then
        pendingApply = nil
        ApplyNameplateVisibility()
    end
end

local initialized = false
local function Initialize()
    if not initialized then
        initialized = true

        UpdateTargetCache()
        UpdateMouseoverCache()
        addon:RegisterEvent('PLAYER_TARGET_CHANGED', UpdateTargetCache)
        addon:RegisterEvent('UPDATE_MOUSEOVER_UNIT', UpdateMouseoverCache)
        addon:ScheduleRepeating(0.1, ScanWorldFrame)
        addon:ScheduleRepeating(0.1, ApplyVisibilityDelayed)

        if addon.ComboPoints then addon.ComboPoints:Init() end
        if addon.Auras then addon.Auras:Init() end
    end
    ApplyNameplateVisibility()
    pendingApply = 1.0 -- 进图/重载后 1 秒再应用一次，防止被客户端初始化覆盖
end

addon:RegisterEvent('PLAYER_LOGIN', Initialize)
addon:RegisterEvent('PLAYER_ENTERING_WORLD', Initialize)
