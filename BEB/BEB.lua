--[[
  BEB.lua —— 独立重构版（Emberveil / Lua 5.1 适配版）
  去掉：BEBOptions设置界面、profile多档案系统、/beb 斜杠命令、拖拽、存档
  去掉：原来依赖 XML <OnLoad>/<OnEvent> 传入的 this/event/arg1
  保留：经验条显示、休息状态染色、闪烁动画、可自定义文字变量、
        点击文字插入聊天框

  外观数值 + 文字变量全部在 BEBConfig.lua 里配置，这个文件只有逻辑
--]]

local C = BEB_CONFIG
BEB = BEB or {}
BEB.LOG_10 = math.log(10)
BEB.Elements = { "BEBBackground", "BEBBarText", "BEBMarkers", "BEBRestedXpBar",
  "BEBRestedXpTick", "BEBRestedXpTickGlow", "BEBXpBar", "BEBXpTick" }
BEB.XpPerLvl = {400,900,1400,2100,2800,3600,4400,5400,6500,7600,8800,10100,11400,12900,14400,16000,17700,19400,21300,23200,
  25200,27300,29400,31700,34000,36400,38900,41400,44300,47400,50800,54500,58600,62800,67100,71600,76100,80800,85700,90700,
  95800,101000,106300,111800,117500,123200,129100,135100,141200,147500,153900,160400,167100,173900,180800,187900,195000,
  202300,209800,217400}

-- 若缺少 BEBLocalization.lua，提供基础英文兜底防止报错
BEB.LOCALIZED = BEB.LOCALIZED or {
  XpSearchString = "dies, you gain (%d+) experience%.",
  RestedSearchString = "(%d+) exp (%S+) bonus",
}
BEB.TEXTVARTEXT = BEB.TEXTVARTEXT or {
  resting = "Resting",
  unrested = "Unrested",
  rested = "Rested",
  fullyrested = "Fully Rested",
}

-- ============================================================
-- 工具函数（TextVars 里的多个变量依赖这几个）
-- ============================================================

function BEB.round(num, idp)
  if not num or num ~= num then return 0 end
  local mult = 10^(idp or 0)
  return math.ceil((num * mult) - 0.5) / mult
end

function BEB.sigfigs(num, figs)
  if (not num) or (num == 0) or (num ~= num) then
    return 0
  end
  local expo = math.floor(math.log(math.abs(num)) / BEB.LOG_10)
  return BEB.round(num, (figs - expo) - 1)
end

function BEB.SecondsToTime(seconds)
  seconds = math.max(0, seconds or 0)
  if (seconds < 60) then
    return math.floor(seconds).."s"
  elseif (seconds < 3600) then
    return math.floor(seconds/60).."m"..math.floor(math.fmod(seconds, 60)).."s"
  elseif (seconds < 86400) then
    return math.floor(seconds/3600).."h"..math.floor(math.fmod(seconds, 3600)/60).."m"
  else
    return math.floor(seconds/86400).."d"..math.floor(math.fmod(seconds, 86400)/3600).."h"
  end
end

local function SetElementText(Frame, text)
  if (Frame.textframe) then
    Frame.textframe:SetText(text)
    local w = (Frame.textframe.GetStringWidth and Frame.textframe:GetStringWidth()) or Frame.textframe:GetWidth()
    if w and w > 0 then
      Frame:SetWidth(w)
    end
  else
    Frame.text = text
  end
end

local function BuildTextFromTable(texttable)
  local text = ""
  for i = 1, (texttable.count or 0) do
    local entry = texttable[i]
    if entry and entry.text ~= nil then
      text = text .. tostring(entry.text)
    end
  end
  return text
end

-- ============================================================
-- 会话统计（供 $tts/$rss/$xts 等文字变量使用）
-- ============================================================

