local MAX_LOG_LINES = 1000
local SHOW_LINES = 50
local COPY_PAGE_SIZE = 20

-- 窗口大小与默认位置配置（仅在未拖动保存过位置时生效）
-- 可选锚点: "TOPLEFT"(左上) "TOP"(上) "TOPRIGHT"(右上) "LEFT"(左) "CENTER"(居中) "RIGHT"(右) "BOTTOMLEFT"(左下) "BOTTOM"(下) "BOTTOMRIGHT"(右下)
-- 依次为: 窗口自身锚点, 相对UIParent锚点, X偏移(右正左负), Y偏移(上正下负)
local MAIN_WIDTH, MAIN_HEIGHT = 540, 660
local MAIN_POINT, MAIN_REL_POINT, MAIN_X, MAIN_Y = "CENTER", "CENTER", 0, 0
local COPY_WIDTH, COPY_HEIGHT = 480, 420
local COPY_POINT, COPY_REL_POINT, COPY_X, COPY_Y = "CENTER", "CENTER", 0, 0

-- 聊天字体配置（CHAT_FONT_PATH 设为 nil 则自动沿用客户端默认聊天字体，也可填如 "Fonts\\ZYKai_T.ttf"）
local CHAT_FONT_PATH  = "Interface\\AddOns\\Fonts\\FZLTLC.TTF"
local CHAT_FONT_SIZE  = IsAndroidClient() and 18 or 12
local CHAT_FONT_FLAGS = ""                 -- 可选: "", "OUTLINE", "THICKOUTLINE"

