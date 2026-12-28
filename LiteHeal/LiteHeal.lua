-- LiteHeal.lua :: Emberveil 1.12 / Android & PC

-- ============================================================================
-- 1. 常量与配置（独立配置文件 Config.lua，通过 LiteHealConfig 传入）
-- ============================================================================

local IS_MOBILE_CLIENT    = IsAndroidClient()
local ADDON_TEXTURE_DIR   = "Interface\\AddOns\\LiteHeal\\Textures\\"
local SOLID_WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local BLIZZARD_ICON_DIR   = "Interface\\Icons\\"
local FEAR_WARD_ICON_KEY  = "spell_holy_excorcism"
local RAID_MARKER_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local CFG = LiteHealConfig or {}
local DEFAULT_FONT_PATH            = CFG.DEFAULT_FONT_PATH or "Fonts\\FRIZQT__.TTF"
local UI_SCALE                     = CFG.UI_SCALE or 1.0
local FONT_CONFIG                  = CFG.FONT_CONFIG or {}
local CELL_WIDTH                   = CFG.CELL_WIDTH or 70
local HEALTH_BAR_HEIGHT            = CFG.HEALTH_BAR_HEIGHT or 38
local RAID_POWER_BAR_HEIGHT        = CFG.RAID_POWER_BAR_HEIGHT or 4
local PARTY_POWER_BAR_HEIGHT       = CFG.PARTY_POWER_BAR_HEIGHT or 5
local GROUP_TITLE_HEIGHT           = CFG.GROUP_TITLE_HEIGHT or 14
local CELL_BORDER_PADDING          = CFG.CELL_BORDER_PADDING or 2
local PARTY_PET_GAP_X              = CFG.PARTY_PET_GAP_X or 2
local PET_HEIGHT_SCALE             = CFG.PET_HEIGHT_SCALE or 0.5
local NAME_INSET_X                 = CFG.NAME_INSET_X or 3
local NAME_INSET_Y                 = CFG.NAME_INSET_Y or -3
local AURA_ICON_SIZE               = CFG.AURA_ICON_SIZE or 11
local DISPEL_ICON_SIZE             = CFG.DISPEL_ICON_SIZE or 14
local RAID_MARKER_ICON_SIZE        = CFG.RAID_MARKER_ICON_SIZE or 10
local RAID_MARKER_ALPHA            = CFG.RAID_MARKER_ALPHA or 0.65
local DEFAULT_FRAME_X              = CFG.DEFAULT_FRAME_X or 400
local DEFAULT_FRAME_Y              = CFG.DEFAULT_FRAME_Y or -250
local DRAG_HANDLE_WIDTH            = CFG.DRAG_HANDLE_WIDTH or 160
local DRAG_HANDLE_HEIGHT           = CFG.DRAG_HANDLE_HEIGHT or 24
local AUTO_HIDE_MOBILE_RAID_FRAMES = CFG.AUTO_HIDE_MOBILE_RAID_FRAMES

local MAX_DISPLAYED_DEBUFFS        = CFG.MAX_DISPLAYED_DEBUFFS or 5
local MAX_DISPLAYED_BUFFS          = CFG.MAX_DISPLAYED_BUFFS or 6
local MAX_DISPEL_ICONS             = CFG.MAX_DISPEL_ICONS or 3
local MAX_SCAN_BUFFS               = CFG.MAX_SCAN_BUFFS or 32
local MAX_SCAN_DEBUFFS             = CFG.MAX_SCAN_DEBUFFS or 16
local OUT_OF_RANGE_ALPHA           = CFG.OUT_OF_RANGE_ALPHA or 0.45
local CAST_TARGET_WINDOW_SEC       = CFG.CAST_TARGET_WINDOW_SEC or 0.5
local HOT_TIMER_INTERVAL_SEC       = CFG.HOT_TIMER_INTERVAL_SEC or 0.2
local ROSTER_POLL_INTERVAL_SEC     = CFG.ROSTER_POLL_INTERVAL_SEC or 0.5
local ROSTER_POLL_BATCH_SIZE       = CFG.ROSTER_POLL_BATCH_SIZE or 4
local FALLBACK_FRAME_DT            = CFG.FALLBACK_FRAME_DT or 0.016

local COLOR_GRAY                   = CFG.COLOR_GRAY or { 0.5, 0.5, 0.5 }
local COLOR_GREEN                  = CFG.COLOR_GREEN or { 0, 1, 0 }
local COLOR_MY_HEAL_PREDICT        = CFG.COLOR_MY_HEAL_PREDICT or { 11 / 255, 136 / 255, 105 / 255, 1 }
local COLOR_OTHER_HEAL_PREDICT     = CFG.COLOR_OTHER_HEAL_PREDICT or { 21 / 255, 89 / 255, 72 / 255, 1 }
local COLOR_OVERHEAL_PREDICT       = CFG.COLOR_OVERHEAL_PREDICT or { 0.85, 0.15, 0.15, 0.75 }
local COLOR_DRAG_HANDLE            = CFG.COLOR_DRAG_HANDLE or { 0.15, 0.75, 0.25, 0.75 }
local COLOR_GROUP_TITLE            = CFG.COLOR_GROUP_TITLE or { 1, 0.82, 0, 1 }
local COLOR_HEALTH_DEFICIT         = CFG.COLOR_HEALTH_DEFICIT or { 0, 1, 0, 1 }
local COLOR_HOVER_HIGHLIGHT        = CFG.COLOR_HOVER_HIGHLIGHT or { 1, 0.82, 0.1, 0.30 }
local COLOR_HOVER_BORDER           = CFG.COLOR_HOVER_BORDER or { 1, 0.92, 0.4, 0.90 }

-- ============================================================================
-- 2. 本地化文本与输出辅助
-- ============================================================================

local CLIENT_LOCALE = (type(GetLocale) == "function" and GetLocale() == "zhCN") and "zhCN" or "enUS"

local LOCALE_STRINGS = CLIENT_LOCALE == "zhCN" and {
  GROUP       = "小队 %d",
  MOVER       = "团队框架（拖动移动）",
  LOCKED      = "团队框架已锁定。",
  UNLOCKED    = "已解锁，拖动绿色把手后输入 /lh lock 锁定。",
  PARTY_ON    = "小队样式已开启。",
  PARTY_OFF   = "小队样式已关闭。",
  TITLES_ON   = "小队标题已开启。",
  TITLES_OFF  = "小队标题已关闭。",
  BORDER_ON   = "小队边框已开启。",
  BORDER_OFF  = "小队边框已关闭。",
  TEST_ON     = "已开启 40 人模拟测试。",
  PREVIEW_ON  = "预览模式已开启。",
  PREVIEW_OFF = "预览模式已关闭。",
  OFFLINE     = "离线",
  DEAD        = "死亡",
  HELP        = "/lh lock | /lh party | /lh titles | /lh border | /lh test",
} or {
  GROUP       = "Group %d",
  MOVER       = "Raid Frames (Drag)",
  LOCKED      = "Locked.",
  UNLOCKED    = "Unlocked. Drag green handle, then /lh lock.",
  PARTY_ON    = "Party frames on.",
  PARTY_OFF   = "Party frames off.",
  TITLES_ON   = "Titles on.",
  TITLES_OFF  = "Titles off.",
  BORDER_ON   = "Borders on.",
  BORDER_OFF  = "Borders off.",
  TEST_ON     = "40-man test mode on.",
  PREVIEW_ON  = "Preview on.",
  PREVIEW_OFF = "Preview off.",
  OFFLINE     = "Offline",
  DEAD        = "Dead",
  HELP        = "/lh lock | /lh party | /lh titles | /lh border | /lh test",
}

local function PrintMessage(message)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cff55ccffLiteHeal:|r " .. tostring(message or ""))
  end
end

local function PrintError(message)
  PrintMessage("|cffff5555" .. tostring(message) .. "|r")
end

-- ============================================================================
-- 3. 静态查找表（职业、能量、驱散、HoT、距离法术、测试数据）
-- ============================================================================

local CLASS_COLORS = {
  WARRIOR = { 0.78, 0.61, 0.43 },
  PALADIN = { 0.96, 0.55, 0.73 },
  HUNTER  = { 0.67, 0.83, 0.45 },
  ROGUE   = { 1.00, 0.96, 0.41 },
  PRIEST  = { 1.00, 1.00, 1.00 },
  SHAMAN  = { 0.00, 0.44, 0.87 },
  MAGE    = { 0.25, 0.78, 0.92 },
  WARLOCK = { 0.53, 0.53, 0.93 },
  DRUID   = { 1.00, 0.49, 0.04 },
}

local POWER_COLORS = {
  [0] = { 0, 0, 1 },
  [1] = { 1, 0, 0 },
  [2] = { 1, 0.5, 0.25 },
  [3] = { 1, 1, 0 },
  [4] = { 0, 1, 1 },
}

local DEBUFF_TYPE_COLORS = {
  Magic   = { 0.2, 0.6, 1 },
  Curse   = { 0.6, 0, 1 },
  Poison  = { 0, 0.6, 0 },
  Disease = { 0.6, 0.4, 0 },
  none    = { 0.8, 0, 0 },
}

local DISPEL_ICON_COORDS = {
  Curse   = { 162 / 256, 183 / 256, 83 / 128, 104 / 128 },
  Magic   = { 162 / 256, 183 / 256, 106 / 128, 127 / 128 },
  Disease = { 139 / 256, 160 / 256, 106 / 128, 127 / 128 },
  Poison  = { 185 / 256, 206 / 256, 37 / 128, 58 / 128 },
}

-- 团队标记图标纹理坐标（1星星 2大饼 3菱形 4三角 5月亮 6方块 7叉叉 8骷髅）
local RAID_MARKER_COORDS = {
  [1] = { 0.00, 0.25, 0.00, 0.25 },
  [2] = { 0.25, 0.50, 0.00, 0.25 },
  [3] = { 0.50, 0.75, 0.00, 0.25 },
  [4] = { 0.75, 1.00, 0.00, 0.25 },
  [5] = { 0.00, 0.25, 0.25, 0.50 },
  [6] = { 0.25, 0.50, 0.25, 0.50 },
  [7] = { 0.50, 0.75, 0.25, 0.50 },
  [8] = { 0.75, 1.00, 0.25, 0.50 },
}

local CLASS_DISPEL_TYPES = {
  PRIEST  = { Magic = true, Disease = true },
  PALADIN = { Magic = true, Poison = true, Disease = true },
  DRUID   = { Curse = true, Poison = true },
  MAGE    = { Curse = true },
  SHAMAN  = { Poison = true, Disease = true },
}

