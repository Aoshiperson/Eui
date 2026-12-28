-- ============================================================================
-- EV_UnitFrames - Target Module
-- 功能：目标血条职业染色、确定数值血蓝显示（兼容 MobHealth）、32光环扩展、职业图标、信息、破甲
-- ============================================================================

local cfg = EVUF.Config

function EVUF.UpdateTargetHealthColor()
	EVUF.ApplyHealthBarColor(TargetFrameHealthBar, "target", cfg.TargetHpColorMode)
end

-- ------------------------------------------
-- 1. 目标血蓝精确数字（先清自带数值，兼容 MobHealth）
-- ------------------------------------------
local function HideBuiltInFS(fs)
	if not fs then return end
	local name = fs.GetName and fs:GetName()
	if name and string.find(name, "MobHealth") then return end
	fs:SetText("")
	fs:SetAlpha(0)
	fs:Hide()
	fs.Show = function() end
end

local function SuppressTargetBars()
	if TargetFrameHealthBar then
		if TargetFrameHealthBar.TextString then
			HideBuiltInFS(TargetFrameHealthBar.TextString)
			TargetFrameHealthBar.TextString = nil
		end
		if TargetFrameHealthBar.GetRegions then
			for _, region in ipairs({ TargetFrameHealthBar:GetRegions() }) do
				if region and region.GetObjectType and region:GetObjectType() == "FontString" then
					HideBuiltInFS(region)
				end
			end
		end
	end
	if TargetFrameManaBar then
		if TargetFrameManaBar.TextString then
			HideBuiltInFS(TargetFrameManaBar.TextString)
			TargetFrameManaBar.TextString = nil
		end
		if TargetFrameManaBar.GetRegions then
			for _, region in ipairs({ TargetFrameManaBar:GetRegions() }) do
				if region and region.GetObjectType and region:GetObjectType() == "FontString" then
					HideBuiltInFS(region)
				end
			end
		end
	end
	for _, name in ipairs({
		"TargetFrameHealthBarText",
		"TargetHPText",
		"TargetHPPercText",
		"TargetFrameManaBarText",
		"TargetMPText",
		"TargetMPPercText",
		"TargetManaText",
	}) do
		HideBuiltInFS(EVUF.GetGlobal(name))
	end
end

local function IsExactTargetHealth(mhp)
	if not mhp or mhp <= 0 then return false end
	if mhp ~= 100 then return true end
	return UnitIsUnit("target", "player")
		or UnitIsUnit("target", "pet")
		or UnitInParty("target")
		or UnitInRaid("target")
end

local targetOverlay = CreateFrame("Frame", "EVUF_TargetOverlay", TargetFrame)
targetOverlay:SetWidth(232)
targetOverlay:SetHeight(100)
targetOverlay:SetPoint("TOPLEFT", TargetFrame, "TOPLEFT", 0, 0)
local barLvl = TargetFrameHealthBar and (TargetFrameHealthBar:GetFrameLevel() + 3) or (TargetFrame:GetFrameLevel() + 4)
targetOverlay:SetFrameLevel(barLvl)

local targetHPText = targetOverlay:CreateFontString(nil, "OVERLAY", "TextStatusBarTextSmall")
targetHPText:SetTextColor(1, 1, 1, 1)
if TargetFrameHealthBar then
	targetHPText:SetPoint("CENTER", TargetFrameHealthBar, "CENTER", 0, 0)
end

local targetMPText = targetOverlay:CreateFontString(nil, "OVERLAY", "TextStatusBarTextSmall")
targetMPText:SetTextColor(1, 1, 1, 1)
if TargetFrameManaBar then
	targetMPText:SetPoint("CENTER", TargetFrameManaBar, "CENTER", 0, 0)
end

if cfg.TargetHpMp then
	SuppressTargetBars()
else
	targetHPText:Hide()
	targetMPText:Hide()
end

