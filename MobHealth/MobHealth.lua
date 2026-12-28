--[[

	Name:		MobHealth2
	Version:	2.6c (Emberveil 1.12.1 / Lua 5.1 纯 Lua 优化版)
	Author:		Wyv (wyv@wp.pl)
	Description:	Displays health value for mobs.
			Original version by Telo.

]]

-- 局部化高频使用的全局函数与对象（Lua 5.1 下局部变量访问更快）
local UnitHealth	= UnitHealth
local UnitName		= UnitName
local UnitLevel		= UnitLevel
local UnitCanAttack	= UnitCanAttack
local UnitIsDead	= UnitIsDead
local UnitIsFriend	= UnitIsFriend
local UnitIsPlayer	= UnitIsPlayer
local CreateFrame	= CreateFrame
local UIParent		= UIParent
local tonumber		= tonumber
local type			= type
local pairs			= pairs
local string_find	= string.find
local string_format	= string.format
local string_lower	= string.lower
local math_floor	= math.floor

-- Current target data
local lTargetData;
local lLastText = "";

-- 颜色与标题常量
local COLOR_BLUE	= "|c009090FF";
local COLOR_WHITE	= "|c00FFFFFF";
local TITLE			= "|c003060FFMobHealth2"..COLOR_WHITE;
local DEFAULT_POS_Y	= 22;

-- 纯 Lua 创建主框体与血量文本（替代原 MobHealth.xml）
local lFrame = CreateFrame("Frame", "MobHealthFrame", UIParent);
lFrame:SetToplevel(true);
lFrame:SetFrameStrata("HIGH");
lFrame:SetWidth(128);
lFrame:SetHeight(32);
lFrame:SetPoint("TOP", "TargetFrameHealthBar", "BOTTOM", -2, DEFAULT_POS_Y);

local lHealthText = lFrame:CreateFontString("MobHealthText", "ARTWORK", "GameFontNormalSmall");
lHealthText:SetPoint("CENTER", lFrame, "CENTER", 0, 0);
lHealthText:SetTextColor(1.0, 1.0, 1.0);

--------------------------------------------------------------------------------------------------
-- external functions for macros / scripts / other addons
--------------------------------------------------------------------------------------------------

function MobHealth_GetTargetCurHP()
	if (lTargetData and lTargetData.PPP > 0) then
		return math_floor(lTargetData.currentHealthPercent * lTargetData.PPP + 0.5);
	end
	return 0;
end

function MobHealth_GetTargetMaxHP()
	if (lTargetData and lTargetData.PPP > 0) then
		return math_floor(100 * lTargetData.PPP + 0.5);
	end
	return 0;
end

function MobHealth_PPP(index)
	if (index and MobHealthDB and MobHealthDB[index]) then
		local _, _, pts, pct = string_find(MobHealthDB[index], "^(%d+)/(%d+)$");
		if (pts and pct) then
			pts = tonumber(pts);
			pct = tonumber(pct);
			if (pct and pct ~= 0) then
				return pts / pct;
			end
		end
	end
	return 0;
end

--------------------------------------------------------------------------------------------------
-- Internal DB helpers
--------------------------------------------------------------------------------------------------

local function MobHealth_Pts(index)
	if (index and MobHealthDB[index]) then
		local _, _, val = string_find(MobHealthDB[index], "^(%d+)/");
		if (val) then
			return tonumber(val) or 0;
		end
	end
	return 0;
end

local function MobHealth_Pct(index)
	if (index and MobHealthDB[index]) then
		local _, _, val = string_find(MobHealthDB[index], "/(%d+)$");
		if (val) then
			return tonumber(val) or 0;
		end
	end
	return 0;
end

local function MobHealth_Set(index, pts, pct)
	if (index) then
		pts = tonumber(pts) or 0;
		pct = tonumber(pct) or 0;
		if (pts == 0 and pct == 0) then
			MobHealthDB[index] = nil;
		else
			MobHealthDB[index] = pts.."/"..pct;
		end
	end
end

local function MobHealthPlayer_Pts(index)
	if (index and MobHealthPlayerDB[index]) then
		local _, _, val = string_find(MobHealthPlayerDB[index], "^(%d+)/");
		if (val) then
			return tonumber(val) or 0;
		end
	end
	return 0;
end

local function MobHealthPlayer_Pct(index)
	if (index and MobHealthPlayerDB[index]) then
		local _, _, val = string_find(MobHealthPlayerDB[index], "/(%d+)$");
		if (val) then
			return tonumber(val) or 0;
		end
	end
	return 0;
end

