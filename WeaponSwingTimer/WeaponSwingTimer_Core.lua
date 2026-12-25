local addon_name, addon_data = ...
if not addon_name then addon_name = "WeaponSwingTimer" end
if not addon_data then
	_G.WeaponSwingTimerData = _G.WeaponSwingTimerData or {}
	addon_data = _G.WeaponSwingTimerData
end
local L = addon_data.localization_table

addon_data.core = {}

addon_data.core.core_frame = CreateFrame("Frame", addon_name .. "CoreFrame", UIParent)
addon_data.core.core_frame:RegisterEvent("ADDON_LOADED")

addon_data.core.all_timers = {
    addon_data.player, addon_data.target
}

local version = "7.1.1-1.12"

local load_message = L["Thank you for installing WeaponSwingTimer Version"] .. " " .. version

addon_data.core.in_combat = false

-- 1.12.1: localized spell names that reset the melee swing timer
local swing_reset_spell_names = {}
swing_reset_spell_names['DRUID'] = {
    L["Maul"]
}
swing_reset_spell_names['HUNTER'] = {
    L["Raptor Strike"]
}
swing_reset_spell_names['WARRIOR'] = {
    L["Cleave"],
    L["Heroic Strike"],
    L["Slam"]
}

local function InitializeAllVisuals()
    addon_data.player.InitializeVisuals()
    addon_data.target.InitializeVisuals()
    addon_data.hunter.InitializeVisuals()
	addon_data.castbar.InitializeVisuals()
end

local function CoreFrame_OnUpdate(self, elapsed)
    local dt = elapsed or arg1 or 0
    addon_data.player.OnUpdate(dt)
    addon_data.target.OnUpdate(dt)
    addon_data.hunter.OnUpdate(dt)
	addon_data.castbar.OnUpdate(dt)
end

addon_data.core.MissHandler = function(unit, miss_type, is_offhand)
    if miss_type == "PARRY" then
        if unit == "player" then
            local min_swing_time = addon_data.target.main_weapon_speed * 0.2
            if addon_data.target.main_swing_timer > min_swing_time then
                addon_data.target.main_swing_timer = min_swing_time
            end
            if not is_offhand then
                if (addon_data.player.extra_attacks_flag == false) then
                    addon_data.player.ResetMainSwingTimer()
                end
                addon_data.player.extra_attacks_flag = false
            else
                addon_data.player.ResetOffSwingTimer()
            end
        elseif unit == "target" then
            local min_swing_time = addon_data.player.main_weapon_speed * 0.2
            if addon_data.player.main_swing_timer > min_swing_time then
                addon_data.player.main_swing_timer = min_swing_time
            end
            if not is_offhand then
                addon_data.target.ResetMainSwingTimer()
            else
                addon_data.target.ResetOffSwingTimer()
            end
        else
            addon_data.utils.PrintMsg(L["Unexpected Unit Type in MissHandler()."])
        end
    else
        if unit == "player" then
            if not is_offhand then
                if (addon_data.player.extra_attacks_flag == false) then
                    addon_data.player.ResetMainSwingTimer()
                end
                addon_data.player.extra_attacks_flag = false
            else
                addon_data.player.ResetOffSwingTimer()
            end
        elseif unit == "target" then
            if not is_offhand then
                addon_data.target.ResetMainSwingTimer()
            else
                addon_data.target.ResetOffSwingTimer()
            end
        else
            addon_data.utils.PrintMsg(L["Unexpected Unit Type in MissHandler()."])
        end
    end
end

addon_data.core.HandleSelfSpellDamage = function(msg)
    if not msg then return end
    local _, player_class = UnitClass('player')
    local spells = swing_reset_spell_names[player_class]
    if spells then
        for _, spell_name in ipairs(spells) do
            if spell_name and string.find(msg, spell_name, 1, true) then
                addon_data.player.ResetMainSwingTimer()
                return
            end
        end
    end
    -- 1.12.1: Auto Shot and Wand Shoot completion via combat log
    if string.find(msg, L["Auto Shot"], 1, true) then
        addon_data.hunter.OnUnitSpellCastSucceeded("player", 75)
    elseif string.find(msg, L["Shoot"], 1, true) then
        addon_data.hunter.OnUnitSpellCastSucceeded("player", 5019)
    end
end

