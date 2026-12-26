local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end
local L = addon_data.localization_table

addon_data.hunter = {}

addon_data.hunter.shot_spell_ids = {
    [75] = {spell_name = L["Auto Shot"], rank = nil, cast_time = 0.5, cooldown = nil},
	[5384] = {spell_name = L["Feign Death"], rank = nil, cast_time = nil, cooldown = nil},
	[19506] = {spell_name = L["Trueshot Aura"], rank = 1, cast_time = nil, cooldown = nil},
	[20905] = {spell_name = L["Trueshot Aura"], rank = 2, cast_time = nil, cooldown = nil},
	[20906] = {spell_name = L["Trueshot Aura"], rank = 3, cast_time = nil, cooldown = nil},
    [2643] =  {spell_name = L["Multi-Shot"], rank = 1, cast_time = 0.5, cooldown = 10},
    [14288] = {spell_name = L["Multi-Shot"], rank = 2, cast_time = 0.5, cooldown = 10},
    [14289] = {spell_name = L["Multi-Shot"], rank = 3, cast_time = 0.5, cooldown = 10},
    [14290] = {spell_name = L["Multi-Shot"], rank = 4, cast_time = 0.5, cooldown = 10},
    [25294] = {spell_name = L["Multi-Shot"], rank = 5, cast_time = 0.5, cooldown = 10},
    [19434] = {spell_name = L["Aimed Shot"], rank = 1, cast_time = 3.5, cooldown = 6},
    [20900] = {spell_name = L["Aimed Shot"], rank = 2, cast_time = 3.5, cooldown = 6},
    [20901] = {spell_name = L["Aimed Shot"], rank = 3, cast_time = 3.5, cooldown = 6},
    [20902] = {spell_name = L["Aimed Shot"], rank = 4, cast_time = 3.5, cooldown = 6},
    [20903] = {spell_name = L["Aimed Shot"], rank = 5, cast_time = 3.5, cooldown = 6},
    [20904] = {spell_name = L["Aimed Shot"], rank = 6, cast_time = 3.5, cooldown = 6},
    [5019] = {spell_name = L["Shoot"], rank = nil, cast_time = nil, cooldown = nil}
}

addon_data.hunter.is_spell_multi_shot = function(spell_id)
    return (spell_id == 2643) or (spell_id == 14288) or (spell_id == 14289) or
           (spell_id == 14290) or (spell_id == 25294)
end

addon_data.hunter.is_spell_aimed_shot = function(spell_id)
    return (spell_id == 19434) or (spell_id == 20900) or (spell_id == 20901) or
           (spell_id == 20902) or (spell_id == 20903) or (spell_id == 20904)
end

addon_data.hunter.is_spell_auto_shot = function(spell_id)
    return (spell_id == 75)
end

addon_data.hunter.is_spell_shoot = function(spell_id)
    return (spell_id == 5019)
end

local function IsRangedClass()
    local _, class = UnitClass("player")
    return class == "HUNTER" or class == "MAGE" or class == "PRIEST" or class == "WARLOCK"
end

addon_data.hunter.shooting = false
addon_data.hunter.range_speed = 3
addon_data.hunter.auto_cast_time = 0.50
addon_data.hunter.shot_timer = 0.50
addon_data.hunter.last_shot_time = GetTime()
addon_data.hunter.auto_shot_ready = true
addon_data.hunter.FeignStatus = false
addon_data.hunter.FeignFullReset = false
addon_data.hunter.range_auto_speed_modified = 1
addon_data.hunter.base_speed = 1
addon_data.hunter.spell_GCD = 0
addon_data.hunter.spell_GCD_Time = 0

addon_data.hunter.casting_auto = false
addon_data.hunter.range_cast_speed_modifer = 1
addon_data.hunter.range_weapon_id = 0
addon_data.hunter.has_moved = false

-- 1.12.1 movement tracking via movement hooks + map position
addon_data.hunter.is_moving_keys = {
    forward = false,
    backward = false,
    strafe_left = false,
    strafe_right = false
}
addon_data.hunter.prev_map_x = 0
addon_data.hunter.prev_map_y = 0

local function HookGlobalFunc(name, callback)
    local orig = _G[name]
    if type(orig) == "function" then
        _G[name] = function(...)
            local r1, r2, r3, r4, r5 = orig(...)
            callback(...)
            return r1, r2, r3, r4, r5
        end
    end
end

