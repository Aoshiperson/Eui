-- Nameplates 全局配置（所有常用参数集中在此，改完 /reload 生效）
Nameplates = {
    version = '3.0-emberveil',
}

local addon = Nameplates

addon.SOLID_TEXTURE = 'Interface\\Buttons\\WHITE8x8'

--安卓端在文件底部设置覆盖
addon.cfg = {
    -- 尺寸与位置
    width           = 70,       -- 普通单位血条宽度
    height          = 10,        -- 普通单位血条高度
    smallWidth      = 45,        -- 杂鱼/极小单位宽度
    smallHeight     = 7,         -- 杂鱼/极小单位高度
    anchor          = 'CENTER',  -- 锚点: 'CENTER' / 'TOP' / 'BOTTOM'
    yOffset         = -25,       -- 整体纵向偏移（负数往下压）

    -- 血条材质与外观
    barTexture      = addon.SOLID_TEXTURE, -- 可换成 'Interface\\AddOns\\Nameplates\\media\\xxx'
    bgColor         = { 0.05, 0.05, 0.05, 0.85 },
    borderSize      = 1,
    borderColor     = { 0, 0, 0, 1 },

    -- 目标 / 悬停高亮与淡出
    targetGlow       = true,
    targetGlowColor  = { 0.3, 0.7, 1.0, 0.95 }, -- 选中目标边框色
    hoverBorderColor = { 1.0, 1.0, 1.0, 0.95 }, -- 鼠标指向边框色
    targetNamePrefix = '» ',                    -- 选中目标名字前缀（留空 '' 关闭）
    targetNameSuffix = ' «',                    -- 选中目标名字后缀
    fadeOthers       = false,                   -- 有目标时是否淡出其他姓名板
    fadedAlpha       = 0.5,

    -- 字体（独立 SetFont，改路径/大小/描边只需改这里）
    hpFont          = STANDARD_TEXT_FONT,
    hpFontSize      = 8,
    hpFontFlags     = 'OUTLINE', -- '', 'OUTLINE', 'THICKOUTLINE', 'MONOCHROME'

    nameFont        = STANDARD_TEXT_FONT,
    nameFontSize    = 8,
    nameFontFlags   = 'OUTLINE',
    nameYOffset     = 1,         -- 名字相对血条顶边的距离

    levelFont       = STANDARD_TEXT_FONT,
    levelFontSize   = 8,
    levelFontFlags  = 'OUTLINE',

    -- 怪物目标（Target of Target，仅当前目标与鼠标指向实时显示）
    showTargetOfTarget = true,
    totFont            = STANDARD_TEXT_FONT,
    totFontSize        = 10,
    totFontFlags       = 'OUTLINE',
    totPrefix          = '[',    -- 前缀（留空 '' 关闭）
    totSuffix          = ']',    -- 后缀（留空 '' 关闭）

    -- 显示开关
    showEnemyPlates    = true,   -- 敌方姓名板开关（登录/重载时自动应用）
    showFriendlyPlates = false,   -- 友方姓名板开关（登录/重载时自动应用）
    showLevel          = true,   -- 原生等级已通过 SetParent(hiddenFrame) 隐藏，可安全启用
    showPercent     = false,     -- 是否在血量左侧额外显示百分比
    showRaidIcon    = true,
    raidIconSize    = 26,
    raidIconSide    = 'RIGHT',   -- 'LEFT' / 'RIGHT' / 'TOP' / 'BOTTOM'

    -- 点击控制
    clickThrough    = 2,         -- 0: 穿透禁用点击, 1: 可点击, 2: 可点击 + PC 右键转视角

    -- 反应色（未查到职业色时使用）
    reactionColors  = {
        hostile     = { 0.78, 0.20, 0.14 },
        neutral     = { 1.00, 0.80, 0.00 },
        friendly    = { 0.20, 0.65, 0.15 },
        player      = { 0.20, 0.50, 0.90 },
        tapped      = { 0.50, 0.50, 0.50 },
    },

    -- 连击点（盗贼 / 德鲁伊）
    comboEnabled    = true,

    -- 光环 / 图腾（仅 target 与 mouseover 实时读取）
    aurasEnabled    = true,
    auraWidth       = 10,
    auraHeight      = 10,
    auraSmallWidth  = 9,
    auraSmallHeight = 9,
    totemSize       = 24,
    auraYOffset     = 14,
    auraThreshold   = 60,        -- -1 为始终显示倒计时
    auraDecimal     = true,      -- 最后 1 秒显示小数
}

-- 内置 WoW 1.12.1 九职业 RGB（优先读取 RAID_CLASS_COLORS，缺失时兜底）
addon.CLASS_COLORS = {
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
    HUNTER  = { r = 0.67, g = 0.83, b = 0.45 },
    ROGUE   = { r = 1.00, g = 0.96, b = 0.41 },
    PRIEST  = { r = 1.00, g = 1.00, b = 1.00 },
    SHAMAN  = { r = 0.00, g = 0.44, b = 0.87 },
    MAGE    = { r = 0.41, g = 0.80, b = 0.94 },
    WARLOCK = { r = 0.58, g = 0.51, b = 0.79 },
    DRUID   = { r = 1.00, g = 0.49, b = 0.04 },
}

-- 客户端识别与安卓端覆盖项（未列出的自动沿用上方默认值）
addon.isAndroid = IsAndroidClient and (IsAndroidClient() == 1) or false

if addon.isAndroid then
    local overrides = {
        width         = 70,
        height        = 12,
        nameFontSize  = 12,
        hpFontSize    = 12,
        levelFontSize = 9,
        totFontSize   = 12,
        clickThrough  = 1,
    }
    for k, v in pairs(overrides) do
        addon.cfg[k] = v
    end
end