BEB.TimeThisSession = 1
BEB.XpThisSession = 0
BEB.RateThisSession = 0
BEB.RestState = -1
BEB.BEBRestState = 0
BEB.XpMobsTS = 0
BEB.MobsTS = 0
BEB.LastXp = 0
BEB.OldXp = 0
BEB.OldXpMax = 0
BEB.BEBScale = 0
BEB.BEBXpWidth = 1
BEB.BEBMainWidth = C.main.width or 320
BEB.Flashers = {}
BEB.Flashframes = {}
BEB.textevents = {}

local UpdateFrequency = C.updateFrequency or 5
local TimeFromLastUpdate = 0
local StringOnUpdate = 0

-- ============================================================
-- Frame 骨架
-- ============================================================

local function BuildElement(name, parent)
  local f = CreateFrame("Frame", name, parent)
  f.texture = f:CreateTexture(name .. "Texture", "ARTWORK")
  f.texture:SetPoint("TOPLEFT")
  f.texture:SetPoint("BOTTOMRIGHT")
  f:SetScript("OnShow", function() f.shown = true end)
  f:SetScript("OnHide", function() f.shown = nil end)
  return f
end

BEBMain = CreateFrame("Button", "BEBMain", UIParent)
BEBMain:EnableMouse(true)

BEBTextEventFrame = CreateFrame("Frame", "BEBTextEventFrame", BEBMain)
BEBTextEventFrame:Hide()

BEBBackground = BuildElement("BEBBackground", BEBMain)
BEBXpBar = BuildElement("BEBXpBar", BEBMain)
BEBRestedXpBar = BuildElement("BEBRestedXpBar", BEBMain)
BEBMarkers = BuildElement("BEBMarkers", BEBMain)
BEBXpTick = BuildElement("BEBXpTick", BEBMain)
BEBRestedXpTick = BuildElement("BEBRestedXpTick", BEBMain)
BEBRestedXpTickGlow = BuildElement("BEBRestedXpTickGlow", BEBRestedXpTick)
BEBRestedXpTick:SetScript("OnHide", function()
  BEBRestedXpTick.shown = nil
  BEBRestedXpTickGlow:Hide()
end)
BEBRestedXpTick:SetScript("OnShow", function()
  BEBRestedXpTick.shown = true
  if (GetRestState() == 1 and (BEB.BEBRestState or 0) ~= 0) then
    BEBRestedXpTickGlow:Show()
  else
    BEBRestedXpTickGlow:Hide()
  end
end)

BEBBarText = CreateFrame("Frame", "BEBBarText", BEBMain)
BEBBarText.textframe = BEBBarText:CreateFontString(nil, "OVERLAY")
BEBBarText.textframe:SetPoint("CENTER", BEBBarText, "CENTER", 0, 0)
BEBBarText.textframe:SetFontObject("GameFontNormalSmall")
BEBBarText:SetScript("OnShow", function() BEBBarText.shown = true end)
BEBBarText:SetScript("OnHide", function() BEBBarText.shown = nil end)

-- ============================================================
-- 点击 / 悬停
-- ============================================================

local function ResolveClickButton(a, b)
  if type(a) == "string" then return a end
  if type(b) == "string" then return b end
  return arg1
end

BEBMain:SetScript("OnClick", function(a, b)
  local button = ResolveClickButton(a, b)
  if button == "LeftButton" then
    if C.barText.shown and C.barText.clickToInsert then
      local txt = BEBBarText.textframe:GetText()
      if txt and ChatFrameEditBox then
        if not ChatFrameEditBox:IsShown() then
          ChatFrameEditBox:Show()
        end
        pcall(ChatFrameEditBox.Insert, ChatFrameEditBox, txt)
      end
    end
  end
end)

BEBMain:SetScript("OnEnter", function()
  if C.barText.shown and C.barText.mouseoverOnly then
    BEBBarText:Show()
  end
end)

BEBMain:SetScript("OnLeave", function()
  if C.barText.shown and C.barText.mouseoverOnly then
    BEBBarText:Hide()
  end
end)