local DEFAULT_CHANNELS = {
  { id = "WHISPER",   name = "密语", events = { "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" } },
  { id = "PARTY",     name = "小队", events = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" } },
  { id = "RAID",      name = "团队", events = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING" } },
  { id = "GUILD",     name = "公会", events = { "CHAT_MSG_GUILD" } },
  { id = "OFFICER",   name = "官员", events = { "CHAT_MSG_OFFICER" } },
  { id = "BG",        name = "战场", events = { "CHAT_MSG_BATTLEGROUND", "CHAT_MSG_BATTLEGROUND_LEADER" } },
  { id = "SAY",       name = "说",   events = { "CHAT_MSG_SAY", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" } },
  { id = "YELL",      name = "大喊", events = { "CHAT_MSG_YELL" } },
  { id = "LOOT",      name = "拾取", events = { "CHAT_MSG_LOOT", "CHAT_MSG_MONEY" } },
  { id = "SYSTEM",    name = "系统", events = { "CHAT_MSG_SYSTEM" } },
  { id = "OUTPUT",    name = "输出", events = {} },
}

local EVENT_TO_CHAN = {}
for _, ch in ipairs(DEFAULT_CHANNELS) do
  for _, ev in ipairs(ch.events) do
    EVENT_TO_CHAN[ev] = ch.id
  end
end

local LOCAL_TO_ENG_CLASS = {
  ["战士"] = "WARRIOR", ["圣骑士"] = "PALADIN", ["猎人"] = "HUNTER",
  ["盗贼"] = "ROGUE",   ["潜行者"] = "ROGUE",   ["牧师"] = "PRIEST",
  ["萨满"] = "SHAMAN",  ["萨满祭司"] = "SHAMAN", ["法师"] = "MAGE",
  ["术士"] = "WARLOCK", ["德鲁伊"] = "DRUID",
}

local currentChan = "WHISPER"
local scrollPos = 0
local copyPageEnd = 0
local showMainTimestamps = true
local showCopyTimestamps = false
local initialized = false
local chanButtons = {}
local classColorCache = {}
local playerLevelCache = {}
local mainFrame, msgFrame, titleText, lineText, toggleBtn, tsBtn, copyFrame, copyScroll, copyEdit, copyLenText, copyPrevBtn, copyNextBtn
local CreateMainUI

local function InitDB()
  if type(ElephantDB) ~= "table" then ElephantDB = {} end
  ElephantDB.logs = ElephantDB.logs or {}
  ElephantDB.disabled = ElephantDB.disabled or {}
  ElephantDB.minimapPos = ElephantDB.minimapPos or 225
  for _, ch in ipairs(DEFAULT_CHANNELS) do
    ElephantDB.logs[ch.id] = ElephantDB.logs[ch.id] or {}
  end
end

local function AddLogHeader(cid)
  if ElephantDB.disabled[cid] then return end
  ElephantDB.logs[cid] = ElephantDB.logs[cid] or {}
  local list = ElephantDB.logs[cid]
  local msg = "记录开始于 " .. (UnitName("player") or "") .. " " .. date("%Y/%m/%d %H:%M:%S") .. "。"
  local total = #list
  if total > 0 then
    if list[total].hdr then
      list[total] = { t = time(), ev = "CHAT_MSG_SYSTEM", m = msg, hdr = true }
      return
    else
      table.insert(list, { m = " " })
      table.insert(list, { m = " " })
    end
  end
  table.insert(list, { t = time(), ev = "CHAT_MSG_SYSTEM", m = msg, hdr = true })
  while #list > MAX_LOG_LINES do
    table.remove(list, 1)
  end
end

local function ApplyWindowPos(frame, savedPos, defPoint, defRelPoint, defX, defY)
  frame:ClearAllPoints()
  if savedPos and savedPos.p then
    frame:SetPoint(savedPos.p, UIParent, savedPos.rp or savedPos.p, savedPos.x or 0, savedPos.y or 0)
  else
    frame:SetPoint(defPoint, UIParent, defRelPoint, defX, defY)
  end
end

local function SaveWindowPos(frame)
  local p, _, rp, x, y = frame:GetPoint()
  return { p = p or "CENTER", rp = rp or "CENTER", x = x or 0, y = y or 0 }
end

local function CreateTitleTag(frame, text)
  local box = CreateFrame("Frame", nil, frame)
  box:SetWidth(140) box:SetHeight(22)
  box:SetPoint("TOP", frame, "TOP", 0, 10)
  box:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  box:SetBackdropColor(0, 0, 0, 0.85)
  box:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
  local fs = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("CENTER", box, "CENTER", 0, 0)
  fs:SetText(text)
end

local function CacheUnitClass(unit)
  if UnitExists(unit) and UnitIsPlayer(unit) then
    local name = UnitName(unit)
    local _, eng = UnitClass(unit)
    if name and eng and RAID_CLASS_COLORS[eng] then
      local c = RAID_CLASS_COLORS[eng]
      classColorCache[name] = string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
    end
    local lvl = UnitLevel(unit)
    if name and lvl and lvl > 0 then
      playerLevelCache[name] = lvl
    end
  end
end

local function CacheGuildClasses()
  if not (IsInGuild and IsInGuild()) then return end
  local num = GetNumGuildMembers(true) or 0
  for i = 1, num do
    local gName, _, _, gLevel, gClass = GetGuildRosterInfo(i)
    if gName then
      if gLevel and gLevel > 0 then
        playerLevelCache[gName] = gLevel
      end
      if gClass then
        local eng = LOCAL_TO_ENG_CLASS[gClass] or string.upper(gClass)
        local c = RAID_CLASS_COLORS[eng]
        if c then
          classColorCache[gName] = string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
        end
      end
    end
  end
end

local function RefreshKnownUnits()
  CacheUnitClass("player")
  CacheUnitClass("target")
  CacheUnitClass("mouseover")
  for i = 1, GetNumRaidMembers() do CacheUnitClass("raid" .. i) end
  for i = 1, GetNumPartyMembers() do CacheUnitClass("party" .. i) end
end

local function GetPlayerClassHex(name)
  if not name or name == "" then return nil end
  if classColorCache[name] then return classColorCache[name] end
  RefreshKnownUnits()
  if not classColorCache[name] then
    CacheGuildClasses()
  end
  return classColorCache[name]
end

local function GetPlayerLevel(name)
  if not name or name == "" then return nil end
  if playerLevelCache[name] then return playerLevelCache[name] end
  RefreshKnownUnits()
  if not playerLevelCache[name] then
    CacheGuildClasses()
  end
  return playerLevelCache[name]
end

local function StripChatCodes(text)
  text = string.gsub(text, "|H.-|h(.-)|h", "%1")
  text = string.gsub(text, "|c%x%x%x%x%x%x%x%x(.-)|r", "%1")
  return text
end

local function FormatLine(entry, withTime, forCopy)
  local prefix = ""
  if withTime and entry.t then
    prefix = "|cff878787" .. date("%H:%M:%S", entry.t) .. "|r "
  end
  if entry.f and entry.f ~= "" then
    prefix = prefix .. "<" .. entry.f .. "> "
  end

  local msg = entry.m or ""
  if entry.s and entry.s ~= "" then
    local sender = entry.s
    local lvl = entry.lvl or GetPlayerLevel(sender)
    local displayName = lvl and (sender .. ":" .. lvl) or sender
    local color = entry.c or GetPlayerClassHex(sender)
    local linkText = forCopy and displayName or ("|Hplayer:" .. sender .. "|h" .. displayName .. "|h")
    local nameText = color and (color .. linkText .. "|r") or linkText

    if entry.ev == "CHAT_MSG_EMOTE" then
      msg = prefix .. nameText .. " " .. msg
    elseif entry.ev == "CHAT_MSG_WHISPER_INFORM" then
      msg = prefix .. "发送给 [" .. nameText .. "]: " .. msg
    elseif entry.ev == "CHAT_MSG_WHISPER" then
      msg = prefix .. "[" .. nameText .. "] 密语: " .. msg
    else
      msg = prefix .. "[" .. nameText .. "]: " .. msg
    end
  else
    msg = prefix .. msg
  end

  if forCopy then
    return StripChatCodes(msg)
  end
  return msg
end

local function GetChannelColor(id)
  if id == "OUTPUT" then
    return 1, 1, 1
  end
  local key = (id == "BG") and "BATTLEGROUND" or id
  local info = ChatTypeInfo[key] or ChatTypeInfo["CHANNEL"] or { r = 1, g = 1, b = 1 }
  return info.r, info.g, info.b
end

local function RefreshMain()
  if not mainFrame or not mainFrame:IsVisible() then return end
  local list = ElephantDB.logs[currentChan] or {}
  local total = #list
  if total == 0 then
    scrollPos = 0
  elseif scrollPos == 0 or scrollPos > total then
    scrollPos = total
  end

  local r, g, b = GetChannelColor(currentChan)
  local name = currentChan
  for _, ch in ipairs(DEFAULT_CHANNELS) do
    if ch.id == currentChan then name = ch.name break end
  end
  titleText:SetText("< " .. name .. " >")
  titleText:SetTextColor(r, g, b)
  lineText:SetText(scrollPos .. " / " .. total)
  toggleBtn:SetText(ElephantDB.disabled[currentChan] and "启用" or "禁用")
  if tsBtn then
    tsBtn:SetText(showMainTimestamps and "隐藏时间" or "显示时间")
  end

  for cid, btn in pairs(chanButtons) do
    if cid == currentChan then
      btn:LockHighlight()
    else
      btn:UnlockHighlight()
    end
    btn:SetAlpha(ElephantDB.disabled[cid] and 0.4 or 1)
  end

  msgFrame:Clear()
  if total > 0 then
    local startIdx = math.max(1, scrollPos - SHOW_LINES + 1)
    for i = startIdx, scrollPos do
      if list[i] then
        local lr, lg, lb = r, g, b
        if list[i].r and list[i].g and list[i].b then
          lr, lg, lb = list[i].r, list[i].g, list[i].b
        elseif list[i].ev == "CHAT_MSG_SYSTEM" and currentChan ~= "SYSTEM" then
          lr, lg, lb = GetChannelColor("SYSTEM")
        end
        msgFrame:AddMessage(FormatLine(list[i], showMainTimestamps, false), lr, lg, lb)
      end
    end
  end
end

local function ScrollLogs(deltaLines)
  local total = #(ElephantDB.logs[currentChan] or {})
  if total == 0 then
    scrollPos = 0
  else
    scrollPos = math.max(1, math.min(total, scrollPos + deltaLines))
  end
  RefreshMain()
end

local function SwitchChannel(id)
  currentChan = id
  ElephantDB.logs[id] = ElephantDB.logs[id] or {}
  scrollPos = #(ElephantDB.logs[id])
  RefreshMain()
end

local function ToggleMainUI()
  if not mainFrame then CreateMainUI() end
  if mainFrame:IsVisible() then
    mainFrame:Hide()
  else
    mainFrame:Show()
    RefreshMain()
  end
end

local function ShowCopyWindow(keepPage)
  local function ScrollCopy(delta)
    if not copyScroll then return end
    local maxS = copyScroll:GetVerticalScrollRange() or 0
    if maxS > 0 then
      local cur = copyScroll:GetVerticalScroll() or 0
      local nxt = math.max(0, math.min(maxS, cur - (delta or 0) * 40))
      copyScroll:SetVerticalScroll(nxt)
      local sb = getglobal("ElephantCopyScrollScrollBar")
      if sb then
        sb:SetMinMaxValues(0, maxS)
        sb:SetValue(nxt)
      end
    elseif delta and delta ~= 0 then
      local total = #(ElephantDB.logs[currentChan] or {})
      if delta > 0 and copyPageEnd > COPY_PAGE_SIZE then
        copyPageEnd = math.max(math.min(total, COPY_PAGE_SIZE), copyPageEnd - COPY_PAGE_SIZE)
        ShowCopyWindow(true)
      elseif delta < 0 and copyPageEnd < total then
        copyPageEnd = math.min(total, copyPageEnd + COPY_PAGE_SIZE)
        ShowCopyWindow(true)
      end
    end
  end

  if not copyFrame then
    copyFrame = CreateFrame("Frame", "ElephantCopyFrame", UIParent)
    copyFrame:SetWidth(COPY_WIDTH) copyFrame:SetHeight(COPY_HEIGHT)
    ApplyWindowPos(copyFrame, ElephantDB.copyPos, COPY_POINT, COPY_REL_POINT, COPY_X, COPY_Y)
    copyFrame:SetFrameStrata("DIALOG")
    copyFrame:SetMovable(true) copyFrame:EnableMouse(true)
    copyFrame:RegisterForDrag("LeftButton")
    copyFrame:SetScript("OnDragStart", function() this:StartMoving() end)
    copyFrame:SetScript("OnDragStop", function()
      this:StopMovingOrSizing()
      ElephantDB.copyPos = SaveWindowPos(this)
    end)
    copyFrame:SetBackdrop({ bgFile = "Interface\\ChatFrame\\ChatFrameBackground" })
    copyFrame:SetBackdropColor(0, 0, 0, 0.72)
    CreateTitleTag(copyFrame, "复制窗口")

    local modeText = copyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    modeText:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 14, -18)
    modeText:SetText("纯文本")

    copyLenText = copyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    copyLenText:SetPoint("TOPRIGHT", copyFrame, "TOPRIGHT", -14, -18)

    local copyBox = CreateFrame("Frame", nil, copyFrame)
    copyBox:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 10, -34)
    copyBox:SetPoint("BOTTOMRIGHT", copyFrame, "BOTTOMRIGHT", -10, 40)
    copyBox:SetBackdrop({
      bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    copyBox:SetBackdropColor(0, 0, 0, 0.55)
    copyBox:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
    copyBox:EnableMouseWheel(true)
    copyBox:SetScript("OnMouseWheel", function() ScrollCopy(arg1) end)

    copyScroll = CreateFrame("ScrollFrame", "ElephantCopyScroll", copyBox, "UIPanelScrollFrameTemplate")
    copyScroll:SetPoint("TOPLEFT", copyBox, "TOPLEFT", 8, -8)
    copyScroll:SetPoint("BOTTOMRIGHT", copyBox, "BOTTOMRIGHT", -28, 8)
    copyScroll:EnableMouseWheel(true)
    copyScroll:SetScript("OnMouseWheel", function() ScrollCopy(arg1) end)

    copyEdit = CreateFrame("EditBox", "ElephantCopyEditBox", copyScroll)
    copyEdit:SetWidth(COPY_WIDTH - 64)
    copyEdit:SetHeight(COPY_HEIGHT - 90)
    copyEdit:SetMultiLine(true) copyEdit:SetAutoFocus(false)
    copyEdit:SetFontObject(ChatFontNormal)
    copyEdit:SetFont(CHAT_FONT_PATH or ChatFontNormal:GetFont(), CHAT_FONT_SIZE, CHAT_FONT_FLAGS)
    copyEdit:SetTextColor(1, 1, 1, 1)
    copyEdit:SetFrameLevel(copyScroll:GetFrameLevel() + 2)
    copyEdit:EnableMouseWheel(true)
    copyEdit:SetScript("OnMouseWheel", function() ScrollCopy(arg1) end)
    copyEdit:SetScript("OnTextChanged", function() copyScroll:UpdateScrollChildRect() end)
    copyEdit:SetScript("OnCursorChanged", function()
      local y = -(arg2 or 0)
      local offset = copyScroll:GetVerticalScroll() or 0
      local maxS = copyScroll:GetVerticalScrollRange() or 0
      if y < offset then
        copyScroll:SetVerticalScroll(math.max(0, y))
      else
        y = y + (arg4 or 18) - copyScroll:GetHeight()
        if y > offset then
          copyScroll:SetVerticalScroll(math.min(maxS, y))
        end
      end
      local sb = getglobal("ElephantCopyScrollScrollBar")
      if sb then
        sb:SetValue(copyScroll:GetVerticalScroll() or 0)
      end
    end)
    copyEdit:SetScript("OnMouseDown", function() this:SetFocus() end)
    copyEdit:SetScript("OnEscapePressed", function() copyFrame:Hide() end)
    copyScroll:SetScrollChild(copyEdit)

    local backBtn = CreateFrame("Button", nil, copyFrame, "UIPanelButtonTemplate")
    backBtn:SetWidth(60) backBtn:SetHeight(22)
    backBtn:SetPoint("BOTTOMLEFT", copyFrame, "BOTTOMLEFT", 10, 10)
    backBtn:SetText("返回")
    backBtn:SetScript("OnClick", function() copyFrame:Hide() end)

    copyPrevBtn = CreateFrame("Button", nil, copyFrame, "UIPanelButtonTemplate")
    copyPrevBtn:SetWidth(64) copyPrevBtn:SetHeight(22)
    copyPrevBtn:SetPoint("LEFT", backBtn, "RIGHT", 6, 0)
    copyPrevBtn:SetText("上一页")
    copyPrevBtn:SetScript("OnClick", function()
      local total = #(ElephantDB.logs[currentChan] or {})
      copyPageEnd = math.max(math.min(total, COPY_PAGE_SIZE), copyPageEnd - COPY_PAGE_SIZE)
      ShowCopyWindow(true)
    end)

    copyNextBtn = CreateFrame("Button", nil, copyFrame, "UIPanelButtonTemplate")
    copyNextBtn:SetWidth(64) copyNextBtn:SetHeight(22)
    copyNextBtn:SetPoint("LEFT", copyPrevBtn, "RIGHT", 6, 0)
    copyNextBtn:SetText("下一页")
    copyNextBtn:SetScript("OnClick", function()
      local total = #(ElephantDB.logs[currentChan] or {})
      copyPageEnd = math.min(total, copyPageEnd + COPY_PAGE_SIZE)
      ShowCopyWindow(true)
    end)

    local tsCheck = CreateFrame("CheckButton", "ElephantCopyTSCheck", copyFrame, "UICheckButtonTemplate")
    tsCheck:SetWidth(24) tsCheck:SetHeight(24)
    tsCheck:SetPoint("LEFT", copyNextBtn, "RIGHT", 8, 0)
    tsCheck:SetChecked(showCopyTimestamps)
    getglobal(tsCheck:GetName() .. "Text"):SetText("时间戳")
    tsCheck:SetScript("OnClick", function()
      showCopyTimestamps = this:GetChecked() and true or false
      ShowCopyWindow(true)
    end)

    local closeBtn = CreateFrame("Button", nil, copyFrame, "UIPanelButtonTemplate")
    closeBtn:SetWidth(60) closeBtn:SetHeight(22)
    closeBtn:SetPoint("BOTTOMRIGHT", copyFrame, "BOTTOMRIGHT", -10, 10)
    closeBtn:SetText("关闭")
    closeBtn:SetScript("OnClick", function() copyFrame:Hide() end)
  end

  local list = ElephantDB.logs[currentChan] or {}
  local total = #list
  if not keepPage or copyPageEnd == 0 or copyPageEnd > total then
    copyPageEnd = total
  end

  local endIdx = copyPageEnd
  local startIdx = (endIdx > 0) and math.max(1, endIdx - COPY_PAGE_SIZE + 1) or 0
  local lines = {}
  if endIdx > 0 then
    for i = startIdx, endIdx do
      if list[i] then
        table.insert(lines, FormatLine(list[i], showCopyTimestamps, true))
      end
    end
  end

  if total == 0 then
    copyLenText:SetText("0 / 0")
  else
    copyLenText:SetText(string.format("第 %d - %d 条 / 共 %d 条", startIdx, endIdx, total))
  end

  if copyPrevBtn then
    if startIdx <= 1 then copyPrevBtn:Disable() else copyPrevBtn:Enable() end
  end
  if copyNextBtn then
    if endIdx >= total then copyNextBtn:Disable() else copyNextBtn:Enable() end
  end

  local estLines = 0
  local bytesPerLine = math.max(20, math.floor((COPY_WIDTH - 64) / (CHAT_FONT_SIZE * 0.55)))
  for i = 1, #lines do
    estLines = estLines + math.max(1, math.ceil(string.len(lines[i]) / bytesPerLine))
  end
  local minH = copyScroll:GetHeight() or (COPY_HEIGHT - 90)
  local estH = estLines * (CHAT_FONT_SIZE + 5) + 20

  copyFrame:Show()
  copyEdit:SetHeight(math.max(minH, estH))
  copyEdit:SetText(table.concat(lines, "\n"))
  copyScroll:UpdateScrollChildRect()
  copyScroll:SetVerticalScroll(0)

  local maxS = copyScroll:GetVerticalScrollRange() or 0
  local sb = getglobal("ElephantCopyScrollScrollBar")
  if sb then
    sb:SetMinMaxValues(0, maxS)
    sb:SetValue(0)
  end

  copyEdit:SetFocus()
  copyEdit:HighlightText()
end

CreateMainUI = function()
  if mainFrame then return end
  mainFrame = CreateFrame("Frame", "ElephantMainFrame", UIParent)
  mainFrame:SetWidth(MAIN_WIDTH) mainFrame:SetHeight(MAIN_HEIGHT)
  ApplyWindowPos(mainFrame, ElephantDB.mainPos, MAIN_POINT, MAIN_REL_POINT, MAIN_X, MAIN_Y)
  mainFrame:SetMovable(true) mainFrame:EnableMouse(true)
  mainFrame:EnableMouseWheel(true)
  mainFrame:RegisterForDrag("LeftButton")
  mainFrame:SetScript("OnDragStart", function() this:StartMoving() end)
  mainFrame:SetScript("OnDragStop", function()
    this:StopMovingOrSizing()
    ElephantDB.mainPos = SaveWindowPos(this)
  end)
  mainFrame:SetBackdrop({ bgFile = "Interface\\ChatFrame\\ChatFrameBackground" })
  mainFrame:SetBackdropColor(0, 0, 0, 0.72)
  mainFrame:Hide()
  CreateTitleTag(mainFrame, "Elephant")

  local function OnWheel()
    ScrollLogs(-(arg1 or 0) * 3)
  end
  mainFrame:SetScript("OnMouseWheel", OnWheel)

  titleText = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  titleText:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 14, -18)

  lineText = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lineText:SetPoint("TOP", mainFrame, "TOP", -10, -19)

  local maxText = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  maxText:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -46, -19)
  maxText:SetText("上限: " .. MAX_LOG_LINES .. " 行")

  local chatBox = CreateFrame("Frame", nil, mainFrame)
  chatBox:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -36)
  chatBox:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -46, 40)
  chatBox:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  chatBox:SetBackdropColor(0, 0, 0, 0.55)
  chatBox:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)

  msgFrame = CreateFrame("ScrollingMessageFrame", nil, chatBox)
  msgFrame:SetPoint("TOPLEFT", chatBox, "TOPLEFT", 8, -8)
  msgFrame:SetPoint("BOTTOMRIGHT", chatBox, "BOTTOMRIGHT", -30, 8)
  msgFrame:SetFont(CHAT_FONT_PATH or ChatFontNormal:GetFont(), CHAT_FONT_SIZE, CHAT_FONT_FLAGS)
  msgFrame:SetJustifyH("LEFT")
  msgFrame:SetMaxLines(SHOW_LINES)
  msgFrame:SetFading(false)
  msgFrame:EnableMouseWheel(true)
  msgFrame:SetScript("OnMouseWheel", OnWheel)
  if msgFrame.SetHyperlinksEnabled then
    msgFrame:SetHyperlinksEnabled(true)
  end
  msgFrame:SetScript("OnHyperlinkClick", function(a1, a2, a3, a4)
    local link, text, button
    if type(a1) == "table" and type(a2) == "string" then
      link, text, button = a2, a3, a4
    else
      link, text, button = arg1 or a1, arg2 or a2, arg3 or a3
    end
    if not link then return end

    if string.sub(link, 1, 7) == "player:" then
      if button == "RightButton" then
        local name = string.sub(link, 8)
        if name and name ~= "" then
          if FriendsFrame_ShowDropdown then
            FriendsFrame_ShowDropdown(name, 1)
          elseif SetItemRef then
            SetItemRef(link, text, "RightButton")
          end
        end
      end
      return
    end

    if ChatFrame_OnHyperlinkShow then
      ChatFrame_OnHyperlinkShow(link, text, button)
    elseif SetItemRef then
      SetItemRef(link, text, button)
    end
  end)
  msgFrame:SetScript("OnHyperlinkEnter", function(a1, a2)
    local link = (type(a1) == "table" and type(a2) == "string") and a2 or (arg1 or a1)
    if type(link) == "string" and (string.find(link, "^item:") or string.find(link, "^enchant:") or string.find(link, "^quest:") or string.find(link, "^spell:")) then
      GameTooltip:SetOwner(this, "ANCHOR_CURSOR")
      pcall(GameTooltip.SetHyperlink, GameTooltip, link)
      GameTooltip:Show()
    end
  end)
  msgFrame:SetScript("OnHyperlinkLeave", function()
    GameTooltip:Hide()
  end)

  local upBtn = CreateFrame("Button", nil, chatBox)
  upBtn:SetWidth(24) upBtn:SetHeight(24)
  upBtn:SetPoint("TOPRIGHT", chatBox, "TOPRIGHT", -4, -6)
  upBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up")
  upBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Down")
  upBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  upBtn:SetScript("OnClick", function() ScrollLogs(-5) end)

  local downBtn = CreateFrame("Button", nil, chatBox)
  downBtn:SetWidth(24) downBtn:SetHeight(24)
  downBtn:SetPoint("TOP", upBtn, "BOTTOM", 0, -2)
  downBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
  downBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
  downBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  downBtn:SetScript("OnClick", function() ScrollLogs(5) end)

  local endBtn = CreateFrame("Button", nil, chatBox)
  endBtn:SetWidth(24) endBtn:SetHeight(24)
  endBtn:SetPoint("BOTTOMRIGHT", chatBox, "BOTTOMRIGHT", -4, 6)
  endBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up")
  endBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Down")
  endBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  endBtn:SetScript("OnClick", function()
    scrollPos = #(ElephantDB.logs[currentChan] or {})
    RefreshMain()
  end)

  local STEP = 34
  for idx, ch in ipairs(DEFAULT_CHANNELS) do
    local b = CreateFrame("Button", nil, mainFrame)
    b:SetWidth(32) b:SetHeight(32)
    b:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -10, -50 - (idx - 1) * STEP)
    local r, g, bl = GetChannelColor(ch.id)

    local bg = b:CreateTexture(nil, "ARTWORK")
    bg:SetAllPoints(b)
    bg:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
    bg:SetVertexColor(r, g, bl)

    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")

    local cid, cname = ch.id, ch.name
    b:SetScript("OnClick", function() SwitchChannel(cid) end)
    b:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:AddLine(cname, r, g, bl)
      if ElephantDB.disabled[cid] then
        GameTooltip:AddLine("状态: 已禁用", 1, 0.2, 0.2)
      else
        GameTooltip:AddLine("状态: 已启用", 0.2, 1, 0.2)
      end
      GameTooltip:AddLine("记录数: " .. #(ElephantDB.logs[cid] or {}), 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    chanButtons[cid] = b
  end

  local customBtn = CreateFrame("Button", nil, mainFrame)
  customBtn:SetWidth(32) customBtn:SetHeight(32)
  customBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -10, -50 - (#DEFAULT_CHANNELS) * STEP - 10)
  local ctex = customBtn:CreateTexture(nil, "ARTWORK")
  ctex:SetAllPoints(customBtn)
  ctex:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
  customBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  local dd = CreateFrame("Frame", "ElephantCustomDD", mainFrame, "UIDropDownMenuTemplate")
  UIDropDownMenu_Initialize(dd, function()
    for k in pairs(ElephantDB.logs) do
      if string.sub(k, 1, 1) == "#" then
        local chanKey = k
        local info = { text = chanKey, func = function() SwitchChannel(chanKey) end }
        UIDropDownMenu_AddButton(info)
      end
    end
  end, "MENU")
  customBtn:SetScript("OnClick", function() ToggleDropDownMenu(1, nil, dd, this, 0, 0) end)
  customBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:AddLine("自定义频道", 1, 0.82, 0)
    GameTooltip:Show()
  end)
  customBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local emptyBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
  emptyBtn:SetWidth(70) emptyBtn:SetHeight(22)
  emptyBtn:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", 10, 10)
  emptyBtn:SetText("清空")
  emptyBtn:SetScript("OnClick", function()
    ElephantDB.logs[currentChan] = {}
    scrollPos = 0
    RefreshMain()
  end)

  toggleBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
  toggleBtn:SetWidth(70) toggleBtn:SetHeight(22)
  toggleBtn:SetPoint("LEFT", emptyBtn, "RIGHT", 6, 0)
  toggleBtn:SetScript("OnClick", function()
    ElephantDB.disabled[currentChan] = not ElephantDB.disabled[currentChan]
    if ElephantDB.disabled[currentChan] then
      ElephantDB.logs[currentChan] = ElephantDB.logs[currentChan] or {}
      table.insert(ElephantDB.logs[currentChan], { t = time(), ev = "CHAT_MSG_SYSTEM", m = "记录停止。" })
    else
      AddLogHeader(currentChan)
    end
    scrollPos = #(ElephantDB.logs[currentChan] or {})
    RefreshMain()
  end)

  local copyBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
  copyBtn:SetWidth(70) copyBtn:SetHeight(22)
  copyBtn:SetPoint("LEFT", toggleBtn, "RIGHT", 6, 0)
  copyBtn:SetText("复制")
  copyBtn:SetScript("OnClick", function() ShowCopyWindow(false) end)

  tsBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
  tsBtn:SetWidth(76) tsBtn:SetHeight(22)
  tsBtn:SetPoint("LEFT", copyBtn, "RIGHT", 6, 0)
  tsBtn:SetScript("OnClick", function()
    showMainTimestamps = not showMainTimestamps
    RefreshMain()
  end)

  local closeBtn = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
  closeBtn:SetWidth(70) closeBtn:SetHeight(22)
  closeBtn:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, 10)
  closeBtn:SetText("关闭")
  closeBtn:SetScript("OnClick", function() mainFrame:Hide() end)
