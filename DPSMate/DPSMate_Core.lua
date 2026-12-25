-- DPSMate_Core.lua
-- Provides the exact namespace, DB counting engine, overheal/dispel/interrupt attribution,
-- and event dispatcher required by the original DPSMate_ParserZHCN.lua (Lua 5.1 / Emberveil).

DPSMate = DPSMate or {}
DPSMate.L = {
    ["AutoAttack"] = "普通攻击",
    ["periodic"]   = "（持续）",
    ["unknown"]    = "未知",
    ["shaman"]     = "萨满祭司",
}

-- Safe identity fallback so DPSMate.BabbleSpell["技能"] never errors without loading 11k lines of Babble
DPSMate.BabbleSpell = setmetatable({}, {
    __index = function(_, k) return k end,
})

DPSMate.Cache = {
    DPSMateEDD              = {},
    DPSMateEDT              = {},
    DPSMateEHealing         = {},
    DPSMateEHealingTaken    = {},
    DPSMateHealingTaken     = {},
    DPSMateOverhealing      = {},
    DPSMateOverhealingTaken = {},
    DPSMateTHealing         = {},
    DPSMateUser             = {},
}

DPSMate.Parser = CreateFrame("Frame", "DPSMateParserFrame")
local P = DPSMate.Parser
P.player          = UnitName("player") or "你"
P.TargetParty     = {}
P.RawEvents       = {}
P.procs           = {}
P.BuffExceptions  = {}
P.OtherExceptions = {}
P.CC              = {}
P.RCD             = {}
P.FailDB          = {}
P.FailDT          = {}
P.Dispels         = {}
P.HotDispels      = {}
P.TotemDispels    = {}

-- Exact data store (current & total segments)
local function newSeg()
    return {
        elapsed = 0,
        start   = nil,
        dmg     = {}, healE   = {}, healT = {}, overheal = {},
        dt      = {}, death   = {}, dispel = {}, int     = {},
        spells  = {
            dmg = {}, healE = {}, healT = {}, overheal = {},
            dt  = {}, dispel = {}, int  = {},
        },
        deathLog = {},
    }
end

DPSMate.Exact = {
    inCombat     = false,
    useTotal     = false,
    modeIdx      = 1,
    scrollOffset = 0,
    dirty        = true,
    roster       = {}, -- name -> englishClassToken
    current      = newSeg(),
    total        = newSeg(),
    -- Attribution queues
    potentialKicks = {}, -- target -> { {who, ab, ts}, ... }
    recentDispels  = {}, -- target -> { {who, ab, ts}, ... }
    dispelTotems   = {}, -- owner -> { ab, ts }
    hotDispels     = {}, -- target -> ab
    lastDeathTs    = {}, -- who -> ts (dedupe rapid duplicate death events)
    debug          = false,
}
local E = DPSMate.Exact

local max, GetTime = math.max, GetTime
local UnitName, UnitClass, UnitHealth, UnitHealthMax = UnitName, UnitClass, UnitHealth, UnitHealthMax

function DPSMate.Exact:NewSeg()
    return newSeg()
end

function DPSMate.Exact:SegTime(seg)
    local t = seg.elapsed
    if self.inCombat and seg.start then
        t = t + (GetTime() - seg.start)
    end
    return max(t, 1)
end

function DPSMate.Exact:UpdateRoster()
    local pn = UnitName("player")
    if pn then
        P.player = pn
        P.TargetParty[pn] = true
        local _, cls = UnitClass("player")
        self.roster[pn] = cls or self.roster[pn] or "DEFAULT"
    end
    local raidN = GetNumRaidMembers()
    if raidN and raidN > 0 then
        for i = 1, raidN do
            local u = "raid" .. i
            local n = UnitName(u)
            if n then
                P.TargetParty[n] = true
                local _, cls = UnitClass(u)
                self.roster[n] = cls or "DEFAULT"
            end
        end
    else
        for i = 1, GetNumPartyMembers() do
            local u = "party" .. i
            local n = UnitName(u)
            if n then
                P.TargetParty[n] = true
                local _, cls = UnitClass(u)
                self.roster[n] = cls or "DEFAULT"
            end
        end
    end
