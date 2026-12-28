-- MobileMenu :: gamemenu.lua

if not MobileMenu then return end

local M = MobileMenu
local qa = M.quickActions
if not qa then return end

local micro = {}
qa.micro = micro

micro.iconTexture = "Interface\\AddOns\\MobileMenu\\media\\micro-icons"
micro.iconCell, micro.iconColumns = 128, 8
micro.sheetW, micro.sheetH = 1024, 512
micro.iconSize = 68

local function Global(name)
  if getglobal then return getglobal(name) end
  if _G then return _G[name] end
  return nil
end

local function Handler(name, script)
  local target = name and Global(name)
  if not target or type(target.GetScript) ~= "function" then return nil end
  local ok, handler = pcall(target.GetScript, target, script)
  if ok and type(handler) == "function" then return handler, target end
  return nil
end

local function RunScript(name, script)
  local handler, target = Handler(name, script)
  if not handler then return false end
  local oldThis, oldArg1 = this, arg1
  this, arg1 = target, "LeftButton"
  local ran = pcall(handler, target, "LeftButton")
  this, arg1 = oldThis, oldArg1
  return ran
end

micro.finderName = "LFTMinimapButton"
micro.finderScripts = { "OnClick", "OnMouseUp", "OnMouseDown" }
micro.finderWalks = 5
micro.finderWait = 2

function micro.FinderScript(name)
  local n
  for n = 1, table.getn(micro.finderScripts) do
    if Handler(name, micro.finderScripts[n]) then return micro.finderScripts[n] end
  end
  return nil
end

function micro.WalkFinder()
  local parents = { "Minimap", "MinimapBackdrop", "MinimapCluster" }
  local p
  for p = 1, table.getn(parents) do
    local parent = Global(parents[p])
    if parent then
      local children = { parent:GetChildren() }
      local n
      for n = 1, table.getn(children) do
        local name = children[n]:GetName()
        if type(name) == "string" then
          local lower = string.lower(name)
          local script = micro.FinderScript(name)
          if script and (string.find(lower, "lft", 1, true)
            or string.find(lower, "lfg", 1, true)
            or string.find(lower, "finder", 1, true)) then
            return name
          end
        end
      end
    end
  end
  return nil
end

function micro.Finder()
  local script = micro.FinderScript(micro.finderName)
  if script then return micro.finderName, script end
  local now = GetTime()
  if micro.finderWalks <= 0 or now < (micro.finderNext or 0) then return nil end
  micro.finderWalks = micro.finderWalks - 1
  micro.finderNext = now + micro.finderWait
  local ok, name = pcall(micro.WalkFinder)
  if ok and name then
    micro.finderName = name
    return name, micro.FinderScript(name)
  end
  return nil
end

function micro.OpenFinder()
  local name, script = micro.Finder()
  if name then RunScript(name, script) end
end

micro.nativeButtons = {
  "CharacterMicroButton", "SpellbookMicroButton",
  "TalentMicroButton", "QuestLogMicroButton", "SocialsMicroButton",
  "MainMenuBarBackpackButton", "MainMenuMobileMicroButton",
}
micro.nativeTries = 8

local function IsBezel(frame)
  if frame:GetObjectType() ~= "Frame" then return false end
  local regions = { frame:GetRegions() }
  if table.getn(regions) ~= 1 or regions[1]:GetObjectType() ~= "Texture" then return false end
  local path = regions[1]:GetTexture()
  return type(path) == "string" and string.find(string.lower(path), "ui-quickslot2", 1, true) ~= nil
end

function micro.Bury(frame)
  if not micro.holder then
    micro.holder = CreateFrame("Frame", nil, UIParent)
    micro.holder:Hide()
  end
  frame:SetParent(micro.holder)
end

function micro.BuryNative()
  local nav = Global("MobileNavFrame")
  if not nav then return false end
  local wanted = table.getn(micro.nativeButtons)
  micro.centres = micro.centres or {}
  local n, i
  for n = 1, wanted do
    local button = Global(micro.nativeButtons[n])
    if button and not micro.centres[n] then
      local x, y = button:GetCenter()
      if x and y then micro.centres[n] = { x = x, y = y, button = button } end
    end
  end
  local children = { nav:GetChildren() }
  for n = 1, table.getn(children) do
    local child = children[n]
    local ok, bezel = pcall(IsBezel, child)
    if ok and bezel then
      local x, y = child:GetCenter()
      for i = 1, wanted do
        local at = micro.centres[i]
        if at and x and y and math.abs(x - at.x) < 4 and math.abs(y - at.y) < 4 then
          micro.Bury(child)
          micro.bezels = (micro.bezels or 0) + 1
          break
        end
      end
    end
  end
  local buttons = 0
  for i = 1, wanted do
    local at = micro.centres[i]
    if at then
      if not at.buried then
        micro.Bury(at.button)
        at.buried = true
      end
      buttons = buttons + 1
    end
  end
  return buttons >= wanted and (micro.bezels or 0) >= wanted