end

local function CreateMinimapButton()
  if ElephantMinimapBtn then return end
  local btn = CreateFrame("Button", "ElephantMinimapBtn", UIParent)
  btn:SetWidth(31) btn:SetHeight(31)
  btn:SetFrameStrata("HIGH")
  btn:SetFrameLevel(20)
  btn:SetMovable(true)
  btn:EnableMouse(true)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")
  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local border = btn:CreateTexture(nil, "OVERLAY")
  border:SetWidth(53) border:SetHeight(53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT", 0, 0)

  local icon = btn:CreateTexture(nil, "ARTWORK")
  icon:SetWidth(18) icon:SetHeight(18)
  icon:SetTexture("Interface\\AddOns\\Elephant\\icon.tga")
  icon:SetPoint("CENTER", 0, 0)

  local function UpdatePos()
    btn:ClearAllPoints()
    if Minimap and Minimap:IsVisible() and Minimap:GetCenter() then
      local rad = math.rad(ElephantDB.minimapPos or 225)
      btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * 80, math.sin(rad) * 80)
    else
      local p = ElephantDB.btnPos
      if p and p.p then
        btn:SetPoint(p.p, UIParent, p.rp or p.p, p.x or -140, p.y or -20)
      else
        btn:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -140, -20)
      end
    end
  end
  UpdatePos()
  btn:Show()

  btn:SetScript("OnClick", ToggleMainUI)
  btn:SetScript("OnDragStart", function()
    if Minimap and Minimap:IsVisible() and Minimap:GetCenter() then
      this:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local s = Minimap:GetEffectiveScale()
        ElephantDB.minimapPos = math.deg(math.atan2(py / s - my, px / s - mx)) % 360
        UpdatePos()
      end)
    else
      this:StartMoving()
    end
  end)
  btn:SetScript("OnDragStop", function()
    this:SetScript("OnUpdate", nil)
    this:StopMovingOrSizing()
    if not (Minimap and Minimap:IsVisible() and Minimap:GetCenter()) then
      ElephantDB.btnPos = SaveWindowPos(this)
    end
  end)