local CLASS_RAID_BUFFS = {
  PRIEST = {
    spell_holy_wordfortitude            = 1,
    spell_holy_prayeroffortitude        = 1,
    spell_holy_divinespirit             = 1,
    spell_holy_prayerofspirit           = 1,
    spell_shadow_antishadow             = 1,
    spell_holy_prayerofshadowprotection = 1,
  },
  MAGE = {
    spell_holy_magicalsentry   = 1,
    spell_holy_arcaneintellect = 1,
  },
  DRUID = {
    spell_nature_regeneration  = 1,
    spell_nature_giftofthewild = 1,
    spell_nature_thorns        = 1,
  },
  PALADIN = {
    spell_holy_fistofjustice              = 1,
    spell_holy_greaterblessingofkings     = 1,
    spell_magic_magearmor                 = 1,
    spell_magic_greaterblessingofkings    = 1,
    spell_holy_sealofwisdom               = 1,
    spell_holy_greaterblessingofwisdom    = 1,
    spell_holy_sealofsalvation            = 1,
    spell_holy_greaterblessingofsalvation = 1,
    spell_holy_prayerofhealing02          = 1,
    spell_holy_greaterblessingoflight     = 1,
    spell_nature_lightningshield          = 1,
    spell_holy_greaterblessingofsanctuary = 1,
  },
  WARRIOR = {
    ability_warrior_battleshout = 1,
  },
}

local TRACKED_HOT_ICONS = {
  spell_nature_rejuvenation  = true, -- 回春术
  spell_holy_renew           = true, -- 恢复
  spell_nature_resistnature  = true, -- 愈合
  spell_holy_powerwordshield = true, -- 真言术：盾
}

-- 40码治疗距离探测法术（按职业匹配）
local RANGE_CHECK_SPELLS = CLIENT_LOCALE == "zhCN" and {
  PRIEST  = { "次级治疗术", "治疗术", "快速治疗", "恢复" },
  DRUID   = { "治疗之触", "回春术", "愈合" },
  PALADIN = { "圣光术", "圣光闪现" },
  SHAMAN  = { "治疗波", "次级治疗波" },
} or {
  PRIEST  = { "Lesser Heal", "Heal", "Flash Heal", "Renew" },
  DRUID   = { "Healing Touch", "Rejuvenation", "Regrowth" },
  PALADIN = { "Holy Light", "Flash of Light" },
  SHAMAN  = { "Healing Wave", "Lesser Healing Wave" },
}

local TEST_CLASS_LIST = {
  "WARRIOR", "MAGE", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PRIEST", "WARLOCK", "PALADIN",
}

local TEST_PLAYER_NAMES = {
  "Aldric", "Brenna", "Cael", "Doran", "Elwin", "Fenna",
  "Garrick", "Hesta", "Ilyas", "Jorund", "Kaela", "Lothar",
  "Mirelle", "Orla", "Rowan", "Sylvara", "Ulric", "Zelda",
}

local TEST_DEBUFF_SAMPLES = {
  { texture = BLIZZARD_ICON_DIR .. "Spell_Shadow_ShadowWordPain", dispelType = "Magic" },
  { texture = BLIZZARD_ICON_DIR .. "Spell_Shadow_CurseOfSargeras", dispelType = "Curse" },
  { texture = BLIZZARD_ICON_DIR .. "Spell_Nature_CorrosiveBreath", dispelType = "Poison" },
  { texture = BLIZZARD_ICON_DIR .. "Spell_Shadow_CallofBone", dispelType = "Disease" },
  { texture = BLIZZARD_ICON_DIR .. "Ability_Gouge" },
}

local TEST_HOT_SAMPLES = {
  { texture = BLIZZARD_ICON_DIR .. "Spell_Nature_Rejuvenation", duration = 12 },
  { texture = BLIZZARD_ICON_DIR .. "Spell_Holy_Renew", duration = 15 },
  { texture = BLIZZARD_ICON_DIR .. "Spell_Nature_ResistNature", duration = 21 },
}

-- ============================================================================
-- 4. 运行时状态与通用工具
-- ============================================================================

local addonState = {
  -- UI 容器与格子池
  raidRoot          = nil,
  partyRoot         = nil,
  dragHandle        = nil,
  hiddenFrameHolder = nil,
  unitMenuDropdown  = nil,
  raidCells         = {},
  partyCells        = {},
  partyPetCells     = {},
  raidGroups        = {},
  activeCells       = {},
  cellByUnit        = {},

  -- 开关与运行状态
  shownCellCount     = 0,
  needsRosterRefresh = true,
  pollCursor         = 1,
  inCombat           = false,
  playerClass        = nil,
  showGroupTitles    = true,
  showGroupBorders   = false,
  showPartyFrames    = true,
  isUnlocked         = false,
  isPreviewMode      = false,
  testRosterData     = nil,

  -- 法术、HoT 与治疗预估缓存
  knownSpells           = {},
  rangeCheckSpell       = nil,
  activeHotList         = {},
  pendingCastTarget     = nil,
  pendingCastTargetTime = -999,
  incomingHeals         = {},
  learnedHealAmounts    = {},
  lastHealSpellName     = nil,
  hasCombatLog          = false,

  -- 复用的临时表（减少 GC）
  scratchDebuffs        = {},
  scratchOrderedDebuffs = {},
  scratchSeenIcons      = {},
  scratchFlaggedDispels = {},
}

local function ClearTable(targetTable)
  for key in pairs(targetTable) do
    targetTable[key] = nil
  end
end

local function ExtractIconKey(texturePath)
  if type(texturePath) ~= "string" or texturePath == "" then return nil end
  local key = string.lower(texturePath)
  key = string.gsub(key, "^.*[\\/]", "")
  key = string.gsub(key, "%.[a-z0-9]+$", "")
  return string.gsub(key, "_tex$", "")
end

local function ReadUnitAura(unitId, auraIndex, filter)
  if type(UnitAura) ~= "function" then return nil end
  local ok, name, _, texture, count, dispelType, duration, expirationTime, caster =
    pcall(UnitAura, unitId, auraIndex, filter)
  if ok and (name or texture) then
    return texture, tonumber(count) or 0, dispelType, duration, expirationTime, caster
  end
  return nil
end

-- ============================================================================
-- 5. 法术、距离与目标判定
-- ============================================================================

local function RebuildSpellBook()
  ClearTable(addonState.knownSpells)
  addonState.rangeCheckSpell = nil

  if type(GetNumSpellTabs) ~= "function" then return end

  local tabIndex
  for tabIndex = 1, (GetNumSpellTabs() or 0) do
    local _, _, offset, spellCount = GetSpellTabInfo(tabIndex)
    if offset and spellCount then
      local spellIndex
      for spellIndex = offset + 1, offset + spellCount do
        local spellName = GetSpellName(spellIndex, "spell")
        if type(spellName) == "string" and spellName ~= "" then
          addonState.knownSpells[string.lower(spellName)] = GetSpellTexture(spellIndex, "spell")
        end
      end
    end
  end

  local candidateSpells = addonState.playerClass and RANGE_CHECK_SPELLS[addonState.playerClass]
  if candidateSpells then
    local i
    for i = 1, table.getn(candidateSpells) do
      if addonState.knownSpells[string.lower(candidateSpells[i])] then
        addonState.rangeCheckSpell = candidateSpells[i]
        break
      end
    end
  end
end

local function IsUnitInHealRange(unitId)
  if not unitId or UnitIsUnit(unitId, "player") then return true end
  if type(UnitIsVisible) == "function" and not UnitIsVisible(unitId) then return false end

  if addonState.rangeCheckSpell and type(IsSpellInRange) == "function" then
    local ok, inRange = pcall(IsSpellInRange, addonState.rangeCheckSpell, unitId)
    if ok and (inRange == 1 or inRange == 0) then
      return inRange == 1
    end
  end

  if type(CheckInteractDistance) == "function" then
    local ok, inRange = pcall(CheckInteractDistance, unitId, 4)
    if ok and inRange ~= nil then
      return inRange and inRange ~= 0
    end
  end

  return true
end

local function ResolveCastTarget(explicitTarget)
  if type(explicitTarget) == "string" and explicitTarget ~= "" then
    return explicitTarget
  end
  if addonState.pendingCastTarget
    and (GetTime() - addonState.pendingCastTargetTime) <= CAST_TARGET_WINDOW_SEC then
    return addonState.pendingCastTarget
  end
  if UnitExists("mouseover") and UnitCanAssist("player", "mouseover") then
    local mouseoverName = UnitName("mouseover")
    if mouseoverName and mouseoverName ~= "" then return mouseoverName end
  end
  if UnitExists("target") and UnitCanAssist("player", "target") then
    local targetName = UnitName("target")
    if targetName and targetName ~= "" then return targetName end
  end
  return UnitName("player")
end

-- ============================================================================
-- 6. HoT 追踪与治疗预估
-- ============================================================================

local function CollectLiveHots(unitId, outputList)
  local count = 0
  local auraIndex
  for auraIndex = 1, MAX_SCAN_BUFFS do
    local texture, stackCount, _, duration, expirationTime, caster = ReadUnitAura(unitId, auraIndex, "HELPFUL")
    if not texture then break end
    local iconKey = ExtractIconKey(texture)
    if iconKey and TRACKED_HOT_ICONS[iconKey] then
      local liveTimer = nil
      if caster == "player" and duration and duration > 0 and expirationTime and expirationTime > 0 then
        liveTimer = {
          start    = expirationTime - duration,
          duration = duration,
        }
      end
      count = count + 1
      outputList[count] = {
        texture    = texture,
        stackCount = stackCount,
        liveTimer  = liveTimer,
      }
    end
  end
  return count
end