HookGlobalFunc("MoveForwardStart", function() addon_data.hunter.is_moving_keys.forward = true end)
HookGlobalFunc("MoveForwardStop", function() addon_data.hunter.is_moving_keys.forward = false end)
HookGlobalFunc("MoveBackwardStart", function() addon_data.hunter.is_moving_keys.backward = true end)
HookGlobalFunc("MoveBackwardStop", function() addon_data.hunter.is_moving_keys.backward = false end)
HookGlobalFunc("StrafeLeftStart", function() addon_data.hunter.is_moving_keys.strafe_left = true end)
HookGlobalFunc("StrafeLeftStop", function() addon_data.hunter.is_moving_keys.strafe_left = false end)
HookGlobalFunc("StrafeRightStart", function() addon_data.hunter.is_moving_keys.strafe_right = true end)
HookGlobalFunc("StrafeRightStop", function() addon_data.hunter.is_moving_keys.strafe_right = false end)

HookGlobalFunc("JumpOrAscendStart", function()
	if addon_data.hunter.FeignStatus then
		addon_data.hunter.FeignDeath()
		addon_data.hunter.FeignStatus = false
	end
end)

addon_data.hunter.CheckPlayerMoved = function()
    local keys = addon_data.hunter.is_moving_keys
    if keys.forward or keys.backward or keys.strafe_left or keys.strafe_right then
        return true
    end
    local x, y = GetPlayerMapPosition("player")
    if x and y and (x ~= 0 or y ~= 0) then
        local moved = (x ~= addon_data.hunter.prev_map_x) or (y ~= addon_data.hunter.prev_map_y)
        addon_data.hunter.prev_map_x = x
        addon_data.hunter.prev_map_y = y
        return moved
    end
    return false
end

addon_data.hunter.StartCastingSpell = function(spell_id, duration_ms)
    if not addon_data.castbar.casting and UnitCanAttack('player', 'target') then
        local info = addon_data.hunter.shot_spell_ids[spell_id]
        local cast_time = duration_ms or (info and info.cast_time and (info.cast_time * 1000)) or 0
        if cast_time == 0 then
            return
        end
        if not addon_data.hunter.is_spell_auto_shot(spell_id) and
           not addon_data.hunter.is_spell_shoot(spell_id) and cast_time > 0 then
               addon_data.castbar.casting = true
        end
	end
end

addon_data.hunter.OnInventoryChange = function()
	local _, class = UnitClass("player")
	if (class == "HUNTER" or class == "MAGE" or class == "PRIEST" or class == "WARLOCK") then
		addon_data.hunter.range_weapon_id = tonumber(string.match(GetInventoryItemLink("player", 18) or "", "item:(%d+)"))
		local weapon_id = addon_data.hunter.range_weapon_id
		if weapon_id == nil or not addon_data.ranged_DB.item_ids[weapon_id] then
			addon_data.hunter.base_speed = 1
		else
			addon_data.hunter.base_speed = addon_data.ranged_DB.item_ids[weapon_id].base_speed
		end
	end
end

addon_data.hunter.FeignDeath = function()
    addon_data.hunter.last_shot_time = GetTime()
	if not addon_data.hunter.FeignFullReset then
		addon_data.hunter.FeignFullReset = true
	end
    addon_data.hunter.ResetShotTimer()
end

addon_data.hunter.UpdateRangeCastSpeedModifier = function()
	local _, class = UnitClass("player")
	if addon_data.hunter.base_speed == 1 and (class == "HUNTER" or class == "MAGE" or class == "PRIEST" or class == "WARLOCK") then
		addon_data.hunter.range_weapon_id = tonumber(string.match(GetInventoryItemLink("player", 18) or "", "item:(%d+)"))
		local weapon_id = addon_data.hunter.range_weapon_id
		if weapon_id == nil or not addon_data.ranged_DB.item_ids[weapon_id] then
			addon_data.hunter.base_speed = 1
        else
			addon_data.hunter.base_speed = addon_data.ranged_DB.item_ids[weapon_id].base_speed
		end
	else
		local range_speed = UnitRangedDamage("player")
		if range_speed == nil or range_speed == 0 then
			range_speed = 1
		else
			addon_data.hunter.range_cast_speed_modifer = range_speed / addon_data.hunter.base_speed
		end
	end
end

addon_data.hunter.ResetShotTimer = function()
    local curr_time = GetTime()
    local range_speed = addon_data.hunter.range_speed
    if (curr_time + 0.05 - addon_data.hunter.last_shot_time) > (range_speed - addon_data.hunter.auto_cast_time) then
		addon_data.hunter.shot_timer = addon_data.hunter.auto_cast_time
		addon_data.hunter.auto_shot_ready = true
    elseif curr_time ~= addon_data.hunter.last_shot_time and not addon_data.castbar.casting then
        addon_data.hunter.shot_timer = curr_time - addon_data.hunter.last_shot_time
        addon_data.hunter.auto_shot_ready = false
	elseif addon_data.castbar.casting then
		if (curr_time - addon_data.hunter.last_shot_time) > (3 * addon_data.hunter.range_cast_speed_modifer) then
			addon_data.hunter.shot_timer = addon_data.hunter.auto_cast_time
		end
    else
        addon_data.hunter.shot_timer = range_speed
        addon_data.hunter.auto_shot_ready = false
    end
