-- MobileMenu :: actions.lua

if not MobileMenu then return end

local M = MobileMenu
local qa = {}
M.quickActions = qa

local TEXTURES = "Interface\\AddOns\\MobileMenu\\media\\"
local ART = TEXTURES .. "quick-drawer-"

qa.icons = {
  follow = "follow",
  assist = "assist",
  nearestFriend = "nearest-friend",
  flipCamera = "look-back",
  enemyPlates = "enemy-plates",
  friendPlates = "friend-plates",
  sit = "sit",
  walk = "walk",
  autorun = "autorun",
  sheath = "sheathe",
  lastEnemy = "last-enemy",
  prevEnemy = "previous-enemy",
  diablo = "top-down",
}

qa.toggles = {
  enemyPlates = true,
  friendPlates = true,
  walk = true,
  autorun = true,
  sit = true,
  diablo = true,
}
qa.expectTime = 1.5

qa.width, qa.height = 587, 1070
qa.leftCol, qa.rightCol = 28, 302
qa.slotWidth, qa.slotHeight, qa.slotGap = 258, 92, 16
qa.rowGap = 8
qa.top, qa.drop = 290, 48
qa.page = "game"

qa.tabX = { game = 24, actions = 293 }
qa.tabWidth, qa.tabHeight, qa.tabTop = 269, 80, 115
qa.gold = { 0.94, 0.71, 0.33 }
qa.white = { 0.95, 0.92, 0.87 }
qa.grey = { 0.66, 0.65, 0.63 }

qa.rects, qa.texts = {}, {}
qa.sections = {}

local function Global(name)
  if getglobal then return getglobal(name) end
  if _G then return _G[name] end
  return nil
end

local function CallGlobal(name, a, b)
  local fn = Global(name)
  if type(fn) ~= "function" then return nil end
  local ok, r1, r2 = pcall(fn, a, b)
  if ok then return r1, r2 end
  return nil
end

local function SlotCount()
  local n = CallGlobal("HUD_GetNumQuickActionSlots")
  if type(n) == "number" and n >= 1 then return math.min(n, 8) end
  return 8
end

local function SlotKey(i)
  return CallGlobal("HUD_QuickActionSlotKey", i)
end

function qa.ApplyRect(r)
  local k = qa.k
  r.region:ClearAllPoints()
  r.region:SetPoint("TOPLEFT", r.parent, "TOPLEFT", r.x * k, -r.y * k)
  if r.w then r.region:SetWidth(r.w * k) end
  if r.h then r.region:SetHeight(r.h * k) end
end

function qa.Rect(region, parent, x, y, w, h)
  local r = { region = region, parent = parent, x = x, y = y, w = w, h = h }
  table.insert(qa.rects, r)
  if qa.k then qa.ApplyRect(r) end
  return r
end

function qa.FontRecord()
  if qa.font then return qa.font end
  local path = "Fonts\\FRIZQT__.TTF"
  local probe = Global("GameFontNormal")
  if probe and type(probe.GetFont) == "function" then
    local ok, f = pcall(probe.GetFont, probe)
    if ok and type(f) == "string" and f ~= "" then path = f end
  end
  qa.font = path
  return path
end

function qa.ApplyText(t)
  local k = qa.k
  local region = t.region
  region:SetFont(qa.FontRecord(), t.size * k, "")
  region:ClearAllPoints()
  if t.point == "CENTER" then
    region:SetPoint("CENTER", t.parent, "TOPLEFT", t.x * k, -t.y * k)
  elseif t.point == "RIGHT" then
    region:SetPoint("RIGHT", t.parent, "TOPLEFT", t.x * k, -t.y * k)
  else
    region:SetPoint("LEFT", t.parent, "TOPLEFT", t.x * k, -t.y * k)
  end
  if t.fit then
    region:SetWidth(t.fit * k)
  end
end

function qa.Text(parent, size, color, point, x, y, fit)
  local region = parent:CreateFontString(nil, "OVERLAY")
  region:SetJustifyH(point)
  region:SetTextColor(color[1], color[2], color[3])
  region:SetShadowColor(0, 0, 0, 0.85)
  region:SetShadowOffset(1, -1)
  local t = { region = region, parent = parent, size = size, color = color,
    point = point, x = x, y = y, fit = fit }
  table.insert(qa.texts, t)
  if qa.k then qa.ApplyText(t) end
  return t
end

