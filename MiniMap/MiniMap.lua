--============================================================
-- 配置区：所有可调整的数值集中在这里，方便统一修改
--============================================================
local CONFIG = {
  mapSize        = 128,  -- 小地图控件本身的像素尺寸
  clusterExtra   = 18,   -- 容器比地图多出的高度，给区域文字留空间
  arrowSize      = 20,   -- 玩家箭头独立缩放大小
  offsetX        = 200,  -- 相对屏幕左下角的水平偏移
  offsetY        = 500,  -- 相对屏幕左下角的垂直偏移
  zoneOffsetY    = 1,    -- 区域文字距地图顶部的间距
  defaultZoom    = 0,    -- 初始默认缩放（0 = 缩放到最小/视野最大；设为 nil 则保持客户端当前缩放）
}

-- 需要隐藏的暴雪原生小地图装饰控件
local HIDDEN_DECORATIONS = {
  "MinimapBorder",
  "MinimapBorderTop",
  "MinimapBackdrop",
  "MinimapZoomIn",
  "MinimapZoomOut",
  "MinimapNorthTag",
  "MiniMapWorldMapButton",
  "GameTimeFrame",
  "MinimapZoneTextButton",
  "MinimapCloseButton",
  "MiniMapCloseButton",
  "MinimapToggleButton",
}

-- 额外可能独立挂载在 UIParent 上的小地图相关按钮
local EXTRA_MINIMAP_BUTTONS = {
  "MiniMapTrackingFrame",
  "MiniMapMailFrame",
  "MiniMapBattlefieldFrame",
  "MiniMapMeetingStoneFrame",
}

-- 触发区域文字刷新的事件
local ZONE_EVENTS = {
  "MINIMAP_ZONE_CHANGED",
  "ZONE_CHANGED",
  "ZONE_CHANGED_INDOORS",
  "ZONE_CHANGED_NEW_AREA",
}

--============================================================
-- 共享状态：跨函数使用的控件引用
--============================================================
local minimapZone

--============================================================
-- 工具函数
--============================================================
local function GetGlobal(name)
  if _G and _G[name] ~= nil then return _G[name] end
  if getglobal then return getglobal(name) end
  return nil
end

local function HideFrame(frame)
  if frame and frame.Hide then frame:Hide() end
end

local function HideAllDecorations()
  for _, name in ipairs(HIDDEN_DECORATIONS) do
    HideFrame(GetGlobal(name))
  end
end

-- 递归将框体及其所有子按钮/子控件降到最低层级
local function LowerFrameTree(frame, strata, level)
  if not frame then return end
  if frame.SetFrameStrata then frame:SetFrameStrata(strata) end
  if frame.SetFrameLevel then frame:SetFrameLevel(level) end
  if frame.GetChildren then
    for _, child in ipairs({ frame:GetChildren() }) do
      LowerFrameTree(child, strata, level + 1)
    end
  end
end

local function LowerAllMinimapLayers()
  if MinimapCluster then
    LowerFrameTree(MinimapCluster, "BACKGROUND", 0)
  end
  if Minimap then
    LowerFrameTree(Minimap, "BACKGROUND", 1)
  end
  for _, name in ipairs(EXTRA_MINIMAP_BUTTONS) do
    local btn = GetGlobal(name)
    if btn then
      LowerFrameTree(btn, "BACKGROUND", 2)
    end
  end
end

--============================================================
-- 区域名称显示
--============================================================
local function UpdateZoneName()
  if not minimapZone then return end

  local zone = ""
  if type(GetMinimapZoneText) == "function" then
    zone = GetMinimapZoneText() or ""
  end
  if zone == "" and type(GetZoneText) == "function" then
    zone = GetZoneText() or ""
  end

  minimapZone:SetText(zone)
end

local function CreateZoneText(parent)
  local zone = parent:CreateFontString("PotatoUIMinimapZone", "BACKGROUND", "GameFontNormalSmall")
  if LCFONT and zone.SetFontObject then
    zone:SetFontObject(LCFONT)
  end
  zone:SetPoint("BOTTOM", Minimap, "TOP", 0, CONFIG.zoneOffsetY)
  zone:SetWidth(CONFIG.mapSize)
  zone:SetJustifyH("CENTER")
  zone:SetTextColor(1, .82, .2)
  if zone.SetShadowOffset then zone:SetShadowOffset(1, -1) end
  if zone.SetShadowColor then zone:SetShadowColor(0, 0, 0, 1) end
  return zone
end

local function RegisterZoneEvents()
  local events = CreateFrame("Frame", "PotatoUIMinimapEvents")
  for _, event in ipairs(ZONE_EVENTS) do
    events:RegisterEvent(event)
  end
  events:SetScript("OnEvent", UpdateZoneName)
end