local function UpdateHealPredictions()
  local now = GetTime()
  local i
  for i = 1, addonState.shownCellCount do
    local cell = addonState.activeCells[i]
    local myHealAmount, otherHealAmount = 0, 0

    if cell.fakeUnit and cell.fakeUnit.isConnected and not cell.fakeUnit.isDead then
      myHealAmount = cell.fakeUnit.myHealPredict
      otherHealAmount = cell.fakeUnit.otherHealPredict
    elseif cell.unit then
      local unitName = UnitName(cell.unit)
      local healEntry = unitName and addonState.incomingHeals[unitName]
      if healEntry and healEntry.expiresAt > now and not UnitIsDeadOrGhost(cell.unit) then
        myHealAmount = healEntry.amount
      end
    end

    local barWidth = cell.width - CELL_BORDER_PADDING
    local maxHealth = cell.maxHealth or 1
    local currentWidth = barWidth * math.min(1, math.max(0, (cell.currentHealth or 0) / maxHealth))

    local rawMyWidth = (myHealAmount > 0) and (barWidth * (myHealAmount / maxHealth)) or 0
    local myHealWidth = math.min(barWidth - currentWidth, rawMyWidth)
    local overhealWidth = math.max(0, rawMyWidth - myHealWidth)
    local otherHealWidth = (otherHealAmount > 0) and (barWidth * (otherHealAmount / maxHealth)) or 0
    local otherStart = currentWidth + rawMyWidth

    if myHealWidth > 0 then
      cell.myHealBar:ClearAllPoints()
      cell.myHealBar:SetPoint("TOPLEFT", cell.healthFrame, "TOPLEFT", currentWidth, 0)
      cell.myHealBar:SetPoint("BOTTOMRIGHT", cell.healthFrame, "BOTTOMLEFT", currentWidth + myHealWidth, 0)
      cell.myHealBar:Show()
    else
      cell.myHealBar:Hide()
    end

    if overhealWidth > 0 then
      cell.overhealBar:ClearAllPoints()
      cell.overhealBar:SetPoint("TOPLEFT", cell.healthFrame, "TOPLEFT", barWidth, 0)
      cell.overhealBar:SetPoint("BOTTOMRIGHT", cell.healthFrame, "BOTTOMLEFT", barWidth + overhealWidth, 0)
      cell.overhealBar:Show()
    else
      cell.overhealBar:Hide()
    end

    if otherHealWidth > 0 then
      cell.otherHealBar:ClearAllPoints()
      cell.otherHealBar:SetPoint("TOPLEFT", cell.healthFrame, "TOPLEFT", otherStart, 0)
      cell.otherHealBar:SetPoint("BOTTOMRIGHT", cell.healthFrame, "BOTTOMLEFT", otherStart + otherHealWidth, 0)
      cell.otherHealBar:Show()
    else
      cell.otherHealBar:Hide()
    end
  end
end

local function BeginHealCast(spellName, castTimeMs, explicitTarget)
  if type(spellName) ~= "string" or spellName == "" then return end
  local now = GetTime()
  local targetName = ResolveCastTarget(explicitTarget)

  if type(explicitTarget) == "string" and explicitTarget ~= "" then
    addonState.pendingCastTarget = targetName
    addonState.pendingCastTargetTime = now
  end

  addonState.lastHealSpellName = spellName
  local estimatedAmount = addonState.learnedHealAmounts[spellName]
  if estimatedAmount and castTimeMs and castTimeMs > 0 and targetName then
    addonState.incomingHeals[targetName] = {
      amount    = estimatedAmount,
      expiresAt = now + castTimeMs / 1000,
    }
    UpdateHealPredictions()
  end
end

local function FinishHealCast()
  addonState.pendingCastTarget = nil
  if next(addonState.incomingHeals) then
    ClearTable(addonState.incomingHeals)
    UpdateHealPredictions()
  end
end

-- ============================================================================
-- 7. 单元格 UI 构建与绘制
-- ============================================================================

local function CreateTextureLayer(parent, drawLayer, texturePath, texCoord)
  local texture = parent:CreateTexture(nil, drawLayer)
  texture:SetTexture(texturePath)
  if texCoord then
    texture:SetTexCoord(texCoord[1], texCoord[2], texCoord[3], texCoord[4])
  end
  return texture
end

local function CreateFontLabel(parent, fontKeyOrSize, justifyH)
  local cfg = type(fontKeyOrSize) == "string" and FONT_CONFIG[fontKeyOrSize] or nil
  local fontPath = (cfg and cfg.path) or DEFAULT_FONT_PATH
  local fontSize = (cfg and cfg.size) or (type(fontKeyOrSize) == "number" and fontKeyOrSize) or 10
  local fontFlags = (cfg and cfg.flags) or ""

  local fontString = parent:CreateFontString(nil, "OVERLAY")
  fontString:SetFont(fontPath, fontSize, fontFlags)
  if justifyH then fontString:SetJustifyH(justifyH) end
  if fontKeyOrSize == "auraTimer" or fontKeyOrSize == "unitName" then
    fontString:SetShadowColor(0, 0, 0, 0)
    fontString:SetShadowOffset(0, 0)
  else
    fontString:SetShadowColor(0, 0, 0, 0.9)
    fontString:SetShadowOffset(1, -1)
  end
  return fontString
end

local function ShowUnitContextMenu(cell)
  if not cell.fakeUnit and (cell.unit == "player" or string.find(cell.unit, "^party%d")) then
    local nativeDropdownMap = {
      player = "PlayerFrameDropDown",
      party1 = "PartyMemberFrame1DropDown",
      party2 = "PartyMemberFrame2DropDown",
      party3 = "PartyMemberFrame3DropDown",
      party4 = "PartyMemberFrame4DropDown",
    }
    local dropdownName = nativeDropdownMap[cell.unit]
    local dropdown = getglobal and getglobal(dropdownName) or (_G and _G[dropdownName])
    if dropdown and ToggleDropDownMenu then
      pcall(ToggleDropDownMenu, 1, nil, dropdown, "cursor")
    end
    return
  end

  if addonState.unitMenuDropdown == nil then
    local ok, dropdown = pcall(CreateFrame, "Frame", "LiteHealDropDown", UIParent, "UIDropDownMenuTemplate")
    if ok and dropdown and UIDropDownMenu_Initialize then
      UIDropDownMenu_Initialize(dropdown, function()
        if UnitPopup_ShowMenu and dropdown.unit then
          local menuType = UnitIsUnit(dropdown.unit, "player") and "SELF"
            or (string.find(dropdown.unit, "^party%d") and "PARTY" or "RAID")
          pcall(UnitPopup_ShowMenu, dropdown, menuType, dropdown.unit, dropdown.name, dropdown.id)
        end
      end, "MENU")
      addonState.unitMenuDropdown = dropdown
    else
      addonState.unitMenuDropdown = false
    end
  end

  if addonState.unitMenuDropdown and ToggleDropDownMenu then
    addonState.unitMenuDropdown.unit = cell.unit
    addonState.unitMenuDropdown.name = cell.fakeUnit and cell.fakeUnit.name or UnitName(cell.unit)
    addonState.unitMenuDropdown.id   = cell.raidIndex
    pcall(ToggleDropDownMenu, 1, nil, addonState.unitMenuDropdown, "cursor")
  end
end

local function SetCellHeight(cell, healthHeight, powerBarHeight)
  local cellHeight = CELL_BORDER_PADDING + healthHeight + powerBarHeight
  if cell.height == cellHeight and cell.powerBarHeight == powerBarHeight then return end
  cell.height = cellHeight
  cell.powerBarHeight = powerBarHeight
  cell:SetHeight(cellHeight)
  cell.healthFrame:SetHeight(healthHeight)
  cell.powerFrame:SetHeight(powerBarHeight)
  cell.overlayFrame:SetHeight(cellHeight)
  cell.statusText:ClearAllPoints()
  cell.statusText:SetPoint("BOTTOM", cell.overlayFrame, "BOTTOM", -6, cellHeight / 3)
end

