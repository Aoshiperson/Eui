-- ============================================================================
-- EV_UnitFrames - Player Module
-- 功能：玩家血蓝精确数字（先清原生再贴上）、血条职业染色、精英边框、自定义坐标、职业图标、恢复监视、被控提示
-- ============================================================================

local cfg = EVUF.Config

function EVUF.UpdatePlayerHealthColor()
	EVUF.ApplyHealthBarColor(PlayerFrameHealthBar, "player", cfg.PlayerHpColorMode)
end

-- ------------------------------------------
-- 1. 玩家血蓝/怒气/能量精确数字（先清自带数值，再贴插件层）
-- ------------------------------------------
local function SuppressPlayerBars()
	EVUF.SuppressBarText(PlayerFrameHealthBar, {
		"PlayerFrameHealthBarText",
		"PlayerHPText",
		"PlayerHPPercText",
	})
	EVUF.SuppressBarText(PlayerFrameManaBar, {
		"PlayerFrameManaBarText",
		"PlayerMPText",
		"PlayerMPPercText",
		"PlayerManaText",
	})
end

local playerOverlay = CreateFrame("Frame", "EVUF_PlayerOverlay", PlayerFrame)
playerOverlay:SetWidth(232)
playerOverlay:SetHeight(100)
playerOverlay:SetPoint("TOPLEFT", PlayerFrame, "TOPLEFT", 0, 0)
local pBarLvl = PlayerFrameHealthBar and (PlayerFrameHealthBar:GetFrameLevel() + 3) or (PlayerFrame:GetFrameLevel() + 4)
playerOverlay:SetFrameLevel(pBarLvl)

local playerHPText = playerOverlay:CreateFontString(nil, "OVERLAY", "TextStatusBarTextSmall")
playerHPText:SetTextColor(1, 1, 1, 1)
if PlayerFrameHealthBar then
	playerHPText:SetPoint("CENTER", PlayerFrameHealthBar, "CENTER", 0, 0)
end

local playerMPText = playerOverlay:CreateFontString(nil, "OVERLAY", "TextStatusBarTextSmall")
playerMPText:SetTextColor(1, 1, 1, 1)
if PlayerFrameManaBar then
	playerMPText:SetPoint("CENTER", PlayerFrameManaBar, "CENTER", 0, 0)
end

if cfg.PlayerHpMp then
	SuppressPlayerBars()
else
	playerHPText:Hide()
	playerMPText:Hide()
end

local lastPlayerHP, lastPlayerMP = nil, nil
local function UpdatePlayerHpMp()
	if not cfg.PlayerHpMp then return end
	SuppressPlayerBars()

	local chp, mhp = UnitHealth("player") or 0, UnitHealthMax("player") or 0
	local hpStr = (mhp > 0) and (EVUF.FormatNumber(chp) .. " / " .. EVUF.FormatNumber(mhp)) or ""
	if hpStr ~= lastPlayerHP then
		playerHPText:SetText(hpStr)
		lastPlayerHP = hpStr
	end

	local cmp, mmp = UnitMana("player") or 0, UnitManaMax("player") or 0
	local mpStr = (mmp > 0) and (EVUF.FormatNumber(cmp) .. " / " .. EVUF.FormatNumber(mmp)) or ""
	if mpStr ~= lastPlayerMP then
		playerMPText:SetText(mpStr)
		lastPlayerMP = mpStr
	end
end

-- ------------------------------------------
-- 2. 玩家职业小图标
-- ------------------------------------------
local playerIconFrame = CreateFrame("Frame", "EVUF_PlayerPortrait", PlayerFrame)
playerIconFrame:Hide()
playerIconFrame:SetFrameLevel(PlayerFrame:GetFrameLevel() + 3)

local playerIconTex = playerIconFrame:CreateTexture(nil, "ARTWORK")
playerIconTex:SetWidth(20)
playerIconTex:SetHeight(20)
playerIconTex:SetPoint("TOPLEFT", PlayerFrame, "TOPLEFT", 85, -5)

