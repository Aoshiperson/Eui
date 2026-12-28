-- ============================================================================
-- EV_UnitFrames - TargetOfTarget Module
-- 功能：原生 TargetofTargetFrame 增强（先清自带再贴上）+ 可选迷你文字版 ToT
-- ============================================================================

local cfg = EVUF.Config
local TOT_INTERVAL = 0.1

local function SuppressToTBars()
	EVUF.SuppressBarText(TargetofTargetHealthBar, { "TargetofTargetHealthBarText" })
	EVUF.SuppressBarText(TargetofTargetManaBar, { "TargetofTargetManaBarText" })
end

-- ------------------------------------------
-- 1. 原生 TargetofTargetFrame 增强
-- ------------------------------------------
local totParent = TargetofTargetTextureFrame or TargetofTargetFrame
local totHPText, totMPText

if cfg.ToTEnhance and totParent then
	SuppressToTBars()
	if TargetofTargetHealthBar then
		totHPText = totParent:CreateFontString(nil, "OVERLAY")
		totHPText:SetPoint("CENTER", TargetofTargetHealthBar, "CENTER", 0, 0)
		totHPText:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
		totHPText:SetTextColor(1, 1, 1)
	end
	if TargetofTargetManaBar then
		totMPText = totParent:CreateFontString(nil, "OVERLAY")
		totMPText:SetPoint("CENTER", TargetofTargetManaBar, "CENTER", 0, 0)
		totMPText:SetFont("Fonts\\FRIZQT__.TTF", 8, "OUTLINE")
		totMPText:SetTextColor(1, 1, 1)
	end
end

local lastHP, lastMP, lastPType = nil, nil, nil
local lastR, lastG, lastB = nil, nil, nil

local function UpdateNativeToT()
	if not cfg.ToTEnhance then return end
	SuppressToTBars()

	if cfg.ToTHideDebuffs then
		for i = 1, 4 do
			local df = EVUF.GetGlobal("TargetofTargetFrameDebuff" .. i)
			if df and df:IsShown() then df:Hide() end
		end
	end

	if cfg.ToTDebuffAnchorFix and TargetofTargetFrameDebuff1 then
		if TargetofTargetTexture2 and UnitExists("targettarget") then
			TargetofTargetFrameDebuff1:SetPoint("TOPLEFT", "TargetofTargetTexture2", "TOPRIGHT", 4, -10)
		elseif TargetofTargetFrame then
			TargetofTargetFrameDebuff1:SetPoint("TOPLEFT", "TargetofTargetFrame", "TOPRIGHT", 4, -10)
		end
	end

	if not UnitExists("target") or not UnitExists("targettarget") then
		if totHPText and lastHP ~= "" then totHPText:SetText(""); lastHP = "" end
		if totMPText and lastMP ~= "" then totMPText:SetText(""); lastMP = "" end
		return
	end

	local chp, mhp = UnitHealth("targettarget") or 0, UnitHealthMax("targettarget") or 0
	local cmp, mmp = UnitMana("targettarget") or 0, UnitManaMax("targettarget") or 0

	if totHPText then
		local str = ""
		if chp > 0 and mhp > 0 and cfg.ToTHpText then
			local n = cfg.ToTHpNum and (EVUF.FormatNumber(chp) .. "/" .. EVUF.FormatNumber(mhp)) or ""
			local p = cfg.ToTHpPct and (math.floor(chp * 100 / mhp) .. "%") or ""
			str = (n ~= "" and p ~= "") and (n .. " " .. p) or (n .. p)
		end
		if str ~= lastHP then totHPText:SetText(str); lastHP = str end
	end

	if TargetofTargetHealthBar and chp > 0 and mhp > 0 then
		local r, g, b, a = 0, 1, 0, 1
		if cfg.ToTColorMode == "class" then
			r, g, b = EVUF.GetUnitColor("targettarget")
		elseif cfg.ToTColorMode == "health" then
			r, g, b = EVUF.GetPercentColor(chp, mhp)
		elseif cfg.ToTColorMode == "custom" then
			r, g, b, a = cfg.ToTCustomColor[1], cfg.ToTCustomColor[2], cfg.ToTCustomColor[3], cfg.ToTCustomColor[4]
		end
		if r ~= lastR or g ~= lastG or b ~= lastB then
			TargetofTargetHealthBar:SetStatusBarColor(r, g, b, a)
			lastR, lastG, lastB = r, g, b
		end
	end

	if totMPText then
		local str = ""
		if cmp > 0 and mmp > 0 and cfg.ToTMpText then
			local n = cfg.ToTMpNum and (EVUF.FormatNumber(cmp) .. "/" .. EVUF.FormatNumber(mmp)) or ""
			local p = cfg.ToTMpPct and (math.floor(cmp * 100 / mmp) .. "%") or ""
			str = (n ~= "" and p ~= "") and (n .. " " .. p) or (n .. p)
		end
		if str ~= lastMP then totMPText:SetText(str); lastMP = str end
	end

	if TargetofTargetManaBar then
		local ptype = UnitPowerType("targettarget")
		if ptype ~= lastPType then
			local c = ptype and ManaBarColor and ManaBarColor[ptype]
			if c then
				TargetofTargetManaBar:SetStatusBarColor(c.r, c.g, c.b)
				lastPType = ptype
			end
		end
	end
