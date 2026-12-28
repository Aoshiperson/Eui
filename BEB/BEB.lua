--[[
  BEB.lua —— 独立重构版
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

-- ============================================================
-- 工具函数（TextVars 里的多个变量依赖这几个）
-- ============================================================

function BEB.round(num, idp)
  local mult = 10^(idp or 0)
  return math.ceil((num*mult)-0.5) / mult
end

function BEB.sigfigs(num, figs)
  if (num == 0) then
    return 0
  else
    local expo = math.floor(math.log(math.abs(num))/BEB.LOG_10)
    return BEB.round(num, (figs-expo)-1)
  end
end

function BEB.SecondsToTime(seconds)
  if (seconds < 60) then
    return math.floor(seconds).."s"
  elseif (seconds < 3600) then
    return math.floor(seconds/60).."m"..math.floor(math.mod(seconds,60)).."s"
  elseif (seconds < 86400) then
    return math.floor(seconds/3600).."h"..math.floor(math.mod(seconds,3600)/60).."m"
  else
    return math.floor(seconds/86400).."d"..math.floor(math.mod(seconds,86400)/3600).."h"
  end
end

-- ============================================================
-- 会话统计（供 $tts/$rss/$xts 等文字变量使用）
-- ============================================================

BEB.TimeThisSession = 1
BEB.XpThisSession = 0
BEB.RateThisSession = 0
BEB.RestState = -1
BEB.XpMobsTS = 0
BEB.MobsTS = 0
BEB.Flashers = {}
BEB.Flashframes = {}
BEB.textevents = {}

local UpdateFrequency = C.updateFrequency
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
  if (GetRestState() == 1) then
    BEBRestedXpTickGlow:Show()
  else
    BEBRestedXpTickGlow:Hide()
  end
end)

BEBBarText = CreateFrame("Frame", "BEBBarText", BEBMain)
BEBBarText.textframe = BEBBarText:CreateFontString("nil", "OVERLAY", "nil")
--BEBBarText.textframe:SetAllPoints(BEBBarText)
--BEBBarText.textframe:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
BEBBarText.textframe:SetFontObject("GameFontNormalSmall")
BEBBarText:SetScript("OnShow", function() BEBBarText.shown = true end)
BEBBarText:SetScript("OnHide", function() BEBBarText.shown = nil end)

-- ============================================================
-- 点击 / 悬停
-- ============================================================

BEBMain:SetScript("OnClick", function()
  local button = arg1
  if button == "LeftButton" then
    if C.barText.shown and C.barText.clickToInsert then
      pcall(ChatFrameEditBox.Insert, ChatFrameEditBox, BEBBarText.textframe:GetText())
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
  local k
  for k, _ in BEB.textevents do
    pcall(BEBTextEventFrame.UnregisterEvent, BEBTextEventFrame, k)
  end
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
      if (BEB.VARIABLE_FUNCTIONS[substring]) then
        outstring[count].func = BEB.VARIABLE_FUNCTIONS[substring].func
        outstring[count].text = outstring[count].func()
        local evt
        for _, evt in BEB.VARIABLE_FUNCTIONS[substring].events do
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
      end
      i = i + 4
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
  for k, _ in BEB.textevents do
    pcall(BEBTextEventFrame.RegisterEvent, BEBTextEventFrame, k)
  end
end

function BEB.StringEvent(eventName, writeframe)
  if (BEB.textevents[eventName]) then
    local frame, tbl
    for frame, tbl in BEB.textevents[eventName] do
      local Frame = getglobal(frame)
      local text = ""
      local _, n
      for _, n in tbl do
        Frame.texttable[n].text = Frame.texttable[n].func()
      end
      local i
      for i = 1, Frame.texttable.count do
        text = text .. Frame.texttable[i].text
      end
      if (Frame.textframe) then
        Frame.textframe:SetText(text)
        Frame:SetWidth(Frame.textframe:GetWidth())
      else
        Frame.text = text
      end
    end
  elseif (eventName == "WRITE_ALL") then
    local Frame = getglobal(writeframe)
    local text = ""
    local i
    for i = 1, Frame.texttable.count do
      text = text .. Frame.texttable[i].text
    end
    if (Frame.textframe) then
      Frame.textframe:SetText(text)
      Frame:SetWidth(Frame.textframe:GetWidth())
    else
      Frame.text = text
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
  if (not BEB.Flashers[elementName]) then
    BEB.Flashers[elementName] = Element
    Element.rate = rate
    Element.min = min
    Element.max = max
    Element.scale = (max - min) / rate
    Element.time = rate
    if (Element.textframe) then
      Element.textframe:SetAlpha(max)
    elseif (Element.texture) then
      Element.texture:SetAlpha(max)
    end
  end
end

function BEB.StopFlashing(elementName)
  local Element = getglobal(elementName)
  BEB.Flashers[elementName] = nil
  Element.rate = nil
  Element.min = nil
  Element.max = nil
  Element.scale = nil
  Element.time = nil
end

function BEB.Flashing(elapsed)
  local k, v
  for k, v in BEB.Flashers do
    BEB.doFlash(k, v, elapsed)
  end
end

function BEB.doFlash(elementName, Element, elapsed)
  if (Element.shown) then
    Element.time = Element.time - elapsed
    while (Element.time < 0) do
      Element.time = Element.rate + Element.time
      Element.reversed = not Element.reversed
    end
    if (Element.reversed) then
      if (Element.textframe) then
        Element.textframe:SetAlpha(Element.max - (Element.scale * Element.time))
      elseif (Element.texture) then
        Element.texture:SetAlpha(Element.max - (Element.scale * Element.time))
      end
    else
      if (Element.textframe) then
        Element.textframe:SetAlpha(Element.min + (Element.scale * Element.time))
      elseif (Element.texture) then
        Element.texture:SetAlpha(Element.min + (Element.scale * Element.time))
      end
    end
  end
end

function BEB.UpdateFlashers()
  local v, _
  if (IsResting() == 1) then
    for v, _ in BEB.Flashframes do
      BEB.StartFlashing(v, 0.7, 0.2, 1)
    end
  else
    for v, _ in BEB.Flashframes do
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
    if (GetXPExhaustion() == (UnitXPMax("player") * 1.5)) then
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
      local _, v
      for _, v in BEB.Elements do
        BEB.SetElementColor(v)
      end
    end
  end
end

function BEB.SetElementColor(elementName)
  local Element = getglobal(elementName)
  local cfg = C[ELEMENT_CONFIG_KEY[elementName]]
  if not cfg then return end
  local color
  if (BEB.RestState == 0 and cfg.unrestColor) then
    color = cfg.unrestColor
  elseif (BEB.RestState == 1 and cfg.restColor) then
    color = cfg.restColor
  elseif (BEB.RestState == 2 and cfg.maxRestColor) then
    color = cfg.maxRestColor
  end
  if color then
    local target = Element.texture or Element.textframe
    if target then target:SetVertexColor(unpack(color)) end
  end
end

-- ============================================================
-- 摆放各元素
-- ============================================================

function BEB.SetupElement(elementName)
  local Element = getglobal(elementName)
  local key = (elementName == "BEBMain") and "main" or ELEMENT_CONFIG_KEY[elementName]
  local cfg = C[key]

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
      BEBRestedXpTickGlow:ClearAllPoints()
      BEBRestedXpTickGlow:SetPoint("TOPLEFT", BEBRestedXpTick, "TOPLEFT", 0, 0)
      BEBRestedXpTickGlow:SetPoint("BOTTOMRIGHT", BEBRestedXpTick, "BOTTOMRIGHT", 0, 0)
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
    BEBBarText.textframe:SetTextHeight(cfg.textHeight)
  end

  BEB.UpdateElement(elementName)
end

function BEB.SetupBars()
  local elements = { "BEBMain", "BEBBackground", "BEBXpBar", "BEBRestedXpBar",
    "BEBMarkers", "BEBXpTick", "BEBRestedXpTick", "BEBRestedXpTickGlow", "BEBBarText" }
  local _, v
  for _, v in ipairs(elements) do
    BEB.SetupElement(v)
  end
  BEB.SetColors(nil, true)
end

-- ============================================================
-- 数值更新
-- ============================================================

function BEB.UpdateElement(elementName)
  if (elementName == "BEBXpBar") then
    BEB.BEBScale = BEB.BEBMainWidth / UnitXPMax("player")
    if ((not UnitXP("player")) or (UnitXP("player") == 0)) then
      BEB.BEBXpWidth = 1
    else
      BEB.BEBXpWidth = BEB.BEBScale * UnitXP("player")
    end
    BEBXpBar:SetWidth(BEB.BEBXpWidth)
    BEBXpBar.texture:SetTexCoord(0, (BEB.BEBXpWidth / BEB.BEBMainWidth), 0, 1)

  elseif (elementName == "BEBRestedXpBar") then
    if ((GetRestState() == 1) and C.restedXpBar.shown) then
      if ((UnitXP("player") + GetXPExhaustion()) > UnitXPMax("player")) then
        BEBRestedXpBar:SetWidth(BEB.BEBMainWidth - BEB.BEBXpWidth)
        BEBRestedXpBar.texture:SetTexCoord((BEB.BEBXpWidth / BEB.BEBMainWidth), 1, 0, 1)
      else
        local restedWidth = (UnitXP("player") + GetXPExhaustion()) * BEB.BEBScale
        BEBRestedXpBar:SetWidth(restedWidth - BEB.BEBXpWidth)
        BEBRestedXpBar.texture:SetTexCoord((BEB.BEBXpWidth / BEB.BEBMainWidth), (restedWidth / BEB.BEBMainWidth), 0, 1)
      end
    else
      BEBRestedXpBar:Hide()
    end

  elseif (elementName == "BEBRestedXpTick") then
    if ((GetRestState() == 1) and C.restedXpTick.shown) then
      local position
      local xp, rest, xpmax, level = UnitXP("player"), GetXPExhaustion(), UnitXPMax("player"), UnitLevel("player")
      if (level < 59) then
        if ((xp + rest - xpmax) > BEB.XpPerLvl[level + 1]) then
          position = ((xp + rest - xpmax - BEB.XpPerLvl[level + 1]) / BEB.XpPerLvl[level + 2]) * BEB.BEBMainWidth
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0.5, 1)
          BEB.BEBRestState = 3
        elseif ((xp + rest) > xpmax) then
          position = ((xp + rest - xpmax) / BEB.XpPerLvl[level + 1]) * BEB.BEBMainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * BEB.BEBScale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      elseif (level == 59) then
        if ((xp + rest - xpmax) > BEB.XpPerLvl[level + 1]) then
          position = BEB.BEBMainWidth
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0.5, 1)
          BEB.BEBRestState = 3
        elseif ((xp + rest) > xpmax) then
          position = ((xp + rest - xpmax) / BEB.XpPerLvl[level + 1]) * BEB.BEBMainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * BEB.BEBScale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      elseif (level == 60) then
        if ((xp + rest) > xpmax) then
          position = BEB.BEBMainWidth
          BEBRestedXpTick.texture:SetTexCoord(0.5, 1, 0, 0.5)
          BEB.BEBRestState = 2
        else
          position = (xp + rest) * BEB.BEBScale
          BEBRestedXpTick.texture:SetTexCoord(0, 0.5, 0, 0.5)
          BEB.BEBRestState = 1
        end
      end
      BEBRestedXpTick:SetPoint("CENTER", BEBMain, "LEFT",
        (position + C.restedXpTick.x), C.restedXpTick.y)
      BEBRestedXpTick:Show()
    else
      BEBRestedXpTick:Hide()
      BEB.BEBRestState = 0
    end

  elseif (elementName == "BEBRestedXpTickGlow") then
    if (C.restedXpTickGlow.shown and (BEB.BEBRestState ~= 0) and (IsResting() == 1)) then
      if (BEB.BEBRestState == 1) then
        BEBRestedXpTickGlow.texture:SetTexCoord(0, 0.5, 0, 0.5)
        BEBRestedXpTickGlow:Show()
      elseif (BEB.BEBRestState == 2) then
        BEBRestedXpTickGlow.texture:SetTexCoord(0.5, 1, 0, 0.5)
        BEBRestedXpTickGlow:Show()
      elseif (BEB.BEBRestState == 3) then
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