local playerIconBorder = playerIconFrame:CreateTexture(nil, "OVERLAY")
playerIconBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
playerIconBorder:SetWidth(52)
playerIconBorder:SetHeight(52)
playerIconBorder:SetPoint("TOPLEFT", PlayerFrame, "TOPLEFT", 80, 0)

function EVUF.UpdatePlayerIcon(portrait)
	EVUF.ApplyUnitIcon(
		portrait or PlayerPortrait,
		playerIconFrame,
		playerIconTex,
		"player",
		cfg.PlayerClassIconBig,
		cfg.PlayerClassIconSmall
	)
end

-- ------------------------------------------
-- 3. 玩家边框、血条染色与位置初始化
-- ------------------------------------------
function EVUF.InitPlayer()
	if cfg.PlayerCustomPos and PlayerFrame then
		PlayerFrame:ClearAllPoints()
		PlayerFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", cfg.PlayerPosX, cfg.PlayerPosY)
	end

	if PlayerFrameTexture then
		local b = cfg.PlayerBorder
		if b == "elite" and frameelite then
			PlayerFrameTexture:SetTexture(frameelite)
		elseif b == "rare" and framerare then
			PlayerFrameTexture:SetTexture(framerare)
		elseif b == "rareelite" and framerareelite then
			PlayerFrameTexture:SetTexture(framerareelite)
		elseif frame then
			PlayerFrameTexture:SetTexture(frame)
		end
	end

	if cfg.PlayerHpMp then SuppressPlayerBars() end
	EVUF.UpdatePlayerHealthColor()
	UpdatePlayerHpMp()
	EVUF.UpdatePlayerIcon(PlayerPortrait)
end

local playerEvtFrame = CreateFrame("Frame", nil, UIParent)
playerEvtFrame:RegisterEvent("UNIT_HEALTH")
playerEvtFrame:RegisterEvent("UNIT_MANA")
playerEvtFrame:RegisterEvent("UNIT_RAGE")
playerEvtFrame:RegisterEvent("UNIT_FOCUS")
playerEvtFrame:RegisterEvent("UNIT_ENERGY")
playerEvtFrame:RegisterEvent("UNIT_DISPLAYPOWER")
playerEvtFrame:SetScript("OnEvent", function(self, ev, a1)
	if (a1 or arg1) == "player" then
		if (ev or event) == "UNIT_HEALTH" then
			EVUF.UpdatePlayerHealthColor()
		end
		UpdatePlayerHpMp()
	end
end)

-- ------------------------------------------
-- 4. 玩家法力/能量恢复监视 (PowerTick)
-- ------------------------------------------
if cfg.PowerTick and PlayerFrameManaBar then
	local pt = CreateFrame("Frame", "EVUF_PowerTick", PlayerFrameManaBar)
	pt:SetFrameLevel(PlayerFrameManaBar:GetFrameLevel() + 3)
	pt:SetAllPoints(PlayerFrameManaBar)
	pt:RegisterEvent("PLAYER_ENTERING_WORLD")
	pt:RegisterEvent("UNIT_DISPLAYPOWER")
	pt:RegisterEvent("UNIT_ENERGY")
	pt:RegisterEvent("UNIT_MANA")

	pt.spark = pt:CreateTexture(nil, "OVERLAY")
	pt.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	pt.spark:SetBlendMode("ADD")

	local lastPos = -999
	local function RefreshBarSize()
		local h = PlayerFrameManaBar:GetHeight() or 12
		local w = PlayerFrameManaBar:GetWidth() or 119
		if h <= 0 then h = 12 end
		if w <= 0 then w = 119 end
		pt.pheight, pt.pwidth = h, w
		pt.spark:SetHeight(h + 10)
		pt.spark:SetWidth(h + 4)
	end
	RefreshBarSize()

	pt:SetScript("OnEvent", function(self, ev, a1)
		local f = self or this
		ev = ev or event
		a1 = a1 or arg1

		local ptype = UnitPowerType("player")
		if ptype == 0 then
			f.mode = "MANA"
			if (UnitMana("player") == UnitManaMax("player")) or UnitIsDeadOrGhost("player") then
				f:Hide()
			else
				f:Show()
			end
		elseif ptype == 3 then
			f.mode = "ENERGY"
			if UnitIsDeadOrGhost("player") then f:Hide() else f:Show() end
		else
			f:Hide()
		end

		if ev == "PLAYER_ENTERING_WORLD" then
			RefreshBarSize()
			f.lastMana = UnitMana("player")
			f.spark:SetVertexColor(1, 1, 1, 1)
		end

		if ev == "PLAYER_ENTERING_WORLD" or ((ev == "UNIT_MANA" or ev == "UNIT_ENERGY") and a1 == "player") then
			local cur = UnitMana("player")
			local diff = f.lastMana and (cur - f.lastMana) or 0
			if f.mode == "MANA" and diff < 0 then
				f.target = 5
			elseif f.mode == "MANA" and diff > 0 then
				if f.max ~= 5 and diff > (f.badtick and f.badtick * 1.2 or 5) then
					f.target = 2
				else
					f.badtick = diff
				end
			elseif f.mode == "ENERGY" then
				f.target = 2
			end
			f.lastMana = cur
		end
	end)

	pt:SetScript("OnUpdate", function(self)
		local f = self or this
		if f.target then
			f.start, f.max = GetTime(), f.target
			f.target = nil
		end
		if not f.start then return end
		f.current = GetTime() - f.start
		if f.current > f.max then
			f.start, f.max, f.current = GetTime(), 2, 0
		end
		local pos = (f.pwidth or 119) * (f.current / f.max)
		if math.abs(pos - lastPos) >= 0.5 then
			f.spark:SetPoint("LEFT", pos - (((f.pheight or 12) + 5) / 2), 0)
			lastPos = pos
		end
	end)