end

function DPSMate.Exact:StartCombat()
    if not self.inCombat then
        self.inCombat = true
        self.current = newSeg()
        local now = GetTime()
        self.current.start = now
        if not self.total.start then self.total.start = now end
        self.scrollOffset = 0
        self.dirty = true
    end
end

function DPSMate.Exact:EndCombat()
    if self.inCombat then
        local now = GetTime()
        if self.current.start then
            self.current.elapsed = self.current.elapsed + (now - self.current.start)
            self.current.start = nil
        end
        if self.total.start then
            self.total.elapsed = self.total.elapsed + (now - self.total.start)
            self.total.start = nil
        end
        self.inCombat = false
        self.dirty = true
    end
end

function DPSMate.Exact:ResetAll()
    self.current = newSeg()
    self.total = newSeg()
    self.inCombat = false
    self.scrollOffset = 0
    self.potentialKicks = {}
    self.recentDispels = {}
    self.dispelTotems = {}
    self.hotDispels = {}
    self.lastDeathTs = {}
    self.dirty = true
end

local function isFriendly(who)
    if not who or who == "" then return false end
    return who == P.player or P.TargetParty[who] == true
end

local function addCount(bucket, who, amount, ability)
    if not who or not amount or amount <= 0 then return end
    for _, seg in ipairs({ E.current, E.total }) do
        local tbl = seg[bucket]
        tbl[who] = (tbl[who] or 0) + amount
        if ability and seg.spells[bucket] then
            local st = seg.spells[bucket][who]
            if not st then st = {}; seg.spells[bucket][who] = st end
            st[ability] = (st[ability] or 0) + amount
        end
    end
    E.dirty = true
end

-- ---------- Parser helper methods required by DPSMate_ParserZHCN.lua ----------
function P:GetUnitByName(target)
    if not target then return nil end
    if target == self.player or target == UnitName("player") then return "player" end
    if UnitName("target") == target then return "target" end
    local raidN = GetNumRaidMembers()
    if raidN and raidN > 0 then
        for i = 1, raidN do
            local u = "raid" .. i
            if UnitName(u) == target then return u end
        end
    else
        for i = 1, GetNumPartyMembers() do
            local u = "party" .. i
            if UnitName(u) == target then return u end
        end
    end
    return nil
end

function P:GetOverhealByName(amount, target)
    if not amount or amount <= 0 then return 0 end
    local unit = self:GetUnitByName(target)
    if not unit then return 0 end
    local missing = (UnitHealthMax(unit) or 0) - (UnitHealth(unit) or 0)
    local oh = amount - missing
    if oh < 0 then return 0 end
    return oh
end

local subGRP, PSGRP
function P:AssociateShaman(name, old, update)
    if not subGRP or not PSGRP or not PSGRP[name] or update then
        local tnum = GetNumPartyMembers()
        subGRP, PSGRP = {}, {}
        if tnum <= 0 then
            tnum = GetNumRaidMembers()
            for i = 1, tnum do
                local _, _, c = GetRaidRosterInfo(i)
                local u = "raid" .. i
                local n = UnitName(u)
                if n then
                    if UnitClass(u) == DPSMate.L["shaman"] then
                        subGRP[c] = n
                    end
                    PSGRP[n] = c
                end
            end
        else
            for i = 1, tnum do
                local u = "party" .. i
                local n = UnitName(u)
                if n then
                    if UnitClass(u) == DPSMate.L["shaman"] then
                        subGRP[1] = n
                    end
                    PSGRP[n] = 1
                end
            end
            if name then PSGRP[name] = 1 end
        end
    end
    if name and PSGRP[name] and subGRP[PSGRP[name]] then
        return subGRP[PSGRP[name]]
    end
    return old
end