--============================================================
-- 缩放（滚轮 & 玩家箭头）
--============================================================
local function SetMinimapZoomSafe(targetZoom)
  if not Minimap or not Minimap.SetZoom then return end
  local maxZoom = 5
  if Minimap.GetZoomLevels then
    local levels = tonumber(Minimap:GetZoomLevels())
    if levels and levels >= 1 then
      maxZoom = levels - 1
    end
  end
  if targetZoom < 0 then targetZoom = 0 end
  if targetZoom > maxZoom then targetZoom = maxZoom end

  -- 若客户端支持室内/室外缩放 CVar，同步写入以免被客户端默认逻辑拉回
  if type(GetCVar) == "function" and type(SetCVar) == "function" then
    if GetCVar("minimapZoom") ~= nil then
      SetCVar("minimapZoom", tostring(targetZoom))
    end
    if GetCVar("minimapInsideZoom") ~= nil then
      SetCVar("minimapInsideZoom", tostring(targetZoom))
    end
  end

  Minimap:SetZoom(targetZoom)
end

local function ApplyDefaultZoomDelayed(delay)
  if CONFIG.defaultZoom == nil then return end
  local timerFrame = CreateFrame("Frame")
  local elapsedTotal = 0
  timerFrame:SetScript("OnUpdate", function(_, elapsed)
    local dt = tonumber(elapsed or arg1) or 0
    elapsedTotal = elapsedTotal + dt
    if elapsedTotal >= (delay or 0.2) then
      timerFrame:SetScript("OnUpdate", nil)
      SetMinimapZoomSafe(CONFIG.defaultZoom)
    end
  end)
end

local function HandleMouseWheel(self, d)
  local delta = tonumber(d or arg1) or 0
  if delta == 0 or not Minimap then return end

  local before = Minimap.GetZoom and tonumber(Minimap:GetZoom()) or nil

  if delta > 0 and type(Minimap_ZoomIn) == "function" then
    Minimap_ZoomIn()
  elseif delta < 0 and type(Minimap_ZoomOut) == "function" then
    Minimap_ZoomOut()
  end

  local after = Minimap.GetZoom and tonumber(Minimap:GetZoom()) or nil
  if before ~= nil and after ~= nil and after ~= before then
    return
  end

  local zoom = before or 0
  SetMinimapZoomSafe(delta > 0 and (zoom + 1) or (zoom - 1))
end

local function ResizePlayerArrow(size)
  size = tonumber(size) or CONFIG.arrowSize
  local arrow = MinimapPlayerFrame or MinimapCompassTexture
  if arrow and arrow.SetWidth and arrow.SetHeight then
    arrow:SetWidth(size)
    arrow:SetHeight(size)
    return true
  end
  return false
end

--============================================================
-- 布局：容器与地图本体的定位、尺寸与最低层级
--============================================================
local function LayoutMinimapCluster()
  if not MinimapCluster then return end
  MinimapCluster:ClearAllPoints()
  MinimapCluster:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", CONFIG.offsetX, CONFIG.offsetY)
  MinimapCluster:SetWidth(CONFIG.mapSize)
  MinimapCluster:SetHeight(CONFIG.mapSize + CONFIG.clusterExtra)
end

local function LayoutMinimap()
  Minimap:ClearAllPoints()
  Minimap:SetPoint("TOP", MinimapCluster or UIParent, "TOP", 0, -14)
  Minimap:SetWidth(CONFIG.mapSize)
  Minimap:SetHeight(CONFIG.mapSize)
  Minimap:EnableMouse(true)
  Minimap:EnableMouseWheel(true)
  Minimap:SetScript("OnMouseWheel", HandleMouseWheel)

  if Minimap.SetMaskTexture then
    Minimap:SetMaskTexture("Textures\\MinimapMask")
  end
end

--============================================================
-- 初始化逻辑
--============================================================
local function SetupMinimap()
  if not Minimap then return end

  HideAllDecorations()
  LayoutMinimapCluster()
  LayoutMinimap()
  ResizePlayerArrow(CONFIG.arrowSize)

  if CONFIG.defaultZoom ~= nil then
    SetMinimapZoomSafe(CONFIG.defaultZoom)
  end

  minimapZone = CreateZoneText(MinimapCluster or UIParent)
  RegisterZoneEvents()
  UpdateZoneName()

  -- 最后统一把小地图及所有挂载按钮压到最低层级
  LowerAllMinimapLayers()
end

--============================================================
-- 入口：等玩家真正进入游戏世界后再做一次延迟缩放兜底
--============================================================
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
initFrame:RegisterEvent("MINIMAP_UPDATE_ZOOM")
initFrame:SetScript("OnEvent", function(_, evt)
  local eventName = evt or event
  if eventName == "PLAYER_ENTERING_WORLD" then
    SetupMinimap()
    ApplyDefaultZoomDelayed(0.2)
    initFrame:UnregisterEvent("PLAYER_ENTERING_WORLD")
  elseif eventName == "MINIMAP_UPDATE_ZOOM" then
    if CONFIG.defaultZoom ~= nil then
      SetMinimapZoomSafe(CONFIG.defaultZoom)
    end
    initFrame:UnregisterEvent("MINIMAP_UPDATE_ZOOM")
  end
end)