BEBMain:RegisterForClicks("LeftButtonUp", "RightButtonUp")

-- ============================================================
-- 文字变量编译（依赖 BEBConfig.lua 里的 BEB.VARIABLE_FUNCTIONS）
-- ============================================================

function BEB.CompileString(instring, Frame)
  if type(instring) ~= "string" or not Frame then return end

  for k in pairs(BEB.textevents) do
    if k ~= "ON_UPDATE" then
      pcall(BEBTextEventFrame.UnregisterEvent, BEBTextEventFrame, k)
    end
  end
  BEB.textevents = {}

  local frame = Frame:GetName()
  local outstring = {}
  local i = 1
  local length = string.len(instring)
  local count = 0

  while (i <= length) do
    count = count + 1
    outstring[count] = {}
    local start = string.find(instring, "%$", i)
    if (start == i) then
      local substring = string.sub(instring, i, i + 3)
      outstring[count].string = substring
      local varDef = BEB.VARIABLE_FUNCTIONS and BEB.VARIABLE_FUNCTIONS[substring]
      if (varDef) then
        outstring[count].func = varDef.func
        local val = varDef.func()
        outstring[count].text = (val ~= nil) and tostring(val) or ""
        for _, evt in ipairs(varDef.events) do
          if (BEB.textevents[evt]) then
            if (BEB.textevents[evt][frame]) then
              table.insert(BEB.textevents[evt][frame], count)
            else
              BEB.textevents[evt][frame] = { count }
            end
          else
            BEB.textevents[evt] = { [frame] = { count } }
          end
        end
        i = i + 4
      else
        outstring[count].text = substring
        i = i + string.len(substring)
      end
    elseif (not start) then
      outstring[count].string = string.sub(instring, i, length)
      outstring[count].text = outstring[count].string
      i = length + 1
    else
      outstring[count].string = string.sub(instring, i, start - 1)
      outstring[count].text = outstring[count].string
      i = start
    end
  end

  outstring.count = count
  Frame.texttable = outstring

  for k in pairs(BEB.textevents) do
    if k ~= "ON_UPDATE" then
      pcall(BEBTextEventFrame.RegisterEvent, BEBTextEventFrame, k)
    end
  end
end

function BEB.StringEvent(eventName, writeframe)
  if (BEB.textevents[eventName]) then
    for frame, tbl in pairs(BEB.textevents[eventName]) do
      local Frame = getglobal(frame)
      if Frame and Frame.texttable then
        for _, n in ipairs(tbl) do
          local entry = Frame.texttable[n]
          if entry and entry.func then
            local val = entry.func()
            entry.text = (val ~= nil) and tostring(val) or ""
          end
        end
        SetElementText(Frame, BuildTextFromTable(Frame.texttable))
      end
    end
  elseif (eventName == "WRITE_ALL") then
    local Frame = getglobal(writeframe)
    if Frame and Frame.texttable then
      SetElementText(Frame, BuildTextFromTable(Frame.texttable))
    end
  end
end

BEBTextEventFrame:SetScript("OnEvent", function(a, b)
  local eventName
  if type(a) == "string" then
    eventName = a
  elseif type(event) == "string" then
    eventName = event
  end
  if type(eventName) ~= "string" then return end
  BEB.StringEvent(eventName)
end)

-- ============================================================
-- 闪烁动画（休息图标）
-- ============================================================

function BEB.StartFlashing(elementName, rate, min, max)
  local Element = getglobal(elementName)
  if not Element or not rate or rate <= 0 then return end
  if (not BEB.Flashers[elementName]) then
    BEB.Flashers[elementName] = Element
    Element.rate = rate
    Element.min = min
    Element.max = max
    Element.scale = (max - min) / rate
    Element.time = rate
    Element.reversed = nil
    local target = Element.textframe or Element.texture
    if target then target:SetAlpha(max) end
  end
end

