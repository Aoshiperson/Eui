local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end
local L = addon_data.localization_table

addon_data.castbar = {}

addon_data.castbar.shot_spell_ids = {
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

addon_data.castbar.is_spell_multi_shot = function(spell_id)
    return (spell_id == 2643) or (spell_id == 14288) or (spell_id == 14289) or
           (spell_id == 14290) or (spell_id == 25294)
end

addon_data.castbar.is_spell_aimed_shot = function(spell_id)
    return (spell_id == 19434) or (spell_id == 20900) or (spell_id == 20901) or
           (spell_id == 20902) or (spell_id == 20903) or (spell_id == 20904)
end

addon_data.castbar.is_spell_auto_shot = function(spell_id)
    return (spell_id == 75)
end

addon_data.castbar.is_spell_shoot = function(spell_id)
    return (spell_id == 5019)
end

addon_data.castbar.casting = false
addon_data.castbar.casting_shot = false
addon_data.castbar.casting_spell_id = 0
addon_data.castbar.cast_timer = 0.1
addon_data.castbar.cast_time = 0.1
addon_data.castbar.last_failed_time = GetTime()
addon_data.castbar.cast_start_time = GetTime()
addon_data.castbar.hitcount = 0
addon_data.castbar.initial_pushback_time = 0
addon_data.castbar.initial_cast_time = 0
addon_data.castbar.total_pushback = 0

addon_data.castbar.CastPushback = function()
	if addon_data.castbar.casting_shot then
        addon_data.castbar.pushbackValue = addon_data.castbar.pushbackValue or 1
		if ((GetTime() - addon_data.castbar.cast_start_time) < 1) and (addon_data.castbar.hitcount < 1) then
			addon_data.castbar.initial_pushback_time = GetTime() - addon_data.castbar.cast_start_time
		end
		if addon_data.castbar.initial_pushback_time > 0 then
			addon_data.castbar.cast_time = addon_data.castbar.cast_time + addon_data.castbar.initial_pushback_time
			addon_data.castbar.initial_pushback_time = 0
			addon_data.castbar.pushbackValue = 1
		else
			addon_data.castbar.cast_time = addon_data.castbar.cast_time + addon_data.castbar.pushbackValue
		end
		addon_data.castbar.hitcount = addon_data.castbar.hitcount + 1
        addon_data.castbar.pushbackValue = math.max(addon_data.castbar.pushbackValue - 0.2, 0.2)
	end
end

addon_data.castbar.StartCastingSpell = function(spell_id, duration_ms)
    if (GetTime() - addon_data.castbar.last_failed_time) > 0 then
        if not addon_data.castbar.casting and UnitCanAttack('player', 'target') then
            local info = addon_data.castbar.shot_spell_ids[spell_id]
            local spell_name = info and info.spell_name or ""
            local cast_time = duration_ms or (info and info.cast_time and (info.cast_time * 1000)) or 0
            if cast_time == 0 then
                return
            end
            if not addon_data.castbar.is_spell_auto_shot(spell_id) and
               not addon_data.castbar.is_spell_shoot(spell_id) and cast_time > 0 then
                    addon_data.castbar.casting = true
            end

			if (not addon_data.castbar.casting_shot) and (addon_data.castbar.is_spell_multi_shot(spell_id) or addon_data.castbar.is_spell_aimed_shot(spell_id)) then
				addon_data.castbar.cast_start_time = GetTime()
				addon_data.castbar.casting_shot = true
				addon_data.castbar.casting_spell_id = spell_id
				addon_data.castbar.pushbackValue = 1
				addon_data.castbar.initial_pushback_time = 0
				addon_data.castbar.initial_cast_time = cast_time / 1000
				addon_data.castbar.cast_time = cast_time / 1000
				addon_data.castbar.cast_timer = 0
				addon_data.castbar.frame.spell_bar:SetVertexColor(0.7, 0.4, 0, 1)

				addon_data.castbar.frame.spell_text_center:SetText(spell_name)
			end
		end
	end
end

addon_data.castbar.UpdateCastTimer = function(elapsed)
	local base_cast_time = addon_data.castbar.shot_spell_ids[addon_data.castbar.casting_spell_id].cast_time
	if (addon_data.castbar.cast_timer < 0.25) then
		addon_data.castbar.cast_time = base_cast_time * addon_data.hunter.range_cast_speed_modifer
	end
    addon_data.castbar.cast_timer = GetTime() - addon_data.castbar.cast_start_time
    if addon_data.castbar.cast_timer > addon_data.castbar.cast_time + 0.5 then
        addon_data.castbar.OnUnitSpellCastFailed('player', addon_data.castbar.casting_spell_id)
    end
	addon_data.castbar.total_pushback = addon_data.castbar.cast_time - addon_data.castbar.initial_cast_time
end

addon_data.castbar.OnUpdate = function(elapsed)
	local _, class = UnitClass("player")
    if class == "HUNTER" then
        if addon_data.castbar.casting_shot then
            addon_data.castbar.UpdateCastTimer(elapsed)
        end
        addon_data.castbar.UpdateVisualsOnUpdate()
    end
end

addon_data.castbar.OnSpellcastStart = function(spell_name, duration_ms)
    addon_data.hunter.FeignStatus = false
    if spell_name == L["Multi-Shot"] then
        addon_data.castbar.StartCastingSpell(25294, duration_ms)
    elseif spell_name == L["Aimed Shot"] then
        addon_data.castbar.StartCastingSpell(20904, duration_ms)
    end
end

addon_data.castbar.OnUnitSpellCastSucceeded = function(unit, spell_id)
    if unit == 'player' then
        addon_data.castbar.casting = false
        if spell_id and addon_data.castbar.shot_spell_ids[spell_id] then
			addon_data.castbar.casting_spell_id = 0
            addon_data.castbar.casting_shot = false
			local spell_aimed_enabled = addon_data.castbar.is_spell_aimed_shot(spell_id)
			local spell_multi_enabled = addon_data.castbar.is_spell_multi_shot(spell_id)
			if (spell_aimed_enabled or spell_multi_enabled) then
				addon_data.castbar.frame.spell_bar:SetVertexColor(0, 0.5, 0, 1)
				addon_data.castbar.frame.spell_bar:SetWidth(300)
				addon_data.castbar.frame.spell_bar_text:SetText("0.0")
			end
        end
    end
end

addon_data.castbar.OnUnitSpellCastFailed = function(unit, spell_id)
    local frame = addon_data.castbar.frame
    if unit == 'player' and spell_id and (addon_data.castbar.is_spell_multi_shot(spell_id) or addon_data.castbar.is_spell_aimed_shot(spell_id)) then
        addon_data.castbar.last_failed_time = GetTime()
        addon_data.castbar.casting = false
		addon_data.castbar.pushbackValue = 1
		addon_data.castbar.initial_pushback_time = 0
		addon_data.castbar.hitcount = 0

        local spell_aimed_enabled = addon_data.castbar.is_spell_aimed_shot(spell_id)
		local spell_multi_enabled = addon_data.castbar.is_spell_multi_shot(spell_id)
        if (addon_data.castbar.casting_spell_id > 0) and (spell_aimed_enabled or spell_multi_enabled) then
            addon_data.castbar.casting_shot = false
            addon_data.castbar.casting_spell_id = 0
			addon_data.castbar.frame.spell_bar:SetVertexColor(0.7, 0, 0, 1)
				frame.spell_text_center:SetText(L["Failed"])
			frame.spell_bar:SetWidth(300)
        end
    end
end

addon_data.castbar.OnUnitSpellCastInterrupted = function(unit, spell_id)
	local frame = addon_data.castbar.frame
	if unit == 'player' and spell_id and (addon_data.castbar.is_spell_multi_shot(spell_id) or addon_data.castbar.is_spell_aimed_shot(spell_id)) then
        addon_data.castbar.casting = false
		addon_data.castbar.pushbackValue = 1
		addon_data.castbar.initial_pushback_time = 0
		addon_data.castbar.hitcount = 0

		local spell_aimed_enabled = addon_data.castbar.is_spell_aimed_shot(spell_id)
		local spell_multi_enabled = addon_data.castbar.is_spell_multi_shot(spell_id)
        if (addon_data.castbar.casting_spell_id > 0) and (spell_aimed_enabled or spell_multi_enabled) then
            addon_data.castbar.casting_shot = false
            addon_data.castbar.casting_spell_id = 0
			frame.spell_bar:SetVertexColor(0.7, 0, 0, 1)
				frame.spell_text_center:SetText(L["Interrupted"])
			frame.spell_bar:SetWidth(300)
        end
    end
end

addon_data.castbar.UpdateVisualsOnUpdate = function()
    local frame = addon_data.castbar.frame

    if addon_data.core.in_combat or addon_data.castbar.casting_shot then
        if addon_data.castbar.casting_shot then
            local time_left = math.max(addon_data.utils.SimpleRound(addon_data.castbar.cast_time - addon_data.castbar.cast_timer, 0.1), 0)
            frame.spell_bar_text:SetText(string.format("%.1f", time_left))
            frame:SetAlpha(1)
            frame.spell_bar:SetVertexColor(0.8, 0.64, 0, 1)
            local new_width = 300 * (addon_data.castbar.cast_timer / addon_data.castbar.cast_time)
            new_width = math.min(new_width, 300)
            frame.spell_bar:SetWidth(new_width)
            frame.spell_spark:SetPoint('TOPLEFT', new_width - 8, 0)
            if new_width == 300 then
                frame.spell_spark:Hide()
            else
                frame.spell_spark:Show()
            end
        else
            local new_alpha = frame:GetAlpha() - 0.005
            if new_alpha <= 0 then
                new_alpha = 0
                frame:SetSize(300, 12)
                frame.spell_text_center:SetText("")
                frame.spell_bar_text:SetText("")
            end
            frame:SetAlpha(new_alpha)
            frame.spell_spark:Hide()
        end
    else
        frame.spell_bar:SetVertexColor(0.2, 0.2, 0.2, 1)
        frame:SetSize(300, 12)
        frame.spell_text_center:SetText(L["Spell Bar Unlocked"])
        frame:SetAlpha(1)
    end
end

addon_data.castbar.OnFrameDragStart = function()
    addon_data.castbar.frame:StartMoving()
end

addon_data.castbar.OnFrameDragStop = function()
    local frame = addon_data.castbar.frame
    frame:StopMovingOrSizing()
    local point, _, rel_point, x_offset, y_offset = frame:GetPoint()
    if x_offset < 20 and x_offset > -20 then
        x_offset = 0
    end
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, rel_point, addon_data.utils.SimpleRound(x_offset, 1), addon_data.utils.SimpleRound(y_offset, 1))
end

