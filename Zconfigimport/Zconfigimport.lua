-- Zconfigimport.lua —— 公共逻辑：界面设置 + 键位绑定 + 按职业加载宏/技能摆放
-- 用法:
--   /mkb        - 执行全部（界面设置 + 键位 + 宏创建 + 摆放）
--   /mkb ui     - 仅应用界面设置
--   /mkb bind   - 仅执行键位导入
--   /mkb macro  - 仅创建/更新当前职业的宏
--   /mkb place  - 仅放置当前职业的宏与技能
-- 调试命令（用来查界面选项对应哪个 CVar 或全局变量）:
--   /cvdump     - 打印并对比一批 CVar，变了的行用重点色
--   /cvhook     - 开/关 SetCVar 监听，打开后在界面设置里切换选项，会打印被设置的名字和事件名
--   /gsnap      - 记录全局变量快照
--   /gdiff      - 和快照对比，打印变了的全局变量

local ADDON_PREFIX = "|cff33ff99MyKeybinds|r"
local ACTION_BUTTONS_PER_PAGE = 12

-- 输出颜色（RGB，0 到 1），想换颜色只改这两行
local COLOR_NORMAL  = {1, 1, 1}       -- 普通：白
local COLOR_CHANGED = {1, 0.82, 0}    -- 重点：金黄