function qa.SetText(t, text)
  t.region:SetText(text or "")
  if t.fit and qa.k then
    t.region:SetFont(qa.FontRecord(), t.size * qa.k, "")
    local w = tonumber(t.region:GetStringWidth()) or 0
    local maxW = t.fit * qa.k
    if w > maxW and w > 0 then
      t.region:SetFont(qa.FontRecord(), math.max(8, t.size * qa.k * (maxW / w)), "")
    end
  end
end

function qa.Texture(parent, layer, name, x, y, w, h)
  local tex = parent:CreateTexture(nil, layer)
  if name then tex:SetTexture(ART .. name) end
  local r = qa.Rect(tex, parent, x, y, w, h)
  return tex, r
end

function qa.Section(page, y, text)
  local _, line = qa.Texture(page, "ARTWORK", "line", 28, y + 15, 532, 8)
  local label = qa.Text(page, 21, qa.gold, "LEFT", 28, y, 532)
  qa.SetText(label, text)
  local s = { line = line, label = label }
  table.insert(qa.sections, s)
  return s
end

function qa.PlaceSection(s, y)
  s.line.y = y + 15
  s.label.y = y
  if qa.k then
    qa.ApplyRect(s.line)
    qa.ApplyText(s.label)
  end
end

function qa.ScreenHeight()
  local h = UIParent and UIParent:GetHeight()
  if type(h) == "number" and h > 0 then return h end
  return 1070
end

function qa.Layout()
  local k = qa.ScreenHeight() / qa.height
  if qa.k == k then return end
  qa.k = k
  qa.drawer:SetWidth(qa.width * k)
  qa.drawer:SetHeight(qa.height * k)
  local i
  for i = 1, table.getn(qa.rects) do qa.ApplyRect(qa.rects[i]) end
  for i = 1, table.getn(qa.texts) do qa.ApplyText(qa.texts[i]) end
  if qa.slots then
    for i = 1, table.getn(qa.slots) do qa.SetText(qa.slots[i].label, qa.slots[i].labelText) end
  end
  if qa.tabs then
    local name
    for name in pairs(qa.tabs) do qa.SetText(qa.tabs[name], qa.tabs[name].region:GetText()) end
  end
end

function qa.IsOpen()
  return qa.open and true or false
end

function qa.Open()
  if qa.open then return end
  if not qa.Build() then return end
  qa.open = true
  qa.Layout()
  qa.drawer:ClearAllPoints()
  qa.drawer:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
  qa.drawer:Show()
  if qa.catcher then qa.catcher:Show() end
  qa.SetPage("game")
  qa.Refresh()
end

function qa.Close()
  if not qa.open then return end
  qa.open = nil
  if qa.drawer then qa.drawer:Hide() end
  if qa.catcher then qa.catcher:Hide() end
end

function qa.Toggle()
  if qa.open then qa.Close() else qa.Open() end
end

function qa.Shade(slot)
  if slot.on or slot.pressed then
    slot.bed:Hide()
    slot.selected:Show()
    slot.label.region:SetTextColor(qa.gold[1], qa.gold[2], qa.gold[3])
  else
    slot.bed:Show()
    slot.selected:Hide()
    slot.label.region:SetTextColor(qa.white[1], qa.white[2], qa.white[3])
  end
end

function qa.SetSlotPlace(slot, column, y)
  local x = column == 1 and qa.leftCol or qa.rightCol
  slot.column = column
  slot.rect.x, slot.rect.y = x, y
  local iconX = slot.iconRect.w and (20 + (82 - slot.iconRect.w) / 2) or 20
  slot.iconRect.x = iconX
  slot.label.x = 104
  slot.label.y = slot.height / 2
  if slot.pillRect then
    slot.pillRect.x = qa.slotWidth - 66
    slot.pillRect.y = 6
  end
  if qa.k then
    qa.ApplyRect(slot.rect)
    qa.ApplyRect(slot.iconRect)
    qa.ApplyText(slot.label)
    if slot.pillRect then qa.ApplyRect(slot.pillRect) end
  end
end