local lastHP, lastMP = nil, nil
local function UpdateTargetHpMp()
	if not cfg.TargetHpMp then return end
	SuppressTargetBars()

	if not UnitExists("target") then
		if lastHP ~= "" then targetHPText:SetText(""); lastHP = "" end
		if lastMP ~= "" then targetMPText:SetText(""); lastMP = "" end
		return
	end

	local chp, mhp = UnitHealth("target") or 0, UnitHealthMax("target") or 0
	local hpStr = ""
	if chp > 0 and IsExactTargetHealth(mhp) then
		hpStr = EVUF.FormatNumber(chp) .. " / " .. EVUF.FormatNumber(mhp)
	end
	if hpStr ~= lastHP then
		targetHPText:SetText(hpStr)
		lastHP = hpStr
	end

	local cmp, mmp = UnitMana("target") or 0, UnitManaMax("target") or 0
	local mpStr = (cmp > 0) and (EVUF.FormatNumber(cmp) .. " / " .. EVUF.FormatNumber(mmp)) or ""
	if mpStr ~= lastMP then
		targetMPText:SetText(mpStr)
		lastMP = mpStr
	end
end

-- ------------------------------------------
-- 2. 目标职业/生物类型小图标（右键跟随）
-- ------------------------------------------
local targetIconFrame = CreateFrame("Frame", "EVUF_TargetPortrait", TargetFrame)
targetIconFrame:Hide()
targetIconFrame:EnableMouse(true)
targetIconFrame:SetWidth(30)
targetIconFrame:SetHeight(30)
targetIconFrame:SetPoint("TOPLEFT", TargetFrame, "TOPLEFT", 120, -2)
targetIconFrame:SetFrameLevel(TargetFrame:GetFrameLevel() + 2)

local targetIconTex = targetIconFrame:CreateTexture(nil, "ARTWORK")
targetIconTex:SetWidth(20)
targetIconTex:SetHeight(20)
targetIconTex:SetPoint("TOPLEFT", targetIconFrame, "TOPLEFT", 5, -5)

local targetIconBorder = targetIconFrame:CreateTexture(nil, "OVERLAY")
targetIconBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
targetIconBorder:SetWidth(52)
targetIconBorder:SetHeight(52)
targetIconBorder:SetPoint("TOPLEFT", targetIconFrame, "TOPLEFT", 0, 0)

targetIconFrame:SetScript("OnMouseDown", function(self, btn)
	if (btn or arg1) == "RightButton" and UnitIsPlayer("target") then
		FollowUnit("target")
	end
end)

function EVUF.UpdateTargetIcon(portrait)
	EVUF.ApplyUnitIcon(
		portrait or TargetPortrait,
		targetIconFrame,
		targetIconTex,
		"target",
		cfg.TargetClassIconBig,
		cfg.TargetClassIconSmall
	)
end

-- ------------------------------------------
-- 3. 目标信息文字 & 破甲值
-- ------------------------------------------
local infoText = targetOverlay:CreateFontString(nil, "OVERLAY", "GameTooltipTextSmall")
infoText:SetPoint("TOPLEFT", TargetFrame, "TOPLEFT", 5, -7)
infoText:SetTextColor(1, 0.75, 0)
infoText:SetShadowOffset(1, -1)
infoText:SetShadowColor(0, 0, 0, 1)

local sunderText = targetOverlay:CreateFontString(nil, "OVERLAY", "GameTooltipText")
sunderText:SetPoint("TOPLEFT", TargetFrame, "TOPLEFT", 147, 2)
sunderText:SetTextColor(1, 0.75, 0)
sunderText:SetShadowOffset(1, -1)
sunderText:SetShadowColor(0, 0, 0, 1)

local function UpdateTargetInfo()
	if not cfg.TargetInfo or not UnitExists("target") then
		infoText:SetText("")
		return
	end
	local s = ""
	local isElite = 0
	if cfg.TargetInfoLevel then
		local lvl = UnitLevel("target")
		lvl = (lvl and lvl >= 1) and lvl or "??"
		s = s .. string.format("%s级", lvl) .. " "
	end
	if cfg.TargetInfoElite then
		local clf = UnitClassification("target")
		if clf and clf ~= "normal" and (UnitHealth("target") or 0) > 0 then
			isElite = 1
			if clf == "elite" then s = s .. "精英 "
			elseif clf == "worldboss" then s = s .. "|cffffffff首领|r "
			elseif clf == "rare" then s = s .. "|cffffffff稀有|r "
			elseif clf == "rareelite" then s = s .. "|cffffffff稀有精英|r "
			end
		end
	end
	if cfg.TargetInfoRace and isElite == 0 then
		if UnitRace("target") and UnitIsPlayer("target") then
			s = s .. UnitRace("target") .. " "
		elseif UnitPlayerControlled("target") and UnitCreatureFamily("target") then
			s = s .. UnitCreatureFamily("target") .. " "
		elseif UnitCreatureType("target") then
			s = s .. UnitCreatureType("target") .. " "
		end
	end
	if cfg.TargetInfoClass then
		local class = UnitClass("target")
		if class then s = s .. class end
	end
	infoText:SetText(s)
