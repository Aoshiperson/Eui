-- ============================================================================
-- Config.lua :: LiteHeal 独立配置文件
-- 说明：须在 LiteHeal.toc 中置于 LiteHeal.lua 之前加载
-- ============================================================================

local IS_MOBILE_CLIENT  = IsAndroidClient()
local DEFAULT_FONT_PATH = "Fonts\\FRIZQT__.TTF"
local NAME_FONT_PATH    = "Interface\\AddOns\\Fonts\\FZLTLC.TTF"
local NUMBER_FONT_PATH  = "Interface\\AddOns\\Fonts\\ledfont.ttf"

-- ============================================================================
-- 1. PC 端配置
-- ============================================================================
local PC_CONFIG = {
  -- [整体与行为]
  UI_SCALE                     = 0.8,   -- 整体缩放比例
  AUTO_HIDE_MOBILE_RAID_FRAMES = false, -- 进团时自动关闭客户端自带团队框（仅安卓生效）

  -- [框体尺寸]
  CELL_WIDTH                   = 70,    -- 单元格宽度
  HEALTH_BAR_HEIGHT            = 38,    -- 生命条高度
  RAID_POWER_BAR_HEIGHT        = 4,     -- 团队模式能量条高度
  PARTY_POWER_BAR_HEIGHT       = 5,     -- 小队模式能量条高度
  GROUP_TITLE_HEIGHT           = 14,    -- 团队小队标题栏高度
  CELL_BORDER_PADDING          = 0,     -- 单元格内边框总留白（0 为无缝贴合，2 为四周各 1px）
  PARTY_PET_GAP_X              = 0,     -- 小队模式宠物框与主人框的横向间距
  PET_HEIGHT_SCALE             = 0.5,   -- 宠物框相对玩家框的高度比例

  -- [位置与拖拽条]
  DEFAULT_FRAME_X              = 500,   -- 默认横坐标
  DEFAULT_FRAME_Y              = -350,  -- 默认纵坐标
  DRAG_HANDLE_WIDTH            = 160,   -- 解锁拖拽条宽度
  DRAG_HANDLE_HEIGHT           = 24,    -- 解锁拖拽条高度

  -- [文字与图标]
  NAME_INSET_X                 = 1,     -- 名字左侧缩进
  NAME_INSET_Y                 = -3,    -- 名字顶部缩进
  AURA_ICON_SIZE               = 11,    -- Buff / Debuff / HoT / 防恐 图标大小
  DISPEL_ICON_SIZE             = 14,    -- 右上角驱散角标大小
  RAID_MARKER_ICON_SIZE        = 10,    -- 团队目标标记大小
  RAID_MARKER_ALPHA            = 0.65,  -- 团队目标标记透明度（0~1）

  -- [数量上限与刷新频率]
  MAX_DISPLAYED_DEBUFFS        = 5,     -- 左下角最多显示 Debuff 数
  MAX_DISPLAYED_BUFFS          = 6,     -- 右下角最多显示 HoT/Buff 数
  MAX_DISPEL_ICONS             = 3,     -- 右上角最多显示驱散角标数
  MAX_SCAN_BUFFS               = 32,    -- 每次扫描 Buff 上限
  MAX_SCAN_DEBUFFS             = 16,    -- 每次扫描 Debuff 上限
  OUT_OF_RANGE_ALPHA           = 0.45,  -- 超出治疗距离时的透明度
  CAST_TARGET_WINDOW_SEC       = 0.5,   -- 施法目标缓存窗口（秒）
  HOT_TIMER_INTERVAL_SEC       = 0.2,   -- HoT 倒计时刷新间隔（秒）
  ROSTER_POLL_INTERVAL_SEC     = 0.5,   -- 轮询刷新间隔（秒）
  ROSTER_POLL_BATCH_SIZE       = 4,     -- 每次轮询刷新的单元格数
  FALLBACK_FRAME_DT            = 0.016, -- 帧间隔异常时的兜底值

  -- [字体] path = 字体路径, size = 字号, flags = "" / "OUTLINE" / "THICKOUTLINE"
  FONT_CONFIG = {
    unitName   = { path = NAME_FONT_PATH,    size = 10, flags = "" }, -- 单位名字
    unitStatus = { path = NUMBER_FONT_PATH,  size = 16, flags = "" }, -- 状态文字（离线/死亡/缺血量）
    groupTitle = { path = DEFAULT_FONT_PATH, size = 10, flags = "" }, -- 团队小队标题（小队 1~8）
    auraTimer  = { path = NUMBER_FONT_PATH,  size = 8,  flags = "" }, -- Buff / Debuff / HoT 倒计时
    auraCount  = { path = NUMBER_FONT_PATH,  size = 8,  flags = "" }, -- 光环层数数字
    dragHandle = { path = DEFAULT_FONT_PATH, size = 11, flags = "" }, -- 解锁拖拽条文字
  },

  -- [颜色] { 红, 绿, 蓝, 透明度 }（取值范围 0~1）
  COLOR_GRAY                   = { 0.5, 0.5, 0.5 },                     -- 离线 / 死亡
  COLOR_GREEN                  = { 0, 1, 0 },                           -- 宠物 / 未知职业血条
  COLOR_MY_HEAL_PREDICT        = { 11 / 255, 136 / 255, 105 / 255, 1 }, -- 自己有效治疗预估
  COLOR_OTHER_HEAL_PREDICT     = { 21 / 255, 89 / 255, 72 / 255, 1 },   -- 他人治疗预估
  COLOR_OVERHEAL_PREDICT       = { 0.85, 0.15, 0.15, 0.75 },            -- 过量治疗预估
  COLOR_DRAG_HANDLE            = { 0.15, 0.75, 0.25, 0.75 },            -- 拖拽条底色
  COLOR_GROUP_TITLE            = { 1, 0.82, 0, 1 },                     -- 小队标题文字
  COLOR_HEALTH_DEFICIT         = { 0, 1, 0, 1 },                        -- 缺失血量文字
  COLOR_HOVER_HIGHLIGHT        = { 1, 0.82, 0.1, 0.30 },                -- 鼠标指向底色
  COLOR_HOVER_BORDER           = { 1, 0.92, 0.4, 0.90 },                -- 鼠标指向细边
}

