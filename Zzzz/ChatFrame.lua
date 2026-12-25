local _G = _G or getfenv(0)

local function log_msg(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(msg)
  end
end

local function hide_and_lock(frame)
  if not frame then return end
  frame:Hide()
  if not frame._flatLockedHidden then
    frame._flatLockedHidden = true
    frame.Show = function() end
  end
end

-- =====================================================================
-- Backdrop helpers
-- =====================================================================

local CHAT_FONT_SIZE = 9

-- Seamless backdrop for large surfaces (chat panels).
-- UI-Tooltip-Background has a baked-in edge highlight, so tiling it across a
-- large frame shows visible white seam lines. ChatFrameBackground is a plain
-- seamless 16px tile (same as Blizzard chat frames / XH_OneBag).
local function set_chat_backdrop(frame, r, g, b, a)
  r, g, b, a = r or 0, g or 0, b or 0, a or .82
  frame:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    tile = true,
    tileSize = 16,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
  })
  frame:SetBackdropColor(r, g, b, a)
end

-- =====================================================================
-- Default chat frame styling
-- =====================================================================

local function HideChatTextures(i)
  for _, s in ipairs({ "UpButton", "DownButton", "BottomButton", "ResizeBottom" }) do
    hide_and_lock(_G["ChatFrame" .. i .. s])
  end

  hide_and_lock(_G["ChatFrameMenuButton"] or ChatFrameMenuButton)

  local bg = _G["ChatFrame" .. i .. "Background"]
  if bg then
    bg:SetTexture(nil)
    bg:Hide()
  end

  for _, s in ipairs({ "TabLeft", "TabMiddle", "TabRight" }) do
    local t = _G["ChatFrame" .. i .. s]
    if t then t:SetAlpha(0) end
  end

  local tt = _G["ChatFrame" .. i .. "TabText"]
  if tt then tt:SetJustifyV("MIDDLE") end
end

local function EnableChatMouseWheel(frame)
  if not frame then return end
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(self, delta)
    local d = delta or arg1
    local f = self or frame
    if not d or not f then return end
    if d > 0 then
      if IsShiftKeyDown and IsShiftKeyDown() then
        f:ScrollToTop()
      elseif IsControlKeyDown and IsControlKeyDown() then
        f:PageUp()
      else
        f:ScrollUp()
      end
    elseif d < 0 then
      if IsShiftKeyDown and IsShiftKeyDown() then
        f:ScrollToBottom()
      elseif IsControlKeyDown and IsControlKeyDown() then
        f:PageDown()
      else
        f:ScrollDown()
      end
    end
  end)
end

local function PositionChatFrame()
  if not ChatFrame1 then return end
  ChatFrame1:ClearAllPoints()
  ChatFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 18, 30)
  ChatFrame1:SetWidth(320)
  ChatFrame1:SetHeight(160)
end

local function PositionChatEditBox()
  if not (ChatFrameEditBox and ChatFrame1) then return end

  ChatFrameEditBox:SetParent(UIParent)
  ChatFrameEditBox:SetFrameStrata("DIALOG")
  ChatFrameEditBox:ClearAllPoints()

  -- 放在 ChatFrame1 正下方外侧；若贴底挤出屏幕，可改用上方的 BOTTOMLEFT/TOPRIGHT -> TOPLEFT/TOPRIGHT
  ChatFrameEditBox:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, 4)
  ChatFrameEditBox:SetPoint("BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 0, 40)
  ChatFrameEditBox:SetHeight(60)

  -- 防止 ChatFrame1 宽度尚未就绪时被双锚点压扁
  if (ChatFrame1:GetWidth() or 0) < 100 then
    ChatFrameEditBox:ClearAllPoints()
    ChatFrameEditBox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 40)
    ChatFrameEditBox:SetWidth(400)
  end

  -- ChatFrameEditBox:SetFont("Fonts\\FRIZQT__.TTF", CHAT_FONT_SIZE)
end

-- ClearFont 已实现
--[[
local function ApplyChatFontSize()
  if not ChatFrame1 then
    log_msg("|cffff0000ChatFrame: ChatFrame1 not available|r")
    return
  end
  ChatFrame1:SetFont("Fonts\\FRIZQT__.TTF", CHAT_FONT_SIZE)
  SetChatWindowSize(1, CHAT_FONT_SIZE)
end
]]

local function StyleDefaultChatFrame()
  if not ChatFrame1 then
    log_msg("|cffff0000ChatFrame: ChatFrame1 not initialized yet|r")
    return
  end
  PositionChatFrame()
  set_chat_backdrop(ChatFrame1, 0, 0, 0, .8)
  HideChatTextures(1)
  EnableChatMouseWheel(ChatFrame1)
  PositionChatEditBox()
end

-- =====================================================================
-- 禁用并隐藏 ChatFrame2（清理频道与消息组，锁定隐藏状态）
-- =====================================================================
local function HideChatFrame2()
  local frame = ChatFrame2
  if frame then
    if ChatFrame_RemoveAllMessageGroups then
      ChatFrame_RemoveAllMessageGroups(frame)
    end
    if ChatFrame_RemoveAllChannels then
      ChatFrame_RemoveAllChannels(frame)
    end

    hide_and_lock(frame)
  end

  hide_and_lock(_G["ChatFrame2Tab"] or ChatFrame2Tab)
end

-- =====================================================================
-- Init
-- =====================================================================

local dockHooked = false
local function HookDockUpdate()
  if dockHooked or type(FCF_DockUpdate) ~= "function" then return end
  dockHooked = true
  local orig_FCF_DockUpdate = FCF_DockUpdate
  FCF_DockUpdate = function(a1, a2, a3, a4, a5)
    orig_FCF_DockUpdate(a1, a2, a3, a4, a5)
    PositionChatFrame()
    PositionChatEditBox()
    HideChatFrame2()
  end
end

local events = CreateFrame("Frame")
if events then
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("UPDATE_CHAT_WINDOWS")
  events:SetScript("OnEvent", function(self, evt)
    local e = evt or event
    if e == "PLAYER_ENTERING_WORLD" then
      events:UnregisterEvent("PLAYER_ENTERING_WORLD")
    end

    StyleDefaultChatFrame()
    HideChatFrame2()
    HookDockUpdate()
  end)
  log_msg("|cffff00ffChatFrame: Loaded successfully|r")
else
  log_msg("|cffff0000ChatFrame: Failed to create events frame|r")
end

local cf2Frame = FlatChatFrame2Guard or CreateFrame("Frame", "FlatChatFrame2Guard")
if cf2Frame then
  cf2Frame:UnregisterAllEvents()
  cf2Frame:RegisterEvent("PLAYER_LOGIN")
  cf2Frame:SetScript("OnEvent", function()
    HideChatFrame2()
    cf2Frame:UnregisterEvent("PLAYER_LOGIN")
  end)
end

if (IsLoggedIn and IsLoggedIn()) or (ChatFrame2 and ChatFrame2:IsShown()) then
  HideChatFrame2()
end