end

local lastSunder = nil
local function UpdateTargetSunder()
	if not cfg.TargetSunder or not UnitExists("target") then
		if lastSunder ~= "" then sunderText:SetText(""); lastSunder = "" end
		return
	end
	local val = 0
	for i = 1, 32 do
		local tex, stacks = UnitDebuff("target", i)
		if not tex then break end
		if stacks and tex == "Interface\\Icons\\Ability_Warrior_Sunder" then
			val = stacks * 450
			break
		end
	end
	local str = ""
	if val > 0 then
		local color = (val < 900 and "|cffffffff") or (val < 2250 and "|cffffff00") or "|cffff0000"
		str = "破甲 " .. color .. val .. "|r"
	end
	if str ~= lastSunder then
		sunderText:SetText(str)
		lastSunder = str
	end
end

-- ------------------------------------------
-- 4. 目标 32 Buff / 32 Debuff 扩展与按需重排
-- ------------------------------------------
local lastBs, lastDebuffTop = nil, nil
if cfg.TargetAuras and TargetFrame then
	MAX_TARGET_DEBUFFS = 32
	MAX_TARGET_BUFFS = 32

	for i = 1, 32 do
		local buff = EVUF.GetGlobal("TargetFrameBuff" .. i)
		if not buff then
			buff = CreateFrame("Button", "TargetFrameBuff" .. i, TargetFrame, "TargetBuffButtonTemplate")
			buff:SetID(i)
			buff:Hide()
		end
		if not buff.Count then
			buff.Count = buff:CreateFontString(nil, "ARTWORK", "NumberFontNormalSmall")
			buff.Count:SetPoint("BOTTOMRIGHT", 0, 0)
		end
		if i == 6 or i == 11 or i == 16 or i == 21 or i == 26 then
			buff:SetPoint("TOP", "TargetFrameBuff" .. (i - 5), "BOTTOM", 0, -3)
		elseif i > 1 then
			buff:SetPoint("LEFT", "TargetFrameBuff" .. (i - 1), "RIGHT", 3, 0)
		end
	end

	for i = 1, 32 do
		local debuff = EVUF.GetGlobal("TargetFrameDebuff" .. i)
		if not debuff then
			debuff = CreateFrame("Button", "TargetFrameDebuff" .. i, TargetFrame, "TargetDebuffButtonTemplate")
			debuff:SetID(i)
			debuff:Hide()
		end
	end
end