function qa.CreateSlot(page, iconSize, click, height)
  height = height or qa.slotHeight
  local button = CreateFrame("Button", nil, page)
  local rect = qa.Rect(button, page, 0, 0, qa.slotWidth, height)
  local bed = qa.Texture(button, "BORDER", "button", -6, -8, qa.slotWidth + 12, height + 15)
  local selected = qa.Texture(button, "BORDER", "button-selected", -6, -8, qa.slotWidth + 12, height + 15)
  selected:Hide()

  local icon = button:CreateTexture(nil, "ARTWORK")
  local iconRect = qa.Rect(icon, button, 20, height / 2 - iconSize / 2, iconSize, iconSize)
  local label = qa.Text(button, 26, qa.white, "LEFT", 104, height / 2, qa.slotWidth - 118)

  local slot = {
    button = button, rect = rect, height = height,
    bed = bed, selected = selected,
    icon = icon, iconRect = iconRect,
    label = label,
  }
  button:EnableMouse(true)
  button:SetScript("OnMouseDown", function()
    slot.pressed = true
    qa.Shade(slot)
  end)
  button:SetScript("OnMouseUp", function()
    slot.pressed = nil
    qa.Shade(slot)
  end)
  button:SetScript("OnLeave", function()
    if slot.pressed then
      slot.pressed = nil
      qa.Shade(slot)
    end
  end)
  button:SetScript("OnClick", click)
  return slot
end

function qa.RunSlot(i)
  local slot = qa.slots[i]
  if slot and slot.key and qa.toggles[slot.key] then
    slot.expect = not slot.native
    slot.expectUntil = GetTime() + qa.expectTime
    qa.RefreshSlot(i)
  end
  local button = Global("QuickActionsButton" .. i)
  local handler = button and type(button.GetScript) == "function" and button:GetScript("OnClick")
  if type(handler) == "function" then
    local oldThis, oldArg1 = this, arg1
    this, arg1 = button, "LeftButton"
    pcall(handler, button, "LeftButton")
    this, arg1 = oldThis, oldArg1
  end
end

function qa.TitleCase(text)
  return string.gsub(" " .. string.lower(text), "%s(%l)", function(c)
    return " " .. string.upper(c)
  end):sub(2)
end

function qa.RefreshSlot(i)
  local slot = qa.slots[i]
  if not slot then return end
  local name = "QuickActionsButton" .. i
  local button = Global(name)
  if not button then return end

  local key = SlotKey(i)
  if key ~= slot.key then
    slot.key = key
    local text = (key and key ~= "" and CallGlobal("HUD_QuickActionLabel", key))
      or (key and key ~= "" and qa.TitleCase(key)) or ("Slot " .. i)
    slot.labelText = text
    qa.SetText(slot.label, text)

    local art = key and qa.icons[key]
    local path = art and (ART .. "icon-" .. art)
    if not path then
      local iconTex = Global(name .. "Icon")
      local ok, p = iconTex and pcall(iconTex.GetTexture, iconTex)
      if ok and type(p) == "string" and p ~= "" then path = p end
    end
    if path then
      slot.icon:SetTexture(path)
      if art then
        slot.icon:SetTexCoord(0, 1, 0, 1)
      else
        slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      end
      slot.icon:Show()
    else
      slot.icon:Hide()
    end
    slot.iconRect.w = art and 76 or 56
    slot.iconRect.h = slot.iconRect.w
    slot.iconRect.y = qa.slotHeight / 2 - slot.iconRect.h / 2
    qa.SetSlotPlace(slot, slot.column, slot.rect.y)
  end

  local active = Global(name .. "Active")
  local on = active and active:IsShown() and true or false
  slot.native = on
  if slot.expect ~= nil then
    if slot.expect == on or GetTime() >= slot.expectUntil then
      slot.expect = nil
    else
      on = slot.expect
    end
  end
  slot.on = on
  qa.Shade(slot)
  if on then slot.pill:Show() else slot.pill:Hide() end
end

function qa.Refresh()
  if not qa.open or not qa.drawer then return end
  if qa.page == "actions" then
    local i
    for i = 1, SlotCount() do
      if qa.slots[i] then pcall(qa.RefreshSlot, i) end
    end
  elseif qa.page == "game" and qa.micro then
    pcall(qa.micro.Update)
  end
end

function qa.SetTab(page)
  local x = qa.tabX[page]
  if not x then return end
  qa.tabRect.x = x
  if qa.k then qa.ApplyRect(qa.tabRect) end
  local name, label
  for name, label in pairs(qa.tabs) do
    local c = (name == page) and qa.white or qa.grey
    label.region:SetTextColor(c[1], c[2], c[3])
  end
end

