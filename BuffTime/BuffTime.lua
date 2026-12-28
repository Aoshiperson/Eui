--[[
	BuffTime: Refactored for Emberveil (1.12.1 API / Lua 5.1)
]]

local _G = _G
local floor = math.floor
local format = string.format

local BUFF_SIZE = 28 -- 图标大小（像素，原版默认 30）

local function ApplyCustomFont(fontString)
	if not fontString.fontCustomized then
		local oldFont, oldSize, oldFlags = fontString:GetFont()
		fontString:SetFont("Interface\\Fonts\\ledfont.ttf", 10, "OUTLINE")
		if not fontString:GetFont() then
			fontString:SetFont("Fonts\\ledfont.ttf", 10, "OUTLINE")
		end
		if not fontString:GetFont() and oldFont then
			fontString:SetFont(oldFont, oldSize or 10, oldFlags or "OUTLINE")
		end
		fontString.fontCustomized = true
	end
end

local function FormatTime(fontString, timeLeft)
	if not fontString or not fontString.SetText then return end

	if timeLeft and timeLeft > 0 then
		local t = floor(timeLeft)
		if fontString.lastSecond == t and fontString:IsShown() then return end
		fontString.lastSecond = t

		ApplyCustomFont(fontString)

		if t < 60 then
			fontString:SetText(format("|cFFFF00000:%02d|r", t))
		elseif t < 3600 then
			local m = floor(t / 60)
			local s = t % 60
			if t < 600 then
				fontString:SetText(format("|cFFFF9B00%d:%02d|r", m, s))
			else
				fontString:SetText(format("|cFF00FF00%d:%02d|r", m, s))
			end
		else
			local h = floor(t / 3600)
			local m = floor((t % 3600) / 60)
			fontString:SetText(format("|cFF00FF00%dh%02d|r", h, m))
		end
		fontString:SetVertexColor(1, 1, 1)
		fontString:Show()
	else
		fontString.lastSecond = nil
		fontString:Hide()
	end
end

-- 仅在加载时执行一次：调整图标大小与裁切黑边
local function ResizeButtons()
	local function apply(btn)
		if not btn then return end
		btn:SetWidth(BUFF_SIZE)
		btn:SetHeight(BUFF_SIZE)

		local icon = _G[btn:GetName() .. "Icon"]
		if icon then
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end

		local border = _G[btn:GetName() .. "Border"]
		if border then
			border:SetWidth(BUFF_SIZE + 2)
			border:SetHeight(BUFF_SIZE + 2)
		end
	end

	for i = 0, 23 do
		apply(_G["BuffButton" .. i])
	end
	apply(_G["TempEnchant1"])
	apply(_G["TempEnchant2"])
end

-- Hook 时间刷新
if type(BuffFrame_UpdateDuration) == "function" then
	BuffFrame_UpdateDuration = function(buffButton, timeLeft)
		if not buffButton then return end
		local duration = _G[buffButton:GetName() .. "Duration"]
		if not duration then return end

		if timeLeft and timeLeft > 0 then
			FormatTime(duration, timeLeft)
		else
			duration.lastSecond = nil
			duration:Hide()
		end
	end
end

-- Hook 永久 Buff 显示 N/A
local function ShowNA(button)
	if button and button:IsShown() and button.untilCancelled == 1 then
		local duration = _G[button:GetName() .. "Duration"]
		if duration and (duration.lastSecond ~= -1 or not duration:IsShown()) then
			duration.lastSecond = -1
			ApplyCustomFont(duration)
			duration:SetText("|cFFCCCCCCN/A|r")
			duration:SetVertexColor(1, 1, 1)
			duration:Show()
		end
	end
end

if type(BuffButton_Update) == "function" then
	local orig_BuffButton_Update = BuffButton_Update
	BuffButton_Update = function(self, ...)
		orig_BuffButton_Update(self, ...)
		ShowNA(self or this)
	end
end

if type(BuffButton_OnUpdate) == "function" then
	local orig_BuffButton_OnUpdate = BuffButton_OnUpdate
	BuffButton_OnUpdate = function(self, ...)
		orig_BuffButton_OnUpdate(self, ...)
		ShowNA(self or this)
	end
end

ResizeButtons()