end

-- ------------------------------------------
-- 2. 可选迷你文字版 ToT + OT 警报
-- ------------------------------------------
local miniBtn, miniName, miniBars, miniHP, miniMP, miniPct
local aggroSoundPlayed, blinkTick = false, 0
local lastMiniName, lastMiniHp, lastMiniMaxHp, lastMiniMp, lastMiniMaxMp, lastMiniPct, lastMiniPType

if cfg.MiniToT and TargetFrame then
	miniBtn = CreateFrame("Button", "EVUF_MiniToT", TargetFrame)
	miniBtn:Hide()
	miniBtn:SetWidth(100)
	miniBtn:SetHeight(30)
	miniBtn:SetPoint("TOPLEFT", TargetFrame, "TOPLEFT", 147, 2)
	miniBtn:SetScript("OnClick", function() TargetUnit("targettarget") end)

	miniName = miniBtn:CreateFontString(nil, "OVERLAY", "GameTooltipText")
	miniName:SetPoint("TOPLEFT", miniBtn, "TOPLEFT", 0, 0)
	miniName:SetTextColor(1, 0.75, 0)
	miniName:SetShadowOffset(1, -1)
	miniName:SetShadowColor(0, 0, 0, 1)

	miniBars = CreateFrame("Frame", nil, miniBtn)
	miniBars:Hide()

	miniHP = CreateFrame("StatusBar", nil, miniBars, "TextStatusBar")
	miniHP:SetWidth(60); miniHP:SetHeight(5)
	miniHP:SetPoint("TOPLEFT", miniName, "BOTTOMLEFT", 33, -2)
	miniHP:SetStatusBarTexture("Interface\\TargetingFrame\\UI-TargetingFrame-BarFill")
	miniHP:SetStatusBarColor(0, 1, 0)

	miniMP = CreateFrame("StatusBar", nil, miniBars, "TextStatusBar")
	miniMP:SetWidth(60); miniMP:SetHeight(5)
	miniMP:SetPoint("TOP", miniHP, "TOP", 0, -6)
	miniMP:SetStatusBarTexture("Interface\\TargetingFrame\\UI-TargetingFrame-BarFill")
	miniMP:SetStatusBarColor(0, 0, 1)

	miniPct = miniBars:CreateFontString(nil, "OVERLAY", "GameTooltipText")
	miniPct:SetPoint("TOPLEFT", miniHP, "TOPRIGHT", 3, 2)
	miniPct:SetTextColor(1, 0.75, 0)
	miniPct:SetShadowOffset(1, -1)
	miniPct:SetShadowColor(0, 0, 0, 1)
	if not cfg.MiniToTPct then miniPct:Hide() end
