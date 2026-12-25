local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end

addon_data.localization_table = {}
local L = addon_data.localization_table

-- enUS (default)
L["Thank you for installing WeaponSwingTimer Version"] = "Thank you for installing WeaponSwingTimer Version"
L["Unexpected Unit Type in MissHandler()."] = "Unexpected Unit Type in MissHandler()."
L["Failed"] = "Failed"
L["Interrupted"] = "Interrupted"
L["Spell Bar Unlocked"] = "Spell Bar Unlocked"
L["Main-Hand"] = "Main-Hand"
L["Off-Hand"] = "Off-Hand"

-- Spells
L["Auto Shot"] = "Auto Shot"
L["Feign Death"] = "Feign Death"
L["Trueshot Aura"] = "Trueshot Aura"
L["Multi-Shot"] = "Multi-Shot"
L["Aimed Shot"] = "Aimed Shot"
L["Shoot"] = "Shoot"
L["Heroic Strike"] = "Heroic Strike"
L["Cleave"] = "Cleave"
L["Slam"] = "Slam"
L["Maul"] = "Maul"
L["Raptor Strike"] = "Raptor Strike"

if GetLocale() == "zhCN" then
	L["Thank you for installing WeaponSwingTimer Version"] = "感谢您安装WeaponSwingTimer版本"
	L["Failed"] = "失败"
	L["Interrupted"] = "打断"
	L["Spell Bar Unlocked"] = "施法条已解锁"
	L["Main-Hand"] = "主手"
	L["Off-Hand"] = "副手"

	L["Auto Shot"] = "自动射击"
	L["Feign Death"] = "假死"
	L["Trueshot Aura"] = "强击光环"
	L["Multi-Shot"] = "多重射击"
	L["Aimed Shot"] = "瞄准射击"
	L["Shoot"] = "射击"
	L["Heroic Strike"] = "英勇打击"
	L["Cleave"] = "顺劈斩"
	L["Slam"] = "猛击"
	L["Maul"] = "槌击"
	L["Raptor Strike"] = "猛禽一击"
elseif GetLocale() == "zhTW" then
	L["Thank you for installing WeaponSwingTimer Version"] = "感謝您安裝WeaponSwingTimer版本"
	L["Failed"] = "失敗"
	L["Interrupted"] = "打斷"
	L["Spell Bar Unlocked"] = "施法條已解鎖"
	L["Main-Hand"] = "主手"
	L["Off-Hand"] = "副手"

	L["Auto Shot"] = "自動射擊"
	L["Feign Death"] = "假死"
	L["Trueshot Aura"] = "強擊光環"
	L["Multi-Shot"] = "多重射擊"
	L["Aimed Shot"] = "瞄準射擊"
	L["Shoot"] = "射擊"
	L["Heroic Strike"] = "英勇打擊"
	L["Cleave"] = "順劈斬"
	L["Slam"] = "猛擊"
	L["Maul"] = "槌擊"
	L["Raptor Strike"] = "猛禽一擊"
end
