
-- NetStats.lua
-- =========================================================================
-- 基础配置（PC 与安卓分别调整；改字体、字号、坐标、刷新间隔只改这里）
-- =========================================================================
local PC_CONFIG = {
    anchor    = "TOPLEFT",
    x         = 100,
    y         = -8,
    font      = "Interface\\Addons\\Fonts\\ledfont.ttf", -- 自定义字体路径（可按需替换为 Fonts\\FRIZQT__.TTF 等）
    fontSize  = 10,
    flags     = "OUTLINE",            -- 描边选项："" / "OUTLINE" / "THICKOUTLINE"
    width     = 180,
    interval  = 1.0,
}

local ANDROID_CONFIG = {
    anchor    = "TOPLEFT",
    x         = 150,
    y         = -8,
    font      = "Fonts\\FRIZQT__.TTF", -- 安卓端自定义字体路径
    fontSize  = 18,
    flags     = "OUTLINE",
    width     = 220,
    interval  = 1.0,
}

-- =========================================================================
-- 内部状态
-- =========================================================================
local statsFrame = nil

-- =========================================================================
-- 颜色分级
-- =========================================================================
local function GetLatencyColor(ms)
    if ms < 80 then
        return "00ff00"   -- 绿
    elseif ms < 150 then
        return "ffff00"   -- 黄
    else
        return "ff3333"   -- 红
    end
end

local function GetFpsColor(fps)
    if fps >= 50 then
        return "00ff00"   -- 绿
    elseif fps >= 30 then
        return "ffff00"   -- 黄
    else
        return "ff3333"   -- 红
    end
end

-- =========================================================================
-- 创建并定时刷新延迟（ms）+ 帧率（FPS）
-- =========================================================================
local function CreateNetStatsDisplay()
    if statsFrame then return end

    local isAndroid = IsAndroidClient and IsAndroidClient()
    local cfg = isAndroid and ANDROID_CONFIG or PC_CONFIG

    statsFrame = CreateFrame("Frame", "MyMobileNetStatsFrame", UIParent)
    statsFrame:SetWidth(cfg.width)
    statsFrame:SetHeight(24)
    statsFrame:SetPoint(cfg.anchor, UIParent, cfg.anchor, cfg.x, cfg.y)
    statsFrame:EnableMouse(false)

    local text = statsFrame:CreateFontString(nil, "OVERLAY")
    local fontPath = cfg.font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if not text:SetFont(fontPath, cfg.fontSize, cfg.flags) then
        text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", cfg.fontSize, cfg.flags)
    end
    text:SetPoint("TOPLEFT", statsFrame, "TOPLEFT", 0, 0)

    local function UpdateText()
        local _, _, latency = GetNetStats()
        latency = latency or 0
        local fps = math.floor((GetFramerate() or 0) + 0.5)

        text:SetText(string.format(
            "|cff%s%dms|r  |cff%s%d FPS|r",
            GetLatencyColor(latency), latency,
            GetFpsColor(fps), fps
        ))
    end

    local elapsedTotal = 0
    statsFrame:SetScript("OnUpdate", function(self, elapsed)
        elapsedTotal = elapsedTotal + (elapsed or arg1 or 0)
        if elapsedTotal >= cfg.interval then
            elapsedTotal = 0
            UpdateText()
        end
    end)

    UpdateText()
end

-- =========================================================================
-- 事件入口：进入世界后创建
-- =========================================================================
local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", CreateNetStatsDisplay)