function qa.SetPage(page)
  if not qa.tabX[page] then page = "actions" end
  qa.page = page
  if not qa.drawer then return end
  qa.SetTab(page)
  local name
  for name in pairs(qa.pages) do
    if name == page then qa.pages[name]:Show() else qa.pages[name]:Hide() end
  end
  qa.Refresh()
end

function qa.BuildActions(page)
  qa.Section(page, 238, M.L("TARGETING"))
  qa.Section(page, 555, M.L("MOVEMENT_DISPLAY"))

  qa.slots = {}
  local count = SlotCount()
  local i
  for i = 1, count do
    local slotIndex = i
    local slot = qa.CreateSlot(page, 56, function() qa.RunSlot(slotIndex) end)
    slot.pill = CreateFrame("Frame", nil, slot.button)
    slot.pillRect = qa.Rect(slot.pill, slot.button, qa.slotWidth - 66, 6, 56, 30)
    qa.Texture(slot.pill, "BORDER", "toggle-on", 0, 0, 56, 30)
    local on = qa.Text(slot.pill, 17, qa.white, "CENTER", 28, 15, 48)
    qa.SetText(on, M.L("ON"))
    slot.pill:Hide()

    local order = count + 1 - i
    local row = order <= 4 and math.floor((order - 1) / 2) or math.floor((order - 5) / 2)
    local col = (order - 1) % 2 + 1
    local topY = order <= 4 and qa.top or (555 + qa.drop)
    qa.SetSlotPlace(slot, col, topY + row * (qa.slotHeight + qa.rowGap))
    qa.slots[i] = slot
  end
end

function qa.Build()
  if qa.drawer then return true end
  local drawer = CreateFrame("Frame", "MobileMenuFrame", UIParent)
  drawer:Hide()
  drawer:SetFrameStrata("DIALOG")
  drawer:EnableMouse(true)
  qa.drawer = drawer

  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:Hide()
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("DIALOG")
  catcher:SetFrameLevel(math.max(1, drawer:GetFrameLevel() - 1))
  catcher:EnableMouse(true)
  catcher:SetScript("OnClick", qa.Close)
  qa.catcher = catcher

  qa.Texture(drawer, "BORDER", "panel", 0, 0, qa.width, qa.height)
  local faction = type(UnitFactionGroup) == "function" and UnitFactionGroup("player")
  local emblem = qa.Texture(drawer, "ARTWORK",
    faction == "Alliance" and "alliance" or "horde", 24, 34, 88, 88)
  emblem:SetVertexColor(1, 1, 1, 0.07)
  qa.Texture(drawer, "ARTWORK", "line", 90, 96, 460, 8)
  local title = qa.Text(drawer, 45, qa.gold, "CENTER", 286, 57, 400)
  qa.SetText(title, M.L("QUICK_MENU"))

  local close = CreateFrame("Button", nil, drawer)
  qa.Rect(close, drawer, 507, 19, 70, 70)
  close:EnableMouse(true)
  close:SetScript("OnClick", qa.Close)
  qa.Texture(close, "BORDER", "close", 6, 10, 57, 57)

  local bar = CreateFrame("Frame", nil, drawer)
  qa.Rect(bar, drawer, 0, 115, qa.width, 80)
  qa.Texture(bar, "BORDER", "tab", 24, 4, 538, 71)

  local chosen = CreateFrame("Frame", nil, drawer)
  qa.tabRect = qa.Rect(chosen, drawer, qa.tabX.game, qa.tabTop, qa.tabWidth, qa.tabHeight)
  chosen:SetFrameLevel(drawer:GetFrameLevel() + 2)
  qa.Texture(chosen, "BORDER", "tab-selected-third", 0, 0, qa.tabWidth, qa.tabHeight)

  qa.tabs, qa.pages = {}, {}
  local function Tab(page, x, text)
    local button = CreateFrame("Button", nil, drawer)
    qa.Rect(button, drawer, x, 115, qa.tabWidth, 80)
    button:SetFrameLevel(drawer:GetFrameLevel() + 20)
    button:EnableMouse(true)
    button:SetScript("OnClick", function() qa.SetPage(page) end)
    local label = qa.Text(button, 28, qa.white, "CENTER", qa.tabWidth / 2, 40, 230)
    qa.SetText(label, text)
    qa.tabs[page] = label
    qa.pages[page] = CreateFrame("Frame", nil, drawer)
    qa.Rect(qa.pages[page], drawer, 0, 0, qa.width, qa.height)
  end
  Tab("game", 24, M.L("GAME_MENU"))
  Tab("actions", 293, M.L("ACTIONS"))

  qa.actionsPage = qa.pages.actions
  qa.gamePage = qa.pages.game
  qa.BuildActions(qa.actionsPage)

  local watch = CreateFrame("Frame", nil, drawer)
  local last = 0
  watch:SetScript("OnUpdate", function()
    if not qa.open then return end
    local now = GetTime()
    if now - last < 0.25 then return end
    last = now
    qa.Layout()
    CallGlobal("HUD_RefreshQuickActions")
    qa.Refresh()
  end)
  return true