function BEB.StopFlashing(elementName)
  local Element = getglobal(elementName)
  BEB.Flashers[elementName] = nil
  if not Element then return end
  Element.rate = nil
  Element.min = nil
  Element.max = nil
  Element.scale = nil
  Element.time = nil
  Element.reversed = nil
  local target = Element.textframe or Element.texture
  if target then target:SetAlpha(1) end
end

function BEB.Flashing(elapsed)
  for k, v in pairs(BEB.Flashers) do
    BEB.doFlash(k, v, elapsed)
  end
end

function BEB.doFlash(elementName, Element, elapsed)
  if (Element and Element.shown and Element.rate and Element.rate > 0) then
    Element.time = Element.time - elapsed
    while (Element.time < 0) do
      Element.time = Element.rate + Element.time
      Element.reversed = not Element.reversed
    end
    local target = Element.textframe or Element.texture
    if target then
      if (Element.reversed) then
        target:SetAlpha(Element.max - (Element.scale * Element.time))
      else
        target:SetAlpha(Element.min + (Element.scale * Element.time))
      end
    end
  end
end

function BEB.UpdateFlashers()
  if (IsResting() == 1) then
    for v in pairs(BEB.Flashframes) do
      BEB.StartFlashing(v, 0.7, 0.2, 1)
    end
  else
    for v in pairs(BEB.Flashframes) do
      BEB.StopFlashing(v)
      BEB.SetElementColor(v)
    end
  end
end

-- ============================================================
-- 颜色（随休息状态切换）
-- ============================================================

local ELEMENT_CONFIG_KEY = {
  BEBBackground = "background", BEBXpBar = "xpBar", BEBRestedXpBar = "restedXpBar",
  BEBMarkers = "markers", BEBXpTick = "xpTick", BEBRestedXpTick = "restedXpTick",
  BEBRestedXpTickGlow = "restedXpTickGlow", BEBBarText = "barText",
}

function BEB.SetColors(elementName, force)
  BEB.OldRestState = force or BEB.RestState
  if (GetRestState() == 1) then
    local rest = GetXPExhaustion() or 0
    local mxp = UnitXPMax("player") or 0
    if (mxp > 0 and rest >= (mxp * 1.5 - 0.5)) then
      BEB.RestState = 2
    else
      BEB.RestState = 1
    end
  else
    BEB.RestState = 0
  end
  if (BEB.RestState ~= BEB.OldRestState) then
    if (elementName) then
      BEB.SetElementColor(elementName)
    else
      for _, v in ipairs(BEB.Elements) do
        BEB.SetElementColor(v)
      end
    end
  end
end

function BEB.SetElementColor(elementName)
  local Element = getglobal(elementName)
  local cfg = C[ELEMENT_CONFIG_KEY[elementName]]
  if not Element or not cfg then return end
  local color
  if (BEB.RestState == 0 and cfg.unrestColor) then
    color = cfg.unrestColor
  elseif (BEB.RestState == 1 and cfg.restColor) then
    color = cfg.restColor
  elseif (BEB.RestState == 2 and cfg.maxRestColor) then
    color = cfg.maxRestColor
  end
  if color then
    if Element.textframe then
      Element.textframe:SetTextColor(unpack(color))
    elseif Element.texture then
      Element.texture:SetVertexColor(unpack(color))
    end
  end
end

-- ============================================================
-- 摆放各元素
-- ============================================================