local function CreateUnitCell(cellIndex, cellPool, parentFrame, namePrefix, powerBarHeight)
  local cellHeight = CELL_BORDER_PADDING + HEALTH_BAR_HEIGHT + powerBarHeight
  local cell = CreateFrame("Button", namePrefix .. cellIndex, parentFrame)
  cell.width = CELL_WIDTH
  cell.height = cellHeight
  cell.powerBarHeight = powerBarHeight
  cell:SetWidth(CELL_WIDTH)
  cell:SetHeight(cellHeight)

  CreateTextureLayer(cell, "BACKGROUND", ADDON_TEXTURE_DIR .. "bar-hp-bg", { 0, 1, 0, 34 / 64 }):SetAllPoints(cell)

  -- 生命条与治疗预估
  cell.healthFrame = CreateFrame("Frame", nil, cell)
  cell.healthFrame:SetWidth(CELL_WIDTH - CELL_BORDER_PADDING)
  cell.healthFrame:SetHeight(HEALTH_BAR_HEIGHT)
  cell.healthFrame:SetPoint("TOPLEFT", cell, "TOPLEFT", 1, -1)

  cell.healthFill = CreateTextureLayer(cell.healthFrame, "ARTWORK", ADDON_TEXTURE_DIR .. "Raid-Bar-Hp-Fill.blp")

  cell.myHealBar = CreateTextureLayer(cell.healthFrame, "OVERLAY", ADDON_TEXTURE_DIR .. "bar-hp-fill")
  cell.myHealBar:SetVertexColor(
    COLOR_MY_HEAL_PREDICT[1], COLOR_MY_HEAL_PREDICT[2], COLOR_MY_HEAL_PREDICT[3], COLOR_MY_HEAL_PREDICT[4]
  )
  cell.myHealBar:Hide()

  cell.otherHealBar = CreateTextureLayer(cell.healthFrame, "OVERLAY", ADDON_TEXTURE_DIR .. "bar-hp-fill")
  cell.otherHealBar:SetVertexColor(
    COLOR_OTHER_HEAL_PREDICT[1], COLOR_OTHER_HEAL_PREDICT[2], COLOR_OTHER_HEAL_PREDICT[3], COLOR_OTHER_HEAL_PREDICT[4]
  )
  cell.otherHealBar:Hide()

  cell.overhealBar = CreateTextureLayer(cell.healthFrame, "OVERLAY", ADDON_TEXTURE_DIR .. "bar-hp-fill")
  cell.overhealBar:SetVertexColor(
    COLOR_OVERHEAL_PREDICT[1], COLOR_OVERHEAL_PREDICT[2], COLOR_OVERHEAL_PREDICT[3], COLOR_OVERHEAL_PREDICT[4]
  )
  cell.overhealBar:Hide()

  -- 能量条
  cell.powerFrame = CreateFrame("Frame", nil, cell)
  cell.powerFrame:SetWidth(CELL_WIDTH - CELL_BORDER_PADDING)
  cell.powerFrame:SetHeight(powerBarHeight)
  cell.powerFrame:SetPoint("TOPLEFT", cell.healthFrame, "BOTTOMLEFT", 0, 0)
  CreateTextureLayer(cell.powerFrame, "BACKGROUND", ADDON_TEXTURE_DIR .. "bar-resource-bg", { 0, 1, 0, 7 / 8 })
    :SetAllPoints(cell.powerFrame)
  cell.powerFill = CreateTextureLayer(cell.powerFrame, "ARTWORK", ADDON_TEXTURE_DIR .. "bar-resource-fill")

  -- 覆盖层（驱散高亮、选中框、文字、光环槽位）
  local overlayFrame = CreateFrame("Frame", nil, cell)
  overlayFrame:SetWidth(CELL_WIDTH)
  overlayFrame:SetHeight(cellHeight)
  overlayFrame:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
  overlayFrame:SetFrameLevel(cell:GetFrameLevel() + 3)
  cell.overlayFrame = overlayFrame

  cell.hoverHighlight = CreateTextureLayer(overlayFrame, "BACKGROUND", SOLID_WHITE_TEXTURE)
  cell.hoverHighlight:SetAllPoints(overlayFrame)
  cell.hoverHighlight:SetVertexColor(
    COLOR_HOVER_HIGHLIGHT[1], COLOR_HOVER_HIGHLIGHT[2], COLOR_HOVER_HIGHLIGHT[3], COLOR_HOVER_HIGHLIGHT[4]
  )
  cell.hoverHighlight:Hide()

  local hoverTop = CreateTextureLayer(overlayFrame, "BORDER", SOLID_WHITE_TEXTURE)
  hoverTop:SetHeight(1)
  hoverTop:SetPoint("TOPLEFT", overlayFrame, "TOPLEFT", 0, 0)
  hoverTop:SetPoint("TOPRIGHT", overlayFrame, "TOPRIGHT", 0, 0)

  local hoverBottom = CreateTextureLayer(overlayFrame, "BORDER", SOLID_WHITE_TEXTURE)
  hoverBottom:SetHeight(1)
  hoverBottom:SetPoint("BOTTOMLEFT", overlayFrame, "BOTTOMLEFT", 0, 0)
  hoverBottom:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", 0, 0)

  local hoverLeft = CreateTextureLayer(overlayFrame, "BORDER", SOLID_WHITE_TEXTURE)
  hoverLeft:SetWidth(1)
  hoverLeft:SetPoint("TOPLEFT", overlayFrame, "TOPLEFT", 0, 0)
  hoverLeft:SetPoint("BOTTOMLEFT", overlayFrame, "BOTTOMLEFT", 0, 0)

  local hoverRight = CreateTextureLayer(overlayFrame, "BORDER", SOLID_WHITE_TEXTURE)
  hoverRight:SetWidth(1)
  hoverRight:SetPoint("TOPRIGHT", overlayFrame, "TOPRIGHT", 0, 0)
  hoverRight:SetPoint("BOTTOMRIGHT", overlayFrame, "BOTTOMRIGHT", 0, 0)

  cell.hoverTextures = { cell.hoverHighlight, hoverTop, hoverBottom, hoverLeft, hoverRight }
  local hIdx
  for hIdx = 2, 5 do
    cell.hoverTextures[hIdx]:SetVertexColor(
      COLOR_HOVER_BORDER[1], COLOR_HOVER_BORDER[2], COLOR_HOVER_BORDER[3], COLOR_HOVER_BORDER[4]
    )
    cell.hoverTextures[hIdx]:Hide()
  end

  cell.dispelFill = CreateTextureLayer(overlayFrame, "BACKGROUND", ADDON_TEXTURE_DIR .. "dispel-fill")
  cell.dispelFill:SetAllPoints(overlayFrame)
  cell.dispelFill:Hide()

  cell.dispelGradient = CreateTextureLayer(overlayFrame, "BORDER", ADDON_TEXTURE_DIR .. "resource", { 0, 0.5, 1 / 64, 41 / 64 })
  cell.dispelGradient:SetAllPoints(overlayFrame)
  cell.dispelGradient:Hide()

  cell.dispelBorder = CreateTextureLayer(overlayFrame, "BORDER", ADDON_TEXTURE_DIR .. "raidframe", { 73 / 256, 143 / 256, 1 / 128, 35 / 128 })
  cell.dispelBorder:SetAllPoints(overlayFrame)
  cell.dispelBorder:Hide()

  cell.targetBorder = CreateTextureLayer(overlayFrame, "OVERLAY", ADDON_TEXTURE_DIR .. "raidframe", { 145 / 256, 215 / 256, 1 / 128, 35 / 128 })
  cell.targetBorder:SetAllPoints(overlayFrame)
  cell.targetBorder:Hide()

  cell.nameText = CreateFontLabel(overlayFrame, "unitName", "LEFT")
  cell.nameText:SetWidth(CELL_WIDTH - 6)
  cell.nameText:SetPoint("TOPLEFT", overlayFrame, "TOPLEFT", NAME_INSET_X, NAME_INSET_Y)

  cell.statusText = CreateFontLabel(overlayFrame, "unitStatus", "CENTER")
  cell.statusText:SetWidth(CELL_WIDTH - 6)
  cell.statusText:SetPoint("BOTTOM", overlayFrame, "BOTTOM", -6, cellHeight / 3)
  cell.statusText:Hide()

  -- 防护恐惧结界图标（常驻左中，裁边）
  cell.fearWardIcon = CreateTextureLayer(overlayFrame, "ARTWORK", nil, { 0.08, 0.92, 0.08, 0.92 })
  cell.fearWardIcon:SetWidth(AURA_ICON_SIZE)
  cell.fearWardIcon:SetHeight(AURA_ICON_SIZE)
  cell.fearWardIcon:Hide()

  -- 团队目标标记图标（右中）
  cell.raidMarkerIcon = CreateTextureLayer(overlayFrame, "OVERLAY", RAID_MARKER_TEXTURE)
  cell.raidMarkerIcon:SetAlpha(RAID_MARKER_ALPHA)
  cell.raidMarkerIcon:SetWidth(RAID_MARKER_ICON_SIZE)
  cell.raidMarkerIcon:SetHeight(RAID_MARKER_ICON_SIZE)
  cell.raidMarkerIcon:SetPoint("LEFT", overlayFrame, "LEFT", -3, 5)
  cell.raidMarkerIcon:Hide()

  cell.buffSlots = {}
  cell.debuffSlots = {}
  cell.dispelIcons = {}
  local i
  for i = 1, MAX_DISPEL_ICONS do
    local dispelIcon = CreateTextureLayer(overlayFrame, "ARTWORK", ADDON_TEXTURE_DIR .. "raidframe")
    dispelIcon:SetWidth(DISPEL_ICON_SIZE)
    dispelIcon:SetHeight(DISPEL_ICON_SIZE)
    dispelIcon:Hide()
    cell.dispelIcons[i] = dispelIcon
  end

  cell:EnableMouse(true)
  cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  cell:SetScript("OnClick", function(firstArg, secondArg)
    local mouseButton = (type(firstArg) == "string" and firstArg)
      or (type(secondArg) == "string" and secondArg)
      or arg1
    if not cell.unit or cell.fakeUnit then return end

    if SpellIsTargeting and SpellIsTargeting() then
      if mouseButton == "RightButton" then
        SpellStopTargeting()
      else
        SpellTargetUnit(cell.unit)
      end
    elseif mouseButton == "RightButton" then
      ShowUnitContextMenu(cell)
    elseif CursorHasItem and CursorHasItem() then
      DropItemOnUnit(cell.unit)
    else
      TargetUnit(cell.unit)
    end
  end)

  cell:SetScript("OnEnter", function()
    local i
    for i = 1, 5 do cell.hoverTextures[i]:Show() end
    if GameTooltip and cell.unit and not cell.fakeUnit then
      GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetUnit, GameTooltip, cell.unit)
      GameTooltip:Show()
    end
  end)

  cell:SetScript("OnLeave", function()
    local i
    for i = 1, 5 do cell.hoverTextures[i]:Hide() end
    if GameTooltip then GameTooltip:Hide() end
  end)

  cell:SetScript("OnHide", function()
    local i
    for i = 1, 5 do cell.hoverTextures[i]:Hide() end
  end)

  cell:Hide()
  cellPool[cellIndex] = cell
  return cell
end

local function UpdateStatusBarFill(fillTexture, maxWidth, currentValue, maxValue)
  if maxValue <= 0 or currentValue <= 0 then
    if fillTexture._cachedWidth ~= 0 then
      fillTexture._cachedWidth = 0
      fillTexture:Hide()
    end
    return
  end

  local fillWidth = maxWidth * math.min(1, currentValue / maxValue)
  if fillWidth <= 0 then
    if fillTexture._cachedWidth ~= 0 then
      fillTexture._cachedWidth = 0
      fillTexture:Hide()
    end
    return
  end

  if fillTexture._cachedWidth ~= fillWidth then
    fillTexture._cachedWidth = fillWidth
    fillTexture:ClearAllPoints()
    fillTexture:SetPoint("TOPLEFT", fillTexture:GetParent(), "TOPLEFT", 0, 0)
    fillTexture:SetPoint("BOTTOMRIGHT", fillTexture:GetParent(), "BOTTOMRIGHT", -(maxWidth - fillWidth), 0)
    fillTexture:Show()
  end
end

local function UpdateCellVitals(cell)
  local fake = cell.fakeUnit
  local health, maxHealth, isConnected, isDead, isOutOfRange
  local classToken, unitName, power, maxPower, powerType, isPlayerUnit

  if fake then
    health       = fake.health
    maxHealth    = fake.maxHealth
    isConnected  = fake.isConnected
    isDead       = fake.isDead
    isOutOfRange = fake.isOutOfRange
    classToken   = fake.class
    unitName     = fake.name
    power        = fake.power
    maxPower     = fake.maxPower
    powerType    = fake.powerType
    isPlayerUnit = true
  else
    local unitId = cell.unit
    health       = UnitHealth(unitId) or 0
    maxHealth    = UnitHealthMax(unitId) or 1
    isConnected  = UnitIsConnected(unitId) and true or false
    isDead       = isConnected and UnitIsDeadOrGhost(unitId) and true or false
    isPlayerUnit = UnitIsPlayer(unitId) and true or false
    if isPlayerUnit and not cell.cachedClass then
      local _, classFileName = UnitClass(unitId)
      cell.cachedClass = classFileName or false
    end
    classToken   = isPlayerUnit and (cell.cachedClass or nil) or nil
    unitName     = UnitName(unitId)
    power        = UnitMana(unitId) or 0
    maxPower     = UnitManaMax(unitId) or 1
    powerType    = tonumber(UnitPowerType(unitId)) or 0
    isOutOfRange = isConnected and not isDead and not IsUnitInHealRange(unitId)
  end

  if maxHealth <= 0 then maxHealth = 1 end
  if maxPower <= 0 then maxPower = 1 end

  cell.currentHealth = isDead and 0 or health
  cell.maxHealth = maxHealth

  UpdateStatusBarFill(cell.healthFill, CELL_WIDTH - CELL_BORDER_PADDING, cell.currentHealth, maxHealth)
  local healthColor = not isConnected and COLOR_GRAY
    or (isPlayerUnit and classToken and CLASS_COLORS[string.upper(classToken)])
    or COLOR_GREEN
  cell.healthFill:SetVertexColor(healthColor[1], healthColor[2], healthColor[3], 1)

  UpdateStatusBarFill(cell.powerFill, CELL_WIDTH - CELL_BORDER_PADDING, power, maxPower)
  local powerColor = POWER_COLORS[powerType] or COLOR_GRAY
  cell.powerFill:SetVertexColor(powerColor[1], powerColor[2], powerColor[3], 1)

  if cell.cachedName ~= unitName then
    cell.cachedName = unitName
    cell.nameText:SetText(unitName or "")
  end
  local nameBrightness = (isConnected and not isDead) and 1 or 0.5
  cell.nameText:SetTextColor(nameBrightness, nameBrightness, nameBrightness, 1)

  if not isConnected then
    cell.statusText:SetTextColor(COLOR_GRAY[1], COLOR_GRAY[2], COLOR_GRAY[3], 1)
    cell.statusText:SetText(LOCALE_STRINGS.OFFLINE)
    cell.statusText:Show()
  elseif isDead then
    cell.statusText:SetTextColor(COLOR_GRAY[1], COLOR_GRAY[2], COLOR_GRAY[3], 1)
    cell.statusText:SetText(LOCALE_STRINGS.DEAD)
    cell.statusText:Show()
  elseif maxHealth - health > 0 then
    cell.statusText:SetTextColor(
      COLOR_HEALTH_DEFICIT[1], COLOR_HEALTH_DEFICIT[2], COLOR_HEALTH_DEFICIT[3], COLOR_HEALTH_DEFICIT[4]
    )
    cell.statusText:SetText("-" .. (maxHealth - health))
    cell.statusText:Show()
  else
    cell.statusText:Hide()
  end

  cell:SetAlpha(isOutOfRange and OUT_OF_RANGE_ALPHA or 1)
