local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end

addon_data.utils = {}

-- Sends the given message to the chat frame with the addon name in front.
addon_data.utils.PrintMsg = function(msg)
	local chat_msg = "|cFF00FFB0" .. addon_name .. ": |r" .. msg
	DEFAULT_CHAT_FRAME:AddMessage(chat_msg)
end

-- Rounds the given number to the given step.
-- If num was 1.17 and step was 0.1 then this would return 1.1
addon_data.utils.SimpleRound = function(num, step)
    return floor(num / step) * step
end