end

-- ------------------------------------------
-- 5. 玩家被控制技能提示 (LoseControl)
-- ------------------------------------------
if cfg.LoseControl and PlayerPortrait then
	local CC_SPELLS = {
		-- 副本/特殊
		["猫头鹰凝视"] = true, ["法力涌动"] = true, ["奥术超载"] = true,
		["麦迪文的腐化"] = true, ["黑暗屈从"] = true, ["烈焰笼罩"] = true,
		["魅惑之心"] = true, ["军团镣铐"] = true,
		-- 德鲁伊 / Druid
		["休眠"] = true, ["Hibernate"] = true,
		["星火昏迷"] = true, ["Starfire Stun"] = true,
		["纠缠根须"] = true, ["Entangling Roots"] = true,
		["重击"] = true, ["Bash"] = true,
		["血袭"] = true, ["Pounce"] = true,
		["野性冲锋效果"] = true, ["Feral Charge Effect"] = true,
		-- 猎人 / Hunter
		["胁迫"] = true, ["Intimidation"] = true,
		["恐吓野兽"] = true, ["Scare Beast"] = true,
		["驱散射击"] = true, ["Scatter Shot"] = true,
		["强化震荡射击"] = true, ["Improved Concussive Shot"] = true,
		["震荡射击"] = true, ["Concussive Shot"] = true,
		["冰冻陷阱效果"] = true, ["Freezing Trap Effect"] = true,
		["冰冻陷阱"] = true, ["Freezing Trap"] = true,
		["冰霜陷阱光环"] = true, ["Frost Trap Aura"] = true,
		["冰霜陷阱"] = true, ["Frost Trap"] = true,
		["诱捕"] = true, ["Entrapment"] = true,
		["翼龙钉刺"] = true, ["Wyvern Sting"] = true,
		["反击"] = true, ["Counterattack"] = true,
		["强化摔绊"] = true, ["Improved Wing Clip"] = true,
		["摔绊"] = true, ["Wing Clip"] = true,
		["野猪冲撞"] = true, ["Charge"] = true,
		-- 法师 / Mage
		["变形术"] = true, ["Polymorph"] = true,
		["变形术：龟"] = true, ["Polymorph: Turtle"] = true,
		["变形术：猪"] = true, ["Polymorph: Pig"] = true,
		["变形术：奶牛"] = true, ["Polymorph: Cow"] = true,
		["变形术：鸡"] = true,
		["法术反制 - 沉默"] = true, ["Counterspell - Silenced"] = true,
		["冲击"] = true, ["Impact"] = true,
		["冲击波"] = true, ["Blast Wave"] = true,
		["霜寒刺骨"] = true, ["Frostbite"] = true,
		["冰霜新星"] = true, ["Frost Nova"] = true,
		["寒冰箭"] = true, ["Frostbolt"] = true,
		["冰锥术"] = true, ["Cone of Cold"] = true,
		["冰冻"] = true, ["Chilled"] = true,
		-- 圣骑士 / Paladin
		["制裁之锤"] = true, ["Hammer of Justice"] = true,
		["忏悔"] = true, ["Repentance"] = true,
		-- 牧师 / Priest
		["精神控制"] = true, ["Mind Control"] = true,
		["心灵尖啸"] = true, ["Psychic Scream"] = true,
		["昏阙"] = true, ["Blackout"] = true,
		["沉默"] = true, ["Silence"] = true,
		["精神鞭笞"] = true, ["Mind Flay"] = true,
		-- 盗贼 / Rogue
		["致盲"] = true, ["Blind"] = true,
		["偷袭"] = true, ["Cheap Shot"] = true,
		["凿击"] = true, ["Gouge"] = true,
		["肾击"] = true, ["Kidney Shot"] = true,
		["闷棍"] = true, ["Sap"] = true,
		["脚踢 - 沉默"] = true, ["Kick - Silenced"] = true,
		["致残毒药"] = true, ["Crippling Poison"] = true,
		-- 术士 / Warlock
		["死亡缠绕"] = true, ["Death Coil"] = true,
		["恐惧术"] = true, ["Fear"] = true,
		["恐惧嚎叫"] = true, ["Howl of Terror"] = true,
		["疲劳诅咒"] = true, ["Curse of Exhaustion"] = true,
		["火焰冲撞"] = true, ["Pyroclasm"] = true,
		["清算"] = true, ["Aftermath"] = true,
		["诱惑"] = true, ["Seduction"] = true,
		["法术封锁"] = true, ["Spell Lock"] = true,
		["地狱火效果"] = true, ["Inferno Effect"] = true,
		["地狱火"] = true, ["Inferno"] = true,
		["残废术"] = true, ["Cripple"] = true,
		-- 战士 / Warrior
		["冲锋击昏"] = true, ["Charge Stun"] = true,
		["断筋"] = true, ["Hamstring"] = true,
		["拦截昏迷"] = true, ["Intercept Stun"] = true,
		["破胆怒吼"] = true, ["Intimidating Shout"] = true,
		["复仇昏迷"] = true, ["Revenge Stun"] = true,
		["震荡猛击"] = true, ["Concussion Blow"] = true,
		["刺耳怒吼"] = true, ["Piercing Howl"] = true,
		["盾击 - 沉默"] = true, ["Shield Bash - Silenced"] = true,
		-- 萨满 / Shaman
		["冰封武器"] = true, ["Frostbrand Weapon"] = true,
		["冰霜震击"] = true, ["Frost Shock"] = true,
		["地缚术"] = true, ["Earthbind"] = true,
		["地缚图腾"] = true, ["Earthbind Totem"] = true,
		-- 其他 / Misc
		["战争践踏"] = true, ["War Stomp"] = true,
		["潮汐咒符"] = true, ["Tidal Charm"] = true,
		["锤击昏迷效果"] = true, ["Mace Stun Effect"] = true,
		["昏迷"] = true, ["Stun"] = true,
		["侏儒洗脑帽"] = true, ["Gnomish Mind Control Cap"] = true,
		["无畏冲锋"] = true, ["Reckless Charge"] = true,
		["催眠术"] = true, ["Sleep"] = true,
		["冰冻术"] = true, ["Freeze"] = true,
		["寒冷"] = true, ["冲锋"] = true, ["冰爆术"] = true,
		["蹬踏"] = true, ["鞭笞"] = true, ["水晶凝视"] = true,
		["蛛网"] = true, ["Web"] = true,
		["恐吓"] = true, ["恐吓尖啸"] = true,
		["投网"] = true, ["Net"] = true,
		["钩网"] = true, ["裂筋"] = true, ["扫荡"] = true,
		["包围之风"] = true, ["音素爆破"] = true,
		["减速毒药"] = true, ["覆体之网"] = true, ["包围之网"] = true,
		["蛛网爆炸"] = true, ["盾牌猛击"] = true, ["烟雾弹"] = true,
		["毁灭"] = true, ["飞扑"] = true, ["击倒"] = true,
		["斯卡尔德"] = true, ["震耳尖啸"] = true, ["阵风"] = true,
		["猛踢"] = true, ["冰霜速冻"] = true,
	}

	if PlayerHitIndicator then PlayerHitIndicator:ClearAllPoints() end

	local scanTip = CreateFrame("GameTooltip", "EVUF_LCTooltip", UIParent, "GameTooltipTemplate")
	scanTip:SetFrameStrata("TOOLTIP")
	scanTip:SetOwner(UIParent, "ANCHOR_NONE")
	scanTip:Hide()

	local lcFrame = CreateFrame("Frame", "EVUF_LoseControl", PlayerFrame)
	lcFrame:Hide()

	lcFrame.icon = lcFrame:CreateTexture(nil, "BACKGROUND")
	lcFrame.icon:SetPoint("TOPLEFT", PlayerPortrait, "TOPLEFT", 7, -10)
	lcFrame.icon:SetPoint("BOTTOMRIGHT", PlayerPortrait, "BOTTOMRIGHT", -7.5, 4.5)
	lcFrame.icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)

	lcFrame.circle = lcFrame:CreateTexture(nil, "OVERLAY")
	lcFrame.circle:SetPoint("TOPLEFT", PlayerPortrait, "TOPLEFT", 3.5, -4.5)
	lcFrame.circle:SetPoint("BOTTOMRIGHT", PlayerPortrait, "BOTTOMRIGHT", -3.5, 2.5)
	lcFrame.circle:SetTexture(cfg.MediaPath .. "En_LoseControl.tga")
	lcFrame.circle:SetVertexColor(1, 1, 0)

	lcFrame.text = lcFrame:CreateFontString(nil, "ARTWORK")
	lcFrame.text:SetPoint("CENTER", PlayerPortrait, 0, 0)
	lcFrame.text:SetFont(STANDARD_TEXT_FONT, 50, "OUTLINE")

	local activeBuffIdx, lastSec = nil, nil

	local evtFrame = CreateFrame("Frame", nil, UIParent)
	evtFrame:RegisterEvent("UNIT_AURA")
	evtFrame:RegisterEvent("PLAYER_AURAS_CHANGED")
	evtFrame:SetScript("OnEvent", function(self, ev, a1)
		ev = ev or event
		a1 = a1 or arg1
		if ev == "UNIT_AURA" and a1 ~= "player" then return end

		activeBuffIdx = nil
		lastSec = nil

		for i = 1, 16 do
			local tex = UnitDebuff("player", i)
			if not tex then break end
			scanTip:ClearLines()
			scanTip:SetUnitDebuff("player", i)
			local name = EVUF_LCTooltipTextLeft1 and EVUF_LCTooltipTextLeft1:GetText()
			if name and CC_SPELLS[name] then
				for j = 0, 31 do
					local btex = GetPlayerBuffTexture(j)
					if tex == btex then
						activeBuffIdx = j
						lcFrame.icon:SetTexture(btex)
						lcFrame:Show()
						return
					end
				end
			end
		end

		lcFrame.icon:SetTexture(nil)
		lcFrame:Hide()
	end)

	lcFrame:SetScript("OnUpdate", function()
		if not activeBuffIdx then return end
		local t = tonumber(GetPlayerBuffTimeLeft(activeBuffIdx))
		if t and t > 0 then
			local sec = math.floor(t + 1)
			if sec ~= lastSec then
				local ft = math.floor(t)
				if ft < 4 and (ft % 2) ~= 0 then
					lcFrame.text:SetTextColor(1, 0, 0)
				else
					lcFrame.text:SetTextColor(1, 1, 0)
				end
				lcFrame.text:SetText(sec)
				lastSec = sec
			end
		elseif lastSec ~= 0 then
			lcFrame.text:SetText("")
			lastSec = 0
		end
	end)
end