function BEB.SetupElement(elementName)
  local Element = getglobal(elementName)
  local key = (elementName == "BEBMain") and "main" or ELEMENT_CONFIG_KEY[elementName]
  local cfg = C[key]
  if not Element or not cfg then return end

  if (cfg.flashing) then
    BEB.Flashframes[elementName] = true
  else
    BEB.Flashframes[elementName] = nil
  end

  Element:SetFrameLevel(cfg.level)
  Element:SetFrameStrata(cfg.strata)

  if (elementName == "BEBMain") then
    BEBMain:ClearAllPoints()
    BEBMain:SetPoint(cfg.point, getglobal(cfg.relTo) or UIParent, cfg.relPoint, cfg.x, cfg.y)
    BEBMain:SetWidth(cfg.width)
    BEBMain:SetHeight(cfg.height)
    BEBBarText:SetHeight(cfg.height)
    BEBXpBar:SetHeight(cfg.height)
    BEBRestedXpBar:SetHeight(cfg.height)
    BEB.BEBMainWidth = BEBMain:GetWidth()

  elseif (elementName == "BEBBackground") then
    if (cfg.shown) then
      BEBBackground:ClearAllPoints()
      BEBBackground:SetPoint("TOPLEFT", BEBMain, "TOPLEFT", 0, 0)
      BEBBackground:SetPoint("BOTTOMRIGHT", BEBMain, "BOTTOMRIGHT", 0, 0)
      BEBBackground.texture:SetTexture(cfg.texture)
      BEBBackground:Show()
    else
      BEBBackground:Hide()
    end

  elseif (elementName == "BEBXpBar") then
    BEBXpBar:ClearAllPoints()
    BEBXpBar:SetPoint("LEFT", BEBMain, "LEFT", 0, 0)
    BEBXpBar.texture:SetTexture(cfg.texture)

  elseif (elementName == "BEBRestedXpBar") then
    if (cfg.shown) then
      BEBRestedXpBar:ClearAllPoints()
      BEBRestedXpBar:SetPoint("LEFT", BEBXpBar, "RIGHT", 0, 0)
      BEBRestedXpBar.texture:SetTexture(cfg.texture)
      BEBRestedXpBar:Show()
    else
      BEBRestedXpBar:Hide()
    end

  elseif (elementName == "BEBMarkers") then
    if (cfg.shown) then
      BEBMarkers:ClearAllPoints()
      BEBMarkers:SetPoint("TOPLEFT", BEBMain, "TOPLEFT", 0, 0)
      BEBMarkers:SetPoint("BOTTOMRIGHT", BEBMain, "BOTTOMRIGHT", 0, 0)
      BEBMarkers.texture:SetTexture(cfg.texture)
      BEBMarkers:Show()
    else
      BEBMarkers:Hide()
    end

  elseif (elementName == "BEBXpTick") then
    if (cfg.shown) then
      BEBXpTick:ClearAllPoints()
      BEBXpTick:SetPoint("CENTER", BEBXpBar, "RIGHT", cfg.x, cfg.y)
      BEBXpTick.texture:SetTexture(cfg.texture)
      BEBXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
      BEBXpTick:Show()
    else
      BEBXpTick:Hide()
    end
    BEBXpTick:SetWidth(cfg.width)
    BEBXpTick:SetHeight(cfg.height)

  elseif (elementName == "BEBRestedXpTick") then
    if (cfg.shown) then
      BEBRestedXpTick.texture:SetTexture(cfg.texture)
      BEBRestedXpTick:SetWidth(cfg.width)
      BEBRestedXpTick:SetHeight(cfg.height)
      BEBRestedXpTick:Show()
    else
      BEBRestedXpTick:Hide()
    end

  elseif (elementName == "BEBRestedXpTickGlow") then
    if (cfg.shown) then
      BEBRestedXpTickGlow.texture:SetTexture(cfg.texture)
      BEBRestedXpTickGlow.texture:SetTexCoord(0, 0.5, 0, 0.5)
      BEBRestedXpTickGlow:ClearAllPoints()
      BEBRestedXpTickGlow:SetPoint("TOPLEFT", BEBRestedXpTick, "TOPLEFT", 0, 0)
      BEBRestedXpTickGlow:SetPoint("BOTTOMRIGHT", BEBRestedXpTick, "BOTTOMRIGHT", 0, 0)
    else
      BEBRestedXpTickGlow:Hide()
    end

  elseif (elementName == "BEBBarText") then
    if (cfg.shown) then
      BEB.CompileString(cfg.template, BEBBarText)
      BEBBarText:ClearAllPoints()
      BEBBarText:SetPoint(cfg.point, BEBMain, cfg.relPoint, cfg.x, cfg.y)
      BEB.StringEvent("WRITE_ALL", elementName)
      if (cfg.mouseoverOnly) then
        BEBBarText:Hide()
      else
        BEBBarText:Show()
      end
    else
      BEBBarText:Hide()
    end
    if BEBBarText.textframe.SetTextHeight then
      BEBBarText.textframe:SetTextHeight(cfg.textHeight)
    end
  end

  BEB.UpdateElement(elementName)