end

function micro.Guard()
  if micro.nativeTries > 0 then
    micro.nativeTries = micro.nativeTries - 1
    local ok, done = pcall(micro.BuryNative)
    if ok and done then micro.nativeTries = 0 end
  end
  local holder = micro.holder
  if not holder then return end
  if holder:IsShown() then holder:Hide() end
  local n
  for n = 1, table.getn(micro.nativeButtons) do
    local name = micro.nativeButtons[n]
    local button = Global(name)
    if button and button:IsVisible() then
      local at = micro.centres and micro.centres[n]
      local x, y = button:GetCenter()
      if at and x and y then at.x, at.y, at.button = x, y, button end
      micro.Bury(button)
      if button:IsVisible() then button:Hide() end
      if micro.nativeTries <= 0 then micro.nativeTries = 1 end
    end
  end
end

micro.guard = CreateFrame("Frame", nil, UIParent)
micro.guard:SetScript("OnUpdate", function() pcall(micro.Guard) end)

function micro.OpenProfessions()
  local frame = Global("SpellBookFrame")
  local toggle = Global("ToggleSpellBook")
  if type(toggle) == "function" and not (frame and frame:IsShown()) then
    pcall(toggle, "spell")
  end
  RunScript("SpellBookSkillLineTab1", "OnClick")
end

micro.bagFrames = 12

function micro.BagShown()
  local n
  for n = 1, micro.bagFrames do
    local frame = Global("ContainerFrame" .. n)
    if frame and frame:IsVisible() then return frame end
  end
  return nil
end

function micro.LiftBags()
  local n
  for n = 1, micro.bagFrames do
    local frame = Global("ContainerFrame" .. n)
    if frame and frame:IsShown() and not frame:IsVisible() then
      pcall(frame.SetParent, frame, UIParent)
    end
  end
end

function micro.BagsAvailable()
  if Handler("MainMenuBarBackpackButton", "OnClick") then return true end
  local names = { "OpenAllBags", "ToggleBackpack", "OpenBackpack", "OpenBag" }
  local n
  for n = 1, table.getn(names) do
    if type(Global(names[n])) == "function" then return true end
  end
  return false
end

function micro.OpenBags()
  if micro.BagShown() then
    local close = Global("CloseAllBags")
    if type(close) == "function" then pcall(close) end
    if micro.BagShown() then RunScript("MainMenuBarBackpackButton", "OnClick") end
    return
  end
  local ways = {
    function() return RunScript("MainMenuBarBackpackButton", "OnClick") end,
    function() local f = Global("OpenAllBags") return type(f) == "function" and pcall(f, 1) end,
    function() local f = Global("ToggleBackpack") return type(f) == "function" and pcall(f) end,
    function() local f = Global("OpenBackpack") return type(f) == "function" and pcall(f) end,
    function() local f = Global("OpenBag") return type(f) == "function" and pcall(f, 0) end,
  }
  local n
  for n = 1, table.getn(ways) do
    ways[n]()
    micro.LiftBags()
    if micro.BagShown() then return end
  end
end

micro.groups = { "CATEGORY_CHARACTER", "CATEGORY_ADVENTURE", "CATEGORY_SOCIAL_SYSTEM" }
micro.list = {
  { group = 1, cell = 0, label = "CHARACTER", window = "CharacterFrame",
    toggle = "ToggleCharacter", arg = "PaperDollFrame", native = "CharacterMicroButton" },
  { group = 1, cell = 1, label = "SPELLBOOK", window = "SpellBookFrame",
    toggle = "ToggleSpellBook", arg = "spell", native = "SpellbookMicroButton" },
  { group = 1, cell = 2, label = "PROFESSIONS", window = "SpellBookFrame",
    open = micro.OpenProfessions, toggle = "ToggleSpellBook" },
  { group = 1, cell = 3, label = "TALENTS", window = "TalentFrame",
    toggle = "ToggleTalentFrame", native = "TalentMicroButton", minLevel = 10 },
  { group = 1, cell = 8, label = "BAGS", bag = true,
    open = micro.OpenBags, available = micro.BagsAvailable },
  { group = 2, cell = 4, label = "QUEST_LOG", window = "QuestLogFrame",
    toggle = "ToggleQuestLog", native = "QuestLogMicroButton" },
  { group = 2, cell = 7, label = "WORLD_MAP", window = "WorldMapFrame",
    toggle = "ToggleWorldMap", native = "WorldMapMicroButton" },
  { group = 2, cell = 6, label = "GROUP_FINDER", window = "LFTFrame",
    open = micro.OpenFinder, available = micro.Finder },
  { group = 3, cell = 5, label = "SOCIAL", window = "FriendsFrame",
    toggle = "ToggleFriendsFrame", native = "SocialsMicroButton" },
  { group = 3, cell = 9, label = "MAIN_MENU", window = "GameMenuFrame",
    native = "MainMenuMobileMicroButton", panel = "GameMenuFrame" },
  { group = 3, cell = 10, label = "HELP", window = "HelpFrame",
    toggle = "ToggleHelpFrame", native = "HelpMicroButton" },
}