local function OnAddonLoaded()
    addon_data.core.core_frame:SetScript("OnUpdate", CoreFrame_OnUpdate)
    addon_data.core.core_frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    addon_data.core.core_frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    addon_data.core.core_frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    addon_data.core.core_frame:RegisterEvent("UNIT_INVENTORY_CHANGED")
    addon_data.core.core_frame:RegisterEvent("START_AUTOREPEAT_SPELL")
    addon_data.core.core_frame:RegisterEvent("STOP_AUTOREPEAT_SPELL")

    -- 1.12.1 spellcast events
    addon_data.core.core_frame:RegisterEvent("SPELLCAST_START")
    addon_data.core.core_frame:RegisterEvent("SPELLCAST_STOP")
    addon_data.core.core_frame:RegisterEvent("SPELLCAST_FAILED")
    addon_data.core.core_frame:RegisterEvent("SPELLCAST_INTERRUPTED")

    -- 1.12.1 combat log events
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_SELF_MISSES")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_MISSES")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_HOSTILEPLAYER_MISSES")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_HITS")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_MISSES")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLYPLAYER_HITS")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLYPLAYER_MISSES")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE")
    addon_data.core.core_frame:RegisterEvent("CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE")

    InitializeAllVisuals()
    addon_data.player.ZeroizeSwingTimers()
    addon_data.target.ZeroizeSwingTimers()

    addon_data.utils.PrintMsg(load_message)
end

local function CoreFrame_OnEvent(self, event, ...)
    local ev = event or _G.event
    local a1, a2, a3 = ...
    if a1 == nil then
        a1, a2, a3 = arg1, arg2, arg3
    end

    if ev == "ADDON_LOADED" then
        if a1 == "WeaponSwingTimer" then
            OnAddonLoaded()
        end
    elseif ev == "PLAYER_REGEN_ENABLED" then
        addon_data.core.in_combat = false
    elseif ev == "PLAYER_REGEN_DISABLED" then
        addon_data.core.in_combat = true
    elseif ev == "PLAYER_TARGET_CHANGED" then
        addon_data.target.OnPlayerTargetChanged()
    elseif ev == "UNIT_INVENTORY_CHANGED" then
        addon_data.player.OnInventoryChange()
        addon_data.target.OnInventoryChange()
		addon_data.hunter.OnInventoryChange()
    elseif ev == "START_AUTOREPEAT_SPELL" then
        addon_data.hunter.OnStartAutorepeatSpell()
    elseif ev == "STOP_AUTOREPEAT_SPELL" then
        addon_data.hunter.OnStopAutorepeatSpell()
    elseif ev == "SPELLCAST_START" then
        addon_data.hunter.OnSpellcastStart(a1, a2)
        addon_data.castbar.OnSpellcastStart(a1, a2)
    elseif ev == "SPELLCAST_STOP" then
        local spell_id = addon_data.castbar.casting_spell_id
        addon_data.hunter.OnUnitSpellCastSucceeded("player", spell_id)
        addon_data.castbar.OnUnitSpellCastSucceeded("player", spell_id)
    elseif ev == "SPELLCAST_FAILED" then
        local spell_id = addon_data.castbar.casting_spell_id
        addon_data.castbar.OnUnitSpellCastFailed("player", spell_id)
    elseif ev == "SPELLCAST_INTERRUPTED" then
        local spell_id = addon_data.castbar.casting_spell_id
        addon_data.hunter.OnUnitSpellCastInterrupted("player", spell_id)
        addon_data.castbar.OnUnitSpellCastInterrupted("player", spell_id)
    elseif ev == "CHAT_MSG_COMBAT_SELF_HITS" then
        addon_data.player.OnSelfHit()
    elseif ev == "CHAT_MSG_COMBAT_SELF_MISSES" then
        addon_data.player.OnSelfMiss(a1)
    elseif ev == "CHAT_MSG_SPELL_SELF_DAMAGE" then
        addon_data.core.HandleSelfSpellDamage(a1)
    elseif ev == "CHAT_MSG_SPELL_SELF_BUFF" then
        if a1 and (string.find(a1, "extra attack", 1, true) or string.find(a1, "额外攻击", 1, true)) then
            addon_data.player.OnExtraAttack()
        end
    elseif ev == "CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS" or ev == "CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS" then
        addon_data.target.OnTargetHit(a1)
        addon_data.castbar.CastPushback()
    elseif ev == "CHAT_MSG_COMBAT_CREATURE_VS_SELF_MISSES" or ev == "CHAT_MSG_COMBAT_HOSTILEPLAYER_MISSES" then
        addon_data.target.OnTargetMiss(a1)
    elseif ev == "CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_HITS" or ev == "CHAT_MSG_COMBAT_FRIENDLYPLAYER_HITS" then
        addon_data.target.OnTargetHit(a1)
    elseif ev == "CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_MISSES" or ev == "CHAT_MSG_COMBAT_FRIENDLYPLAYER_MISSES" then
        addon_data.target.OnTargetMiss(a1)
    elseif ev == "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE" or ev == "CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE" then
        addon_data.castbar.CastPushback()
    end
end

addon_data.core.core_frame:SetScript("OnEvent", CoreFrame_OnEvent)