-- ---------- DPSMate.DB exact implementation (all 31 methods called by ParserZHCN) ----------
DPSMate.DB = {
    ShieldFlags = {},
    UserUnknown = DPSMate.L["unknown"],
    has_superwpw = false,
}
local DB = DPSMate.DB

-- 1. Damage Done
function DB:DamageDone(user, ability, hit, crit, miss, parry, dodge, resist, amount, glance, block, target)
    if not user or not amount or amount <= 0 then return end
    if isFriendly(user) and not isFriendly(target) then
        if not E.inCombat then E:StartCombat() end
        addCount("dmg", user, amount, ability)
    end
end

-- 2. Damage Taken
function DB:DamageTaken(user, ability, hit, crit, miss, parry, dodge, resist, amount, src, glance, block)
    if not user or not amount or amount <= 0 then return end
    if isFriendly(user) then
        if not E.inCombat then E:StartCombat() end
        addCount("dt", user, amount, ability)
    end
end

-- 3. Healing (mode: 0=EHealing, 1=THealing, 2=Overhealing)
function DB:Healing(mode, tbl, user, ability, hit, crit, amount, target)
    if not user or not amount or amount <= 0 then return end
    if not isFriendly(user) then return end
    if mode == 0 then
        addCount("healE", user, amount, ability)
    elseif mode == 1 then
        addCount("healT", user, amount, ability)
    elseif mode == 2 then
        addCount("overheal", user, amount, ability)
    end
end

-- 4. Deaths (deduped within 1s per player)
function DB:DeathHistory(target, attacker, ability, amount, hit, crit, miss, parry)
    -- Store latest hit for death log context
    if target and attacker and amount and amount > 0 and isFriendly(target) then
        E.current.deathLog[target] = { attacker = attacker, ability = ability or "?", amount = amount }
        E.total.deathLog[target]   = E.current.deathLog[target]
    end
end

function DB:UnregisterDeath(target)
    if not target or not isFriendly(target) then return end
    local now = GetTime()
    if E.lastDeathTs[target] and (now - E.lastDeathTs[target]) < 1.0 then
        return
    end
    E.lastDeathTs[target] = now
    addCount("death", target, 1)
end

-- 5. Interrupts (direct Kick + potential kick window)
function DB:Kick(who, target, causeAbility, targetAbility)
    if not who or not isFriendly(who) then return end
    addCount("int", who, 1, causeAbility or targetAbility or "打断")
end