end

local function PositionAuraSlot(cell, slotFrame, slotIndex, alignRight, iconSize, borderOffset)
  local col = math.mod(slotIndex - 1, 3)
  local row = math.floor((slotIndex - 1) / 3)
  local anchorPoint = alignRight and "BOTTOMRIGHT" or "BOTTOMLEFT"
  local offsetX = alignRight and (-3 - borderOffset - col * iconSize) or (3 + borderOffset + col * iconSize)
  local offsetY = 2 + cell.powerBarHeight + borderOffset + row * iconSize
  slotFrame:ClearAllPoints()
  slotFrame:SetPoint(anchorPoint, cell.overlayFrame, anchorPoint, offsetX, offsetY)
end

local function UpdateCellAuras(cell)
  -- Debuffs 与驱散提示
  local debuffCount = 0
  local playerDispels = addonState.playerClass and CLASS_DISPEL_TYPES[addonState.playerClass]
  local fake = cell.fakeUnit

  if fake then
    local i
    for i = 1, table.getn(fake.debuffs) do
      addonState.scratchDebuffs[i] = fake.debuffs[i]
    end
    debuffCount = table.getn(fake.debuffs)
  else
    local i
    for i = 1, MAX_SCAN_DEBUFFS do
      local texture, stackCount, dispelType = ReadUnitAura(cell.unit, i, "HARMFUL")
      if not texture then break end
      debuffCount = debuffCount + 1
      addonState.scratchDebuffs[debuffCount] = addonState.scratchDebuffs[debuffCount] or {}
      addonState.scratchDebuffs[debuffCount].texture = texture
      addonState.scratchDebuffs[debuffCount].stackCount = stackCount
      addonState.scratchDebuffs[debuffCount].dispelType =
        (type(dispelType) == "string" and dispelType ~= "") and dispelType or nil
    end
  end

  local flaggedDispels = addonState.scratchFlaggedDispels
  ClearTable(flaggedDispels)

  local highlightType, dispelShownCount, i = nil, 0, nil
  for i = 1, debuffCount do
    local dispelType = addonState.scratchDebuffs[i].dispelType
    if dispelType and DEBUFF_TYPE_COLORS[dispelType]
      and (fake or (playerDispels and playerDispels[dispelType])) then
      if playerDispels and playerDispels[dispelType] then
        highlightType = dispelType
        break
      end
      if not highlightType then highlightType = dispelType end
    end
  end

  if highlightType then
    local dispelColor = DEBUFF_TYPE_COLORS[highlightType]
    cell.dispelFill:SetVertexColor(dispelColor[1], dispelColor[2], dispelColor[3], 0.2)
    cell.dispelGradient:SetVertexColor(dispelColor[1], dispelColor[2], dispelColor[3], 1)
    cell.dispelBorder:SetVertexColor(dispelColor[1], dispelColor[2], dispelColor[3], 1)
    cell.dispelFill:Show()
    cell.dispelGradient:Show()
    cell.dispelBorder:Show()
  else
    cell.dispelFill:Hide()
    cell.dispelGradient:Hide()
    cell.dispelBorder:Hide()
  end
  local borderOffset = highlightType and 2 or 0

  for i = 1, debuffCount do
    local dispelType = addonState.scratchDebuffs[i].dispelType
    if dispelType and DISPEL_ICON_COORDS[dispelType] and not flaggedDispels[dispelType]
      and (fake or (playerDispels and playerDispels[dispelType]))
      and dispelShownCount < MAX_DISPEL_ICONS then
      dispelShownCount = dispelShownCount + 1
      flaggedDispels[dispelType] = true
      local dispelIcon = cell.dispelIcons[dispelShownCount]
      local texCoord = DISPEL_ICON_COORDS[dispelType]
      dispelIcon:SetTexCoord(texCoord[1], texCoord[2], texCoord[3], texCoord[4])
      dispelIcon:ClearAllPoints()
      dispelIcon:SetPoint("TOPRIGHT", cell.overlayFrame, "TOPRIGHT", -3 - (dispelShownCount - 1) * DISPEL_ICON_SIZE, -2)
      dispelIcon:Show()
    end
  end
  for i = dispelShownCount + 1, MAX_DISPEL_ICONS do
    cell.dispelIcons[i]:Hide()
  end

  local orderedCount, priorityRank = 0, nil
  for priorityRank = 1, 3 do
    for i = 1, debuffCount do
      local dispelType = addonState.scratchDebuffs[i].dispelType
      local rank = (dispelType and playerDispels and playerDispels[dispelType]) and 1 or (dispelType and 2 or 3)
      if rank == priorityRank and not (dispelType and flaggedDispels[dispelType]) then
        orderedCount = orderedCount + 1
        addonState.scratchOrderedDebuffs[orderedCount] = addonState.scratchDebuffs[i]
      end
    end
  end

  local shownDebuffCount = math.min(MAX_DISPLAYED_DEBUFFS, orderedCount)
  for i = 1, shownDebuffCount do
    local auraSlot = cell.debuffSlots[i]
    if not auraSlot then
      auraSlot = CreateFrame("Frame", nil, cell.overlayFrame)
      auraSlot:SetWidth(AURA_ICON_SIZE)
      auraSlot:SetHeight(AURA_ICON_SIZE)
      auraSlot.icon = CreateTextureLayer(auraSlot, "ARTWORK", nil)
      auraSlot.icon:SetAllPoints(auraSlot)
      auraSlot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      auraSlot.stackText = CreateFontLabel(auraSlot, "auraCount", "RIGHT")
      auraSlot.stackText:SetPoint("BOTTOMRIGHT", auraSlot, "BOTTOMRIGHT", 1, -1)
      cell.debuffSlots[i] = auraSlot
    end

    local debuffInfo = addonState.scratchOrderedDebuffs[i]
    PositionAuraSlot(cell, auraSlot, i, false, AURA_ICON_SIZE, borderOffset)
    auraSlot.icon:SetTexture(debuffInfo.texture)
    if debuffInfo.stackCount > 1 then
      auraSlot.stackText:SetText(debuffInfo.stackCount)
      auraSlot.stackText:Show()
    else
      auraSlot.stackText:Hide()
    end
    auraSlot:Show()
  end
  for i = shownDebuffCount + 1, table.getn(cell.debuffSlots) do
    cell.debuffSlots[i]:Hide()
  end

  -- HoTs 与脱战团队 Buff
  local hotCount = fake and table.getn(fake.hots)
    or (cell.unit and CollectLiveHots(cell.unit, addonState.activeHotList) or 0)
  local hotList = fake and fake.hots or addonState.activeHotList
  ClearTable(addonState.scratchSeenIcons)
  cell.hasActiveHot = nil

  local buffShownCount = 0
  for i = 1, math.min(MAX_DISPLAYED_BUFFS, hotCount) do
    buffShownCount = buffShownCount + 1
    local hotItem = hotList[i]
    local auraSlot = cell.buffSlots[buffShownCount]
    if not auraSlot then
      auraSlot = CreateFrame("Frame", nil, cell.overlayFrame)
      auraSlot:SetWidth(AURA_ICON_SIZE)
      auraSlot:SetHeight(AURA_ICON_SIZE)
      auraSlot.icon = CreateTextureLayer(auraSlot, "ARTWORK", nil)
      auraSlot.icon:SetAllPoints(auraSlot)
      auraSlot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      auraSlot.timerText = CreateFontLabel(auraSlot, "auraTimer", "CENTER")
      auraSlot.timerText:SetTextColor(1, 0, 0, 1) -- 例如亮黄色（R, G, B, 透明度）
      auraSlot.timerText:SetPoint("CENTER", auraSlot, "CENTER", 0, 0)
      auraSlot.stackText = CreateFontLabel(auraSlot, "auraCount", "RIGHT")
      auraSlot.stackText:SetPoint("BOTTOMRIGHT", auraSlot, "BOTTOMRIGHT", 1, -1)
      cell.buffSlots[buffShownCount] = auraSlot
    end

    PositionAuraSlot(cell, auraSlot, buffShownCount, true, AURA_ICON_SIZE, borderOffset)
    auraSlot.icon:SetTexture(hotItem.texture)
    local iconKey = ExtractIconKey(hotItem.texture)
    if iconKey then addonState.scratchSeenIcons[iconKey] = true end
    if hotItem.stackCount > 1 then
      auraSlot.stackText:SetText(hotItem.stackCount)
      auraSlot.stackText:Show()
    else
      auraSlot.stackText:Hide()
    end
    auraSlot.liveTimer = hotItem.liveTimer
    auraSlot.cachedSeconds = nil
    auraSlot.timerText:SetText("")
    auraSlot:Show()
    if hotItem.liveTimer then
      cell.hasActiveHot = true
    end
  end

  local fearWardTexture = nil
  if not fake and cell.unit then
    local scanRaidBuffs = not addonState.inCombat
    for i = 1, MAX_SCAN_BUFFS do
      local texture, stackCount = ReadUnitAura(cell.unit, i, "HELPFUL")
      if not texture then break end
      local iconKey = ExtractIconKey(texture)
      if iconKey == FEAR_WARD_ICON_KEY then
        fearWardTexture = texture
        if not scanRaidBuffs or buffShownCount >= MAX_DISPLAYED_BUFFS then break end
      elseif scanRaidBuffs and buffShownCount < MAX_DISPLAYED_BUFFS
        and iconKey and not addonState.scratchSeenIcons[iconKey] then
        addonState.scratchSeenIcons[iconKey] = true
        buffShownCount = buffShownCount + 1
        local auraSlot = cell.buffSlots[buffShownCount]
        if not auraSlot then
          auraSlot = CreateFrame("Frame", nil, cell.overlayFrame)
          auraSlot:SetWidth(AURA_ICON_SIZE)
          auraSlot:SetHeight(AURA_ICON_SIZE)
          auraSlot.icon = CreateTextureLayer(auraSlot, "ARTWORK", nil)
          auraSlot.icon:SetAllPoints(auraSlot)
          auraSlot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
          auraSlot.timerText = CreateFontLabel(auraSlot, "auraTimer", "CENTER")
          auraSlot.timerText:SetTextColor(1, 0, 0, 1)
          auraSlot.timerText:SetPoint("CENTER", auraSlot, "CENTER", 0, 0)
          auraSlot.stackText = CreateFontLabel(auraSlot, "auraCount", "RIGHT")
          auraSlot.stackText:SetPoint("BOTTOMRIGHT", auraSlot, "BOTTOMRIGHT", 1, -1)
          cell.buffSlots[buffShownCount] = auraSlot
        end

        PositionAuraSlot(cell, auraSlot, buffShownCount, true, AURA_ICON_SIZE, borderOffset)
        auraSlot.icon:SetTexture(texture)
        if stackCount > 1 then
          auraSlot.stackText:SetText(stackCount)
          auraSlot.stackText:Show()
        else
          auraSlot.stackText:Hide()
        end
        auraSlot.liveTimer = nil
        auraSlot.cachedSeconds = nil
        auraSlot.timerText:SetText("")
        auraSlot:Show()
      end
    end
  end

  if fearWardTexture then
    cell.fearWardIcon:ClearAllPoints()
    cell.fearWardIcon:SetPoint("LEFT", cell.overlayFrame, "LEFT", 3 + borderOffset, 0)
    cell.fearWardIcon:SetTexture(fearWardTexture)
    cell.fearWardIcon:Show()
  else
    cell.fearWardIcon:Hide()
  end

  for i = buffShownCount + 1, table.getn(cell.buffSlots) do
    cell.buffSlots[i]:Hide()
  end
