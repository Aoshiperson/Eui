local _G = getfenv(0)
Nx = Nx or {}
function Nx:EmbedEvents(obj)
	local ef = CreateFrame("Frame")
	obj._eventFrame = ef
	obj._eventHandlers = {}
	ef:SetScript("OnEvent", function(a1, a2, ...)
		local ev = (type(a1) == "table" and a2) or event
		local h = obj._eventHandlers[ev]
		if not h then return end
		local fn = type(h) == "string" and obj[h] or (type(h) == "function" and h or nil)
		if not fn then return end
		if type(a1) == "table" then
			fn(obj, ev, ...)
		else
			fn(obj, ev, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
		end
	end)
	function obj:RegisterEvent(ev, handler)
		self._eventHandlers[ev] = handler or ev
		self._eventFrame:RegisterEvent(ev)
	end
	function obj:UnregisterEvent(ev)
		self._eventHandlers[ev] = nil
		self._eventFrame:UnregisterEvent(ev)
	end
end
Nx:EmbedEvents(Nx)
Nx._timers = {}
Nx._timerFrame = CreateFrame("Frame")
Nx._timerFrame:SetScript("OnUpdate", function(_, elapsed)
	local _dt = elapsed or arg1
	local now = GetTime()
	for i = #Nx._timers, 1, -1 do
		local t = Nx._timers[i]
		if t.cancelled then
			tremove(Nx._timers, i)
		elseif now >= t.fireAt then
			if t.repeating then
				t.fireAt = now + t.delay
			else
				tremove(Nx._timers, i)
			end
			local fn = t.func
			if type(fn) == "string" then
				fn = Nx[fn]
			end
			if fn then
				fn(unpack(t.args, 1, t.nargs))
			end
		end
	end
end)
function Nx:ScheduleTimer(func, delay, ...)
	local t = {
		func = func,
		delay = delay or 0,
		fireAt = GetTime() + (delay or 0),
		repeating = false,
		args = { ... },
		nargs = select("#", ...),
	}
	tinsert(Nx._timers, t)
	return t
end
function Nx:ScheduleRepeatingTimer(func, delay, ...)
	local t = {
		func = func,
		delay = delay or 0.1,
		fireAt = GetTime() + (delay or 0.1),
		repeating = true,
		args = { ... },
		nargs = select("#", ...),
	}
	tinsert(Nx._timers, t)
	return t
end
function Nx:CancelTimer(handle)
	if type(handle) == "table" then
		handle.cancelled = true
	end
end
function Nx:TimeLeft(handle)
	if type(handle) == "table" and not handle.cancelled then
		local rem = handle.fireAt - GetTime()
		return rem > 0 and rem or 0
	end
	return 0
end
local L = Nx.L
NXTITLEFULL = L["Carbonite"]
Nx.TXTBLUE			= "|cffc0c0ff"
Nx.Tick = 0
Nx.Combat = {
	["KBs"] = 0,
	["Deaths"] = 0,
	["HKs"] = 0,
	["Honor"] = 0,
	["DamDone"] = 0,
	["HealDone"] = 0,
}
Nx.Font = {}
Nx.Window = {}
Nx.List = {}
Nx.Button = {}
Nx.EditBox = {}
Nx.Slider = {}
Nx.TabBar = {}
Nx.ToolBar = {}
Nx.Proc = {}
Nx.Opts = {
	Init = function() end,
	NXCmdReload = function() end,
	Reset = function() end,
	NXCmdMapToolBarUpdate = function()
		local m = Nx.Map and Nx.Map:GetMap(1)
		if m and m.UpdateToolBar then m:UpdateToolBar() end
	end,
	NXCmdUIChange = function() end,
}
Nx.Map = {}
Nx.Map.Guide = {
	Create = function() return Nx.Map.Guide end,
	Update = function() end,
	UpdateGatherFolders = function() end,
	ClearShowFolders = function() end,
	UpdateMapIcons = function() end,
	UpdateZonePOIIcons = function() end,
	OnMapUpdate = function() end,
	ClearAll = function() end,
	ToggleShow = function() end,
	UpdateVisitedVendors = function() end,
}
Nx.DebugOn = false
Nx.GroupMembers = {}
Nx.ModuleUpdateIcon = {}
Nx.FirstTry = true
Nx.Loaded = false
Nx.Initialized = false
Nx.PlayerFnd = false
Nx.ModQAction = ""
function Nx:OnInitialize()
	local ver = GetBuildInfo()
	local v1, v2, v3 = Nx.Split (".", ver)
	v1 = tonumber (v1) or 0
	v2 = tonumber (v2) or 0
	v3 = tonumber (v3) or 0
	ver = v1 * 10000 + v2 * 100 + v3
	Nx.V30 = true
	if ver < 10000 or ver >= 40003 then
		Nx.V403 = true
	end
	if ver > 10000 and ver < 50000 then
		Nx.NXVerOld = true
	end
	Nx.TooltipLastDiffNumLines = 0
end
function Nx:OnEnable()
end
function Nx:OnDisable()
end
function Nx.slashCommand(msg)
	Nx.Map:ToggleShow()
end
function Nx:NXOnLoad (frm)
	SlashCmdList["Carbonite"] = Nx.slashCommand
	SLASH_Carbonite1 = "/Carb"
	self.Frm = frm
	self.TimeLast = 0
	self.ClassColorStrs = Nx.Util_coltrgb2colstr (RAID_CLASS_COLORS)
	Nx:RegisterEvent ("ADDON_LOADED")
	Nx:RegisterEvent ("UNIT_NAME_UPDATE")
	Nx:RegisterEvent ("PLAYER_ENTERING_WORLD", "UNIT_NAME_UPDATE")
	Nx.CalendarDate = 0
end
function Nx:SetupEverything()
	if not Nx.FirstTry then
		return
	end
	Nx.FirstTry = false
	local fact = UnitFactionGroup ("player")
	Nx.PlFactionNum = strsub (fact, 1, 1) == "A" and 0 or 1
	Nx.AirshipType = Nx.PlFactionNum == 0 and "Airship Alliance" or "Airship Horde"
	Nx:InitGlobal()
	Nx:prtSetChatFrame()
	Nx:LocaleInit()
	Nx:InitEvents()
	Nx.Opts:Init()
	Nx:UIInit()
	Nx.Proc:Init()
	Nx.Map:Init()
	Nx.Map:Open()

	Nx.Initialized = true
	Nx:OnPlayer_login("PLAYER_LOGIN")
end
function Nx:ADDON_LOADED (event, arg1, ...)
	if not Nx._dbInitialized then
		Nx._dbInitialized = true
		Nx:OnInitialize()
	end
	Nx.Loaded = true
end
function Nx:UNIT_NAME_UPDATE (event, arg1, ...)
	Nx.PlayerFnd = true
end
function Nx:LocaleInit()
	local loc = GetLocale()
	Nx.Locale = loc
end
function Nx:InitEvents()
	Nx:RegisterEvent("PLAYER_LOGIN", "OnPlayer_login")
	Nx:RegisterEvent("UPDATE_MOUSEOVER_UNIT", "OnUpdate_mouseover_unit")
	Nx:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnZone_changed_new_area")
	Nx:RegisterEvent("PLAYER_LEVEL_UP", "OnPlayer_level_up")
	Nx:RegisterEvent("PARTY_MEMBERS_CHANGED", "OnParty_members_changed")
	Nx:RegisterEvent("RAID_ROSTER_UPDATE", "OnParty_members_changed")
	Nx:RegisterEvent("UPDATE_BATTLEFIELD_SCORE", "OnUpdate_battlefield_score")
end
function Nx:NXOnEvent (event, ...)
	local h = self.Events[event]
	if h then
		h (nil, event, ...)
	else
		assert (0)
	end
end
function Nx:OnPlayer_login (event, ...)
	Nx:OnParty_members_changed()
	Nx.BlizzChatFrame_DisplayTimePlayed = ChatFrame_DisplayTimePlayed
	ChatFrame_DisplayTimePlayed = function() end
end
function Nx:OnUpdate_mouseover_unit (event, ...)
	if Nx.Quest then
		Nx.Quest:TooltipProcess (true)
	end
end
function Nx:OnZone_changed_new_area (event)
end
function Nx:OnPlayer_level_up (event, arg1)
end
function Nx.OnParty_members_changed()
	local self = Nx
	local members = {}
	self.GroupMembers = members
	local memberCnt = MAX_PARTY_MEMBERS
	local unitName = "party"
	if GetNumRaidMembers() > 0 then
		memberCnt = MAX_RAID_MEMBERS
		unitName = "raid"
	end
	self.GroupType = unitName
	for n = 1, memberCnt do
		local unit = unitName .. n
		local name = UnitName (unit)
		if name then
			members[name] = n
		end
	end
	if Nx.Quest then
		Nx.Quest.OnParty_members_changed()
	end
end
function Nx:OnUpdate_battlefield_score (event)
	local plName = UnitName ("player")
	local scores = GetNumBattlefieldScores()
	local cb = Nx.Combat
	local show
	for n = 1, scores do
		local name, kbs, hks, deaths, honor, faction, race, class, classCap, damDone, healDone = GetBattlefieldScore (n)
		if name == plName then
			honor = floor (honor)
			local any = kbs + deaths + hks + honor
			if any > 0 and (cb.KBs ~= kbs or cb.Deaths ~= deaths or cb.HKs ~= hks or cb.Honor ~= honor) then
				cb.KBs = kbs
				cb.Deaths = deaths
				cb.HKs = hks
				cb.Honor = honor
				show = true
			end
			cb.DamDone = damDone
			cb.HealDone = healDone
			break
		end
	end
	if show then
		local kbrank = 1
		for n = 1, scores do
			local name, kbs = GetBattlefieldScore (n)
			if name ~= plName then
				if kbs > cb.KBs then
					kbrank = kbrank + 1
				end
			end
		end
		Nx.prt ("%s KB (#%d), %s " .. L["Deaths"] .. ", %s HK, %d " .. L["Bonus"], cb.KBs, kbrank, cb.Deaths, cb.HKs, cb.Honor)
	end
end
function Nx:NXOnUpdate (elapsed)
	if UnitAffectingCombat("player") and not Nx.Initialized and not Nx.CombatMessage then
		Nx.prt("You are in combat! Carbonite will resume loading when your safe.")
		Nx.CombatMessage = true
	end
	local Nx = Nx
	if Nx.Loaded and Nx.PlayerFnd and not Nx.Initialized and not UnitAffectingCombat("player") then
		Nx:SetupEverything()
		return
	end
	if not Nx.Loaded or not Nx.PlayerFnd or not Nx.Initialized then
		return
	end
	Nx.Tick = Nx.Tick + 1
	if Nx.LootOn then
		Nx:LootIt()
	end
	Nx.Proc:OnUpdate (elapsed)
	if not GameTooltip:IsVisible() then
		Nx.TooltipLastDiffText = nil
	end
	local s = GameTooltipTextLeft1:GetText()
	if s then
		if Nx.Tick % 4 == 1 and GameTooltipTextLeft1:IsVisible() and #s > 5 then
			if Nx.TooltipLastDiffText ~= s or Nx.TooltipLastDiffNumLines ~= GameTooltip:NumLines() then
				if Nx.Quest then
					Nx.Quest:TooltipProcess()
				end
			end
		end
		Nx.TooltipLastText = s
	end
	if Nx.TooltipOwner then
		if not Nx.TooltipOwner:IsVisible() then
			if GameTooltip:IsOwned (Nx.TooltipOwner) then
				GameTooltip:Hide()
			end
			Nx.TooltipOwner = nil
		end
	end
	local combat = UnitAffectingCombat ("player")
	if Nx.InCombat ~= combat then
		Nx.InCombat = combat
	end
	Nx.Map:MainOnUpdate (elapsed)
	if Nx.Quest then
		Nx.Quest:OnUpdate (elapsed)
	end
	if Nx.Tick % 11 == 0 then
		Nx:RecordCharacter()
	end
end
function Nx:LootIt()
	local b = _G["GossipTitleButton1"]
	if b:IsVisible() then
		b:Click()
	end
end
function Nx:ShowMessage (msg, func1Txt, func1, func2Txt, func2)
	local pop = StaticPopupDialogs["NxMsg"]
	if not pop then
		pop = {
			["whileDead"] = 1,
			["hideOnEscape"] = 1,
			["timeout"] = 0,
		}
		StaticPopupDialogs["NxMsg"] = pop
	end
	pop["text"] = msg
	pop["button1"] = func1Txt
	pop["OnAccept"] = func1
	pop["button2"] = func2Txt
	pop["OnCancel"] = func2
	pop["OnShow"] = function (_this)
		local this = _this or _G.this
		this:SetFrameStrata("FULLSCREEN_DIALOG")
		this:SetFrameLevel(100)
	end
	StaticPopup_Show ("NxMsg")
end
function Nx:FindActiveChatFrameEditBox()
	return (ChatFrameEditBox and ChatFrameEditBox:IsVisible()) and ChatFrameEditBox or nil
end
function Nx:Time()
	local tm = time()
	if tm > self.TimeLast then
		self.TimeFrac = 0
	else
		self.TimeFrac = self.TimeFrac + 1
	end
	self.TimeLast = tm
	return tm * 100 + self.TimeFrac
end
function Nx:UnitIsPlusMob (target)
	local c = UnitClassification (target)
	return c == "elite" or c == "rareelite" or c == "worldboss"
end
function Nx:InitGlobal()
	Nx.Characters = Nx.Characters or {}
	Nx.WinSettings = Nx.WinSettings or {}
	Nx:InitCharacter()
end
function Nx:GetData (name, ch)
	ch = ch or Nx.CurCharacter
	if name == "Events" then
		return ch.E
	elseif name == "List" then
		return ch["L"]
	elseif name == "Quests" then
		return ch.Q
	elseif name == "Win" then
		return Nx.WinSettings
	end
end
function Nx:GetDataToolBar()
	return Nx.CurCharacter["TBar"]
end
function Nx:PackXY (x, y)
	x = max (0, min (100, x))
	y = max (0, min (100, y))
	return format ("%03x%03x", x * 40.9 + .5, y * 40.9 + .5)
end
function Nx:UnpackXY (xy)
	local x = tonumber (strsub (xy, 1, 3), 16) / 40.9
	local y = tonumber (strsub (xy, 4, 6), 16) / 40.9
	return x, y
end
function Nx:InitCharacter()
	local chars = Nx.Characters
	local fullName = self:GetRealmCharName()
	local ch = chars[fullName]
	if not ch then
		ch = { E = {} }
		chars[fullName] = ch
	end
	Nx.CurCharacter = ch
	ch["Opts"] = ch["Opts"] or {}
	ch["L"] = ch["L"] or {}
	if not ch["TBar"] then
		ch["TBar"] = {}
	end
	self:DeleteOldEvents()
	ch.NXLoggedOnNum = ch.NXLoggedOnNum or 0 + 1
	self:CalcRealmChars()
end
function Nx:GetRealmCharName()
	return GetRealmName() .. "." .. UnitName ("player")
end
function Nx:CalcRealmChars()
	local chars = Nx.Characters
	local realmName = GetRealmName()
	local fullName = realmName .. "." .. UnitName ("player")
	local t = {}
	for rc, v in pairs (chars) do
		if v ~= Nx.CurCharacter then
			local rname = Nx.Split (".", rc)
			if rname == realmName then
				tinsert (t, rc)
			end
		end
	end
	local connectedrealms = nil
	if connectedrealms then
		for i=1,#connectedrealms do
			for rc, v in pairs (chars) do
				if v ~= Nx.CurCharacter then
					local rname = Nx.Split (".", rc)
					if rname == connectedrealms[i] and connectedrealms[i] ~= realmName then
						tinsert (t, rc)
					end
				end
			end
		end
	end
	sort (t)
	tinsert (t, 1, fullName)
	self.RealmChars = t
	for cnum, rc in ipairs (self.RealmChars) do
		local ch = chars[rc]
		if ch then
			if ch["XP"] then
				ch["XPMax"] = ch["XPMax"] or 1
				ch["XPRest"] = ch["XPRest"] or 0
				ch["LXP"] = ch["LXP"] or 0
				ch["LXPMax"] = ch["LXPMax"] or 1
				ch["LXPRest"] = ch["LXPRest"] or 0
			end
			ch["TimePlayed"] = ch["TimePlayed"] or 0
		end
	end
end
function Nx:FindCharacter (name)
	for cnum, rc in ipairs (Nx.RealmChars) do
		local ch = Nx.Characters[rc]
		if ch then
			local rname, cname = Nx.Split (".", rc)
			if cname == name then
				return ch
			end
		end
	end
	return Nx.Characters[name]
end
function Nx:DeleteCharacter (name)
	for cnum, rc in ipairs (Nx.RealmChars) do
		local ch = Nx.Characters[rc]
		if ch then
			local rname, cname = Nx.Split (".", rc)
			if cname == name then
				Nx.Characters[rc] = nil
				return
			end
		end
	end
	Nx.Characters[name] = nil
end
function Nx:GetUnitClass()
	local _, cls = UnitClass ("player")
	cls = gsub (Nx.Util_CapStr (cls), L["Deathknight"], L["Death Knight"])
	return cls
end
function Nx:RecordCharacter()
	local ch = self.CurCharacter
	ch["Level"] = UnitLevel ("player")
	ch["Class"] = Nx:GetUnitClass()
end
function Nx:DeleteOldEvents()
	for rc, ch in pairs (Nx.Characters) do
		if not ch.E or ch.E["Info"] then
			ch.E = {}
		end
		self:DeleteOldEvent (ch.E, 60)
	end
end
function Nx:DeleteOldEvent (ev, maxE)
	if #ev > maxE then
		for n = 1, #ev - maxE do
			tremove (ev, 1)
		end
	end
end
function Nx:AddEvent (event, name, time, mapId, x, y, data)
	local ev = Nx.CurCharacter.E
	local s = Nx:PackXY (x, y)
	name = gsub (name, "^", "")
	s = format ("%s^%.0f^%d^%s^%s", event, time, mapId or 0, s, name)
	if data then
		s = s .. "^" .. data
	end
	tinsert (ev, s)
end
function Nx:UnpackEvent (evStr)
	local typ, tm, map, xy, text, data = Nx.Split ("^", evStr)
	tm = tonumber (tm)
	map = tonumber (map) or 0
	local x, y = Nx:UnpackXY (xy)
	return typ, tm, map, x, y, text, data
end
local TempTable = {}
function Nx.Split(d, p)
	if not p then
		return nil
	end
	if not string.find(p, d, 1, true) then
		return p
	end
	if #p <= 1 then return p end
	local key = d .. "\0" .. p
	if TempTable[key] then
		return unpack(TempTable[key], 1, #(TempTable[key]))
	else
		local Tossaway = {}
		local TempNum = 1
		while true do
			local l = string.find(p, d, TempNum, true)
			if l ~= nil then
				table.insert(Tossaway, string.sub(p, TempNum, l - 1))
				TempNum = l + #d
			else
				table.insert(Tossaway, string.sub(p, TempNum))
				break
			end
		end
		TempTable[key] = Tossaway
		return unpack(Tossaway)
	end
end
function Nx.Proc:Init()
	self.Procs = {}
	self.TimeLeft = 0
end
function Nx.Proc:New (user, func, delay)
	local p = {}
	tinsert (self.Procs, p)
	p.User = user
	p.Func = func
	p.Delay = delay or 1
end
function Nx.Proc:SetFunc (proc, func)
	proc.Func = func
end
function Nx.Proc:OnUpdate (elapsed)
	elapsed = min (elapsed, .2) * 60
	elapsed = elapsed + self.TimeLeft
	while elapsed >= 1 do
		elapsed = elapsed - 1
		local n = 1
		while 1 do
			local p = self.Procs[n]
			if not p then
				break
			end
			local d = p.Delay - 1
			if d <= 0 then
				d = p.Func (p.User, p) or 1
				if d < 0 then
					tremove (self.Procs, n)
					n = n - 1
				end
			end
			p.Delay = d
			n = n + 1
		end
	end
	self.TimeLeft = elapsed
end
