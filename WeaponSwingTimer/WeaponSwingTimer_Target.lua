local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end
local L = addon_data.localization_table

addon_data.target = {}

--[[============================================================================================]]--
--[[===================================== SETTINGS RELATED =====================================]]--
--[[============================================================================================]]--

addon_data.target.class = 'WARRIOR'
addon_data.target.name = nil

addon_data.target.main_swing_timer = 0.00001
addon_data.target.prev_main_weapon_speed = 2
addon_data.target.main_weapon_speed = 2
addon_data.target.main_weapon_id = tonumber(string.match(GetInventoryItemLink("target", 16) or "", "item:(%d+)"))
addon_data.target.main_speed_changed = false

addon_data.target.off_swing_timer = 0.00001
addon_data.target.prev_off_weapon_speed = 2
addon_data.target.off_weapon_speed = 2
addon_data.target.off_weapon_id = tonumber(string.match(GetInventoryItemLink("target", 17) or "", "item:(%d+)"))
addon_data.target.has_offhand = false
addon_data.target.off_speed_changed = false

--[[============================================================================================]]--
--[[====================================== LOGIC RELATED =======================================]]--
--[[============================================================================================]]--
addon_data.target.OnPlayerTargetChanged = function()
    if UnitExists("target") then
        addon_data.target.class = select(2, UnitClass("target"))
        addon_data.target.name = UnitName("target")
        addon_data.target.ZeroizeSwingTimers()
    else
        addon_data.target.name = nil
    end
end

addon_data.target.OnInventoryChange = function()
    if not UnitExists("target") then return end
    local new_main_id = tonumber(string.match(GetInventoryItemLink("target", 16) or "", "item:(%d+)"))
    local new_off_id = tonumber(string.match(GetInventoryItemLink("target", 17) or "", "item:(%d+)"))
    if addon_data.target.main_weapon_id ~= new_main_id then
        addon_data.target.UpdateMainWeaponSpeed()
        addon_data.target.ResetMainSwingTimer()
    end
    addon_data.target.main_weapon_id = new_main_id
    if addon_data.target.off_weapon_id ~= new_off_id then
        addon_data.target.UpdateOffWeaponSpeed()
        addon_data.target.ResetOffSwingTimer()
    end
    addon_data.target.off_weapon_id = new_off_id
end

addon_data.target.OnUpdate = function(elapsed)
    if UnitExists("target") then
        addon_data.target.UpdateMainWeaponSpeed()
        addon_data.target.UpdateOffWeaponSpeed()
        if addon_data.target.main_weapon_speed == 0 then
            addon_data.target.main_weapon_speed = 2
        end
        if addon_data.target.off_weapon_speed == 0 then
            addon_data.target.off_weapon_speed = 2
        end
        if addon_data.target.main_speed_changed or addon_data.target.off_speed_changed then
            local main_multiplier = addon_data.target.main_weapon_speed / addon_data.target.prev_main_weapon_speed
            addon_data.target.main_swing_timer = addon_data.target.main_swing_timer * main_multiplier
            if addon_data.target.has_offhand then
                if addon_data.target.prev_off_weapon_speed == 0 then
                    addon_data.target.prev_off_weapon_speed = 2
                end
                local off_multiplier = (addon_data.target.off_weapon_speed / addon_data.target.prev_off_weapon_speed)
                addon_data.target.off_swing_timer = addon_data.target.off_swing_timer * off_multiplier
            end
        end
        addon_data.target.UpdateMainSwingTimer(elapsed)
        addon_data.target.UpdateOffSwingTimer(elapsed)
    end
    addon_data.target.UpdateVisualsOnUpdate()
end

addon_data.target.IsOffhandSwing = function()
    if not addon_data.target.has_offhand then
        return false
    end
    return addon_data.target.off_swing_timer < addon_data.target.main_swing_timer
end

addon_data.target.MessageMatchesTarget = function(msg)
    local target_name = addon_data.target.name
    if not target_name or not msg then
        return false
    end
    return string.find(msg, target_name, 1, true) ~= nil
end

addon_data.target.OnTargetHit = function(msg)
    if not UnitExists("target") or not addon_data.target.MessageMatchesTarget(msg) then
        return
    end
    local is_offhand = addon_data.target.IsOffhandSwing()
    if is_offhand then
        addon_data.target.ResetOffSwingTimer()
    else
        addon_data.target.ResetMainSwingTimer()
    end
end

addon_data.target.OnTargetMiss = function(msg)
    if not UnitExists("target") or not addon_data.target.MessageMatchesTarget(msg) then
        return
    end
    local is_offhand = addon_data.target.IsOffhandSwing()
    local miss_type = "MISS"
    if string.find(msg, "parr", 1, true) or string.find(msg, "招架", 1, true) then
        miss_type = "PARRY"
    end
    addon_data.core.MissHandler("target", miss_type, is_offhand)
end

addon_data.target.ResetMainSwingTimer = function()
    if UnitExists("target") then
        addon_data.target.main_swing_timer = addon_data.target.main_weapon_speed
    end
end

addon_data.target.ResetOffSwingTimer = function()
    if addon_data.target.has_offhand and UnitExists("target") then
        addon_data.target.off_swing_timer = addon_data.target.off_weapon_speed
    end
end

addon_data.target.ZeroizeSwingTimers = function()
    addon_data.target.main_swing_timer = 0.0001
    addon_data.target.off_swing_timer = 0.0001
end

addon_data.target.UpdateMainSwingTimer = function(elapsed)
    if UnitExists("target") then
        if addon_data.target.main_swing_timer > 0 then
            addon_data.target.main_swing_timer = addon_data.target.main_swing_timer - elapsed
            if addon_data.target.main_swing_timer < 0 then
                addon_data.target.main_swing_timer = 0
            end
        end
    end
