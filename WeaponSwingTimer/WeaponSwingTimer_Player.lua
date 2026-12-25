local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end
local L = addon_data.localization_table

addon_data.player = {}

--[[============================================================================================]]--
--[[===================================== SETTINGS RELATED =====================================]]--
--[[============================================================================================]]--

addon_data.player.class = select(2, UnitClass("player"))
addon_data.player.name = UnitName("player")

addon_data.player.main_swing_timer = 0.00001
addon_data.player.prev_main_weapon_speed = 2
addon_data.player.main_weapon_speed = 2
addon_data.player.main_weapon_id = tonumber(string.match(GetInventoryItemLink("player", 16) or "", "item:(%d+)"))
addon_data.player.main_speed_changed = false
addon_data.player.extra_attacks_flag = false

addon_data.player.off_swing_timer = 0.00001
addon_data.player.prev_off_weapon_speed = 2
addon_data.player.off_weapon_speed = 2
addon_data.player.off_weapon_id = tonumber(string.match(GetInventoryItemLink("player", 17) or "", "item:(%d+)"))
addon_data.player.has_offhand = false
addon_data.player.off_speed_changed = false

--[[============================================================================================]]--
--[[====================================== LOGIC RELATED =======================================]]--
--[[============================================================================================]]--
addon_data.player.OnUpdate = function(elapsed)
    if true then
        addon_data.player.UpdateMainWeaponSpeed()
        addon_data.player.UpdateOffWeaponSpeed()
        if addon_data.player.main_weapon_speed == 0 then
            addon_data.player.main_weapon_speed = 2
        end
        if addon_data.player.off_weapon_speed == 0 then
            addon_data.player.off_weapon_speed = 2
        end
        if addon_data.player.main_speed_changed or addon_data.player.off_speed_changed then
            local main_multiplier = addon_data.player.main_weapon_speed / addon_data.player.prev_main_weapon_speed
            addon_data.player.main_swing_timer = addon_data.player.main_swing_timer * main_multiplier
            if addon_data.player.has_offhand then
				if addon_data.player.prev_off_weapon_speed == 0 then
					addon_data.player.prev_off_weapon_speed = 2
				end
                local off_multiplier = addon_data.player.off_weapon_speed / addon_data.player.prev_off_weapon_speed
                addon_data.player.off_swing_timer = addon_data.player.off_swing_timer * off_multiplier
            end
        end
        addon_data.player.UpdateMainSwingTimer(elapsed)
        addon_data.player.UpdateOffSwingTimer(elapsed)
        addon_data.player.UpdateVisualsOnUpdate()
    end
end

addon_data.player.OnInventoryChange = function()
    local new_main_id = tonumber(string.match(GetInventoryItemLink("player", 16) or "", "item:(%d+)"))
    local new_off_id = tonumber(string.match(GetInventoryItemLink("player", 17) or "", "item:(%d+)"))
    if addon_data.player.main_weapon_id ~= new_main_id then
        addon_data.player.UpdateMainWeaponSpeed()
        addon_data.player.ResetMainSwingTimer()
    end
    addon_data.player.main_weapon_id = new_main_id
    if addon_data.player.off_weapon_id ~= new_off_id then
        addon_data.player.UpdateOffWeaponSpeed()
        addon_data.player.ResetOffSwingTimer()
    end
    addon_data.player.off_weapon_id = new_off_id
end

addon_data.player.IsOffhandSwing = function()
    if not addon_data.player.has_offhand then
        return false
    end
    return addon_data.player.off_swing_timer < addon_data.player.main_swing_timer
end

addon_data.player.OnSelfHit = function()
    local is_offhand = addon_data.player.IsOffhandSwing()
    if is_offhand then
        addon_data.player.ResetOffSwingTimer()
    else
        if addon_data.player.extra_attacks_flag == false then
            addon_data.player.ResetMainSwingTimer()
        end
        addon_data.player.extra_attacks_flag = false
    end
end

addon_data.player.OnSelfMiss = function(msg)
    local is_offhand = addon_data.player.IsOffhandSwing()
    local miss_type = "MISS"
    if msg and (string.find(msg, "parr", 1, true) or string.find(msg, "招架", 1, true)) then
        miss_type = "PARRY"
    end
    addon_data.core.MissHandler("player", miss_type, is_offhand)
end

addon_data.player.OnExtraAttack = function()
    addon_data.player.extra_attacks_flag = true
end

addon_data.player.ResetMainSwingTimer = function()
    addon_data.player.main_swing_timer = addon_data.player.main_weapon_speed
