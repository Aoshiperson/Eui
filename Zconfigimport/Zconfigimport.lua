-- Zconfigimport.lua —— 公共逻辑：界面设置 + 键位绑定 + 按职业加载宏/技能摆放
--
-- 用法:
--   /mkb        - 执行全部（界面设置 + 键位 + 宏创建 + 摆放）
--   /mkb ui     - 仅应用界面设置
--   /mkb bind   - 仅执行键位导入
--   /mkb macro  - 仅创建/更新当前职业的宏
--   /mkb place  - 仅放置当前职业的宏与技能
--
-- 调试命令（用来查界面选项对应哪个 CVar 或全局变量）:
--   /cvdump     - 打印并对比一批 CVar，变了的行用重点色
--   /cvhook     - 开/关 SetCVar 监听，在界面设置里切换选项时会打印名字和事件名
--   /gsnap      - 记录全局变量快照
--   /gdiff      - 和快照对比，打印变了的全局变量

local ADDON_PREFIX          = "|cff33ff99MyKeybinds|r"
local ACTION_BUTTONS_PER_PAGE = 12

-- 输出颜色（RGB，0 到 1）
local COLOR_NORMAL          = { 1, 1,    1 }  -- 普通：白
local COLOR_CHANGED         = { 1, 0.82, 0 }  -- 重点：金黄

