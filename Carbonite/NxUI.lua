function Nx.Util_Wipe(t)
	if t then
		for k in pairs(t) do t[k] = nil end
	end
	return t
end
local L = Nx.L
local HideFramesOnEsc = {}
function Nx:UIInit()
	Nx.Font:Init()
	Nx.Window:Init()
	Nx.Button:Init()
	Nx.List:Init()
	Nx.ToolBar:Init()
end
function Nx.strpos (haystack, needle, offset)
  local i       = string.find (haystack, needle, (offset or 0), true)
  return (i ~= nil and i or false)
end
function Nx.prtStack (str)
	local s = debugstack (2, 3, 2)
	s = gsub (s, "Interface\\AddOns\\", "")
	Nx.prtD ("%s: %s", str, s)
end
function Nx.ArrayConcat(...)
	local t = {}
	for n = 1,select("#",...) do
		local arg = select(n,...)
		if type(arg)=="table" then
			for _,v in ipairs(arg) do
				v._type = n
				t[#t+1] = v
			end
		else
			t[#t+1] = arg
		end
	end
	return t
end
function Nx:prtSetChatFrame()
	Nx.prtChatFrm = DEFAULT_CHAT_FRAME
end
function Nx.prt (...)
	local args = {...}
	local i = 1
	function replace_placeholders(placeholder, item)
		i = i + 1
		if item ~= 's' and item ~= 'q' then
			if type(args[i]) == 'string' and string.match(args[i], '^[.0-9]+$') then
				return placeholder
			elseif type(args[i]) ~= 'number' then
				return '[not a number]'
			end
		end
		return placeholder
	end
	args[1] = string.gsub((args[1] or 'nil'), '(%%[0-9.]*([cdeEfgGioqsuxX]))', replace_placeholders)
	for n = 1, #args do
		if n > 1 then
			if type(args[n]) == 'boolean' or type(args[n]) == 'nil' then
				args[n] = tostring(args[n])
			end
		end
	end
	local f = Nx.prtChatFrm or DEFAULT_CHAT_FRAME
	f:AddMessage ("|cffff0000[" .. Nx.TXTBLUE..L["Carbonite"].."|cffff0000] |cffffffff".. format (unpack(args)), 1, 1, 1)
end
function Nx.prtD (...)
	if Nx.DebugOn then
		Nx.prt (...)
	end
end
function Nx.prtTable (msg, s)
	Nx.prt (msg.." Table: "..type (s))
	if type (s) == "table" then
		for k, v in pairs (s) do
			if type (v) ~= "table" then
				Nx.prtVar (" "..k, v)
			else
				Nx.prt (" "..k.." table")
			end
		end
	end
end
function Nx.prtVar (msg, v)
	local prt = Nx.prt
	if v == nil then
		prt (msg.." nil")
	elseif type (v) == "boolean" then
		prt (msg.." "..tostring (v))
	elseif type (v) == "number" then
		prt (format ("%s #%d (0x%x)", msg, v, v))
	elseif type (v) == "string" then
		local s = gsub (v, "%%", "%%%%")
		prt (msg.. " '" .. s .."'")
	elseif type (v) == "table" then
		Nx.prtTable (msg, v)
	else
		prt (msg.." ? "..tostring (v))
	end
end
function Nx.prtFrame (msg, frm)
	local prt = Nx.prt
	local parent = frm:GetParent()
	prt (msg..L[" Frame: %s Shown%d Vis%d P>%s"], frm:GetName() or "nil",
			frm:IsShown() or 0, frm:IsVisible() or 0, parent and parent:GetName() or "nil")
	prt (L[" EScale %f, Lvl %f"], frm:GetEffectiveScale(), frm:GetFrameLevel())
	prt (L[" LR %f, %f"], frm:GetLeft() or -999, frm:GetRight() or -999)
	prt (L[" BT %f, %f"], frm:GetBottom() or -999, frm:GetTop() or -999)
	local reg = { frm:GetRegions() }
	for n, o in ipairs (reg) do
		local str = ""
		if o:IsObjectType ("Texture") then
			str = o:GetTexture()
		end
		prt ("  %d %s: %s", n, o:GetObjectType(), str)
	end
end
function Nx.prtFrameChildren (msg, frm, lvl)
	local prt = Nx.prt
	lvl = lvl or 1
	if msg then
		prt (format ("FrameChildren (%s)", msg))
	end
	local pad = ""
	for n = 1, lvl do
		pad = pad.." "
	end
	local ch = { frm:GetChildren() }
	for n = 1, #ch do
		local c = ch[n]
		if c:IsObjectType ("Frame") then
			prt (L["%s#%d %s ID%s (%s) show%d l%d x%d y%d"], pad, n, c:GetName() or "nil",
				c:GetID() or "nil", c:GetObjectType(),
				c:IsShown() or 0, frm:GetFrameLevel(),
				c:GetLeft() or -99999, c:GetTop() or -99999
				)
			Nx.prtFrameChildren (nil, c, lvl + 1)
		end
	end
end
function Nx.Util_CapStr (str)
	return strupper (strsub (str, 1, 1)) .. strlower (strsub (str, 2))
end
function Nx.Util_tcountrecurse (t)
	local n = 0
	if t then
		for k, v in pairs (t) do
			n = n + 1
			if type (v) == "table" then
				n = n + Nx.Util_tcountrecurse (v)
			end
		end
	end
	return n
end
function Nx.Util_TCopyRecurse (t)
	local tc = {}
	for k, v in pairs (t) do
		if type (v) == "table" then
			tc[k] = Nx.Util_TCopyRecurse (v)
		else
			tc[k] = v
		end
	end
	return tc
end
function Nx.Util_t2strRecurse (t)
	local str = ""
	if t then
		str = "{"
		for k, v in pairs (t) do
			local kStr = k
			if type (k) == "string" then
				kStr = format ("\"%s\"", k)
			end
			if type (v) == "table" then
				str = str .. format ("[%s]=%s,", kStr, Nx.Util_t2strRecurse (v))
			elseif type (v) == "string" then
				str = str .. format ("[%s]=\"%s\",", kStr, v)
			else
				str = str .. format ("[%s]=%s,", kStr, v)
			end
		end
		str = str .. "}"
	end
	return str
end
function Nx.Util_str2rgba (colors)
	local arr = { Nx.Split("|",colors) }
	return tonumber(arr[1]), tonumber(arr[2]), tonumber(arr[3]), tonumber(arr[4])
end
function Nx.Util_str2rgb (colors)
	local arr = { Nx.Split("|",colors) }
	return tonumber(arr[1]), tonumber(arr[2]), tonumber(arr[3])
end
function Nx.Util_str2a (colors)
	local arr = { Nx.Split("|",colors) }
	return arr[4]
end
function Nx.Util_str2colstr (colors)
	local arr = { Nx.Split("|",colors) }
	return format ("|c%02x%02x%02x%02x",arr[4]*255,arr[1]*255,arr[2]*255,arr[3]*255)
end
function Nx.Util_coltrgb2colstr (colors)
	local t = {}
	for k, v in pairs (colors) do
		t[k] = format ("|cff%02x%02x%02x", v.r * 255, v.g * 255, v.b * 255)
	end
	return t
end
function Nx.Util_StepValue (value, target, step)
	if value < target then
		value = value + step
		if value > target then
			value = target
		end
	elseif value > target then
		value = value - step
		if value < target then
			value = target
		end
	end
	return value
end
function Nx.Util_IsMouseOver (frm)
	local x, y = GetCursorPosition()
	x = x / frm:GetEffectiveScale()
	local left = frm:GetLeft()
	local right = frm:GetRight()
	if x >= left and x <= right then
		y = y / frm:GetEffectiveScale()
		local top = frm:GetTop()
		local bottom = frm:GetBottom()
		if y >= bottom and y <= top then
			return x - left, y - bottom
		end
	end
end
function Nx.Util_GetMouseClampedXY (frm)
	local x, y = GetCursorPosition()
	x = x / frm:GetEffectiveScale()
	local left = frm:GetLeft()
	local right = frm:GetRight()
	x = max (x, left)
	x = min (x, right)
	y = y / frm:GetEffectiveScale()
	local top = frm:GetTop()
	local bottom = frm:GetBottom()
	y = max (y, bottom)
	y = min (y, top)
	return x - left, y - bottom
end
function Nx.Util_SnapToScreen (frm)
	local sw = GetScreenWidth()
	local sh = GetScreenHeight()
	local atPt, relTo, relPt, x, y = frm:GetPoint()
	local sc = frm:GetScale()
	local l = frm:GetLeft() * sc
	local r = frm:GetRight() * sc
	local t = frm:GetTop() * sc
	local b = frm:GetBottom() * sc
	local dist = 4
	if abs (l - 0) < dist then
		x = x - l / sc
	end
	if abs (r - sw) < dist then
		x = x - (r - sw) / sc
	end
	if MultiBarLeft:IsVisible() then
		local ml = MultiBarLeft:GetLeft()
		if abs (r - ml) < dist then
			x = x - (r - ml) / sc
		end
	end
	if MultiBarRight:IsVisible() then
		local ml = MultiBarRight:GetLeft()
		if abs (r - ml) < dist then
			x = x - (r - ml) / sc
		end
	end
	if abs (b - 0) < dist then
		y = y - b / sc
	end
	if abs (t - sh) < dist then
		y = y - (t - sh) / sc
	end
	frm:SetPoint (atPt, x, y)
	return nil
end
function Nx.Util_SetChildLevels (frm, lvl)
	if frm:GetNumChildren() > 0 then
		local ch = { frm:GetChildren() }
		for n, chf in pairs (ch) do
			chf:SetFrameLevel (lvl)
			if chf:GetNumChildren() > 0 then
				Nx.Util_SetChildLevels (chf, lvl + 1)
			end
		end
	end
end
function Nx.Util_GetTimeElapsedMinSecStr (seconds)
	return format ("%d:%02d", seconds / 60 % 60, seconds % 60)
end
function Nx.Util_NanToZero (somevar)
	if value == math.huge or somevar == -math.huge then return 0 end
	return (somevar ~= somevar and 0 or somevar)
end
function Nx:SetTooltipText (str)
	if string.byte (str) == 33 then
		local link, s = Nx.Split ("^", str)
		if not s or #s < 1 or IsAltKeyDown() then
			str = strsub (link, 2)
			return
		end
		str = s
	elseif string.byte (str) == 64 then
		str = "quest:" .. strsub (str, 2)
		return
	elseif string.byte (str) == 35 then
		str = strsub (str, 2)
		GameTooltip:SetHyperlink (str)
		GameTooltip_ShowCompareItem()
		return
	end
	local s1, s2 = strfind (str, "\n")
	if s1 then
		local t = { Nx.Split ("\n", str) }
		GameTooltip:SetText (t[1], 1, 1, 1, 1, true)
		tremove (t, 1)
		for _, line in ipairs (t) do
			local s1, s2 = Nx.Split ("\t", line)
			if s2 then
				GameTooltip:AddDoubleLine (s1, s2, 1, 1, 1, 1, 1, 1)
			else
				GameTooltip:AddLine (line, 1, 1, 1, true)
			end
		end
		GameTooltip:Show()
	else
		GameTooltip:SetText (str, 1, 1, 1, 1, true)
	end
end
function Nx:PlaySoundFile (file)
	if GetCVar ("Sound_EnableSFX") ~= "0" then
		PlaySoundFile (file)
	end
end
function Nx.Font:Init()
	self.Inited = true
	self.Fonts = {
		["Font.Small"] = { "GameFontNormalSmall", "GameFontNormalSmall", 10 },
		["Font.Medium"] = { "GameFontNormal", "GameFontNormal", 12 },
		["Font.Map"] = { "NxFontMap", "GameFontNormalSmall", 10 },
		["Font.MapLoc"] = { "NxFontMapLoc", "GameFontNormalSmall", 10 },
		["Font.Menu"] = { "NxFontMenu", "GameFontNormalSmall", 10 },
	}
	for name, v in pairs (self.Fonts) do
		v.Font = _G[v[2]]
		v.H = v[3]
	end
end
function Nx.Font:ModuleAdd (key, value)
	self.Fonts[key] = value
	value.Font = _G[value[2]]
	value.H = 11
end
function Nx.Font:GetObj (name)
	return self.Fonts[name].Font
end
function Nx.Font:GetH (name)
	return self.Fonts[name].H
end
local NxWinBackdrop = {
	["bgFile"] = "Interface\\Buttons\\White8x8",
	["edgeFile"] = "Interface\\Tooltips\\UI-Tooltip-Border",
	["tile"] = true,
	["tileSize"] = 9,
	["edgeSize"] = 9,
	["insets"] = { ["left"] = 1, ["right"] = 1, ["top"] = 1, ["bottom"] = 1 }
}
local NxWinBdCol = { .8, 1, 1, .8 }
local NxWinBgCol = { .125, .125, .125, .88 }
local NxWinFixedBgCol = { .5, .5, .5, .5 }
function Nx.Window:Init()
	local wd = Nx:GetData ("Win")
	self.Wins = {}
	self.BORDERW = 7
	self.BORDERH = 7
	self.Borders = {
		"TOPLEFT", "TOPRIGHT", 1, self.BORDERH, "WinBrH",
		"BOTTOMLEFT", "BOTTOMRIGHT", 1, self.BORDERH, "WinBrH",
		"TOPLEFT", "BOTTOMLEFT", self.BORDERW, 1, "WinBrV",
		"TOPRIGHT", "BOTTOMRIGHT", self.BORDERW, 1, "WinBrV",
	}
	self.SideNames = {
		"LEFT", "RIGHT", "", "TOP", "TOPLEFT", "TOPRIGHT", "",
		"BOTTOM", "BOTTOMLEFT", "BOTTOMRIGHT"
	}
	self.StrataNames = {
		"BACKGROUND", "LOW", "MEDIUM", "HIGH",
		["BACKGROUND"] = 1, ["LOW"] = 2, ["MEDIUM"] = 3, ["HIGH"] = 4,
	}
end
function Nx.Window:Create (name, minResizeW, minResizeH, secure, titleLines, borderType, hide, noButs)
	local c2rgba = Nx.Util_str2rgba
	local wd = Nx:GetData ("Win")
	local svdata = name and wd[name]
	if not svdata then
		svdata = {}
		if name then
			wd[name] = svdata
		end
		svdata["Hide"] = hide
		svdata["FI"] = 1
		svdata["FO"] = .75
		svdata["Lk"] = true
	end
	local win = {}
	setmetatable (win, self)
	self.__index = self
	win.SaveData = svdata
	if name then
		assert (self.Wins[win] == nil)
		self.Wins[win] = true
		win.Name = name
	end
	win.Secure = secure
	win.BorderW = self.BORDERW
	win.BorderH = self.BORDERH
	win.TitleLineH = 10
	win.TitleLines = titleLines or 1
	win.TitleH = win.TitleLines * win.TitleLineH + 2
	win.TopH = win.TitleH + win.BorderH
	win.ButW = 0
	win.Sizeable = true
	win.Border = true
	if borderType == false then
		win.Sizeable = false
		win.Border = false
	elseif borderType == 1 then
		win.Sizeable = false
	end
	win.MovSizing = false
	win.BackgndAlphaMin = .65
	win.BackgndAlphaDiff = .35
	win.BackgndFade = .01
	win.BackgndFadeTarget = 0
	win.BackgndFadeIn = svdata["FI"]
	win.BackgndFadeOut = svdata["FO"]
	win.ChildFrms = {}
	local f = CreateFrame ("Frame", name, UIParent)
	f:SetFrameStrata("BACKGROUND")
	f:SetToplevel(false)
	win.Frm = f
	f.NxWin = win
	f:SetMinResize (minResizeW or 100, minResizeH or 40)
	f:SetWidth (10)
	f:SetHeight (win.TitleH + 50)
	f:SetPoint ("TOPLEFT", 100, -100)
	f:SetMovable (true)
	f:SetResizable (true)
	f:SetScript("OnEvent", self.OnEvent)
	f:SetScript("OnMouseDown", self.OnMouseDown)
	f:SetScript("OnMouseUp", self.OnMouseUp)
	f:SetScript("OnMouseWheel", self.OnMouseWheel)
	f:SetScript("OnUpdate", self.OnUpdate)
	if not win.Border then
		local t = f:CreateTexture()
		t:SetTexture (c2rgba (".125|.125|.125|.75"))
		t:SetAllPoints (f)
		f.texture = t
	end
	win.TitleFStr = {}
	for n = 1, win.TitleLines do
--区域文字大小
		local fstr = f:CreateFontString()
		win.TitleFStr[n] = fstr
		fstr:SetFontObject ("GameFontNormalSmall")
		fstr:SetJustifyH ("LEFT")
		fstr:SetJustifyV ("MIDDLE")
		fstr:SetHeight (win.TitleLineH)
        fstr:SetFont ("Interface\\AddOns\\Fonts\\FZXHLJW.ttf", 11 , "OUTLINE")
	end
	win:SetTitleXOff (0)
	if win.Border then
		win:CreateBorders()
	end
	if not noButs then
		local y = win.Sizeable and -win.BorderH or -3
		local but = Nx.Button:Create (win.Frm, "Close", nil, nil, -win.BorderW, y, "TOPRIGHT", 12, 12, win.OnCloseBut, win)
		win.ButClose = but
		but.Frm:Hide()
		win.ButW = 15
	else
		win.NoButs = true
	end
	win.LayoutMode = false
	win:Lock (svdata["Lk"])
	win:Show (not svdata["Hide"])
	return win
end
function Nx.Window:CreateButtons (closer, maxer, miner)
	self.Closer = closer
	self.Maxer = maxer
	self.Miner = miner
	local x = self.BorderW -26.5
	if self.Closer then
		self.ButClose.Frm:Show()
	end
	local y = self.Sizeable and -self.BorderH
	if self.Sizeable and self.Maxer then
		self.ButMaxer = Nx.Button:Create (self.Frm, "Max", nil, nil, x, y, "TOPRIGHT", 12, 12, self.OnMaxBut, self)
	end
	if self.Miner then
		self.ButMiner = Nx.Button:Create (self.Frm, "Min", nil, nil, x, y, "TOPRIGHT", 12, 12, self.OnMinBut, self)
	end
	self.ButW = -x - self.BorderW
	self:Lock (self:IsLocked())
end
function Nx.Window:CreateBorders()
	local c2rgba = Nx.Util_str2rgba
	self.Frm:SetBackdrop (NxWinBackdrop)
end
function Nx.Window:SetBordersFade (fade)
	if self.Border then
		local col = NxWinBdCol
		self.Frm:SetBackdropBorderColor (col[1], col[2], col[3], col[4] * fade)
	end
end
function Nx.Window:Attach (childFrm, posX1, posX2, posY1, posY2, width, height)
	local f = self.Frm
	if not posX1 then
		posX1 = 0
		posX2 = 1
		posY1 = 0
		posY2 = 1
	end
	local child
	for i, ch in ipairs (self.ChildFrms) do
		if ch.Frm == childFrm then
			child = ch
			break
		end
	end
	if not child then
		child = {}
		tinsert (self.ChildFrms, child)
		child.Frm = childFrm
		childFrm:SetParent (f)
	end
	child.PosX1 = posX1
	child.PosX2 = posX2
	child.PosY1 = posY1
	child.PosY2 = posY2
	if width then
		child.ScaleW = width
		child.ScaleH = height
	end
	self:Adjust()
end
function Nx.Window:Detach (childFrm)
	Nx.prt (L["Detach %s"], #self.ChildFrms)
	for i, ch in ipairs (self.ChildFrms) do
		if ch.Frm == childFrm then
			tremove (self.ChildFrms, i)
			Nx.prt (L["Detach found %s"], #self.ChildFrms)
			break
		end
	end
end
function Nx.Window:Adjust (skipChildren)
	local f = self.Frm
	local w = f:GetWidth() - self.BorderW * 2
	local h = f:GetHeight() - self.TitleH - self.BorderH * 2
	for _, fstr in ipairs (self.TitleFStr) do
		fstr:SetWidth (w - self.ButW)
	end
	if not skipChildren then
		local x, y
		for n = 1, #self.ChildFrms do
			local child = self.ChildFrms[n]
			local cf = child.Frm
			if cf and not cf:IsProtected() then
				x = child.PosX1
				if x < 0 then
					x = w + x
				elseif x <= 1 then
					x = w * x
				end
				local x2 = child.PosX2
				if x2 < 0 then
					x2 = w + x2
				elseif x2 <= 1 then
					x2 = w * x2
				end
				y = child.PosY1
				if y <= -10000 then
					y = y + 10000
				elseif y < 0 then
					y = h + y
				elseif y <= 1 then
					y = h * y
				end
				local y2 = child.PosY2
				if y2 <= -10000 then
					y2 = y2 + 10000
				elseif y2 < 0 then
					y2 = h + y2
				elseif y2 <= 1 then
					y2 = h * y2
				end
				cf:SetPoint ("TOPLEFT", f, "TOPLEFT", x + self.BorderW, -y - self.TopH)
				local childW = x2 - x
				local childH = y2 - y
				if child.ScaleW then
					local sw = childW / child.ScaleW
					local sh = childH / child.ScaleH
					local scale = max (min (sw, sh), .001)
					cf:SetScale (scale)
					cf:SetPoint ("TOPLEFT", f, "TOPLEFT", (self.BorderW + w * child.PosX1) / scale, (-self.TopH - h * child.PosY1) / scale)
				else
					local inst = cf.NxInst
					if inst and inst.SetSize then
						inst:SetSize (childW, childH)
					else
						cf:SetWidth (childW)
						cf:SetHeight (childH)
					end
				end
				if cf.NxSetSize then
					cf:NxSetSize (childW, childH)
				end
			end
		end
	end
end
function Nx.Window:GetAttribute (winName, atName)
	local win = self:Find (winName)
	if win then
		if atName == "L" then
			return "B", win:IsLocked()
		elseif atName == "H" then
			return "B", not win:IsShown()
		end
	end
end
function Nx.Window:SetAttribute (winName, atName, value)
	local win = self:Find (winName)
	if win then
		if atName == "L" then
			win:Lock (value)
		elseif atName == "H" then
			win:Show (not value)
		end
	end
end
function Nx.Window:Show (show)
	local svdata = self.SaveData
	if show ~= false then
		self.Frm:Show()
		svdata["Hide"] = nil
	else
		if self.Frm:IsShown() then
			self.Frm:Hide()
		end
		svdata["Hide"] = true
	end
end
function Nx.Window:IsShown()
	local svdata = self.SaveData
	local vis = self.Frm:IsShown()
	if vis == nil then
		vis = false
	end
	return vis, not svdata["Hide"]
end
function Nx.Window:IsVisible()
	return self.Frm:IsVisible()
end
function Nx.Window:IsCombatHidden()
	if self.SaveData["HideC"] then
		return UnitAffectingCombat ("player")
	end
end
function Nx.Window:Lock (lock, fullLockout)
	self.Locked = lock
	self.Frm:EnableMouse (not lock)
	self.Frm:EnableMouseWheel (not lock)
	local svdata = self.SaveData
	svdata["Lk"] = lock or nil
	self:SetBordersFade (lock and 0 or self.BackgndFade)
	if self.ButClose then
		if lock then
			if self.Closer then
				self.ButClose:SetType ("CloseLock")
			else
				self.ButClose.Frm:Show()
				self.ButClose:SetType ("Lock")
			end
		else
			if self.Closer then
				self.ButClose:SetType ("Close")
			else
				self.ButClose.Frm:Hide()
			end
		end
		self.ButClose:Update()
	end
	if fullLockout then
		self.FullLock = lock
	end
end
function Nx.Window:IsLocked()
	return self.Locked
end
function Nx.Window:EnableMouse (on)
	self.FullLock = not on
	if self.MovSizing then
		self.OnMouseUp (self.Frm, "")
	end
	if self.ButClose then
		if on then
			self.ButClose.Frm:Show()
		else
			self.ButClose.Frm:Hide()
		end
	end
	if on then
		self:Lock (self.Locked)
	else
		self.Frm:EnableMouse (on)
		self.Frm:EnableMouseWheel (on)
	end
end
function Nx.Window:EnableMenu (on)
	self.MenuDisable = not on
end
function Nx.Window:GetTitleTextWidth()
	local w = 40
	for n = 1, self.TitleLines do
		local fstr = self.TitleFStr[n]
		fstr:SetWidth (0)
		w = max (self.TitleFStr[n]:GetStringWidth(), w)
	end
	return w
end
function Nx.Window:SetTitleLineH (height)
	self.TitleLineH = height
	self.TitleH = self.TitleLines * self.TitleLineH + 2
	self.TopH = self.TitleH + self.BorderH
	local fname = height <= 10 and "GameFontNormalSmall" or "GameFontNormal"
	for n = 1, self.TitleLines do
		local fstr = self.TitleFStr[n]
		fstr:SetFontObject (fname)
		fstr:SetHeight (height)
	end
end
function Nx.Window:SetTitleXOff (x, yo)
	yo = yo or 0
	for n = 1, self.TitleLines do
		local fstr = self.TitleFStr[n]
		local y = -self.BorderH - (n - 1) * self.TitleLineH - .4
		fstr:SetPoint ("TOPLEFT", self.BorderW + x, y - yo)
		fstr:SetPoint ("TOPRIGHT", self.Frm, "TOPRIGHT", -self.BorderW, y)
	end
end
function Nx.Window:SetTitle (text, line)
	line = line or 1
	if self.TitleFStr[line] then
		self.TitleFStr[line]:SetText (text)
	end
end
function Nx.Window:SetTitleColors (r, g, b, a)
	for n = 1, self.TitleLines do
		local fstr = self.TitleFStr[n]
		fstr:SetTextColor (r, g, b, a)
	end
end
function Nx.Window:SetTitleJustify (mode, line)
	line = line or 1
	self.TitleFStr[line]:SetJustifyH (mode)
end
function Nx.Window:GetBGAlpha()
	local m = self.BackgndAlphaMin
	return m, m + self.BackgndAlphaDiff
end
function Nx.Window:SetBGAlpha (min, max)
	self.BackgndAlphaMin = min
	self.BackgndAlphaDiff = max - min
	self.BackgndFade = self.BackgndFadeTarget + .0001
end
function Nx.Window:GetFade()
	return self.BackgndFade
end
function Nx.Window:SetBGColor (r, g, b, a)
	if self.Frm.texture then
		self.Frm.texture:SetTexture (r, g, b, a or 1)
	end
end
function Nx.Window:GetClientOffset()
	return self.BorderW, self.TitleH + self.BorderH
end
function Nx.Window:SetSizeable (on)
	self.Sizeable = on
end
function Nx.Window:GetSize()
	return self.Frm:GetWidth() - self.BorderW * 2,
			 self.Frm:GetHeight() - self.TitleH + self.BorderH * 2
end
function Nx.Window:SetSize (width, height, skipChildren)
	if UnitAffectingCombat("player") then
		return
	end
	self.Frm:SetWidth (width + self.BorderW * 2)
	self.Frm:SetHeight (height + self.TitleH + self.BorderH * 2)
	self:Adjust (skipChildren)
end
function Nx.Window:SetTotalSize (width, height, skipChildren)
	self.Frm:SetWidth (width)
	self.Frm:SetHeight (height)
	self:Adjust (skipChildren)
	self:RecordLayoutData()
end
function Nx.Window:SetPos (x, y)
	local f = self.Frm
	f:ClearAllPoints()
	f:SetPoint ("TOPLEFT", x, y)
	self:RecordLayoutData()
end
function Nx.Window:OffsetPos (xo, yo)
	local f = self.Frm
	local atPt, relTo, relPt, x, y = f:GetPoint()
	f:SetPoint (atPt, relTo, relPt, x + xo, y + yo)
	self:RecordLayoutData()
end
function Nx.Window:GetBorderSize()
	return self.BorderW, self.BorderH
end
function Nx.Window:SetBorderSize (w, h)
	self.BorderW = w
	self.BorderH = h
	self.TopH = self.TitleH + h
end
function Nx.Window:ResetLayout()
	local data = self.SaveData
	if data["_X"] then
		for k, v in pairs (data) do
			if k ~= "_X" then
				if strsub (k, -1) == "X" then
					local mode = strsub (k, 1, #k - 1)
					self:SetLayoutData (mode, data["_X"], data["_Y"], data["_W"], data["_H"], data["_L"], data["_A"], data["_S"])
					self:SetMaxSizeDefault()
				end
			end
		end
		self.LayoutMode = false
		self:SetLayoutMode()
	end
	self:Lock (false)
	if self.Name == "NxMap1" or self.Name == "NxQuestWatch" then
		self.Frm:Show()
		data["Hide"] = nil
	end
end
function Nx.Window:SetMaxSizeDefault()
	local sw = GetScreenWidth()
	local sh = GetScreenHeight()
	self:SetLayoutData ("Max", sw * .1, sh * .1, sw * .8, sh * .8, 2, "TOPLEFT")
end
function Nx.Window:GetLayoutMode()
	return self.LayoutMode
end
function Nx.Window:SwitchLayoutMode (mode)
	mode = mode or ""
	if self.LayoutMode ~= mode then
		if self.LayoutMode == "Max" then
			self.LayoutModeNormal = mode
		else
			self:SetLayoutMode (mode)
		end
	end
end
function Nx.Window:SetLayoutMode (mode)
	local data = self.SaveData
	if mode == 1 then
		mode = data["Mode"]
		if mode == "Min" then
			self:SetLayoutMode()
			self:SetMinimize (true)
			return
		end
	end
	if mode == "" then
		mode = nil
	end
	data["Mode"] = mode
	mode = mode or ""
	local f = self.Frm
	local oldMode = self.LayoutMode
	if oldMode then
		self:RecordLayoutData()
	end
	if self.ButMiner then
		if mode == "Min" then
			data["Min"] = true
			self.ButMiner:SetPressed (true)
		else
			data["Min"] = nil
			self.ButMiner:SetPressed (false)
		end
	end
	if self.ButMaxer then
		if mode == "Max" then
			self.ButMaxer:SetType ("MaxOn")
		else
			self.ButMaxer:SetType ("Max")
		end
		self.ButMaxer:Update()
	end
	self.LayoutMode = mode
	local sw = GetScreenWidth()
	local sh = GetScreenHeight()
	if mode == "Max" and not data["MaxX"] then
		self:SetMaxSizeDefault()
	end
	local x = data[mode.."X"]
	if not x then
		if mode == "Min" then
			self:SetLayoutData (mode, sw * .9, sh * .4, 1, 1)
		else
			self:SetLayoutData (mode, sw * .4, sh * .4, sw * .2, sh * .2)
		end
	else
		local w = data[mode.."W"]
		if w < 0 then
			w = sw * -w
		end
		local h = data[mode.."H"]
		if h < 0 then
			h = sh * -h
		end
		if x >= 999999 then
			x = (sw - w) * .5
		elseif x >= 300000 then
			local s = data[mode.."S"] or 1
			x = (sw * .5 + (x - 300000)) / s
		elseif x >= 200000 then
			local s = data[mode.."S"] or 1
			x = (sw * -.5 - (x - 200000)) / s
		elseif x > 100000 then
			x = sw - x + 100000 - self.BorderW
		elseif x < 0 and x > -1 then
			x = sw * -x
		end
		local y = data[mode.."Y"]
		if y >= 999999 then
			y = (sh - h) * .5
		elseif y < 0 and y > -1 then
			y = sh * -y
		end
		self:SetLayoutData (mode, x, y, w, h, false, data[mode.."A"], data[mode.."S"])
	end
	local aPt = data[mode.."A"] or "TOPLEFT"
	if aPt == "TOPLEFT" then
		if data[mode.."X"] > sw - 20 then
			data[mode.."X"] = sw - 20
		end
	end
	if aPt == "TOPRIGHT" or aPt == "RIGHT" or aPt == "BOTTOMRIGHT" then
		if data[mode.."X"] > 20 then
			data[mode.."X"] = 20
		end
	end
	self:SetFrmStrata (data[mode.."L"])
	f:ClearAllPoints()
	f:SetPoint (aPt, data[mode.."X"], -data[mode.."Y"])
	f:SetWidth (data[mode.."W"])
	f:SetHeight (data[mode.."H"])
	f:SetScale (data[mode.."S"] or 1)
	f:SetAlpha (data[mode.."T"] or 1)
	if mode == "Max" then
	end
	if mode == "Min" then
		f:SetWidth (125)
		f:SetHeight (28)
	end
	self:Adjust()
end
function Nx.Window:SetFrmStrata (layer)
	local svdata = self.SaveData
	svdata[self.LayoutMode.."L"] = layer
	self.Frm:SetFrameStrata ("BACKGROUND")
end
function Nx.Window:InitLayoutData (mode, x, y, w, h, layer, scale)
	local data = self.SaveData
	if w > 0 then
		w = w + self.BorderW
	end
	if h > 0 then
		h = h + self.BorderH + self.TitleH
	end
	local attach
	if scale then
		if x >= 300000 then
		elseif x >= 200000 then
			attach = "TOPRIGHT"
		end
	end
	if not mode then
		mode = ""
		self:SetLayoutData ("_", x, y, w, h, layer, attach, scale)
	end
	if not data[mode.."X"] then
		self:SetLayoutData (mode, x, y, w, h, layer, attach, scale)
	end
	if mode == "" then
		self:SetLayoutMode (1)
	end
end
function Nx.Window:SetLayoutData (mode, x, y, w, h, layer, attachPt, scale)
	if not Nx.Window.SaveDisabled then
		local data = self.SaveData
		if attachPt == "TOPLEFT" then
			attachPt = nil
		end
		data[mode.."A"] = attachPt
		data[mode.."X"] = x
		data[mode.."Y"] = y
		data[mode.."W"] = w
		data[mode.."H"] = h < 0 and h or max (h, 40)
		if layer ~= false then
			data[mode.."L"] = layer
		end
		data[mode.."S"] = scale ~= 1 and scale or nil
	end
end
function Nx.Window:RecordLayoutData()
	if self.LayoutMode then
		local f = self.Frm
		local atPt, relTo, relPt, x, y = f:GetPoint()
		local scale = f:GetScale()
		assert (atPt == relPt)
		if x < 0 and x >= -1 then
			x = 0
		end
		y = -y
		if y < 0 and y >= -1 then
			y = 0
		end
		local w = f:GetWidth()
		local data = self.SaveData
		if self.LayoutMode == "" then
			if self.Name == "NxMap1" and data["MaxW"] and w >= data["MaxW"] then
				return
			end
		elseif self.LayoutMode == "Max" then
			if self.Name == "NxMap1" and data["W"] and w <= data["W"] then
				return
			end
		end
		self:SetLayoutData (self.LayoutMode, x, y, f:GetWidth(), f:GetHeight(), false, atPt, scale)
	end
end
function Nx.Window:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.Window:RegisterHide()
	local function func (self)
		self.NxWin:Notify ("Hide")
	end
	self.Frm:SetScript("OnHide", func)
end
function Nx.Window:Notify (name, ...)
	if self.UserFunc then
		self.UserFunc (self.User, name, ...)
	end
end
function Nx.Window:ToggleSize()
	self:SetLayoutMode (self.LayoutModeNormal)
	self:Notify ("SizeNorm")
end
function Nx.Window:OnMinBut (but, id, click)
	self:SetMinimize (but:GetPressed())
	self.SaveData["Minimized"] = but:GetPressed()
end
function Nx.Window:ToggleMinimize()
	self:SetMinimize (not self.ButMiner:GetPressed())
end
function Nx.Window:SetMinimize (minOn)
	if self.ButMiner then
		if minOn then
			self.LayoutModeNormal = self.LayoutMode
			self:SetLayoutMode ("Min")
			self:Notify ("SizeMin")
		else
			self:SetLayoutMode (self.LayoutModeNormal)
			self:Notify ("SizeNorm")
		end
	end
end
function Nx.Window:IsSizeMax()
	return self.Sizeable and self.LayoutMode == "Max"
end
function Nx.Window:IsSizeMin()
	return self.ButMiner and self.ButMiner:GetPressed()
end
function Nx.Window:IsMovingOrSizing()
	return self.MovSizing
end
function Nx.Window:OnEvent (event, ...)
	local win = self.NxWin
	Nx.prt ("Win Event %s %s", win.Name, event)
	if win.Events and win.Events[event] then
		win.Events[event](win.User, event, ...)
	end
end
function Nx.Window:OnMouseDown (button)
	local this = self
	local win = this.NxWin
	local x, y = GetCursorPosition()
	x = x / this:GetEffectiveScale()
	y = y / this:GetEffectiveScale()
	ResetCursor()
	if win.Secure and UnitAffectingCombat("player") then
		return
	end
	if button == "LeftButton" then
		local side = win:IsOnWinUI (x, y)
		if win.Sizeable then
			if side > 0 then
				this:StartSizing (win.SideNames[side])
				win.MovSizing = true
			end
		end
		if not win.MovSizing and side == 0 then
			this:StartMoving()
			win.MovSizing = true
		end
		if win.MovSizing then
			SetCursor ("INSPECT_CURSOR")
			this:SetFrameStrata ("HIGH")
		end
	elseif button == "MiddleButton" then
		win:ToggleSize()
	elseif button == "RightButton" then
		if IsShiftKeyDown() and IsControlKeyDown() then
			win:ResetLayout()
		end
	end
end
function Nx.Window:IsOnWinUI (x, y)
	local f = self.Frm
	local top = f:GetTop()
	local bot = f:GetBottom()
	if self.Sizeable then
		local left = f:GetLeft()
		local rgt = f:GetRight()
		local bw = self.BorderW
		local bh = self.BorderH
		if x >= rgt - bw then
			if y >= top - bh then
				return 6
			elseif y <= bot + bh then
				return 10
			end
			return 2
		elseif x < left + bw then
			if y >= top - bh then
				return 5
			elseif y <= bot + bh then
				return 9
			end
			return 1
		elseif y <= bot + bh then
			return 8
		elseif y >= top - bh then
			return 4
		end
	else
		if y <= bot + self.BorderH then
			return 0
		end
	end
	if y >= top - self.TopH then
		return 0
	end
	return -1
end
function Nx.Window:OnMouseUp (button)
	local this = self
	local win = this.NxWin
	if win.MovSizing then
		this:StopMovingOrSizing()
		win.MovSizing = false
		if win.Secure and UnitAffectingCombat("player") then
			win.DeferredMouseUp = true
		else
			win:SetFrmStrata (win.SaveData[win.LayoutMode.."L"])
		end
		win:RecordLayoutData()
	end
	ResetCursor()
	win:Adjust()
end
function Nx.Window:OnMouseWheel (value)
	if not IsShiftKeyDown() then
		return
	end
	if not (IsControlKeyDown() or IsAltKeyDown()) then
		return
	end
	local this = self
	local win = this.NxWin
	local f = win.Frm
	value = value > 0 and 1 or -1
	local cx, cy = GetCursorPosition()
	cx = cx / UIParent:GetEffectiveScale()
	cy = GetScreenHeight() - cy / UIParent:GetEffectiveScale()
	local s = f:GetScale()
	local top = GetScreenHeight() - f:GetTop() * s
	local left = f:GetLeft() * s
	news = max (s + value * .025, .5)
	if IsAltKeyDown() then
		news = 1
	end
	local x = ((left - cx) * news / s + cx) / news
	local y = ((top - cy) * news / s + cy) / news
	f:SetScale (news)
	f:ClearAllPoints()
	f:SetPoint ("TOPLEFT", x, -y)
	win:Adjust()
	win:RecordLayoutData()
end
function Nx.Window:OnUpdate (elapsed)
	local this = self
	local win = this.NxWin
	local secureOk = not (win.Secure and UnitAffectingCombat("player"))
	if win.DeferredMouseUp and secureOk then
		win.DeferredMouseUp = nil
		win:SetFrmStrata (win.SaveData[win.LayoutMode.."L"])
	end
	if win.MovSizing and secureOk then
		if IsAltKeyDown() then
			Nx.Util_SnapToScreen (this)
		end
	end
	if win.CursorIsSet then
		win.CursorIsSet = false
		ResetCursor()
	end
	local x = not win.FullLock and Nx.Util_IsMouseOver (this)
	if x then
		if GetMouseFocus() == this then
			local x, y = GetCursorPosition()
			x = x / this:GetEffectiveScale()
			y = y / this:GetEffectiveScale()
			local side = win:IsOnWinUI (x, y)
			if side == 0 then
				SetCursor ("ITEM_CURSOR")
				win.CursorIsSet = true
			elseif side > 0 then
				SetCursor ("INTERACT_CURSOR")
				win.CursorIsSet = true
			end
		end
	end
	if (x or win.Sizing) and secureOk then
		win:Adjust()
		win.BackgndFadeTarget = win.BackgndFadeIn
	else
		win.BackgndFadeTarget = win.BackgndFadeOut
	end
	local fade = Nx.Util_StepValue (win.BackgndFade, win.BackgndFadeTarget, elapsed * 2)
	if fade ~= win.BackgndFade then
		if win.UserUpdateFade then
			win.UserUpdateFade (win.User, fade)
		end
		win.BackgndFade = fade
		local a = fade * win.BackgndAlphaDiff + win.BackgndAlphaMin
		if this.texture then
			this.texture:SetVertexColor (1, 1, 1, a)
		else
			local col = (not win.Sizeable and win.Border) and NxWinFixedBgCol or NxWinBgCol
			this:SetBackdropColor (col[1], col[2], col[3], col[4] * a)
		end
		if not win.Locked then
			win:SetBordersFade (fade)
		end
		if win.ButClose then
			win.ButClose.Frm:SetAlpha (fade * .9 + .1)
		end
		if win.ButMaxer then
			win.ButMaxer.Frm:SetAlpha (fade * .9 + .1)
		end
		if win.ButMiner then
			win.ButMiner.Frm:SetAlpha (fade * .9 + .1)
		end
		for n = 1, #win.ChildFrms do
			local child = win.ChildFrms[n]
			local cf = child.Frm
			local inst = cf.NxInst
			if inst and inst.SetFade then
				inst:SetFade (fade)
			else
				if cf.texture and not cf.NoBGFade then
					cf.texture:SetVertexColor (1, 1, 1, fade * .7 + .3)
				end
			end
		end
	end
end
function Nx.Window:OnCloseBut (but, id, click)
	if click == "LeftButton" and self.Closer then
		self:Show (false)
		self:RecordLayoutData()
		GameTooltip:Hide()
		self:Notify ("Close")
	else
		self:Lock (not self.Locked)
	end
end
function Nx.Window:OnMaxBut (but, id, click)
	if click == "LeftButton" then
		self:ToggleSize()
	end
end
Nx.Button.TypeData = {
	["AAItem"] = {
		Up = "$INV_Misc_QuestionMark",
		Dn = "$INV_Misc_QuestionMark",
		SizeUp = 16,
		SizeDn = 16,
	},
	["Chk"] = {
		Bool = true,
		Up = "Interface\\Buttons\\UI-CheckBox-Up",
		Dn = "Interface\\Buttons\\UI-CheckBox-Check",
	},
	["Close"] = {
		Up = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
		Dn = "Interface\\Buttons\\UI-GroupLoot-Pass-Down",
		Tip = L["Close/Menu"]
	},
	["CloseLock"] = {
		Up = "Interface\\Buttons\\LockButton-Locked-Up",
		Dn = "Interface\\Buttons\\LockButton-Locked-Down",
		Tip = L["Close/Unlock"]
	},
	["Color"] = {
		Tip = L["Pick Color"],
		SizeUp = 22,
		SizeDn = 22,
	},
	["Lock"] = {
		Up = "Interface\\Buttons\\LockButton-Locked-Up",
		Dn = "Interface\\Buttons\\LockButton-Locked-Down",
		Tip = L["Unlock"]
	},
	["Guide"] = {
		Bool = true,
		Up = "$INV_Misc_QuestionMark",
		Dn = "$INV_Misc_QuestionMark",
		SizeUp = 24,
		SizeDn = 28,
		AlphaUp = .7,
		AlphaDn = 1,
	},
	["Max"] = {
		Tip = L["Maximize"],
		Up = "Interface\\Buttons\\UI-PlusButton-Up",
		Dn = "Interface\\Buttons\\UI-PlusButton-Down",
		VRGBAUp = "1|1|1|1",
	},
	["MaxOn"] = {
		Tip = L["Restore"],
		Up = "Interface\\Buttons\\UI-PlusButton-Up",
		Dn = "Interface\\Buttons\\UI-PlusButton-Down",
		VRGBAUp = ".5|.5|1|1",
	},
	["Min"] = {
		Tip = L["Minimize"],
		Bool = true,
		Up = "Interface\\Buttons\\UI-MinusButton-Up",
		Dn = "Interface\\Buttons\\UI-PlusButton-Up",
		VRGBAUp = "1|1|1|.5",
		VRGBADn = ".62|.62|1|1",
	},
	["MapAutoScale"] = {
		Tip = L["Auto Scale"],
		Bool = true,
		Up = "Interface\\Buttons\\UI-CheckBox-Up",
		Dn = "Interface\\Buttons\\UI-CheckBox-Check",
	},
	["MapEvents"] = {
		Up = "$INV_Misc_Note_03",
		SizeUp = 22,
		SizeDn = 22,
	},
	["MapGuide"] = {
		Up = "$INV_Misc_QuestionMark",
		SizeUp = 22,
		SizeDn = 22,
	},
	["MapQGivers"] = {
		Up = "$INV_Misc_Note_02",
		SizeUp = 22,
		SizeDn = 22,
	},
	["MapZIn"] = {
		Up = "$Spell_ChargePositive",
		SizeUp = 22,
		SizeDn = 22,
	},
	["MapZOut"] = {
		Up = "$Spell_ChargeNegative",
		SizeUp = 22,
		SizeDn = 22,
	},
	["Opts"] = {
		Bool = true,
		Up = "Interface\\Buttons\\UI-CheckBox-Up",
		Dn = "Interface\\Buttons\\UI-CheckBox-Check",
		SizeUp = 22,
		SizeDn = 22,
	},
	["Scroll"] = {
		Scroll = true,
		Up = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up",
		Dn = "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Down",
		SizeUp = 14,
		SizeDn = 12,
	},
	["Tab"] = {
		Bool = true,
		Up = "0.15|0.15|0.25|0.85",
		Dn = "0.28|0.35|0.55|1",
	},
	["Toggle"] = {
		Bool = true,
		Up = "Interface\\Buttons\\UI-CheckBox-Up",
		Dn = "Interface\\Buttons\\UI-CheckBox-Check",
		SizeUp = 14,
		SizeDn = 14,
	},
	["Txt"] = {
		RGBUp = "604040",
		RGBDn = "503030",
	},
	["Txt64"] = {
		Up = "0.2|0.2|0.3|0.8",
		Dn = "0.3|0.3|0.5|1",
		RGBUp = "604040",
		RGBDn = "503030",
	},
	["Txt64B"] = {
		Bool = true,
		Up = "0.2|0.2|0.3|0.8",
		Dn = "0.3|0.3|0.5|1",
		VRGBAUp = "1|1|1|1",
		VRGBADn = "1|.373|.373|1",
	},
}
function Nx.Button:Init()
	local f = CreateFrame ("Frame", nil, UIParent)
	self.OverFrm = f
	f:SetFrameStrata ("BACKGROUND")
	f:Hide()
	local t = f:CreateTexture()
	t:SetTexture (Nx.Util_str2rgba ("0.06|0.06|0.250|1"))
	t:SetAllPoints (f)
	t:SetBlendMode ("ADD")
	f.texture = t
end
function Nx.Button:Create (parentFrm, typ, text, tip, bx, by, side, width, height, func, user, template)
	parentFrm = parentFrm or UIParent
	local but = {}
	setmetatable (but, self)
	self.__index = self
	but:SetUser (user, func)
	but.Type = self.TypeData[typ]
	assert (not typ or but.Type)
	local fType = template and "Button" or "Frame"
	local fname = text and ("NxBut" .. text)
	local f = CreateFrame (fType, fname, parentFrm, template)
	but.Frm = f
	f.NxBut = but
	but.Tip = tip
	f.NxTip = tip or (typ and self.TypeData[typ].Tip)
	side = side or "TOPLEFT"
	f:SetPoint (side, bx, by)
	f:SetWidth (width)
	f:SetHeight (height)
	f:SetScript("OnMouseDown", self.OnMouseDown)
	f:SetScript("OnMouseUp", self.OnMouseUp)
	f:SetScript("OnEnter", self.OnEnter)
	f:SetScript("OnLeave", self.OnLeave)
	f:EnableMouse (true)
	f:SetScript("OnUpdate", self.OnUpdate)
	local t = f:CreateTexture(nil, "ARTWORK")
	f.texture = t
	t:SetAllPoints (f)
	f:Show()
	if text then
		local fstr = f:CreateFontString()
		but.FStr = fstr
		fstr:SetFontObject ("GameFontNormalSmall")
		fstr:SetJustifyH ("CENTER")
		fstr:SetHeight (height)
		but:SetText (text, 0, 0)
		fstr:Show()
	end
	but:Update()
	if template then
		local reg = { f:GetRegions() }
		for n, o in ipairs (reg) do
			if o:IsObjectType ("Texture") and o ~= f.texture then
				o:Hide()
			end
		end
	end
	return but
end
function Nx.Button:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.Button:GetType()
	return self.Type
end
function Nx.Button:SetType (typ)
	self.Frm.NxTip = self.Tip or (typ and self.TypeData[typ].Tip)
	self.Type = self.TypeData[typ]
end
function Nx.Button:SetId (id)
	self.Id = id
end
function Nx.Button:GetPressed()
	return self.Pressed
end
function Nx.Button:SetPressed (down)
	self.Pressed = down
	self:Update()
end
function Nx.Button:GetState()
	return self.State
end
function Nx.Button:SetState (state)
	self.State = state
	self:Update()
end
function Nx.Button:SetText (text, x, y)
	local fstr = self.FStr
	if string.byte (text) ~= 124 then
		text = "|cffffbfaf" .. text
	end
	fstr:SetText (text)
	if x then
		fstr:SetPoint ("CENTER", x, y + 1)
	end
end
function Nx.Button:SetAlpha (a)
	self.Frm:SetAlpha (a)
end
function Nx.Button:SetTexture (tex)
	self.Tx = tex
end
function Nx.Button:SetPos (side, x, y)
	self.Frm:SetPoint (side, x, y)
end
function Nx.Button:SetSize (w, h)
	self.Frm:SetWidth (w)
	self.Frm:SetHeight (h)
end
function Nx.Button:OnMouseDown (button)
	local this = self
	local but = this.NxBut
	if button == "LeftButton" or button == "MiddleButton" then
		if but.Type.Bool then
			but.Pressed = not but.Pressed
			if but.UserFunc then
				but.UserFunc (but.User, but, but.Id, button)
			end
		elseif but.Type.States then
			but.State = but.State % but.Type.States + 1
			if but.UserFunc then
				but.UserFunc (but.User, but, but.Id, button)
			end
		else
			but.Pressed = true
		end
	end
	if but.Type.Scroll then
		local x, y = GetCursorPosition()
		but.ScrollingX = x / this:GetEffectiveScale()
		but.ScrollingY = y / this:GetEffectiveScale()
		but.Scrolling = true
		return
	elseif button == "RightButton" then
		if but.UserFunc then
			but.UserFunc (but.User, but, but.Id, button)
		end
	end
	but:Update()
end
function Nx.Button:OnMouseUp (button)
	local this = self
	local but = this.NxBut
	if button == "LeftButton" then
		if not (but.Type.Bool or but.Type.States or but.Type.Scroll) then
			but.Pressed = false
			if Nx.Util_IsMouseOver (but.Frm) then
				if but.UserFunc then
					but.UserFunc (but.User, but, but.Id, button)
				end
			end
		elseif but.Type.Scroll then
			but.Pressed = false
		end
	end
	but.Scrolling = false
	but:Update()
end
function Nx.Button:OnEnter (motion)
	local this = self
	local but = this.NxBut
	but.Over = true
	but:Update()
	local owner = this.NXTipFrm or this
	if GameTooltip:IsOwned (owner) then
		return
	end
	local tip = this.NxTip
	if tip then
		Nx.TooltipOwner = owner
		if this.NXTipFrm then
			GameTooltip:SetOwner (owner, "ANCHOR_TOPLEFT", 0, 0)
		else
			GameTooltip:SetOwner (owner, "ANCHOR_LEFT", 0, 5)
		end
		Nx:SetTooltipText (tip)
	end
end
function Nx.Button:OnLeave (motion)
	local this = self
	local but = this.NxBut
	but.Over = nil
	but:Update()
	if not this:IsVisible() then
		return
	end
	local owner = this.NXTipFrm or this
	if GameTooltip:IsOwned (owner) then
		GameTooltip:Hide()
	end
end
function Nx.Button:OnUpdate (elapsed)
	local this = self
	local but = this.NxBut
	if but.Scrolling then
		local cx, cy = GetCursorPosition()
		cx = cx / this:GetEffectiveScale()
		cy = cy / this:GetEffectiveScale()
		local x = cx - but.ScrollingX
		local y = but.ScrollingY - cy
		if x ~= 0 or y ~= 0 then
			but.ScrollingX = cx
			but.ScrollingY = cy
			if IsShiftKeyDown() then
				x = x * .1
				y = y * .1
			end
			if but.UserFunc then
				but.UserFunc (but.User, but, but.Id, "scroll", x, y)
			end
		end
	end
end
function Nx.Button:Update()
	local typ = self.Type
	if not typ then
		return
	end
	local f = self.Frm
	local tx = f.texture
	if self.State then
		local stateT = typ[self.State] or typ[1]
		local txName = self.Tx or stateT.Tx or typ.Tx
		if txName then
			if type (txName) == "string" and string.match (txName, "|") then
				tx:SetTexture (Nx.Util_str2rgba (txName))
				txName = nil
			elseif type (txName) == "string" then
				txName = gsub (txName, "%$", "Interface\\Icons\\")
			else
				tx:SetTexture (txName)
				txName = nil
			end
		end
		if txName then
			tx:SetTexture (txName)
		else
			local rgb = stateT.RGB
			if rgb then
				tx:SetTexture (Nx.Util_str2rgb (rgb))
			end
		end
		if stateT.Alpha then
			tx:SetVertexColor (1, 1, 1, stateT.Alpha)
		elseif stateT.VRGBA then
			tx:SetVertexColor (Nx.Util_str2rgba (stateT.VRGBA))
		end
		local sz = stateT.Size
		if sz then
			f:SetWidth (sz)
			f:SetHeight (sz)
		end
	else
		if self.Pressed then
			local txName = self.Tx or typ.Dn
			if txName then
				if type (txName) == "string" and string.match (txName, "|") then
					tx:SetTexture (Nx.Util_str2rgba (txName))
					txName = nil
				elseif type (txName) == "string" then
					txName = gsub (txName, "%$", "Interface\\Icons\\")
				else
					tx:SetTexture (txName)
					txName = nil
				end
			end
			if txName then
				tx:SetTexture (txName)
			else
				local rgb = typ.RGBDn
				if rgb then
					tx:SetTexture (Nx.Util_str2rgb (rgb))
				end
			end
			if typ.AlphaDn then
				tx:SetVertexColor (1, 1, 1, typ.AlphaDn)
			elseif typ.VRGBADn then
				tx:SetVertexColor (Nx.Util_str2rgba (typ.VRGBADn))
			end
			local sz = typ.SizeDn
			if sz then
				f:SetWidth (sz)
				f:SetHeight (sz)
			end
		else
			local txName = self.Tx or typ.Up
			if txName then
				if type (txName) == "string" and string.match (txName, "|") then
					tx:SetTexture (Nx.Util_str2rgba (txName))
					txName = nil
				elseif type (txName) == "string" then
					txName = gsub (txName, "%$", "Interface\\Icons\\")
				else
					tx:SetTexture (txName)
					txName = nil
				end
			end
			if txName then
				tx:SetTexture (txName)
				if typ.UpUV then
					local uv = typ.UpUV
					tx:SetTexCoord (uv[1], uv[2], uv[3], uv[4])
				end
			else
				local rgb = typ.RGBUp
				if rgb then
					tx:SetTexture (Nx.Util_str2rgb (rgb))
				end
			end
			if typ.AlphaUp then
				tx:SetVertexColor (1, 1, 1, typ.AlphaUp)
			elseif typ.VRGBAUp then
				tx:SetVertexColor (Nx.Util_str2rgba (typ.VRGBAUp))
			end
			local sz = typ.SizeUp
			if sz then
				f:SetWidth (sz)
				f:SetHeight (sz)
			end
		end
	end
	local of = Nx.Button.OverFrm
	if self.Over then
		of:SetPoint ("TOPLEFT", f, -1, 1)
		of:SetWidth (f:GetWidth() + 2)
		of:SetHeight (f:GetHeight() + 2)
		if self.Pressed then
			of.texture:SetTexture (Nx.Util_str2rgba (".188|.188|.5|1"))
		else
			of.texture:SetTexture (Nx.Util_str2rgba ("0.06|0.06|.250|1"))
		end
		of:SetParent (f)
		of:SetFrameLevel (f:GetFrameLevel() + 2)
		of:Show()
		Nx.Button.OverFrmOwn = f
	else
		if Nx.Button.OverFrmOwn == f then
			of:Hide()
		end
	end
	if typ.Dim then
		SetDesaturation (tx, not self.Pressed)
	end
end
function Nx.EditBox:Create (parentFrm, user, func, maxLetters)
	local box = {}
	setmetatable (box, self)
	self.__index = self
	box:SetUser (user, func)
	local f = CreateFrame ("EditBox", nil, parentFrm)
	box.Frm = f
	f.NxInst = box
	f:SetScript("OnEditFocusGained", self.OnEditFocusGained)
	f:SetScript("OnEditFocusLost", self.OnEditFocusLost)
	f:SetScript("OnTextChanged", self.OnTextChanged)
	f:SetScript("OnEnterPressed", self.OnEnterPressed)
	f:SetScript("OnEscapePressed", self.OnEscapePressed)
	f:SetFontObject ("GameFontNormalSmall")
	local t = f:CreateTexture()
	t:SetTexture (.1, .2, .3, 1)
	t:SetAllPoints (f)
	f.texture = t
	f:SetAutoFocus (false)
	f:ClearFocus()
	box.FilterDesc = L["Search: [click]"]
	box.FilterDescEsc = L["Search: %[click%]"]
	box.FilterStr = ""
	f:SetText (box.FilterDesc)
	f:SetMaxLetters (maxLetters)
	return box
end
function Nx.EditBox:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.EditBox:GetText()
	return self.FilterStr
end
function Nx.EditBox:OnEditFocusGained()
	local this = self
	local self = this.NxInst
	if self.FilterStr ~= "" then
		this:SetText (self.FilterStr)
	else
		this:SetText ("")
	end
end
function Nx.EditBox:OnEditFocusLost()
	local this = self
	local self = this.NxInst
	if self.FilterStr == "" then
		this:SetText (self.FilterDesc)
	end
end
function Nx.EditBox:OnTextChanged()
	local this = self
	local self = this.NxInst
	self.FilterStr = gsub (this:GetText(), self.FilterDescEsc, "")
	if self.UserFunc then
		self.UserFunc (self.User, self, "Changed")
	end
end
function Nx.EditBox:OnEnterPressed()
	self:ClearFocus()
end
function Nx.EditBox:OnEscapePressed()
	local this = self
	local self = this.NxInst
	self.FilterStr = ""
	this:ClearFocus()
end
function Nx.ShowDropDown(name, buildFn)
	local dd = _G[name]
	if not dd then
		dd = CreateFrame("Frame", name, UIParent, "UIDropDownMenuTemplate")
	end
	UIDropDownMenu_Initialize(dd, function(level)
		buildFn(level or UIDROPDOWNMENU_MENU_LEVEL or 1)
	end, "MENU")
	ToggleDropDownMenu(1, nil, dd, "cursor", 0, 0)
end
function Nx.AddDropDownItem(text, func, checked, level, disabled)
	local info = {}
	info.text = text
	info.func = func
	info.checked = checked
	info.disabled = disabled
	UIDropDownMenu_AddButton(info, level or 1)
end
function Nx.List:Init()
	local ldata = Nx:GetData ("List")
	self.SaveData = ldata
	self.Lists = {}
	local frms = {}
	self.Frms = frms
	self.FrmsUniqueI = 0
	local types = { "Color", "WatchItem" }
	for n, s in ipairs (types) do
		frms[s] = {}
	end
end
local visFrms = {}
function Nx.List:FreeFrames (list)
	local frms = self.Frms
	for n, f in ipairs (list.UsedFrms) do
		if not UnitAffectingCombat("player") then
			f:Hide()
		else
			tinsert(visFrms, f)
		end
		tinsert (frms[f.NXListFType], n, f)
	end
	if not UnitAffectingCombat("player") then
		for i, j in ipairs (visFrms) do
			j:Hide()
		end
		Nx.Util_Wipe(visFrms or {})
	end
	list.UsedFrms = Nx.Util_Wipe(list.UsedFrms or {})
end
function Nx.List:GetFrame (list, typ)
	local frms = self.Frms[typ]
	local f = tremove (frms, 1)
	if not f then
		self.FrmsUniqueI = self.FrmsUniqueI + 1
		if typ == "Color" then
			f = CreateFrame ("ColorSelect", nil, list.Frm)
		elseif typ == "WatchItem" then
			f = CreateFrame ("Button", "NxListFrms" .. self.FrmsUniqueI, list.Frm, "ItemButtonTemplate")
			f:SetScript ("OnClick", function(self)
				if self.ItemName then
					for bag = 0, 4 do
						for slot = 1, GetContainerNumSlots(bag) do
							local link = GetContainerItemLink(bag, slot)
							if link and strfind(link, self.ItemName, 1, true) then
								UseContainerItem(bag, slot)
								return
							end
						end
					end
				end
			end)
		end
		f.NXListFType = typ
	end
	f:Show()
	f:SetParent (list.Frm)
	tinsert (list.UsedFrms, f)
	return f
end
function Nx.List:NextUpdateFull()
	if self.Lists then
		for inst in pairs (self.Lists) do
			inst.SSW = nil
		end
	end
end
function Nx.List:SetCreateFont (font, baseLineH)
	self.CFont = font
	self.CBaseLineH = baseLineH
end
function Nx.List:Create (saveName, xpos, ypos, width, height, parentFrm, showAll, noHeader)
	if not self.CFont then
		self:SetCreateFont ("Font.Small")
	end
	local inst = {}
	setmetatable (inst, self)
	self.__index = self
	if saveName then
		local save = self.SaveData[saveName] or {}
		self.SaveData[saveName] = save
		inst.Save = save
		if save["ColW"] then
			inst.SaveColumnWidths = { Nx.Split ("^", save["ColW"]) }
		end
	end
	inst.Columns = {}
	inst.Strs = {}
	inst.Buts = {}
	inst.Font = self.CFont
	inst.FontObj = Nx.Font:GetObj (inst.Font)
	inst.LineHPad = 0
	inst.BaseLineH = self.CBaseLineH
	inst.Top = 1
	inst.Vis = 1
	inst.Selected = 1
	inst.ShowAll = showAll
	inst:SetMinSize()
	self.Lists[inst] = true
	inst.UsedFrms = {}
	local frm = CreateFrame ("Frame", nil, parentFrm)
	inst.Frm = frm
	frm.NxInst = inst
	frm:SetScript("OnMouseDown", self.OnMouseDown)
	frm:EnableMouse (true)
	frm:SetScript("OnMouseWheel", self.OnMouseWheel)
	frm:EnableMouseWheel (true)
	frm.texture = frm:CreateTexture()
	frm.texture:SetAllPoints (frm)
	frm.texture:SetTexture (0, 0, 0, .3)
	frm:SetPoint ("TOPLEFT", xpos, ypos)
	frm:Show()
	inst.HdrH = 0
	if not noHeader then
		inst.HdrH = 12
		local hfrm = CreateFrame ("Frame", nil, frm)
		inst.HdrFrm = hfrm
		hfrm.NxInst = inst
		hfrm:SetScript("OnMouseDown", self.OnHdrMouseDown)
		hfrm:EnableMouse (true)
		hfrm.texture = hfrm:CreateTexture()
		hfrm.texture:SetAllPoints (hfrm)
		hfrm.texture:SetTexture (.2, .2, .3, 1)
		hfrm:SetPoint ("TOPLEFT", 0, 0)
		hfrm:Show()
	end
	local sfrm = CreateFrame ("Frame", nil, frm)
	inst.SelFrm = sfrm
	sfrm.NxInst = inst
	sfrm.texture = sfrm:CreateTexture()
	sfrm.texture:SetAllPoints (sfrm)
	sfrm.texture:SetTexture (.4, .4, .5, .4)
	sfrm.texture:SetBlendMode ("Add")
	sfrm:Hide()
	if not showAll then
		inst.Slider = Nx.Slider:Create (frm, "V", 10, inst.HdrH)
		inst.Slider:SetUser (inst, self.OnSlider)
	end
	inst:Empty()
	inst:SetSize (width, height)
	self.CFont = nil
	return inst
end
function Nx.List:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.List:SetFade (fade)
	if not self.NoBGFade then
		self.Frm.texture:SetVertexColor (1, 1, 1, fade)
	end
	local hf = self.HdrFrm
	if hf then
		hf.texture:SetVertexColor (1, 1, 1, fade)
	end
	self.SelFrm:SetAlpha (fade)
	if self.Slider then
		self.Slider.Frm.texture:SetAlpha (fade * .6)
		self.Slider.ThumbFrm.texture:SetAlpha (fade * .9)
	end
end
function Nx.List:SetBGColor (r, g, b, a, noFade)
	if self.Frm.texture then
		self.Frm.texture:SetTexture (r, g, b, a or 1)
	end
	self.NoBGFade = noFade
end
function Nx.List:SetLineHeight (height, hdrH)
	self.LineHPad = height
	self.HdrH = hdrH or 12
	if self.Slider then
		self.Slider:SetTLOff (self.HdrH)
	end
	self:Update()
end
function Nx.List:GetLineH()
	return Nx.Font:GetH (self.Font) + self.LineHPad
end
function Nx.List:SetItemFrameScaleAlpha (scale, alpha)
	self.ItemFrameScale = scale
	self.ItemFrameAlpha = alpha
end
function Nx.List:Lock (lock)
	self.Frm:EnableMouse (not lock)
	self.Frm:EnableMouseWheel (not lock)
end
function Nx.List:FullUpdate()
	local w = self.SSW
	self.SSW = nil
	self:SetSize (w, self.SSH)
end
function Nx.List:SetMinSize (width, height)
	self.MinW = width or 2
	self.MinH = height or 1
end
function Nx.List:SetSize (width, height)
	if width == self.SSW and height == self.SSH then
		return
	end
	self.SSW = width
	self.SSH = height
	if not self.ShowAll then
		self:Resize (width, height)
	end
	self:Update()
end
function Nx.List:GetSize()
	return self.SSW, self.SSH
end
function Nx.List:Resize (width, height)
	local f = self.Frm
	if f:IsProtected() then
		return
	end
	local hdrH = self.HdrH
	local lineH = self:GetLineH()
	local padW = 1
	local padH = 0
	if self.ShowAll then
		height = self.Num * lineH + hdrH + padH * 2
		local last = self.Top + self.Vis - 1
		last = min (last, self.Num)
		local strNum = 1
		local cNum = 1
		width = padW * 2
		local offX = 0
		for k, column in ipairs (self.Columns) do
			local maxCW = column.Width
			for line = self.Top, last do
				if self.Offsets then
					offX = self.Offsets[line] or 0
				end
				maxCW = max (maxCW, self.Strs[strNum]:GetWidth() + offX)
				strNum = strNum + 1
			end
			strNum = strNum + (self.Vis * cNum - strNum + 1)
			width = width + maxCW
			cNum = cNum + 1
			self.SSW = width
			self.SSH = height
		end
	end
	width = max (self.MinW, width)
	height = max (self.MinH, height)
	f:SetWidth (width)
	f:SetHeight (height)
	local sfrm = self.SelFrm
	sfrm:SetWidth (width - 10)
	height = max (height - hdrH, 1)
	self.Vis = floor ((height - padH * 2) / lineH)
	self.Vis = max (self.Vis, 0)
	local hf = self.HdrFrm
	if hf then
		hf:SetWidth (width)
		hf:SetHeight (hdrH)
	end
	local x = 0
	local clipW = width - padW * 2
	for k, column in ipairs (self.Columns) do
		local colW = min (column.Width, clipW)
		column.ClipW = colW
		local hfstr = column.FStr
		if hfstr then
			hfstr:SetPoint ("TOPLEFT", padW + x, 0)
			hfstr:SetWidth (colW)
		end
		x = x + column.Width
		clipW = clipW - column.Width
	end
	self:CreateStrings()
	self:CreateButtons()
end
function Nx.List:CreateStrings()
	local f = self.Frm
	local hdrH = self.HdrH
	local lineH = self:GetLineH()
	local width = f:GetWidth()
	local padW = 1
	local padH = 0
	local x = 0
	local strNum = 1
	for k, column in ipairs (self.Columns) do
		local colW = column.ClipW
		local offX = 0
		local offY = 0
		for n = 1, self.Vis do
			local fstr = self.Strs[strNum]
			if not fstr then
				fstr = f:CreateFontString()
				self.Strs[strNum] = fstr
			end
			fstr:SetFontObject (column.FontObj)
			fstr:SetJustifyH (column.JustifyH)
			if self.Offsets then
				local line = self.Top + n - 1
				offX = self.Offsets[line] or 0
				offY = self.Offsets[-line] or 0
			end
			fstr:SetPoint ("TOPLEFT", padW + x + offX, -(n - 1) * lineH - hdrH - padH - offY)
			if not self.ShowAll then
				fstr:SetWidth (colW - offX)
			end
			fstr:SetHeight (lineH)
			fstr:Show()
			strNum = strNum + 1
		end
		x = x + column.Width
	end
	for n = strNum, #self.Strs do
		self.Strs[n]:Hide()
	end
end
function Nx.List:CreateButtons()
	local butNum = 1
	if self.ButData then
		local scale = self:GetLineH() / self.BaseLineH
		local f = self.Frm
		local offX = 0
		local offY = 0
		for n = 1, self.Vis do
			local but = self.Buts[butNum]
			if not but then
				but = Nx.Button:Create (f, nil, nil, nil, 0, 0, "CENTER", 14, 14, self.OnBut, self)
				self.Buts[butNum] = but
				but.Frm:SetFrameLevel (f:GetFrameLevel() + 1)
			end
			but.Frm:SetScale (scale)
			butNum = butNum + 1
		end
	end
	if self.Buts then
		for n = butNum, table.maxn (self.Buts) do
			if self.Buts[n] then
				self.Buts[n].Frm:Hide()
			end
		end
	end
end
function Nx.List:Update (showLast)
	if self.SortColumnId and not self.Sorted then
		self:Sort()
	end
	local lineH = self:GetLineH()
	local hdrH = self.HdrH
	if showLast then
		self:ShowLast()
	end
	if self.ShowAll then
		self:Resize (0, 0)
	end
	self.Top = min (self.Top, self.Num - self.Vis + 1)
	self.Top = max (self.Top, 1)
	self.Selected = min (self.Selected, self.Num)
	local last = self.Top + self.Vis - 1
	last = min (last, self.Num)
	if self.Offsets or #self.Strs < self.Vis then
		self:CreateStrings()
	end
	local strNum = 1
	local cNum = 1
	for k, column in ipairs (self.Columns) do
		for line = self.Top, last do
			local txt = column.Data[line]
			self.Strs[strNum]:SetText (txt)
			strNum = strNum + 1
		end
		for n = strNum, self.Vis * cNum do
			self.Strs[n]:SetText ("")
			strNum = strNum + 1
		end
		cNum = cNum + 1
	end
	for n = strNum, #self.Strs do
		self.Strs[n]:SetText ("")
	end
	if self.ShowAll then
		self:Resize (0, 0)
		local f = self.Frm
		local win = f:GetParent().NxWin
		if win then
			win:SetSize (f:GetWidth(), -7, true)
		end
	end
	if not self.ShowAll then
		self.Slider:Set (self.Top, 1, self.Num, self.Vis)
		self.Slider:Update()
	end
	if self.ButData then
		if not self.Buts or #self.Buts < self.Vis then
			self:CreateButtons()
		end
		local padW = 1
		local padH = 0
		local butNum = 1
		local f = self.Frm
		local offX = 0
		local offY = 0
		local adjY = hdrH + padH + lineH/2 + .5
		for n = 1, self.Vis do
			local line = self.Top + n - 1
			local but = self.Buts[butNum]
			local butType = self.ButData[line]
			if butType then
				if not but then
					Nx.prt (L["!BUT %s"], #self.Buts)
				end
				assert (but)
				but:SetType (butType)
				but:SetId (line)
				local butTx = self.ButData[line + 1000000]
				if butType == "Color" then
					local t = self.ButData[line + 8000000]
					butTx = t[self.ButData[line + 9000000]]
				end
				but:SetTexture (butTx)
				local butTip = self.ButData[line + 2000000]
				but.Frm.NxTip = butTip
				but.Frm.NXTipFrm = self.ButData[line + 3000000]
				but:SetPressed (self.ButData[-line])
				if self.Offsets then
					offX = self.Offsets[line] or 0
					offY = self.Offsets[-line] or 0
				end
				local scale = self:GetLineH() / self.BaseLineH
				local y = (-(n - 1) * lineH - adjY - offY) / scale
				but.Frm:SetPoint ("CENTER", f, "TOPLEFT", (padW + lineH/2 + offX) / scale, y)
				but.Frm:Show()
			elseif but then
				but.Frm:Hide()
			end
			butNum = butNum + 1
		end
		for n = butNum, #self.Buts do
			self.Buts[n].Frm:Hide()
		end
	elseif self.Buts then
		self:CreateButtons()
	end
	if self.FrmData then
		Nx.List:FreeFrames (self)
		local lfrm = self.Frm
		local offX = 3
		local offY = 3
		local adjY = hdrH + .5
		local doBind = true
		for n = 1, self.Vis do
			local line = self.Top + n - 1
			local data = self.FrmData[line]
			if data then
				local typ, v1, v2, v3 = Nx.Split ("~", data)
				if typ == "WatchItem" then
					local f = Nx.List:GetFrame (self, typ)
					f:ClearAllPoints()
					local scale = self.ItemFrameScale * .07 * lineH / 13
					f:SetPoint ("TOPRIGHT", lfrm, "TOPLEFT", offX, -(n - 1) * lineH / scale - adjY - offY)
					f:SetScale (scale)
					f:SetWidth (29)
					f:SetHeight (30)
					f:SetAlpha (tonumber(self.ItemFrameAlpha))
					local id = tonumber (v1)
					f:SetID (id)
					SetItemButtonTexture (f, v2)
					SetItemButtonCount (f, tonumber (v3))
					f:Show()
				end
			end
		end
	end
	local sfrm = self.SelFrm
	local selY = self.Selected - self.Top
	if selY < 0 or selY >= self.Vis then
		sfrm:Hide()
	else
		sfrm:SetHeight (lineH + 1)
		sfrm:SetPoint ("TOPLEFT", 0, -selY * lineH - self.HdrH)
		sfrm:Show()
	end
end
function Nx.List:SaveColumns()
	if self.Save then
		local str = ""
		local sep = ""
		for id, column in ipairs (self.Columns) do
			str = str .. sep .. column.Width
			sep = "^"
		end
		self.Save["ColW"] = str
	end
end
function Nx.List:ColumnAdd (name, columnId, width, justifyH, font)
	local colId = columnId or 1
	local w = width or 9999
	if self.SaveColumnWidths then
		w = tonumber (self.SaveColumnWidths[colId]) or w
	end
	local column = {}
	column.Name = name
	column.Width = w
	column.FontObj = Nx.Font:GetObj (font or self.Font)
	column.JustifyH = justifyH or "LEFT"
	column.Data = {}
	if self.HdrFrm then
		local fstr = self.HdrFrm:CreateFontString()
		column.FStr = fstr
		fstr:SetFontObject (self.FontObj)
		fstr:SetJustifyH (column.JustifyH)
		fstr:SetPoint ("TOPLEFT", 0, 0)
		if w >= 0 then
			fstr:SetWidth (w)
		end
		fstr:SetHeight (self.HdrH)
		fstr:SetText (name)
		fstr:SetTextColor (.8, .8, 1, 1)
		fstr:Show()
	end
	self.Columns[colId] = column
	self.SSW = nil
end
function Nx.List:ColumnSetWidth (columnId, width)
	local column = self.Columns[columnId]
	column.Width = width
end
function Nx.List:ColumnGetWidth (columnId)
	return self.Columns[columnId].Width
end
function Nx.List:ColumnSetName (columnId, name)
	local colId = columnId or 1
	local column = self.Columns[colId]
	column.Name = name
	local fstr = column.FStr
	if fstr then
		if self.SortColumnId == columnId then
			name = ">" .. name
		end
		fstr:SetText (name)
		fstr:SetTextColor (.8, .8, 1, 1)
		self.SSW = nil
	end
end
function Nx.List:ColumnHitTest (x)
	local colX = 0
	for id, column in ipairs (self.Columns) do
		if x >= colX and x < colX + column.Width then
			return id, column
		end
		colX = colX + column.Width
	end
end
function Nx.List:Empty()
	self.Num = 0
	self.Data = Nx.Util_Wipe(self.Data or {})
	for k, column in pairs (self.Columns) do
		column.Data = column.Data and Nx.Util_Wipe(column.Data)
	end
	if self.ButData then
		Nx.Util_Wipe(self.ButData)
	end
	if self.Offsets then
		Nx.Util_Wipe(self.Offsets)
	end
	if self.FrmData then
		Nx.Util_Wipe(self.FrmData)
	end
	Nx.List:FreeFrames (self)
	self.Sorted = false
end
function Nx.List:ColumnSort (columnId)
	self.Sorted = false
	if self.SortColumnId == columnId then
		self.SortColumnId = nil
	else
		self.SortColumnId = columnId
	end
	for id, column in pairs (self.Columns) do
		self:ColumnSetName (id, column.Name)
	end
end
function Nx.List:Sort()
	local column = self.Columns[self.SortColumnId]
	local cData = column.Data
	if not cData then
		return
	end
	self.Sorted = true
	local cNameData = self.Columns[2].Data
	local t = {}
	for n = 1, self.Num do
		local name = gsub (cNameData[n], "|cff......", "")
		t[n] = gsub (cData[n] or "", "|cff......", "") .. " " .. strsub (name, 1, 1) .. "~" .. n
	end
	sort (t)
	for n = 1, #t do
		local _, i = Nx.Split ("~", t[n])
		t[n] = tonumber (i)
	end
	local data = {}
	for n = 1, #t do
		data[n] = self.Data[t[n]]
	end
	self.Data = data
	for k, column in pairs (self.Columns) do
		if column.Data then
			local data = {}
			for n = 1, #t do
				data[n] = column.Data[t[n]]
			end
			column.Data = data
		end
	end
	if self.ButData then
		local data = {}
		for n = 1, #t do
			local i = t[n]
			data[n] = self.ButData[i]
			data[-n] = self.ButData[-i]
			data[n + 1000000] = self.ButData[i + 1000000]
			data[n + 2000000] = self.ButData[i + 2000000]
			data[n + 3000000] = self.ButData[i + 3000000]
			data[n + 8000000] = self.ButData[i + 8000000]
			data[n + 9000000] = self.ButData[i + 9000000]
		end
		self.ButData = data
	end
	if self.Offsets then
		local data = {}
		for n = 1, #t do
			data[n] = self.Offsets[t[n]]
		end
		self.Offsets = data
	end
end
function Nx.List:ItemAdd (userData)
	self.Num = self.Num + 1
	self.Data[self.Num] = userData
end
function Nx.List:ItemGetNum()
	return self.Num
end
function Nx.List:ItemSet (columnId, str, index)
	local i = index or self.Num
	local column = self.Columns[columnId]
	column.Data[i] = str
end
function Nx.List:ItemSetButton (typ, pressed, tex, tip, func)
	if not self.ButData then
		self.ButData = {}
	end
	local index = self.Num
	self.ButData[index] = typ
	self.ButData[-index] = pressed
	if tex then
		self.ButData[index + 1000000] = tex
	end
	if tip then
		self.ButData[index + 2000000] = tip
	end
	if func then
		self.ButData[index + 5000000] = func
	end
end
function Nx.List:ItemGetButtonTip (index)
	if self.ButData then
		return self.ButData[index + 2000000]
	end
end
function Nx.List:ItemSetButtonTip (tip, index, frm)
	if self.ButData then
		index = index or self.Num
		self.ButData[index + 2000000] = tip
		if frm then
			self.ButData[index + 3000000] = frm
		end
	end
end
function Nx.List:ItemSetFunc(func, index)
	if self.ButData then
		index = index or self.Num
		self.ButData[index + 5000000] = func
	end
end
function Nx.List:ItemGetFunc (index)
	if self.ButData then
		return self.ButData[index + 5000000]
	end
end
function Nx.List:ItemSetColorButton (table, key, hasAlpha)
	if not self.ButData then
		self.ButData = {}
	end
	local index = self.Num
	self.ButData[index] = "Color"
	self.ButData[index + 8000000] = table
	self.ButData[index + 9000000] = key
	if not hasAlpha then
		self.ButData[index + 10000000] = true
	end
end
function Nx.List:ItemSetFrame (typ)
	if not self.FrmData then
		self.FrmData = {}
	end
	self.FrmData[self.Num] = typ
end
function Nx.List:ItemSetOffset (offX, offY)
	if not self.Offsets then
		self.Offsets = {}
	end
	self.Offsets[self.Num] = offX
	self.Offsets[-self.Num] = offY
end
function Nx.List:ItemGetData (index)
	index = index or self.Selected
	return index and self.Data[index]
end
function Nx.List:ItemSetData (index, data)
	self.Data[index] = data
end
function Nx.List:ItemGetDataEx (index, num)
	index = index or self.Selected
	return index and self.Data[index + num * 10000000]
end
function Nx.List:ItemSetDataEx (index, data, num)
	self.Data[(index or self.Num) + num * 10000000] = data
end
function Nx.List:Select (index)
	assert (index >= 0 and index <= self.Num)
	self.Selected = index
	if index < self.Top then
		self.Top = max (index, 1)
	elseif index >= self.Top + self.Vis then
		self.Top = max (index - self.Vis + 1, 1)
	end
end
function Nx.List:GetSelected()
	return self.Selected
end
function Nx.List:SendUserSelect()
	if self.UserFunc then
		self.UserFunc (self.User, "select", self.Selected, 0)
	end
end
function Nx.List:ShowLast()
	self.Top = self.Num - self.Vis + 1
	self.Top = max (self.Top, 1)
end
function Nx.List:IsShowLast()
	local top = self.Num - self.Vis + 1
	top = max (top, 1)
	return self.Top == top
end
function Nx.List:OnHdrMouseDown (click)
	local this = self
	local x = Nx.Util_IsMouseOver (this)
	if x then
		local self = this.NxInst
		local id, column = self:ColumnHitTest (x)
		if id then
			if IsShiftKeyDown() then
				local add = click == "LeftButton" and 10 or -10
				column.Width = max (column.Width + add, 10)
				self:SaveColumns()
				self:FullUpdate()
			else
				if click == "LeftButton" then
					if id and self.UserFunc then
						self.UserFunc (self.User, "sort", 0, id)
					end
				else
					Nx.prt (L["shift left/right click to change size"])
				end
			end
		end
	end
end
Nx.List.ClickToName = {
	["LeftButton"] = "select",
	["MiddleButton"] = "mid",
	["RightButton"] = "menu",
	["Button4"] = "back",
}
function Nx.List:OnMouseDown (click)
	local this = self
	local inst = this.NxInst
	local x, y = Nx.Util_IsMouseOver (this)
	if x then
		y = this:GetHeight() - y
		if y >= inst.HdrH then
			y = floor ((y - inst.HdrH) / inst:GetLineH())
			inst.Selected = min (y + inst.Top, inst.Num)
			local id = inst:ColumnHitTest (x)
			if id and inst.UserFunc then
				inst.UserFunc (inst.User, Nx.List.ClickToName[click], inst.Selected, id)
			end
			inst:Update()
		end
	end
end
function Nx.List:OnMouseWheel (value)
	if IsShiftKeyDown() then
		value = value * 5
		if IsControlKeyDown() then
			value = value * 20
		end
	end
	local this = self
	local inst = this.NxInst
	inst.Top = inst.Top - value
	inst:Update()
end
function Nx.List:OnBut (but, id, click)
	if self.ButData[id] == "Color" then
		self:OpenColorDialog (id)
		return
	end
	self.ButData[-id] = but:GetPressed()
	if self.UserFunc then
		self.UserFunc (self.User, "button", id, self.ButData[-id], click, but)
	end
end
function Nx.List:OpenColorDialog (id)
	local f = ColorPickerFrame
	f:SetMovable (true)
	self.ColorId = id
	f.NXList = self
	f.NXTbl = self.ButData[id + 8000000]
	f.NXVName = self.ButData[id + 9000000]
	local hasAlpha = not self.ButData[id + 10000000]
	f["func"] = function()
			local f = ColorPickerFrame
			local r, g, b = f:GetColorRGB()
			local a = f["hasOpacity"] and (1 - OpacitySliderFrame:GetValue()) or 1
			f.NXTbl[f.NXVName] = floor (r * 255) * 0x1000000 + floor (g * 255) * 0x10000 + floor (b * 255) * 0x100 + floor (a * 255)
			local self = f.NXList
			self:Update()
			if self.UserFunc then
				self.UserFunc (self.User, "color", self.ColorId)
			end
		end
	f["hasOpacity"] = hasAlpha
	f["opacityFunc"] = f["func"]
	f["cancelFunc"] = function (old)
			f.NXTbl[f.NXVName] = old
			local self = f.NXList
			self:Update()
			if self.UserFunc then
				self.UserFunc (self.User, "color", self.ColorId)
			end
		end
	local col = f.NXTbl[f.NXVName]
	f["previousValues"] = col
	local r, g, b, a = Nx.Util_str2rgba (col)
	f:SetColorRGB (r, g, b)
	f["opacity"] = 1 - a
	ShowUIPanel (f)
end
function Nx.List:OnSlider (slider, pos)
	self.Top = floor (pos)
	self:Update()
end
function Nx.TabBar:GetHeight()
	return 22
end
function Nx.TabBar:Create (name, parentFrm, width, height)
	local c2rgba = Nx.Util_str2rgba
	parentFrm = parentFrm or UIParent
	local bar = {}
	setmetatable (bar, self)
	self.__index = self
	bar.Name = name
	bar.Tabs = {}
	local f = CreateFrame ("Frame", name, parentFrm)
	bar.Frm = f
	f.NxInst = bar
	f:SetWidth (width)
	f:SetHeight (height)
	f:SetPoint ("TOPLEFT", 100, -100)
	local t = f:CreateTexture()
	t:SetTexture (c2rgba ("0|0|0|.5"))
	t:SetAllPoints (f)
	f.texture = t
	f:Show()
	bar:CreateBorders()
	return bar
end
function Nx.TabBar:CreateBorders()
	local c2rgba = Nx.Util_str2rgba
	local f = CreateFrame ("Frame", nil, self.Frm)
	self.TopFrm = f
	f:SetPoint ("TOPLEFT", 0, 0)
	f:SetPoint ("TOPRIGHT", 0, 0)
	f:SetHeight (4)
	local t = f:CreateTexture()
	t:SetTexture (c2rgba (".313|.313|.313|1"))
	t:SetAllPoints (f)
	f.texture = t
	f:Show()
end
function Nx.TabBar:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.TabBar:AddTab (name, index, width, press, template, butId)
	local tab = {}
	self.Tabs[index] = tab
	tab.Name = name
	local w = width or 66
	local x = 1 + (index - 1) * (w + 2)
	tab.W = w
	local but = Nx.Button:Create (self.TopFrm, "Tab", name, nil, x, -1, "TOPLEFT", w, 20, self.OnBut, self, template)
	tab.But = but
	if butId then
		but.Frm:SetID (butId)
	end
	but:SetId (index)
	if press then
		but:SetPressed (true)
		local txt = "|cffffffff" .. name
		but:SetText (txt, 0, 2)
	end
end
function Nx.TabBar:Select (index, force)
	local selTab = self.Tabs[index]
	if not selTab then
		return
	end
	local but = selTab.But
	if not force and but:GetPressed() then
		return
	end
	local x = 1
	for i, tab in pairs (self.Tabs) do
		if i ~= index then
			tab.But:SetPressed (false)
			tab.But:SetText (tab.Name, 0, 0)
		end
		tab.But:SetPos ("TOPLEFT", x, -1)
		tab.But:SetSize (tab.W, 20)
		x = x + tab.W + 2
	end
	but:SetPressed (true)
	local txt = "|cffffffff" .. selTab.Name
	but:SetText (txt, 0, 2)
	if self.UserFunc then
		self.UserFunc (self.User, index)
	end
end
function Nx.TabBar:Enable (index, enable)
	local tab = self.Tabs[index]
	tab.But.Frm:EnableMouse (enable ~= false)
end
function Nx.TabBar:SetFade (fade)
	local f = self.Frm
	f.texture:SetVertexColor (1, 1, 1, fade * .5)
	local tf = self.TopFrm
	tf.texture:SetVertexColor (1, 1, 1, fade)
	for i, tab in pairs (self.Tabs) do
		local f = tab.But.Frm
		f.texture:SetVertexColor (1, 1, 1, fade)
	end
end
function Nx.TabBar:OnBut (but, id, click)
	if not but:GetPressed() then
		but:SetPressed (true)
		return
	end
	self:Select (id, true)
end
function Nx.ToolBar:Init()
	local data = Nx:GetDataToolBar()
	self.TBs = {}
	self.BORDERW = 5
	self.BORDERH = 5
	self.Borders = {
		"TOPLEFT", "TOPRIGHT", 1, self.BORDERH, "WinBrH",
		"BOTTOMLEFT", "BOTTOMRIGHT", 1, self.BORDERH, "WinBrH",
		"TOPLEFT", "BOTTOMLEFT", self.BORDERW, 1, "WinBrV",
		"TOPRIGHT", "BOTTOMRIGHT", self.BORDERW, 1, "WinBrV",
	}
end
function Nx.ToolBar:Create (name, parentFrm, size, alignR, alignB)
	local c2rgba = Nx.Util_str2rgba
	parentFrm = parentFrm or UIParent
	local data = Nx:GetDataToolBar()
	local svdata = data[name]
	if not svdata then
		svdata = {}
		data[name] = svdata
		svdata["Size"] = size
		svdata["Space"] = 1
		svdata["AlignR"] = alignR
		svdata["AlignB"] = alignB
	end
	local bar = {}
	setmetatable (bar, self)
	self.__index = self
	assert (self.TBs[bar] == nil)
	self.TBs[bar] = true
	bar.Name = name
	bar.Tools = {}
	bar.Size = size
	local f = nil
	local kids = { parentFrm:GetChildren() };
	for _, child in ipairs(kids) do
		if (child:GetName() == name) then
		  f = child
		end
	end
	if f == nil then
		f = CreateFrame ("Frame", name, parentFrm)
	end
	bar.Frm = f
	f.NxInst = bar
	f:SetWidth (size)
	f:SetHeight (10)
	f:SetPoint ("TOPRIGHT", 0, 0)
	f:Show()
	return bar
end
function Nx.ToolBar:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.ToolBar:AddCustomButton (typ, name, index, func, press)
	tinsert (Nx.BarData,{typ, name, func, press})
	local map = Nx.Map:GetMap (1)
	map:CreateToolBar()
end
function Nx.ToolBar:AddButton (typ, name, index, func, press)
	local tool = {}
	tinsert (self.Tools, tool)
	tool.Name = name
	tool.Func = func
	local but = Nx.Button:Create (self.Frm, typ, nil, name, 0, 0, "TOPLEFT", 1, 1, self.OnBut, self)
	tool.But = but
	but:SetId (func)
	but:SetPressed (press)
end
function Nx.ToolBar:OnBut (but, id, click, x, y)
	if click ~= "RightButton" then
		local func = id
		if func then
			func (self.User, but, click, x, y)
		end
	end
end
function Nx.ToolBar:Update()
	local data = Nx:GetDataToolBar()
	local svdata = data[self.Name]
	local f = self.Frm
	f:ClearAllPoints()
	local align = "TOPRIGHT"
	if not svdata["AlignR"] then
		align = "TOPLEFT"
		if svdata["AlignB"] then
			align = "BOTTOMLEFT"
		end
	else
		if svdata["AlignB"] then
			align = "BOTTOMRIGHT"
		end
	end
	f:SetPoint (align, 0, 0)
	local scale = svdata["Size"] / self.Size
	local space = (svdata["Space"] or 0) / scale
	local step = self.Size + space
	local xstep = step
	local ystep = 0
	if svdata["Vert"] then
		xstep = 0
		ystep = step
	end
	local xoff = 0
	local yoff = 0
	for n, tool in ipairs (self.Tools) do
		local but = tool.But
		if but then
			but:SetPos ("TOPLEFT", xoff, -yoff)
		end
		xoff = xoff + xstep
		yoff = yoff + ystep
	end
	if not svdata["Vert"] then
		xoff = xoff - space
	else
		yoff = yoff - space
	end
	f:SetWidth (max (xoff, self.Size))
	f:SetHeight (max (yoff, self.Size))
	f:SetScale (scale)
end
function Nx.ToolBar:SetFade (fade)
	self.Frm:SetAlpha (fade)
end
function Nx.ToolBar:SetLevels (level)
	self.Frm:SetFrameLevel (level)
	for n, tool in ipairs (self.Tools) do
		local but = tool.But
		if but then
			but.Frm:SetFrameLevel (level + 1)
		end
	end
end
function Nx.Slider:Create (parentFrm, typ, size, tlOff)
	local inst = {}
	setmetatable (inst, self)
	self.__index = self
	local w = size
	local h = size
	inst.TypeH = typ == "H"
	if inst.TypeH then
		w = 10
	else
		h = 10
	end
	local frm = CreateFrame ("Frame", nil, parentFrm)
	inst.Frm = frm
	frm.NxInst = inst
	frm:SetScript("OnUpdate", self.OnUpdate)
	frm:SetScript("OnMouseDown", self.OnMouseDown)
	frm:SetScript("OnMouseUp", self.OnMouseUp)
	frm:EnableMouse (true)
	frm:SetWidth (w)
	frm:SetHeight (h)
	frm.texture = frm:CreateTexture()
	frm.texture:SetAllPoints (frm)
	frm.texture:SetTexture (.3, .3, .4, .6)
	frm:SetPoint ("TOPRIGHT", parentFrm, "TOPRIGHT", 0, -tlOff)
	frm:SetPoint ("BOTTOMRIGHT", parentFrm, "BOTTOMRIGHT", 0, 0)
	frm:Show()
	local tfrm = CreateFrame ("Frame", nil, frm)
	inst.ThumbFrm = tfrm
	tfrm:SetWidth (w)
	tfrm:SetHeight (h)
	tfrm.texture = tfrm:CreateTexture()
	tfrm.texture:SetAllPoints (tfrm)
	tfrm.texture:SetTexture (.3, .3, .7, .9)
	tfrm:SetPoint ("TOPLEFT", 1, 1)
	tfrm:Show()
	inst:Set (0, 0, 9, 1)
	inst:Update()
	return inst
end
function Nx.Slider:SetUser (user, func)
	self.User = user
	self.UserFunc = func
end
function Nx.Slider:SetTLOff (tlOff)
	local par = self.Frm:GetParent()
	self.Frm:SetPoint ("TOPRIGHT", par, "TOPRIGHT", 0, -tlOff)
end
function Nx.Slider:Get()
	return self.Pos
end
function Nx.Slider:Set (pos, min, max, visSize)
	if min then
		self.Min = math.min (min, max)
		self.Max = math.max (min, max)
	end
	if visSize then
		self.VisSz = math.max (visSize, 1)
	end
	pos = math.max (pos, self.Min)
	pos = math.min (pos, self.Max - self.VisSz + 1)
	self.Pos = pos
end
function Nx.Util_c2rgb (colors)
	local r = tonumber (strsub (colors, 1, 2), 16) / 255
	local g = tonumber (strsub (colors, 3, 4), 16) / 255
	local b = tonumber (strsub (colors, 5, 6), 16) / 255
	return r, g, b
end
function Nx.Slider:OnMouseDown (button)
	local this = self
	local self = this.NxInst
	if button == "LeftButton" then
		local frm = self.Frm
		local x, y = Nx.Util_IsMouseOver (frm)
		if x and x >= 0 then
			local tfrm = self.ThumbFrm
			local tx, ty = Nx.Util_IsMouseOver (tfrm)
			if self.TypeH then
				local w = (frm:GetRight() or 0) - (frm:GetLeft() or 0)
				x = (x - 1) / (frm:GetWidth() - 2) * (self.Max - self.Min) + self.Min
				self:Set (x)
			else
				if tx then
					self.DragX = x
					self.DragY = y
					self.DragPos = self.Pos
				else
					local h = (frm:GetTop() or 0) - (frm:GetBottom() or 0)
					y = h - y
					local pos = self.Pos
					if y < -self.TPt then
						pos = pos - self.VisSz
					else
						pos = pos + self.VisSz
					end
					self:Set (pos)
				end
			end
			self:Update()
			if self.UserFunc then
				self.UserFunc (self.User, self, self.Pos)
			end
		end
	end
end
function Nx.Slider:OnMouseUp (button)
	local inst = self.NxInst
	inst.DragX = nil
end
function Nx.Slider:OnUpdate (elapsed)
	local this = self
	local self = this.NxInst
	self:Drag()
	if self.NeedUpdate then
		self.NeedUpdate = false
		self:DoUpdate()
	end
end
function Nx.Slider:Drag()
	if self.DragX then
		local frm = self.Frm
		local x, y = Nx.Util_GetMouseClampedXY (frm)
		if x then
			local tfrm = self.ThumbFrm
			if self.TypeH then
				local dx = self.DragX - x
			else
				local dy = self.DragY - y
				local h = (frm:GetTop() or 0) - (frm:GetBottom() or 0)
				y = h - y
				if dy ~= 0 then
					local i = dy / h * (self.Max - self.Min + 1)
					self:Set (self.DragPos + i)
					self:Update()
					if self.UserFunc then
						self.UserFunc (self.User, self, self.Pos)
					end
				end
			end
		else
		end
	end
end
function Nx.Slider:Update()
	self.NeedUpdate = true
end
function Nx.Slider:DoUpdate()
	local frm = self.Frm
	local tfrm = self.ThumbFrm
	local range = self.Max - self.Min + 1
	local per = (self.Pos - self.Min) / (max (range - self.VisSz, 1))
	if self.TypeH then
		local w = (frm:GetRight() or 0) - (frm:GetLeft() or 0)
		tfrm:SetPoint ("TOPLEFT", per * w, 0)
	else
		local h = (frm:GetTop() or 0) - (frm:GetBottom() or 0)
		local tper = min (self.VisSz / range, 1)
		if tper >= 1 or h < 6 then
			self.TPt = 0
			frm:SetAlpha (.3)
			tfrm:Hide()
		else
			frm:SetAlpha (1)
			tfrm:Show()
			local clip = 0
			local th = tper * h
			if th < 5 then
				clip = 5 - th
				th = 5
			end
			tfrm:SetHeight (th)
			h = h - tper * h
			self.TPt = -per * h
			tfrm:SetPoint ("TOPLEFT", 0, self.TPt)
		end
	end
end