end

local chatEventDepth = 0
local outputHooked = false

local function WrapChatHandler(fnName)
  local orig = getglobal(fnName)
  if type(orig) ~= "function" then return end
  setglobal(fnName, function(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10)
    chatEventDepth = chatEventDepth + 1
    local ok, r1, r2, r3 = pcall(orig, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10)
    chatEventDepth = chatEventDepth - 1
    if not ok then error(r1) end
    return r1, r2, r3
  end)
end

local function HookChatOutput()
  if outputHooked then return end
  outputHooked = true

  WrapChatHandler("ChatFrame_OnEvent")
  WrapChatHandler("ChatFrame_MessageEventHandler")

  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    local origAdd = DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME.AddMessage = function(self, text, r, g, b, id, addToStart)
      origAdd(self, text, r, g, b, id, addToStart)
      if not ElephantDB or ElephantDB.disabled["OUTPUT"] then return end
      if chatEventDepth == 0 and text ~= nil then
        local msg = tostring(text)
        if msg ~= "" then
          ElephantDB.logs["OUTPUT"] = ElephantDB.logs["OUTPUT"] or {}
          local list = ElephantDB.logs["OUTPUT"]
          table.insert(list, { t = time(), ev = "CHAT_ADD_MESSAGE", m = msg, r = r, g = g, b = b })
          while #list > MAX_LOG_LINES do
            table.remove(list, 1)
          end
          if mainFrame and mainFrame:IsVisible() and currentChan == "OUTPUT" then
            scrollPos = #list
            RefreshMain()
          end
        end
      end
    end
  end
