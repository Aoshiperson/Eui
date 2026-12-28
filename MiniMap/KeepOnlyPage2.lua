-- =========================================================================
-- 基础配置（以后想改位置或大小，只需要改这里）
-- =========================================================================
local VOICE_ANCHOR = "TOP"    -- 锚点：TOP 顶部居中 / TOPLEFT 左上 / TOPRIGHT 右上
local VOICE_X      = 0        -- 水平偏移：正数向右，负数向左
local VOICE_Y      = -20      -- 垂直偏移：负数向下
local VOICE_SCALE  = 0.8      -- 语音图标缩放比例：1.0 为原大小，0.8 为缩小到 80%


-- =========================================================================
-- 内部状态（防止过图多次触发事件时重复 Hook）
-- =========================================================================
local networkHooked     = false
local voiceHooked       = false
local voiceLocking      = false
local origVoiceSetPoint = nil


-- =========================================================================
-- 1. 动作条翻页：只保留第 2 页按钮，隐藏翻页容器
-- =========================================================================
local function SetupActionPage()
    if ActionBarPageButton2 then
        ActionBarPageButton2:SetParent(UIParent)
        ActionBarPageButton2:Show()

        -- 如果按钮位置跑偏，取消下面两行注释并自行调整坐标：
        -- ActionBarPageButton2:ClearAllPoints()
        -- ActionBarPageButton2:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    if ActionBarHoldFrame then
        ActionBarHoldFrame:Hide()
    end
end


-- =========================================================================
-- 2. 网络图标：失效（连同子按钮禁点）+ 隐藏 + 拦截后续重新显示
-- =========================================================================
local function HideNetworkIcon()
    local icon = MainMenuBarPerformanceBarFrame
    if icon then
        icon:EnableMouse(false)
        icon:SetAlpha(0)
        icon:Hide()

        if not networkHooked then
            networkHooked = true
            icon.Show = function() end
        end
    end

    local btn = MainMenuBarPerformanceBarFrameButton
    if btn then
        btn:EnableMouse(false)
        btn:Hide()
    end
end


-- =========================================================================
-- 3. 语音图标：移到顶部并缩放，锁定位置防止被 HUD 布局拉回摇杆旁
-- =========================================================================
local function PlaceVoiceIcon(icon)
    voiceLocking = true
    icon:SetScale(VOICE_SCALE)
    icon:ClearAllPoints()
    origVoiceSetPoint(icon, VOICE_ANCHOR, UIParent, VOICE_ANCHOR, VOICE_X, VOICE_Y)
    voiceLocking = false
end

local function MoveVoiceIcon()
    local icon = VoiceTransmitFrame
    if not icon then return end

    if not voiceHooked then
        voiceHooked = true
        origVoiceSetPoint = icon.SetPoint

        icon.SetPoint = function(self, ...)
            if voiceLocking then
                return origVoiceSetPoint(self, ...)
            end
            PlaceVoiceIcon(self)
        end
    end

    PlaceVoiceIcon(icon)
end


-- =========================================================================
-- 事件入口：进入世界后执行（仅安卓客户端生效）
-- =========================================================================
local function ApplyMobileUI()
    if IsAndroidClient and not IsAndroidClient() then return end

    SetupActionPage()
    HideNetworkIcon()
    MoveVoiceIcon()
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", ApplyMobileUI)
