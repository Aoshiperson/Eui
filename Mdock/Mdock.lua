------------------------------------------------------------------------
-- Mdock - Emberveil (Lua 5.1) 极速轻量小地图按钮排列插件（无底框、无持久化）
------------------------------------------------------------------------

local isAndroid = IsAndroidClient() == 1

local CONFIG = {
	Columns = 1,                        -- 每行排列几个按钮
	Spacing = isAndroid and 54 or 25,   -- 按钮间距（像素）
	ScanDelay = 3,                      -- 进游戏后延迟几秒开始扫描（等其他插件创建完按钮）
	IconSize = isAndroid and 58 or 30,  -- 按钮统一缩放后的目标大小
}

local BUILTIN_NAMES = {
	"MiniMapTrackingFrame",
	"MiniMapTracking",
	"MiniMapMailFrame",
	"MiniMapBattlefieldFrame",
	"MiniMapMeetingStoneFrame",
	"MiniMapWorldMapButton",
	"GameTimeFrame",
	"TimeManagerClockButton",
}

local IGNORE_NAMES = {
	["Minimap"] = true,
	["MinimapBackdrop"] = true,
	["MinimapCluster"] = true,
	["MinimapZoomIn"] = true,
	["MinimapZoomOut"] = true,
	["MinimapToggleButton"] = true,
	["MinimapZoneTextButton"] = true,
	["MinimapBorder"] = true,
	["MinimapBorderTop"] = true,
	["MinimapNorthTag"] = true,
	["MinimapArrowFrame"] = true,
	["LFTMinimapButton"] = true,
}

-- 彻底禁用原生小地图外框与顶部标题控件（不动 Minimap 和 MinimapCluster）
local HIDE_NATIVE_CHROME = {
	"MinimapBackdrop",
	"MinimapBorder",
	"MinimapBorderTop",
	"MinimapZoneTextButton",
	"MinimapToggleButton",
	"MinimapZoneText",
	"LFTMinimapButton",
}

local buttons = {}
local owned = {}
local function noop() end

-- 1. 隐形定位锚点（无背景、无边框、不挡点击）
local dock = CreateFrame("Frame", "MdockFrame", UIParent)
dock:SetWidth(CONFIG.IconSize)
dock:SetHeight(CONFIG.IconSize)
dock:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -4, -12)
dock:SetFrameStrata("BACKGROUND")
dock:SetFrameLevel(0)
dock:SetClampedToScreen(true)

-- 2. 重新排版所有收集到的按钮
local function LayoutButtons()
	dock:Show()

	local pad = 0
	local cols = CONFIG.Columns
	local spacing = CONFIG.Spacing
	local visibleCount = 0

	for _, f in ipairs(buttons) do
		if f and f:IsShown() then
			local w = f:GetWidth() or 32
			local scale = (w > 0) and (CONFIG.IconSize / w) or 1
			local col = visibleCount % cols
			local row = math.floor(visibleCount / cols)

			f:SetParent(dock)
			f:SetScale(scale)
			f:SetFrameStrata("BACKGROUND")
			f:SetFrameLevel(1)
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", dock, "TOPLEFT", (pad + col * spacing) / scale, -(pad + row * spacing) / scale)

			visibleCount = visibleCount + 1
		end
	end

	local usedCols = (visibleCount > 0) and math.min(visibleCount, cols) or 1
	local usedRows = (visibleCount > 0) and math.ceil(visibleCount / cols) or 1
	dock:SetWidth(pad * 2 + (usedCols - 1) * spacing + CONFIG.IconSize)
	dock:SetHeight(pad * 2 + (usedRows - 1) * spacing + CONFIG.IconSize)
end

-- 3. 轻量局部扫描（无递归、无全局遍历）
local function CollectFrame(f)
	if not f or owned[f] or f == dock then return end
	local name = f.GetName and f:GetName()
	if name and IGNORE_NAMES[name] then return end

	owned[f] = true
	table.insert(buttons, f)
end

local anchor1, anchor2, anchor3, anchor4

local function ScanChildren(parent)
	if not parent or not parent.GetChildren then return end
	local kids = { parent:GetChildren() }
	if #kids == 1 and type(kids[1]) == "table" and not kids[1].GetObjectType then
		kids = kids[1]
	end
	for _, f in ipairs(kids) do
		if f and not owned[f] and f ~= dock and f.GetPoint then
			local _, relTo = f:GetPoint(1)
			if relTo and (relTo == anchor1 or relTo == anchor2 or relTo == anchor3 or relTo == anchor4) then
				if not (f.IsObjectType and f:IsObjectType("Model")) then
					local p = f:GetParent()
					if p ~= anchor1 or (f.IsObjectType and f:IsObjectType("Button")) then
						CollectFrame(f)
					end
				end
			end
		end
	end
end

local function DisableNativeChrome()
	for _, name in ipairs(HIDE_NATIVE_CHROME) do
		local f = _G[name]
		if f then
			if f.UnregisterAllEvents then f:UnregisterAllEvents() end
			if f.SetScript then
				f:SetScript("OnUpdate", nil)
				f:SetScript("OnEvent", nil)
				f:SetScript("OnEnter", nil)
				f:SetScript("OnLeave", nil)
				if f.IsObjectType and f:IsObjectType("Button") then
					f:SetScript("OnClick", nil)
				end
			end
			if f.EnableMouse then f:EnableMouse(false) end
			if f.SetTexture then f:SetTexture(nil) end
			if f.SetText then f:SetText("") end
			if f.SetAlpha then f:SetAlpha(0) end
			f:Hide()
			f.Show = noop
		end
	end
end

local function ScanMinimapButtons()
	local mm = _G["Minimap"]
	if not mm then return end

	anchor1 = mm
	anchor2 = _G["MinimapBackdrop"]
	anchor3 = _G["MinimapCluster"]
	anchor4 = _G["MinimapBorder"]

	for _, name in ipairs(BUILTIN_NAMES) do
		local f = _G[name]
		if f then
			CollectFrame(f)
		end
	end

	ScanChildren(anchor1)
	ScanChildren(anchor2)
	ScanChildren(anchor3)
	ScanChildren(UIParent)

	-- 先把按钮搬进 dock，再安全禁用原生外框和顶部标题
	LayoutButtons()
	DisableNativeChrome()
end

SLASH_MDOCK1 = "/mdscan"
SlashCmdList["MDOCK"] = ScanMinimapButtons

-- 4. 进游戏/过图后延迟扫描，扫完立刻卸载 OnUpdate
local waitTime = 0
local function OnUpdateTimer(self, elapsed)
	local dt = elapsed or arg1 or 0
	waitTime = waitTime - dt
	if waitTime <= 0 then
		self:SetScript("OnUpdate", nil)
		ScanMinimapButtons()
	end
end

dock:RegisterEvent("PLAYER_ENTERING_WORLD")
dock:SetScript("OnEvent", function(self, event)
	waitTime = CONFIG.ScanDelay
	self:SetScript("OnUpdate", OnUpdateTimer)
end)
