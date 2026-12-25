-- =============================================================================
--  ClearFont by Kirkburn  (重构版 · 适配Emberveil · Lua 5.1 全局无阴影无pcall版)
-- =============================================================================

local ADDON_NAME = "ClearFont"
local ClearFont = CreateFrame("Frame", ADDON_NAME)

-- -----------------------------------------------------------------------------
-- 字体文件路径（反斜杠，从 Interface 开头；文件名大小写要和实际文件一致）
-- -----------------------------------------------------------------------------
local BASE = "Interface\\AddOns\\Fonts\\"

local FONT_MAIN        = BASE .. "FZLBJW.TTF"
local FONT_NUMBER      = BASE .. "ledfont.ttf"
local FONT_ZONE        = BASE .. "FZLBJW.TTF"
local FONT_DAMAGE      = BASE .. "FZJZJW.TTF"
local FONT_QUESTTITLE  = BASE .. "FZLBJW.TTF"
local FONT_QUEST       = BASE .. "FZXHLJW.TTF"

local FONT_LCD         = BASE .. "ledfont.ttf"
local FONT_LCFONT      = BASE .. "FZLTLC.TTF"
local FONT_HFONT       = BASE .. "FZXHLJW.TTF"

-- 全局缩放系数，想整体调大/调小所有字体只改这一个数
local SCALE = 1

-- -----------------------------------------------------------------------------
-- 基础工具函数
-- -----------------------------------------------------------------------------

-- 判断对象能否调用 SetFont（table 和 userdata 都接受，排除 SimpleHTML）
local function CanFont(f)
    local t = type(f)
    if t ~= "table" and t ~= "userdata" then
        return false
    end
    if type(f.SetFont) ~= "function" then
        return false
    end
    if type(f.IsObjectType) == "function" and f:IsObjectType("SimpleHTML") then
        return false
    end
    return true
end

local function SetFontSafe(obj, font, size, flags)
    if not CanFont(obj) then return end
    obj:SetFont(font, size, flags)
end

local function SetAlphaSafe(obj, a)
    if CanFont(obj) and type(obj.SetAlpha) == "function" then
        obj:SetAlpha(a)
    end
end

-- 直接设置字体对象颜色（对象没有该方法就跳过）
local function SetColorSafe(obj, r, g, b)
    if obj and type(obj.SetTextColor) == "function" then
        obj:SetTextColor(r, g, b)
    end
end

-- -----------------------------------------------------------------------------
-- 全局阴影处理 (Lua 5.1 · 元表拦截去阴影)
-- -----------------------------------------------------------------------------
local probe = UIParent:CreateFontString(nil, "OVERLAY")
probe:Hide()

-- 兼容保留接口（防止外部调用报错）
local function HideShadow(obj) end

local rawSetShadowOffset = nil

local function KillShadow(fs)
    if not fs then return end
    if rawSetShadowOffset then
        rawSetShadowOffset(fs, 0, 0)
    elseif type(fs.SetShadowOffset) == "function" then
        fs:SetShadowOffset(0, 0)
    end
    if type(fs.SetShadowColor) == "function" then
        fs:SetShadowColor(0, 0, 0, 0)
    end
end

-- 包装 FontString 元表方法：拦截一切字体设置和重新添加阴影的行为
do
    local mt = getmetatable(probe)
    local FS = mt and type(mt.__index) == "table" and mt.__index
    if FS then
        if FS.SetShadowOffset then
            rawSetShadowOffset = FS.SetShadowOffset
            FS.SetShadowOffset = function(self, x, y, ...)
                return rawSetShadowOffset(self, 0, 0, ...)
            end
        end

        if FS.SetFontObject then
            local oldSetFontObject = FS.SetFontObject
            FS.SetFontObject = function(self, fo, ...)
                local r = oldSetFontObject(self, fo, ...)
                KillShadow(self)
                return r
            end
        end

        if FS.SetFont then
            local oldSetFont = FS.SetFont
            FS.SetFont = function(self, ...)
                local r = oldSetFont(self, ...)
                KillShadow(self)
                return r
            end
        end
    end
end

-- -----------------------------------------------------------------------------
-- 自定义字体模板（LCD 数字字体）
-- -----------------------------------------------------------------------------
local function FontTemplate(name, path, size, flags, noShadowFlag)
    local f = _G[name] or CreateFont(name)
    f:SetFont(path, size, flags)
    return f
end

FontTemplate("LCDNUMBER", FONT_LCD, 12, "OUTLINE", true)
FontTemplate("LCFONT", FONT_LCFONT, 12, "OUTLINE", true)

-- -----------------------------------------------------------------------------
-- 分组 1：全局系统字体变量 + UI 基础字体
-- -----------------------------------------------------------------------------
local function ApplyGlobalFontVars()
    STANDARD_TEXT_FONT = FONT_HFONT
    UNIT_NAME_FONT     = FONT_MAIN
    NAMEPLATE_FONT     = FONT_HFONT
    DAMAGE_TEXT_FONT   = FONT_DAMAGE

    UIDROPDOWNMENU_DEFAULT_TEXT_HEIGHT = 11 * SCALE

    SetFontSafe(SystemFont, FONT_HFONT, 12 * SCALE)
