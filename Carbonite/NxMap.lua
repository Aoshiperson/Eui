local _G = getfenv(0)
local L = Nx.L
Nx.Map.ShowQuestGivers = 1
Nx.Map.DockZoom = 0
function Nx.Map:Init()
	local plFaction = UnitFactionGroup ("player")
	plFaction = strsub (plFaction, 1, 1)
	self.PlFactionNum = plFaction == "A" and 0 or 1
	self.PlFactionShort = plFaction == "A" and "Ally" or "Horde"
	Nx.Map.Indoors = false
	self.Maps = {}
	self.Created = false
	self:InitFuncs()
	self:InitTables()
	self.PlyrNames = {}
	self.AFKers = {}
	self.PlyrNamesTipStr = ""
	self.ScanContinentsMod = 10
	self.ContPOIs = {}
	for cont = 1, self.ContCnt do
		self.ContPOIs[cont] = {}
	end
	self.BGTimers = {}
	local hist = {}
	self.PlyrHist = hist
	hist.LastX = -99999999
	hist.LastY = -99999999
	hist.Next = 1
	hist.Cnt = 100
	for n = 1, hist.Cnt * 4, 4 do
		hist[n] = 0
		hist[n + 1] = 0
		hist[n + 2] = 0
		hist[n + 3] = 0
	end
	Nx.MapPOITypes = {
		[0] =
		0, 0, 2, 1, 1, 0, 0, 0,  0, 1, 2, 1, 2, 2, 2, 1,
		0, 1, 1, 2, 2, 0, 1, 1,  2, 2, 0, 1, 1, 2, 2, 0,
		1, 1, 2, 2, 0, 1, 1, 2,  2, 0, 0, 1, 2, 0, 1, 1,
		2, 2,
		[136] = 1,
		[137] = 1,
		[138] = 2,
		[139] = 2,
		[141] = 1,
		[142] = 1,
		[143] = 2,
		[144] = 2,
		[146] = 1,
		[147] = 1,
		[148] = 2,
		[149] = 2,
		[151] = 1,
		[152] = 1,
		[153] = 2,
		[154] = 2,
	}
	end
function Nx.Map:SetMapByID(zone)
	if not WorldMapFrame:IsShown() then
		if zone == self:GetCurrentMapAreaID(true) then
			SetMapToCurrentZone()
		end
	end
end
function Nx.Map:GetPOITexCoords(index)
	local col = index % 16
	local row = floor(index / 16)
	local inc = 0.0625
	return col * inc, (col + 1) * inc, row * inc, (row + 1) * inc
end
function Nx.Map:GetMapArtTextures(mapId)
	local winfo = self.MapWorldInfo and self.MapWorldInfo[mapId]
	local overlay = winfo and winfo.Overlay
	if not overlay or overlay == "" then
		overlay = GetMapInfo()
	end
	local textures = {}
	if overlay and overlay ~= "" then
		for i = 1, 12 do
			textures[i] = "Interface\\WorldMap\\" .. overlay .. "\\" .. overlay .. i
		end
	end
	return textures
end
function Nx.Map:GetMapInfo(mapId)
	if not mapId or mapId == 0 then
		return nil
	end
	if mapId == 12 then mapId = 1414 end
	if mapId == 13 then mapId = 1415 end
	local winfo = self.MapWorldInfo and self.MapWorldInfo[mapId]
	local minfo = self.MapInfo and self.MapInfo[mapId]
	if not winfo and not minfo then
		return nil
	end
	local name = (winfo and winfo.Name) or (minfo and minfo.Name) or ""
	local isCont = (mapId == 12 or mapId == 13 or mapId == 1414 or mapId == 1415 or mapId == 113 or mapId == 1945)
	local mapType = (winfo and winfo.Type) or (isCont and 2 or 3)
	local parentMapID = isCont and 0 or ((winfo and winfo.ParentId) or (minfo and minfo.Cont) or 0)
	if parentMapID == mapId then
		parentMapID = 0
	end
	local outMapID = mapId
	if mapType == 2 then
		if outMapID == 1414 then outMapID = 12 end
		if outMapID == 1415 then outMapID = 13 end
	elseif mapType == 3 then
		if parentMapID == 1414 then parentMapID = 12 end
		if parentMapID == 1415 then parentMapID = 13 end
	end
	return { mapID = outMapID, name = name, mapType = mapType, parentMapID = parentMapID }
end
function Nx.Map:Open()
	local Map = Nx.Map
	local m = self.Maps[1]
	if self.Created then
		if m.Frm:IsShown() then
			m.Frm:Hide()
		else
			m.Frm:Show()
		end
		return
	end
	self.Maps[1] = {}
	self.Maps[1] = self:Create (1)
	self.Created = true
end
function Nx.Map:InitFuncs()
	self.Funcs = {
		[L["None"]] = function() end,
		[L["Show Player Zone"]] = self.GotoCurrentZone,
		[L["Show Selected Zone"]] = self.CenterMap,
		[L["Menu"]] = self.OpenMenu,
		[L["Zoom In"]] = self.ClickZoomIn,
		[L["Zoom Out"]] = self.ClickZoomOut,
	}
end
function Nx.Map:GetFuncs()
	local t = {}
	for name in pairs (self.Funcs) do
		tinsert (t, name)
	end
	sort (t)
	return t
end
local NxMapFuncs = {
	ButM = L["Show Player Zone"],
	ButMAlt = L["None"],
	ButMCtrl = L["None"],
	ButR = L["Menu"],
	ButRAlt = L["None"],
	ButRCtrl = L["None"],
	But4 = L["Show Selected Zone"],
	But4Alt = L["Add Note"],
	But4Ctrl = L["None"],
}
function Nx.Map:CallFunc (optName)
	local name = NxMapFuncs[optName]
	if name == L["None"] then
		return
	end
	local func = self.Funcs[name]
	if func then
		func (self)
	else
		Nx.prt ("Unknown map function %s", name)
	end
	return true
end
function Nx.Map:Test()
	local arr = {}
	for i=1,1000 do
		local znm = Nx.Map:GetMapNameByID(i)
		if not arr[znm] and znm then
			arr[znm] = i
		else
			if znm then
				Nx.prt("dupe " .. znm)
			else
				Nx.prt("no zone " .. i)
			end
		end
	end
end
function Nx.Map:Create (index)
	local Map = Nx.Map
	local m = {}
	setmetatable (m, self)
	self.__index = self
	m.Tick = 0
	m.Debug = nil
	m.DebugTime = nil
	m.DebugFullCoords = nil
	m.DebugAdjustScale = .1
	m.MapIndex = index
	m.MMOwn = index == 1
	-- 地图常用设置参数（可直接修改）
	m.AutoScaleOn = true		-- 开启自动缩放（按追踪目标自动调整地图缩放）
	m.AutoScaleMin = .01		-- 自动缩放最小比例
	m.AutoScaleMax = 4		-- 自动缩放最大比例
	m.MMFull = false			-- 小地图是否始终停靠在地图左上角（true=始终停靠，false=按缩放自动切换融合）
	m.MMAlpha = .1			-- 小地图融合在大地图上时的透明度（0~1）
	m.MMDockScale = .8		-- 小地图停靠时的缩放比例（野外/主城）
	m.MMDockScaleBG = .8		-- 小地图停靠时的缩放比例（战场）
	m.MMDockAlpha = 1		-- 小地图停靠时的透明度（0~1）
	m.MMDockOnAtScale = .6	-- 地图缩放低于该值时，小地图自动停靠到左上角
	m.MMSquare = false			-- 融合在大地图上时小地图形状（true=方形，false=圆形）
	m.MMDockSquare = false		-- 停靠在左上角时小地图形状（true=方形，false=圆形）
	m.DetailScale = 4		-- 地图缩放超过该值时显示高清局部细节纹理
	m.DetailAlpha = 1		-- 高清局部细节纹理透明度（0~1）
	m.POIAtScale = 1		-- 地图缩放超过该值时隐藏大陆级 POI 图标
	m.PlyrFollow = false		-- 地图自动跟随玩家当前位置
	m.InstanceMaps = false		-- 在副本/战场中是否显示副本地图纹理
	m.WorldShow = false		-- 是否显示世界大陆背景纹理
	m.KillShow = false		-- 是否显示击杀记录图标
	m.TitleH = 0
	m.PadX = 0
	m.Scale = .025
	m.RealScale = .025
	m.ScaleDraw = .025
	m.MapScale = 0.005
	m.MapW = 150
	m.MapH = 140
	m.W = m.MapW + m.PadX * 2
	m.H = m.MapH + m.TitleH + 1
	m.LClickTime = 0
	m.MouseEnabled = true
	m.Scrolling = false
	m.StepTime = 0
	m.MapId = 0
	m.BaseScale = 1
	m.PlyrX = 0
	m.PlyrY = 0
	m.PlyrRZX = 0
	m.PlyrRZY = 0
	m.PlyrDir = 0
	m.PlyrLastDir = 999
	m.PlyrSpeed = 0
	m.PlyrSpeedX = 0
	m.PlyrSpeedY = 0
	m.PlyrSpeedCalcTime = GetTime()
	m.MoveDir = 0
	m.MoveLastX = 0
	m.MoveLastY = 0
	m.ViewSavedData = {}
	m.MapPosX = 2200
	m.MapPosY = -100
	m.MapPosXDraw = m.MapPosX
	m.MapPosYDraw = m.MapPosY
	m.MapsDrawnOrder = {}
	m.MapsDrawnFade = {}
	m.MiniBlks = 6
	m.QuestAlpha = .3		-- 任务区域高亮透明度（0~1）
	m.BackgndAlpha = 1		-- 地图背景整体透明度（0~1）
	m.WorldAlpha = 1		-- 世界地图纹理透明度（0~1）
	m.DotZoneScale = 1		-- 同区域其他玩家圆点缩放
	m.DotPalScale = 1		-- 好友/公会成员圆点缩放
	m.DotPartyScale = .5		-- 小队队友圆点缩放
	m.DotRaidScale = .5		-- 团队成员圆点缩放
	m.IconNavScale = 1		-- 导航路线箭头图标缩放
	m.IconScale = 3		-- 地图各类目标/任务图标整体缩放
	m.ArrowPulse = 1
	m.ArrowScroll = 0
	m.UpdateTargetDelay = 0
	m.UpdateTrackingDelay = 0
	m.Targets = {}
	m.TargetNextUniqueId = 1
	m.Tracking = {}
	m.TrackPlyrs = {}
	m.Data = {}
	m.IconFrms = {}
	m.IconFrms.Next = 1
	m.IconNIFrms = {}
	m.IconNIFrms.Next = 1
	m.IconStaticFrms = {}
	m.IconStaticFrms.Next = 1
	m.TextFStrs = {}
	m.TextFStrs.Next = 1
	m.MMGathererUpdateDelay = 1
	local wname = m:GetWinName()
	local i = true and 2 or 1
	local win = Nx.Window:Create (wname, nil, nil, nil, i)
	m.Win = win
	win:SetBGAlpha (0, 0)
	win:CreateButtons (true)
	-- 地图窗口初始位置与大小：InitLayoutData(模式, X, Y, 宽, 高, 层级)
	-- 负数为屏幕比例（如 -.19 = 19% 屏宽，-.3 = 30% 屏高），正数为固定像素值
--	win:InitLayoutData (nil, -.0001, -.4, -.19, -.3, 1)		-- 默认地图窗口（左贴边、距顶40%、宽19%、高30%）
	win:InitLayoutData (nil, -.009, -.56, -.24, -.3, 1)		-- 默认地图窗口（左贴边、距顶40%、宽19%、高30%）
	win:InitLayoutData ("1459", -.0001, -.4, -.19, -.3, 1)	-- 战场1459窗口布局
	win:InitLayoutData ("1460", -.0001, -.4, -.19, -.3, 1)	-- 战场1460窗口布局
	win:InitLayoutData ("1461", -.0001, -.4, -.19, -.3, 1)	-- 战场1461窗口布局
	win:SetUser (m, self.OnWin)
	win.UserUpdateFade = m.WinUpdateFade
	win.Frm:SetToplevel (false)
	win.Frm.NxMap = m
	m.StartupShown = win:IsShown()
	win.Frm:Show()
	local f = CreateFrame ("Frame", nil, UIParent)
	m.Frm = f
	f.NxMap = m
	win:Attach (f, 0, 1, 0, 1)
	Nx:EmbedEvents(Nx.Map)
	Nx.Map:RegisterEvent ("PLAYER_REGEN_DISABLED", "OnEvent")
	Nx.Map:RegisterEvent ("PLAYER_REGEN_ENABLED", "OnEvent")
	Nx.Map:RegisterEvent ("ZONE_CHANGED", "OnEvent")
	Nx.Map:RegisterEvent ("ZONE_CHANGED_INDOORS", "OnEvent")
	Nx.Map:RegisterEvent ("ZONE_CHANGED_NEW_AREA", "OnEvent")
	f:SetScript("OnMouseDown", self.OnMouseDown)
	f:SetScript("OnMouseUp", self.OnMouseUp)
	f:SetScript("OnMouseWheel", self.OnMouseWheel)
	f:EnableMouse (true)
	f:EnableMouseWheel (true)
	f:SetMovable (true)
	f:SetResizable (true)
	f:SetFrameStrata ("BACKGROUND")
	f:SetMinResize (50, 50)
	m.MapW = f:GetWidth() - m.PadX * 2
	m.MapH = f:GetHeight() - m.TitleH
	local t = f:CreateTexture(nil, "BACKGROUND")
	t:SetTexture (0, 0, 0, .2)
	t:SetAllPoints (f)
	f.texture = t
	f.NoBGFade = true
	f:Show()
	local tsf = CreateFrame ("ScrollFrame", nil, f)
	m.TextScFrm = tsf
	tsf:SetAllPoints (f)
	local tf = CreateFrame ("Frame", nil, tsf)
	m.TextFrm = tf
	tf:SetPoint ("TOPLEFT", 0, 0)
	tf:SetWidth (100)
	tf:SetHeight (100)
	tsf:SetScrollChild (tf)
	m:CreateLocationTip()
	m:CreateToolBar()
	local bw, bh = win:GetBorderSize()
	local function func (self, but)
		self.AutoScaleOn = but:GetPressed()
	end
	m.ButAutoScaleOn = Nx.Button:Create (win.Frm, "MapAutoScale", nil, nil, -20, -bh, "TOPRIGHT", 12, 12, func, m)
	m.ButAutoScaleOn:SetPressed (m.AutoScaleOn)
	m.BGGrowBars = true
	m.BGIncNum = 0
	m.BGMessages = {
		L["Incoming"], L["Inc"],
		L["Clear"], L["Clear"],
		L["Help"], L["Help"],
		L["Attack"], L["Attack"],
		L["Guard"], L["Guard"],
		L["Well Defended"], L["Well Defended"],
		L["Losing"], L["Losing"],
	}
	local plf = CreateFrame ("Frame", nil, f)
	m.PlyrFrm = plf
	plf.NxMap = m
	plf:SetWidth (3)
	plf:SetHeight (3)
	t = plf:CreateTexture()
	plf.texture = t
	t:SetTexture ("Interface\\Minimap\\MinimapArrow")
	t:SetAllPoints (plf)
	plf:Show()
	m:InitFrames()
	Nx.Map.RMapId = 9000
	Nx.Map.UpdateMapID = 9000
	m:GotoPlayer()
	m:GotoCurrentZone()
	m:UpdateAll()
	m.Guide = Map.Guide:Create (m)
	self.MMFrm = _G["Minimap"]
	assert (self.MMFrm)
	m:MinimapOwnInit()
	local function func (self)
		if not Nx.InBG then
			self:GotoPlayer()
		end
	end
	MapIShow = Nx:ScheduleTimer(func, 1, m)
	f:SetScript("OnUpdate", self.OnUpdate)
	return m
end
function Nx.Map:GetWinName()
	return "NxMap" .. self.MapIndex
end
function Nx.Map:CreateToolBar()
	local bar = Nx.ToolBar:Create (self:GetWinName().."TB", self.Frm, 22, true, true)
	self.ToolBar = bar
	bar:SetUser (self)
	if not Nx.BarData then
		Nx.BarData = {
			{ "MapZIn", L["Zoom In"], self.OnButZoomIn, false },
			{ "MapZOut", L["Zoom Out"], self.OnButZoomOut, false },
		}
	end
	for i, b in ipairs (Nx.BarData) do
		if Nx.Free and i > 3 then
			break
		end
		bar:AddButton (b[1], b[2], nil, b[3], b[4])
	end
	bar:Update()
	self:UpdateToolBar()
end
function Nx.Map:UpdateToolBar()
	local out = self.Win.BackgndFadeOut
	local span = self.Win.BackgndFadeIn - out
	local tbFade = span > 0 and max (0, min (1, (self.Win.BackgndFade - out) / span)) or 1
	self.ToolBar:SetFade (tbFade)
	if tbFade > 0.05 then
		self.ToolBar.Frm:Show()
	else
		self.ToolBar.Frm:Hide()
	end
end
function Nx.Map:CreateLocationTip()
	local f = CreateFrame ("Frame", "NxMapTip", self.Frm)
	self.LocTipFrm = f
	f:SetClampedToScreen(true)
	local t = f:CreateTexture()
	f.texture = t
	t:SetAllPoints (f)
	t:SetTexture (0, 0, 0, .85)
	local fstrs = {}
	self.LocTipFStrs = fstrs
	local h = Nx.Font:GetH ("Font.MapLoc")
	for n = 1, 4 do
		local fstr = f:CreateFontString()
		tinsert (fstrs, fstr)
		fstr:SetFontObject ("GameFontNormalSmall")
		fstr:SetJustifyH ("LEFT")
	end
end
function Nx.Map:SetLocationTip (tipStr)
	local f = self.LocTipFrm
	local a = "TopRight"
	if tipStr and a ~= "None" then
		local ar = "None"
		ar = ar == "None" and a or ar
		f:ClearAllPoints()
		f:SetPoint (a, self.Frm, ar)
		local h = Nx.Font:GetH ("Font.MapLoc")
		local fstrs = self.LocTipFStrs
		local i = 1
		local textW = 0
		for s in string.gmatch (tipStr, "(%C+)") do
			local fstr = fstrs[i]
			fstr:SetPoint ("TOPLEFT", 2, 0 - (i - 1) * h)
			fstr:SetText (s)
			textW = max (textW, fstr:GetStringWidth())
			i = i + 1
		end
		for n = i, #fstrs do
			fstrs[n]:SetText ("")
		end
		f:SetWidth (4 + textW)
		f:SetHeight (2 + (i - 1) * h)
		f:Show()
	else
		f:Hide()
	end
end
function Nx.Map:StartupZoom()
end
function Nx.Map:MainOnUpdate (elapsed)
	if self.Created then
		local map = self:GetMap (1)
		local win = map.Win
		local show, showsv = win:IsShown()
		if not show then
			if showsv and not win:IsCombatHidden() then
				win:Show()
				return
			end
			self.OnUpdate (map.Frm, elapsed)
		end
	end
end
function Nx.Map:OnWin (typ)
	if typ == "Close" then
	end
end
function Nx.Map:UpdateWorldMap()
	local f = self.WorldMapFrm
	if f then
		if self.StepTime ~= 0 or self.Scrolling or IsShiftKeyDown() then
			f:Hide()
		else
			local tipf = _G["GameTooltip"]
			if tipf then
				tipf:SetFrameStrata ("TOOLTIP")
			end
			local af = _G["WorldMapFrameAreaFrame"]
			if af then
				af:SetFrameStrata ("HIGH")
			end
			f:Show()
			self:ClipZoneFrm (self.Cont, self.Zone, f, 1)
			f:SetFrameLevel (self.Level)
			if self.WorldMapFrmMapId ~= self.MapId then
				self.WorldMapFrmMapId = self.MapId
				self:SetChildLevels (f, self.Level + 1)
				self.Level = self.Level + 4
			end
		end
	end
end
function Nx.Map:SetChildLevels (frm, lvl)
	local ch = { frm:GetChildren() }
	for n, chf in pairs (ch) do
		chf:SetFrameLevel (lvl)
		if chf:GetNumChildren() > 0 then
			self:SetChildLevels (chf, lvl + 1)
		end
	end
end
function Nx.Map:SetWorldMapIcons (scale)
	for n = 1, MAX_PARTY_MEMBERS do
		local f = _G["WorldMapParty" .. n]
		if f then
			f:SetScale (scale)
		end
	end
	for n = 1, MAX_RAID_MEMBERS do
		local f = _G["WorldMapRaid" .. n]
		if f then
			f:SetScale (scale)
		end
	end
	local flags = GetNumBattlefieldFlagPositions()
	for n = 1, flags do
		local f = _G["WorldMapFlag" .. n]
		if f then
			f:SetScale (scale)
		end
	end
end
function Nx.Map:OnButZoomIn()
	self:SetScaleOverTime (2)
end
function Nx.Map:OnButZoomOut()
	self:SetScaleOverTime (-2)
end
function Nx.Map:OnButToggleGuide (but)
	self.Guide:ToggleShow()
end
function Nx.Map:InitFrames()
	local f = self.Frm
	local m = self
	self.TileFrms = {}
	local tf
	for i = 1, 150 do
		tf = CreateFrame ("Frame", nil, f)
		m.TileFrms[i] = tf
		local t = tf:CreateTexture()
		t:SetAllPoints (tf)
		tf.texture = t
	end
	Nx.ContBlks = {
		{
			0,1,1,0,
			0,1,1,0,
			0,1,1,0
		},
		{
			0,1,1,0,
			0,1,1,0,
			0,1,1,0
		},
		{
			1,1,1,1,
			1,1,1,1,
			1,1,1,1
		},
		{
			1,1,1,1,
			1,1,1,1,
			1,1,1,1
		}
	}
	self.ContFrms = {}
	for n = 1, Nx.Map.ContCnt do
		self.ContFrms[n] = {}
		local mapFileName = self.MapInfo[n].FileName
		local texi = 1
		local tileX = self.MapInfo[n].TileX or 4
		local tileY = self.MapInfo[n].TileY or 3
		local numtiles = tileX * tileY
		for i = 1, numtiles do
			if Nx.ContBlks[n][i] ~= 0 then
				local cf = CreateFrame ("Frame", nil, f)
				m.ContFrms[n][i] = cf
				local t = cf:CreateTexture()
				t:SetAllPoints (cf)
				cf.texture = t
				if n == 0 then
					t:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\Cont\\".."Kal"..texi)
					texi = texi + 1
				else
					t:SetTexture ("Interface\\WorldMap\\"..mapFileName.."\\"..mapFileName..i)
				end
			end
		end
	end
	self.MiniFrms = {}
	for n = 1, self.MiniBlks ^ 2 do
		local tf = CreateFrame ("Frame", nil, f)
		m.MiniFrms[n] = tf
		local t = tf:CreateTexture()
		tf.texture = t
		t:SetAllPoints (tf)
	end
	self:InitHotspots()