end

addon_data.hunter.UpdateAutoShotTimer = function(elapsed)
	local shot_timer = addon_data.hunter.shot_timer
	local _, class = UnitClass("player")
    if addon_data.hunter.shot_timer < 0 then
		addon_data.hunter.shot_timer = 0
	else
		addon_data.hunter.shot_timer = shot_timer - elapsed
	end
	if class == "WARLOCK" or class == "MAGE" or class == "PRIEST" then
		addon_data.hunter.auto_cast_time = 0.5
	else
		addon_data.hunter.UpdateRangeCastSpeedModifier()
		addon_data.hunter.auto_cast_time = 0.5 * addon_data.hunter.range_cast_speed_modifer
	end
    if addon_data.hunter.has_moved or addon_data.castbar.casting then
		addon_data.hunter.casting_auto = false
        if addon_data.hunter.shot_timer <= addon_data.hunter.auto_cast_time then
            addon_data.hunter.ResetShotTimer()
        end
    end
    if addon_data.hunter.shot_timer <= addon_data.hunter.auto_cast_time then
        addon_data.hunter.auto_shot_ready = true
        if not addon_data.hunter.shooting then
            addon_data.hunter.ResetShotTimer()
        end
    else
         addon_data.hunter.auto_shot_ready = false
    end
end

addon_data.hunter.OnUpdate = function(elapsed)
    if IsRangedClass() then
        addon_data.hunter.has_moved = addon_data.hunter.CheckPlayerMoved()
		if addon_data.hunter.FeignStatus and addon_data.hunter.has_moved then
			addon_data.hunter.FeignDeath()
			addon_data.hunter.FeignStatus = false
		end
        addon_data.hunter.UpdateAutoShotTimer(elapsed)
        addon_data.hunter.UpdateVisualsOnUpdate()
    end
end

addon_data.hunter.OnStartAutorepeatSpell = function()
    addon_data.hunter.shooting = true
end

addon_data.hunter.OnStopAutorepeatSpell = function()
    addon_data.hunter.shooting = false
end

addon_data.hunter.OnSpellcastStart = function(spell_name, duration_ms)
    addon_data.hunter.FeignStatus = false
    if spell_name == L["Auto Shot"] then
        addon_data.hunter.casting_auto = true
        addon_data.hunter.StartCastingSpell(75, duration_ms)
    elseif spell_name == L["Multi-Shot"] then
        addon_data.hunter.StartCastingSpell(25294, duration_ms)
    elseif spell_name == L["Aimed Shot"] then
        addon_data.hunter.StartCastingSpell(20904, duration_ms)
    end
end

addon_data.hunter.OnUnitSpellCastSucceeded = function(unit, spell_id)
    if unit == 'player' then
	    addon_data.castbar.casting = false
        if spell_id and addon_data.hunter.shot_spell_ids[spell_id] then
            local spell_name = addon_data.hunter.shot_spell_ids[spell_id].spell_name
			if spell_name == L["Feign Death"] or spell_name == L["Trueshot Aura"] then
				if spell_name == L["Feign Death"] then
					addon_data.hunter.FeignStatus = true
				end
				addon_data.hunter.FeignDeath()
				return
			end
			if addon_data.castbar.is_spell_aimed_shot(spell_id) then
				addon_data.castbar.pushbackValue = 1
				addon_data.castbar.initial_pushback_time = 0
				addon_data.castbar.hitcount = 0
				addon_data.hunter.ResetShotTimer()
				addon_data.hunter.shot_timer = addon_data.hunter.auto_cast_time
			end
            if addon_data.hunter.is_spell_auto_shot(spell_id) or addon_data.hunter.is_spell_shoot(spell_id) then
				addon_data.hunter.FeignFullReset = false
                addon_data.hunter.last_shot_time = GetTime()
                addon_data.hunter.ResetShotTimer()
				addon_data.hunter.casting_auto = false
            end
			if addon_data.hunter.is_spell_shoot(spell_id) then
				local new_range_speed = UnitRangedDamage("player")
				if new_range_speed and new_range_speed > 0 then
					addon_data.hunter.range_speed = new_range_speed
				end
			end
        end

		if addon_data.hunter.is_spell_auto_shot(spell_id) then
			local new_range_speed = UnitRangedDamage("player")
			if new_range_speed and new_range_speed > 0 and new_range_speed ~= addon_data.hunter.range_speed then
				if not addon_data.hunter.auto_shot_ready then
					addon_data.hunter.shot_timer = addon_data.hunter.shot_timer *
											(new_range_speed / addon_data.hunter.range_speed)
				end
				addon_data.hunter.range_speed = new_range_speed
				addon_data.hunter.range_auto_speed_modified = addon_data.hunter.range_cast_speed_modifer
			end
		end
    end
