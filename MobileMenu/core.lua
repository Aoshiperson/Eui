-- MobileMenu :: core.lua

local isMobile = false
if type(IsAndroidClient) == "function" then
  local ok, mobile = pcall(IsAndroidClient)
  if ok and mobile and mobile ~= 0 then
    isMobile = true
  end
end

if not isMobile then return end

MobileMenu = {}
local M = MobileMenu

local strings = {
  enUS = {
    QUICK_MENU = "Quick Menu",
    ACTIONS = "Actions",
    GAME_MENU = "Game",
    TARGETING = "TARGETING",
    MOVEMENT_DISPLAY = "MOVEMENT & DISPLAY",
    CATEGORY_CHARACTER = "CHARACTER",
    CATEGORY_ADVENTURE = "ADVENTURE",
    CATEGORY_SOCIAL_SYSTEM = "SOCIAL & SYSTEM",
    ON = "ON",
    CHARACTER = "Character",
    SPELLBOOK = "Spellbook",
    PROFESSIONS = "Professions",
    TALENTS = "Talents",
    QUEST_LOG = "Quest Log",
    SOCIAL = "Social",
    GROUP_FINDER = "Group Finder",
    WORLD_MAP = "World Map",
    BAGS = "Bags",
    MAIN_MENU = "Main Menu",
    HELP = "Help",
  },
  zhCN = {
    QUICK_MENU = "快捷菜单",
    ACTIONS = "动作",
    GAME_MENU = "游戏",
    TARGETING = "目标",
    MOVEMENT_DISPLAY = "移动与显示",
    CATEGORY_CHARACTER = "角色",
    CATEGORY_ADVENTURE = "冒险",
    CATEGORY_SOCIAL_SYSTEM = "社交与系统",
    ON = "开启",
    CHARACTER = "角色",
    SPELLBOOK = "法术书",
    PROFESSIONS = "专业技能",
    TALENTS = "天赋",
    QUEST_LOG = "任务日志",
    SOCIAL = "社交",
    GROUP_FINDER = "队伍查找器",
    WORLD_MAP = "世界地图",
    BAGS = "背包",
    MAIN_MENU = "主菜单",
    HELP = "帮助",
  },
}

local locale = "enUS"
if type(GetLocale) == "function" then
  local ok, value = pcall(GetLocale)
  if ok and strings[value] then locale = value end
end

function M.L(key)
  return strings[locale][key] or strings.enUS[key] or key
end
