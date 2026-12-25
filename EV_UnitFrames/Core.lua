-- ============================================================================
-- EV_UnitFrames - Core & Config (Lua 5.1 / Emberveil 适配)
-- 仅保留：玩家 / 目标 / 目标的目标（无 XML、无设置界面、全部硬编码）
-- ============================================================================

EVUF = EVUF or {}

-- ==========================================
-- 硬编码配置区（直接修改下方数值即可）
-- ==========================================
EVUF.Config = {
	-- 材质路径（保留原 EN_UnitFrames/media 即可复用；若找不到则自动降级）
	MediaPath = "Interface\\AddOns\\EV_UnitFrames\\media\\",
	UseWanFormat = false,           -- 是否使用“万”单位缩写（false = 显示完整数字）

	-- [玩家设置]
	PlayerHpMp = true,              -- 玩家血蓝/怒气/能量精确数字（先清自带数值再贴上）
	PlayerBorder = "none",          -- "none" | "elite" | "rare" | "rareelite"
	PlayerHpColorMode = "class",    -- "class" (职业染色) | "health" (按血量变色) | "default" (原生绿色)
	PlayerClassIconBig = false,     -- 玩家大头像替换为职业图标
	PlayerClassIconSmall = false,   -- 玩家右上角小职业图标
	PlayerCustomPos = false,        -- 是否自定义玩家头像坐标
	PlayerPosX = -19,
	PlayerPosY = -4,
	PowerTick = true,               -- 能量/法力恢复监视条
	LoseControl = true,             -- 玩家头像被控制技能图标与倒计时

	-- [目标设置]
	TargetHpMp = true,              -- 目标血蓝精确数字（先清自带数值再贴上）
	TargetHpColorMode = "class",    -- "class" (玩家职业/NPC阵营染色) | "health" (按血量变色) | "reaction" (仅阵营染色) | "default"
	TargetClassIconBig = false,     -- 目标大头像替换为职业/生物图标
	TargetClassIconSmall = true,    -- 目标小职业/生物图标（右键可跟随）
	TargetAuras = true,             -- 目标 32 Buff / 32 Debuff 扩展与自动排列
	TargetDebuffTop = false,        -- 目标 Debuff 固定在上方
	TargetInfo = false,             -- 目标等级/种族/职业文字
	TargetInfoLevel = true,
	TargetInfoRace = true,
	TargetInfoClass = true,
	TargetInfoElite = true,
	TargetSunder = true,            -- 目标破甲值显示

	-- [目标的目标 (ToT) 设置]
	ToTEnhance = true,              -- 增强原生 TargetofTargetFrame
	ToTHpText = true,
	ToTHpNum = false,
	ToTHpPct = true,
	ToTMpText = true,
	ToTMpNum = false,
	ToTMpPct = true,
	ToTColorMode = "class",         -- "class" | "health" | "custom" | "default"
	ToTCustomColor = { 0, 1, 0, 1 },
	ToTHideDebuffs = true,          -- 隐藏 ToT 上的 Debuff 图标
	ToTDebuffAnchorFix = true,      -- 适配 ToT Debuff 锚点

	-- [可选迷你文字版 ToT]（默认关闭，避免与原生 ToT 重复及与破甲重叠）
	MiniToT = false,
	MiniToTBars = false,
	MiniToTPct = true,
	MiniToTPctColor = true,
	MiniToTAggroSound = true,
}

EVUF.PlayerName = UnitName("player") or "Unknown"

-- ==========================================
-- 通用工具函数
-- ==========================================
function EVUF.GetGlobal(name)
	if _G and _G[name] ~= nil then
		return _G[name]
	end
	if getglobal then
		return getglobal(name)
	end
	return nil
end

function EVUF.FormatNumber(num)
	if not num then return "" end
	if EVUF.Config.UseWanFormat and num >= 10000 then
		return string.format("%.1f万", num / 10000)
	end
	return tostring(num)
end

local CLASS_COLORS = {
	WARRIOR = { 0.78, 0.61, 0.43 },
	MAGE    = { 0.41, 0.80, 0.94 },
	ROGUE   = { 1.00, 0.96, 0.41 },
	DRUID   = { 1.00, 0.49, 0.04 },
	HUNTER  = { 0.67, 0.83, 0.45 },
	SHAMAN  = { 0.14, 0.35, 1.00 },
	PRIEST  = { 1.00, 1.00, 1.00 },
	WARLOCK = { 0.58, 0.51, 0.79 },
	PALADIN = { 0.96, 0.55, 0.73 },
}