-- ============================================================================
-- 2. 安卓端配置（完全独立，改这里不影响 PC 端）
-- ============================================================================
local ANDROID_CONFIG = {
  -- [整体与行为]
  UI_SCALE                     = 1.15,  -- 整体缩放比例
  AUTO_HIDE_MOBILE_RAID_FRAMES = true,  -- 进团时自动关闭客户端自带团队框

  -- [框体尺寸]
  CELL_WIDTH                   = 70,    -- 单元格宽度
  HEALTH_BAR_HEIGHT            = 38,    -- 生命条高度
  RAID_POWER_BAR_HEIGHT        = 4,     -- 团队模式能量条高度
  PARTY_POWER_BAR_HEIGHT       = 5,     -- 小队模式能量条高度
  GROUP_TITLE_HEIGHT           = 14,    -- 团队小队标题栏高度
  CELL_BORDER_PADDING          = 0,     -- 单元格内边框总留白（0 为无缝贴合，2 为四周各 1px）
  PARTY_PET_GAP_X              = 0,     -- 小队模式宠物框与主人框的横向间距
  PET_HEIGHT_SCALE             = 0.5,   -- 宠物框相对玩家框的高度比例

  -- [位置与拖拽条]
  DEFAULT_FRAME_X              = 500,   -- 默认横坐标
  DEFAULT_FRAME_Y              = -350,  -- 默认纵坐标
  DRAG_HANDLE_WIDTH            = 160,   -- 解锁拖拽条宽度
  DRAG_HANDLE_HEIGHT           = 24,    -- 解锁拖拽条高度

  -- [文字与图标]
  NAME_INSET_X                 = 1,     -- 名字左侧缩进
  NAME_INSET_Y                 = -3,    -- 名字顶部缩进
  AURA_ICON_SIZE               = 11,    -- Buff / Debuff / HoT / 防恐 图标大小
  DISPEL_ICON_SIZE             = 14,    -- 右上角驱散角标大小
  RAID_MARKER_ICON_SIZE        = 10,    -- 团队目标标记大小
  RAID_MARKER_ALPHA            = 0.65,  -- 团队目标标记透明度（0~1）

  -- [数量上限与刷新频率]
  MAX_DISPLAYED_DEBUFFS        = 5,     -- 左下角最多显示 Debuff 数
  MAX_DISPLAYED_BUFFS          = 6,     -- 右下角最多显示 HoT/Buff 数
  MAX_DISPEL_ICONS             = 3,     -- 右上角最多显示驱散角标数
  MAX_SCAN_BUFFS               = 32,    -- 每次扫描 Buff 上限
  MAX_SCAN_DEBUFFS             = 16,    -- 每次扫描 Debuff 上限
  OUT_OF_RANGE_ALPHA           = 0.45,  -- 超出治疗距离时的透明度
  CAST_TARGET_WINDOW_SEC       = 0.5,   -- 施法目标缓存窗口（秒）
  HOT_TIMER_INTERVAL_SEC       = 0.2,   -- HoT 倒计时刷新间隔（秒）
  ROSTER_POLL_INTERVAL_SEC     = 0.5,   -- 轮询刷新间隔（秒）
  ROSTER_POLL_BATCH_SIZE       = 4,     -- 每次轮询刷新的单元格数
  FALLBACK_FRAME_DT            = 0.016, -- 帧间隔异常时的兜底值

  -- [字体] path = 字体路径, size = 字号, flags = "" / "OUTLINE" / "THICKOUTLINE"
  FONT_CONFIG = {
    unitName   = { path = DEFAULT_FONT_PATH, size = 12, flags = "" }, -- 单位名字
    unitStatus = { path = NUMBER_FONT_PATH,  size = 16, flags = "" }, -- 状态文字（离线/死亡/缺血量）
    groupTitle = { path = DEFAULT_FONT_PATH, size = 10, flags = "" }, -- 团队小队标题（小队 1~8）
    auraTimer  = { path = NUMBER_FONT_PATH,  size = 8,  flags = "" }, -- Buff / Debuff / HoT 倒计时
    auraCount  = { path = NUMBER_FONT_PATH,  size = 8,  flags = "" }, -- 光环层数数字
    dragHandle = { path = DEFAULT_FONT_PATH, size = 11, flags = "" }, -- 解锁拖拽条文字
  },

  -- [颜色] { 红, 绿, 蓝, 透明度 }（取值范围 0~1）
  COLOR_GRAY                   = { 0.5, 0.5, 0.5 },                     -- 离线 / 死亡
  COLOR_GREEN                  = { 0, 1, 0 },                           -- 宠物 / 未知职业血条
  COLOR_MY_HEAL_PREDICT        = { 11 / 255, 136 / 255, 105 / 255, 1 }, -- 自己有效治疗预估
  COLOR_OTHER_HEAL_PREDICT     = { 21 / 255, 89 / 255, 72 / 255, 1 },   -- 他人治疗预估
  COLOR_OVERHEAL_PREDICT       = { 0.85, 0.15, 0.15, 0.75 },            -- 过量治疗预估
  COLOR_DRAG_HANDLE            = { 0.15, 0.75, 0.25, 0.75 },            -- 拖拽条底色
  COLOR_GROUP_TITLE            = { 1, 0.82, 0, 1 },                     -- 小队标题文字
  COLOR_HEALTH_DEFICIT         = { 0, 1, 0, 1 },                        -- 缺失血量文字
  COLOR_HOVER_HIGHLIGHT        = { 1, 0.82, 0.1, 0.30 },                -- 鼠标指向底色
  COLOR_HOVER_BORDER           = { 1, 0.92, 0.4, 0.90 },                -- 鼠标指向细边
}

-- ============================================================================
-- 3. 按当前平台导出配置给 LiteHeal.lua
-- ============================================================================
LiteHealConfig = IS_MOBILE_CLIENT and ANDROID_CONFIG or PC_CONFIG
LiteHealConfig.DEFAULT_FONT_PATH = DEFAULT_FONT_PATH