-- 所有 /mkb 的输出都走这里，统一带颜色（文字里的 |cff..|r 颜色码仍然有效）
local print = function(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(msg, COLOR_NORMAL[1], COLOR_NORMAL[2], COLOR_NORMAL[3])
    end
end

--------------------------------------------------------------------------
-- 键位绑定数据
-- 注意：键名必须大写。
-- SHIFT-MOUSEWHEELUP/DOWN 在 Emberveil 里可能被拒绝（滚轮只允许绑相机缩放），
-- 被拒绝时会出现在失败明细里，不影响其他绑定
--------------------------------------------------------------------------

local RAW_BINDINGS = [[
bind BUTTON3 TOGGLEAUTORUN
bind X ACTIONBUTTON11
bind Z ACTIONBUTTON12
bind BUTTON4 NONE
bind R ACTIONBUTTON8
bind 0 NONE
bind - NONE
bind SHIFT-9 ACTIONPAGE1
bind SHIFT-0 ACTIONPAGE2
bind SHIFT-3 NONE
bind SHIFT-4 NONE
bind SHIFT-5 NONE
bind SHIFT-6 NONE
bind SHIFT-V NONE
bind SHIFT-MOUSEWHEELUP ACTIONPAGE1
bind SHIFT-MOUSEWHEELDOWN ACTIONPAGE2
bind G ACTIONBUTTON10
bind F ACTIONBUTTON7
bind T ACTIONBUTTON9
bind B TOGGLEBACKPACK
bind SHIFT-B NONE
bind F12 TOGGLECHATTAB
bind O ACTIONBUTTON6
bind CTRL-R REPLY
bind NUMPAD5 RAIDTARGET3
bind NUMPAD1 RAIDTARGET7
bind NUMPAD3 RAIDTARGET5
bind NUMPAD2 RAIDTARGET6
bind NUMPAD4 RAIDTARGET4
bind NUMPAD6 RAIDTARGET2
bind NUMPAD7 RAIDTARGET1
bind NUMPAD8 RAIDTARGET8
bind V MULTIACTIONBAR1BUTTON7
]]

--------------------------------------------------------------------------
-- 界面设置数据
-- UI_SETTINGS：直接改全局变量（这些没有对应的已注册 CVar）
-- UI_CVARS：走 SetCVar。格式 名字 = {值, 事件名}
--           事件名取自界面设置面板保存时的调用（用 /cvhook 抓到的），
--           带上它界面才会收到 CVAR_UPDATE 并刷新
--------------------------------------------------------------------------

local UI_SETTINGS = {
    SHOW_BUFF_DURATIONS = "1",
    SHOW_PARTY_PETS = "1",
    SHOW_TARGET_OF_TARGET = "1",
    SHOW_TARGET_OF_TARGET_STATE = "5",
    AUTO_QUEST_WATCH = "1",
    QUEST_FADING_DISABLE = "1",
    SHOW_COMBAT_TEXT = "1",
    COMBAT_TEXT_SHOW_LOW_HEALTH_MANA = "1",
    COMBAT_TEXT_SHOW_AURAS = "1",
    COMBAT_TEXT_SHOW_COMBAT_STATE = "1",
    COMBAT_TEXT_SHOW_REACTIVES = "1",
    COMBAT_TEXT_SHOW_FRIENDLY_NAMES = "1",
    COMBAT_TEXT_SHOW_HONOR_GAINED = "1",
    LOCK_ACTIONBAR = "1",
}

local UI_CVARS = {
    statusBarText   = {1, "STATUS_BAR_TEXT"},         -- 显示数值
    autoSelfCast    = {1, "AUTO_SELF_CAST_TEXT"},     -- 自我施法
    autoLootDefault = {1, "AUTO_LOOT_DEFAULT"},       -- 自动拾取
    deselectOnClick = {0, "GAMEFIELD_DESELECT_TEXT"}, -- 目标锁定（确认取值方向后再打开）
}

--------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------

local function GetActionSlot(row, col)
    return (row - 1) * ACTION_BUTTONS_PER_PAGE + col
end

local function ParseBindingLine(line)
    local key, command = line:match("^bind%s+(%S+)%s+(.+)$")
    if not key then
        return nil
    end
    if command == "NONE" then
        command = nil
    end
    return key, command
end

--------------------------------------------------------------------------
-- 0. 界面设置模块
--------------------------------------------------------------------------

local function CVarRegistered(name)
    if GetCVarDefault then
        return GetCVarDefault(name) ~= nil
    end
    return true
end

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

    -- 尝试刷新已经创建好的 buff 图标（函数名是按原版写的，没有就跳过）
    if BuffFrame_Update then
        BuffFrame_Update()
    end

    print(string.format("%s 界面设置完成：修改 %d 项，原本就一致 %d 项", ADDON_PREFIX, changed, same))
    for _, name in ipairs(missing) do
        print("|cffff5555  CVar 未注册：|r" .. name)
    end
end

--------------------------------------------------------------------------
-- 1. 键位绑定模块
-- SetBinding 在“已经是目标状态”时也返回 false，所以先比较再设置
--------------------------------------------------------------------------

local function ApplyBindings()
    local okCount, sameCount, failCount, pluginDependentCount = 0, 0, 0, 0
    local failedList = {}

    for line in RAW_BINDINGS:gmatch("[^\r\n]+") do
        local key, command = ParseBindingLine(line)
        if key then
            local current = GetBindingAction(key) or ""
            local target = command or ""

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
                    if command and command:match("^CLICK ") then
                        pluginDependentCount = pluginDependentCount + 1
                    end
                end
            end
        end
    end

    SaveBindings(1)

    print(string.format(
        "%s 键位导入完成：修改 %d 条，原本就一致 %d 条，失败 %d 条",
        ADDON_PREFIX, okCount, sameCount, failCount
    ))

    if failCount > 0 then
        print("|cffff5555失败明细：|r")
        for _, line in ipairs(failedList) do
            print("  " .. line)
        end
        if pluginDependentCount > 0 then
            print(string.format(
                "|cffffaa00其中 %d 条是 CLICK 绑定，若失败请确认对应插件按钮是否存在|r",
                pluginDependentCount
            ))
        end
    end
end

--------------------------------------------------------------------------
-- 2. 宏创建模块
-- 同名宏存在就更新内容，不存在才创建，避免重复占满 18 个位置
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
        print(string.format("%s 没找到职业 %s 对应的宏数据", ADDON_PREFIX, classToken))
        return
    end

    local macroOk, macroFail = CreateClassMacros(macroTable)
    print(string.format("%s [%s] 宏创建/更新完成：成功 %d / 失败 %d", ADDON_PREFIX, classToken, macroOk, macroFail))
end

--------------------------------------------------------------------------
-- 3. 宏与技能放置模块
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
    local spellTable = _G["SPELLS_BY_CLASS_" .. classToken]

    if not placementTable and not spellTable then
        print(string.format("%s 没找到职业 %s 对应的摆放数据", ADDON_PREFIX, classToken))
        return
    end

    local placeOk, placeFail = PlaceClassMacros(placementTable)
    local spellOk, spellFail = PlaceClassSpells(spellTable)

    print(string.format(
        "%s [%s] 摆放完成 -> 宏摆放：成功 %d / 失败 %d，技能摆放：成功 %d / 失败 %d",
        ADDON_PREFIX, classToken, placeOk, placeFail, spellOk, spellFail
    ))
end

--------------------------------------------------------------------------
-- 入口与子命令分发
--------------------------------------------------------------------------

SLASH_MYKEYBINDS1 = "/mkb"
SlashCmdList["MYKEYBINDS"] = function(msg)
    msg = string.lower((string.gsub(msg or "", "^%s*(.-)%s*$", "%1")))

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