end

local function UpdateCellRaidMarker(cell)
  local markerIndex = nil
  if cell.fakeUnit then
    markerIndex = cell.fakeUnit.raidMarker
  elseif cell.unit and type(GetRaidTargetIndex) == "function" then
    local ok, idx = pcall(GetRaidTargetIndex, cell.unit)
    if ok and idx then
      markerIndex = tonumber(idx)
    end
  end

  local coords = markerIndex and RAID_MARKER_COORDS[markerIndex]
  if coords then
    cell.raidMarkerIcon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    cell.raidMarkerIcon:Show()
  else
    cell.raidMarkerIcon:Hide()
  end
end

local function UpdateUnitCell(cell)
  UpdateCellVitals(cell)
  local isSelected = cell.fakeUnit and cell.fakeUnit.isSelected
    or (cell.unit and UnitIsUnit(cell.unit, "target"))
  if isSelected then
    cell.targetBorder:Show()
  else
    cell.targetBorder:Hide()
  end
  UpdateCellRaidMarker(cell)
  UpdateCellAuras(cell)
end

-- ============================================================================
-- 8. 花名册、布局与测试数据
-- ============================================================================

local function SetNativePartyHidden(shouldHide)
  if shouldHide and not addonState.hiddenFrameHolder then
    addonState.hiddenFrameHolder = CreateFrame("Frame", nil, UIParent)
    addonState.hiddenFrameHolder:Hide()
  end

  local i
  for i = 1, 4 do
    local partyFrame = getglobal and getglobal("PartyMemberFrame" .. i) or (_G and _G["PartyMemberFrame" .. i])
    if partyFrame then
      if shouldHide then
        if not partyFrame.lhHidden then
          partyFrame.lhHidden = true
          if partyFrame.UnregisterAllEvents then pcall(partyFrame.UnregisterAllEvents, partyFrame) end
        end
        if partyFrame:GetParent() ~= addonState.hiddenFrameHolder then
          pcall(partyFrame.SetParent, partyFrame, addonState.hiddenFrameHolder)
        end
        if partyFrame:IsShown() then pcall(partyFrame.Hide, partyFrame) end
      elseif partyFrame.lhHidden then
        partyFrame.lhHidden = nil
        if partyFrame:GetParent() == addonState.hiddenFrameHolder then
          pcall(partyFrame.SetParent, partyFrame, UIParent)
        end
        if type(PartyMemberFrame_OnLoad) == "function" then
          local prevThis = this
          this = partyFrame
          pcall(PartyMemberFrame_OnLoad)
          this = prevThis
        end
        if type(PartyMemberFrame_UpdateMember) == "function" then
          local prevThis = this
          this = partyFrame
          pcall(PartyMemberFrame_UpdateMember)
          this = prevThis
        end
      end
    end
  end
end

local function CreatePartyPreviewUnit(slotNumber)
  return {
    name             = string.format(LOCALE_STRINGS.GROUP, 1) .. "-" .. slotNumber,
    class            = TEST_CLASS_LIST[math.mod(slotNumber - 1, table.getn(TEST_CLASS_LIST)) + 1],
    health           = 4000,
    maxHealth        = 4000,
    isConnected      = true,
    isDead           = false,
    isOutOfRange     = false,
    power            = 3000,
    maxPower         = 3000,
    powerType        = 0,
    myHealPredict    = 0,
    otherHealPredict = 0,
    debuffs          = {},
    hots             = {},
  }
end

local function GenerateTestRoster(isStaticPreview)
  math.randomseed(math.floor(GetTime() * 1000))
  local classCount = table.getn(TEST_CLASS_LIST)
  local nameCount = table.getn(TEST_PLAYER_NAMES)
  local debuffSampleCount = table.getn(TEST_DEBUFF_SAMPLES)
  local hotSampleCount = table.getn(TEST_HOT_SAMPLES)
  local unitList, now, i = {}, GetTime(), nil

  for i = 1, 40 do
    local classToken = isStaticPreview
      and TEST_CLASS_LIST[math.mod(i - 1, classCount) + 1]
      or TEST_CLASS_LIST[math.random(classCount)]
    local maxHealth = isStaticPreview and 4000 or (math.random(20, 60) * 100)
    local unitName = isStaticPreview
      and (string.format(LOCALE_STRINGS.GROUP, math.floor((i - 1) / 5) + 1) .. "-" .. (math.mod(i - 1, 5) + 1))
      or TEST_PLAYER_NAMES[math.random(nameCount)]

    local fakeUnit = {
      name             = unitName,
      class            = classToken,
      maxHealth        = maxHealth,
      health           = isStaticPreview and maxHealth or math.random(math.floor(maxHealth / 10), maxHealth),
      isConnected      = isStaticPreview and true or (math.random(100) > 5),
      isDead           = false,
      isOutOfRange     = isStaticPreview and false or (math.random(100) <= 10),
      powerType        = (classToken == "WARRIOR" and 1) or (classToken == "ROGUE" and 3) or 0,
      maxPower         = (classToken == "WARRIOR" or classToken == "ROGUE") and 100
        or (isStaticPreview and 3000 or math.random(20, 50) * 100),
      myHealPredict    = 0,
      otherHealPredict = 0,
      debuffs          = {},
      hots             = {},
    }

    if not isStaticPreview then
      if fakeUnit.isConnected and math.random(100) <= 5 then
        fakeUnit.isDead = true
        fakeUnit.health = 0
      end
      fakeUnit.power = math.random(0, fakeUnit.maxPower)
      if math.random(100) <= 20 then
        fakeUnit.raidMarker = math.random(8)
      end
      if fakeUnit.isConnected and not fakeUnit.isDead then
        if math.random(100) <= 45 then
          fakeUnit.myHealPredict = math.floor(maxHealth * math.random(5, 30) / 100)
        end
        if math.random(100) <= 25 then
          fakeUnit.otherHealPredict = math.floor(maxHealth * math.random(5, 20) / 100)
        end

        local k
        for k = 1, math.random(0, 3) do
          local sample = TEST_DEBUFF_SAMPLES[math.random(debuffSampleCount)]
          table.insert(fakeUnit.debuffs, {
            texture    = sample.texture,
            dispelType = sample.dispelType,
            stackCount = math.random(100) <= 20 and math.random(2, 5) or 1,
          })
        end
        for k = 1, hotSampleCount do
          if math.random(100) <= 40 then
            local hotSample = TEST_HOT_SAMPLES[k]
            table.insert(fakeUnit.hots, {
              texture    = hotSample.texture,
              stackCount = 1,
              liveTimer  = {
                start    = now - math.random(0, hotSample.duration - 1),
                duration = hotSample.duration,
                loop     = true,
              },
            })
          end
        end
      end
    else
      fakeUnit.power = fakeUnit.maxPower
    end

    unitList[i] = fakeUnit
  end

  if not isStaticPreview then
    unitList[math.random(40)].isSelected = true
  end
  return unitList
end