local function MobHealthPlayer_Set(index, pts, pct)
	if (index) then
		pts = tonumber(pts) or 0;
		pct = tonumber(pct) or 0;
		if (pts == 0 and pct == 0) then
			MobHealthPlayerDB[index] = nil;
		else
			MobHealthPlayerDB[index] = pts.."/"..pct;
		end
	end
end

--------------------------------------------------------------------------------------------------
-- Display & Config
--------------------------------------------------------------------------------------------------

local function MobHealth_Display(currentPct)
	local text = "";

	if (lTargetData and lTargetData.PPP > 0) then
		local maxhp;
		if (not MobHealthConfig["unstablemax"] and lTargetData.maxHP) then
			maxhp = lTargetData.maxHP;
		else
			maxhp = math_floor((100 * lTargetData.PPP) + 0.5);
		end

		if (currentPct) then
			local curhp = math_floor((currentPct * lTargetData.PPP) + 0.5);
			if (curhp > maxhp) then
				curhp = maxhp;
			end
			text = string_format("%d / %d", curhp, maxhp);
		else
			text = string_format("??? / %d", maxhp);
		end
	end

	if (lLastText ~= text) then
		lLastText = text;
		lHealthText:SetText(text);
	end
end

local function MobHealth_SetPos(pos, silent)
	local y = tonumber(pos);
	if (not y) then
		if (not silent) then
			DEFAULT_CHAT_FRAME:AddMessage(TITLE.." invalid position: "..tostring(pos));
		end
		return false;
	end

	lFrame:ClearAllPoints();
	lFrame:SetPoint("TOP", "TargetFrameHealthBar", "BOTTOM", -2, y);
	if (not silent) then
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." position set to "..y);
	end
	return true;
end

local function MobHealth_VariablesLoaded()
	if (not MobHealthDB) then
		MobHealthDB = {};
	else
		for index, value in pairs(MobHealthDB) do
			if (type(value) == "table") then
				MobHealth_Set(index, value.damPts, value.damPct);
			end
		end
	end

	if (not MobHealthConfig) then
		MobHealthConfig = {};
	elseif (MobHealthConfig["position"]) then
		MobHealth_SetPos(MobHealthConfig["position"], true);
	end

	if (not MobHealthPlayerDB) then
		MobHealthPlayerDB = {};
	end
end

local function MobHealth_Reset()
	DEFAULT_CHAT_FRAME:AddMessage(TITLE.." reseting database");
	MobHealthDB = {};
	MobHealthConfig = {};
	MobHealthPlayerDB = {};
	lTargetData = nil;
	MobHealth_Display(nil);
	MobHealth_SetPos(DEFAULT_POS_Y, true);
end

local function MobHealth_ClearTargetData()
	if (lTargetData) then
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." reseting data for "..lTargetData.index);
		lTargetData.PPP = 0;
		lTargetData.firstBattle = true;
		lTargetData.totalDamagePoints = 0;
		lTargetData.totalChangeHP = 0;
		lTargetData.maxHP = nil;

		MobHealth_Display(nil);

		if (lTargetData.mob) then
			MobHealthDB[lTargetData.index] = nil;
		else
			MobHealthPlayerDB[lTargetData.index] = nil;
		end
	else
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." no target with hp information in DB found.");
	end
end

local function MobHealth_SaveTargetData()
	if (lTargetData and lTargetData.PPP > 0 and lTargetData.totalChangeHP < 10000) then
		if (lTargetData.mob) then
			MobHealth_Set(lTargetData.index, lTargetData.totalDamagePoints, lTargetData.totalChangeHP);
		else
			MobHealthPlayer_Set(lTargetData.index, lTargetData.totalDamagePoints, lTargetData.totalChangeHP);
		end
	end
end

function MobHealth_CMD(msg)
	local _, _, cmd, arg1 = string_find(msg or "", "%s*(%w+)%s*([-%w]*)");
	cmd = cmd and string_lower(cmd) or "";
	arg1 = arg1 and string_lower(arg1) or "";

	if (cmd == "pos") then
		if (arg1 ~= "") then
			if (MobHealth_SetPos(arg1, false)) then
				MobHealthConfig["position"] = tonumber(arg1);
			end
		else
			DEFAULT_CHAT_FRAME:AddMessage("You need to specify position: /mobhealth2 pos [position]");
		end
	elseif (cmd == "stablemax") then
		MobHealthConfig["unstablemax"] = nil;
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." using stable max HP display");
	elseif (cmd == "unstablemax") then
		MobHealthConfig["unstablemax"] = true;
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." using unstable max HP display");
	elseif (cmd == "reset" and arg1 == "all") then
		MobHealth_Reset();
	elseif (cmd == "reset" or cmd == "del" or cmd == "delete" or cmd == "rem" or cmd == "remove" or cmd == "clear") then
		MobHealth_ClearTargetData();
	else
		DEFAULT_CHAT_FRAME:AddMessage(TITLE.." commands:");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_BLUE.."  /mobhealth2 pos [position]");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    set position to [position]");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    (relative to target frame, default 22, negatives also work)");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_BLUE.."  /mobhealth2 stablemax");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    updates Max mob HP less often (only in first battle with mob");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    and between battles)");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_BLUE.."  /mobhealth2 unstablemax");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    always updates Max mob HP");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_BLUE.."  /mobhealth2 reset all");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    clears whole database!");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_BLUE.."  /mobhealth2 reset/del/delete/rem/remove/clear");
		DEFAULT_CHAT_FRAME:AddMessage(COLOR_WHITE.."    clear data for current target");
	end
