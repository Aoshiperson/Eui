local busy = false

-- 银行打开/关闭时的行为开关
local OPEN_BANK_BAGS  = true   -- 打开银行时是否同时展开银行背包栏（5~10号）
local CLOSE_ON_BANK_CLOSE = true -- 离开银行时是否自动关闭所有包裹

local function OpenOthers()
  for i = 1, 4 do OpenBag(i) end
end

local function CloseOthers()
  for i = 1, 4 do CloseBag(i) end
end

local origOpen = OpenBackpack
OpenBackpack = function()
  origOpen()
  if busy then return end
  busy = true
  OpenOthers()
  busy = false
end

local origClose = CloseBackpack
CloseBackpack = function()
  origClose()
  if busy then return end
  busy = true
  CloseOthers()
  busy = false
end

local origToggle = ToggleBackpack
ToggleBackpack = function()
  origToggle()
  if busy then return end
  busy = true
  if IsBagOpen(0) then OpenOthers() else CloseOthers() end
  busy = false
end

------------------------------------------------------------
-- 银行：打开时自动打开所有包裹
------------------------------------------------------------
local function OpenAllBags()
  busy = true
  if not IsBagOpen(0) then origOpen() end
  for i = 1, 4 do
    if not IsBagOpen(i) then OpenBag(i) end
  end
  if OPEN_BANK_BAGS then
    for i = 5, 10 do
      if not IsBagOpen(i) then OpenBag(i) end
    end
  end
  busy = false
end

local function CloseAllBags()
  busy = true
  origClose()
  for i = 1, 4 do CloseBag(i) end
  if OPEN_BANK_BAGS then
    for i = 5, 10 do CloseBag(i) end
  end
  busy = false
end

local f = CreateFrame("Frame")
f:RegisterEvent("BANKFRAME_OPENED")
f:RegisterEvent("BANKFRAME_CLOSED")
f:SetScript("OnEvent", function()
  if event == "BANKFRAME_OPENED" then
    OpenAllBags()
  elseif event == "BANKFRAME_CLOSED" and CLOSE_ON_BANK_CLOSE then
    CloseAllBags()
  end
end)