end

local function UpdateMiniToT()
	if not cfg.MiniToT or not miniBtn then return end
	local hasToT = UnitExists("target") and UnitExists("targettarget")
	if not hasToT then
		if miniBtn:IsShown() then miniBtn:Hide() end
		return
	end
	if not miniBtn:IsShown() then miniBtn:Show() end
	if cfg.MiniToTBars then
		if not miniBars:IsShown() then miniBars:Show() end
	elseif miniBars:IsShown() then
		miniBars:Hide()
	end

	local name = UnitName("targettarget") or ""
	local colorName
	if UnitIsFriend("targettarget", "player") then
		if name == EVUF.PlayerName and UnitCanAttack("target", "player") then
			if cfg.MiniToTAggroSound and not aggroSoundPlayed then
				if (GetNumPartyMembers and GetNumPartyMembers() > 0) or (GetNumRaidMembers and GetNumRaidMembers() > 0) then
					PlaySoundFile("Sound\\Doodad\\BellTollNightElf.wav")
				end
				aggroSoundPlayed = true
			end
			blinkTick = (blinkTick + 1) % 21
			colorName = ((blinkTick > 10) and "|cffff0000" or "|cffffff00") .. name .. "|r"
		else
			aggroSoundPlayed = false
			colorName = "|cffffffff" .. name .. "|r"
		end
	else
		colorName = "|cffff0000" .. name .. "|r"
	end

	local full = "目标 " .. colorName
	if full ~= lastMiniName then miniName:SetText(full); lastMiniName = full end

	if not cfg.MiniToTBars then return end

	local ptype = UnitPowerType("targettarget")
	if ptype ~= lastMiniPType then
		local c = ptype and ManaBarColor and ManaBarColor[ptype]
		if c then miniMP:SetStatusBarColor(c.r, c.g, c.b); lastMiniPType = ptype end
	end

	local chp, mhp = UnitHealth("targettarget") or 0, UnitHealthMax("targettarget") or 0
	if chp ~= lastMiniHp or mhp ~= lastMiniMaxHp then
		miniHP:SetMinMaxValues(0, mhp); miniHP:SetValue(chp)
		lastMiniHp, lastMiniMaxHp = chp, mhp
		local pct = (mhp > 0) and (math.floor(chp * 100 / mhp) .. "%") or ""
		if pct ~= lastMiniPct then miniPct:SetText(pct); lastMiniPct = pct end
		if mhp > 0 and cfg.MiniToTPctColor then
			miniPct:SetTextColor(EVUF.GetPercentColor(chp, mhp))
		end
	end

	local cmp, mmp = UnitMana("targettarget") or 0, UnitManaMax("targettarget") or 0
	if cmp ~= lastMiniMp or mmp ~= lastMiniMaxMp then
		miniMP:SetMinMaxValues(0, mmp); miniMP:SetValue(cmp)
		lastMiniMp, lastMiniMaxMp = cmp, mmp
	end
end

-- ------------------------------------------
-- 3. 单一节流轮询与初始化
-- ------------------------------------------
local totDriver = CreateFrame("Frame", "EVUF_ToTDriver", UIParent)
local elapsedAcc = 0

totDriver:RegisterEvent("PLAYER_TARGET_CHANGED")
totDriver:SetScript("OnEvent", function()
	aggroSoundPlayed = false
	UpdateNativeToT()
	UpdateMiniToT()
end)

totDriver:SetScript("OnUpdate", function(self, elapsed)
	elapsedAcc = elapsedAcc + (elapsed or arg1 or 0.05)
	if elapsedAcc < TOT_INTERVAL then return end
	elapsedAcc = 0
	UpdateNativeToT()
	UpdateMiniToT()
end)

function EVUF.InitToT()
	if cfg.ToTEnhance then SuppressToTBars() end
	UpdateNativeToT()
	UpdateMiniToT()
end