end
function Nx.Map:InitHotspots()
	local quad = {}
	self.WorldHotspots = quad
	local quadCity = {}
	self.WorldHotspotsCity = quadCity
	for contN = 1, Nx.Map.ContCnt do
		cname = self:GetWorldContinentInfo (contN)
		if not cname then
			break
		end
		for _,zoneN in pairs(Nx.Map.MapZones[contN]) do
			zname, zx, zy, zw, zh = self:GetWorldZoneInfo (contN, zoneN)
			if not zx then
				break
			end
			local color, infoStr = self:GetMapNameDesc (zoneN)
			local tipStr = format ("%s, %s%s (%s)", L[cname], color, zname, infoStr)
			local loc = Nx.MapWorldHotspots[nxz]
			local locSize = 4
			local mapId = zoneN
			if not loc then
				loc = Nx.MapWorldHotspots2[mapId]
				if loc then
					locSize = 12
				else
					loc = format ("%c%c%c%c", 85, 85, 135, 135)
				end
			end
			for n = 0, 100 do
				local locN = n * locSize + 1
				local loc1 = strsub (loc, locN, locN + locSize - 1)
				if loc1 == "" then
					break
				end
				local zx, zy, zw, zh
				if locSize == 4 then
					zx, zy, zw, zh = Nx.Map:UnpackLocRect (loc1)
				else
					zx = tonumber (strsub (loc1, 1, 3), 16) * 100 / 4095
					zy = tonumber (strsub (loc1, 4, 6), 16) * 100 / 4095
					zw = tonumber (strsub (loc1, 7, 9), 16) * 1002 / 4095
					zh = tonumber (strsub (loc1, 10, 12), 16) * 668 / 4095
				end
				local spot = {}
				local wzone = self:GetWorldZone (mapId)
				if wzone.City or wzone.StartZone then
					tinsert (quadCity, spot)
				else
					tinsert (quad, spot)
				end
				spot.MapId = mapId
				spot.x = tonumber (strsub (loc1, 1, 3), 16)
				spot.y = tonumber (strsub (loc1, 4, 6), 16)
				spot.zx = zx
				spot.zy = zy
				local wx, wy = self:GetWorldPos (mapId, zx, zy)
				spot.WX1 = wx
				spot.WY1 = wy
				zw = zw / 1002 * 100
				zh = zh / 668 * 100
				local wx, wy = self:GetWorldPos (mapId, zx + zw, zy + zh)
				spot.WX2 = wx
				spot.WY2 = wy
				spot.NxTipBase = tipStr
			end
		end
	end
end
function Nx.Map:GetMapNameDesc (mapId)
	local whichzone = Nx.Zones[mapId] or Nx.Zones[0]
	local _, minLvl, maxLvl, faction = Nx.Split ("|", whichzone)
	minLvl = tonumber (minLvl)
	faction = tonumber (faction)
	local infoStr = format ("%d-%d", minLvl, maxLvl)
	local color = "|cffffffff"
	if self.PlFactionNum == faction then
		color = "|cff20ff20"
	elseif faction == 2 then
		color = "|cffffff00"
	elseif faction < 2 then
		color = "|cffff6060"
	end
	if minLvl == 0 then
		infoStr = L["Any"]
	end
	if self:GetWorldZone(mapId).City then
		infoStr = L["City"]
		minLvl = -1
	end
	return color, infoStr, minLvl
end
function Nx.Map:MinimapOwnInit()
	self.MMScales = {}
	for n = 1, 6 do
		self.MMScales[n] = (8 - n) * 66.6666666666666 / 5.0
	end
	self.MMScalesC = { 300, 240, 180, 120, 80, 50 }
	for n = 1, 6 do
		self.MMScalesC[n] = self.MMScalesC[n] / 5.0
	end
	local mm = self.MMFrm
	if not self.MMOwn then
		self.Win:Show (self.StartupShown)
		return
	end
	mm:SetMaskTexture ("textures\\MinimapMask")
	self:MinimapNodeGlowInit()
	mm:SetClampedToScreen (true)
	mm:SetWidth (140)
	mm:SetHeight (140)
	self.MMAlphaDelay = 100
	mm:SetParent (self.Frm)
	local maf = CreateFrame ("Frame", nil, mm)
	self.MMArrowFrm = maf
	maf:SetWidth (24)           --小地图箭头大小
	maf:SetHeight (24)
	maf:SetPoint ("CENTER", mm, "CENTER", 0, 0)
	local mat = maf:CreateTexture (nil, "OVERLAY")
	maf.texture = mat
	mat:SetTexture ("Interface\\Minimap\\MinimapArrow")
	mat:SetAllPoints (maf)
	maf:Hide()
	mm:SetScript("OnMouseDown", self.MinimapOnMouseDown)
	mm:SetScript("OnMouseUp", self.MinimapOnMouseUp)
	mm:SetScript("OnEnter", self.MinimapOnEnter)
	mm:SetScript("OnLeave", self.MinimapOnLeave)
end
function Nx.Map:MinimapOnMouseDown (button)
	local this = self
	local map = Nx.Map.Maps[1]
	if (map.MMZoomType == 0 and button == "LeftButton") or
			(IsShiftKeyDown() and not IsControlKeyDown()) then
		this.NXPing = true
	else
		this.NXPing = nil
		this.NxMap = map
		map.OnMouseDown (this, button)
	end
end
function Nx.Map:MinimapOnMouseUp (button)
	local this = self
	local map = Nx.Map.Maps[1]
	if this.NXPing then
		if map.MMZoomType == 0 then
			Minimap_OnClick (this)
		else
			map:Ping()
		end
	else
		this.NxMap = map
		map.OnMouseUp (this, button)
	end
end
function Nx.Map:Ping()
	local frm = self.Frm
	local mx, my = Nx.Util_GetMouseClampedXY (frm)
	local top = frm:GetTop()
	local bottom = frm:GetBottom()
	my = top - (my + bottom)
	local mm = self.MMFrm
	local scales = self.MMScales
	local info = self.MapWorldInfo[self.MapId]
	if info.City and not info.MMOutside then
		scales = self.MMScalesC
	end
	local zoom = mm:GetZoom() + 1
	local wx, wy = self:FramePosToWorldPos (mx, my)
	local sc = scales[zoom] / mm:GetWidth()
	local x = wx - self.PlyrX
	local y = self.PlyrY - wy
	mm:PingLocation (x / sc, y / sc)
end
function Nx.Map:MinimapOnEnter (motion)
	local map = Nx.Map.Maps[1]
	if map.MMZoomType ~= 0 then
		local this = self
		this.NxMap = map
		map.IconOnEnter (self, motion)
	end
end
function Nx.Map:MinimapOnLeave (motion)
	local map = Nx.Map.Maps[1]
	if map.MMZoomType ~= 0 then
		local this = self
		this.NxMap = map
		map.IconOnLeave (self, motion)
	end
end
CreateFrame("FRAME","NXMinimapBlinkerFrame")
function Nx.Map:MinimapNodeGlowInit (reset)
	local mm = self.MMFrm
	Nx:CancelTimer (MapNodeGlow)
	if reset then
	end
	local delay = 0
	if delay > 0 then
		if not self.MMGlowInited then
			self.MMGlowInited = true
			local t = NXMinimapBlinkerFrame:CreateTexture (nil, "OVERLAY")
			t:SetAllPoints()
			t:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\MMOIcons")
			local t = NXMinimapBlinkerFrame:CreateTexture (nil, "OVERLAY")
			t:SetAllPoints()
			t:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\MMOIconsG")
		end
		GlowLetter = ""
		MapNodeGlow = Nx:ScheduleRepeatingTimer(self.OnMinimapNodeGlowTimer, 0.15, self)
	end
end
function Nx.Map:OnMinimapNodeGlowTimer (name)
	if GlowLetter == "" then
		self:MinimapNodeGlowSet ("")
		GlowLetter = "G"
	else
		self:MinimapNodeGlowSet("G")
		GlowLetter = ""
	end
	return 0 * 2