end

function BEB.SetupBars()
  local elements = { "BEBMain", "BEBBackground", "BEBXpBar", "BEBRestedXpBar",
    "BEBMarkers", "BEBXpTick", "BEBRestedXpTick", "BEBRestedXpTickGlow", "BEBBarText" }
  for _, v in ipairs(elements) do
    BEB.SetupElement(v)
  end
  BEB.SetColors(nil, -2)
end

-- ============================================================
-- 数值更新
-- ============================================================

function BEB.UpdateElement(elementName)
  local mainWidth = BEB.BEBMainWidth or C.main.width or 320
  local xp = UnitXP("player") or 0
  local xpmax = UnitXPMax("player") or 0
  local rest = GetXPExhaustion() or 0
  local level = UnitLevel("player") or 1

  if (elementName == "BEBXpBar") then
    if xpmax <= 0 or mainWidth <= 0 then
      BEB.BEBScale = 0
      BEB.BEBXpWidth = 1
      BEBXpBar:SetWidth(1)
      BEBXpBar.texture:SetTexCoord(0, 1 / math.max(1, mainWidth), 0, 1)
      return
    end
    xp = math.min(math.max(0, xp), xpmax)
    BEB.BEBScale = mainWidth / xpmax
    if (xp == 0) then
      BEB.BEBXpWidth = 1
    else
      BEB.BEBXpWidth = math.min(mainWidth, math.max(1, BEB.BEBScale * xp))
    end
    BEBXpBar:SetWidth(BEB.BEBXpWidth)
    BEBXpBar.texture:SetTexCoord(0, (BEB.BEBXpWidth / mainWidth), 0, 1)

  elseif (elementName == "BEBRestedXpBar") then
    if ((GetRestState() == 1) and C.restedXpBar.shown and rest > 0 and xpmax > 0 and mainWidth > 0) then
      local scale = mainWidth / xpmax
      local xpWidth = BEB.BEBXpWidth or math.max(1, scale * math.min(xp, xpmax))
      if ((xp + rest) >= xpmax) then
        local w = mainWidth - xpWidth
        if w > 0 then
          BEBRestedXpBar:SetWidth(w)
          BEBRestedXpBar.texture:SetTexCoord((xpWidth / mainWidth), 1, 0, 1)
          BEBRestedXpBar:Show()
        else
          BEBRestedXpBar:Hide()
        end
      else
        local restedWidth = math.min(mainWidth, (xp + rest) * scale)
        local w = restedWidth - xpWidth
        if w > 0 then
          BEBRestedXpBar:SetWidth(w)
          BEBRestedXpBar.texture:SetTexCoord((xpWidth / mainWidth), (restedWidth / mainWidth), 0, 1)
          BEBRestedXpBar:Show()
        else
          BEBRestedXpBar:Hide()
        end
      end
    else
      BEBRestedXpBar:Hide()
    end

  elseif (elementName == "BEBRestedXpTick") then
    if ((GetRestState() == 1) and C.restedXpTick.shown and rest > 0 and xpmax > 0 and mainWidth > 0) then
      local position = 0
      local scale = mainWidth / xpmax
      local next1 = BEB.XpPerLvl[level + 1] or 0
      local next2 = BEB.XpPerLvl[level + 2] or 0

      if (level < 59) then
        if (next1 > 0 and next2 > 0 and (xp + rest - xpmax) > next1) then
          position = ((xp + rest - xpmax - next1) / next2) * mainWidth
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0.5, 1)
          BEB.BEBRestState = 3
        elseif (next1 > 0 and (xp + rest) > xpmax) then
          position = ((xp + rest - xpmax) / next1) * mainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * scale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      elseif (level == 59) then
        if (next1 > 0 and (xp + rest - xpmax) > next1) then
          position = mainWidth
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0.5, 1)
          BEB.BEBRestState = 3
        elseif (next1 > 0 and (xp + rest) > xpmax) then
          position = ((xp + rest - xpmax) / next1) * mainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * scale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      else
        if ((xp + rest) > xpmax) then
          position = mainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * scale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      end

      position = math.min(mainWidth, math.max(0, position))
      BEBRestedXpTick:ClearAllPoints()
      BEBRestedXpTick:SetPoint("CENTER", BEBMain, "LEFT", (position + C.restedXpTick.x), C.restedXpTick.y)
      BEBRestedXpTick:Show()
    else
      BEBRestedXpTick:Hide()
      BEB.BEBRestState = 0
    end

  elseif (elementName == "BEBRestedXpTickGlow") then
    local rs = BEB.BEBRestState or 0
    if (C.restedXpTickGlow.shown and (rs ~= 0) and (IsResting() == 1)) then
      if (rs == 1) then
        BEBRestedXpTickGlow.texture:SetTexCoord(0, 0.5, 0, 0.5)
        BEBRestedXpTickGlow:Show()
      elseif (rs == 2) then
        BEBRestedXpTickGlow.texture:SetTexCoord(0.5, 1, 0, 0.5)
        BEBRestedXpTickGlow:Show()
      elseif (rs == 3) then
        BEBRestedXpTickGlow.texture:SetTexCoord(0, 0.5, 0.5, 1)
        BEBRestedXpTickGlow:Show()
      end
    else
      BEBRestedXpTickGlow:Hide()
    end
  end