end

--------------------------------------------------------------------------------------------------
-- Event Handling
--------------------------------------------------------------------------------------------------

local function OnTargetChanged()
	if (lTargetData) then
		MobHealth_SaveTargetData();
	end

	local name = UnitName("target");
	if (name and UnitCanAttack("player", "target") and not UnitIsDead("target") and not UnitIsFriend("player", "target")) then
		lTargetData = {};
		lTargetData.name = name;
		lTargetData.level = UnitLevel("target");
		lTargetData.currentHealthPercent = UnitHealth("target");
		lTargetData.tempDamagePoints = 0;

		if (UnitIsPlayer("target")) then
			lTargetData.player = true;
			lTargetData.index = name;
			lTargetData.totalDamagePoints = MobHealthPlayer_Pts(name);
			lTargetData.totalChangeHP = MobHealthPlayer_Pct(name);
		else
			lTargetData.mob = true;
			lTargetData.index = name..":"..lTargetData.level;
			lTargetData.totalDamagePoints = MobHealth_Pts(lTargetData.index);
			lTargetData.totalChangeHP = MobHealth_Pct(lTargetData.index);
		end

		if (lTargetData.totalChangeHP ~= 0 and lTargetData.totalDamagePoints ~= 0) then
			lTargetData.PPP = lTargetData.totalDamagePoints / lTargetData.totalChangeHP;
		else
			lTargetData.PPP = 0;
		end

		if (lTargetData.totalChangeHP == 0) then
			lTargetData.firstBattle = true;
		else
			lTargetData.maxHP = math_floor(lTargetData.PPP * 100 + 0.5);
		end

		MobHealth_Display(lTargetData.currentHealthPercent);
		return;
	end

	lTargetData = nil;
	MobHealth_Display(nil);
end

local function OnEvent()
	if (event == "UNIT_HEALTH") then
		if (arg1 ~= "target" or not lTargetData) then
			return;
		end

		local health = UnitHealth("target");
		if (health and health ~= 0) then
			local change = lTargetData.currentHealthPercent - health;
			local damage = lTargetData.tempDamagePoints;

			if (change > 0 and damage > 0) then
				lTargetData.totalDamagePoints = lTargetData.totalDamagePoints + damage;
				lTargetData.totalChangeHP = lTargetData.totalChangeHP + change;

				if (lTargetData.totalChangeHP ~= 0 and lTargetData.totalDamagePoints ~= 0) then
					lTargetData.PPP = lTargetData.totalDamagePoints / lTargetData.totalChangeHP;
				end

				if (lTargetData.firstBattle) then
					MobHealth_SaveTargetData();
				end

				lTargetData.tempDamagePoints = 0;
			elseif (change ~= 0) then
				lTargetData.tempDamagePoints = 0;
			end

			lTargetData.currentHealthPercent = health;
			MobHealth_Display(health);
		else
			MobHealth_Display(nil);
		end

	elseif (event == "UNIT_COMBAT") then
		-- 仅累加有效伤害，排除治疗（HEAL）及无数值（nil/0）事件
		if (arg1 == "target" and lTargetData and arg2 ~= "HEAL" and arg4 and arg4 > 0) then
			lTargetData.tempDamagePoints = lTargetData.tempDamagePoints + arg4;
		end

	elseif (event == "PLAYER_TARGET_CHANGED") then
		OnTargetChanged();

	elseif (event == "VARIABLES_LOADED") then
		MobHealth_VariablesLoaded();
		lFrame:UnregisterEvent("VARIABLES_LOADED");
	end
end

lFrame:RegisterEvent("VARIABLES_LOADED");
lFrame:RegisterEvent("UNIT_HEALTH");
lFrame:RegisterEvent("UNIT_COMBAT");
lFrame:RegisterEvent("PLAYER_TARGET_CHANGED");
lFrame:SetScript("OnEvent", OnEvent);

SlashCmdList["MOBHEALTH2"] = MobHealth_CMD;
SLASH_MOBHEALTH21 = "/mobhealth2";