local REACTION_COLORS = {
	{ 1.0, 0.0, 0.0 },
	{ 1.0, 0.0, 0.0 },
	{ 1.0, 0.5, 0.0 },
	{ 1.0, 1.0, 0.0 },
	{ 0.0, 1.0, 0.0 },
	{ 0.0, 1.0, 0.0 },
	{ 0.0, 1.0, 0.0 },
}

function EVUF.GetReactionColor(unit)
	if not unit then return 0, 1, 0 end
	if UnitIsTapped(unit) and not UnitIsTappedByPlayer(unit) then
		return 0.5, 0.5, 0.5
	end
	local reaction = UnitReaction(unit, "player")
	local rc = reaction and REACTION_COLORS[reaction]
	if rc then return rc[1], rc[2], rc[3] end
	return 0, 1, 0
end

function EVUF.GetUnitColor(unit)
	if not unit then return 0, 1, 0 end
	if UnitIsPlayer(unit) then
		local _, class = UnitClass(unit)
		local c = class and CLASS_COLORS[class]
		if c then return c[1], c[2], c[3] end
	end
	return EVUF.GetReactionColor(unit)
end

function EVUF.GetPercentColor(val, maxVal)
	if not val or not maxVal or maxVal <= 0 then return 0, 1, 0 end
	local p = val / maxVal
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	local r = (1 - p) * 2
	local g = p * 2
	if r > 1 then r = 1 end
	if g > 1 then g = 1 end
	return r, g, 0
end

function EVUF.ApplyHealthBarColor(bar, unit, mode)
	if not bar or not unit or not UnitExists(unit) then return end
	if mode == "default" then return end
	local r, g, b = 0, 1, 0
	if mode == "class" then
		r, g, b = EVUF.GetUnitColor(unit)
	elseif mode == "health" then
		r, g, b = EVUF.GetPercentColor(UnitHealth(unit) or 0, UnitHealthMax(unit) or 0)
	elseif mode == "reaction" then
		r, g, b = EVUF.GetReactionColor(unit)
	end
	bar:SetStatusBarColor(r, g, b)
end

-- 清除原生/客户端自带的状态栏文字，防止与插件数值重叠
local function HideFontString(fs)
	if not fs then return end
	fs:SetText("")
	fs:SetAlpha(0)
	fs:Hide()
	fs.Show = function() end
end

function EVUF.SuppressBarText(bar, extraNames)
	if bar then
		if bar.TextString then
			HideFontString(bar.TextString)
			bar.TextString = nil
		end
		if bar.GetRegions then
			for _, region in ipairs({ bar:GetRegions() }) do
				if region and region.GetObjectType and region:GetObjectType() == "FontString" then
					HideFontString(region)
				end
			end
		end
		local barName = bar.GetName and bar:GetName()
		if barName then
			HideFontString(EVUF.GetGlobal(barName .. "Text"))
		end
	end
	if extraNames then
		for _, name in ipairs(extraNames) do
			HideFontString(EVUF.GetGlobal(name))
		end
	end
end

-- ==========================================
-- 职业与生物类型图标共享逻辑（供 Player / Target 复用）
-- ==========================================
local CLASS_COORDS = {
	WARRIOR = { 0, 0.25, 0, 0.25 },
	MAGE    = { 0.25, 0.49609375, 0, 0.25 },
	ROGUE   = { 0.49609375, 0.7421875, 0, 0.25 },
	DRUID   = { 0.7421875, 0.98828125, 0, 0.25 },
	HUNTER  = { 0, 0.25, 0.25, 0.5 },
	SHAMAN  = { 0.25, 0.49609375, 0.25, 0.5 },
	PRIEST  = { 0.49609375, 0.7421875, 0.25, 0.5 },
	WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
	PALADIN = { 0, 0.25, 0.5, 0.75 },
}

local TYPE_COORDS = {
	["野兽"]     = { 0, 0.25, 0, 0.25 },           ["Beast"]      = { 0, 0.25, 0, 0.25 },
	["龙类"]     = { 0.25, 0.49609375, 0, 0.25 },   ["Dragonkin"]  = { 0.25, 0.49609375, 0, 0.25 },
	["恶魔"]     = { 0.49609375, 0.7421875, 0, 0.25 }, ["Demon"]   = { 0.49609375, 0.7421875, 0, 0.25 },
	["元素生物"] = { 0.7421875, 0.98828125, 0, 0.25 }, ["Elemental"]= { 0.7421875, 0.98828125, 0, 0.25 },
	["巨人"]     = { 0, 0.25, 0.25, 0.5 },          ["Giant"]      = { 0, 0.25, 0.25, 0.5 },
	["亡灵"]     = { 0.25, 0.49609375, 0.25, 0.5 }, ["Undead"]     = { 0.25, 0.49609375, 0.25, 0.5 },
	["人型生物"] = { 0.49609375, 0.7421875, 0.25, 0.5 }, ["Humanoid"] = { 0.49609375, 0.7421875, 0.25, 0.5 },
	["小动物"]   = { 0.7421875, 0.98828125, 0.25, 0.5 }, ["Critter"]  = { 0.7421875, 0.98828125, 0.25, 0.5 },
	["机械"]     = { 0, 0.25, 0.5, 0.75 },          ["Mechanical"] = { 0, 0.25, 0.5, 0.75 },
	["图腾"]     = { 0.25, 0.49609375, 0.5, 0.75 }, ["Totem"]      = { 0.25, 0.49609375, 0.5, 0.75 },
}