end

addon_data.hunter.OnUnitSpellCastInterrupted = function(unit, spell_id)
	addon_data.castbar.casting = false
	if unit == 'player' and addon_data.hunter.is_spell_auto_shot(spell_id) then
		addon_data.hunter.casting_auto = false
	end
end

addon_data.hunter.UpdateVisualsOnUpdate = function()
    if not IsRangedClass() then return end
    local frame = addon_data.hunter.frame
    local range_speed = addon_data.hunter.range_speed
    local shot_timer = addon_data.hunter.shot_timer
    local auto_cast_time = addon_data.hunter.auto_cast_time
    local mult_cast_time = 0.5 * addon_data.hunter.range_cast_speed_modifer

    frame.shot_bar_text:SetText(tostring(addon_data.utils.SimpleRound(shot_timer, 0.1)))
    if addon_data.core.in_combat or addon_data.hunter.shooting or addon_data.castbar.casting_shot then
        frame:Show()
        frame:SetAlpha(1.0)
    else
        frame:Hide()
        return
    end

    local new_width
    if addon_data.hunter.auto_shot_ready then
        frame.shot_bar:SetVertexColor(0.8, 0.0, 0.0, 1.0)
        new_width = 200 * (auto_cast_time - shot_timer) / auto_cast_time
        frame.multishot_clip_bar:Hide()
    else
        frame.shot_bar:SetVertexColor(0.95, 0.95, 0.95, 1.0)
        new_width = 200 * ((shot_timer - auto_cast_time) / (range_speed - auto_cast_time))
        local _, class = UnitClass("player")
        if class == "HUNTER" then
            frame.multishot_clip_bar:Show()
            local multishot_clip_width = math.min(400 * (mult_cast_time / addon_data.hunter.range_speed), 200)
            frame.multishot_clip_width = multishot_clip_width
            frame.multishot_clip_bar:SetWidth(multishot_clip_width)
        else
            frame.multishot_clip_bar:Hide()
        end
    end
    if new_width < 2 then
        new_width = 2
    end
    frame.shot_bar:SetWidth(math.min(new_width, 200))
    frame:SetSize(200, 12)
end

addon_data.hunter.OnFrameDragStart = function()
    addon_data.hunter.frame:StartMoving()
end

addon_data.hunter.OnFrameDragStop = function()
    local frame = addon_data.hunter.frame
    frame:StopMovingOrSizing()
    local point, _, rel_point, x_offset, y_offset = frame:GetPoint()
    if x_offset < 20 and x_offset > -20 then
        x_offset = 0
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, rel_point, addon_data.utils.SimpleRound(x_offset, 1), addon_data.utils.SimpleRound(y_offset, 1))
end

addon_data.hunter.InitializeVisuals = function()
    local font = STANDARD_TEXT_FONT or "Fonts/FRIZQT__.ttf"
    addon_data.hunter.frame = CreateFrame("Frame", addon_name .. "HunterAutoshotFrame", UIParent)
    local frame = addon_data.hunter.frame
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", addon_data.hunter.OnFrameDragStart)
    frame:SetScript("OnDragStop", addon_data.hunter.OnFrameDragStop)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, -260)
    frame:SetSize(200, 12)

    frame.backplane = CreateFrame("Frame", addon_name .. "HunterBackdropFrame", frame)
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

    frame.shot_bar = frame:CreateTexture(nil, "ARTWORK")
    frame.shot_bar:SetPoint("BOTTOM", 0, 0)
    frame.shot_bar:SetHeight(12)
    frame.shot_bar:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Bar')
    frame.shot_bar:SetVertexColor(0.95, 0.95, 0.95, 1.0)

    frame.shot_bar_text = frame:CreateFontString(nil, "OVERLAY")
    frame.shot_bar_text:SetFont(font, 12)
    frame.shot_bar_text:SetJustifyV("CENTER")
    frame.shot_bar_text:SetJustifyH("CENTER")
    frame.shot_bar_text:SetPoint("BOTTOMRIGHT", -5, 0)
    frame.shot_bar_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    frame.multishot_clip_bar = frame:CreateTexture(nil, "OVERLAY")
    frame.multishot_clip_bar:SetPoint("BOTTOM", 0, 0)
    frame.multishot_clip_bar:SetHeight(12)
    frame.multishot_clip_bar:SetTexture(1.0, 0.0, 0.0, 0.7)

    frame.auto_shot_cast_bar = frame:CreateTexture(nil, "OVERLAY")
    frame.auto_shot_cast_bar:Hide()

    if IsRangedClass() then
        frame:Show()
        addon_data.hunter.UpdateVisualsOnUpdate()
    else
        frame:Hide()
    end
end