end

local f = CreateFrame("Frame")
f:RegisterEvent("VARIABLES_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
for ev in pairs(EVENT_TO_CHAN) do f:RegisterEvent(ev) end
f:RegisterEvent("CHAT_MSG_CHANNEL")

f:SetScript("OnEvent", function()
  local ev = event
  if ev == "VARIABLES_LOADED" or ev == "PLAYER_LOGIN" then
    if not initialized then
      initialized = true
      InitDB()
      for cid in pairs(ElephantDB.logs) do
        AddLogHeader(cid)
      end
      HookChatOutput()
      SLASH_ELEPHANT1 = "/elephant"
      SLASH_ELEPHANT2 = "/el"
      SlashCmdList["ELEPHANT"] = ToggleMainUI
    end
    CreateMinimapButton()
    if ev == "PLAYER_LOGIN" and IsInGuild and IsInGuild() and GuildRoster then
      GuildRoster()
    end
    return
  elseif ev == "GUILD_ROSTER_UPDATE" then
    CacheGuildClasses()
    return
  elseif ev == "PLAYER_TARGET_CHANGED" then
    CacheUnitClass("target")
    return
  elseif ev == "UPDATE_MOUSEOVER_UNIT" then
    CacheUnitClass("mouseover")
    return
  end

  if not ElephantDB then return end
  local cid = EVENT_TO_CHAN[ev]
  if ev == "CHAT_MSG_CHANNEL" and arg9 and arg9 ~= "" then
    cid = "#" .. string.lower(arg9)
  end
  if not cid or ElephantDB.disabled[cid] then return end

  ElephantDB.logs[cid] = ElephantDB.logs[cid] or {}
  local list = ElephantDB.logs[cid]
  table.insert(list, {
    t = time(),
    ev = ev,
    s = arg2,
    m = arg1,
    f = arg6,
    c = GetPlayerClassHex(arg2),
    lvl = GetPlayerLevel(arg2),
  })
  while #list > MAX_LOG_LINES do
    table.remove(list, 1)
  end
  if mainFrame and mainFrame:IsVisible() and currentChan == cid then
    scrollPos = #list
    RefreshMain()
  end
end)