BEBMain:SetScript("OnUpdate", function()
  local elapsed = arg1 or 0
  if (BEBINITIALIZED) then
    if (BEB.TextTimeToHide) then
      if (BEB.TextTimeToHide > 0) then
        BEB.TextTimeToHide = BEB.TextTimeToHide - elapsed
      else
        BEB.TextTimeToHide = nil
        BEBBarText:Hide()
      end
    end
    BEB.TimeThisSession = GetTime() - BEB.StartTime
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

  BEB.SetupBars()
  BEBINITIALIZED = true
  BEB.HandleEvent("PLAYER_UPDATE_RESTING")
end

-- ============================================================
-- 事件处理（多形态兼容解析）
-- ============================================================

function BEB.HandleEvent(eventName, message)
  if (eventName == "PLAYER_LEVEL_UP") then
    BEB.XpThisSession = BEB.XpThisSession + (UnitXPMax("player") - BEB.OldXp)
    BEB.OldXp = 0
  elseif (eventName == "PLAYER_UPDATE_RESTING") then
    BEB.UpdateFlashers()
    BEB.UpdateElement("BEBRestedXpTickGlow")
  elseif (eventName == "PLAYER_XP_UPDATE") then
    BEB.XpThisSession = BEB.XpThisSession + (UnitXP("player") - BEB.OldXp)
    BEB.OldXp = UnitXP("player")
    BEB.UpdateElement("BEBXpBar")
    BEB.UpdateElement("BEBRestedXpBar")
    BEB.UpdateElement("BEBRestedXpTick")
  elseif (eventName == "CHAT_MSG_COMBAT_XP_GAIN" and message) then
    local _, _, xp = string.find(message, BEB.LOCALIZED.XpSearchString)
    if (xp) then
      local _, _, rxp = string.find(message, BEB.LOCALIZED.RestedSearchString)
      BEB.XpMobsTS = BEB.XpMobsTS + tonumber(xp) - (tonumber(rxp) or 0)
      BEB.MobsTS = BEB.MobsTS + 1
      BEB.LastXp = tonumber(xp) - (tonumber(rxp) or 0)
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

DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99BEB:|r Loaded")