micro.sections = {}

function micro.Available(entry)
  if entry.minLevel and (tonumber(UnitLevel("player")) or 0) < entry.minLevel then
    return false
  end
  if entry.available then return entry.available() and true or false end
  if entry.toggle and type(Global(entry.toggle)) == "function" then return true end
  if Handler(entry.native, "OnClick") then return true end
  return entry.panel and Global(entry.panel) and type(Global("ShowUIPanel")) == "function"
end

function micro.Open(entry)
  qa.Close()
  if entry.open then
    pcall(entry.open)
    return
  end
  local toggle = entry.toggle and Global(entry.toggle)
  if type(toggle) == "function" then
    pcall(toggle, entry.arg)
    return
  end
  if RunScript(entry.native, "OnClick") then return end
  local panel = entry.panel and Global(entry.panel)
  local show = Global("ShowUIPanel")
  if panel and type(show) == "function" then pcall(show, panel) end
end

function micro.IconCoords(entry)
  local cell = entry.cell * 2 + (entry.slot.on and 1 or 0)
  local col = cell % micro.iconColumns
  local row = math.floor(cell / micro.iconColumns)
  local u = micro.iconCell / micro.sheetW
  local v = micro.iconCell / micro.sheetH
  entry.slot.icon:SetTexCoord(col * u, (col + 1) * u, row * v, (row + 1) * v)
end

function micro.Create(entry, page)
  local slot = qa.CreateSlot(page, micro.iconSize, function() micro.Open(entry) end, 84)
  slot.labelText = M.L(entry.label)
  qa.SetText(slot.label, slot.labelText)
  slot.icon:SetTexture(micro.iconTexture)
  entry.slot = slot
  micro.IconCoords(entry)
  return slot
end

function micro.Place(page)
  local y = 222
  local g, n
  for g = 1, table.getn(micro.groups) do
    local items = {}
    for n = 1, table.getn(micro.list) do
      local entry = micro.list[n]
      if entry.group == g and micro.Available(entry) then
        table.insert(items, entry)
      end
    end
    if table.getn(items) > 0 then
      if not micro.sections[g] then
        micro.sections[g] = qa.Section(page, y, M.L(micro.groups[g]))
      else
        qa.PlaceSection(micro.sections[g], y)
      end
      micro.sections[g].line.region:Show()
      micro.sections[g].label.region:Show()
      y = y + 40
      local i
      for i = 1, table.getn(items) do
        local entry = items[i]
        local slot = entry.slot or micro.Create(entry, page)
        local row = math.floor((i - 1) / 2)
        local col = (i - 1) % 2 + 1
        qa.SetSlotPlace(slot, col, y + row * (84 + 6))
        slot.button:Show()
      end
      local rows = math.ceil(table.getn(items) / 2)
      y = y + rows * (84 + 6) + 14
    elseif micro.sections[g] then
      micro.sections[g].line.region:Hide()
      micro.sections[g].label.region:Hide()
    end
  end
  for n = 1, table.getn(micro.list) do
    local entry = micro.list[n]
    if entry.slot and not micro.Available(entry) then
      entry.slot.button:Hide()
    end
  end
end

function micro.Update()
  local page = qa.gamePage
  if not page then return end
  micro.Place(page)
  local n
  for n = 1, table.getn(micro.list) do
    local entry = micro.list[n]
    if entry.slot and entry.slot.button:IsShown() then
      local open = false
      if entry.bag then
        open = micro.BagShown() and true or false
      elseif entry.window then
        local frame = Global(entry.window)
        open = frame and frame:IsVisible() and true or false
      end
      entry.slot.on = open
      qa.Shade(entry.slot)
      micro.IconCoords(entry)
    end
  end
end