local function RefreshUnitRoster()
  addonState.needsRosterRefresh = false
  ClearTable(addonState.cellByUnit)
  addonState.shownCellCount = 0

  local raidSubgroups, groupIndex = {}, nil
  for groupIndex = 1, 8 do
    raidSubgroups[groupIndex] = {}
  end

  if addonState.isPreviewMode then
    if not addonState.testRosterData then
      addonState.testRosterData = GenerateTestRoster(true)
    end
    local i
    for i = 1, 40 do
      table.insert(raidSubgroups[math.floor((i - 1) / 5) + 1], {
        unit     = "player",
        fakeUnit = addonState.testRosterData[i],
      })
    end
  else
    local raidMemberCount = tonumber(GetNumRaidMembers()) or 0
    local i
    for i = 1, raidMemberCount do
      local _, _, subgroup = GetRaidRosterInfo(i)
      if subgroup and raidSubgroups[subgroup] and table.getn(raidSubgroups[subgroup]) < 5 then
        table.insert(raidSubgroups[subgroup], { unit = "raid" .. i, raidIndex = i })
      end
    end
  end

  local titleHeight = addonState.showGroupTitles and GROUP_TITLE_HEIGHT or 0
  local borderPad = addonState.showGroupBorders and 2 or 0
  local offsetX, usedGroupCount, raidCellCursor, maxGroupHeight = 0, 0, 0, 0

  for groupIndex = 1, 8 do
    local memberList = raidSubgroups[groupIndex]
    local memberCount = table.getn(memberList)
    if memberCount > 0 then
      usedGroupCount = usedGroupCount + 1

      -- 团队模式：收集属于当前小队成员的宠物，排在该小队下方
      local subgroupPets = {}
      if not addonState.isPreviewMode then
        local m
        for m = 1, memberCount do
          local rIndex = memberList[m].raidIndex
          local petUnit = rIndex and ("raidpet" .. rIndex)
          if petUnit and UnitExists(petUnit) then
            table.insert(subgroupPets, { unit = petUnit })
          end
        end
      end
      local petCount = table.getn(subgroupPets)

      local groupFrame = addonState.raidGroups[groupIndex]
      if not groupFrame then
        groupFrame = CreateFrame("Frame", "LiteHealGrp" .. groupIndex, addonState.raidRoot)
        groupFrame:SetWidth(CELL_WIDTH)
        groupFrame.background = CreateTextureLayer(groupFrame, "BACKGROUND", ADDON_TEXTURE_DIR .. "group-bg", { 0, 28 / 32, 0, 26 / 32 })
        groupFrame.background:SetPoint("TOPLEFT", groupFrame, "TOPLEFT", -2, 2)
        groupFrame.background:SetPoint("BOTTOMRIGHT", groupFrame, "BOTTOMRIGHT", 2, -3)
        groupFrame.titleText = CreateFontLabel(groupFrame, "groupTitle", "CENTER")
        groupFrame.titleText:SetPoint("TOP", groupFrame, "TOP", 0, -1)
        groupFrame.titleText:SetWidth(CELL_WIDTH)
        groupFrame.titleText:SetTextColor(COLOR_GROUP_TITLE[1], COLOR_GROUP_TITLE[2], COLOR_GROUP_TITLE[3], COLOR_GROUP_TITLE[4])
        groupFrame.titleText:SetText(string.format(LOCALE_STRINGS.GROUP, groupIndex))
        addonState.raidGroups[groupIndex] = groupFrame
      end

      local playerRaidHeight = CELL_BORDER_PADDING + HEALTH_BAR_HEIGHT + RAID_POWER_BAR_HEIGHT
      local petRaidHeight = math.floor(playerRaidHeight * PET_HEIGHT_SCALE)
      local petRaidPowerHeight = math.min(RAID_POWER_BAR_HEIGHT, math.max(2, math.floor(RAID_POWER_BAR_HEIGHT * PET_HEIGHT_SCALE)))
      local petRaidHealthHeight = math.max(1, petRaidHeight - CELL_BORDER_PADDING - petRaidPowerHeight)
      local totalRows = memberCount + petCount
      local groupHeight = titleHeight + memberCount * playerRaidHeight + petCount * petRaidHeight
      groupFrame:ClearAllPoints()
      groupFrame:SetPoint("TOPLEFT", addonState.raidRoot, "TOPLEFT", offsetX + borderPad, 0)
      groupFrame:SetHeight(groupHeight)
      if addonState.showGroupBorders then groupFrame.background:Show() else groupFrame.background:Hide() end
      if addonState.showGroupTitles then groupFrame.titleText:Show() else groupFrame.titleText:Hide() end
      groupFrame:Show()

      local rowOffsetY = titleHeight
      local rowIndex
      for rowIndex = 1, totalRows do
        local isPetRow = rowIndex > memberCount
        local entry = isPetRow and subgroupPets[rowIndex - memberCount] or memberList[rowIndex]
        raidCellCursor = raidCellCursor + 1
        local cell = addonState.raidCells[raidCellCursor]
          or CreateUnitCell(raidCellCursor, addonState.raidCells, addonState.raidRoot, "LiteHealCell", RAID_POWER_BAR_HEIGHT)
        SetCellHeight(
          cell,
          isPetRow and petRaidHealthHeight or HEALTH_BAR_HEIGHT,
          isPetRow and petRaidPowerHeight or RAID_POWER_BAR_HEIGHT
        )
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", groupFrame, "TOPLEFT", 0, -rowOffsetY)
        rowOffsetY = rowOffsetY + cell.height
        cell.unit        = entry.unit
        cell.raidIndex   = entry.raidIndex
        cell.fakeUnit    = entry.fakeUnit
        cell.cachedName  = nil
        cell.cachedClass = nil
        cell:Show()

        if not addonState.isPreviewMode then
          addonState.cellByUnit[cell.unit] = cell
        end
        addonState.shownCellCount = addonState.shownCellCount + 1
        addonState.activeCells[addonState.shownCellCount] = cell
      end

      offsetX = offsetX + borderPad * 2 + CELL_WIDTH + (addonState.showGroupBorders and 4 or 0)
      local totalGroupHeight = groupHeight + (addonState.showGroupBorders and 3 or 0)
      if totalGroupHeight > maxGroupHeight then
        maxGroupHeight = totalGroupHeight
      end
    elseif addonState.raidGroups[groupIndex] then
      addonState.raidGroups[groupIndex]:Hide()
    end
  end

  for groupIndex = raidCellCursor + 1, table.getn(addonState.raidCells) do
    addonState.raidCells[groupIndex].unit = nil
    addonState.raidCells[groupIndex]:Hide()
  end

  addonState.raidRoot:SetWidth(usedGroupCount > 0 and offsetX or 8 * CELL_WIDTH)
  addonState.raidRoot:SetHeight(
    usedGroupCount > 0 and maxGroupHeight
    or (titleHeight + 5 * (CELL_BORDER_PADDING + HEALTH_BAR_HEIGHT + RAID_POWER_BAR_HEIGHT))
  )
  addonState.raidRoot:Show()

  -- 小队框架（宠物放在对应主人框的右侧）
  local inRaid = (tonumber(GetNumRaidMembers()) or 0) > 0
  if inRaid and IS_MOBILE_CLIENT and AUTO_HIDE_MOBILE_RAID_FRAMES and MobileRaidFrames_Enabled() then
    MOBILE_SHOW_RAID_FRAMES = "0"
    MobileRaidFrames_Update()
  end
  if not addonState.showPartyFrames or inRaid or addonState.isPreviewMode then
    for groupIndex = 1, table.getn(addonState.partyCells) do
      addonState.partyCells[groupIndex].unit = nil
      addonState.partyCells[groupIndex]:Hide()
    end
    for groupIndex = 1, table.getn(addonState.partyPetCells) do
      addonState.partyPetCells[groupIndex].unit = nil
      addonState.partyPetCells[groupIndex]:Hide()
    end
    if addonState.partyRoot then addonState.partyRoot:Hide() end
  else
    if not addonState.partyRoot then
      addonState.partyRoot = CreateFrame("Frame", "LiteHealParty", UIParent)
      addonState.partyRoot:SetFrameStrata("LOW")
      addonState.partyRoot:SetScale(UI_SCALE)
      addonState.partyRoot:SetPoint("TOPLEFT", addonState.raidRoot, "TOPLEFT", 0, 0)
    end

    local partyEntries, i = { { unit = "player", petUnit = "pet" } }, nil
    for i = 1, 4 do
      if UnitExists("party" .. i) or (GetPartyMember and GetPartyMember(i)) then
        table.insert(partyEntries, { unit = "party" .. i, raidIndex = i, petUnit = "partypet" .. i })
      elseif addonState.isUnlocked then
        table.insert(partyEntries, { unit = "player", fakeUnit = CreatePartyPreviewUnit(i + 1) })
      end
    end

    local partyCount = table.getn(partyEntries)
    local partyPetCursor = 0
    for i = 1, partyCount do
      local entry = partyEntries[i]
      local cell = addonState.partyCells[i]
        or CreateUnitCell(i, addonState.partyCells, addonState.partyRoot, "LiteHealPCell", PARTY_POWER_BAR_HEIGHT)
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", addonState.partyRoot, "TOPLEFT", 0, -(i - 1) * cell.height)
      cell.unit        = entry.unit
      cell.raidIndex   = entry.raidIndex
      cell.fakeUnit    = entry.fakeUnit
      cell.cachedName  = nil
      cell.cachedClass = nil
      cell:Show()

      if not entry.fakeUnit then
        addonState.cellByUnit[cell.unit] = cell
      end
      addonState.shownCellCount = addonState.shownCellCount + 1
      addonState.activeCells[addonState.shownCellCount] = cell

      if entry.petUnit and UnitExists(entry.petUnit) then
        partyPetCursor = partyPetCursor + 1
        local playerPartyHeight = CELL_BORDER_PADDING + HEALTH_BAR_HEIGHT + PARTY_POWER_BAR_HEIGHT
        local petPartyHeight = math.floor(playerPartyHeight * PET_HEIGHT_SCALE)
        local petPartyPowerHeight = math.min(PARTY_POWER_BAR_HEIGHT, math.max(2, math.floor(PARTY_POWER_BAR_HEIGHT * PET_HEIGHT_SCALE)))
        local petPartyHealthHeight = math.max(1, petPartyHeight - CELL_BORDER_PADDING - petPartyPowerHeight)
        local petCell = addonState.partyPetCells[partyPetCursor]
          or CreateUnitCell(partyPetCursor, addonState.partyPetCells, addonState.partyRoot, "LiteHealPPetCell", PARTY_POWER_BAR_HEIGHT)
        SetCellHeight(petCell, petPartyHealthHeight, petPartyPowerHeight)
        petCell:ClearAllPoints()
        petCell:SetPoint("TOPLEFT", cell, "TOPRIGHT", PARTY_PET_GAP_X, 0)
        petCell.unit        = entry.petUnit
        petCell.raidIndex   = nil
        petCell.fakeUnit    = nil
        petCell.cachedName  = nil
        petCell.cachedClass = nil
        petCell:Show()

        addonState.cellByUnit[petCell.unit] = petCell
        addonState.shownCellCount = addonState.shownCellCount + 1
        addonState.activeCells[addonState.shownCellCount] = petCell
      end
    end

    for i = partyCount + 1, table.getn(addonState.partyCells) do
      addonState.partyCells[i].unit = nil
      addonState.partyCells[i]:Hide()
    end
    for i = partyPetCursor + 1, table.getn(addonState.partyPetCells) do
      addonState.partyPetCells[i].unit = nil
      addonState.partyPetCells[i]:Hide()
    end

    addonState.partyRoot:SetWidth(partyPetCursor > 0 and (CELL_WIDTH * 2 + PARTY_PET_GAP_X) or CELL_WIDTH)
    addonState.partyRoot:SetHeight(partyCount * (CELL_BORDER_PADDING + HEALTH_BAR_HEIGHT + PARTY_POWER_BAR_HEIGHT))
    addonState.partyRoot:Show()
  end

  local i
  for i = table.getn(addonState.activeCells), addonState.shownCellCount + 1, -1 do
    addonState.activeCells[i] = nil
  end
  for i = 1, addonState.shownCellCount do
    UpdateUnitCell(addonState.activeCells[i])
  end
  UpdateHealPredictions()
end

-- ============================================================================
-- 9. 初始化、事件驱动、轮询与斜杠命令
-- ============================================================================

local eventDriver = CreateFrame("Frame", "LiteHealDriver", UIParent)