addon_data.castbar.InitializeVisuals = function()
    local _, class = UnitClass("player")
    local font = STANDARD_TEXT_FONT or "Fonts/FRIZQT__.ttf"
    addon_data.castbar.frame = CreateFrame("Frame", addon_name .. "HunterCastbarFrame", UIParent)
    local frame = addon_data.castbar.frame
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", addon_data.castbar.OnFrameDragStart)
    frame:SetScript("OnDragStop", addon_data.castbar.OnFrameDragStop)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetSize(300, 12)

    frame.backplane = CreateFrame("Frame", addon_name .. "HunterCastbarBackdropFrame", frame)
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

    frame.spell_bar = frame:CreateTexture(nil, "ARTWORK")
    frame.spell_bar:SetPoint("TOPLEFT", 0, 0)
    frame.spell_bar:SetHeight(12)
    frame.spell_bar:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Background')

    frame.spell_bar_text = frame:CreateFontString(nil, "OVERLAY")
    frame.spell_bar_text:SetFont(font, 12)
    frame.spell_bar_text:SetJustifyV("CENTER")
    frame.spell_bar_text:SetJustifyH("CENTER")
    frame.spell_bar_text:SetPoint("TOPRIGHT", -5, 0)
    frame.spell_bar_text:SetTextColor(1.0, 1.0, 1.0, 1.0)

    frame.spell_spark = frame:CreateTexture(nil, "OVERLAY")
    frame.spell_spark:SetTexture('Interface/AddOns/WeaponSwingTimer/Images/Spark')
    frame.spell_spark:SetSize(16, 12)

    frame.spell_text_center = frame:CreateFontString(nil, "OVERLAY")
    frame.spell_text_center:SetFont(font, 12)
    frame.spell_text_center:SetTextColor(1, 1, 1, 1)
    frame.spell_text_center:SetJustifyV("CENTER")
    frame.spell_text_center:SetJustifyH("LEFT")
    frame.spell_text_center:SetPoint("TOP", 2, 0)

    if class == "HUNTER" then
        frame:Show()
        addon_data.castbar.UpdateVisualsOnUpdate()
    else
        frame:Hide()
    end
end