-- 统一聊天框输出（文字里的 |cff..|r 颜色码仍然有效）
local function PrintMsg(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(msg, COLOR_NORMAL[1], COLOR_NORMAL[2], COLOR_NORMAL[3])
    end
end

--------------------------------------------------------------------------
-- 1. 键位绑定数据
--
-- Emberveil 键位规则备忘:
--   - 键名必须大写。
--   - 小键盘采用 UE5 FKey 大写英文名，非原版 1.12.1 命名:
--       NUMPADZERO / NUMPADONE~NUMPADNINE / ADD / SUBTRACT / DIVIDE
--   - 滚轮组合键只允许绑定对应的视角缩放命令，其他绑定会被 SetBinding 直接拒绝。
--   - 分组注释行以 -- 开头，ParseBindingLine 会自动跳过；行尾不要写注释。
--------------------------------------------------------------------------

local RAW_BINDINGS = [[
-- [移动]
bind BUTTON3         TOGGLEAUTORUN

-- [主动作条]
bind O               ACTIONBUTTON6
bind F               ACTIONBUTTON7
bind R               ACTIONBUTTON8
bind T               ACTIONBUTTON9
bind G               ACTIONBUTTON10
bind X               ACTIONBUTTON11
bind Z               ACTIONBUTTON12

-- [副动作条]
bind V               MULTIACTIONBAR1BUTTON7

-- [动作条翻页]
bind SHIFT-9         ACTIONPAGE1
bind SHIFT-0         ACTIONPAGE2
-- 以下两条在 Emberveil 中被官方拒绝（滚轮仅允许绑视角缩放）:
-- bind SHIFT-MOUSEWHEELUP   ACTIONPAGE1
-- bind SHIFT-MOUSEWHEELDOWN ACTIONPAGE2

-- [界面与聊天]
bind B               TOGGLEBACKPACK
bind F12             TOGGLECHATTAB
bind CTRL-R          REPLY

-- [团队标记（UE5 小键盘英文名）]
-- 1=星星 2=大饼 3=菱形 4=三角 5=月亮 6=方块 7=红叉 8=骷髅
bind NUMPADSEVEN     RAIDTARGET1
bind NUMPADSIX       RAIDTARGET2
bind NUMPADFIVE      RAIDTARGET3
bind NUMPADFOUR      RAIDTARGET4
bind NUMPADTHREE     RAIDTARGET5
bind NUMPADTWO       RAIDTARGET6
bind NUMPADONE       RAIDTARGET7
bind NUMPADEIGHT     RAIDTARGET8

-- [清空/解绑]
bind BUTTON4         NONE
bind 0               NONE
bind -               NONE
bind SHIFT-3         NONE
bind SHIFT-4         NONE
bind SHIFT-5         NONE
bind SHIFT-6         NONE
bind SHIFT-V         NONE
bind SHIFT-B         NONE
]]

--------------------------------------------------------------------------
-- 2. 界面设置数据
--
-- UI_SETTINGS : 直接修改全局变量（无对应的已注册 CVar）
-- UI_CVARS    : 走 SetCVar，格式为 名字 = { 值, 事件名 }
--               事件名用于触发 CVAR_UPDATE 刷新界面（通过 /cvhook 抓取）
--------------------------------------------------------------------------

local UI_SETTINGS = {
    SHOW_BUFF_DURATIONS             = "1",
    SHOW_PARTY_PETS                 = "1",
    SHOW_TARGET_OF_TARGET           = "1",
    SHOW_TARGET_OF_TARGET_STATE     = "5",
    AUTO_QUEST_WATCH                = "1",
    QUEST_FADING_DISABLE            = "1",
    SHOW_COMBAT_TEXT                = "1",
    COMBAT_TEXT_SHOW_LOW_HEALTH_MANA = "1",
    COMBAT_TEXT_SHOW_AURAS          = "1",
    COMBAT_TEXT_SHOW_COMBAT_STATE   = "1",
    COMBAT_TEXT_SHOW_REACTIVES      = "1",
    COMBAT_TEXT_SHOW_FRIENDLY_NAMES = "1",
    COMBAT_TEXT_SHOW_HONOR_GAINED   = "1",
    LOCK_ACTIONBAR                  = "1",
}

local UI_CVARS = {
    statusBarText   = { 1, "STATUS_BAR_TEXT" },          -- 显示数值
    autoSelfCast    = { 1, "AUTO_SELF_CAST_TEXT" },      -- 自我施法
    autoLootDefault = { 1, "AUTO_LOOT_DEFAULT" },        -- 自动拾取
    deselectOnClick = { 0, "GAMEFIELD_DESELECT_TEXT" },  -- 目标锁定（确认取值方向后再打开）
}

--------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------

local function GetActionSlot(row, col)
    return (row - 1) * ACTION_BUTTONS_PER_PAGE + col
end

local function Trim(s)
    return (string.gsub(s or "", "^%s*(.-)%s*$", "%1"))
end

local function ParseBindingLine(line)
    local trimmed = Trim(line)
    if trimmed == "" or string.sub(trimmed, 1, 2) == "--" then
        return nil
    end

    local key, command = string.match(trimmed, "^bind%s+(%S+)%s+(.+)$")
    if not key then
        return nil
    end

    command = Trim(command)
    if command == "NONE" then
        command = nil
    end
    return key, command
end

local function CVarRegistered(name)
    if GetCVarDefault then
        return GetCVarDefault(name) ~= nil
    end
    return true
end

--------------------------------------------------------------------------
-- 模块 0：界面设置
--------------------------------------------------------------------------

local function ApplyUISettings()
    local changed, same = 0, 0
    local missing = {}

    -- 全局变量类
    for name, value in pairs(UI_SETTINGS) do
        if _G[name] == value then
            same = same + 1
        else
            _G[name] = value
            changed = changed + 1
        end
    end

    -- CVar 类：无论值是否已一致，都带事件名重新设一次，保证界面收到刷新通知
    for name, info in pairs(UI_CVARS) do
        local value, eventName = info[1], info[2]
        if not CVarRegistered(name) then
            missing[#missing + 1] = name
        else
            if GetCVar(name) == tostring(value) then
                same = same + 1
            else
                changed = changed + 1
            end
            SetCVar(name, value, eventName)
        end
    end

    -- 尝试刷新已创建的 buff 图标（按原版函数名，不存在则跳过）
    if BuffFrame_Update then
        BuffFrame_Update()
    end

    PrintMsg(string.format("%s 界面设置完成：修改 %d 项，原本就一致 %d 项", ADDON_PREFIX, changed, same))
    for _, name in ipairs(missing) do
        PrintMsg("|cffff5555  CVar 未注册：|r" .. name)
    end
end

--------------------------------------------------------------------------
-- 模块 1：键位绑定导入
--
-- SetBinding 在“已经是目标状态”时也返回 nil，所以先比对 GetBindingAction
--------------------------------------------------------------------------

local function ApplyBindings()
    local okCount, sameCount, failCount, pluginDependentCount = 0, 0, 0, 0
    local failedList = {}

    for line in string.gmatch(RAW_BINDINGS, "[^\r\n]+") do
        local key, command = ParseBindingLine(line)
        if key then
            local current = GetBindingAction(key) or ""
            local target  = command or ""

            if current == target then
                sameCount = sameCount + 1
            else
                local success
                if command then
                    success = SetBinding(key, command)
                else
                    success = SetBinding(key)
                end

                if success then
                    okCount = okCount + 1
                else
                    failCount = failCount + 1
                    failedList[#failedList + 1] = key .. " -> " .. tostring(command)
                    if command and string.match(command, "^CLICK ") then
                        pluginDependentCount = pluginDependentCount + 1
                    end
                end
            end
        end
    end

    SaveBindings(1)

    PrintMsg(string.format(
        "%s 键位导入完成：修改 %d 条，原本就一致 %d 条，失败 %d 条",
        ADDON_PREFIX, okCount, sameCount, failCount
    ))

    if failCount > 0 then
        PrintMsg("|cffff5555失败明细：|r")
        for _, line in ipairs(failedList) do
            PrintMsg("  " .. line)
        end
        if pluginDependentCount > 0 then
            PrintMsg(string.format(
                "|cffffaa00其中 %d 条是 CLICK 绑定，若失败请确认对应插件按钮是否存在|r",
                pluginDependentCount
            ))
        end
    end
end

--------------------------------------------------------------------------
-- 模块 2：按职业创建/更新宏
--
-- 同名宏存在就更新内容，不存在才创建，避免重复占满 18 个宏槽位
--------------------------------------------------------------------------

local function CreateMacroFromEntry(entry)
    local name, icon, body, _, bIsPerCharacter =
        entry[1], entry[2], entry[3], entry[4], entry[5]

    local index = GetMacroIndexByName(name)
    if index and index > 0 then
        return EditMacro(index, name, icon, body)
    end
    return CreateMacro(name, icon, body, nil, bIsPerCharacter)
end

local function CreateClassMacros(macroTable)
    local okCount, failCount = 0, 0
    for _, entry in ipairs(macroTable) do
        local index = CreateMacroFromEntry(entry)
        if index and index > 0 then
            okCount = okCount + 1
        else
            failCount = failCount + 1
        end
    end
    return okCount, failCount
end

local function ApplyClassMacros()
    local _, classToken = UnitClass("player")
    local macroTable = _G["MACROS_BY_CLASS_" .. classToken]

    if not macroTable then
        PrintMsg(string.format("%s 没找到职业 %s 对应的宏数据", ADDON_PREFIX, classToken))
        return
    end

    local macroOk, macroFail = CreateClassMacros(macroTable)
    PrintMsg(string.format(
        "%s [%s] 宏创建/更新完成：成功 %d / 失败 %d",
        ADDON_PREFIX, classToken, macroOk, macroFail
    ))
end

--------------------------------------------------------------------------
-- 模块 3：按职业放置宏与技能
--
-- PlaceAction 放进非空格子会把原内容留在光标上，
-- 而光标非空时 PickupMacro/PickupSpell 什么都不做，所以前后都要 ClearCursor
--------------------------------------------------------------------------

local function PlaceClassMacros(placementTable)
    local okCount, failCount = 0, 0
    if not placementTable then
        return okCount, failCount
    end

    for macroName, place in pairs(placementTable) do
        local index = GetMacroIndexByName(macroName)
        if index and index > 0 then
            ClearCursor()
            PickupMacro(index)
            PlaceAction(GetActionSlot(place[1], place[2]))
            ClearCursor()
            okCount = okCount + 1
        else
            failCount = failCount + 1
        end
    end
    return okCount, failCount
end

-- 多等级技能取最后一个同名项（按原版顺序即最高等级）
local function FindSpellBookIndex(spellName)
    local found
    local index = 1
    while true do
        local name = GetSpellName(index, "spell")
        if not name then
            return found
        end
        if name == spellName then
            found = index
        end
        index = index + 1
    end
end

local function PlaceClassSpells(spellTable)
    local okCount, failCount = 0, 0
    if not spellTable then
        return okCount, failCount
    end

    for _, spell in ipairs(spellTable) do
        local spellName, row, col = spell[1], spell[2], spell[3]
        local spellIndex = FindSpellBookIndex(spellName)
        if spellIndex then
            ClearCursor()
            PickupSpell(spellIndex, "spell")
            PlaceAction(GetActionSlot(row, col))
            ClearCursor()
            okCount = okCount + 1
        else
            failCount = failCount + 1
        end
    end
    return okCount, failCount
end

local function ApplyClassPlacement()
    local _, classToken = UnitClass("player")
    local placementTable = _G["MACRO_PLACEMENT_" .. classToken]
    local spellTable     = _G["SPELLS_BY_CLASS_" .. classToken]

    if not placementTable and not spellTable then
        PrintMsg(string.format("%s 没找到职业 %s 对应的摆放数据", ADDON_PREFIX, classToken))
        return
    end

    local placeOk, placeFail = PlaceClassMacros(placementTable)
    local spellOk, spellFail = PlaceClassSpells(spellTable)

    PrintMsg(string.format(
        "%s [%s] 摆放完成 -> 宏摆放：成功 %d / 失败 %d，技能摆放：成功 %d / 失败 %d",
        ADDON_PREFIX, classToken, placeOk, placeFail, spellOk, spellFail
    ))
end

--------------------------------------------------------------------------
-- 入口与子命令分发
--------------------------------------------------------------------------

SLASH_MYKEYBINDS1 = "/mkb"
SlashCmdList["MYKEYBINDS"] = function(msg)
    msg = string.lower(Trim(msg))

    if msg == "ui" then
        ApplyUISettings()
    elseif msg == "bind" then
        ApplyBindings()
    elseif msg == "macro" then
        ApplyClassMacros()
    elseif msg == "place" then
        ApplyClassPlacement()
    else
        ApplyUISettings()
        ApplyBindings()
        ApplyClassMacros()
        ApplyClassPlacement()
    end
end
