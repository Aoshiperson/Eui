-- 1. 法术ID映射表（若 UNIT_SPELLCAST_SENT 第4参数为 spellID 时命中）
local spellEmoteMap = {
    [100]    = "charge",    -- 冲锋
    [136080] = "whistle",   -- 嘲讽
    [1161]   = "taunt",     -- 群嘲（挑战怒吼）
    [10901]  = "openfire",  -- 真言术：盾
    [14751]  = "taunt",     -- 心灵专注
    [19243]  = "helpme",    -- 绝望祷言
    [10942]  = "flee",      -- 渐隐术
    [10230]  = "train",     -- 冰霜新星
    [20770]  = "train",     -- 冰霜新星（另一级）
}

-- 2. 法术名称映射表（若 UNIT_SPELLCAST_SENT 第2参数为法术名时命中，兼容中英文）
local spellNameEmoteMap = {
    ["冲锋"]       = "charge",   ["Charge"]             = "charge",
    ["嘲讽"]       = "whistle",  ["Taunt"]              = "whistle",
    ["挑战怒吼"]   = "taunt",    ["Challenging Shout"]  = "taunt",
    ["真言术：盾"] = "openfire", ["Power Word: Shield"] = "openfire",
    ["心灵专注"]   = "taunt",    ["Inner Focus"]        = "taunt",
    ["绝望祷言"]   = "helpme",   ["Desperate Prayer"]   = "helpme",
    ["渐隐术"]     = "flee",     ["Fade"]               = "flee",
    ["冰霜新星"]   = "train",    ["Frost Nova"]         = "train",
}

local lastEmoteTime = 0

local function TriggerEmote(emote)
    if not emote then return end
    local now = GetTime()
    if now - lastEmoteTime < 0.5 then return end -- 0.5秒防连按刷屏
    lastEmoteTime = now

    if UnitExists("target") then
        DoEmote(emote, "target")
    else
        DoEmote(emote)
    end
end

local function OnEvent(self, ev, ...)
    local unit, a2, a3, a4 = ...
    -- 兼容 1.12 风格全局参数
    if not unit then
        unit, a2, a3, a4 = arg1, arg2, arg3, arg4
    end

    if unit ~= "player" then return end

    local emote = nil
    -- 情况A：新版参数 (unit, target, castGUID, spellID)
    if type(a4) == "number" then
        emote = spellEmoteMap[a4]
    end
    -- 情况B：旧版参数 (unit, spellName, rank, target)
    if not emote and type(a2) == "string" then
        local cleanName = a2:gsub("%s*%(.*%)", "")
        emote = spellNameEmoteMap[cleanName]
    -- 情况C：部分魔改端直接把 spellID 放在第2参数
    elseif not emote and type(a2) == "number" then
        emote = spellEmoteMap[a2]
    end

    if emote then
        TriggerEmote(emote)
    end
end

local addon = CreateFrame("Frame")
addon:RegisterEvent("UNIT_SPELLCAST_SENT")
addon:SetScript("OnEvent", OnEvent)