end

addon_data.player.ResetOffSwingTimer = function()
    if addon_data.player.has_offhand then
        addon_data.player.off_swing_timer = addon_data.player.off_weapon_speed
    end
end

addon_data.player.ZeroizeSwingTimers = function()
    addon_data.player.main_swing_timer = 0.0001
    addon_data.player.off_swing_timer = 0.0001
end

addon_data.player.UpdateMainSwingTimer = function(elapsed)
    if true then
        if addon_data.player.main_swing_timer > 0 then
            addon_data.player.main_swing_timer = addon_data.player.main_swing_timer - elapsed
            if addon_data.player.main_swing_timer < 0 then
                addon_data.player.main_swing_timer = 0
            end
        end
    end
end

addon_data.player.UpdateOffSwingTimer = function(elapsed)
    if true then
        if addon_data.player.has_offhand then
            if addon_data.player.off_swing_timer > 0 then
                addon_data.player.off_swing_timer = addon_data.player.off_swing_timer - elapsed
                if addon_data.player.off_swing_timer < 0 then
                    addon_data.player.off_swing_timer = 0
                end
            end
        end
    end
end

addon_data.player.UpdateMainWeaponSpeed = function()
    addon_data.player.prev_main_weapon_speed = addon_data.player.main_weapon_speed
    addon_data.player.main_weapon_speed, _ = UnitAttackSpeed("player")
    if addon_data.player.main_weapon_speed ~= addon_data.player.prev_main_weapon_speed then
        addon_data.player.main_speed_changed = true
    else
        addon_data.player.main_speed_changed = false
    end
end

addon_data.player.UpdateOffWeaponSpeed = function()
	if addon_data.player.off_weapon_speed == nil then
		addon_data.player.prev_off_weapon_speed = 2
	else
		addon_data.player.prev_off_weapon_speed = addon_data.player.off_weapon_speed
	end
    _, addon_data.player.off_weapon_speed = UnitAttackSpeed("player")
    local _, _, off_skill = UnitAttackBothHands("player")
    if (not off_skill) or (off_skill == 0) then
        addon_data.player.has_offhand = false
        addon_data.player.off_weapon_speed = 0
    else
        addon_data.player.has_offhand = true
        if (not addon_data.player.off_weapon_speed) or (addon_data.player.off_weapon_speed == 0) then
            addon_data.player.off_weapon_speed = addon_data.player.main_weapon_speed or 2
        end
    end
    if addon_data.player.off_weapon_speed ~= addon_data.player.prev_off_weapon_speed then
        addon_data.player.off_speed_changed = true
    else
        addon_data.player.off_speed_changed = false
    end
end

--[[============================================================================================]]--
--[[===================================== VISUALS RELATED ======================================]]--
--[[============================================================================================]]--
addon_data.player.UpdateVisualsOnUpdate = function()
    local frame = addon_data.player.frame
    if true then
        local main_speed = addon_data.player.main_weapon_speed
        local main_timer = addon_data.player.main_swing_timer
        if main_speed == 0 then
            main_speed = 2
        end
        local main_width = math.min(300 - (300 * (main_timer / main_speed)), 300)
        frame.main_bar:SetWidth(main_width)
        frame.main_spark:SetPoint('TOPLEFT', main_width - 8, 0)
        if main_width == 300 or main_width == 0.001 then
            frame.main_spark:Hide()
        else
            frame.main_spark:Show()
        end
        frame.main_left_text:SetText(L["Main-Hand"])
        frame.main_right_text:SetText(tostring(addon_data.utils.SimpleRound(main_timer, 0.1)))
        if addon_data.player.has_offhand then
            frame.off_bar:Show()
            frame.off_left_text:Show()
            frame.off_right_text:Show()
            local off_speed = addon_data.player.off_weapon_speed
            local off_timer = addon_data.player.off_swing_timer
            if off_speed == 0 then
                off_speed = 2
            end
            local off_width = math.min(300 - (300 * (off_timer / off_speed)), 300)
            frame.off_bar:SetWidth(off_width)
            frame.off_spark:SetPoint('TOPLEFT', off_width - 8, 0)
            if off_width == 300 or off_width == 0.001 then
                frame.off_spark:Hide()
            else
                frame.off_spark:Show()
            end
            frame.off_left_text:SetText(L["Off-Hand"])
            frame.off_right_text:SetText(tostring(addon_data.utils.SimpleRound(off_timer, 0.1)))
        else
            frame.off_bar:Hide()
            frame.off_left_text:Hide()
            frame.off_right_text:Hide()
        end
        if addon_data.player.has_offhand then
            frame:SetHeight(26)
        else
            frame:SetHeight(12)
        end
        if addon_data.core.in_combat then
            frame:SetAlpha(1.0)
        else
            frame:SetAlpha(0.25)
        end
    end