end

-- ============================================================
-- 主更新循环
-- ============================================================

local function ResolveElapsed(a, b)
  if type(a) == "number" then return a end
  if type(b) == "number" then return b end
  return arg1 or 0
end

BEBMain:SetScript("OnUpdate", function(a, b)
  local elapsed = ResolveElapsed(a, b)
  if (BEBINITIALIZED) then
    BEB.TimeThisSession = math.max(0.001, GetTime() - BEB.StartTime)
    BEB.RateThisSession = BEB.XpThisSession / BEB.TimeThisSession
    TimeFromLastUpdate = TimeFromLastUpdate + elapsed
    if (TimeFromLastUpdate > UpdateFrequency) then
      BEB.UpdateElement("BEBXpBar")
      BEB.UpdateElement("BEBRestedXpBar")
      BEB.UpdateElement("BEBRestedXpTick")
      BEB.UpdateElement("BEBRestedXpTickGlow")
      BEB.SetColors()
      TimeFromLastUpdate = 0
    end
    if (BEB.textevents["ON_UPDATE"]) then
      StringOnUpdate = StringOnUpdate + elapsed
      if (StringOnUpdate > 0.5) then
        BEB.StringEvent("ON_UPDATE")
        StringOnUpdate = 0
      end
    end
    BEB.Flashing(elapsed)
  end
end)

-- ============================================================
-- 初始化
-- ============================================================