end

local function IsBezel(frame)
  if frame:GetObjectType() ~= "Frame" then return false end
  local regions = { frame:GetRegions() }
  if table.getn(regions) ~= 1 or regions[1]:GetObjectType() ~= "Texture" then
    return false
  end
  local path = regions[1]:GetTexture()
  return type(path) == "string"
    and string.find(string.lower(path), "ui-quickslot2", 1, true) ~= nil
end

function qa.BuryFrame(frame)
  if not frame then return end
  if not qa.holder then
    qa.holder = CreateFrame("Frame", nil, UIParent)
    qa.holder:Hide()
  end
  if frame:GetParent() ~= qa.holder then
    frame:SetParent(qa.holder)
  end
  if frame:IsShown() then frame:Hide() end
end

function qa.Bury(name)
  qa.BuryFrame(Global(name))
end

function qa.HideButtonBezel()
  local btn = Global("QuickActionsButton")
  if btn and btn:GetParent() ~= qa.holder then
    qa.btnParent = btn:GetParent()
    local x, y = btn:GetCenter()
    if x and y then qa.btnX, qa.btnY = x, y end
  end
  if not qa.btnParent or not qa.btnX then return end
  local children = { qa.btnParent:GetChildren() }
  local n
  for n = 1, table.getn(children) do
    local child = children[n]
    local ok, bezel = pcall(IsBezel, child)
    if ok and bezel then
      local x, y = child:GetCenter()
      if x and y and math.abs(x - qa.btnX) < 4 and math.abs(y - qa.btnY) < 4 then
        qa.BuryFrame(child)
      end
    end
  end
end

function qa.HideNativeDrawer()
  qa.Bury("QuickActionsDrawer")
  qa.HideButtonBezel()
  qa.Bury("QuickActionsButton")
end

function qa.BuildMinimapButton()
  if qa.minimapBtn then return end
  local minimap = Global("Minimap")
  if not minimap then return end

  local btn = CreateFrame("Button", "MobileMenuMinimapButton", minimap)
  btn:SetWidth(36)
  btn:SetHeight(36)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel(8)
  local angle = math.rad(225)
  local radius = 80
  btn:SetPoint("CENTER", minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)

  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetWidth(24)
  bg:SetHeight(24)
  bg:SetPoint("CENTER", btn, "CENTER", 0, 0)

  local icon = btn:CreateTexture(nil, "ARTWORK")
  local faction = type(UnitFactionGroup) == "function" and UnitFactionGroup("player")
  icon:SetTexture(ART .. (faction == "Alliance" and "alliance" or "horde"))
  icon:SetWidth(22)
  icon:SetHeight(22)
  icon:SetPoint("CENTER", btn, "CENTER", 0, 0)

  local border = btn:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetWidth(58)
  border:SetHeight(58)
  border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  btn:EnableMouse(true)
  btn:SetScript("OnClick", qa.Toggle)
  btn:SetScript("OnEnter", function()
    local tip = Global("GameTooltip")
    if tip then
      tip:SetOwner(btn, "ANCHOR_LEFT")
      tip:SetText(M.L("QUICK_MENU"))
      tip:Show()
    end
  end)
  btn:SetScript("OnLeave", function()
    local tip = Global("GameTooltip")
    if tip then tip:Hide() end
  end)

  qa.minimapBtn = btn
end

function qa.Attach()
  qa.HideNativeDrawer()
  qa.BuildMinimapButton()
end

local driver = CreateFrame("Frame", nil, UIParent)
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", function() pcall(qa.Attach) end)

local poll = CreateFrame("Frame", nil, UIParent)
local elapsed = 0
poll:SetScript("OnUpdate", function()
  elapsed = elapsed + (arg1 or 0)
  if elapsed < 0.5 then return end
  elapsed = 0
  pcall(qa.Attach)
end)