end

-- -----------------------------------------------------------------------------
-- 分组 2：GameFont 系列
-- -----------------------------------------------------------------------------
local GAME_FONTS = {
    -- 常规
    { obj = GameFontNormal,    font = FONT_MAIN, size = 11 },
    { obj = GameFontHighlight, font = FONT_MAIN, size = 11 },
    { obj = GameFontGreen,     font = FONT_MAIN, size = 11 },
    { obj = GameFontRed,       font = FONT_MAIN, size = 11 },
    { obj = GameFontWhite,     font = FONT_MAIN, size = 11 },
    { obj = GameFontBlack,     font = FONT_MAIN, size = 11 },
    { obj = GameFontDisable,   font = FONT_MAIN, size = 12, color = {0.6, 0.6, 0.6} },

    -- 小号
    { obj = GameFontNormalSmall,              font = FONT_MAIN, size = 10 },
    { obj = GameFontDisableSmall,             font = FONT_MAIN, size = 10, color = {0.6, 0.6, 0.6} },
    { obj = GameFontDarkGraySmall,            font = FONT_MAIN, size = 11, color = {0.4, 0.4, 0.4} },
    { obj = GameFontGreenSmall,               font = FONT_MAIN, size = 11 },
    { obj = GameFontRedSmall,                 font = FONT_MAIN, size = 11 },
    { obj = GameFontHighlightSmall,           font = FONT_MAIN, size = 11 },
    { obj = GameFontHighlightSmallOutline,    font = FONT_MAIN, size = 11, flags = "OUTLINE" },

    -- 大号
    { obj = GameFontNormalLarge,    font = FONT_HFONT, size = 15 },
    { obj = GameFontHighlightLarge, font = FONT_MAIN,  size = 15 },
    { obj = GameFontDisableLarge,   font = FONT_MAIN,  size = 15, color = {0.6, 0.6, 0.6} },
    { obj = GameFontGreenLarge,     font = FONT_MAIN,  size = 15 },
    { obj = GameFontRedLarge,       font = FONT_MAIN,  size = 15 },

    -- 特大号
    { obj = GameFontNormalHuge, font = FONT_HFONT, size = 21 },
}

local function ApplyGameFonts()
    for _, def in ipairs(GAME_FONTS) do
        SetFontSafe(def.obj, def.font, def.size * SCALE, def.flags)
        if def.color then
            SetColorSafe(def.obj, def.color[1], def.color[2], def.color[3])
        end
    end
end

-- -----------------------------------------------------------------------------
-- 分组 3：战斗文字 / 数字字体
-- -----------------------------------------------------------------------------
local NUMBER_FONTS = {
    NumberFontNormal,
    NumberFontNormalYellow,
    NumberFontNormalSmall,
    NumberFontNormalSmallGray,
}

local function ApplyNumberFonts()
    SetFontSafe(CombatTextFont, FONT_DAMAGE, 36 * SCALE)

    for _, f in ipairs(NUMBER_FONTS) do
        SetFontSafe(f, FONT_NUMBER, 11 * SCALE, "OUTLINE")
    end

    SetFontSafe(NumberFontNormalLarge, FONT_NUMBER, 13 * SCALE, "OUTLINE")

    if CanFont(NumberFontNormalHuge) then
        SetFontSafe(NumberFontNormalHuge, FONT_DAMAGE, 24 * SCALE, "THICKOUTLINE")
        SetAlphaSafe(NumberFontNormalHuge, 30)
    end
end

-- -----------------------------------------------------------------------------
-- 分组 4：聊天字体（带描边）
-- -----------------------------------------------------------------------------
local function ApplyChatFonts()
    SetFontSafe(ChatFontNormal, FONT_LCFONT, 9 * SCALE, "OUTLINE")

    CHAT_FONT_HEIGHTS = {
        [1] = 7,  [2] = 8,  [3] = 9,  [4] = 10, [5] = 11, [6] = 12,
        [7] = 13, [8] = 14, [9] = 15, [10] = 16, [11] = 17, [12] = 18,
        [13] = 19, [14] = 20, [15] = 21, [16] = 22, [17] = 23, [18] = 24,
    }
end

-- 每个聊天窗口单独设置
local function ApplyChatFrames()
    for i = 1, 7 do
        local cf = getglobal("ChatFrame" .. i)
        if cf and type(cf.SetFont) == "function" then
            if type(SetChatWindowSize) == "function" then
                SetChatWindowSize(i, 9)
            end
            cf:SetFont(FONT_LCFONT, 11, "OUTLINE")
            KillShadow(cf)
        end
    end

    -- 输入框
    SetFontSafe(ChatFrameEditBox, FONT_LCFONT, 11, "OUTLINE")
    KillShadow(ChatFrameEditBox)
end