end

addon_data.target.UpdateOffSwingTimer = function(elapsed)
    if UnitExists("target") then
        if addon_data.target.has_offhand then
            if addon_data.target.off_swing_timer > 0 then
                addon_data.target.off_swing_timer = addon_data.target.off_swing_timer - elapsed
                if addon_data.target.off_swing_timer < 0 then
                    addon_data.target.off_swing_timer = 0
                end
            end
        end
    end
end

addon_data.target.UpdateMainWeaponSpeed = function()
    if UnitExists("target") then
        if addon_data.target.main_weapon_speed then
            addon_data.target.prev_main_weapon_speed = addon_data.target.main_weapon_speed
        else
            addon_data.target.prev_main_weapon_speed, _ = UnitAttackSpeed("target")
        end
        addon_data.target.main_weapon_speed, _ = UnitAttackSpeed("target")
        if addon_data.target.main_weapon_speed ~= addon_data.target.prev_main_weapon_speed then
            addon_data.target.main_speed_changed = true
        else
            addon_data.target.main_speed_changed = false
        end
    end
end

addon_data.target.UpdateOffWeaponSpeed = function()
    if UnitExists("target") then
        if addon_data.target.off_weapon_speed then
            addon_data.target.prev_off_weapon_speed = addon_data.target.off_weapon_speed
        else
            _, addon_data.target.prev_off_weapon_speed = UnitAttackSpeed("target")
        end
        _, addon_data.target.off_weapon_speed = UnitAttackSpeed("target")
        if UnitIsPlayer("target") then
            local _, _, off_skill = UnitAttackBothHands("target")
            if (not off_skill) or (off_skill == 0) then
                addon_data.target.has_offhand = false
                addon_data.target.off_weapon_speed = 0
            else
                addon_data.target.has_offhand = true
                if (not addon_data.target.off_weapon_speed) or (addon_data.target.off_weapon_speed == 0) then
                    addon_data.target.off_weapon_speed = addon_data.target.main_weapon_speed or 2
                end
            end
        else
            if (not addon_data.target.off_weapon_speed) or (addon_data.target.off_weapon_speed == 0) then
                addon_data.target.has_offhand = false
            else
                addon_data.target.has_offhand = true
            end
        end
        if addon_data.target.off_weapon_speed ~= addon_data.target.prev_off_weapon_speed then
            addon_data.target.off_speed_changed = true
        else
            addon_data.target.off_speed_changed = false
        end
    end
end

--[[============================================================================================]]--
--[[===================================== VISUALS RELATED ======================================]]--
--[[============================================================================================]]--
addon_data.target.UpdateVisualsOnUpdate = function()
    local frame = addon_data.target.frame
    if UnitExists("target") then
        frame:Show()
        local main_speed = addon_data.target.main_weapon_speed
        local main_timer = addon_data.target.main_swing_timer
        if main_speed == 0 then
            main_speed = 2
        end
        local main_width = math.min(200 - (200 * (main_timer / main_speed)), 200)
        frame.main_bar:SetWidth(main_width)
        frame.main_spark:SetPoint('TOPLEFT', main_width - 8, 0)
        if main_width == 200 or main_width == 0.001 then
            frame.main_spark:Hide()
        else
            frame.main_spark:Show()
        end
        frame.main_left_text:SetText(L["Main-Hand"])
        frame.main_right_text:SetText(tostring(addon_data.utils.SimpleRound(main_timer, 0.1)))
        if addon_data.target.has_offhand then
            frame.off_bar:Show()
            frame.off_left_text:Show()
            frame.off_right_text:Show()
            local off_speed = addon_data.target.off_weapon_speed
            local off_timer = addon_data.target.off_swing_timer
            if off_speed == 0 then
                off_speed = 2
            end
            local off_width = math.min(200 - (200 * (off_timer / off_speed)), 200)
            frame.off_bar:SetWidth(off_width)
            frame.off_spark:SetPoint('TOPLEFT', off_width - 8, 0)
            if off_width == 200 or off_width == 0.001 then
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
        if addon_data.target.has_offhand then
            frame:SetHeight(26)
        else
            frame:SetHeight(12)
        end
        if addon_data.core.in_combat then
            frame:SetAlpha(1.0)
        else
            frame:SetAlpha(0.25)
        end
    else
        frame:Hide()
    end
end

addon_data.target.OnFrameDragStart = function()
    addon_data.target.frame:StartMoving()
end

addon_data.target.OnFrameDragStop = function()
    local frame = addon_data.target.frame
    frame:StopMovingOrSizing()
    local point, _, rel_point, x_offset, y_offset = frame:GetPoint()
    if x_offset < 20 and x_offset > -20 then
        x_offset = 0
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, rel_point, addon_data.utils.SimpleRound(x_offset, 1), addon_data.utils.SimpleRound(y_offset, 1))
end

addon_data.target.InitializeVisuals = function()
    local font = STANDARD_TEXT_FONT or "Fonts/FRIZQT__.ttf"
    addon_data.target.frame = CreateFrame("Frame", addon_name .. "TargetFrame", UIParent)
    local frame = addon_data.target.frame
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", addon_data.target.OnFrameDragStart)
    frame:SetScript("OnDragStop", addon_data.target.OnFrameDragStop)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, -230)
    frame:SetWidth(200)

    frame.backplane = CreateFrame("Frame", addon_name .. "TargetBackdropFrame", frame)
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
    frame.main_bar:SetVertexColor(0.8, 0.1, 0.1, 1.0)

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
    frame.off_bar:SetVertexColor(0.8, 0.1, 0.1, 1.0)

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

    addon_data.target.UpdateVisualsOnUpdate()
end