local function UpdateTargetAuras()
	if not cfg.TargetAuras or not TargetFrame or not UnitExists("target") then return end

	-- 隐藏所有未使用的空槽位，避免出现空方框
	for i = 1, 32 do
		local bf = EVUF.GetGlobal("TargetFrameBuff" .. i)
		if bf and not UnitBuff("target", i) then
			bf:Hide()
		end
		local df = EVUF.GetGlobal("TargetFrameDebuff" .. i)
		if df and not UnitDebuff("target", i) then
			df:Hide()
		end
	end

	local b1 = EVUF.GetGlobal("TargetFrameBuff1")
	local d1 = EVUF.GetGlobal("TargetFrameDebuff1")
	if b1 and d1 then
		if cfg.TargetDebuffTop then
			d1:SetPoint("TOPLEFT", "TargetFrame", "BOTTOMLEFT", 5, 103)
			b1:SetPoint("TOPLEFT", "TargetFrame", "BOTTOMLEFT", 5, 32)
		elseif UnitIsFriend("player", "target") then
			b1:SetPoint("TOPLEFT", "TargetFrame", "BOTTOMLEFT", 5, 32)
			local anchor = "TargetFrameBuff1"
			for _, idx in ipairs({ 26, 21, 16, 11, 6 }) do
				local f = EVUF.GetGlobal("TargetFrameBuff" .. idx)
				if f and f:IsShown() then anchor = "TargetFrameBuff" .. idx; break end
			end
			d1:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
		else
			d1:SetPoint("TOPLEFT", "TargetFrame", "BOTTOMLEFT", 5, 32)
			local anchor = "TargetFrameDebuff1"
			for _, idx in ipairs({ 26, 21, 16, 11, 6 }) do
				local f = EVUF.GetGlobal("TargetFrameDebuff" .. idx)
				if f and f:IsShown() then anchor = "TargetFrameDebuff" .. idx; break end
			end
			b1:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
		end

		if lastDebuffTop ~= cfg.TargetDebuffTop then
			local yo = cfg.TargetDebuffTop and 45 or -3
			for i = 6, 32 do
				local df = EVUF.GetGlobal("TargetFrameDebuff" .. i)
				if df then
					df:ClearAllPoints()
					if i == 6 or i == 11 or i == 16 or i == 21 or i == 26 then
						df:SetPoint("TOPLEFT", "TargetFrameDebuff" .. (i - 5), "BOTTOMLEFT", 0, yo)
					else
						df:SetPoint("LEFT", "TargetFrameDebuff" .. (i - 1), "RIGHT", 3, 0)
					end
				end
			end
		end
	end

	local bs, dbbs = 21, 23
	if TargetofTargetFrame and TargetofTargetFrame:IsShown() and (UnitBuff("target", 5) or UnitDebuff("target", 5)) then
		bs, dbbs = 17, 19
	end

	if lastBs ~= bs or lastDebuffTop ~= cfg.TargetDebuffTop then
		for j = 1, 32 do
			local bf = EVUF.GetGlobal("TargetFrameBuff" .. j)
			local df = EVUF.GetGlobal("TargetFrameDebuff" .. j)
			local db = EVUF.GetGlobal("TargetFrameDebuff" .. j .. "Border")
			if bf then bf:SetWidth(bs); bf:SetHeight(bs) end
			if df then df:SetWidth(bs); df:SetHeight(cfg.TargetDebuffTop and 21 or bs) end
			if db then db:SetWidth(dbbs); db:SetHeight(cfg.TargetDebuffTop and 23 or dbbs) end
		end
		lastBs = bs
	end
	lastDebuffTop = cfg.TargetDebuffTop
end

if cfg.TargetAuras and TargetDebuffButton_Update then
	local orig_TargetDebuffButton_Update = TargetDebuffButton_Update
	TargetDebuffButton_Update = function()
		orig_TargetDebuffButton_Update()
		UpdateTargetAuras()
	end
end

-- ------------------------------------------
-- 5. 事件分发与初始化
-- ------------------------------------------
function EVUF.InitTarget()
	if cfg.TargetHpMp then SuppressTargetBars() end
	EVUF.UpdateTargetHealthColor()
	UpdateTargetHpMp()
	UpdateTargetInfo()
	UpdateTargetSunder()
	UpdateTargetAuras()
	EVUF.UpdateTargetIcon(TargetPortrait)
end

local targetEvents = CreateFrame("Frame", nil, UIParent)
targetEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
targetEvents:RegisterEvent("UNIT_FACTION")
targetEvents:RegisterEvent("UNIT_HEALTH")
targetEvents:RegisterEvent("UNIT_MANA")
targetEvents:RegisterEvent("UNIT_RAGE")
targetEvents:RegisterEvent("UNIT_FOCUS")
targetEvents:RegisterEvent("UNIT_ENERGY")
targetEvents:RegisterEvent("UNIT_DISPLAYPOWER")
targetEvents:RegisterEvent("UNIT_AURA")
targetEvents:SetScript("OnEvent", function(self, ev, a1)
	ev = ev or event
	a1 = a1 or arg1
	if ev == "PLAYER_TARGET_CHANGED" then
		EVUF.UpdateTargetHealthColor()
		UpdateTargetHpMp()
		UpdateTargetInfo()
		UpdateTargetSunder()
		UpdateTargetAuras()
	elseif ev == "UNIT_FACTION" and a1 == "target" then
		EVUF.UpdateTargetHealthColor()
	elseif ev == "UNIT_AURA" and a1 == "target" then
		UpdateTargetSunder()
		UpdateTargetAuras()
	elseif a1 == "target" then
		if ev == "UNIT_HEALTH" then EVUF.UpdateTargetHealthColor() end
		UpdateTargetHpMp()
	end
end)