end

addon_data.player.OnFrameDragStart = function()
    addon_data.player.frame:StartMoving()
end

addon_data.player.OnFrameDragStop = function()
    local frame = addon_data.player.frame
    frame:StopMovingOrSizing()
    local point, _, rel_point, x_offset, y_offset = frame:GetPoint()
    if x_offset < 20 and x_offset > -20 then
        x_offset = 0
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, rel_point, addon_data.utils.SimpleRound(x_offset, 1), addon_data.utils.SimpleRound(y_offset, 1))
end

addon_data.player.InitializeVisuals = function()
    local font = STANDARD_TEXT_FONT or "Fonts/FRIZQT__.ttf"
    addon_data.player.frame = CreateFrame("Frame", addon_name .. "PlayerFrame", UIParent)
    local frame = addon_data.player.frame
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", addon_data.player.OnFrameDragStart)
    frame:SetScript("OnDragStop", addon_data.player.OnFrameDragStop)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
    frame:SetWidth(300)

    frame.backplane = CreateFrame("Frame", addon_name .. "PlayerBackdropFrame", frame)
    frame.backplane:SetPoint('TOPLEFT', -9, 9)
    frame.backplane:SetPoint('BOTTOMRIGHT', 9, -9)
    frame.backplane:SetFrameStrata('BACKGROUND')
    frame.backplane:SetBackdrop({
        bgFile = "Interface/AddOns/WeaponSwingTimer/Images/Background",
        edgeFile = nil,
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 8, right = 8, top = 8, bottom = 8}
    })
    frame.backplane:SetBackdropColor(0, 0, 0, 0.5)

    frame.main_bar = frame:CreateTexture(nil, "ARTWORK")
    frame.main_bar:SetPoint("TOPLEFT", 0, 0)
    frame.main_bar:SetHeight(12)
    frame.main_bar:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Bar')
    frame.main_bar:SetVertexColor(0.1, 0.1, 0.9, 1.0)

    frame.main_spark = frame:CreateTexture(nil, "OVERLAY")
    frame.main_spark:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Spark')
    frame.main_spark:SetSize(16, 12)

    frame.main_left_text = frame:CreateFontString(nil, "OVERLAY")
    frame.main_left_text:SetFont(font, 10)
    frame.main_left_text:SetJustifyV("CENTER")
    frame.main_left_text:SetJustifyH("LEFT")
    frame.main_left_text:SetPoint("TOPLEFT", 2, -1)
    frame.main_left_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    frame.main_right_text = frame:CreateFontString(nil, "OVERLAY")
    frame.main_right_text:SetFont(font, 10)
    frame.main_right_text:SetJustifyV("CENTER")
    frame.main_right_text:SetJustifyH("RIGHT")
    frame.main_right_text:SetPoint("TOPRIGHT", -5, -1)
    frame.main_right_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    frame.off_bar = frame:CreateTexture(nil, "ARTWORK")
    frame.off_bar:SetPoint("BOTTOMLEFT", 0, 0)
    frame.off_bar:SetHeight(12)
    frame.off_bar:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Bar')
    frame.off_bar:SetVertexColor(0.1, 0.1, 0.9, 1.0)

    frame.off_spark = frame:CreateTexture(nil, "OVERLAY")
    frame.off_spark:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Spark')
    frame.off_spark:SetSize(16, 12)

    frame.off_left_text = frame:CreateFontString(nil, "OVERLAY")
    frame.off_left_text:SetFont(font, 10)
    frame.off_left_text:SetJustifyV("CENTER")
    frame.off_left_text:SetJustifyH("LEFT")
    frame.off_left_text:SetPoint("BOTTOMLEFT", 2, 1)
    frame.off_left_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    frame.off_right_text = frame:CreateFontString(nil, "OVERLAY")
    frame.off_right_text:SetFont(font, 10)
    frame.off_right_text:SetJustifyV("CENTER")
    frame.off_right_text:SetJustifyH("RIGHT")
    frame.off_right_text:SetPoint("BOTTOMRIGHT", -5, 1)
    frame.off_right_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    addon_data.player.UpdateVisualsOnUpdate()
    frame:Show()
end
