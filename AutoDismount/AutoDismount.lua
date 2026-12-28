-- ============================================================================
-- AutoDismount - 自动下马插件 (Lua 5.1 / Emberveil / 1.12 兼容)
-- ============================================================================

local MOUNT_ERROR_PATTERNS = {
	-- 英文常见提示
	"mounted",
	"dismount",
	-- 中文常见提示
	"骑乘",
	"坐骑",
	"下马",
}

local MOUNT_TEXTURE_PATTERNS = {
	"Ability_Mount_",
	"INV_Misc_Foot_Kodo",
	"Spell_Nature_Swiftness",
	"INV_Misc_Branch_01", -- 新增：自定义坐骑
}

local MOUNT_TOOLTIP_PATTERNS = {
	"Increases speed by",
	"Increases movement speed",
	"速度提高",
	"移动速度提高",
	"移动速度提升",
}

-- 隐藏 Tooltip，用于 1.12 下识别坐骑 Buff 描述
local scanTip = CreateFrame("GameTooltip", "AutoDismountScanTooltip", UIParent, "GameTooltipTemplate")
scanTip:SetOwner(UIParent, "ANCHOR_NONE")
scanTip:Hide()

local function MatchesAny(text, patterns)
	if not text or text == "" then return false end
	local lower = string.lower(text)
	for _, pat in ipairs(patterns) do
		if string.find(lower, string.lower(pat), 1, true) then
			return true
		end
	end
	return false
end

local function IsMountErrorMessage(msg)
	if not msg or msg == "" then return false end

	-- 优先比对暴雪/客户端全局常量
	if (SPELL_FAILED_NOT_MOUNTED and msg == SPELL_FAILED_NOT_MOUNTED)
		or (ERR_ATTACK_MOUNTED and msg == ERR_ATTACK_MOUNTED)
		or (ERR_TAXIPLAYERALREADYMOUNTED and msg == ERR_TAXIPLAYERALREADYMOUNTED)
		or (ERR_NOT_WHILE_MOUNTED and msg == ERR_NOT_WHILE_MOUNTED)
	then
		return true
	end

	return MatchesAny(msg, MOUNT_ERROR_PATTERNS)
end

local function TryDismount()
	-- 若客户端实现了 Dismount() 接口，先尝试调用，但不提前 return，继续扫描 Buff 兜底
	if type(Dismount) == "function" then
		Dismount()
	end

	-- 1.12 兜底：遍历玩家 Buff 槽位，匹配坐骑图标或 Tooltip 加速描述后取消
	if type(GetPlayerBuff) ~= "function" or type(CancelPlayerBuff) ~= "function" then
		return false
	end

	for slot = 0, 31 do
		local buffIndex = GetPlayerBuff(slot, "HELPFUL")
		if not buffIndex or buffIndex < 0 then break end

		local tex = GetPlayerBuffTexture and GetPlayerBuffTexture(buffIndex)
		if tex and MatchesAny(tex, MOUNT_TEXTURE_PATTERNS) then
			CancelPlayerBuff(buffIndex)
			return true
		end

		scanTip:SetOwner(UIParent, "ANCHOR_NONE")
		scanTip:ClearLines()
		scanTip:SetPlayerBuff(buffIndex)
		for line = 1, 6 do
			local fs = _G and _G["AutoDismountScanTooltipTextLeft" .. line]
				or (getglobal and getglobal("AutoDismountScanTooltipTextLeft" .. line))
			local txt = fs and fs:GetText()
			if txt and MatchesAny(txt, MOUNT_TOOLTIP_PATTERNS) then
				CancelPlayerBuff(buffIndex)
				return true
			end
		end
	end

	return false
end

local frame = CreateFrame("Frame", "AutoDismountFrame", UIParent)
frame:RegisterEvent("UI_ERROR_MESSAGE")
frame:RegisterEvent("TAXIMAP_OPENED")

frame:SetScript("OnEvent", function(self, ev, a1)
	ev = ev or event
	a1 = a1 or arg1

	if ev == "TAXIMAP_OPENED" then
		TryDismount()
	elseif ev == "UI_ERROR_MESSAGE" then
		if IsMountErrorMessage(a1) then
			TryDismount()
		end
	end
end)