end
function Nx.Map:MinimapNodeGlowSet (letter)
end
function Nx.Map:MinimapUpdate()
	if not self.MMOwn then
		return
	end
	if self.DebugScale then
		self.MMScale = 0
		local sc = self.DebugScale
		for n = 1, 6 do
			self.MMScales[n] = (8 - n) * 66.6666666666666 / sc
		end
	end
	local mm = self.MMFrm
	local scales = self.MMScales
	local info = self.MapWorldInfo[Nx.Map.UpdateMapID]
	if not info then
		info = {}
	end
	if info.City and not info.MMOutside then
		scales = self.MMScalesC
	end
	local zoomType = 0
	local zoom = mm:GetZoom (1)
	local dock = self.MMFull
		if (self:IsInstanceMap(Nx.Map.RMapId) or self:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps then
		dock = true
	end
	if not dock and not self.InstanceId
			and self.ScaleDraw > self.MMDockOnAtScale then
		if not UnitAffectingCombat("player") then
			mm:ClearAllPoints()
		else
			return
		end
		for n = 1, 6 do
			local sz = scales[n]
			if self:ClipMMW (mm, self.PlyrX, self.PlyrY, sz, sz) then
				zoomType = n
				break
			end
		end
	end
	local al = self.MMAlpha
	local indoors = IsIndoors() or Nx.Map.Indoors
	local resting = IsResting()
	local indoorChange = self.Indoors ~= indoors
	self.Indoors = indoors
	local bugged = false
	local bugtest = GetSubZoneText()
	for _,zonetest in ipairs(Nx.BuggedAreas) do
		if Nx.Map:GetCurrentMapAreaID() == zonetest and not indoors then
			bugged = true
		end
	end
	for _,zonetest in ipairs(Nx.BuggedSubZones) do
		if bugtest == zonetest then
			bugged = true
		end
	end
	if self.InstanceId and not self.InstanceMaps then
		al = 1
	else
		if indoors then
			zoomType = 0
		end
		if bugged then
			zoomType = 0
		end
		if Nx.InBG then
			zoomType = 0
		end
		if zoomType == 0 then
			al = 1
		end
		if IsControlKeyDown() or IsIndoors() or Nx.Map.Indoors then
			al = IsAltKeyDown() and 1 or .8
			self.MMZoomChanged = true
		end
	end
	if self.MMZoomType ~= zoomType or zoomType > 0 and self.MMScale ~= self.ScaleDraw
			or indoorChange then
		self.MMZoomType = zoomType
		self.MMScale = self.ScaleDraw
		self.MMZoomChanged = true
		if self.MMAlphaDelay == 0 then
			self.MMAlphaDelay = 2
		end
	end
	if self.MMAlphaDelay > 0 then
		self.MMAlphaDelay = self.MMAlphaDelay - 1
		self.MMZoomChanged = true
	end
	mm:SetAlpha (al)
	if zoomType > 0 then
		self:MinimapUpdateMask ("Square")
		local above = IsControlKeyDown()
		local lvl = self.Level
		if above then
			lvl = lvl + 15
		end
		mm:SetFrameLevel (lvl)
		self.Level = self.Level + 2
	else
		local sc = self.MMFScale
		self.MMFScale = Nx.InBG and self.MMDockScaleBG or self.MMDockScale
		if self.MMFull then
			self.MMFScale = min (self.MapW, self.MapH) / 140
		end
	end
end
function Nx.Map:MinimapUpdateEnd()
	if not self.MMOwn then
		return
	end
	if UnitAffectingCombat("player") then
		return
	end
	local mm = self.MMFrm
	local mmfull = self.MMFull
	local info = self:GetWorldZone(Nx.Map:GetCurrentMapAreaID())
	local _, class = UnitClass("player");
	if (self:IsInstanceMap(Nx.Map.UpdateMapID) or self:IsBattleGroundMap(Nx.Map.UpdateMapID)) and self.InstanceMaps then
	else
		if self.MMFScale < .02
			or Nx.Map.NInstMapId ~= nil
			or info.City and not info.MMOutside
		then
			mm:SetPoint ("TOPLEFT", 1, 0)
			mm:SetScale (.02)
			mm:SetFrameLevel (1)
			if self.MMArrowFrm then self.MMArrowFrm:Hide() end
			return
		end
	end
	if self.MMZoomType == 0 then
		self:MinimapUpdateMask ("DockSquare")
		local iconScale = 1
		self:MinimapSetScale (self.MMFScale, iconScale)
		local x = 0
		local y = 0
		local sz = 140 * self.MMFScale
		mm:ClearAllPoints()
		mm:SetPoint ("TOPLEFT", (x + 0) / iconScale,
										(-y - 0) / iconScale)
		mm:Show()
		if (self:IsInstanceMap(Nx.Map.RMapId) or self:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps then
			mm:SetFrameLevel (self.Level + 50)
		else
			mm:SetFrameLevel (self.Level)
		end
		self.Level = self.Level + 2
		if self.MMArrowFrm then
			local maf = self.MMArrowFrm
			maf:SetFrameLevel (mm:GetFrameLevel() + 2)
			local rad = math.rad (self.PlyrDir or 0)
			local c = math.cos (rad) * .5
			local s = math.sin (rad) * .5
			maf.texture:SetTexCoord (
				.5 - c - s, .5 + s - c,
				.5 - c + s, .5 + s + c,
				.5 + c - s, .5 - s - c,
				.5 + c + s, .5 - s + c
			)
			maf:Show()
		end
	elseif self.MMArrowFrm then
		self.MMArrowFrm:Hide()
	end
	if self.MMZoomChanged then
		self.MMZoomChanged = false
		local zoom = max (self.MMZoomType - 1, 0)
		if self.MMZoomType == 0 then
			zoom = Nx.Map.DockZoom
		end
		local z = zoom - 1
		if z < 0 then
			z = 1
		end
		mm:SetZoom (z)
		mm:SetZoom (zoom)
		if self.MMZoomType == 0 then
			mm:SetAlpha (1)
		end
	end
end
function Nx.Map:MinimapSetScale (scale, iconScale)
	if UnitAffectingCombat("player") then
		return
	end
	local mm = self.MMFrm
	local sz = 140 * scale / iconScale
	mm:SetWidth (sz)
	mm:SetHeight (sz)
	mm:SetScale (iconScale)
end
function Nx.Map:MinimapUpdateMask (optName)
	local isSquare = (optName == "DockSquare") and self.MMDockSquare or self.MMSquare
	local name = isSquare and "Interface\\Buttons\\White8x8" or "textures\\MinimapMask"
	if self.MMMaskName ~= name then
		self.MMMaskName = name
		local mm = self.MMFrm
		mm:SetMaskTexture (name)
	end
end
function Nx.Map:Menu_OnGoto (item)
	self:SetTargetAtClick()
end
function Nx.Map:Menu_OnClearGoto (item)
	self:ClearTargets()
	self.Guide:ClearAll()
end
function Nx.Map:Menu_OnScaleRestore()
	local s = Nx.Map:GetMap(1).ScaleSave
	if s then
		Nx.Map:GetMap(1).Scale = s
		Nx.Map:GetMap(1).RealScale = s
		Nx.Map:GetMap(1).StepTime = 10
	end
end
function Nx:NXMapKeyScaleRestore()
	local map = Nx.Map:GetMap (1)
	map:Menu_OnScaleRestore()
end
function Nx.Map:Menu_OnShowPlayerZone()
	self:GotoCurrentZone()
end
function Nx.Map:Menu_OnWhisper()
	for _, name in pairs (Nx.Map.PlyrNames) do
		local box = ChatFrameEditBox
		if box then
			if not box:IsShown() and ChatFrame_OpenChat then ChatFrame_OpenChat("") end
			box:SetText ("/w " .. name .. " " .. (box:GetText() or ""))
		end
		break
	end
end
function Nx.Map:Menu_OnInvite()
	for _, name in pairs (Nx.Map.PlyrNames) do
		InviteUnit (name)
		break
	end
end
function Nx.Map:Menu_OnGetQuests (item)
	if Nx.Quest then
	for _, name in pairs (Nx.Map.PlyrNames) do
		Nx.Quest:GetFromPlyr (name)
		break
	end
	end
end
function Nx.Map:Menu_OnTrackPlyr (item)
	for _, name in pairs (Nx.Map.PlyrNames) do
		self.TrackPlyrs[name] = true
	end
end
function Nx.Map:Menu_OnRemoveTracking (item)
	for _, name in pairs (Nx.Map.PlyrNames) do
		self.TrackPlyrs[name] = nil
	end
end
function Nx.Map:Menu_OnReportPlyrAFK (item)
	local n = 0
	for k, v in pairs (Nx.Map.AFKers) do
		ReportPlayerIsPVPAFK (v)
		n = n + 1
	end
	Nx.prt ("%d " .. L["reported"], n)
end
function Nx.Map:GMenuOpen (icon, typ)
	local map = self
	Nx.ShowDropDown("NxMapGIconDropDown", function()
		if typ == 3000 then
			if icon.UData then
				Nx.AddDropDownItem(L["Toggle Instance Map"], function() map:GMenu_OnTogInst() end)
			end
			if icon.FavData1 then
				Nx.AddDropDownItem(L["Find Note"], function() map:GMenu_OnFindNote() end)
			end
		end
		Nx.AddDropDownItem(L["Goto"], function() map:GMenu_OnGoto() end)
		Nx.AddDropDownItem(L["Clear Goto"], function() map:Menu_OnClearGoto() end)
		Nx.AddDropDownItem(L["Paste Link"], function() map:GMenu_OnPasteLink() end)
	end)
end
function Nx.Map:GMenu_OnTogInst()
	local icon = self.ClickIcon
	local mapId = icon.UData
	if mapId then
		if self.InstMapId == mapId then
			self:SetInstanceMap()
		else
			local atlas = _G["AtlasMaps"]
			if not (Nx.Map.InstanceInfo[mapId] or atlas) then
				UIErrorsFrame:AddMessage ("This instance map requires the Atlas addon be installed", 1, .1, .1, 1)
				return
			end
			self:SetInstanceMap (mapId)
		end
	end
end
function Nx.Map:GMenu_OnFindNote()
	Nx.Notes:ShowIconNote (self.ClickIcon)
end
function Nx.Map:ToggleShow()
	if not self.Maps then
		return
	end
	local map = self:GetMap (1)
	local win = map and map.Win
	if not win then return end
	win:Show (not win:IsShown())
	if Nx.TooltipOwner == win.Frm then
		GameTooltip:Hide()
		Nx.TooltipOwner = nil
	end
end
function Nx:NXMapKeyTogMiniFull()
	if Nx.Free then
		return
	end
	local map = Nx.Map:GetMap (1)
	map.MMFull = not map.MMFull
	map.MMZoomChanged = true
end
function Nx.Map:MouseEnable (max)
	local on = true
	if self.MouseEnabled ~= on then
		self.MouseEnabled = on
		self.Win:EnableMouse (on)
		if on then
			self.ButAutoScaleOn.Frm:Show()
			self:UpdateToolBar()
		else
			self.ButAutoScaleOn.Frm:Hide()
			self.ToolBar.Frm:Hide()
		end
		self.Frm:EnableMouse (on)
		self.Frm:EnableMouseWheel (on)
		self.MMFrm:EnableMouse (on)
		self.MMFrm:EnableMouseWheel (on)
		for n, f in ipairs (self.IconFrms) do
			f:EnableMouse (on)
		end
		for n, f in ipairs (self.IconStaticFrms) do
			f:EnableMouse (on)
		end
	end
end
function Nx.Map:OnEvent (event, ...)
	local map = Nx.Map:GetMap (1)
	if event == "WORLD_MAP_UPDATE" then
		if not map.Win then
			return
		end
		if map.Win.Frm:IsVisible() then
			map:UpdateAll()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		local win = map.Win
		if (false and win:IsSizeMax()) then
			map.Win.Frm:Hide()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		if Nx.Map.NInstMapId then
			Nx.Map:Menu_OnScaleRestore()
			Nx.Map.NInstMapId = nil
			Nx.Map:HideNewPlrFrame()
		end
		if not WorldMapFrame:IsShown() then
			SetMapToCurrentZone()
		end
	elseif event == "ZONE_CHANGED" then
		Nx.Map.Indoors = false
		Nx.Map.NInstMapId = nil
		Nx.Map:HideNewPlrFrame()
		Nx.Map:SetToCurrentZone()
	elseif event == "ZONE_CHANGED_INDOORS" then
		Nx.Map.Indoors = true
		Nx.Map.NInstMapId = nil
		Nx.Map:HideNewPlrFrame()
		Nx.Map:SetToCurrentZone()
	end
end
function Nx.Map:OnMouseDown (button)
	local map = self.NxMap
	local this = map.Frm
	local x, y = GetCursorPosition()
	x = x / this:GetEffectiveScale()
	y = y / this:GetEffectiveScale()
	map:CalcClick()
	ResetCursor()
	if button == "LeftButton" then
		if IsControlKeyDown() and map:CallFunc ("ButLCtrl") then
		elseif IsAltKeyDown() and map:CallFunc ("ButLAlt") then
		elseif IsShiftKeyDown() then
			map:Ping()
		else
			if map:IsDoubleClick() then
				map:CenterMap()
				map.DebugMapId = map.MapId
			else
				if (Nx.Map:IsInstanceMap(Nx.Map.RMapId) or Nx.Map:IsBattleGroundMap(Nx.Map.RMapId)) and map.InstanceMaps then
					return
				end
				map.LClickTime = GetTime()
				map.Scrolling = true
				map.ScrollingX = x
				map.ScrollingY = y
				map.ScrollingFrm = map.ClickFrm
			end
		end
	elseif button == "MiddleButton" then
		if IsControlKeyDown() then
			map:CallFunc ("ButMCtrl")
		elseif IsAltKeyDown() then
			map:CallFunc ("ButMAlt")
		else
			map:CallFunc ("ButM")
		end
	elseif button == "RightButton" then
		if IsControlKeyDown() and map:CallFunc ("ButRCtrl") then
		elseif IsAltKeyDown() and map:CallFunc ("ButRAlt") then
		else
			map:CallFunc ("ButR")
		end
	elseif button == "Button4" then
		if IsControlKeyDown() then
			map:CallFunc ("But4Ctrl")
		elseif IsAltKeyDown() then
			map:CallFunc ("But4Alt")
		else
			map:CallFunc ("But4")
		end
	end
end
function Nx.Map:CalcClick()
	local f = self.Frm
	local x, y = GetCursorPosition()
	x = x / f:GetEffectiveScale()
	y = y / f:GetEffectiveScale()
	self.ClickFrmX = x - f:GetLeft()
	self.ClickFrmY = f:GetTop() - y
end
function Nx.Map:IsDoubleClick()
	if GetTime() - self.LClickTime < .5 then
		self.LClickTime = 0
		return true
	end
end
function Nx.Map:OpenMenu()
	local map = self
	self.MenuMapId = self.MapId
	Nx.ShowDropDown("NxMapDropDown", function()
		Nx.AddDropDownItem(L["Show Player Zone"], function() map:Menu_OnShowPlayerZone() end)
		Nx.AddDropDownItem(L["Follow You"], function() map.PlyrFollow = not map.PlyrFollow end, map.PlyrFollow)
		Nx.AddDropDownItem(L["Show Instance Map"], function() map.InstanceMaps = not map.InstanceMaps end, map.InstanceMaps)
		Nx.AddDropDownItem(L["Show World"], function() map.WorldShow = not map.WorldShow end, map.WorldShow)
		Nx.AddDropDownItem(L["Route Targets"], function() map:RouteTargets() end)
		Nx.AddDropDownItem(L["Reverse Targets"], function() map:ReverseTargets() end)
		Nx.AddDropDownItem(L["Clear Goto"], function() map:ClearTargets() end)
	end)
end
function Nx.Map:OnMouseUp (button)
	local this = self
	local map = this.NxMap
	map.Scrolling = false
end
function Nx.Map:ClickZoomIn()
	self:MouseWheel (1)
end
function Nx.Map:ClickZoomOut()
	self:MouseWheel (-1)
end
function Nx.Map:OnMouseWheel (value)
	self.NxMap:MouseWheel (value)
end
function Nx.Map:MouseWheel (value)
	local map = self
	local this = map.Frm
	if (Nx.Map:IsInstanceMap(Nx.Map.RMapId) or Nx.Map:IsBattleGroundMap(Nx.Map.RMapId)) and map.InstanceMaps then
		return
	end
	if map.MMZoomType == 0 and Nx.Util_IsMouseOver (map.MMFrm) then
		map.MMZoomChanged = true
		local i = Nx.Map.DockZoom
		if value < 0 then
			i = max (i - 1, 0)
		else
			i = min (i + 1, 5)
		end
		Nx.Map.DockZoom = i
		return
	end
	local x, y = GetCursorPosition()
	x = x / this:GetEffectiveScale()
	y = y / this:GetEffectiveScale()
	local left = this:GetLeft()
	local rgt = this:GetRight()
	local top = this:GetTop()
	local bot = this:GetBottom()
	local ox = map.MapPosX + (x - left - map.PadX - map.MapW / 2) / map.Scale
	local oy = map.MapPosY + (top - y - map.TitleH - map.MapH / 2) / map.Scale
	map.Scale = map:ScrollScale (value)
	map.StepTime = 10
	map.MapScale = map.Scale / 10.02
	local nx = map.MapPosX + (x - left - map.PadX - map.MapW / 2) / map.Scale
	local ny = map.MapPosY + (top - y - map.TitleH - map.MapH / 2) / map.Scale
	map.MapPosX = map.MapPosX + ox - nx
	map.MapPosY = map.MapPosY + oy - ny
end
function Nx.Map:ScrollScale (value)
	local s = self.Scale
	if value < 0 then
		value = value * .76923
	end
	return math.max (s + value * s * .3, .015)
end
function Nx.Map:SetScaleOverTime (steps)
	local step = steps >= 0 and 1 or -1
	for n = 1, abs (steps) do
		self.Scale = self:ScrollScale (step)
	end
	self.StepTime = 10
end
local ttl = 0
function Nx.Map.OnUpdate (this, elapsed)
	ttl = ttl + elapsed
	if ttl < .05 then
		return
	end
	ttl = 0
	local Nx = Nx
	local profileTime = GetTime()
	local map = this.NxMap
	local gopts = map.GOpts
	map.Tick = map.Tick + 1
	map.EffScale = this:GetEffectiveScale()
	map.Size1 = 1.0 * .75 / map.EffScale
	local winx, winy = Nx.Util_IsMouseOver (this)
	if not this:IsVisible() or not map.MouseEnabled then
		winx = nil
		map.Scrolling = false
	end
	if (Nx.Map:IsInstanceMap(Nx.Map.RMapId) or Nx.Map:IsBattleGroundMap(Nx.Map.RMapId)) and map.InstanceMaps then
		winx = nil
		map.Scrolling = false
	end
	if map.MMZoomType == 0 and Nx.Util_IsMouseOver (map.MMFrm) then
		winx = nil
	end
	map.MouseIsOver = winx
	if winx then
		Nx.Map.MouseOver = true
	else
		Nx.Map.MouseOver = false
	end
	if Nx.Map:IsInstanceMap(Nx.Map.RMapId) then
	end
	if map.Scrolling then
		local cx, cy = GetCursorPosition()
		cx = cx / map.EffScale
		cy = cy / map.EffScale
		local x = cx - map.ScrollingX
		local y = cy - map.ScrollingY
		if x ~= 0 or y ~= 0 then
			map.LClickTime = 0
		end
		map.ScrollingX = cx
		map.ScrollingY = cy
		local left = this:GetLeft()
		local top = this:GetTop()
		local mx = x / map.ScaleDraw
		local my = y / map.ScaleDraw
		map.MapPosXDraw = map.MapPosXDraw - mx
		map.MapPosYDraw = map.MapPosYDraw + my
		map.MapPosX = map.MapPosXDraw
		map.MapPosY = map.MapPosYDraw
		map.Scale = map.ScaleDraw
	end
	map:Update (elapsed)
	local title = map:IdToName (map.UpdateMapID)
	if title == "?" or title == "" then
		local zt = GetRealZoneText()
		if zt and zt ~= "" then
			title = zt
		end
	end
	for n = 1, (MAX_BATTLEFIELD_QUEUES or 3) do
		local status, _, instId = GetBattlefieldStatus (n)
		if status == "active" then
			title = title .. format (" #%s", instId)
			break
		end
	end
	if map.PlyrRZX ~= 0 or map.PlyrRZY ~= 0 then
		if map.DebugFullCoords then
			title = title .. format (" %4.2f, %4.2f", map.PlyrRZX, map.PlyrRZY)
		else
			title = title .. format (" %4.1f, %4.1f", map.PlyrRZX, map.PlyrRZY)
		end
	end
	if map.PlyrSpeed > 0 then
		local speed = map.PlyrSpeed
		local sa = Nx.Map.MapWorldInfo[map.MapId] and Nx.Map.MapWorldInfo[map.MapId].ScaleAdjust or 1
		if sa then
			speed = speed * sa
		end
		speed = speed / 6.4 * 100 - 100
		if abs (speed) < .5 then
			speed = 0
		end
		title = title..format (" |cffa0a0a0" .. L["Speed"] .. "%+.0f%%", speed)
	end
	local cursorLocStr = ""
	local cursorLocXY = ""
	local menuOpened = (DropDownList1 and DropDownList1:IsShown())
	if winx then
		winy = this:GetHeight() - winy
		if winy >= map.TitleH then
			local wx, wy = map:FramePosToWorldPos (winx, winy)
			if not menuOpened then
				map:CheckWorldHotspots (wx, wy)
			end
			local x, y = map:GetZonePos (Nx.Map.RMapId, wx, wy)
			x = floor (x * 10) / 10
			y = floor (y * 10) / 10
			local dist = ((wx - map.PlyrX) ^ 2 + (wy - map.PlyrY) ^ 2) ^ .5 * 4.575
			cursorLocXY = format ("|cff80b080%.1f %.1f %.0f " .. L["yds"], x, y, dist)
			cursorLocStr = cursorLocXY
		end
	else
		if not map.Scrolling and not menuOpened then
			local rid = map.RMapId
			if rid ~= 9000 then
				local mapId = map:GetCurrentMapId()
				if map:IsInstanceMap (rid) then
					if not Nx.Map.InstanceInfo[rid] then
						local lrid = Nx.Map.MapWorldInfo[rid].EntryMId
						if lrid ~= nil then rid = lrid end
					end
					local lvl = Nx.Map:GetCurrentMapDungeonLevel()
					if lvl ~= map.InstLevelSet then
						map.MapId = 0
					end
				end
				if map.UpdateMapID ~= rid then
					if map:IsBattleGroundMap (rid) then
						Nx.Map:SetToCurrentZone()
						Nx.Map.UpdateMapID = WorldMapFrame.mapID
					else
						map:SetCurrentMap (rid)
					end
				end
			end
		end
	end
	if Nx.Tick % 3 == 0 then
		local tip = format (" %s", cursorLocStr)
		if map.Debug and winx then
			local x, y = map:FramePosToWorldPos (winx, winy)
			tip = tip .. format ("\n|cffc080a0%.2f WXY %6.2f %6.2f PXY %6.2f %6.2f", map.Scale, x, y, map.PlyrX, map.PlyrY)
			map.DebugWX = x
			map.DebugWY = y
		end
		local over = winx and not Nx.Util_IsMouseOver (map.ToolBar.Frm)
		map:SetLocationTip (over and not menuOpened and map.WorldHotspotTipStr and (map.WorldHotspotTipStr .. tip))
	end
	if map.Win:IsSizeMax() then
		local s = Nx.Map:GetZoneAchievement (true)
		if s then
			title = title .. "  " .. s
		end
	end
	map.Win:SetTitle (title, 1)
	local s = GetSubZoneText()
	if not s or s == "" then
		s = GetZoneText() or ""
	end
	local pvpType = GetZonePVPInfo()
	if pvpType then
		s = s .. " (" .. (L[pvpType] or pvpType) .. ")"
	end
	map.Win:SetTitle (format ("%s %s", s, cursorLocXY or ""), 2)
end
function Nx.Map:UpdateAll()
	self.NeedWorldUpdate = true
end
function Nx.Map:UpdateWorld()
	self.NeedWorldUpdate = false
	if not Nx.Map.MouseOver and not Nx.Util_IsMouseOver(self.MMFrm) then
		Nx.Map:SetToCurrentZone()
	end
	local mapId = self:GetCurrentMapId()
	local winfo = self.MapWorldInfo[mapId]
	if winfo and self.MapWorldInfo[mapId].BaseMap then
	  winfo = self.MapWorldInfo[self.MapWorldInfo[mapId].BaseMap]
	end
	local i = self:GetExploredOverlayNum()
	if self.CurWorldUpdateMapId == mapId and i == self.CurWorldUpdateOverlayNum then
		return
	end
	self.CurWorldUpdateMapId = mapId
	self.CurWorldUpdateOverlayNum = i
	self.LastDungeonLevel = 0
	if self.Debug then
		local mapInfo = Nx.Map:GetMapInfo(mapId)
		local mapFileName = (winfo and winfo.Overlay) or (mapInfo and mapInfo.name and mapInfo.name:gsub(" ", "") or "")
		local texPath = "Interface\\WorldMap\\"..mapFileName.."\\"
		local texName = (winfo and winfo.MapBaseName) or mapFileName
		Nx.prt ("%d Map UpdateWorld %d", self.Tick, self:GetCurrentMapId())
		Nx.prt (" File %s", texPath..texName..mapId)
	end
	local tileX = (winfo and winfo.TileX) or 4
	local tileY = (winfo and winfo.TileY) or 3
	local numtiles = tileX * tileY
	local GetMapArtLayerTexturesMapId = ((self.MapWorldInfo[mapId] and self.MapWorldInfo[mapId].RBaseMap) and self.MapWorldInfo[mapId].RBaseMap or mapId)
	if GetMapArtLayerTexturesMapId == nil then
		return
	end
	if GetMapArtLayerTexturesMapId == 12 then GetMapArtLayerTexturesMapId = 1414 end
	if GetMapArtLayerTexturesMapId == 13 then GetMapArtLayerTexturesMapId = 1415 end
	local texturesIDs = self:GetMapArtTextures(GetMapArtLayerTexturesMapId)
	for i = 1, numtiles do
		self.TileFrms[i].texture:SetTexture (texturesIDs[i])
	end
end
function Nx.Map:WinUpdateFade (fade)
	self.ButAutoScaleOn.Frm:SetAlpha (fade * .9 + .1)
	local out = self.Win.BackgndFadeOut
	local span = self.Win.BackgndFadeIn - out
	local tbFade = span > 0 and max (0, min (1, (fade - out) / span)) or 1
	self.ToolBar:SetFade (tbFade)
	if tbFade > 0.05 then
		self.ToolBar.Frm:Show()
	else
		self.ToolBar.Frm:Hide()
	end
end
function Nx.Map:Update (elapsed)
	if IS_BACKGROUND_WORLD_CACHING then
		return
	end
	if WorldMapFrame:IsVisible() then
	end
	local Nx = Nx
	local Map = Nx.Map
	self:MouseEnable (self.Win:IsSizeMax())
		self:UpdateWorld()
	self.MapW = self.Frm:GetWidth() - self.PadX * 2
	self.MapH = self.Frm:GetHeight() - self.TitleH
	self.Level = self.Frm:GetFrameLevel() + 1
	local mapId = Nx.Map:GetCurrentMapAreaID()
	self.Cont, self.Zone = self:IdToContZone (mapId)
	Nx.InSanctuary = GetZonePVPInfo() == "sanctuary"
	local doSetCurZone
	local mapChange
	if self.MapId ~= mapId then
		self.CurMapBG = self:IsBattleGroundMap (mapId)
		if not self:IsBattleGroundMap (self.MapId) then
			self:AddOldMap (mapId)
		end
		self.MapId = mapId
		mapChange = true
	end
	local rid = self.MapId
	Nx.Map.UpdateMapID = rid
	local inBG = self:IsBattleGroundMap (rid)
	if Nx.InBG and Nx.InBG ~= rid then
		local cb = Nx.Combat
		local total = cb.KBs + cb.Deaths + cb.HKs + cb.Honor
		if total > 0 then
			local sname = Nx.Map:GetShortName (Nx.InBG)
			local tm = GetTime() - cb.BGEnterTime
			RequestBattlefieldScoreData();
			for i=1, GetNumBattlefieldScores() do
				local name, killingBlows, honorableKills, deaths, hGain, faction, rank, race, class = GetBattlefieldScore(i);
				if (name == UnitName("player")) then
				end
			end
			local xpGain = UnitXP ("player") - cb.BGEnterXP
			if xpGain > 0 then
			end
		end
		cb.KBs = 0
		cb.Deaths = 0
		cb.HKs = 0
		cb.Honor = 0
		Nx.InBG = nil
	end
	if inBG and Nx.InBG ~= rid then
		Nx.InBG = rid
		local cb = Nx.Combat
		cb.BGEnterTime = GetTime()
		cb.BGEnterHonor = 0
		cb.BGEnterXP = UnitXP ("player")
		doSetCurZone = true
	end
	if Nx.Map.RMapId ~= rid then
		if rid ~= 9000 then
			local prevId = Nx.Map.RMapId
			local prevIsCity = self:GetWorldZone(prevId).City
			local curIsCity = self:GetWorldZone(rid).City
			if not (DropDownList1 and DropDownList1:IsShown()) then
				Nx.Map:SetMapByID(rid)
				Nx.Map.RMapId = rid
				Nx.Map.DungeonLevel = Nx.Map:GetCurrentMapDungeonLevel()
				self:SwitchRealMap (rid)
				if (prevId == 9000 or prevIsCity ~= curIsCity) and self.PlyrFollow and not self.Scrolling then
					self:CenterMap (rid)
				end
			end
		end
	end
	local plZX, plZY = Nx.Map.GetPlayerMapPosition ("player")
	if (Nx.Map:IsInstanceMap(Nx.Map.RMapId) or Nx.Map:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps then
		Nx.Map.MoveWorldMap()
		Nx.Map:GetMap(1).PlyrFrm:Hide()
	else
		Nx.Map.RestoreWorldMap()
		Nx.Map:GetMap(1).PlyrFrm:Show()
	end
	if (Nx.Map.RMapId ~= Nx.Map.UpdateMapID) then
		plZX = 0
		plZY = 0
	end
	self.InstanceId = false
	if self:IsInstanceMap (Nx.Map.UpdateMapID) and not self.InstanceMaps then
		self.InstanceId = Nx.Map.UpdateMapID
		plZX = plZX * 100
		plZY = plZY * 100
		self.PlyrRZX = plZX
		self.PlyrRZY = plZY
		local x, y = self:GetWorldPos (Nx.Map.UpdateMapID, 0, 0)
		if not self.InstMapId then
			plZX = 0
			plZY = 0
		elseif plZX == 0 and plZY == 0 then
			self.InstLevelSet = -1
		end
		self.PlyrX = x + plZX * 1002 / 25600
		self.PlyrY = y + plZY * 668 / 25600
		self.PlyrSpeed = 0
		Nx.Map.MouseOver = false
	elseif plZX > 0 or plZY > 0 then
		plZX = plZX * 100
		plZY = plZY * 100
		PLMapID = self:GetCurrentMapAreaID(true)
		if PLMapID == 1414 then PLMapID = 12 end
		if PLMapID == 1415 then PLMapID = 13 end
		local x, y = self:GetWorldPos (PLMapID, plZX, plZY)
		if elapsed > 0 then
			if x == self.PlyrX and y == self.PlyrY then
				self.PlyrSpeedCalcTime = GetTime()
				self.PlyrSpeed = 0
				self.PlyrSpeedX = x
				self.PlyrSpeedY = y
			else
				local tmDif = GetTime() - self.PlyrSpeedCalcTime
				if tmDif > .5 then
					self.PlyrSpeedCalcTime = GetTime()
					self.PlyrSpeed = ((x - self.PlyrSpeedX) ^ 2 + (y - self.PlyrSpeedY) ^ 2) ^ .5 * 4.575 / tmDif
					self.PlyrSpeedX = x
					self.PlyrSpeedY = y
				end
			end
		end
		self.PlyrX = x
		self.PlyrY = y
		if mapId ~= rid then
			plZX, plZY = self:GetZonePos (rid, x, y)
		end
		self.PlyrRZX = plZX
		self.PlyrRZY = plZY
		if mapChange then
			self.MoveLastX = x
			self.MoveLastY = y
		end
	end
	self.PlyrDir = 0
	if GetPlayerFacing() ~= nil then
		self.PlyrDir = 360 - GetPlayerFacing() / 2 / math.pi * 360
	end
	local plX = self.PlyrX
	local plY = self.PlyrY
	local x = plX - self.MoveLastX
	local y = plY - self.MoveLastY
	local ang = self.PlyrDir - self.PlyrLastDir
	local moveDist = (x * x + y * y) ^ .5
	if moveDist >= .01 * self.BaseScale or abs (ang) > .01 then
		if self.MoveLastX ~= -1 then
			self.MoveDir = math.deg (math.atan2 (x, -y / 1.5))
		end
		self.MoveLastX = plX
		self.MoveLastY = plY
		self.PlyrLastDir = self.PlyrDir
		if not self.Scrolling and not self.MouseIsOver then
			if self.PlyrFollow then
				local scOn = self.AutoScaleOn
				if plZX ~= 0 or plZY ~= 0 then
					if #self.Tracking == 0 or not scOn then
						self:Move (plX, plY, nil, 30)
					end
				end
				if scOn then
					local midX
					local midY
					local dtx
					local dty
					local cX, cY = GetCorpseMapPosition()
					if cX == nil or cY == nil then
						cX = 0
						cY = 0
					end
					if cX ~= 0 or cY ~= 0 then
						midX, midY = self:GetWorldPos (mapId, cX * 100, cY * 100)
						dtx = 1
						dty = 1
					elseif #self.Tracking > 0 then
						local tr = self.Tracking[1]
						midX = tr.TargetMX
						midY = tr.TargetMY
						dtx = abs (tr.TargetX1 - tr.TargetX2)
						dty = abs (tr.TargetY1 - tr.TargetY2)
					elseif Map.TaxiX then
						midX, midY = self.TaxiX, self.TaxiY
						dtx = 1
						dty = 1
					end
					if midX then
						local mX = (midX + self.PlyrX) * .5
						local mY = (midY + self.PlyrY) * .5
						local dx = abs (midX - self.PlyrX)
						local dy = abs (midY - self.PlyrY)
						if dx == 0 then
							dx = 0.1
						end
						if dy == 0 then
							dy = 0.1
						end
						dx = self.MapW / dx
						dy = self.MapH / dy
						local scale = min (dx, dy) * .5
						if dtx == 0 then
							dtx = 0.1
						end
						if dty == 0 then
							dty = 0.1
						end
						dx = self.MapW / dtx
						dy = self.MapH / dty
						scale = min (min (dx, dy), scale)
						local scmax = self.InstanceId and 800 or self.AutoScaleMax
						scale = max (min (scale, scmax), self.AutoScaleMin)
						self:Move (mX, mY, scale, 30)
					end
				end
				if rid ~= mapId then
					doSetCurZone = true
				end
			end
		end
	end
	local scaleDiff = abs (self.ScaleDraw - self.Scale)
	local xDiff = self.MapPosXDraw - self.MapPosX
	local yDiff = self.MapPosYDraw - self.MapPosY
	if self.StepTime ~= 0 and (scaleDiff > 0 or xDiff ~= 0 or yDiff ~= 0) then
		if self.StepTime > 0 then
			self.StepTime = -self.StepTime
			self.ScaleDrawW = 1 / self.ScaleDraw
			self.ScaleW = 1 / self.Scale
		end
		local st = -self.StepTime
		self.MapPosXDraw = Nx.Util_StepValue (self.MapPosXDraw, self.MapPosX, abs (xDiff) / st)
		self.MapPosYDraw = Nx.Util_StepValue (self.MapPosYDraw, self.MapPosY, abs (yDiff) / st)
		self.ScaleDrawW = Nx.Util_StepValue (self.ScaleDrawW, self.ScaleW, abs (self.ScaleDrawW - self.ScaleW) / st)
		self.ScaleDraw = 1 / self.ScaleDrawW
		self.StepTime = self.StepTime + 1
	end
	local _, zx, zy, zw = self:GetWorldZoneInfo (self.Cont, self.Zone)
	if zx then
		self.MapScale = self.Scale / 10.02
	end
	local plSize = 28       --大地图箭头大小
	if IsShiftKeyDown() then
		plSize = 5
	end
	if self.PlyrFrm:IsVisible() then
		self:ClipFrameW (self.PlyrFrm, self.PlyrX, self.PlyrY, plSize, plSize, self.PlyrDir)
	end
	self.InCombat = UnitAffectingCombat ("player")
	local g = 1
	local b = 1
	local al = 1
	if self.InCombat then
		g = 0
		b = 0
		al = abs (GetTime() % 1 - .5) / .5 * .5 + .4
	end
	self.PlyrFrm.texture:SetVertexColor (1, g, b, al)
	self.BackgndAlpha = 1
	self.Frm.texture:SetVertexColor (0, 0, 0, .2)
	self.WorldAlpha = 1
	self:ResetIcons()
	self:MoveContinents()
	self:UpdateZones()
	self:UpdateInstanceMap()
	self:MinimapUpdate()
	self:DrawContinentsPOIs()
	self:UpdatePlyrHistory()
	local oldLev = self.Level
	if IsShiftKeyDown() or inBG then
		oldLev = oldLev - 4
		self.Level = self.Level + 16
	end
	if inBG then
		RequestBattlefieldPositions()
	end
	if not IsAltKeyDown() and self.CurMapBG then
		local numPOIs = GetNumMapLandmarks()
		for i = 1, numPOIs do
			local name, desc, txIndex, pX, pY = GetMapLandmarkInfo (i)
			if pX and name and txIndex and txIndex ~= 0 then
				local tip = desc and desc ~= "" and format ("%s\n%s", name, desc) or name
				pX = pX * 100
				pY = pY * 100
				local f = self:GetIcon (3)
				f.NXType = 2000
				local iconType = Nx.MapPOITypes[txIndex]
				local sideStr = iconType == 1 and " (Ally)" or (iconType == 2 and " (Horde)" or "")
				if desc == L["In Conflict"] then
					local state = self.BGTimers[name]
					if state ~= txIndex then
						self.BGTimers[name] = txIndex
						self.BGTimers[name.."#"] = GetTime()
					end
					local dur = GetTime() - self.BGTimers[name.."#"]
					local doneDur = 241
					local leftDur = max (doneDur - dur, 0)
					local tmStr = leftDur < 60 and format (":%02d", leftDur) or format ("%d:%02d", floor (leftDur / 60), floor (leftDur % 60))
					f.NXData = format ("1~%f~%f~%s%s %s", pX, pY, name, sideStr, tmStr)
					tip = format ("%s\n%s", tip, tmStr)
					local sz = 30 / self.ScaleDraw
					local f2 = self:GetIcon (0)
					self:ClipFrameZTLO (f2, pX, pY, sz, sz, -15, -15)
					f2.texture:SetTexture (0, 0, 0, .35)
					f2.NXType = 2000
					f2.NxTip = tip
					f2.NXData = f.NXData
					f2 = self:GetIconNI (1)
					if leftDur < 10 and self.BGGrowBars then
						local al = abs (GetTime() % .4 - .2) / .2 * .2 + .8
						local f3 = self:GetIconNI (2)
						self:ClipFrameZTLO (f3, pX, pY, sz * (10 - leftDur) * .1, 3 / self.ScaleDraw, -15, -15)
						f3.texture:SetTexture (.5, 1, .5, al)
						f3 = self:GetIconNI (2)
						self:ClipFrameZTLO (f3, pX, pY, sz * (10 - leftDur) * .1, 3 / self.ScaleDraw, -15, 12)
						f3.texture:SetTexture (.5, 1, .5, al)
					end
					local red = iconType == 2 and 1 or .3
					local blue = iconType == 2 and .3 or 1
					f2.texture:SetTexture (red, .3, blue, abs (GetTime() % 2 - 1) * .5 + .5)
					local per = leftDur / doneDur
					local vper = per > .1 and 1 or per * 10
					if self.BGGrowBars then
						per = 1 - per
						vper = 1
					else
						per = max (per, .1)
					end
					self:ClipFrameZTLO (f2, pX, pY, sz * per, sz * vper, -15, -15)
				else
					f.NXData = format ("0~%f~%f~%s%s", pX, pY, name, sideStr)
					self.BGTimers[name] = nil
					local sz = 30 / self.ScaleDraw
					local f2 = self:GetIcon (0)
					self:ClipFrameZTLO (f2, pX, pY, sz, sz, -15, -15)
					if iconType == 1 then
						f2.texture:SetTexture (0, 0, 1, .3)
					elseif iconType == 2 then
						f2.texture:SetTexture (1, 0, 0, .3)
					else
						f2.texture:SetTexture (0, 0, 0, .3)
					end
					f2.NXType = 2000
					f2.NxTip = tip
					f2.NXData = f.NXData
				end
				f.NxTip = tip
				self:ClipFrameZ (f, pX, pY, 16, 16, 0)
				f.texture:SetTexture ("Interface\\Minimap\\POIIcons")
				local txX1, txX2, txY1, txY2 = self:GetPOITexCoords (txIndex)
				f.texture:SetTexCoord (txX1 + .003, txX2 - .003, txY1 + .003, txY2 - .003)
				f.texture:SetVertexColor (1, 1, 1, 1)
			end
		end
	end
	self.Level = oldLev + 4
	local comTrackName, comTrackX, comTrackY
	self.Level = self.Level + 2
	self.Guide:UpdateZonePOIIcons()
	for a,b in pairs(Nx.ModuleUpdateIcon) do
		Nx[b]:UpdateIcons(self)
		self.Level = self.Level + 2
	end
	self:UpdateIcons (self.KillShow)
	local fX, fY, fToken
	local flagNum = GetNumBattlefieldFlagPositions()
	for i = 1, flagNum do
		fX, fY, fToken = GetBattlefieldFlagPosition (i)
		if fX ~= 0 or fY ~= 0 then
			local f = self:GetIconNI()
			f.texture:SetTexture (fToken)
			self:ClipFrameZ (f, (fX or 0) * 100, (fY or 0) * 100, 36, 36, 0)
		end
	end
	self.Level = self.Level + 1
	local palName, palX, palY = self:UpdateGroup (plX, plY)
	if self.PlyrSpeed == 0 then
		self.ArrowScroll = self.ArrowScroll + .01
		if self.ArrowScroll >= 1 then
			self.ArrowScroll = 0
		end
	end
	self.TrackDir = false
	self.Guide:OnMapUpdate()
	if #self.Targets > 0 then
		self.Level = self.Level + 2
	end
	self.TrackETA = false
	local cX, cY = GetCorpseMapPosition()
	if cX == nil or cY == nil then
		cX = 0
		cY = 0
	end
	if (cX > 0 or cY > 0) and not inBG then
		self.TrackName = "Corpse"
		local x, y = self:GetWorldPos (self:GetCurrentMapAreaID(true), cX * 100, cY * 100)
		self:DrawTracking (plX, plY, x, y, false, "D")
		local f = self:GetIcon (1)
		f.NxTip = "Your corpse"
		f.texture:SetTexture ("Interface\\Minimap\\POIIcons")
		self:ClipFrameZ (f, cX * 100, cY * 100, 16, 16, 0)
		f.texture:SetTexCoord (0.56640625, 0.6328125, 0.00390625, 0.0703125)
		self.Level = self.Level + 2
	elseif ontaxi and Map.TaxiX then
		self.TrackName = Map.TaxiName
		self.TrackETA = Map.TaxiETA
		local x, y = self.TaxiX, self.TaxiY
		self:DrawTracking (plX, plY, x, y, false, "F")
		local f = self:GetIcon (1)
		f.NxTip = Map.TaxiName
		f.texture:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Ability_mount_wyvern_01")
		self:ClipFrameByMapType (f, x, y, 16, 16, 0)
		self.Level = self.Level + 2
	end
	if (palX or comTrackX) and (inBG or next (self.TrackPlyrs)) then
		if palX then
			self.TrackName = palName
			self:DrawTracking (plX, plY, palX, palY, false, "B")
		else
			self.TrackName = comTrackName
			self:DrawTracking (plX, plY, comTrackX, comTrackY, false)
		end
		self.Level = self.Level + 2
	end
	self.TextScFrm:SetFrameLevel (self.Level)
	self.ToolBar:SetLevels (self.Level + 2)
	self.Level = self.Level + 3
	self:MinimapUpdateEnd()
	self.PlyrFrm:SetFrameLevel (self.Level + 1)
	self.LocTipFrm:SetFrameLevel (self.Level + 2)
	self:HideExtraIcons()
	if Nx.Tick % self.ScanContinentsMod == 3 then
		self:ScanContinents()
	end
	if doSetCurZone then
		self:SetToCurrentZone()
	end
	self.Frm:SetAlpha(self.BackgndAlpha)
end
function Nx.Map:SetInstanceMap (mapId)
	self.InstMapId = nil
	if not mapId then
		return
	end
	local Map = Nx.Map
	local info = Map.InstanceInfo[mapId]
	if not(info) then
		Nx.Map:GetInstanceMapTextures(mapId)
		info=Map.InstanceInfo[mapId]
	end
	local sizex, sizey = 1002, 668
	if info then
		self:SetCurrentMap (mapId)
		self.InstMapId = mapId
		self.InstMapInfo = info
		local winfo = Map.MapWorldInfo[mapId]
		if winfo.BaseMap then
			winfo = Map.MapWorldInfo[winfo.BaseMap]
		end
		local wx = winfo.X
		local wy = winfo.Y
		self.InstMapWX1 = wx
		self.InstMapWY1 = wy
		self.InstMapWX2 = wx + sizex / 256
		self.InstMapWY2 = wy + sizey / 256 * #info / 3
	end
end
function Nx.Map:GetNumDungeonMapLevels()
	return 0, 0
end
function Nx.Map:GetInstanceMapTextures(mapId)
	local areaId = mapId
	if areaId then
		Nx.Map:SetMapByID(areaId)
		local _mi = self:GetMapInfo(mapId)
		local mapName = (_mi and _mi.name or ''):gsub('%W','')
		Nx.Map.InstanceInfo[mapId] = {}
		local fileName = mapName.."\\"..mapName;
		Nx.Map.InstanceInfo[mapId][4] = 0
		Nx.Map.InstanceInfo[mapId][5] = -100
		Nx.Map.InstanceInfo[mapId][6] = fileName
	end
end
function Nx.Map:SwitchRealMap (id)
	if self:IsInstanceMap (id) then
		self:SetInstanceMap (id)
		self:GotoCurrentZone()
	else
		self:SetInstanceMap()
	end
	local map = Nx.Map:GetMap (1)
	map.Guide:UpdateMapIcons()
end
function Nx.Map:ScanContinents()
	if WorldMapFrame:IsShown() then
		return
	end
	Nx.Map.ScanContinentsMod = 500
	local hideT = { [0] = true, [5] = true, [6] = true, [46] = true, [48] = true }
	for cont = 1, self.ContCnt do
		local poiT = {}
		self.ContPOIs[cont] = poiT
		local mapId = Nx.Map.MapZones[0][cont]
		SetMapZoom (cont)
		local numPOIs = GetNumMapLandmarks()
		for i = 1, numPOIs do
			local name, desc, txIndex, pX, pY = GetMapLandmarkInfo (i)
			if pX and name and not hideT[txIndex] then
				local poi = {}
				tinsert (poiT, poi)
				poi.Name = name
				poi.Desc = desc
				poi.TxIndex = txIndex
				local x, y = self:GetWorldPos (mapId, pX * 100, pY * 100)
				poi.WX = x
				poi.WY = y
			end
		end
	end
	SetMapToCurrentZone()
end
function Nx.Map:GetAreaPOIs(mapId)
	local areaPOIs = {}
	local numPOIs = GetNumMapLandmarks()
	for i = 1, numPOIs do
		local name, desc, txIndex, pX, pY = GetMapLandmarkInfo(i)
		areaPOIs[i] = { name = name, description = desc, textureIndex = txIndex, position = { x = pX, y = pY } }
	end
	return areaPOIs
end
function Nx.Map:DrawContinentsPOIs()
	if self.ScaleDraw > self.POIAtScale then
		return
	end
	for cont = 1, self.ContCnt do
		for k, poi in ipairs (self.ContPOIs[cont]) do
			local txi = poi.TxIndex
			local z = txi == 177 and 13 or 3
			local f = self:GetIcon (z)
			if self:ClipFrameByMapType (f, poi.WX, poi.WY, 16, 16, 0) then
				f.NxTip = poi.Name
				f.texture:SetTexture ("Interface\\Minimap\\POIIcons")
				local txX1, txX2, txY1, txY2 = self:GetPOITexCoords (txi)
				f.texture:SetTexCoord (txX1 + .003, txX2 - .003, txY1 + .003, txY2 - .003)
			end
		end
	end
	self.Level = self.Level + 1
end
function Nx.Map:UpdateGroup (plX, plY)
	local raidCnt = GetNumRaidMembers()
	if raidCnt == 0 and GetNumPartyMembers() == 0 then
		return
	end
	local alt = IsAltKeyDown()
	local redGlow = abs (GetTime() * 400 % 200 - 100) / 200 + .5
	local members = MAX_PARTY_MEMBERS
	local unitName = "party"
	local raid
	if raidCnt > 0 then
		members = MAX_RAID_MEMBERS
		unitName = "raid"
		raid = true
	end
	local pals = {}
	local palName
	local palDist = 99999999
	local palX, palY
	local combatName
	local combatUnit
	local combatHealth
	local combatDist = 99999999
	local combatX, combatY
	local palsInfo = {}
	for i = 1, members do
		local unit = unitName .. i
		local name, unitRealm = UnitName (unit)
		local mapId = self.MapId
		local pX, pY = Nx.Map.GetPlayerMapPosition (unit)
		if pX <= 0 and pY <= 0 then
			local info = palsInfo[name]
			if info and info.EntryMId == mapId then
				mapId = info.MId
				pX = info.X + .00001
				pY = info.Y
			end
		else
			pX = pX * 100
			pY = pY * 100
		end
		if (pX ~= 0 or pY ~= 0) and not UnitIsUnit (unit, "player") then
			local fullName = unitRealm and #unitRealm > 0 and (name .. "-" .. unitRealm) or name
			local wx, wy = self:GetWorldPos (mapId, pX, pY)
			local sz = 16 * self.DotRaidScale
			if UnitInParty (unit) then
				sz = 18 * self.DotPartyScale
			end
			local cls = UnitClass (unit) or ""
			local inCombat
			inCombat = UnitAffectingCombat (unit)
			local h = UnitHealth (unit)
			if UnitIsDeadOrGhost (unit) then
				h = 0
			end
			local m = UnitHealthMax (unit)
			local per = min (Nx.Util_NanToZero(h / m), 1)
			if per > 0 then
				if pals[name] ~= nil or self.TrackPlyrs[name] then
					sz = 20 * self.DotPalScale
					if self.TrackPlyrs[name] then
						sz = 25 * self.DotPalScale
					end
					local dist = (plX - wx) ^ 2 + (plY - wy) ^ 2
					if dist < palDist then
						palName = name
						palDist = dist
						palX, palY = wx, wy
					end
				end
				if inCombat then
					local dist = (plX - wx) ^ 2 + (plY - wy) ^ 2
					if dist < combatDist then
						combatName = name
						combatUnit = unit
						combatHealth = per
						combatDist = dist
						combatX, combatY = wx, wy
					end
				end
			end
			local f1 = self:GetIcon (1)
			if self:ClipFrameByMapType (f1, wx, wy, sz, sz, 0) then
				f1.NXType = 1000
				f1.NXData = unit
				f1.NXData2 = fullName
				local inactive
				for n = 1, MAX_TARGET_DEBUFFS do
					if UnitDebuff (unit, n) == "Inactive" then
						inactive = true
						per = 0
						break
					end
				end
				local txName = "IconPlyrP"
				if pals[name] == false then
					txName = "IconPlyrF"
				elseif pals[name] == true then
					txName = "IconPlyrG"
				end
				if inCombat then
					txName = txName.."C"
				end
				f1.texture:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\"..txName)
				local tStr = ""
				f = self:GetIconNI (2)
				if per > .33 then
					local sc = self.ScaleDraw
					self:ClipFrameTL (f, wx - 9 / sc, wy - 10 / sc, 16 * per / sc, 1 / sc)
					f.texture:SetTexture (1, 1, 1, 1)
				else
					self:ClipFrameByMapType (f, wx, wy, 7, 7, 0)
					if per > 0 then
						f.texture:SetTexture (1, .1, .1, 1 - per * 2)
					else
						if inactive then
							f.texture:SetTexture (1, 0, 1, .7)
						else
							f.texture:SetTexture (0, 0, 0, .5)
						end
					end
				end
				local unitTarget = unit.."target"
				local tName = UnitName (unitTarget)
				local tEnPlayer
				if tName then
					local tLvl = UnitLevel (unitTarget)
					local tCls = UnitClass (unitTarget) or ""
					if tName == tCls then
						tCls = ""
					end
					local th = UnitHealth (unitTarget)
					if UnitIsDeadOrGhost (unitTarget) then
						th = 0
					end
					local tm = max (UnitHealthMax (unitTarget), 1)
					local per = min (Nx.Util_NanToZero(th / tm), 1)
					local f = self:GetIconNI (2)
					local sc = self.ScaleDraw
					if UnitIsFriend ("player", unitTarget) then
						self:ClipFrameTL (f, wx - 9 / sc, wy - 2 / sc, 16 * per / sc, 1 / sc)
						f.texture:SetTexture (0, 1, 0, 1)
						tStr = format ("\n|cff80ff80%s %d %s %.0f", tName, tLvl, tCls, th)
						if not UnitIsPlayer (unitTarget) then
							tStr = tStr .. "%"
						end
					else
						self:ClipFrameTL (f, wx - 9 / sc, wy - 9 / sc, 1 / sc, 15 * per / sc)
						if UnitIsPlayer (unitTarget) then
							tEnPlayer = true
							tStr = format ("\n|cffff4040%s %d %s %.0f%%", tName, tLvl, tCls, th)
							f.texture:SetTexture (redGlow, .1, 0, 1)
						elseif UnitIsEnemy ("player", unitTarget) then
							tStr = format ("\n|cffffff40%s %d %s %.0f%%", tName, tLvl, tCls, th)
							if Nx:UnitIsPlusMob (unitTarget) then
								f.texture:SetTexture (1, .4, 1, 1)
							else
								f.texture:SetTexture (1, 1, 0, 1)
							end
						else
							tStr = format ("\n|cffc0c0ff%s %d %s %.0f%%", tName, tLvl, tCls, th)
							f.texture:SetTexture (.7, .7, 1, 1)
						end
					end
				end
				local lvl = UnitLevel (unit)
				local qStr = ""
				if raid then
					local name, rank, grp = GetRaidRosterInfo (i)
					cls = cls .. " G" .. grp
				end
				f1.NxTip = format ("%s %d %s %d%%\n(%d,%d) %s %s%s", fullName, lvl, cls, per * 100, pX, pY, inactive and "Inactive" or "", tStr, qStr or "")
			end
		end
	end
	self.Level = self.Level + 3
	if palName and true then
		if not combatName or combatDist > palDist then
			self.TrackPlayer = palName
			return palName, palX, palY
		end
	end
	if combatName then
		if not self.InCombat or combatDist > 35 then
			self.TrackPlayer = combatName
			return format ("Combat, %s %d%%", combatName, combatHealth * 100), combatX, combatY
		end
	end
end
function Nx.Map:UpdatePlyrHistory()
	local Map = Nx.Map
	local hist = Map.PlyrHist
	local tm = GetTime()
	local scale = self.BaseScale
	local usezone = nil
	local x = hist.LastX - self.MoveLastX
	local y = hist.LastY - self.MoveLastY
	if (self:IsInstanceMap(Nx.Map.UpdateMapID) or self:IsBattleGroundMap(Nx.Map.UpdateMapID)) and self.InstanceMaps then
		local _x1, _y1 = self:GetZonePos(Nx.Map.UpdateMapID,hist.LastX,hist.LastY)
		local _x2, _y2 = self:GetZonePos(Nx.Map.UpdateMapID,self.MoveLastX,self.MoveLastY)
		x = _x1 - _x2
		y = _y1 - _y2
		scale = 1
	end
	local moveDist = (x * x + y * y) ^ .5
	if moveDist > 2 * scale then
		hist.LastX = self.MoveLastX
		hist.LastY = self.MoveLastY
		hist.Time = tm
		local next = hist.Next
		local o = next * 4 - 3
		hist[o] = GetTime()
		hist[o + 1] = self.PlyrX
		hist[o + 2] = self.PlyrY
		hist[o + 3] = self.PlyrDir
		if next >= hist.Cnt then
			next = 0
		end
		hist.Next = next + 1
	end
	local size = min (max (4 * self.ScaleDraw * self.BaseScale, 3), 25)
	local fadeTime = 90
	for n = 1, hist.Cnt * 4, 4 do
		local secs = hist[n]
		local tmdif = tm - secs
		if tmdif < fadeTime then
			local x = hist[n + 1]
			local y = hist[n + 2]
			local dir = hist[n + 3]
			local f = self:GetIconNI()
			if self:ClipFrameByMapType (f, x, y, size, size, dir) then
				f.texture:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\IconCircleFade")
				local a = (fadeTime - tmdif) / fadeTime * .9
				f.texture:SetVertexColor (1, 0, 0, a)
			end
		end
	end
end
function Nx.Map:UpdateTargets()
	local delay = self.UpdateTargetDelay
	if delay > 0 then
		self.UpdateTargetDelay = delay - 1
		return
	end
	local tar = self.Targets[1]
	local x = tar.TargetMX - self.PlyrX
	local y = tar.TargetMY - self.PlyrY
	local distYd = (x * x + y * y) ^ .5 * 4.575
	if (self:IsInstanceMap(Nx.Map.RMapId) or self:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps then
		local _x1, _y1 = self:GetZonePos(Nx.Map.RMapId,tar.TargetMX,tar.TargetMY)
		local _x2, _y2 = self:GetZonePos(Nx.Map.RMapId,self.PlyrX,self.PlyrY)
		x = _x1 - _x2
		y = _y1 - _y2
		distYd = (x * x + y * y) ^ .5
	end
	if distYd < (tar.Radius or 7) * self.BaseScale then
		if tar.TargetType ~= "Q" then
			self.UpdateTargetDelay = 20
			self.UpdateTrackingDelay = 0
			tremove (self.Targets, 1)
			if #self.Targets > 0 and false then
				tinsert (self.Targets, tar)
			end
			PlaySound("MapPing")
			UIErrorsFrame:AddMessage ("Target " .. tar.TargetName .. " reached", 1, 1, 1, 1)
			self.Guide:ClearAll()
			if tar.RadiusFunc then
				tar.RadiusFunc ("distance", tar.UniqueId, tar.Radius, distYd, distYd)
				tar.RadiusFunc = nil
			end
		end
	end
end
function Nx.Map:UpdateTracking()
	local delay = self.UpdateTrackingDelay - 1
	if delay <= 0 then
		self:CalcTracking()
		delay = 45
	end
	self.UpdateTrackingDelay = delay
	self.Level = self.Level + 2
	local dist1
	local dir1
	local srcX = self.PlyrX
	local srcY = self.PlyrY
	for n = 1, #self.Tracking do
		local tr = self.Tracking[n]
		self:DrawTracking (srcX, srcY, tr.TargetMX, tr.TargetMY, tr.TargetTex, tr.Mode, tr.TargetName)
		if n == 1 then
			self.TrackName = tr.TargetName
			dist1 = self.TrackDistYd
			dir1 = self.TrackDir
		end
		srcX = tr.TargetMX
		srcY = tr.TargetMY
	end
	self.TrackDistYd = dist1
	self.TrackDir = dir1
end
function Nx.Map:CalcTracking()
end
function Nx.Map:DrawTracking (srcX, srcY, dstX, dstY, tex, mode, name)
	function shortendistance(n)
		if n >= 10^6 then
			return string.format("%.2fm", n / 10^6)
		elseif n >= 10^3 then
			return string.format("%.2fk", n / 10^3)
		else
			return tostring(n)
		end
	end
	local x = dstX - srcX
	local y = dstY - srcY
	local dist = (x * x + y * y) ^ .5
	self.TrackDistYd = dist * 4.575
	if tex ~= false then
		local f = self:GetIcon (1)
		local size = 16 * self.IconNavScale
		self:ClipFrameByMapType (f, dstX, dstY, size, size, 0)
		local s = name or self.TrackName
		f.NxTip = format ("%s\n%s " .. L["yds"], s, shortendistance(ceil(dist * 4.575)))
		f.texture:SetTexture (tex or "Interface\\AddOns\\Carbonite\\Gfx\\Map\\IconWayTarget")
	end
	self.TrackDir = false
	local dir = math.deg (math.atan2 (y, x)) + 90
	self.TrackDir = dir
	local sx = self.ScaleDraw
	local sy = self.ScaleDraw / 1.5
	x = x * sx
	y = y * sy
	local cnt = (x * x + y * y) ^ .5 / 15 / self.IconNavScale
	if cnt < 5 then
		cnt = cnt + .5
	end
	cnt = min (floor (cnt), 40)
	if cnt >= 1 then
		local dx = x / cnt
		local dy = y / cnt
		local offset = self.ArrowScroll
		x = dx * offset
		y = dy * offset
		local size = 16 * self.IconNavScale
		local usedIcon = true
		local f
		for n = 1, cnt do
			local wx = srcX + x / sx
			local wy = srcY + y / sy
			if usedIcon then
				usedIcon = false
				f = self:GetIconNI()
			end
			if self:ClipFrameByMapType (f, wx, wy, size, size, dir) then
				f.texture:SetTexture ("Interface\\AddOns\\Carbonite\\Gfx\\Map\\IconArrowGrad")
				if mode == "B" then
					f.texture:SetVertexColor (.7, .7, 1, .5)
				elseif mode == "F" then
					f.texture:SetVertexColor (1, 1, 0, .9)
				elseif mode == "D" then
					f.texture:SetVertexColor (1, 0, 0, 1)
				end
				usedIcon = true
			end
			x = x + dx
			y = y + dy
		end
	end
end
function Nx.Map:MoveContinents()
	if self.WorldShow then
		for contN = 1, Nx.Map.ContCnt do
			local lvl = contN <= 2 and self.Level or self.Level + 1
			if contN == 12 then
				lvl = 6
				self.Level = self.Level + 6
			end
			self:MoveZoneTiles (contN, 0, self.ContFrms[contN], self.WorldAlpha, lvl)
		end
		local f = self.ContFillFrm
		if f then
			if Nx.V30 then
				self:ClipFrameTL (f, 1600, -1600, 1500, 4400, 0)
			else
				self:ClipFrameTL (f, 1600, -1900, 1500, 4650, 0)
			end
			f:SetFrameLevel (self.Level + 1)
			f:SetAlpha (self.WorldAlpha)
		end
		self.Level = self.Level + 2
	else
		local frms, frm
		for contN = 1, Nx.Map.ContCnt do
			frms = self.ContFrms[contN]
			local numtiles = 12
			if self.MapInfo[contN].TileX and self.MapInfo[contN].TileY then
				numtiles = self.MapInfo[contN].TileX * self.MapInfo[contN].TileY
			end
			for i = 1, numtiles do
				frm = frms[i]
				if frm then
					frm:Hide()
				end
			end
		end
		if self.ContFillFrm then
			self.ContFillFrm:Hide()
		end
	end
end
function Nx.Map:CheckWorldHotspots (wx, wy)
	if IsAltKeyDown() then
		return
	end
	if self.InstMapId then
		if wx >= self.InstMapWX1 and wx <= self.InstMapWX2 and wy >= self.InstMapWY1 and wy <= self.InstMapWY2 then
			local lvl = floor ((wy - self.InstMapWY1) / 668 * 256) + 1
			if self.InstMapId ~= self.MapId then
				self:SetCurrentMap (self.InstMapId)
			end
			self.InstLevelSet = -1
			self.WorldHotspotTipStr = self:IdToName(self.InstMapId) .. "\n"
			return
		end
	end
	local quad1 = self.WorldHotspotsCity
	local quad2 = self.WorldHotspots
	if self.NXCitiesUnder then
		quad1, quad2 = quad2, quad1
	end
	if self:CheckWorldHotspotsType (wx, wy, quad1) then
		return
	end
	if self:CheckWorldHotspotsType (wx, wy, quad2) then
		return
	end
	self.WorldHotspotTipStr = false
end
function Nx.Map:CheckDropdownListVisible()
	for i = 1, 10 do
		local _DropdownList = _G["DropDownList" .. i]
		if _DropdownList and _DropdownList:IsVisible() and _DropdownList:GetFrameStrata() == "FULLSCREEN_DIALOG" then
			return true
		end
	end
	return false
end
function Nx.Map:CheckWorldHotspotsType (wx, wy, quad)
	for n, spot in ipairs (quad) do
		if wx >= spot.WX1 and wx <= spot.WX2 and wy >= spot.WY1 and wy <= spot.WY2 then
			local curId = self:GetCurrentMapId()
			if spot.MapId ~= curId then
				if not Nx.Map:CheckDropdownListVisible() then self:SetCurrentMap (spot.MapId) end
			end
			Nx.Map.MouseIsOverMap = spot.MapId
			self.WorldHotspotTipStr = spot.NxTipBase .. "\n"
			return true
		end
	end
end
function Nx.Map:SetLevelWorldHotspots()
end
function Nx.Map:MoveCurZoneTiles (clear)
	local mapId = self.MapId
	local wzone = self:GetWorldZone (mapId)
	if not wzone then
		wzone = {}
	end
	if not clear and self.Zone and self.Zone > 0 and mapId ~= 12 and mapId ~= 13 then
		local alpha = self.BackgndAlpha * (wzone.Alpha or 1)
		self:MoveZoneTiles (self.Cont, self.Zone, self.TileFrms, alpha, self.Level)
		self.Level = self.Level + 1
	else
		local frms, frm
		frms = self.TileFrms
		for i = 1, 150 do
			frm = frms[i]
			if frm then
				frm:Hide()
			end
		end
	end
end
function Nx.Map:HideExtraZoneTiles()
	local frms = self.TileFrms
	frms[4]:Hide()
	frms[8]:Hide()
	frms[9]:Hide()
	frms[12]:Hide()
end
function Nx.Map:MoveZoneTiles (cont, zone, frms, alpha, level)
	local zname, zx, zy, zw, zh = self:GetWorldZoneInfo (cont, zone)
	if not zx then
		return
	end
	local scale = self.ScaleDraw
	local tilex, tiley
	if zone == 0 then
		tilex = self.MapInfo[cont].TileX or 4
		tiley = self.MapInfo[cont].TileY or 3
		if self.MapInfo[cont].ZXOff and self.MapInfo[cont].ZYOff then
			zx = zx + self.MapInfo[cont].ZXOff
			zy = zy + self.MapInfo[cont].ZYOff
		end
		if self.MapInfo[cont].ZWOff and self.MapInfo[cont].ZHOff then
			zw = zw + self.MapInfo[cont].ZWOff
			zh = zh + self.MapInfo[cont].ZHOff
		end
	else
		tilex = self.MapWorldInfo[zone].TileX or 4
		tiley = self.MapWorldInfo[zone].TileY or 3
		if self.MapWorldInfo[zone].ZXOff and self.MapWorldInfo[zone].ZYOff then
			zx = zx + self.MapWorldInfo[zone].ZXOff
			zy = zy + self.MapWorldInfo[zone].ZYOff
		end
		if self.MapWorldInfo[zone].ZWOff and self.MapWorldInfo[zone].ZHOff then
			zw = zw + self.MapWorldInfo[zone].ZWOff
			zh = zh + self.MapWorldInfo[zone].ZHOff
		end
	end
	local clipW = self.MapW
	local clipH = self.MapH
	local x = (zx - self.MapPosXDraw) * scale + clipW / 2
	local y = (zy - self.MapPosYDraw) * scale + clipH / 2
	local bx = 0
	local by = 0
	local bw = zw * (tilex == 15 and 1 or 1024 / 1002) / tilex * scale
	local bh = zh * (tiley == 10 and 1 or 768 / 668) / tiley * scale
	local w, h
	local texX1, texX2
	local texY1, texY2
	local isZone4x3 = (zone > 0 and tilex == 4 and tiley == 3)
	local numtiles = tilex * tiley
	for i = 1, numtiles do
		local frm = frms[i]
		if frm then
			local uvMaxX = (isZone4x3 and bx == 3) and (234 / 256) or 1
			local uvMaxY = (isZone4x3 and by == 2) and (156 / 256) or 1
			local tileW = bw * uvMaxX
			local tileH = bh * uvMaxY
			texX1 = 0
			texX2 = uvMaxX
			texY1 = 0
			texY2 = uvMaxY
			local vx0 = bx * bw + x
			local vx1 = vx0
			local vx2 = vx0 + tileW
			if vx1 < 0 then
				vx1 = 0
				texX1 = (vx1 - vx0) / bw
			end
			if vx2 > clipW then
				vx2 = clipW
				texX2 = (vx2 - vx0) / bw
			end
			local vy0 = by * bh + y
			local vy1 = vy0
			local vy2 = vy0 + tileH
			if vy1 < 0 then
				vy1 = 0
				texY1 = (vy1 - vy0) / bh
			end
			if vy2 > clipH then
				vy2 = clipH
				texY2 = (vy2 - vy0) / bh
			end
			w = vx2 - vx1
			h = vy2 - vy1
			if w <= 0 or h <= 0 then
				frm:Hide()
			else
				frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
				frm:SetWidth (w)
				frm:SetHeight (h)
				frm:SetFrameLevel (level)
				frm.texture:SetTexCoord (texX1, texX2, texY1, texY2)
				frm:Show()
			end
		end
		bx = bx + 1
		if bx >= tilex then
			bx = 0
			by = by + 1
		end
	end
end
function Nx.Map:AddOldMap (newMapId)
	if self.MapId == 0 then
		return
	end
	local off = 1
	local dup
	for n = 1, #self.MapsDrawnOrder do
		if self.MapsDrawnOrder[off] == newMapId then
			tremove (self.MapsDrawnOrder, off)
			dup = true
		else
			off = off + 1
		end
	end
	local drawCnt = 3
	if not dup then
		local extra = #self.MapsDrawnOrder - drawCnt + 2
		for n = 1, extra do
			tremove (self.MapsDrawnOrder, 1)
		end
	end
	if drawCnt > 1 then
		self.MapsDrawnFade[self.MapId] = -1
		tinsert (self.MapsDrawnOrder, self.MapId)
	end
end
function Nx.Map:UpdateZones()
	local mapId = self.MapId
	local winfo = self.MapWorldInfo[mapId]
	if not winfo then
		winfo = {}
	end
	local s = self.DetailScale
	local freeOrScale = self.ScaleDraw <= s
	if freeOrScale or
		winfo.City or winfo.NoTilemap or
		(winfo.StartZone and Nx.Map.UpdateMapID == mapId) or
		self:IsBattleGroundMap (Nx.Map.UpdateMapID) or
		false then
		for n, id in ipairs (self.MapsDrawnOrder) do
			self:UpdateOverlay (id, .8)
		end
		if winfo.City then
			self:UpdateMiniFrames()
			self:MoveCurZoneTiles()
		else
			self:MoveCurZoneTiles()
			self:UpdateOverlay (mapId, 1)
			self:UpdateMiniFrames()
		end
	else
		self:MoveCurZoneTiles (true)
		self:UpdateMiniFrames()
	end
end
function Nx.Map:GetExploredOverlayNum()
	return GetNumMapOverlays()
end
function Nx.Map:UpdateOverlay (mapId, bright)
	if(mapId == 0) then mapId = Nx.Map:GetCurrentMapAreaID(); end
	if (mapId == nil or mapId == -1) then
		return
	end
	local wzone = self:GetWorldZone (mapId)
	if wzone and wzone.City then
		return
	end
	local txFolder = wzone and wzone.Overlay or ""
	local overlays = Nx.Map.ZoneOverlays[txFolder]
	if self:IsBattleGroundMap(Nx.Map.UpdateMapID) then
		return
	end
	if not overlays then
		return
	end
	local bW, bH
	local txIndex
	local txPixelW, txFileW, txPixelH, txFileH
	local path = "Interface\\WorldMap\\" .. txFolder .. "\\"
	local alpha = self.BackgndAlpha
	local zscale = self:GetWorldZoneScale (mapId) / 10
	local TILE_SIZE_WIDTH = 256
	local TILE_SIZE_HEIGHT = 256
	for txName, whxyStr in pairs (overlays) do
		local lev = 0
		local brt = bright
		oName = txName
		txName = path .. txName
		local arTx
		if string.find(oName, ",") then
			arTx = {Nx.Split (",", oName)}
		end
		if tonumber(oName) then
		    arTx = {oName}
		end
		local oX, oY, txW, txH, mode = Nx.Split (",", whxyStr)
		if (oName == "dynamic") then
			return
		end
		txW = tonumber (txW)
		txH = tonumber (txH)
		oX = tonumber (oX)
		oY = tonumber (oY)
		bW = ceil (txW / TILE_SIZE_WIDTH)
		bH = ceil (txH / TILE_SIZE_HEIGHT)
		txIndex = 1
		for bY = 0, bH - 1 do
			if bY < bH - 1 then
				txPixelH = TILE_SIZE_HEIGHT
				txFileH = TILE_SIZE_HEIGHT
			else
				txPixelH = mod (txH, TILE_SIZE_HEIGHT)
				if txPixelH == 0 then
					txPixelH = TILE_SIZE_HEIGHT
				end
				txFileH = 16
				while txFileH < txPixelH do
					txFileH = txFileH * 2
				end
			end
			for bX = 0, bW - 1 do
				if bX < bW - 1 then
					txPixelW = TILE_SIZE_WIDTH
					txFileW = TILE_SIZE_WIDTH
				else
					txPixelW = mod (txW, TILE_SIZE_WIDTH)
					if txPixelW == 0 then
						txPixelW = TILE_SIZE_WIDTH
					end
					txFileW = 16
					while txFileW < txPixelW do
						txFileW = txFileW * 2
					end
				end
				local f = self:GetIconNI (lev)
				local wx, wy = self:GetWorldPos (mapId, (oX + bX * TILE_SIZE_WIDTH) / 1002 * 100, (oY + bY * TILE_SIZE_HEIGHT) / 668 * 100)
				if self:ClipFrameTL (f, wx, wy, txFileW * zscale, txFileH * zscale) then
					if arTx then
						f.texture:SetTexture (arTx[txIndex])
					else
						f.texture:SetTexture (mode and txName or txName .. txIndex)
					end
					f.texture:SetVertexColor (brt, brt, brt, alpha)
				end
				txIndex = txIndex + 1
			end
		end
	end
	self.Level = self.Level + 2
end
function Nx.Map:UpdateMiniFrames()
	local Map = Nx.Map
	local mapId = self.MapId
	local winfo = self.MapWorldInfo[mapId]
	local alphaRange = self.DetailScale * .35
	local s = self.DetailScale - alphaRange
	if self.ScaleDraw <= s or self.DetailAlpha <= 0 or self:IsBattleGroundMap (Nx.Map.UpdateMapID) then
		self:HideMiniFrames()
		return
	end
	local alphaPer = min ((self.ScaleDraw - s) / alphaRange, 1)
	local miniT, basex, basey = self:GetMiniInfo (mapId)
	if not miniT then
		self:HideMiniFrames()
		return
	end
	local level = self.Level
	self.Level = self.Level + 1
	local f
	local frmNum = 1
	local scale = 256 * 0.416767770014
	local size = scale
	local miniX = floor ((self.MapPosXDraw - basex) / scale - self.MiniBlks / 2 + .5)
	local miniY = floor ((self.MapPosYDraw - basey) / scale - self.MiniBlks / 2 + .5)
	basex = basex + miniX * scale
	basey = basey + miniY * scale
	local wx
	local wy = basey
	local al = self.BackgndAlpha * self.DetailAlpha * alphaPer
	for y = miniY, miniY + self.MiniBlks - 1 do
		wx = basex
		for x = miniX, miniX + self.MiniBlks - 1 do
			f = self.MiniFrms[frmNum]
			local txname = miniT[1][tonumber(format("%02d%02d", (x + miniT[3]), (y + miniT[4])))]
			if txname and txname ~= "" then
				if self:ClipFrameTL (f, wx, wy, size, size) then
					f:SetFrameLevel (level)
					f.texture:SetVertexColor (1, 1, 1, al)
					f.texture:SetTexture (txname)
				end
			else
				f:Hide()
			end
			wx = wx + scale
			frmNum = frmNum + 1
		end
		wy = wy + scale
	end
end
function Nx.Map:HideMiniFrames()
	for n = 1, self.MiniBlks ^ 2 do
		self.MiniFrms[n]:Hide()
	end
end
function Nx.Map:ClipFrameZ (frm, x, y, w, h, dir)
	x, y = self:GetWorldPos (self.MapId, x, y)
	return self:ClipFrameByMapType (frm, x, y, w, h, dir)
end
function Nx.Map:ClipFrameZTL (frm, x, y, w, h)
	x, y = self:GetWorldPos (self.MapId, x, y)
	return self:ClipFrameTL (frm, x, y, w, h)
end
function Nx.Map:ClipFrameZTLO (frm, x, y, w, h, xo, yo)
	x, y = self:GetWorldPos (self.MapId, x, y)
	return self:ClipFrameTL (frm, x + xo / self.ScaleDraw, y + yo / self.ScaleDraw, w, h)
end
function Nx.Map:ClipFrameByMapType (frm, bx, by, w, h, dir)
	if (self:IsInstanceMap(Nx.Map.RMapId) or self:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps then
		return self:ClipFrameMF (frm, bx, by, w, h, dir)
	else
		return self:ClipFrameW (frm, bx, by, w, h, dir)
	end
end
function Nx.Map:ClipFrameW (frm, bx, by, w, h, dir)
	local scale = self.ScaleDraw
	local bw = w
	local clipW = self.MapW
	local x = (bx - self.MapPosXDraw) * scale + clipW * .5
	local texX1 = 0
	local texX2 = 1
	local vx0 = x - bw * .5
	local vx1 = vx0
	local vx2 = vx0 + bw
	if vx1 < 0 then
		vx1 = 0
		texX1 = (vx1 - vx0) / bw
	end
	if vx2 > clipW then
		vx2 = clipW
		texX2 = (vx2 - vx0) / bw
	end
	w = vx2 - vx1
	if w < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	local bh = h
	local clipH = self.MapH
	local y = (by - self.MapPosYDraw) * scale + clipH * .5
	local texY1 = 0
	local texY2 = 1
	local vy0 = y - bh * .5
	local vy1 = vy0
	local vy2 = vy0 + bh
	if vy1 < 0 then
		vy1 = 0
		texY1 = (vy1 - vy0) / bh
	end
	if vy2 > clipH then
		vy2 = clipH
		texY2 = (vy2 - vy0) / bh
	end
	h = vy2 - vy1
	if h < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
	frm:SetWidth (w)
	frm:SetHeight (h)
	if dir then
		local rad = math.rad (dir)
		local c = math.cos (rad) * .5
		local s = math.sin (rad) * .5
		frm.texture:SetTexCoord (
			.5 - c - s, .5 + s - c,
			.5 - c + s, .5 + s + c,
			.5 + c - s, .5 - s - c,
			.5 + c + s, .5 - s + c
		)
	else
		frm.texture:SetTexCoord (texX1, texX2, texY1, texY2)
	end
	frm:Show()
	return true
end
function Nx.Map:ClipFrameWChop (frm, bx, by, w, h)
	local bw = w
	local bh = h
	local clipW = self.MapW
	local clipH = self.MapH
	local scale = self.ScaleDraw
	local x = (bx - self.MapPosXDraw) * scale + clipW / 2
	local y = (by - self.MapPosYDraw) * scale + clipH / 2
	local texX1 = 0
	local texX2 = 1
	local vx0 = x - bw * .5
	local vx1 = vx0
	local vx2 = vx0 + bw
	if vx1 < 0 then
		vx1 = 0
		texX1 = (vx1 - vx0) / bw
	end
	if vx2 > clipW then
		vx2 = clipW
		texX2 = (vx2 - vx0) / bw
	end
	w = vx2 - vx1
	if w < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	local texY1 = 0
	local texY2 = 1
	local vy0 = y - bh * .5
	local vy1 = vy0
	local vy2 = vy0 + bh
	if vy1 < 0 then
		vy1 = 0
		texY1 = (vy1 - vy0) / bh
	end
	if vy2 > clipH then
		vy2 = clipH
		texY2 = (vy2 - vy0) / bh
	end
	h = vy2 - vy1
	if h < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
	frm:SetWidth (w)
	frm:SetHeight (h)
	frm.texture:SetTexCoord (texX1 * .9 + .05, texX2 * .9 + .05, texY1 * .9 + .05, texY2 * .9 + .05)
	frm:Show()
	return true
end
function Nx.Map:ClipMMW (frm, bx, by, w, h)
	local scale = self.ScaleDraw
	local bw = w * scale
	local bh = h * scale
	local clipW = self.MapW
	local clipH = self.MapH
	local x = (bx - self.MapPosXDraw) * scale + clipW * .5
	local y = (by - self.MapPosYDraw) * scale + clipH * .5
	local vx0 = x - bw * .5
	local vx1 = vx0
	local vx2 = vx0 + bw
	if vx1 < 0 or vx2 > clipW then
		return false
	end
	w = vx2 - vx1
	if w <= 0 then
		return false
	end
	local vy0 = y - bh * .5
	local vy1 = vy0
	local vy2 = vy0 + bh
	if vy1 < 0 or vy2 > clipH then
		return false
	end
	h = vy2 - vy1
	if h <= 0 then
		return false
	end
	local sc = w / 140
	self.MMFScale = sc
	local isc = 1
	self:MinimapSetScale (sc, isc)
	frm:SetFrameLevel (self.Frm:GetFrameLevel() + 2)
	frm:SetPoint ("TOPLEFT", self.Frm, "TOPLEFT", vx1 / isc, (-vy1 - self.TitleH) / isc)
	frm:Show()
	return true
end
function Nx.Map:ClipFrameTL (frm, bx, by, w, h)
	local scale = self.ScaleDraw
	local bw = w * scale
	local clipW = self.MapW
	local x = (bx - self.MapPosXDraw) * scale + clipW * .5
	local texX1 = 0
	local texX2 = 1
	local vx1 = x
	local vx2 = x + bw
	if vx1 < 0 then
		vx1 = 0
		texX1 = (vx1 - x) / bw
	end
	if vx2 > clipW then
		vx2 = clipW
		texX2 = (vx2 - x) / bw
	end
	w = vx2 - vx1
	if w < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	local bh = h * scale
	local clipH = self.MapH
	local y = (by - self.MapPosYDraw) * scale + clipH * .5
	local texY1 = 0
	local texY2 = 1
	local vy1 = y
	local vy2 = y + bh
	if vy1 < 0 then
		vy1 = 0
		texY1 = (vy1 - y) / bh
	end
	if vy2 > clipH then
		vy2 = clipH
		texY2 = (vy2 - y) / bh
	end
	h = vy2 - vy1
	if h < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
	if w <= 1.2 then
		w = self.Size1
		if w <= 0 then
			frm:SetWidth (.001)
			return
		end
	end
	if h <= 1.2 then
		h = self.Size1
		if h <= 0 then
			frm:SetWidth (.001)
			return
		end
	end
	frm:SetWidth (w)
	frm:SetHeight (h)
	frm.texture:SetTexCoord (Nx.Util_NanToZero(texX1), Nx.Util_NanToZero(texX2), Nx.Util_NanToZero(texY1), Nx.Util_NanToZero(texY2))
	frm:Show()
	return true
end
function Nx.Map:ClipFrameMF (frm, bx, by, w, h, dir)
	local x, y = Nx.Map:GetZonePos(self.MapId, bx, by)
	local bw = w
	local clipW = self.MapW
	local texX1 = 0
	local texX2 = 1
	local vx0 = x - bw * .5
	local vx1 = vx0
	local vx2 = vx0 + bw
	if vx1 < 0 then
		vx1 = 0
		texX1 = (vx1 - vx0) / bw
	end
	if vx2 > clipW then
		vx2 = clipW
		texX2 = (vx2 - vx0) / bw
	end
	w = vx2 - vx1
	local bh = h
	local clipH = self.MapH
	local texY1 = 0
	local texY2 = 1
	local vy0 = y - bh * .5
	local vy1 = vy0
	local vy2 = vy0 + bh
	if vy1 < 0 then
		vy1 = 0
		texY1 = (vy1 - vy0) / bh
	end
	if vy2 > clipH then
		vy2 = clipH
		texY2 = (vy2 - vy0) / bh
	end
	h = vy2 - vy1
	frm:SetPoint("TOPLEFT", x / 100 * self.MapW - 8, -y  / 100 * self.MapH + 8)
	frm:SetWidth (16)
	frm:SetHeight (16)
	frm.texture:SetTexCoord (0, 1, 0, 1)
	if texX1 <= 1 and texX1 >= 0 and texX2 <= 1 and texX2 >= 0 and texY1 <= 1 and texY1 >= 0 and texY2 <= 1 and texY2 >= 0 then
		frm.texture:SetTexCoord (texX1, texX2, texY1, texY2)
	end
	frm:SetFrameLevel(50)
	frm:Show()
	return true, x, y
end
function Nx.Map:ClipFrameINST (frm, bx, by, w, h, ret)
	local scale = self.ScaleDraw
	local bw = w * scale
	local clipW = self.MapW
	local x = (bx - self.MapPosXDraw) * scale + clipW * .5
	local texX1 = 0
	local texX2 = 1
	local sx1 = 0
	local sx2 = 0
	local vx1 = x
	local vx2 = x + bw
	if vx1 < 0 then
		vx1 = 0
		texX1 = (vx1 - x) / bw
		sx1 = vx1 - x
	end
	if vx2 > clipW then
		vx2 = clipW
		texX2 = (vx2 - x) / bw
		sx2 = vx2 - (x + bw)
	end
	w = vx2 - vx1
	if w < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
	end
	local bh = h * scale
	local clipH = self.MapH
	local y = (by - self.MapPosYDraw) * scale + clipH * .5
	local texY1 = 0
	local texY2 = 1
	local sy1 = 0
	local sy2 = 0
	local vy1 = y
	local vy2 = y + bh
	if vy1 < 0 then
		vy1 = 0
		texY1 = (vy1 - y) / bh
		sy1 = vy1 - y
	end
	if vy2 > clipH then
		vy2 = clipH
		texY2 = (vy2 - y) / bh
		sy2 = vy2 - (y + bh)
	end
	h = vy2 - vy1
	if h < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
	end
	frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
	if w <= 1.2 then
		if w <= 0 then
			frm:SetWidth (.001)
			return 0, 0, 0, 0
		end
	end
	if h <= 1.2 then
		if h <= 0 then
			frm:SetWidth (.001)
			return 0, 0, 0, 0
		end
	end
	frm:SetWidth (w)
	frm:SetHeight (h)
	frm:Show()
	return sx1, sy1, sx2, sy2
end
function Nx.Map:ClipFrameTLSolid (frm, bx, by, w, h)
	local scale = self.ScaleDraw
	local clipW = self.MapW
	local vx1 = (bx - self.MapPosXDraw) * scale + clipW * .5
	local vx2 = vx1 + w * scale
	if vx1 < 0 then
		vx1 = 0
	end
	if vx2 > clipW then
		vx2 = clipW
	end
	w = vx2 - vx1
	if w < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	local clipH = self.MapH
	local vy1 = (by - self.MapPosYDraw) * scale + clipH * .5
	local vy2 = vy1 + h * scale
	if vy1 < 0 then
		vy1 = 0
	end
	if vy2 > clipH then
		vy2 = clipH
	end
	h = vy2 - vy1
	if h < .3 then
		if self.ScrollingFrm ~= frm then
			frm:Hide()
		else
			frm:SetWidth (.001)
		end
		return false
	end
	frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
	frm:SetWidth (w)
	frm:SetHeight (h)
	frm:Show()
	return true
end
function Nx.Map:ClipZoneFrm (cont, zone, frm, alpha)
	local zname, zx, zy, zw, zh
	zname, zx, zy, zw, zh = self:GetWorldZoneInfo (cont, zone)
	if not zx then
		return
	end
	local scale = self.ScaleDraw
	local clipW = self.MapW
	local clipH = self.MapH
	local x = (zx - self.MapPosXDraw) * scale + clipW / 2
	local y = (zy - self.MapPosYDraw) * scale + clipH / 2
	local bx = 0
	local by = 0
	local bw = zw * scale
	local bh = zh * scale
	local w, h
	local level = self.Level
	if frm then
		local vx0 = bx * bw + x
		local vx1 = vx0
		local vx2 = vx0 + bw
		local vy0 = by * bh + y
		local vy1 = vy0
		local vy2 = vy0 + bh
		w = vx2 - vx1
		h = vy2 - vy1
		if w <= 0 or h <= 0 then
			frm:Hide()
		else
			local sc = w / 1002
			vx1 = vx1 / sc
			vy1 = vy1 / sc
			frm:SetPoint ("TOPLEFT", vx1, -vy1 - self.TitleH)
			frm:SetScale (sc)
			if level then frm:SetFrameLevel (level) end
			frm:Show()
		end
	end
end
function Nx.Map:InitIconType (iconType, drawMode, texture, w, h)
	local d = self.Data
	local t = Nx.Util_Wipe(d[iconType] or {})
	d[iconType] = t
	t.Num = 0
	t.Enabled = true
	t.DrawMode = drawMode or "ZP"
	t.Tex = texture
	t.W = w
	t.H = h
	t.Scale = 1
end
function Nx.Map:ClearIconType (iconType)
	local d = self.Data
	d[iconType] = nil
end
function Nx.Map:SetIconTypeAlpha (iconType, alpha, alphaNear)
	local d = self.Data
	assert (d[iconType])
	d[iconType].Alpha = alpha
	d[iconType].AlphaNear = alphaNear
end
function Nx.Map:SetIconTypeAtScale (iconType, scale)
	local d = self.Data
	assert (d[iconType])
	d[iconType].AtScale = scale
end
function Nx.Map:SetIconTypeLevel (iconType, level)
	local d = self.Data
	assert (d[iconType])
	d[iconType].Lvl = level
end
function Nx.Map:SetIconTypeChop (iconType, on)
	local d = self.Data
	assert (d[iconType])
	d[iconType].ClipFunc = on and self.ClipFrameWChop or self.ClipFrameW
end
function Nx.Map:AddIconPt (iconType, x, y, level, color, texture, tx1, ty1, tx2, ty2)
	local d = self.Data
	assert (d[iconType])
	local tdata = d[iconType]
	tdata.Num = tdata.Num + 1
	local icon = {}
	tdata[tdata.Num] = icon
	icon.X = x
	icon.Y = y
	icon.iconType = iconType
	icon.Level = level
	icon.Color = color
	icon.Tex = texture
	if tx1 and ty1 and tx2 and ty2 then
		icon.TX1 = tx1
		icon.TY1 = ty1
		icon.TX2 = tx2
		icon.TY2 = ty2
	end
	assert (tdata.Tex or texture or color)
	return icon
end
function Nx.Map:GetIconCnt (iconType)
	return #self.Data[iconType]
end
function Nx.Map:GetIconPt (iconType, index)
	local icon = self.Data[iconType][index]
	if (icon.Level == Nx.Map.DungeonLevel) then
		return icon.X, icon.Y
	end
end
function Nx.Map:AddIconRect (iconType, mapId, x, y, x2, y2, color)
	local d = self.Data
	assert (d[iconType])
	local tdata = d[iconType]
	tdata.Num = tdata.Num + 1
	local icon = {}
	tdata[tdata.Num] = icon
	icon.MapId = mapId
	icon.X = x
	icon.Y = y
	icon.X2 = x2
	icon.Y2 = y2
	icon.Color = color
	return icon
end
function Nx.Map:SetIconTip (icon, tip)
	icon.Tip = tip
end
function Nx.Map:SetIconUserData (icon, data)
	icon.UData = data
end
function Nx.Map:SetIconFavData (icon, data1, data2)
	icon.FavData1 = data1
	icon.FavData2 = data2
end
function Nx.Map:GetIconFavData (icon)
	return icon.FavData1, icon.FavData2
end
function Nx.Map:UpdateIcons (drawNonGuide)
	local c2rgb = Nx.Util_c2rgb
	local c2rgba = Nx.Util_c2rgba
	local d = self.Data
	local wpScale = 1
	local wpMin = 1
	if wpMin >= 0 then
		wpScale = self.ScaleDraw * .08
	end
	if Nx.Map:GetMap(1).MMFull then
		return
	end
	for type, v in pairs (d) do
		v.Enabled = drawNonGuide or string.byte (type) == 33
		if v.AtScale then
			if self.ScaleDraw < v.AtScale then
				v.Enabled = false
			end
		end
		if (self:IsInstanceMap(Nx.Map.UpdateMapID) or self:IsBattleGroundMap(Nx.Map.UpdateMapID)) and self.InstanceMaps then
			v.Enabled = true
			v.Lvl = 20
		end
	end
	for k, v in pairs (d) do
		if v.Enabled then
			if v.DrawMode == "ZP" then
				local scale = self.IconScale
				local w = v.W * scale
				local h = v.H * scale
				for n = 1, v.Num do
					if (not v[n].Level and Nx.Map.DungeonLevel == 0) or (v[n].Level and v[n].Level == Nx.Map.DungeonLevel) then
						local icon = v[n]
						local f = self:GetIconStatic (v.Lvl)
						if self:ClipFrameZ (f, icon.X, icon.Y, w, h, 0) then
							f.NxTip = icon.Tip
							if icon.Tex then
								f.texture:SetTexture (icon.Tex)
								if icon.Color then
									f.texture:SetVertexColor (c2rgb (icon.Color))
								end
							elseif v.Tex then
								f.texture:SetTexture (v.Tex)
							else
								f.texture:SetTexture (c2rgb (icon.Color))
							end
							if icon.TX1 then
								f.texture:SetTexCoord(icon.TX1, icon.TY1, icon.TX2, icon.TY2)
							end
						end
					end
				end
			elseif v.DrawMode == "WP" then
				local scale = self.IconScale * v.Scale * wpScale
				local w = max (v.W * scale, wpMin)
				local h = max (v.H * scale, wpMin)
				local curMapId = Nx.Map:GetCurrentMapAreaID()
				if self.Win:IsSizeMax() then
					local myzone = curMapId
					if (myzone == 87) or (myzone == 125) then
						w = w / 2
						h = h / 2
					end
				end
				if (self:IsInstanceMap(Nx.Map.UpdateMapID) or self:IsBattleGroundMap(Nx.Map.UpdateMapID)) then
					w = 16
					h = 16
				end
				if v.AlphaNear then
					local aNear = v.AlphaNear * (abs (GetTime() % .7 - .35) / .7 + .5)
					for n = 1, v.Num do
						if (not v[n].Level and Nx.Map.DungeonLevel == 0) or (v[n].Level and v[n].Level == Nx.Map.DungeonLevel) then
							local icon = v[n]
							local f = self:GetIconStatic (v.Lvl)
							if self:ClipFrameByMapType (f, icon.X, icon.Y, w, h, 0) then
								f.NxTip = icon.Tip
								f.NXType = 3000
								f.NXData = icon
								if icon.Tex then
									local pos = string.find(icon.Tex, "atlas:")
									if pos then
										local whichatlas = string.sub (icon.Tex,7)
										f.texture:SetTexture(icon.Tex)
									else
										f.texture:SetTexture (icon.Tex)
									end
									if icon.Color then
										f.texture:SetVertexColor (c2rgb (icon.Color))
									end
								elseif v.Tex then
									f.texture:SetTexture (v.Tex)
								else
									f.texture:SetTexture (c2rgb (icon.Color))
								end
								local a = v.Alpha
								local dist = (icon.X - self.PlyrX) ^ 2 + (icon.Y - self.PlyrY) ^ 2
								if dist < 306 then
									a = aNear
								end
								f.texture:SetVertexColor (1, 1, 1, a)
							end
						end
					end
				else
					for n = 1, v.Num do
						local offY = nil
						local Level = v[n].Level
						local _h = 3 * (668 / 768)
						local _dungeonLevel = Nx.Map:GetCurrentMapDungeonLevel() > 0 and Nx.Map:GetCurrentMapDungeonLevel() -1 or 0
						if Nx.Map:IsInstanceMap(Nx.Map.RMapId) and not self.InstanceMaps then
							offY = _h * _dungeonLevel
						end
						if (not Level and Nx.Map.DungeonLevel == 0) or (Level and Level == Nx.Map.DungeonLevel) then
							local icon = v[n]
							local f = self:GetIconStatic(v.Lvl)
							f:ClearAllPoints()
							local actuallyIcon = false
							if type(icon.Tex) == "table" then
								actuallyIcon = true
								f = icon.Tex
							end
							if self:ClipFrameByMapType (f, icon.X, icon.Y + (offY or 0), w, h, 0) then
								f.NxTip = icon.Tip
								f.NXType = 3000
								f.NXData = icon
								if actuallyIcon then
									f:SetFrameLevel(self.Level + (v.Lvl or 0))
								elseif icon.Tex then
									local pos = string.find(icon.Tex, "atlas:")
									if pos then
										local whichatlas = string.sub (icon.Tex,7)
										f.texture:SetTexture(icon.Tex)
									else
										f.texture:SetTexture (icon.Tex)
									end
									if icon.Color then
										f.texture:SetVertexColor (c2rgb (icon.Color))
									end
								elseif v.Tex then
									f.texture:SetTexture (v.Tex)
								else
									f.texture:SetTexture (c2rgb (icon.Color))
								end
								if v.Alpha and not actuallyIcon then
									f.texture:SetVertexColor (1, 1, 1, v.Alpha)
								end
								if icon.TX1 then
									f.texture:SetTexCoord(icon.TX1, icon.TY1, icon.TX2, icon.TY2)
								end
							end
						end
					end
				end
			elseif v.DrawMode == "ZR" then
				local x, y, x2, y2
				for n = 1, v.Num do
					if (not v[n].Level and Nx.Map.DungeonLevel == 0) or (v[n].Level and v[n].Level == Nx.Map.DungeonLevel) then
						local icon = v[n]
						local f = self:GetIconStatic (v.Lvl)
						f.NxTip = icon.Tip
						x, y = self:GetWorldPos (icon.MapId, icon.X, icon.Y)
						x2, y2 = self:GetWorldPos (icon.MapId, icon.X2, icon.Y2)
						if self:ClipFrameTL (f, x, y, x2-x, y2-y) then
							if v.Texture then
								f.texture:SetTexture (v.Tex)
							else
								f.texture:SetTexture (c2rgba (icon.Color))
							end
						end
					end
				end
			end
		end
	end
end
function Nx.Map:ResetIcons()
	local frms = self.IconFrms
	frms.Used = frms.Next - 1
	frms.Next = 1
	local frms = self.IconNIFrms
	frms.Used = frms.Next - 1
	frms.Next = 1
	local frms = self.IconStaticFrms
	frms.Used = frms.Next - 1
	frms.Next = 1
	local data = self.TextFStrs
	data.Used = data.Next - 1
	data.Next = 1
end
function Nx.Map:HideExtraIcons()
	local frms = self.IconFrms
	for n = frms.Next, frms.Used do
		frms[n]:Hide()
	end
	local frms = self.IconNIFrms
	for n = frms.Next, frms.Used do
		frms[n]:Hide()
	end
	local frms = self.IconStaticFrms
	for n = frms.Next, frms.Used do
		frms[n]:Hide()
	end
	local data = self.TextFStrs
	for n = data.Next, data.Used do
		data[n]:Hide()
	end
end
function Nx.Map:GetIcon (levelAdd)
	local frms = self.IconFrms
	local pos = frms.Next
	if pos > 1500 then
		pos = 1500
	end
	local f = frms[pos]
	if not f then
		f = CreateFrame ("Frame", "NxIcon"..pos, self.Frm)
		frms[pos] = f
		f.NxMap = self
		f:SetScript("OnMouseDown", self.IconOnMouseDown)
		f:SetScript("OnMouseUp", self.IconOnMouseUp)
		f:SetScript("OnEnter", self.IconOnEnter)
		f:SetScript("OnLeave", self.IconOnLeave)
		f:SetScript("OnHide", self.IconOnLeave)
		f:EnableMouse (true)
		local t = f:CreateTexture()
		f.texture = t
		t:SetAllPoints (f)
	end
	f:SetFrameLevel (self.Level + (levelAdd or 0))
	f.texture:SetVertexColor (1, 1, 1, 1)
	f.NxTip = nil
	f.NXType = nil
	f.NXData = nil
	f.NXData2 = nil
	frms.Next = pos + 1
	return f
end
function Nx.Map:GetIconNI (levelAdd)
	local frms = self.IconNIFrms
	local pos = frms.Next
	if pos > 1500 then
		pos = 1500
	end
	local f = frms[pos]
	if not f then
		f = CreateFrame ("Frame", "NxIconNI"..pos, self.Frm)
		frms[pos] = f
		f.NxMap = self
		local t = f:CreateTexture()
		f.texture = t
		t:SetAllPoints (f)
	end
	local add = levelAdd or 0
	f:SetFrameLevel (self.Level + add)
	f.texture:SetVertexColor (1, 1, 1, 1)
	f.texture:SetBlendMode ("BLEND")
	frms.Next = pos + 1
	return f
end
function Nx.Map:GetIconStatic (levelAdd)
	local frms = self.IconStaticFrms
	local pos = frms.Next
	if pos > 1500 then
		pos = 1500
	end
	local f = frms[pos]
	if not f then
		f = CreateFrame ("Frame", "NxIconS"..pos, self.Frm)
		frms[pos] = f
		f.NxMap = self
		f:SetScript("OnMouseDown", self.IconOnMouseDown)
		f:SetScript("OnMouseUp", self.IconOnMouseUp)
		f:SetScript("OnEnter", self.IconOnEnter)
		f:SetScript("OnLeave", self.IconOnLeave)
		f:SetScript("OnHide", self.IconOnLeave)
		f:EnableMouse (true)
		local t = f:CreateTexture()
		f.texture = t
		t:SetAllPoints (f)
	end
	local add = levelAdd or 0
	f:SetFrameLevel (self.Level + add)
	f.texture:SetVertexColor (1, 1, 1, 1)
	f.NxTip = nil
	f.NXType = nil
	f.NXData = nil
	f.NXData2 = nil
	frms.Next = pos + 1
	return f
end
function Nx.Map:IconOnMouseDown (button)
	local this = self
	local map = this.NxMap
	map:CalcClick()
	map.ClickFrm = this
	map.ClickType = this.NXType
	map.ClickIcon = this.NXData
	local shift = IsShiftKeyDown()
	if button == "LeftButton" then
		local cat = floor ((this.NXType or 0) / 1000)
		if cat == 2 and shift then
			if map.BGIncNum > 0 then
				local _, _, _, str = Nx.Split ("~", map.BGMsg)
				local _, _, _, str2 = Nx.Split ("~", this.NXData)
				if str ~= str2 then
				end
			end
			map.BGMsg = this.NXData
			map.BGIncNum = map.BGIncNum + 1
			UIErrorsFrame:AddMessage ("Inc " .. map.BGIncNum, 1, 1, 1, 1)
			BGInc = Nx:ScheduleTimer(map.BGIncSendTimer,1.5,map)
		else
			if map:IsDoubleClick() then
				if cat == 3 then
					map:GMenu_OnGoto()
				end
			else
				map.OnMouseDown (map.Frm, button)
			end
		end
	else
		if button == "RightButton" then
			local typ = this.NXType
			if typ then
				local i = floor (typ / 1000)
				if i == 1 then
					map:BuildPlyrLists()
					Nx.ShowDropDown("NxMapPIconDropDown", function()
						Nx.AddDropDownItem(L["Whisper"], function() map:Menu_OnWhisper() end)
						Nx.AddDropDownItem(L["Invite"], function() map:Menu_OnInvite() end)
						Nx.AddDropDownItem(L["Track Player"], function() map:Menu_OnTrackPlyr() end)
						Nx.AddDropDownItem(L["Remove From Tracking"], function() map:Menu_OnRemoveTracking() end)
						Nx.AddDropDownItem(L["Report Player AFK"], function() map:Menu_OnReportPlyrAFK() end)
						if Nx.Quest then
							Nx.AddDropDownItem("Get Quests", function() map:Menu_OnGetQuests() end)
						end
					end)
				elseif i == 2 then
					map.BGMsg = this.NXData
					Nx.ShowDropDown("NxMapBGDropDown", function()
						for n = 1, #map.BGMessages, 2 do
							local msg = map.BGMessages[n + 1]
							Nx.AddDropDownItem(map.BGMessages[n], function() map:BGMenu_Send(msg) end)
						end
						Nx.AddDropDownItem(L["Report Status"], function() map:BGMenu_OnStatus() end)
					end)
				elseif i == 3 then
					map:GMenuOpen (this.NXData, typ)
				elseif i == 9 then
					Nx.Quest:IconOnMouseDown (this)
				end
			end
		else
			map.OnMouseDown (map.Frm, button)
		end
	end
end
function Nx.Map:BuildPlyrLists()
	local Map = Nx.Map
	Map.PlyrNames = {}
	Map.AFKers = {}
	local tipStr = ""
	local frms = self.IconFrms
	local f
	local cnt = 0
	for n = 1, frms.Next-1 do
		f = frms[n]
		local plyr = f.NXType == 1000 and f.NXData2
		if plyr then
			local x, y = Nx.Util_IsMouseOver (f)
			if x then
				tinsert (Map.PlyrNames, plyr)
				if f.NXData then
					tinsert (Map.AFKers, f.NXData)
				end
			end
		end
	end
	if #Map.PlyrNames >= 2 then
		tipStr = format ("\n\n|cff00cf00%s " .. L["players"] .. ":", #Map.PlyrNames)
		sort (Map.PlyrNames)
		for _, name in ipairs (Map.PlyrNames) do
			tipStr = tipStr .. "\n" .. name
		end
	end
	Map.PlyrNamesTipStr = tipStr
end
function Nx.Map:IconOnMouseUp (button)
	local this = self
	this.NxMap.OnMouseUp (this.NxMap.Frm, button)
end
function Nx.Map:IconOnEnter (motion)
	local this = self
	local map = this.NxMap
	map:BuildPlyrLists()
	if this.NxTip then
		local tt = GameTooltip
		local str = Nx.Split ("~", this.NxTip)
		local owner = this
		local tippos = "ANCHOR_CURSOR"
		owner.NXIconFrm = this
		tt:SetOwner (owner, tippos, 0, 0)
		Nx:SetTooltipText (str .. Nx.Map.PlyrNamesTipStr)
		owner["UpdateTooltip"] = Nx.Map.IconOnUpdateTooltip
	end
	local t = this.NXType or -1
	if t >= 9000 then
		Nx.Quest:IconOnEnter (this)
	end
end
function Nx.Map:IconOnUpdateTooltip()
	local f = self.NXIconFrm
	if f and f.NxTip then
		local map = f.NxMap
		map:BuildPlyrLists()
		local str = Nx.Split ("~", f.NxTip)
		Nx:SetTooltipText (str .. Nx.Map.PlyrNamesTipStr)
		if Nx.Quest then
			Nx.Quest:TooltipProcess()
		end
	end
end
function Nx.Map:IconOnLeave (motion)
	local this = self
	local t = this.NXType or -1
	if t >= 9000 then
		Nx.Quest:IconOnLeave (this)
	end
	if GameTooltip:IsOwned (this) or GameTooltip:IsOwned (this.NxMap.Win.Frm) then
		GameTooltip:Hide()
	end
end
function Nx.Map:GetText (text, levelAdd)
	local data = self.TextFStrs
	local pos = data.Next
	if pos > 100 then
		pos = 1
	end
	local fstr = data[pos]
	if not fstr then
		fstr = self.TextFrm:CreateFontString()
		data[pos] = fstr
		fstr:SetFontObject ("GameFontNormalSmall")
		fstr:SetJustifyH ("LEFT")
		fstr:SetJustifyV ("TOP")
		fstr:SetHeight (100)
		fstr:SetTextColor (1, 1, 1, 1)
	end
	fstr:SetText (text)
	data.Next = pos + 1
	return fstr
end
function Nx.Map:MoveTextToIcon (fstr, icon, ox, oy)
	local f = icon
	local atPt, relTo, relPt, x, y = f:GetPoint()
	fstr:SetPoint ("TOPLEFT", x + ox, y - oy)
	fstr:Show()
end
function Nx.Map:UpdateInstanceMap()
	local mapId = self.InstMapId
	if not mapId or not Nx.Initialized then
		return
	end
	local curId = Nx.Map:GetCurrentMapId()
	if not Nx.Map.NInstMapId or Nx.Map.NInstMapId ~= curId then
		Nx.Map.NInstMapId = curId
	end
	Nx.Map:SetCurrentMap (Nx.Map.NInstMapId)
	local Map = Nx.Map
	local winfo = Map.MapWorldInfo[mapId]
	local info = self.InstMapInfo
	if Map.MapWorldInfo[mapId].BaseMap then
	  winfo = Map.MapWorldInfo[Map.MapWorldInfo[mapId].BaseMap]
	end
	if self.InstMapAtlas then
		local wx = winfo.X
		local wy = winfo.Y
		local n = 4;
		if info then
			local sc = 668 / 256
			local f = self:GetIconNI()
			if self:ClipFrameTL (f, wx, wy + (n - 1) * 668 / 768, sc, sc) then
				local tex = string.gsub(info[n + 2], " ", "")
				tex = "Interface\\AddOns\\Atlas\\Images\\" .. tex
				f.texture:SetTexture (tex)
			end
		end
		self.Level = self.Level + 1
	else
		local wx = winfo.X
		local wy = winfo.Y
		local is_n = nil
		local n = 4;
		local layerIndex = 1;
		local textures = self:GetMapArtTextures(mapId)
		if info then
			local imgI = 1
			local offx = 0
			local offy = 0
			for by = 0, 2 do
				for bx = 0, 3 do
					local sc = 1
					local f = self:GetIconNI(10)
					if self:ClipFrameTL (f, wx + bx - offx, wy + by - offy, sc, sc) then
					    if not is_n then is_n = n end
						local tex = string.gsub(info[n + 2], " ", "")
						tex = "Interface\\WorldMap\\" .. tex .. imgI
						f.texture:SetTexture (textures[imgI])
					end
					imgI = imgI + 1
				end
			end
		end
		if not ((Nx.Map:IsInstanceMap(Nx.Map.RMapId) or Nx.Map:IsBattleGroundMap(Nx.Map.RMapId)) and self.InstanceMaps) then
			Nx.Map.MouseOver = false
			Nx.Map:GetMap(1).PlyrFrm:Hide()
		else
			Nx.Map:HideNewPlrFrame()
		end
		self.Level = self.Level + 1
	end
end
function Nx.Map:GetMap (mapIndex)
	if self.Maps then
		return self.Maps[mapIndex]
	end
	assert(0, "Erroneous Map Index requested (probably by some other addon): mapIndex = " .. (mapIndex or 'missing'))
end
function Nx.Map:SetTargetName (name)
	local tar = self.Maps[1].Targets[1]
	if tar then
		tar.TargetName = name
	end
end
function Nx.Map:GetTargetInfo()
	local tar = self.Maps[1].Targets[1]
	if tar then
		return tar.TargetType, tar.TargetId
	end
end
function Nx.Map:GetTargetPos()
	local tar = self.Maps[1].Targets[1]
	if tar then
		return tar.TargetX1, tar.TargetY1, tar.TargetX2, tar.TargetY2
	end
end
function Nx.Map:CurrentCenterMap (mapId)
	local map = self.Maps[1]
	map:CenterMap (mapId)
end
function Nx.Map:InitTables()
	local Nx = Nx
	local worldInfo = self.MapWorldInfo
	Nx.MapOverlayToMapId = {
		["kalimdor"] = 12,
		["azeroth"] = 13,
		["alteracvalley"] = 1459,
		["warsonggulch"] = 1460,
		["arathibasin"] = 1461,
	}
	Nx.Map.MapZones = {
		[0] = {12,13,1945,113,0,-1},
		[1] = {1411,1412,1413,1438,1439,1440,1441,1442,1443,1444,1445,1446,1447,1448,1449,1450,1451,1452,1454,1456,1457},
		[2] = {1416,1417,1418,1419,1420,1421,1422,1423,1424,1425,1426,1427,1428,1429,1430,1431,1432,1433,1434,1435,1436,1437,1453,1455,1458},
		[90] = {91,92,93,112,128,169,206,275,397,417,423,519,623},
		[100] = {},
	}
	self.ContCnt = 2
	for k, v in pairs (worldInfo) do
		local winfo = worldInfo[k]
		if Nx.PlFactionNum == 0 and winfo.QAchievementIdA then
			winfo.QAchievementId = winfo.QAchievementIdA
		end
		if Nx.PlFactionNum == 1 and winfo.QAchievementIdH then
			winfo.QAchievementId = winfo.QAchievementIdH
		end
		if winfo.BaseMap then
			Nx.Map.MapWorldInfo[k] = Nx.Map.MapWorldInfo[winfo.BaseMap]
			Nx.Map.MapWorldInfo[k].RBaseMap = k
			Nx.Map.MapWorldInfo[k].OBaseMap = winfo.BaseMap
		end
	end
	for k, v in pairs (Nx.Zones) do
		if Nx.Map:GetContinentMapID(k) == 113 then
			local name, minLvl, maxLvl, faction, cont, entryId, ex, ey, z = Nx.Split ("|", v)
			if cont == "5" then
				local _, _ , _, data = Nx.Map:GetLegacyMapInfo(k);
				for mk, mv in pairs (data) do
					mk = tonumber(mk)
					if mk ~= nil and mv ~= k then
						Nx.Zones[mv] = v
					end
				end
			end
		end
	end
	for k, v in pairs (Nx.Zones) do
		if worldInfo[k] then
			local name, minLvl, maxLvl, faction, cont, entryId, ex, ey = Nx.Split ("|", v)
			worldInfo[k].Cont = tonumber(cont)
			worldInfo[k].Zone = k
			local ov = worldInfo[k].Overlay
			if ov and k ~= 0 and k ~= 14 then
				Nx.MapOverlayToMapId[string.lower(ov)] = k
			end
		end
	end
	for n = 0, self.ContCnt do
		for _, id in pairs (Nx.Map.MapZones[n]) do
			local winfo = worldInfo[id]
			if winfo then
				local info = self.MapInfo[winfo.Cont]
				if info then
					if winfo.XOff then
						winfo.X = winfo.X + winfo.XOff
						winfo.Y = winfo.Y + winfo.YOff
						winfo.XOff = nil
						winfo.YOff = nil
					end
					local cx = info.X
					local cy = info.Y
					if winfo.X ~= nil and winfo.Y ~= nil then
						winfo[4] = cx + winfo.X
						winfo[5] = cy + winfo.Y
					else
						if n ~= nil and n ~= 0 then
							Nx.prt("Map Error: " .. tostring(n))
						end
					end
				else
				end
			end
		end
	end
	for _, id in pairs (Nx.Map.MapZones[90]) do
		local winfo = worldInfo[id]
		if winfo then
			local info = self.MapInfo[90]
			if info then
				local cx = info.X
				local cy = info.Y
				if winfo.X ~= nil and winfo.Y ~= nil then
					winfo[4] = cx + winfo.X
					winfo[5] = cy + winfo.Y
				else
					if n ~= nil and n ~= 0 then
						Nx.prt("Map Error: " .. tostring(n))
					end
				end
				winfo.Cont = 90
				winfo.Zone = id
			else
			end
		end
	end
	for id, v in pairs (Nx.Zones) do
		local name, minLvl, maxLvl, faction, cont, entryId, ex, ey = Nx.Split ("|", v)
		if faction == "3" and cont == "5" then
			assert (entryId)
			if entryId == "0" then
				Nx.prt("Instance " .. name .. " trying entryId 0")
				entryId = "125"
			end
			local entryZone = Nx.Zones[tonumber (entryId)]
			local ename, _, _, entryfact, entrycont, entrybase = Nx.Split ("|", entryZone)
			local mid = id
			tinsert(Nx.Map.MapZones[100],id)
			local emid = tonumber(entryId)
			while entryfact == "3" and entrycont == "5" do
				Nx.prt(entrybase)
				_, _, _, entryfact, entrycont, entrybase = Nx.Split ("|", entrybase)
			end
			if self.MapWorldInfo[mid] and self.MapWorldInfo[mid].BaseMap then
				mid = self.MapWorldInfo[mid].BaseMap
			end
			if self.MapWorldInfo[mid] then
				ex = ex + self.MapWorldInfo[mid].X
				ey = ey + self.MapWorldInfo[mid].Y
			end
			local x, y = self:GetWorldPos (emid, ex, ey)
			local ewinfo = self.MapWorldInfo[emid]
			if not ewinfo then
			end
			local winfo = {}
			winfo.EntryMId = emid
			winfo.Scale = 1002 / 25600
			winfo.X = x
			winfo.Y = y
			winfo[4] = x
			winfo[5] = y
			winfo.Cont = entrycont
			winfo.Zone = mid
			winfo.Instance = true
			self.MapWorldInfo[mid] = winfo
		end
	end
	Nx.ZoneConnections = Nx["ZoneConnections"] or Nx.ZoneConnections or {}
		for n = 0, 1999 do
			local mapId = n
			local winfo = worldInfo[mapId]
			if not winfo then
			else
			local cons = {}
			winfo.Connections = cons
			if winfo.Short then
			end
			for _, str in ipairs (Nx.ZoneConnections) do
				local flags, conTime, name1, z1, x1, y1, name2, z2, x2, y2 = Nx.Split ("|",str)
				conTime = tonumber(conTime)
				local mapId1 = tonumber(z1)
				local mapId2 = tonumber(z2)
				if not (mapId1 and mapId2) then
					Nx.prt ("zone conn err %s to %s", z1 - 35, z2 - 35)
					conTime = 0
				end
				if conTime == 1 and (mapId == mapId1 or (mapId == mapId2 and math.mod(flags, 2) == 1)) then
					local cont1 = self:IdToContZone (mapId1)
					local cont2 = self:IdToContZone (mapId2)
					if cont1 == cont2 then
						if mapId == mapId2 then
							mapId1, mapId2 = mapId2, mapId1
							x1, y1, x2, y2 = x2, y2, x1, y1
						end
						local zcons = cons[mapId2] or {}
						cons[mapId2] = zcons
						if x1 ~= 0 and y1 ~= 0 then
							local con = {}
							tinsert (zcons, con)
							x1, y1 = self:GetWorldPos (mapId1, x1, y1)
							x2, y2 = self:GetWorldPos (mapId2, x2, y2)
							con.StartMapId = mapId1
							con.StartX = x1
							con.StartY = y1
							con.EndMapId = mapId2
							con.EndX = x2
							con.EndY = y2
							con.Dist = ((x1 - x2) ^ 2 + (y1 - y2) ^ 2) ^ .5
						end
					end
				end
			end
			end
		end
end
function Nx.Map:ConnectionUnpack (str)
	local flags, typ, nam1, z1, x1, y1, nam2, z2, x2, y2 = Nx.Split ("|",str)
	if not nam1 then
		nam1 = ""
	end
	if not nam2 then
		nam2 = ""
	end
	return tonumber(flags), tonumber(typ), nam1, tonumber(z1), tonumber(x1), tonumber(y1), 0, nam2, tonumber(z2), tonumber(x2), tonumber(y2), 0
end
function Nx.Map:CZ2MapId (cont, zone)
	if cont <= 0 then
		return 9000
	end
	return self.CZ2Id[cont][zone]
end
function Nx.Map:GetRealBaseMapId()
		return Nx.Map.UpdateMapID
end
function Nx.Map:GetInstanceID(id)
  if Nx.Zones[tonumber(id)] then
	local name, minLvl, maxLvl, faction, cont, entryId, entryPos = Nx.Split ("|", Nx.Zones[tonumber(id)])
	local entryZone = Nx.Zones[tonumber (entryId)]
	if entryZone then
		return entryId
	end
  end
  return 9000
end
function Nx.Map:GetRealMapId()
	return Nx.Map:GetCurrentMapAreaID()
end
function Nx.Map:GetCurrentMapId(conv)
	if Nx.Map.RMapId == 9000 then
		return Nx.Map:GetCurrentMapAreaID()
	end
	return Nx.Map.RMapId
end
function Nx.Map:SetCurrentMap (mapId)
	if mapId then
		self.BaseScale = 1
		for n = 1, Nx.Map.ContCnt do
			for i,j in pairs (Nx.Map.MapZones[n]) do
				if mapId == j then
					local cont = self.MapWorldInfo[mapId].Cont
					local zone = self.MapWorldInfo[mapId].Zone
					if not self.MapWorldInfo[mapId].City and (not cont or not zone or mapId == self:GetRealBaseMapId() or mapId == self:GetRealMapId()) then
						Nx.Map:SetToCurrentZone()
					else
						Nx.Map:SetMapByID(mapId)
					end
					return
				end
			end
		end
		if self:IsInstanceMap(mapId) then
			local aid = mapId
			if aid then
				self.MapId = 0
				if mapId == self:GetRealBaseMapId() then
					Nx.Map:SetToCurrentZone()
				else
					local caid = Nx.Map:GetCurrentMapAreaID()
					if caid ~= aid then
						Nx.Map:SetMapByID (aid)
					end
				end
			else
				if mapId == self:GetRealBaseMapId() then
					self.MapId = 0
					Nx.Map:SetToCurrentZone()
				else
					self.MapId = mapId
				end
			end
		end
		self.InstLevelSet = Nx.Map:GetCurrentMapDungeonLevel()
	end
end
function Nx.Map:SetToCurrentZone()
	if not WorldMapFrame:IsShown() then
		SetMapToCurrentZone()
	end
end
function Nx.Map:GetCurrentMapAreaID(ignoreMouseOver)
	if not ignoreMouseOver and Nx.Map.MouseOver and Nx.Map.RMapId then
		local _, instanceType = IsInInstance()
		if instanceType == nil or instanceType == "none" then
			local mid = Nx.Map.RMapId
			if mid == 1414 then mid = 12 elseif mid == 1415 then mid = 13 end
			return mid
		end
	end
	local mapID = 0
	local zname = GetRealZoneText()
	if zname and zname ~= "" then
		if Nx.MapNameToId and Nx.MapNameToId[zname] then
			mapID = Nx.MapNameToId[zname]
		elseif self.MapWorldInfo then
			for id, info in pairs(self.MapWorldInfo) do
				if info.Name == zname then
					mapID = id
					break
				end
			end
		end
	end
	if mapID == 0 then
		if GetCurrentMapContinent() == 0 and not WorldMapFrame:IsShown() then
			SetMapToCurrentZone()
		end
		if Nx.MapOverlayToMapId then
			local ov = GetMapInfo()
			if ov and ov ~= "" then
				mapID = Nx.MapOverlayToMapId[string.lower(ov)] or 0
			end
		end
		if mapID == 0 then
			local cont = GetCurrentMapContinent()
			local zone = GetCurrentMapZone()
			if self.MapZones and self.MapZones[cont] then
				if zone > 0 and self.MapZones[cont][zone] then
					mapID = self.MapZones[cont][zone]
				elseif cont == 1 then
					mapID = 12
				elseif cont == 2 then
					mapID = 13
				end
			end
		end
	end
	if mapID == 1414 then mapID = 12 elseif mapID == 1415 then mapID = 13 end
	return mapID
end
function Nx.Map:SaveView (name)
	local str = format ("%s%s", Nx.InBG or "", name)
	local v = self.ViewSavedData[str]
	if not v then
		v = {}
		self.ViewSavedData[str] = v
	end
	v.Scale = self.Scale
	v.X = self.MapPosX
	v.Y = self.MapPosY
end
function Nx.Map:RestoreView (name)
	local str = format ("%s%s", Nx.InBG or "", name)
	local v = self.ViewSavedData[str]
	if v then
		self.Scale = v.Scale
		self.MapPosX = v.X
		self.MapPosY = v.Y
		self.StepTime = 5
	end
end
function Nx.Map:Move (x, y, scale, stepTime)
	self.MapPosX = x
	self.MapPosY = y
	if scale then
		self.Scale = scale
	end
	local dist = ((self.MapPosXDraw - self.MapPosX) ^ 2 + (self.MapPosYDraw - self.MapPosY) ^ 2) ^ .5
	local sz = max (self.MapW, self.MapH)
	if dist * self.Scale / sz > 10 then
		stepTime = 1
	end
	local st = abs (self.StepTime)
	if st > 0 and st < stepTime then
		stepTime = st
	end
	self.StepTime = stepTime
	if dist < .25 then
		self.MapPosXDraw = self.MapPosX
		self.MapPosYDraw = self.MapPosY
	end
	if abs (1 / self.ScaleDraw - 1 / self.Scale) < .01 then
		self.ScaleDraw = self.Scale
		if dist < .25 then
			self.StepTime = 0
		end
	end
end
function Nx.Map:GotoCurrentZone()
	if self.InstanceId then
		self:Move (self.PlyrX, self.PlyrY, 20, 15)
	else
		self:SetToCurrentZone()
		self:CenterMap (self:GetCurrentMapAreaID(true))
	end
end
function Nx.Map:GotoPlayer()
	self:CalcTracking()
	self:SetToCurrentZone()
	self.MoveLastX = -1
	self.MoveLastY = -1
end
function Nx.Map:CenterMap (mapId, scale)
	if (mapId == nil or mapId == -1) then
		return
	end
	mapId = mapId or self.MapId
	if self:GetWorldZone (mapId).City then
		scale = 1
	end
	self.MapW = self.Frm:GetWidth() - self.PadX * 2
	self.MapH = self.Frm:GetHeight() - self.TitleH
	local x, y = self:GetWorldPos (mapId, 50, 50)
	local size = min (self.MapW / 1002, self.MapH / 668)
	if self.MapW < GetScreenWidth() / 2 then
		size = size * (scale or 1.5)
	end
	local scale = size / self:GetWorldZoneScale (mapId) * 10.02
	self:Move (x, y, scale, 15)
end
function Nx.Map:CenterMap1To1 (mapId)
	self.MapPosX, self.MapPosY = self:GetWorldPos (mapId, 50, 50)
	self.Scale = 1002 / 100 / self:GetWorldZoneScale (mapId) * GetScreenWidth() / 1680 * 2
	self.ScaleDraw = self.Scale
	self.StepTime = 10
end
function Nx.Map:IdToContZone (mapId)
	local info = self.MapWorldInfo[mapId]
	if not info then
		Nx.prtD("IdToCont Err " .. mapId)
		return 90, 0
	end
	return info.Cont or 90, info.Zone or 0
end
function Nx.Map:IdToName (mapId)
	if not mapId then
		return ""
	end
	local name = Nx.Map:GetMapNameByID(mapId)
	if name then
		return name
	end
	return "?"
end
function Nx.Map:NameToId (mapName)
	return Nx.MapNameToId[mapName]
end
function Nx.Map:IsNormalMap (mapId)
	for i = 1,self.ContCnt do
		for a,b in pairs(Nx.Map.MapZones[i]) do
			if b == mapId then
				return true
			end
		end
	end
	return false
end
function Nx.Map:IsInstanceMap (mapId)
	local winfo = Nx.Map.MapWorldInfo
	if mapId ~= 9000 and not winfo[mapId] then
		Nx.Map:GetZoneInfo (mapId)
	end
	if not winfo[mapId] then
		return false
	end
	if winfo[mapId].BaseMap then
	   mapId = Nx.Map.MapWorldInfo[mapId].BaseMap
	end
	if winfo[mapId].Instance then
		return true
	end
	return false
end
function Nx.Map:IsBattleGroundMap (mapId)
	if self.MapWorldInfo[mapId] and self.MapWorldInfo[mapId].Short then
		return true
	else
		return false
	end
end
function Nx.Map:IsScenario(mapId)
	return false
end
function Nx.Map:GCMI_OVERRIDE(mapId)
	return mapId and Nx.Map:GetWorldZone(mapId) and Nx.Map:GetWorldZone(mapId).overrideMapWorldId or mapId
end
function Nx.Map:GetShortName (mapId)
	return Nx.Map.MapWorldInfo[mapId].Short
end
function Nx.Map:GetWorldContinentInfo (cont)
	local info = self.MapInfo[cont]
	if Nx.inBG then
		info = self.MapInfo[90]
	end
	if not info then
		return
	end
	return info.Name, info.X, info.Y
end
function Nx.Map:GetWorldZoneInfo (cont, zone)
	local org_zone = zone
	if not cont or not zone then
		return "unknown", 0, 0, 1002, 668
	end
	local name = Nx.Map:GetMapNameByID(zone) or "Unknown Zone"
	local info = self.MapInfo[cont]
	if not info then
		return name, 0, 0, 1002, 668
	end
	if zone == 0 then
		zone = Nx.Map.MapZones[0][cont]
	end
	local winfo = self.MapWorldInfo[zone]
	if not winfo then
		return
	end
	if not winfo.X then
		return name, 0, 0, 1002, 668
	end
	local x = info.X + winfo.X
	local y = info.Y + winfo.Y
	if (cont == 10 and org_zone == 0) or (cont == 11 and org_zone == 0) then
	end
	local scale = winfo.Scale * 100
	return name, x, y, scale, scale / 1.5
end
function Nx.Map:GetWorldZone (mapId)
	if self.MapWorldInfo[mapId] then
		return self.MapWorldInfo[mapId]
	else
		return {}
	end
end
function Nx.Map:GetWorldZoneScale (mapId)
	local winfo = self.MapWorldInfo[mapId]
	if winfo and winfo.BaseMap then
		winfo = self.MapWorldInfo[winfo.BaseMap]
	end
	if winfo and winfo.Scale then
		return winfo.Scale
	else
		return 10.02
	end
end
function Nx.Map:GetWorldPos (mapId, mapX, mapY)
	if mapId == 9000 then
		return 0,0
	end
	local winfo = self.MapWorldInfo[mapId]
	if winfo then
		if winfo.BaseMap then
			winfo = self.MapWorldInfo[winfo.BaseMap]
		end
		local scale = winfo.Scale
			if not winfo[4] or not winfo[5] then
			return 0,0
		end
		if not scale then
			return 0,0
		end
		return	winfo[4] + mapX * scale,
					winfo[5] + mapY * scale / 1.5
	end
	if mapId then
		Nx.prtStack("GetPos Err:" .. mapId)
	else
		Nx.prtStack("GetPos Err")
	end
	return 0, 0
end
function Nx.Map:GetWorldRect (mapId, mapX, mapY, mapX2, mapY2)
	local x, y = self:GetWorldPos (mapId, mapX, mapY)
	local x2, y2 = self:GetWorldPos (mapId, mapX2, mapY2)
	return x, y, x2, y2
end
function Nx.Map:GetZonePos (mapId, worldX, worldY)
	local winfo = self.MapWorldInfo[mapId]
	if winfo then
		if winfo.Scale and winfo[4] and winfo[5] then
			local scale = winfo.Scale
				return	(worldX - winfo[4]) / scale,
						(worldY - winfo[5]) / scale * 1.5
		else
			return 0,0
		end
	end
	return 0, 0
end
function Nx.Map:FramePosToZonePos (x, y)
	x = x / (self.MapW - self.PadX) * 100
	y = y / (self.MapH - self.TitleH) * 100
	return x, y
end
function Nx.Map:FramePosToWorldPos (x, y)
	x = self.MapPosX + (x - self.PadX - self.MapW / 2) / 10.02 / self.MapScale
	y = self.MapPosY + (y - self.TitleH - self.MapH / 2) / 10.02 / self.MapScale
	return x, y
end
function Nx.Map:SetTarget (typ, x1, y1, x2, y2, tex, id, name, keep, mapId)
end
function Nx.Map:ClearTargets (matchType)
end
function Nx.Map:ClearTarget (uniqueId)
	self.Tracking = {}
	local tar, i = self:FindTarget (uniqueId)
	if tar then
		tremove (self.Targets, i)
	end
end
function Nx.Map:FindTarget (uniqueId)
	for n, tar in ipairs (self.Targets) do
		if tar.UniqueId == uniqueId then
			return tar, n
		end
	end
end
function Nx.Map:ChangeTargetOrder (srcI, dstI)
	srcI = srcI >= 0 and srcI or #self.Targets
	local t = tremove (self.Targets, srcI)
	tinsert (self.Targets, dstI, t)
	self.Tracking = {}
end
function Nx.Map:ReverseTargets()
	local tar = self.Targets
	local n2 = #tar
	for n = 1, n2 / 2 do
		local a = tar[n]
		tar[n] = tar[n2]
		tar[n2] = a
		n2 = n2 - 1
	end
	self.Tracking = {}
end
function Nx.Map:SetTargetXY (mid, zx, zy, name, keep)
end
function Nx.Map:SetTargetAtClick()
end
function Nx.Map:SetTargetAtStr (str, keep)
end
function Nx.Map:ParseTargetStr (str)
	local zone
	local zx, zy
	local desc
	for s in string.gmatch (str, "%S+") do
		if not zx and strsub(s,#s,#s) == "," then
			s = strsub(s,0,#s - 1)
		end
		local i = tonumber (s)
		if i then
			if zx then
				zy = zy or i
			else
				zx = i
			end
		else
			if zx and zy then
				if desc then
					desc = desc .. " " .. s
				else
					desc = s
				end
			else
				s = strlower(s)
				if zone then
					zone = zone .. " " .. s
				else
					zone = s
				end
			end
		end
	end
	local mid = Nx.Map.UpdateMapID
	if zone then
		mid = nil
		local cont = 0
		local curmid = Nx.Map:GetCurrentMapAreaID()
		for contN = 1, Nx.Map.ContCnt do
			local doesExist = string.find(zone, ":" .. string.lower(Nx.Map.MapInfo[contN].Name))
			if doesExist then
				zone = string.sub(zone,0,doesExist-1)
				cont = contN
			end
		end
		for id, zonedesc in pairs (Nx.Zones) do
			local name = strlower (string.gsub (zonedesc, "|.*", ""))
			if name == zone or string.sub (name, 1, #zone) == zone then
				if (cont > 0) and Nx.Map.MapWorldInfo[id].Cont == cont then
					mid = id
				elseif (cont == 0) then
					if not mid or math.abs(mid - curmid) > math.abs(mid - id) then
						mid = id
					end
				end
			end
		end
		if not mid then
			if cont ~= 0 then
				Nx.prt("zone %s not found on continent %s",zone,Nx.Map.MapInfo[cont].Name)
			else
				Nx.prt ("zone %s not found", zone)
			end
			return
		end
	end
	if not zx or not zy then
		Nx.prt ("zone coordinate error")
		return
	end
	return mid, zx, zy, desc
end
function Nx.NXMapKeyTargetSkip()
	local self = Nx.Map:GetMap (1)
	local tar = self.Targets[1]
	if tar then
		tar.Radius = 999999999999
	end
end
function Nx.Map:RouteGathers()
	local points = {}
	local cnt = self:GetIconCnt ("!Ga")
	for n = 1, cnt do
		local wx, wy = self:GetIconPt ("!Ga", n)
		local x, y = self:GetZonePos (self.MapId, wx, wy)
		local pt = {}
		tinsert (points, pt)
		pt.X = x
		pt.Y = y
	end
	self:RouteMerge (points)
	local route = self:Route (points)
	if route then
		self:RouteToTargets (route, false)
	end
end
function Nx.Map:RouteTargets()
	local points = {}
	for n, tar in ipairs (self.Targets) do
		local wx = tar.TargetMX
		local wy = tar.TargetMY
		local x, y = self:GetZonePos (self.MapId, wx, wy)
		local pt = {}
		tinsert (points, pt)
		pt.Name = tar.TargetName
		pt.X = x
		pt.Y = y
	end
	local route = self:Route (points)
	if route then
		self:RouteToTargets (route)
	end
end
function Nx.Map:RouteQuests (points)
	local route = self:Route (points)
	if route then
		self:RouteToTargets (route, false)
	end
end
function Nx.Map:RouteMerge (points)
	local radius = 20
	if #points < 2 or radius < 1 then
		return
	end
	local tm = GetTime()
	sort (points, function (a, b) return a.X < b.X end)
	radius = radius / Nx.Map:GetWorldZoneScale (self.MapId) / 4.575
	local radiusSq = radius ^ 2
	local startCnt = #points
	local merged = true
	while merged do
		merged = false
		local close = 999999999
		local closeI1
		local closeI2
		for n1, pt1 in ipairs (points) do
			for n2 = n1 + 1, #points do
				local pt2 = points[n2]
				if pt2.X - pt1.X > radius then
					break
				end
				local d = (pt1.X - pt2.X) ^ 2 + ((pt1.Y - pt2.Y) / 1.5) ^ 2
				if d < close then
					close = d
					closeI1 = n1
					closeI2 = n2
				end
			end
		end
		if close ^ .5 < radius then
			local pt1 = points[closeI1]
			local pt2 = points[closeI2]
			pt1.X = (pt1.X + pt2.X) * .5
			pt1.Y = (pt1.Y + pt2.Y) * .5
			tremove (points, closeI2)
			merged = true
			sort (points, function (a, b) return a.X < b.X end)
		end
	end
	Nx.prt ("Merged %s in %.1f secs", startCnt - #points, GetTime() - tm)
end
function Nx.Map:Route (points)
	if #points == 0 then
		return
	end
	local tm = GetTime()
	local route = {}
	for n, pt in ipairs (points) do
		pt.Y = pt.Y / 1.5
	end
	if #points > 1 then
		local x = points[1].X
		local y = points[1].Y
		if x == points[#points].X and y == points[#points].Y then
			tremove (points)
		end
	end
	local x, y = self:GetZonePos (self.MapId, self.PlyrX, self.PlyrY)
	y = y / 1.5
	while #points > 0 do
		local closeDist = 999999999
		local closeI
		for n, pt in ipairs (points) do
			local dist = (x - pt.X) ^ 2 + (y - pt.Y) ^ 2
			if dist < closeDist then
				closeDist = dist
				closeI = n
			end
		end
		local pt = tremove (points, closeI)
		local r = {}
		tinsert (route, r)
		r.Name = pt.Name
		r.X = pt.X
		r.Y = pt.Y
		r.Weight = pt.Weight or 1
		x = pt.X
		y = pt.Y
	end
	local x = route[1].X
	local y = route[1].Y
	if x ~= route[#route].X or y ~= route[#route].Y then
		local r = {}
		r.X = x
		r.Y = y
		tinsert (route, r)
	end
	local len = self:RouteLen (route)
	for n = 1, 5 do
		local swap = self:RouteOptimize (route)
		if not swap then
			break
		end
	end
	local scale = self:GetWorldZoneScale (self.MapId)
	local len = self:RouteLen (route)
	Nx.prt ("Routed %s nodes, %d yards in %.1f secs", #route, len * scale * 4.575, GetTime() - tm)
	return route
end
function Nx.Map:GetZoneAchievement (always)
	local mId = Nx.Map:GetCurrentMapId()
	if not Nx.Map.MapWorldInfo[mId] then
		return
	end
	local a = Nx.Map.MapWorldInfo[mId].QAchievementId
end
function Nx.Map:RouteToTargets (route, targetIcon)
	if Nx.Quest and Nx.Quest.Watch then
		Nx.Quest.Watch:ClearAutoTarget()
	end
	local mapId = self.MapId
	for n, r in ipairs (route) do
		local wx, wy = self:GetWorldPos (mapId, r.X, r.Y * 1.5)
		local s = format ("Route%s (%s) %s", n, #route - n + 1, r.Name or "")
		local tar = self:SetTarget ("Route", wx, wy, wx, wy, targetIcon, nil, s, n ~= 1)
		if tar then tar.Radius = 60 end
	end
end
function Nx.Map:RouteLen (route)
	local len = 0
	for n = 1, #route - 1 do
		local r1 = route[n]
		local r2 = route[n + 1]
		r1.Dist = ((r1.X - r2.X) ^ 2 + (r1.Y - r2.Y) ^ 2) ^ .5
		len = len + r1.Dist
	end
	return len
end
function Nx.Map:RouteOptimize (route)
	local swap
	for len = #route - 2, 2, -1 do
		for n = 1, #route - len - 1 do
			local r1 = route[n]
			local r2 = route[n + 1]
			local n2 = n + len
			local r3 = route[n2]
			local r4 = route[n2 + 1]
			if r1.Dist + r3.Dist >
				((r1.X - r3.X) ^ 2 + (r1.Y - r3.Y) ^ 2) ^ .5 + ((r2.X - r4.X) ^ 2 + (r2.Y - r4.Y) ^ 2) ^ .5 then
				self:RouteSwap (route, n + 1, len)
				swap = true
			end
		end
	end
	return swap
end
function Nx.Map:RouteSwap (route, first, len)
	local last = first + len - 1
	local stop = first + floor (len / 2) - 1
	local n2 = last
	for n = first, stop do
		route[n], route[n2] = route[n2], route[n]
		n2 = n2 - 1
	end
	for n = first - 1, last do
		local r1 = route[n]
		local r2 = route[n + 1]
		r1.Dist = ((r1.X - r2.X) ^ 2 + (r1.Y - r2.Y) ^ 2) ^ .5
	end
end
function Nx.Map:UnpackLocPtRelative (str, loc)
	local cnt
	local ox, oy = Nx.Map:UnpackLocPtOff (str, loc)
	ox = ox - 50
	oy = oy - 50
	for n = 1, GetNumBattlefieldVehicles() do
		local x, y, unitName, possessed, typ, dir, player = GetBattlefieldVehicleInfo (n, Nx.Map:GetCurrentMapId())
		if x and not player then
			if typ == Nx.AirshipType then
				cnt = 1
				dir = dir / PI * 180
				oy = oy / 1.5
				ox, oy = ox * cos (dir) + oy * sin (dir), (ox * -sin (dir) + oy * cos (dir)) * 1.5
				ox = x * 100 + ox
				oy = y * 100 + oy
				break
			end
		end
	end
	if not cnt then
		ox = ox + 62
		oy = oy + 42
	end
	return ox, oy
end
function Nx.Map:UnpackLoc (locStr, off)
	local isPt = string.byte (locStr, off) <= 33
	if isPt then
		local x1, x2, y1, y2 = string.byte(locStr, 1 + off) or 35, string.byte(locStr, 2 + off) or 35, string.byte(locStr, 3 + off) or 35, string.byte(locStr, 4 + off) or 35
		return	((x1 - 35) * 221 + (x2 - 35)) / 100,
					((y1 - 35) * 221 + (y2 - 35)) / 100
	end
	local x, y, w, h = string.byte(locStr, 0 + off) or 35, string.byte(locStr, 1 + off) or 35, string.byte(locStr, 2 + off) or 35, string.byte(locStr, 3 + off) or 35
	return	(x - 35) * .5,
				(y - 35) * .5
end
function Nx.Map:UnpackLocRect (locStr)
	local x, y, w, h = string.byte(locStr, 1) or 35, string.byte(locStr, 2) or 35, string.byte(locStr, 3) or 35, string.byte(locStr, 4) or 35
	return	(x - 35) * .5,
				(y - 35) * .5,
				(w - 35) * 5.01,
				(h - 35) * 3.34
end
function Nx.Map:UnpackLocPt (locStr)
	local x1, x2, y1, y2 = string.byte(locStr, 1) or 35, string.byte(locStr, 2) or 35, string.byte(locStr, 3) or 35, string.byte(locStr, 4) or 35
	return	((x1 - 35) * 221 + (x2 - 35)) / 100,
				((y1 - 35) * 221 + (y2 - 35)) / 100
end
function Nx.Map:UnpackLocPtOff (locStr, off)
	local x1, x2, y1, y2 = string.byte(locStr, off) or 35, string.byte(locStr, 1 + off) or 35, string.byte(locStr, 2 + off) or 35, string.byte(locStr, 3 + off) or 35
	return	((x1 - 35) * 221 + (x2 - 35)) / 100,
				((y1 - 35) * 221 + (y2 - 35)) / 100
end
function Nx.Map:UnpackObjective (obj)
	if not obj then
		return
	end
	local i = string.byte (obj) - 35 + 1
	local desc = strsub (obj, 2, i)
	if #obj == i then
		return desc
	end
	local zone = string.byte (obj, i + 1) - 35
	return desc, zone, i + 2
end
function Nx.Map:VehicleDumpPos()
	for n = 1, GetNumBattlefieldVehicles() do
		local x, y, unitName, possessed, typ, dir, player = GetBattlefieldVehicleInfo (n, Nx.Map:GetCurrentMapId())
		if x and not player then
			local xo = self.PlyrRZX - x * 100
			local yo = (self.PlyrRZY - y * 100) / 1.5
			dir = dir / PI * -180
			xo, yo = xo * cos (dir) + yo * sin (dir), (xo * -sin (dir) + yo * cos (dir)) * 1.5
			Nx.prt ("#%s %s %f %f %.3f %s", n, unitName or "nil", xo, yo, dir or -1, typ or "no type")
		end
	end
end
function Nx.Map.RestoreWorldMap()
	if not Nx.Map.WMDF then
		return
	end
	foreach(Nx.Map.WMDT, function (k, v)
		Nx.Map.WMDT[k]:SetTexture(nil)
	end)
	Nx.Map.WMDF:Hide()
	local index = 1
	local bossButton = _G["NXEJMapButton"..index]
	while bossButton do
		bossButton:Hide()
		index = index + 1
		bossButton = _G["NXEJMapButton"..index]
	end
end
function Nx.Map.MoveWorldMap()
	local curId = Nx.Map:GetCurrentMapId()
	if not Nx.Map.NInstMapId or Nx.Map.NInstMapId ~= curId then
		Nx.Map.NInstMapId = curId
	end
	Nx.Map:SetCurrentMap (Nx.Map.NInstMapId)
	local mapInfo = Nx.Map:GetMapInfo(curId)
	if not mapInfo or not mapInfo.name then
		return
	end
	local rows, cols = 3, 4
	if not Nx.Map.WMDF then
		Nx.Map.WMDF = CreateFrame("Frame", "WMDF")
		Nx.Map.WMDF:SetFrameStrata("BACKGROUND")
		Nx.Map.WMDT = {}
		Nx.Map.EJMB = {}
		for i = 1,cols do
			for j = 1, rows do
		    	local index = (j - 1) * cols + i
				Nx.Map.WMDT[index] = Nx.Map.WMDF:CreateTexture("WMDT" .. index)
			end
		end
		Nx.Map.WMDT[1]:SetPoint("TOPLEFT")
		Nx.Map.WMDT[2]:SetPoint("TOPLEFT","WMDT1","TOPRIGHT")
		Nx.Map.WMDT[3]:SetPoint("TOPLEFT","WMDT2","TOPRIGHT")
		Nx.Map.WMDT[4]:SetPoint("TOPLEFT","WMDT3","TOPRIGHT")
		Nx.Map.WMDT[5]:SetPoint("TOPLEFT","WMDT1","BOTTOMLEFT")
		Nx.Map.WMDT[6]:SetPoint("TOPLEFT","WMDT5","TOPRIGHT")
		Nx.Map.WMDT[7]:SetPoint("TOPLEFT","WMDT6","TOPRIGHT")
		Nx.Map.WMDT[8]:SetPoint("TOPLEFT","WMDT7","TOPRIGHT")
		Nx.Map.WMDT[9]:SetPoint("TOPLEFT","WMDT5","BOTTOMLEFT")
		Nx.Map.WMDT[10]:SetPoint("TOPLEFT","WMDT9","TOPRIGHT")
		Nx.Map.WMDT[11]:SetPoint("TOPLEFT","WMDT10","TOPRIGHT")
		Nx.Map.WMDT[12]:SetPoint("TOPLEFT","WMDT11","TOPRIGHT")
	end
	Nx.Map.WMDF:SetParent(Nx.Map:GetMap(1).Frm)
	Nx.Map.WMDF:SetFrameLevel(20)
	Nx.Map.WMDF:SetWidth(Nx.Map:GetMap(1).MapW)
	Nx.Map.WMDF:SetHeight(Nx.Map:GetMap(1).MapH)
	Nx.Map.WMDF:Show()
	local textures = Nx.Map:GetMapArtTextures(curId)
	for i=1, 12 do
		Nx.Map.WMDT[i]:SetWidth(Nx.Map.WMDF:GetWidth() / 3.9)
		Nx.Map.WMDT[i]:SetHeight(Nx.Map.WMDF:GetHeight() / 2.6)
		Nx.Map.WMDT[i]:SetTexture(textures[i])
	end
	Nx.Map.WMDF:SetAllPoints()
end
function Nx.Map:GetMapNameByID (mapId)
	if not mapId then
		mapId = Nx.Map:GetCurrentMapAreaID()
	end
	local mapInfo = Nx.Map:GetMapInfo(mapId)
	return mapInfo and mapInfo.name or nil
end
function Nx.Map:GetCurrentMapDungeonLevel()
	return 0
end
function Nx.Map:GetCurrentMapContinent()
	return GetCurrentMapContinent()
end
function Nx.Map:HideNewPlrFrame()
	if NewPlrFrm then NewPlrFrm:Hide() end
end
function Nx.Map.GetPlayerMapPosition (unit)
	local x, y = GetPlayerMapPosition(unit)
	if x == nil or y == nil then
		return 0, 0
	end
	return x, y
end
local zoneMapIDtoContinentMapID = {}
function Nx.Map:GetContinentMapID(uiMapID)
	if not uiMapID or uiMapID == 0 then return nil end
	local continentMapID = zoneMapIDtoContinentMapID[uiMapID]
	if continentMapID then
		return continentMapID
	end
	local mapInfo = Nx.Map:GetMapInfo(uiMapID)
	if not mapInfo or mapInfo.mapType == 0 or mapInfo.mapType == 1 then
		zoneMapIDtoContinentMapID[uiMapID] = nil
		return nil
	end
	if mapInfo.mapType == 2 then
		zoneMapIDtoContinentMapID[uiMapID] = mapInfo.mapID
		return mapInfo.mapID
	end
	local parentMapInfo = Nx.Map:GetMapInfo(mapInfo.parentMapID)
	if not parentMapInfo then
		zoneMapIDtoContinentMapID[uiMapID] = nil
		return nil
	else
		if parentMapInfo.mapType == 2 then
			zoneMapIDtoContinentMapID[uiMapID] = parentMapInfo.mapID
			return parentMapInfo.mapID
		else
			if not parentMapInfo.mapID or parentMapInfo.mapID == 0 or parentMapInfo.mapID == uiMapID or parentMapInfo.mapID == mapInfo.mapID then return nil end
			return Nx.Map:GetContinentMapID(parentMapInfo.mapID)
		end
	end
end