local function InitializeAddon()
  if addonState.raidRoot then return end

  local _, classFileName = UnitClass("player")
  addonState.playerClass = classFileName and string.upper(classFileName)
  RebuildSpellBook()

  addonState.raidRoot = CreateFrame("Frame", "LiteHealRoot", UIParent)
  addonState.raidRoot:SetFrameStrata("LOW")
  addonState.raidRoot:SetScale(UI_SCALE)
  addonState.raidRoot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", DEFAULT_FRAME_X, DEFAULT_FRAME_Y)
  addonState.raidRoot:SetMovable(true)
  addonState.raidRoot:SetClampedToScreen(true)

  local dragHandle = CreateFrame("Frame", nil, addonState.raidRoot)
  dragHandle:SetWidth(DRAG_HANDLE_WIDTH)
  dragHandle:SetHeight(DRAG_HANDLE_HEIGHT)
  dragHandle:SetPoint("BOTTOMLEFT", addonState.raidRoot, "TOPLEFT", 0, 4)
  dragHandle:SetFrameStrata("MEDIUM")
  dragHandle:EnableMouse(true)
  dragHandle:RegisterForDrag("LeftButton")
  dragHandle:SetScript("OnDragStart", function() addonState.raidRoot:StartMoving() end)
  dragHandle:SetScript("OnDragStop", function() addonState.raidRoot:StopMovingOrSizing() end)
  CreateTextureLayer(dragHandle, "BACKGROUND", SOLID_WHITE_TEXTURE):SetAllPoints(dragHandle)
  dragHandle:GetRegions():SetVertexColor(
    COLOR_DRAG_HANDLE[1], COLOR_DRAG_HANDLE[2], COLOR_DRAG_HANDLE[3], COLOR_DRAG_HANDLE[4]
  )

  local handleLabel = CreateFontLabel(dragHandle, "dragHandle", "CENTER")
  handleLabel:SetPoint("CENTER", dragHandle, "CENTER", 0, 0)
  handleLabel:SetText(LOCALE_STRINGS.MOVER)
  dragHandle:Hide()
  addonState.dragHandle = dragHandle

  local trackedEvents = {
    "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "UNIT_PET", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MANA", "UNIT_MAXMANA", "UNIT_RAGE", "UNIT_ENERGY",
    "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_AURA", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "CHAT_MSG_SPELL_SELF_BUFF",
  }
  local i
  for i = 1, table.getn(trackedEvents) do
    pcall(eventDriver.RegisterEvent, eventDriver, trackedEvents[i])
  end
  RefreshUnitRoster()
end

do
  local combatLogFrame = CreateFrame("Frame")
  if pcall(combatLogFrame.RegisterEvent, combatLogFrame, "COMBAT_LOG_EVENT_UNFILTERED") then
    combatLogFrame:SetScript("OnEvent", function(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17)
      local eventName, subEvent, sourceName, spellName, healAmount, isCriticalFlag
      if a2 == "COMBAT_LOG_EVENT_UNFILTERED" then
        eventName, subEvent, sourceName, spellName, healAmount, isCriticalFlag = a2, a4, a6, a12, tonumber(a14), a17
      else
        eventName, subEvent, sourceName, spellName, healAmount, isCriticalFlag = event, arg2, arg4, arg10, tonumber(arg12), arg15
      end

      if eventName ~= "COMBAT_LOG_EVENT_UNFILTERED" or subEvent ~= "SPELL_HEAL" then return end
      if sourceName ~= UnitName("player") then return end

      addonState.hasCombatLog = true
      local isCritical = isCriticalFlag and isCriticalFlag ~= 0
      if spellName and healAmount and healAmount > 0 and addonState.lastHealSpellName == spellName then
        addonState.learnedHealAmounts[spellName] = isCritical and math.floor(healAmount * 2 / 3) or healAmount
      end
    end)
  end
end

eventDriver:RegisterEvent("PLAYER_LOGIN")
eventDriver:RegisterEvent("PLAYER_ENTERING_WORLD")
eventDriver:SetScript("OnEvent", function()
  local ok, errorMsg = pcall(function()
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
      InitializeAddon()
    end
    if not addonState.raidRoot then return end

    if event == "SPELLS_CHANGED" then
      RebuildSpellBook()
    elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED"
      or event == "UNIT_PET" or event == "PLAYER_ENTERING_WORLD" then
      addonState.needsRosterRefresh = true
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
      addonState.inCombat = (event == "PLAYER_REGEN_DISABLED")
      local i
      for i = 1, addonState.shownCellCount do
        UpdateCellAuras(addonState.activeCells[i])
      end
    elseif event == "PLAYER_TARGET_CHANGED" then
      local i
      for i = 1, addonState.shownCellCount do
        local cell = addonState.activeCells[i]
        if cell.unit and not cell.fakeUnit and UnitIsUnit(cell.unit, "target") then
          cell.targetBorder:Show()
        else
          cell.targetBorder:Hide()
        end
      end
    elseif event == "RAID_TARGET_UPDATE" then
      local i
      for i = 1, addonState.shownCellCount do
        UpdateCellRaidMarker(addonState.activeCells[i])
      end
    elseif event == "UNIT_AURA" then
      local cell = arg1 and addonState.cellByUnit[arg1]
      if cell then UpdateCellAuras(cell) end
    elseif event == "UNIT_SPELLCAST_SENT" and arg1 == "player" then
      BeginHealCast(arg2, 0, arg4)
    elseif event == "UNIT_SPELLCAST_START" and arg1 == "player" and type(UnitCastingInfo) == "function" then
      local spellName, _, _, _, startMs, endMs = UnitCastingInfo("player")
      if spellName and startMs and endMs and endMs > startMs then
        BeginHealCast(spellName, endMs - startMs)
      end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and arg1 == "player" then
      FinishHealCast()
    elseif (event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED") and arg1 == "player" then
      FinishHealCast()
    elseif event == "CHAT_MSG_SPELL_SELF_BUFF" and not addonState.hasCombatLog
      and type(arg1) == "string" and addonState.lastHealSpellName then
      local _, _, amountStr = string.find(arg1, "(%d+)")
      local amount = tonumber(amountStr)
      if amount and amount > 0 and string.find(arg1, addonState.lastHealSpellName, 1, true) then
        addonState.learnedHealAmounts[addonState.lastHealSpellName] = amount
      end
    else
      local cell = arg1 and addonState.cellByUnit[arg1]
      if cell then
        UpdateCellVitals(cell)
        UpdateHealPredictions()
      end
    end
  end)
  if not ok then PrintError(errorMsg) end
end)

local rosterPollElapsed, hotTimerElapsed = 0, 0
eventDriver:SetScript("OnUpdate", function()
  local deltaTime = tonumber(arg1) or FALLBACK_FRAME_DT
  if deltaTime <= 0 or deltaTime > 1 then deltaTime = FALLBACK_FRAME_DT end
  rosterPollElapsed = rosterPollElapsed + deltaTime
  hotTimerElapsed = hotTimerElapsed + deltaTime

  if hotTimerElapsed >= HOT_TIMER_INTERVAL_SEC then
    hotTimerElapsed = 0
    local now, i = GetTime(), nil
    for i = 1, addonState.shownCellCount do
      local cell = addonState.activeCells[i]
      if cell and cell.hasActiveHot then
        local j
        for j = 1, table.getn(cell.buffSlots) do
          local auraSlot = cell.buffSlots[j]
          if auraSlot.liveTimer and auraSlot:IsShown() then
            local remainingSec = auraSlot.liveTimer.duration - (now - auraSlot.liveTimer.start)
            if remainingSec <= 0 and auraSlot.liveTimer.loop then
              auraSlot.liveTimer.start = now
              remainingSec = auraSlot.liveTimer.duration
            end
            local displaySec = remainingSec > 0 and math.ceil(remainingSec) or 0
            if auraSlot.cachedSeconds ~= displaySec then
              auraSlot.cachedSeconds = displaySec
              auraSlot.timerText:SetText(displaySec > 0 and tostring(displaySec) or "")
            end
          end
        end
      end
    end
  end

  if rosterPollElapsed >= ROSTER_POLL_INTERVAL_SEC then
    rosterPollElapsed = 0
    if not addonState.raidRoot then
      InitializeAddon()
      return
    end
    if addonState.showPartyFrames and (tonumber(GetNumRaidMembers()) or 0) == 0 then
      SetNativePartyHidden(true)
    end
    if addonState.needsRosterRefresh then
      RefreshUnitRoster()
    end

    local i
    for i = 1, math.min(ROSTER_POLL_BATCH_SIZE, addonState.shownCellCount) do
      if addonState.pollCursor > addonState.shownCellCount then
        addonState.pollCursor = 1
      end
      local cell = addonState.activeCells[addonState.pollCursor]
      addonState.pollCursor = addonState.pollCursor + 1
      if cell then
        UpdateCellVitals(cell)
        UpdateCellRaidMarker(cell)
        UpdateCellAuras(cell)
      end
    end
    UpdateHealPredictions()
  end
end)

SLASH_LITEHEAL1, SLASH_LITEHEAL2, SLASH_LITEHEAL3 = "/lh", "/liteheal", "/rf"
SlashCmdList["LITEHEAL"] = function(rawArgs)
  local command = string.gsub(string.lower(rawArgs or ""), "^%s*(%S*).*$", "%1")
  if command == "lock" then
    addonState.isUnlocked = not addonState.isUnlocked
    if addonState.isUnlocked then addonState.dragHandle:Show() else addonState.dragHandle:Hide() end
    PrintMessage(addonState.isUnlocked and LOCALE_STRINGS.UNLOCKED or LOCALE_STRINGS.LOCKED)
    RefreshUnitRoster()
  elseif command == "party" then
    addonState.showPartyFrames = not addonState.showPartyFrames
    SetNativePartyHidden(addonState.showPartyFrames)
    PrintMessage(addonState.showPartyFrames and LOCALE_STRINGS.PARTY_ON or LOCALE_STRINGS.PARTY_OFF)
    RefreshUnitRoster()
  elseif command == "titles" then
    addonState.showGroupTitles = not addonState.showGroupTitles
    PrintMessage(addonState.showGroupTitles and LOCALE_STRINGS.TITLES_ON or LOCALE_STRINGS.TITLES_OFF)
    RefreshUnitRoster()
  elseif command == "border" then
    addonState.showGroupBorders = not addonState.showGroupBorders
    PrintMessage(addonState.showGroupBorders and LOCALE_STRINGS.BORDER_ON or LOCALE_STRINGS.BORDER_OFF)
    RefreshUnitRoster()
  elseif command == "test" then
    addonState.isPreviewMode = true
    addonState.testRosterData = GenerateTestRoster(false)
    PrintMessage(LOCALE_STRINGS.TEST_ON)
    RefreshUnitRoster()
  elseif command == "help" then
    PrintMessage(LOCALE_STRINGS.HELP)
  else
    addonState.isPreviewMode = not addonState.isPreviewMode
    addonState.testRosterData = addonState.isPreviewMode and GenerateTestRoster(true) or nil
    PrintMessage(addonState.isPreviewMode and LOCALE_STRINGS.PREVIEW_ON or LOCALE_STRINGS.PREVIEW_OFF)
    RefreshUnitRoster()
  end
end