function DB:RegisterPotentialKick(who, ab, ts)
    if not who or not isFriendly(who) then return end
    local list = E.potentialKicks
    list[#list + 1] = { who = who, ab = ab, ts = ts or GetTime() }
    -- Trim stale entries > 5s
    local now = ts or GetTime()
    for i = #list, 1, -1 do
        if (now - list[i].ts) > 5.0 then table.remove(list, i) end
    end
end

function DB:AssignPotentialKick(who, target, targetAb, ts)
    if not who or not isFriendly(who) then return end
    local now = ts or GetTime()
    local list = E.potentialKicks
    for i = #list, 1, -1 do
        if list[i].who == who and (now - list[i].ts) <= 3.0 then
            local ab = list[i].ab
            table.remove(list, i)
            addCount("int", who, 1, ab)
            return
        end
    end
end

function DB:UnregisterPotentialKick(who, target, ts)
    if not who then return end
    local list = E.potentialKicks
    for i = #list, 1, -1 do
        if list[i].who == who then table.remove(list, i) end
    end
end

-- 6. Dispels (explicit TryDispel + BREAK_AURA association + HoT/Totem dispels)
function DB:TryDispel(ab, target, caster, ts)
    if not caster or not target then return end
    local now = ts or GetTime()
    local q = E.recentDispels[target]
    if not q then q = {}; E.recentDispels[target] = q end
    q[#q + 1] = { who = caster, ab = ab, ts = now }
    for i = #q, 1, -1 do
        if (now - q[i].ts) > 5.0 then table.remove(q, i) end
    end
end

function DB:SeenDebuffDispelled(ab, target, ts)
    if not target then return end
    local now = ts or GetTime()
    local q = E.recentDispels[target]
    if q then
        for i = #q, 1, -1 do
            if (now - q[i].ts) <= 3.0 then
                local rec = table.remove(q, i)
                if isFriendly(rec.who) then
                    addCount("dispel", rec.who, 1, rec.ab or ab)
                end
                return
            end
        end
    end
    local hotOwner = E.hotDispels[target]
    if hotOwner and isFriendly(hotOwner) then
        addCount("dispel", hotOwner, 1, ab)
        return
    end
    for owner, tinfo in pairs(E.dispelTotems) do
        if (now - tinfo.ts) <= 12.0 and isFriendly(owner) then
            addCount("dispel", owner, 1, tinfo.ab or ab)
            return
        end
    end
end

function DB:RegisterHotDispel(target, ab)
    if target then E.hotDispels[target] = ab end
end

function DB:UnregisterHotDispel(target, ab)
    if target then E.hotDispels[target] = nil end
end

function DB:CastDispelTotem(ab, caster, ts)
    if caster then E.dispelTotems[caster] = { ab = ab, ts = ts or GetTime() } end
end

function DB:RemoveDispelTotem(caster)
    if caster then E.dispelTotems[caster] = nil end
end

-- No-op stubs for auxiliary subsystems not shown in the 7-mode UI
local function noop() end
DB.Absorb                   = noop
DB.AddSpellSchool           = noop
DB.BuildActiveCC            = noop
DB.BuildBuffs               = noop
DB.BuildFail                = noop
DB.ConfirmAbsorbApplication = noop
DB.ConfirmAfflicted         = noop
DB.ConfirmBuff              = noop
DB.DestroyBuffs             = noop
DB.EnemyDamage              = noop
DB.FillDebuffType           = noop
DB.HealingTaken             = noop
DB.RegisterNextSwing        = noop
DB.RemoveActiveCC           = noop
DB.SetUnregisterVariables   = noop
DB.UnregisterAbsorb         = noop

-- ---------- Event dispatcher (verbatim mapping from original DPSMate_Parser.lua) ----------
P.CHAT_MSG_COMBAT_HOSTILE_DEATH             = function(a1) P:CombatHostileDeaths(a1) end
P.CHAT_MSG_COMBAT_FRIENDLY_DEATH            = function(a1) P:CombatFriendlyDeath(a1) end
P.CHAT_MSG_SPELL_BREAK_AURA                 = function(a1) P:SpellBreakAura(a1) end
P.CHAT_MSG_SPELL_AURA_GONE_PARTY            = function(a1) P:SpellAuraGoneParty(a1) end
P.CHAT_MSG_SPELL_AURA_GONE_OTHER            = function(a1) P:SpellAuraGoneOther(a1) end
P.CHAT_MSG_SPELL_AURA_GONE_SELF             = function(a1) P:SpellAuraGoneSelf(a1) end
P.CHAT_MSG_SPELL_PERIODIC_PARTY_BUFFS       = function(a1) P:SpellPeriodicFriendlyOrHostilePlayerBuffs(a1); P:SpellPeriodicFriendlyPlayerBuffsAbsorb(a1) end
P.CHAT_MSG_SPELL_PARTY_BUFF                 = function(a1) P:SpellFriendlyOrlHostilePlayerBuff(a1); P:SpellHostileOrPlayerBuffDispels(a1) end
P.CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_BUFFS = function(a1) P:SpellPeriodicFriendlyOrHostilePlayerBuffs(a1); P:SpellPeriodicFriendlyPlayerBuffsAbsorb(a1) end
P.CHAT_MSG_SPELL_HOSTILEPLAYER_BUFF         = function(a1) P:SpellFriendlyOrlHostilePlayerBuff(a1); P:SpellHostileOrPlayerBuffDispels(a1); P:HostilePlayerSpellDamageInterrupts(a1); P:SpellPeriodicFriendlyPlayerBuffsAbsorb(a1) end
P.CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS = function(a1) P:SpellPeriodicFriendlyOrHostilePlayerBuffs(a1); P:SpellPeriodicFriendlyPlayerBuffsAbsorb(a1) end
P.CHAT_MSG_SPELL_FRIENDLYPLAYER_BUFF        = function(a1) P:SpellFriendlyOrlHostilePlayerBuff(a1); P:SpellHostileOrPlayerBuffDispels(a1) end
P.CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS        = function(a1) P:SpellPeriodicSelfBuff(a1); P:SpellPeriodicSelfBuffAbsorb(a1) end
P.CHAT_MSG_SPELL_SELF_BUFF                  = function(a1) P:SpellSelfBuff(a1); P:SpellSelfBuffDispels(a1) end
P.CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE = function(a1) P:SpellPeriodicDamageTaken(a1) end
P.CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE = function(a1) P:CreatureVsCreatureSpellDamage(a1); P:CreatureVsCreatureSpellDamageAbsorb(a1); P:CreatureVsCreatureSpellDamageInterrupts(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_MISSES = function(a1) P:CreatureVsCreatureMisses(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_HITS = function(a1) P:CreatureVsCreatureHits(a1); P:CreatureVsCreatureHitsAbsorb(a1) end
P.CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE   = function(a1) P:CreatureVsCreatureSpellDamage(a1); P:CreatureVsCreatureSpellDamageAbsorb(a1) end
P.CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE      = function(a1) P:SpellPeriodicDamageTaken(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_PARTY_MISSES  = function(a1) P:CreatureVsCreatureMisses(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_PARTY_HITS    = function(a1) P:CreatureVsCreatureHits(a1); P:CreatureVsCreatureHitsAbsorb(a1) end
P.CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE       = function(a1) P:PeriodicSelfDamage(a1) end
P.CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE    = function(a1) P:CreatureVsSelfSpellDamage(a1); P:CreatureVsSelfSpellDamageAbsorb(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_SELF_MISSES   = function(a1) P:CreatureVsSelfMisses(a1) end
P.CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS     = function(a1) P:CreatureVsSelfHits(a1); P:CreatureVsSelfHitsAbsorb(a1) end
P.CHAT_MSG_SPELL_DAMAGESHIELDS_ON_OTHERS    = function(a1) P:SpellDamageShieldsOnOthers(a1) end
P.CHAT_MSG_SPELL_DAMAGESHIELDS_ON_SELF      = function(a1) P:SpellDamageShieldsOnSelf(a1) end
P.CHAT_MSG_COMBAT_HOSTILEPLAYER_MISSES      = function(a1) P:FriendlyPlayerMisses(a1) end
P.CHAT_MSG_COMBAT_FRIENDLYPLAYER_MISSES     = function(a1) P:FriendlyPlayerMisses(a1) end
P.CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS        = function(a1) P:FriendlyOrHostilePlayerHits(a1) end
P.CHAT_MSG_COMBAT_FRIENDLYPLAYER_HITS       = function(a1) P:FriendlyOrHostilePlayerHits(a1) end
P.CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE      = function(a1) P:FriendlyOrHostilePlayerDamage(a1) end
P.CHAT_MSG_SPELL_PARTY_DAMAGE               = function(a1) P:FriendlyOrHostilePlayerDamage(a1) end
P.CHAT_MSG_COMBAT_PARTY_MISSES              = function(a1) P:FriendlyPlayerMisses(a1) end
P.CHAT_MSG_COMBAT_PARTY_HITS                = function(a1) P:FriendlyOrHostilePlayerHits(a1) end
P.CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE   = function(a1) P:PeriodicDamage(a1) end
P.CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE       = function(a1) P:FriendlyOrHostilePlayerDamage(a1) end
P.CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_DAMAGE = function(a1) P:PeriodicDamage(a1) end
P.CHAT_MSG_SPELL_SELF_DAMAGE                = function(a1) P:SpellSelfDamage(a1) end
P.CHAT_MSG_COMBAT_SELF_MISSES               = function(a1) P:SelfMisses(a1) end
P.CHAT_MSG_COMBAT_SELF_HITS                 = function(a1) P:SelfHits(a1) end
P.CHAT_MSG_COMBAT_PET_HITS                  = function(a1) P:PetHits(a1) end
P.CHAT_MSG_COMBAT_PET_MISSES                = function(a1) P:PetMisses(a1) end
P.CHAT_MSG_SPELL_PET_DAMAGE                 = function(a1) P:PetSpellDamage(a1) end
P.CHAT_MSG_SPELL_PET_BUFF                   = function(a1) P:SpellFriendlyOrlHostilePlayerBuff(a1) end

for k, _ in pairs(P) do
    if string.sub(k, 1, 9) == "CHAT_MSG_" then
        P:RegisterEvent(k)
    end
end
P:RegisterEvent("PLAYER_LOGIN")
P:RegisterEvent("PLAYER_REGEN_DISABLED")
P.RegisterEvent(P, "PLAYER_REGEN_ENABLED")
P:RegisterEvent("PARTY_MEMBERS_CHANGED")
P:RegisterEvent("RAID_ROSTER_UPDATE")

P:SetScript("OnEvent", function(self, e, a1)
    local ev, msg = e or event, a1 or arg1
    if ev == "PLAYER_LOGIN" or ev == "PARTY_MEMBERS_CHANGED" or ev == "RAID_ROSTER_UPDATE" then
        E:UpdateRoster()
    elseif ev == "PLAYER_REGEN_DISABLED" then
        E:StartCombat()
    elseif ev == "PLAYER_REGEN_ENABLED" then
        E:EndCombat()
    else
        local fn = P[ev]
        if fn and msg then
            if E.debug then
                DEFAULT_CHAT_FRAME:AddMessage("|cffaaaaaa[DPSMate]|r " .. ev .. ": " .. msg)
            end
            fn(msg)
        end
    end
end)

-- Extracted zhCN dispel lookup tables
DPSMate.Parser.Dispels = {
["解除诅咒"] = true,
["清洁术"] = true,
["解除次级诅咒"] = true,
["驱散魔法"] = true,
["驱毒术"] = true,
["驱除疾病"] = true,
["吞噬魔法"] = true,
["治愈疾病"] = true,
["疗毒"] = true,
["消毒术"] = true,
["净化术"] = true,
["纯净术"] = true,
--药剂
["抗毒药剂"] = true,
["强力抗毒药剂"] = true,
["特效抗毒药剂"] = true,
["净化"] = true,
["恢复"] = true,
["圣泉祝福"] = true,
["清毒图腾"] = true,
["祛病图腾"] = true,
}

DPSMate.Parser.HotDispels = {
["驱毒术"] = true,
["驱除疾病"] = true,
}

DPSMate.Parser.TotemDispels = {
["清毒图腾"] = true,
["祛病图腾"] = true,
}

DPSMate.Parser.DeCurse = {
["解除诅咒"] = true,
["解除次级诅咒"] = true,
["恢复"] = true,
["净化"] = true,
["圣泉祝福"] = true,
}

DPSMate.Parser.DeMagic = {
["清洁术"] = true,
["驱散魔法"] = true,
["吞噬魔法"] = true,
["净化术"] = true,
["净化"] = true,
["恢复"] = true,
["圣泉祝福"] = true,
}

DPSMate.Parser.DeDisease = {
["清洁术"] = true,
["纯净术"] = true,
["驱除疾病"] = true,
["治愈疾病"] = true,
["净化"] = true,
["恢复"] = true,
["圣泉祝福"] = true,
["祛病图腾"] = true,
}

DPSMate.Parser.DePoison = {
["清洁术"] = true,
["纯净术"] = true,
["驱毒术"] = true,
["疗毒"] = true,
["消毒术"] = true,
["抗毒药剂"] = true,
["强力抗毒药剂"] = true,
["特效抗毒药剂"] = true,
["净化"] = true,
["恢复"] = true,
["圣泉祝福"] = true,
["清毒图腾"] = true,
}