function EVUF.ApplyUnitIcon(portrait, smallFrame, smallIcon, unit, useBig, useSmall)
	if not portrait then return end
	portrait:SetTexCoord(0, 1, 0, 1)

	local tex, coords
	local classLoc, class = UnitClass(unit)
	if classLoc and UnitIsPlayer(unit) and class and CLASS_COORDS[class] then
		tex = EVUF.Config.MediaPath .. "EN_ClassIcon"
		coords = CLASS_COORDS[class]
	elseif not UnitIsPlayer(unit) then
		local ctype = UnitCreatureType(unit)
		if ctype and ctype ~= "未指定" and ctype ~= "Not specified" and TYPE_COORDS[ctype] then
			tex = EVUF.Config.MediaPath .. "EN_TypeIcon"
			coords = TYPE_COORDS[ctype]
		end
	end

	if tex and coords then
		if useBig then
			portrait:SetTexture(tex)
			portrait:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		end
		if smallFrame and smallIcon then
			if useSmall then
				smallIcon:SetTexture(tex)
				smallIcon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
				smallFrame:Show()
			else
				smallFrame:Hide()
			end
		end
	elseif smallFrame then
		smallFrame:Hide()
	end
end

-- ==========================================
-- 钩住原生头像与血条着色刷新 + 登录初始化
-- ==========================================
local orig_UnitFrame_OnEvent = UnitFrame_OnEvent
UnitFrame_OnEvent = function(self, ev, a1)
	if orig_UnitFrame_OnEvent then orig_UnitFrame_OnEvent(self, ev, a1) end
	local f = self or this
	ev = ev or event
	a1 = a1 or arg1
	if f and ev == "UNIT_PORTRAIT_UPDATE" and a1 == f.unit and EVUF.OnPortraitUpdate then
		EVUF.OnPortraitUpdate(f.portrait, f.unit)
	end
end

local orig_UnitFrame_Update = UnitFrame_Update
UnitFrame_Update = function(self)
	if orig_UnitFrame_Update then orig_UnitFrame_Update(self) end
	local f = self or this
	if f and EVUF.OnPortraitUpdate then
		EVUF.OnPortraitUpdate(f.portrait, f.unit)
	end
end

if HealthBar_OnValueChanged then
	local orig_HealthBar_OnValueChanged = HealthBar_OnValueChanged
	HealthBar_OnValueChanged = function(value, smooth)
		orig_HealthBar_OnValueChanged(value, smooth)
		if this == PlayerFrameHealthBar and EVUF.UpdatePlayerHealthColor then
			EVUF.UpdatePlayerHealthColor()
		elseif this == TargetFrameHealthBar and EVUF.UpdateTargetHealthColor then
			EVUF.UpdateTargetHealthColor()
		end
	end
end

if TargetFrame_CheckFaction then
	local orig_TargetFrame_CheckFaction = TargetFrame_CheckFaction
	TargetFrame_CheckFaction = function()
		orig_TargetFrame_CheckFaction()
		if EVUF.UpdateTargetHealthColor then
			EVUF.UpdateTargetHealthColor()
		end
	end
end

function EVUF.OnPortraitUpdate(portrait, unit)
	if unit == "player" and EVUF.UpdatePlayerIcon then
		EVUF.UpdatePlayerIcon(portrait)
	elseif unit == "target" and EVUF.UpdateTargetIcon then
		EVUF.UpdateTargetIcon(portrait)
	end
end

local coreFrame = CreateFrame("Frame", "EVUF_CoreFrame", UIParent)
coreFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
coreFrame:SetScript("OnEvent", function()
	EVUF.PlayerName = UnitName("player") or "Unknown"
	if EVUF.InitPlayer then EVUF.InitPlayer() end
	if EVUF.InitTarget then EVUF.InitTarget() end
	if EVUF.InitToT then EVUF.InitToT() end
end)