-- -----------------------------------------------------------------------------
-- 分组 5：任务 / 物品 / 邮件 / 发票文字
-- -----------------------------------------------------------------------------
local QUEST_BROWN = {0.15, 0.09, 0.04}

local function ApplyQuestFonts()
    if CanFont(QuestTitleFont) then
        SetFontSafe(QuestTitleFont, FONT_QUESTTITLE, 15 * SCALE)
    end

    if CanFont(QuestFont) then
        SetFontSafe(QuestFont, FONT_QUEST, 11 * SCALE)
        SetColorSafe(QuestFont, QUEST_BROWN[1], QUEST_BROWN[2], QUEST_BROWN[3])
    end

    if CanFont(QuestFontNormalSmall) then
        SetFontSafe(QuestFontNormalSmall, FONT_MAIN, 10 * SCALE)
    end

    SetFontSafe(QuestFontHighlight, FONT_QUEST, 12 * SCALE)

    SetFontSafe(DialogButtonNormalText,    FONT_MAIN, 12 * SCALE)
    SetFontSafe(DialogButtonHighlightText, FONT_MAIN, 12 * SCALE)

    if CanFont(ErrorFont) then
        SetFontSafe(ErrorFont, FONT_MAIN, 12 * SCALE)
        SetAlphaSafe(ErrorFont, 60)
    end

    SetFontSafe(ItemTextFontNormal, FONT_QUEST, 12 * SCALE)

    if CanFont(MailTextFontNormal) then
        SetFontSafe(MailTextFontNormal, FONT_QUEST, 11 * SCALE)
        SetColorSafe(MailTextFontNormal, QUEST_BROWN[1], QUEST_BROWN[2], QUEST_BROWN[3])
    end

    if CanFont(InvoiceTextFontNormal) then
        SetFontSafe(InvoiceTextFontNormal, FONT_QUEST, 11 * SCALE)
        SetColorSafe(InvoiceTextFontNormal, QUEST_BROWN[1], QUEST_BROWN[2], QUEST_BROWN[3])
    end

    if CanFont(InvoiceTextFontSmall) then
        SetFontSafe(InvoiceTextFontSmall, FONT_QUEST, 12 * SCALE)
        SetColorSafe(InvoiceTextFontSmall, QUEST_BROWN[1], QUEST_BROWN[2], QUEST_BROWN[3])
    end

    SetFontSafe(SubSpellFont, FONT_QUEST, 11 * SCALE)
end

-- -----------------------------------------------------------------------------
-- 分组 6：状态条 / 提示框
-- -----------------------------------------------------------------------------
local function ApplyStatusAndTooltipFonts()
    SetFontSafe(TextStatusBarText,      FONT_NUMBER, 10 * SCALE, "OUTLINE")
    SetFontSafe(TextStatusBarTextSmall, FONT_MAIN,   11)

    SetFontSafe(GameTooltipText,       FONT_HFONT, 10 * SCALE)
    SetFontSafe(GameTooltipTextSmall,  FONT_HFONT, 11 * SCALE)
    SetFontSafe(GameTooltipHeaderText, FONT_MAIN,  15 * SCALE)
end

-- -----------------------------------------------------------------------------
-- 分组 7：世界地图 / 区域 / 战斗日志
-- -----------------------------------------------------------------------------
local function ApplyMapAndLogFonts()
    if CanFont(WorldMapTextFont) then
        SetFontSafe(WorldMapTextFont, FONT_ZONE, 110 * SCALE, "THICKOUTLINE")
        SetAlphaSafe(WorldMapTextFont, 40)
    end

    if CanFont(ZoneTextFont) then
        SetFontSafe(ZoneTextFont, FONT_ZONE, 180 * SCALE, "THICKOUTLINE")
    end

    SetFontSafe(SubZoneTextFont, FONT_ZONE, 26 * SCALE, "THICKOUTLINE")
    SetFontSafe(CombatLogFont,   FONT_MAIN, 9 * SCALE)
end

-- -----------------------------------------------------------------------------
-- 总入口
-- -----------------------------------------------------------------------------
local GROUPS = {
    ApplyGlobalFontVars,
    ApplyGameFonts,
    ApplyNumberFonts,
    ApplyChatFonts,
    ApplyChatFrames,
    ApplyQuestFonts,
    ApplyStatusAndTooltipFonts,
    ApplyMapAndLogFonts,
}

local function ApplySystemFonts()
    for _, fn in ipairs(GROUPS) do
        fn()
    end
end

-- -----------------------------------------------------------------------------
-- 事件注册：本插件 ADDON_LOADED 时应用一次，然后反注册
-- -----------------------------------------------------------------------------
ClearFont:SetScript("OnEvent", function(self, ev, a1)
    local e = ev or event
    local a = a1 or arg1
    if e == "ADDON_LOADED" and a == ADDON_NAME then
        ApplySystemFonts()
        ClearFont:UnregisterEvent("ADDON_LOADED")
    end
end)

ClearFont:RegisterEvent("ADDON_LOADED")

-- 保险起见，登录时也主动跑一次
ApplySystemFonts()
