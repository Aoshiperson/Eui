local IronbobsClassGuildTooltip = CreateFrame("Frame", "IronbobsClassGuildTooltipFrame")

local CLASS_COLORS = {
    ["DRUID"]   = "ff7d0a",
    ["HUNTER"]  = "abd473",
    ["MAGE"]    = "69ccf0",
    ["PALADIN"] = "f58cba",
    ["PRIEST"]  = "ffffff",
    ["ROGUE"]   = "fff569",
    ["SHAMAN"]  = "0070de",
    ["WARLOCK"] = "9482c9",
    ["WARRIOR"] = "c79c6e"
}

local function ColorizeAndEnhance()
    local unit = nil

    if UnitExists("mouseover") then
        unit = "mouseover"
    elseif UnitExists("target") then
        unit = "target"
    end

    if not unit or not UnitIsPlayer(unit) then return end

    -- 1. Class Line Addition
    local localizedClass, englishClass = UnitClass(unit)
    if localizedClass and englishClass then
        local hexColor = CLASS_COLORS[englishClass] or "ffffff"

        -- Check if Class line was already added to prevent duplicates
        local hasClassLine = false
        for i = 1, GameTooltip:NumLines() do
            local lineText = _G["GameTooltipTextLeft" .. i]:GetText()
            if lineText and string.find(lineText, "Class:") then
                hasClassLine = true
                break
            end
        end

        if not hasClassLine then
            GameTooltip:AddLine("Class: |cff" .. hexColor .. localizedClass .. "|r")
        end
    end

    -- 2. Guild & Rank Info
    local guildName, guildRankName = GetGuildInfo(unit)
    if guildName then
        local guildText = "<" .. guildName .. ">"
        if guildRankName then
            guildText = guildText .. " (" .. guildRankName .. ")"
        end

        local hasGuildLine = false
        for i = 1, GameTooltip:NumLines() do
            local lineText = _G["GameTooltipTextLeft" .. i]:GetText()
            if lineText and string.find(lineText, "<") then
                hasGuildLine = true
                break
            end
        end

        if not hasGuildLine then
            GameTooltip:AddLine("Guild: " .. guildText, 0.3, 1.0, 0.3)
        end
    end

    GameTooltip:Show()
end

----------------------------------------------------
-- Vanilla 1.12 Hooking Engine
----------------------------------------------------
local orig_OnTooltipSetUnit = GameTooltip:GetScript("OnTooltipSetUnit")

GameTooltip:SetScript("OnTooltipSetUnit", function(self, arg1)
    if orig_OnTooltipSetUnit then
        orig_OnTooltipSetUnit(self, arg1)
    end
    ColorizeAndEnhance()
end)

-- Backup OnUpdate for 3D world mouseovers
IronbobsClassGuildTooltip:SetScript("OnUpdate", function()
    if GameTooltip:IsShown() and UnitExists("mouseover") and UnitIsPlayer("mouseover") then
        local hasClassLine = false
        for i = 1, GameTooltip:NumLines() do
            local lineText = _G["GameTooltipTextLeft" .. i]:GetText()
            if lineText and string.find(lineText, "Class:") then
                hasClassLine = true
                break
            end
        end
        if not hasClassLine then
            ColorizeAndEnhance()
        end
    end
end)