function BEB.Initialize()
  if BEBINITIALIZED then return end

  BEBMain:RegisterEvent("PLAYER_LEVEL_UP")
  BEBMain:RegisterEvent("PLAYER_UPDATE_RESTING")
  BEBMain:RegisterEvent("PLAYER_XP_UPDATE")
  BEBMain:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
  BEBMain:RegisterEvent("UPDATE_EXHAUSTION")

  BEB.StartTime = GetTime() - 1
  BEB.OldXp = UnitXP("player") or 0
  BEB.OldXpMax = UnitXPMax("player") or 0
  BEB.LastXp = 0

  BEB.SetupBars()
  BEBINITIALIZED = true
  BEB.HandleEvent("PLAYER_UPDATE_RESTING")
end

-- ============================================================
-- 事件处理（多形态兼容解析）
-- ============================================================

function BEB.HandleEvent(eventName, message)
  if (eventName == "PLAYER_LEVEL_UP") then
    local curXp = UnitXP("player") or 0
    local curMax = UnitXPMax("player") or 0
    if curXp < BEB.OldXp then
      local prevMax = (BEB.OldXpMax and BEB.OldXpMax > BEB.OldXp) and BEB.OldXpMax or 0
      BEB.XpThisSession = BEB.XpThisSession + (prevMax - BEB.OldXp)
      BEB.OldXp = 0
    end
    BEB.OldXpMax = curMax
  elseif (eventName == "PLAYER_UPDATE_RESTING") then
    BEB.UpdateFlashers()
    BEB.UpdateElement("BEBRestedXpTickGlow")
  elseif (eventName == "PLAYER_XP_UPDATE") then
    local curXp = UnitXP("player") or 0
    local curMax = UnitXPMax("player") or 0
    if curXp >= BEB.OldXp then
      BEB.XpThisSession = BEB.XpThisSession + (curXp - BEB.OldXp)
    else
      local prevMax = (BEB.OldXpMax and BEB.OldXpMax > BEB.OldXp) and BEB.OldXpMax or 0
      BEB.XpThisSession = BEB.XpThisSession + (prevMax - BEB.OldXp) + curXp
    end
    BEB.OldXp = curXp
    BEB.OldXpMax = curMax
    BEB.UpdateElement("BEBXpBar")
    BEB.UpdateElement("BEBRestedXpBar")
    BEB.UpdateElement("BEBRestedXpTick")
  elseif (eventName == "CHAT_MSG_COMBAT_XP_GAIN" and type(message) == "string") then
    local loc = BEB.LOCALIZED
    if loc and loc.XpSearchString then
      local _, _, xp = string.find(message, loc.XpSearchString)
      local xpNum = xp and tonumber(xp)
      if xpNum then
        local rxpNum = 0
        if loc.RestedSearchString then
          local _, _, rxp = string.find(message, loc.RestedSearchString)
          rxpNum = tonumber(rxp) or 0
        end
        BEB.XpMobsTS = BEB.XpMobsTS + xpNum - rxpNum
        BEB.MobsTS = BEB.MobsTS + 1
        BEB.LastXp = xpNum - rxpNum
      end
    end
  elseif (eventName == "UPDATE_EXHAUSTION") then
    BEB.UpdateElement("BEBRestedXpBar")
    BEB.UpdateElement("BEBRestedXpTick")
    BEB.UpdateElement("BEBRestedXpTickGlow")
    BEB.SetColors()
  end
end

local function ResolveEventArgs(a, b)
  if type(a) == "string" then return a, b end
  if type(event) == "string" then return event, arg1 end
  return nil, nil
end

BEBMain:RegisterEvent("PLAYER_ENTERING_WORLD")
BEBMain:RegisterEvent("VARIABLES_LOADED")

BEBMain:SetScript("OnEvent", function(a, b)
  local eventName, message = ResolveEventArgs(a, b)
  if not eventName then return end

  if (eventName == "VARIABLES_LOADED") or (eventName == "PLAYER_ENTERING_WORLD") then
    BEB.Initialize()
  else
    BEB.HandleEvent(eventName, message)
  end
end)

DEFAULT_CHAT_FRAME:AddMessage("|cffffffff[|r|cff33ff99经验条|r|cffffffff]|r Loaded")
