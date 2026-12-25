--[[
	Bongos.lua — Emberveil 极简硬编码版 (无持久化 / 无菜单 / Lua 5.1)
--]]

local _G = _G
local pairs, ipairs, pcall = pairs, ipairs, pcall
local fmod, max = math.fmod, math.max
local sfind, sgsub, sgmatch, supper = string.find, string.gsub, string.gmatch, string.upper

-- ============================================================================
-- 硬编码参数 (按需直接改这里即可)
-- ============================================================================
local BAR_SCALE      = 0.7
local BAR_SPACING    = 1
local BAG_SIZE       = 24
local RANGE_R, RANGE_G, RANGE_B = 1, 0.5, 0.5

local VISIBLE_BARS = {
	[1] = { x = 600, y = 180,  paging = true  }, -- 主动作条 (支持翻页与姿态切换)
	[6] = { x = 600, y = 148, paging = false }, -- 副动作条
}

-- ============================================================================
-- Emberveil 兼容垫片
-- ============================================================================
CURRENT_ACTIONBAR_PAGE = CURRENT_ACTIONBAR_PAGE or 1

if MultiActionBar_UpdateGrid then
	local orig = MultiActionBar_UpdateGrid
	MultiActionBar_UpdateGrid = function(barName) pcall(orig, barName) end
end
if MultiActionBar_ShowAllGrids then
	local orig = MultiActionBar_ShowAllGrids
	MultiActionBar_ShowAllGrids = function() pcall(orig) end
end

if ActionButton_ShowGrid then
	local orig = ActionButton_ShowGrid
	function ActionButton_ShowGrid(button)
		local btn = button or this
		if btn then btn.showgrid = btn.showgrid or 0 end
		return orig(button)
	end
end
if ActionButton_HideGrid then
	local orig = ActionButton_HideGrid
	function ActionButton_HideGrid(button)
		local btn = button or this
		if btn then btn.showgrid = btn.showgrid or 0 end
		return orig(button)
	end
end

-- ============================================================================
-- 按键绑定名称
-- ============================================================================
BINDING_HEADER_BGPAGE     = "Bongos Paging"
BINDING_HEADER_BACTIONBAR6 = "Bongos Actionbar 6"
BINDING_HEADER_BBARS      = "Bongos Bar Visibility"
BINDING_NAME_BBAGBAR_TOGGLE  = "Toggle BagBar"
BINDING_NAME_BongosPage7  = "Bongos Page 7"
BINDING_NAME_BongosPage8  = "Bongos Page 8"
BINDING_NAME_BongosPage9  = "Bongos Page 9"
BINDING_NAME_BongosPage10 = "Bongos Page 10"

-- ============================================================================
-- 隐藏暴雪原生动作条
-- ============================================================================
local function HideNativeButton(btn)
	if not btn then return end
	btn:ClearAllPoints()
	btn:UnregisterAllEvents()
	btn:Hide()
end

local function UnregisterNativeBars()
	if MainMenuBar then MainMenuBar:Hide(); MainMenuBar.Show = function() end end
	if ExhaustionTick then ExhaustionTick:UnregisterAllEvents() end
	if BonusActionBarFrame then
		BonusActionBarFrame:Hide()
		BonusActionBarFrame:UnregisterAllEvents()
		BonusActionBarFrame.Show = function() end
	end
	if ActionBarUpButton then ActionBarUpButton:UnregisterEvent("ACTIONBAR_PAGE_CHANGED") end

	for i = 1, 12 do
		local ab = _G["ActionButton" .. i]
		HideNativeButton(ab)
		if ab then ab.showgrid = nil; ab.flashing = nil; ab.flashtime = nil end
		HideNativeButton(_G["MultiBarBottomLeftButton" .. i])
		HideNativeButton(_G["MultiBarBottomRightButton" .. i])
		HideNativeButton(_G["MultiBarLeftButton" .. i])
		HideNativeButton(_G["MultiBarRightButton" .. i])
		HideNativeButton(_G["BonusActionButton" .. i])
	end

	MultiActionBar_ShowAllGrids = function() end
	MultiActionBar_HideAllGrids = function() end

	if ShapeshiftBarFrame then ShapeshiftBarFrame:UnregisterAllEvents() end
	if PetActionBarFrame then
		PetActionBarFrame:UnregisterAllEvents()
		PetActionBarFrame:Hide()
		PetActionBarFrame.showgrid = nil
		for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
			local pb = _G["PetActionButton" .. i]
			if pb then pb:UnregisterAllEvents() end
		end
	end
end

-- ============================================================================
-- 公共工具 (快捷键格式化 & Buff 检测)
-- ============================================================================
local function UpdateHotkeyText(button, hotkeyType)
	local key = GetBindingKey((hotkeyType or "ACTIONBUTTON") .. button:GetID())
	key = key and supper(GetBindingText(key, "KEY_")) or ""
	if key ~= "" then
		key = sgsub(key, " ", "")
		key = sgsub(key, "ALT%-", "A")
		key = sgsub(key, "CTRL%-", "C")
		key = sgsub(key, "SHIFT%-", "S")
		key = sgsub(key, "NUMPAD", "N")
		key = sgsub(key, "BACKSPACE", "BSpc")
		key = sgsub(key, "HOME", "Hm")
		key = sgsub(key, "END", "End")
		key = sgsub(key, "INSERT", "Ins")
		key = sgsub(key, "DELETE", "Del")
		key = sgsub(key, "MIDDLEMOUSE", "M3")
		key = sgsub(key, "MOUSEBUTTON4", "M4")
		key = sgsub(key, "MOUSEBUTTON5", "M5")
		key = sgsub(key, "MOUSEWHEELDOWN", "MwDn")
		key = sgsub(key, "MOUSEWHEELUP", "MwUp")
		key = sgsub(key, "PAGEDOWN", "PgDn")
		key = sgsub(key, "PAGEUP", "PgUp")
	end
	button.hotkey:SetText(key)
end

local function CreateBasicButton(id, name, parent, size)
	local button = CreateFrame("CheckButton", name, parent)
	button:SetID(id)
	button:SetHeight(size)
	button:SetWidth(size)

	local icon = button:CreateTexture(name .. "Icon", "BACKGROUND")
	icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	icon:SetAllPoints(button)
	button.icon = icon

	local normalTexture = button:CreateTexture(name .. "NormalTexture")
	normalTexture:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	normalTexture:SetHeight(1.833333333 * size)
	normalTexture:SetWidth(1.833333333 * size)
	normalTexture:SetPoint("CENTER", button, "CENTER", 0, -1)
	button:SetNormalTexture(normalTexture)
	button.normalTex = normalTexture

	button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")

    local checkedGlow = button:CreateTexture(name .. "CheckedGlow", "OVERLAY")
    checkedGlow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    checkedGlow:SetBlendMode("ADD")
    checkedGlow:SetAllPoints(button)
    checkedGlow:Hide()
    button.checkedGlow = checkedGlow

	local hotkey = button:CreateFontString(name .. "HotKey", "ARTWORK")
	hotkey:SetFontObject(NumberFontNormalSmallGray)
	hotkey:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, -2)
	hotkey:SetJustifyH("RIGHT")
	hotkey:SetWidth(size)
	hotkey:SetHeight(10)
	button.hotkey = hotkey

	local cooldown = CreateFrame("Model", name .. "Cooldown", button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(button)
	button.cooldown = cooldown

	return button
end

local buffTooltip = CreateFrame("GameTooltip", "BIsBuffActiveTooltip", UIParent, "GameTooltipTemplate")
buffTooltip:Hide()

local function IsBuffActive(buffname)
	buffTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	local i = 1
	while UnitBuff("player", i) do
		buffTooltip:ClearLines()
		buffTooltip:SetUnitBuff("player", i)
		if sfind(BIsBuffActiveTooltipTextLeft1:GetText() or "", buffname) then
			return true
		end
		i = i + 1
	end
	return false
end

-- ============================================================================
-- 动作条与按钮 (硬编码 Bar 1 & Bar 6)
-- ============================================================================
local showGrid = nil
local stanceOffset = 0
local bars = {}

local function GetPagedID(buttonID)
	local barID = buttonID <= 12 and 1 or (buttonID >= 61 and buttonID <= 72 and 6 or nil)
	if barID == 1 then
		if CURRENT_ACTIONBAR_PAGE > 1 then
			local id = fmod(buttonID + (CURRENT_ACTIONBAR_PAGE - 1) * 12, 120)
			return id == 0 and 120 or id
		end
		if stanceOffset ~= 0 then
			local id = fmod(buttonID + stanceOffset * 12, 120)
			return id == 0 and 120 or id
		end
	end
	return buttonID
end

local function ExtractSpellName(line)
	local _, _, spellName = sfind(line, 'CastSpellByName%(%s*%"([^"]+)%"%s*%)')
	if spellName then return spellName end
	_, _, spellName = sfind(line, '#showtooltip%s+([^;\r\n]+)')
	if spellName then
		spellName = sgsub(spellName, "%b[]", "")
		spellName = sgsub(spellName, "^%s*(.-)%s*$", "%1")
		if spellName ~= "" then return spellName end
	end
	return nil
end

local function FindSpellTexture(spellName)
	local i = 1
	while true do
		local name = GetSpellName(i, BOOKTYPE_SPELL)
		if not name then break end
		if name == spellName then return GetSpellTexture(i, BOOKTYPE_SPELL) end
		i = i + 1
	end
end

local function UpdateUsable(button)
	local pagedID = GetPagedID(button:GetID())
	local isUsable, notEnoughMana = IsUsableAction(pagedID)
	if isUsable then
		if IsActionInRange(pagedID) == 0 then
			button.icon:SetVertexColor(RANGE_R, RANGE_G, RANGE_B)
		else
			button.icon:SetVertexColor(1, 1, 1)
		end
	elseif notEnoughMana then
		button.icon:SetVertexColor(0.5, 0.5, 1)
	else
		button.icon:SetVertexColor(0.3, 0.3, 0.3)
	end
end

local function UpdateCooldown(button)
	local start, duration, enable = GetActionCooldown(GetPagedID(button:GetID()))
	CooldownFrame_SetTimer(button.cooldown, start, duration, enable)
end

local function UpdateState(button)
	local pagedID = GetPagedID(button:GetID())
	button:SetChecked(IsCurrentAction(pagedID) or IsAutoRepeatAction(pagedID))
end

local function UpdateFlash(button)
	local pagedID = GetPagedID(button:GetID())
	if (IsCurrentAction(pagedID) and IsAttackAction(pagedID)) or IsAutoRepeatAction(pagedID) then
		button.flashing = 1
		button.flashtime = 0
	else
		button.flashing = nil
		if button.flash then button.flash:Hide() end
	end
	UpdateState(button)
end

local function UpdateTooltip(button)
	if GetCVar("UberTooltips") == "1" then
		GameTooltip_SetDefaultAnchor(GameTooltip, button)
	else
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	end
	button.updateTooltip = GameTooltip:SetAction(GetPagedID(button:GetID())) and TOOLTIP_UPDATE_TIME or nil
end

local function UpdateButton(button)
	local pagedID = GetPagedID(button:GetID())
	local texture = GetActionTexture(pagedID)
	local macroName = GetActionText(pagedID)

	if macroName then
		local idx = GetMacroIndexByName(macroName)
		if idx and idx > 0 then
			local _, _, body = GetMacroInfo(idx)
			if body then
				for line in sgmatch(body, "[^\r\n]+") do
					local spell = ExtractSpellName(line)
					if spell then
						local spellTex = FindSpellTexture(spell)
						if spellTex then texture = spellTex; break end
					end
				end
			end
		end
	end

	if texture then
		button.icon:SetTexture(texture)
		button.icon:Show()
		button.rangeTimer = TOOLTIP_UPDATE_TIME
		button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
		if button.normalTex then button.normalTex:SetVertexColor(1, 1, 1, 1) end
	else
		button.icon:Hide()
		button.cooldown:Hide()
		button.rangeTimer = nil
		button.hotkey:SetVertexColor(0.6, 0.6, 0.6)
		button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot")
		if button.normalTex then button.normalTex:SetVertexColor(1, 1, 1, 0.4) end
	end

	button.count:SetText(IsConsumableAction(pagedID) and GetActionCount(pagedID) or "")

	if HasAction(pagedID) then
		button:Show()
		UpdateUsable(button)
		UpdateCooldown(button)
	elseif showGrid then
		button:Show()
		button.cooldown:Hide()
	else
		button:Hide()
	end

	UpdateFlash(button)
	if IsEquippedAction(pagedID) then button.border:Show() else button.border:Hide() end
	if GameTooltip:IsOwned(button) then UpdateTooltip(button) else button.updateTooltip = nil end
	button.name:SetText(macroName or "")
end

local function ForAllButtons(fn)
	for _, bar in pairs(bars) do
		for i = bar.startID, bar.startID + 11 do
			local btn = _G["BActionButton" .. i]
			if btn then fn(btn) end
		end
	end
end

local function UpdateBar(barID)
	local bar = bars[barID]
	if not bar then return end
	for i = bar.startID, bar.startID + 11 do
		local btn = _G["BActionButton" .. i]
		if btn then UpdateButton(btn) end
	end
end

local function Button_OnUpdate()
	if not this.icon:IsShown() then return end

	if this.flashing == 1 then
		this.flashtime = this.flashtime - arg1
		if this.flashtime <= 0 then
			local overtime = -this.flashtime
			if overtime >= ATTACK_BUTTON_FLASH_TIME then overtime = 0 end
			this.flashtime = ATTACK_BUTTON_FLASH_TIME - overtime
			if this.flash:IsShown() then this.flash:Hide() else this.flash:Show() end
		end
	end

	if this.rangeTimer then
		if this.rangeTimer < 0 then
			local pagedID = GetPagedID(this:GetID())
			if IsActionInRange(pagedID) == 0 then
				this.hotkey:SetVertexColor(1, 0.1, 0.1)
				if IsUsableAction(pagedID) then this.icon:SetVertexColor(RANGE_R, RANGE_G, RANGE_B) end
			else
				this.hotkey:SetVertexColor(0.6, 0.6, 0.6)
				if IsUsableAction(pagedID) then this.icon:SetVertexColor(1, 1, 1) end
			end
			this.rangeTimer = TOOLTIP_UPDATE_TIME
		else
			this.rangeTimer = this.rangeTimer - arg1
		end
	end

	if this.updateTooltip then
		this.updateTooltip = this.updateTooltip - arg1
		if this.updateTooltip <= 0 then
			if GameTooltip:IsOwned(this) then UpdateTooltip(this) else this.updateTooltip = nil end
		end
	end
end

local function CreateActionButton(id, parent)
	local name = "BActionButton" .. id
	local button = CreateFrame("CheckButton", name, parent, "ActionButtonTemplate")
	button:SetFrameStrata("BACKGROUND")
	button:SetFrameLevel(0)
	button:SetID(id)

	button.icon      = _G[name .. "Icon"]
	button.hotkey    = _G[name .. "HotKey"]
	button.name      = _G[name .. "Name"]
	button.count     = _G[name .. "Count"]
	button.cooldown  = _G[name .. "Cooldown"]
	button.flash     = _G[name .. "Flash"]
	button.normalTex = _G[name .. "NormalTexture"]
	button.border    = _G[name .. "Border"]

	button.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	button.border:SetVertexColor(0, 1, 0, 0.6)
	UpdateHotkeyText(button)

	button.flashing = 0
	button.flashtime = 0
	button:RegisterForDrag("LeftButton", "RightButton")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnUpdate", Button_OnUpdate)
	button:SetScript("OnClick", function()
		local pagedID = GetPagedID(this:GetID())
		if IsControlKeyDown() or showGrid then
			PickupAction(pagedID)
		else
			if MacroFrame_SaveMacro then MacroFrame_SaveMacro() end
			UseAction(pagedID, 0, (arg1 == "RightButton") and 1 or nil)
		end
		UpdateState(this)
	end)
	button:SetScript("OnDragStart", function()
		if IsControlKeyDown() or showGrid then
			PickupAction(GetPagedID(this:GetID()))
			UpdateState(this)
		end
	end)
	button:SetScript("OnReceiveDrag", function()
		PlaceAction(GetPagedID(this:GetID()))
		UpdateState(this)
	end)
	button:SetScript("OnEnter", function() UpdateTooltip(this) end)
	button:SetScript("OnLeave", function() this.updateTooltip = nil; GameTooltip:Hide() end)
	return button
end

-- Hook UseAction / ActionButtonUp / ActionButtonDown / PageUp / PageDown
local oUseAction = UseAction
UseAction = function(id, s, onSelf)
	if IsAltKeyDown() then
		oUseAction(id, s, 1)
		if SpellIsTargeting() then SpellTargetUnit("player") end
	else
		oUseAction(id, s, onSelf)
		if SpellIsTargeting() and onSelf then SpellTargetUnit("player") end
	end
end

ActionButtonUp = function(id, onSelf)
	if MacroFrame_SaveMacro then MacroFrame_SaveMacro() end
	local button = _G["BActionButton" .. id]
	local pagedID = GetPagedID(id)
	local locale = GetLocale()
	if locale == "zhTW" or locale == "zhCN" then
		if button and button:GetButtonState() == "PUSHED" then
			button:SetButtonState("NORMAL")
			button:SetChecked(IsCurrentAction(pagedID))
			UseAction(pagedID, 0, onSelf)
		end
	else
		if button and button:GetButtonState() == "PUSHED" then
			button:SetButtonState("NORMAL")
			button:SetChecked(IsCurrentAction(pagedID))
		end
		UseAction(pagedID, 0, onSelf)
	end
end

ActionButtonDown = function(id)
	local button = _G["BActionButton" .. id]
	if button and button:GetButtonState() == "NORMAL" then
		button:SetButtonState("PUSHED")
	end
end

ActionBar_PageUp = function()
	CURRENT_ACTIONBAR_PAGE = CURRENT_ACTIONBAR_PAGE + 1
	if CURRENT_ACTIONBAR_PAGE > 10 then CURRENT_ACTIONBAR_PAGE = 1 end
	ChangeActionBarPage()
end

ActionBar_PageDown = function()
	CURRENT_ACTIONBAR_PAGE = CURRENT_ACTIONBAR_PAGE - 1
	if CURRENT_ACTIONBAR_PAGE < 1 then CURRENT_ACTIONBAR_PAGE = 10 end
	ChangeActionBarPage()
end

-- ============================================================================
-- 辅助条初始化 (背包 / 钥匙链 / 姿态 / 宠物)
-- ============================================================================
local function InitBagBar()
	local bar = CreateFrame("Frame", "BBagBar", UIParent)
	bar:SetFrameStrata("BACKGROUND")
	bar:SetFrameLevel(0)
	bar:SetWidth(BAG_SIZE * 5)
	bar:SetHeight(BAG_SIZE)
	bar:SetPoint("BOTTOMRIGHT", UIParent)

	for i = 0, 3 do
		local slot = _G["CharacterBag" .. i .. "Slot"]
		if slot then
			slot:SetParent(bar)
			slot:SetFrameLevel(0)
			slot:ClearAllPoints()
			slot:SetWidth(BAG_SIZE); slot:SetHeight(BAG_SIZE)
			local nt = slot:GetNormalTexture(); if nt then nt:SetWidth(1); nt:SetHeight(1) end
			local ht = slot:GetHighlightTexture(); if ht then ht:SetWidth(1); ht:SetHeight(1) end
			local pt = slot:GetPushedTexture(); if pt then pt:SetWidth(1); pt:SetHeight(1) end
			slot:Show()
		end
	end
	if MainMenuBarBackpackButton then
		MainMenuBarBackpackButton:SetParent(bar)
		MainMenuBarBackpackButton:SetFrameLevel(0)
		MainMenuBarBackpackButton:ClearAllPoints()
		MainMenuBarBackpackButton:SetWidth(BAG_SIZE); MainMenuBarBackpackButton:SetHeight(BAG_SIZE)
		local mn = MainMenuBarBackpackButton:GetNormalTexture(); if mn then mn:SetWidth(BAG_SIZE); mn:SetHeight(BAG_SIZE) end
		local mh = MainMenuBarBackpackButton:GetHighlightTexture(); if mh then mh:SetWidth(BAG_SIZE); mh:SetHeight(BAG_SIZE) end
		local mp = MainMenuBarBackpackButton:GetPushedTexture(); if mp then mp:SetWidth(BAG_SIZE); mp:SetHeight(BAG_SIZE) end
		MainMenuBarBackpackButton:Show()
	end
	if CharacterBag3Slot then CharacterBag3Slot:SetPoint("TOPLEFT", bar) end
	for i = 0, 2 do
		local s = _G["CharacterBag" .. i .. "Slot"]
		if s then s:SetPoint("LEFT", "CharacterBag" .. (i + 1) .. "Slot", "RIGHT", 0, 0) end
	end
	if MainMenuBarBackpackButton and CharacterBag0Slot then
		MainMenuBarBackpackButton:SetPoint("LEFT", CharacterBag0Slot, "RIGHT", 0, 0)
	end
end

local function InitKeyBar()
	if not KeyRingButton then return end

	local bar = CreateFrame("Frame", "BKeyBar", UIParent)
	bar:Hide()

	KeyRingButton:SetParent(bar)
	KeyRingButton:ClearAllPoints()
	KeyRingButton:HookScript("OnShow", function(self)
		self:Hide()
	end)
	KeyRingButton:Hide()
end

local function InitClassBar()
	local bar = CreateFrame("Frame", "BClassBar", UIParent)
	bar:SetFrameStrata("BACKGROUND")
	bar:SetFrameLevel(0)
	bar:SetWidth(30); bar:SetHeight(30)
	bar:SetPoint("CENTER", UIParent, "CENTER", 250, 0)

	local function UpdateClassBar()
		if event == "UPDATE_BINDINGS" then
			for i = 1, GetNumShapeshiftForms() do
				local btn = _G["BClassBarButton" .. i]
				if btn then UpdateHotkeyText(btn, "SHAPESHIFTBUTTON") end
			end
			return
		end
		local numForms = GetNumShapeshiftForms()
		if numForms == 0 then return end
		bar:SetWidth(52 * numForms - 2)
		for i = 1, numForms do
			local btn = _G["BClassBarButton" .. i]
			if not btn then
				btn = CreateBasicButton(i, "BClassBarButton" .. i, bar, 30)
				if i == 1 then btn:SetPoint("TOPLEFT", bar)
				else btn:SetPoint("LEFT", "BClassBarButton" .. (i - 1), "RIGHT", 2, 0) end
				UpdateHotkeyText(btn, "SHAPESHIFTBUTTON")
				btn:SetScript("OnClick", function() this:SetChecked(not this:GetChecked()); CastShapeshiftForm(this:GetID()) end)
				btn:SetScript("OnEnter", function()
					if GetCVar("UberTooltips") == "1" then GameTooltip_SetDefaultAnchor(GameTooltip, this)
					else GameTooltip:SetOwner(this, "ANCHOR_RIGHT") end
					GameTooltip:SetShapeshift(this:GetID())
				end)
				btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
			end
			local texture, _, isActive, isCastable = GetShapeshiftFormInfo(i)
			btn:SetChecked(isActive)
			if isActive then btn.checkedGlow:Show() else btn.checkedGlow:Hide() end
			btn.icon:SetTexture(texture)
			btn.icon:SetVertexColor(isCastable and 1 or 0.4, isCastable and 1 or 0.4, isCastable and 1 or 0.4)
			if texture then btn.cooldown:Show() else btn.cooldown:Hide() end
			local start, duration, enable = GetShapeshiftFormCooldown(i)
			CooldownFrame_SetTimer(btn.cooldown, start, duration, enable)
		end
	end

	bar:SetScript("OnEvent", UpdateClassBar)
	for _, ev in ipairs({
		"UPDATE_SHAPESHIFT_FORMS", "ACTIONBAR_UPDATE_USABLE", "UPDATE_INVENTORY_ALERTS",
		"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "PLAYER_AURAS_CHANGED",
		"ACTIONBAR_PAGE_CHANGED", "UNIT_HEALTH", "UNIT_RAGE", "UNIT_FOCUS",
		"UNIT_ENERGY", "UPDATE_BINDINGS",
	}) do bar:RegisterEvent(ev) end
end

local function InitPetBar()
	local bar = CreateFrame("Frame", "BPetBar", UIParent)
	bar:SetFrameStrata("BACKGROUND")
	bar:SetFrameLevel(0)
	local numSlots = NUM_PET_ACTION_SLOTS or 10
	bar:SetWidth(33 * numSlots - 3); bar:SetHeight(30)
	bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 528)

	local petGrid = nil
	for i = 1, numSlots do
		local name = "BPetActionButton" .. i
		local btn = CreateBasicButton(i, name, bar, 30)
		if i == 1 then btn:SetPoint("TOPLEFT", bar)
		else btn:SetPoint("LEFT", "BPetActionButton" .. (i - 1), "RIGHT", 3, 0) end

		local autoCastable = btn:CreateTexture(name .. "AutoCastable", "OVERLAY")
		autoCastable:SetTexture("Interface\\Buttons\\UI-AutoCastableOverlay")
		autoCastable:SetWidth(58); autoCastable:SetHeight(58)
		autoCastable:SetPoint("CENTER", btn, "CENTER", 0, -1)
		autoCastable:Hide()
		btn.autoCastable = autoCastable

		local autoCast = CreateFrame("Model", name .. "AutoCast", btn)
		autoCast:SetModel("Interface\\Buttons\\UI-AutoCastButton.mdx")
		autoCast:SetScale(1.2)
		autoCast:SetSequence(0); autoCast:SetSequenceTime(0, 0)
		autoCast:SetPoint("TOPLEFT", btn, "TOPLEFT", -0.5, -1)
		autoCast:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0.5, -1.5)
		autoCast:Hide()
		btn.autoCast = autoCast

		UpdateHotkeyText(btn, "BONUSACTIONBUTTON")
		btn:RegisterForDrag("LeftButton", "RightButton")
		btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		btn:SetScript("OnClick", function()
			this:SetChecked(0)
			if IsControlKeyDown() or petGrid then PickupPetAction(this:GetID())
			elseif arg1 == "LeftButton" then CastPetAction(this:GetID())
			else TogglePetAutocast(this:GetID()) end
		end)
		btn:SetScript("OnDragStart", function()
			if IsControlKeyDown() or petGrid then this:SetChecked(0); PickupPetAction(this:GetID()) end
		end)
		btn:SetScript("OnReceiveDrag", function()
			if IsControlKeyDown() or petGrid then this:SetChecked(0); PickupPetAction(this:GetID()) end
		end)
		btn:SetScript("OnEnter", function() if PetActionButton_OnEnter then PetActionButton_OnEnter() end end)
		btn:SetScript("OnLeave", PetActionButton_OnLeave or function() GameTooltip:Hide() end)
	end

	bar:SetScript("OnEvent", function()
		if event == "UPDATE_BINDINGS" then
			for i = 1, numSlots do UpdateHotkeyText(_G["BPetActionButton" .. i], "BONUSACTIONBUTTON") end
			return
		end
		if not PetHasActionBar() then
			for i = 1, numSlots do _G["BPetActionButton" .. i]:Hide() end
			return
		end
		if event == "PET_BAR_UPDATE_COOLDOWN" then
			for i = 1, numSlots do
				local s, d, e = GetPetActionCooldown(i)
				CooldownFrame_SetTimer(_G["BPetActionButton" .. i].cooldown, s, d, e)
			end
		elseif event == "PET_BAR_SHOWGRID" then
			petGrid = 1
			for i = 1, numSlots do _G["BPetActionButton" .. i]:Show() end
		elseif event == "PET_BAR_HIDEGRID" then
			petGrid = nil
			for i = 1, numSlots do
				local btn = _G["BPetActionButton" .. i]
				if not GetPetActionInfo(i) then btn:Hide() end
			end
		elseif event == "PET_BAR_UPDATE" or ((event == "UNIT_FLAGS" or event == "UNIT_AURA") and arg1 == "pet") then
			for i = 1, numSlots do
				local btn = _G["BPetActionButton" .. i]
				local name, subtext, texture, isToken, isActive, autoCastAllowed, autoCastEnabled = GetPetActionInfo(i)
				btn.isToken = isToken; btn.tooltipSubtext = subtext; btn:SetChecked(isActive)
				if name then btn:Show() elseif not petGrid then btn:Hide() end
				if texture then
					SetDesaturation(btn.icon, not GetPetActionsUsable())
					btn.icon:Show()
					btn:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
				else
					btn.icon:Hide()
					btn:SetNormalTexture("Interface\\Buttons\\UI-Quickslot")
				end
				if not isToken then btn.icon:SetTexture(texture); btn.tooltipName = name
				else btn.icon:SetTexture(_G[texture]); btn.tooltipName = _G[name] end
				if autoCastAllowed then btn.autoCastable:Show() else btn.autoCastable:Hide() end
				if autoCastEnabled then btn.autoCast:Show() else btn.autoCast:Hide() end
			end
		end
	end)
	for _, ev in ipairs({
		"UNIT_FLAGS", "UNIT_AURA", "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN",
		"PET_BAR_SHOWGRID", "PET_BAR_HIDEGRID", "UPDATE_BINDINGS",
	}) do bar:RegisterEvent(ev) end
end

-- ============================================================================
-- Emberveil 翻页点击按钮 (SetBindingClick 支持 1 - 10 页)
-- ============================================================================
do
	local function GoToPage(page)
		return function()
			if CURRENT_ACTIONBAR_PAGE ~= page then
				CURRENT_ACTIONBAR_PAGE = page
				ChangeActionBarPage()
			end
		end
	end
	for page = 1, 10 do
		local btn = CreateFrame("Button", "BongosPage" .. page .. "Button", UIParent)
		btn:Hide()
		btn:SetScript("OnClick", GoToPage(page))
	end
end

-- ============================================================================
-- 主入口与事件循环
-- ============================================================================
local STANCE_OFFSET_MAP = {
	DRUID   = { [3] = 6, [6] = 7, [1] = 8, [5] = 9 },
	ROGUE   = { [1] = 6 },
	WARRIOR = { [1] = 6, [2] = 7, [3] = 8 },
	PRIEST  = { [1] = 6 },
}

local mainFrame = CreateFrame("Frame")
mainFrame:RegisterEvent("PLAYER_LOGIN")
mainFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

mainFrame:SetScript("OnEvent", function()
	if event == "PLAYER_ENTERING_WORLD" then
		UnregisterNativeBars()
		return
	end

	if event == "PLAYER_LOGIN" then
		mainFrame:UnregisterEvent("PLAYER_LOGIN")
		UnregisterNativeBars()

		-- 创建硬编码动作条 (Bar 1 & Bar 6)
		for barID, cfg in pairs(VISIBLE_BARS) do
			local startID = (barID - 1) * 12 + 1
			local bar = CreateFrame("Frame", "BActionBar" .. barID, UIParent)
			bar:SetFrameStrata("BACKGROUND")
			bar:SetFrameLevel(0)
			bar.startID = startID
			bar:SetScale(BAR_SCALE)
			bar:SetWidth((37 + BAR_SPACING) * 12 - BAR_SPACING)
			bar:SetHeight(36)
			bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cfg.x, cfg.y)

			for j = 0, 11 do
				local btn = CreateActionButton(startID + j, bar)
				btn:ClearAllPoints()
				if j == 0 then
					btn:SetPoint("TOPLEFT", bar)
				else
					btn:SetPoint("LEFT", "BActionButton" .. (startID + j - 1), "RIGHT", BAR_SPACING + 1, 0)
				end
			end
			-- 同步动作条高度为按钮实际高度 (兼容安卓端 ActionButtonTemplate 尺寸)
			local firstBtn = _G["BActionButton" .. startID]
			if firstBtn and firstBtn:GetHeight() then
				bar:SetHeight(firstBtn:GetHeight())
			end
			bars[barID] = bar
			UpdateBar(barID)
		end

		-- 副动作条紧贴主动作条下方
		if bars[1] and bars[6] then
			bars[6]:ClearAllPoints()
			bars[6]:SetPoint("TOPLEFT", bars[1], "BOTTOMLEFT", 0, 0)
		end

		InitBagBar()
		InitKeyBar()
		InitClassBar()
		InitPetBar()

		-- 注册动作条与姿态事件
		local _, class = UnitClass("player")
		local classMap = STANCE_OFFSET_MAP[class]
		for _, ev in ipairs({
			"PLAYER_TARGET_CHANGED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_AURAS_CHANGED",
			"ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "UPDATE_BINDINGS",
			"ACTIONBAR_UPDATE_STATE", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_UPDATE_COOLDOWN",
			"UPDATE_INVENTORY_ALERTS", "UNIT_AURASTATE", "CRAFT_SHOW", "CRAFT_CLOSE",
			"TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "UNIT_HEALTH", "UNIT_MANA",
			"UNIT_RAGE", "UNIT_FOCUS", "UNIT_ENERGY", "PLAYER_ENTER_COMBAT",
			"PLAYER_LEAVE_COMBAT", "PLAYER_COMBO_POINTS", "START_AUTOREPEAT_SPELL",
			"STOP_AUTOREPEAT_SPELL", "UNIT_INVENTORY_CHANGED", "ACTIONBAR_SLOT_CHANGED",
		}) do mainFrame:RegisterEvent(ev) end

		if classMap and (class == "WARRIOR" or class == "ROGUE" or class == "DRUID") then
			mainFrame:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
		end
		return
	end

	-- 姿态/变形切换检测
	local _, class = UnitClass("player")
	local classMap = STANCE_OFFSET_MAP[class]
	if classMap then
		if event == "UPDATE_BONUS_ACTIONBAR" then
			local state = 0
			if class == "DRUID" then
				for i = 1, 5 do
					local _, _, active = GetShapeshiftFormInfo(i)
					if active then state = i; break end
				end
			else
				state = GetBonusBarOffset()
			end
			local newOffset = classMap[state] or 0
			if stanceOffset ~= newOffset then
				stanceOffset = newOffset
				UpdateBar(1)
			end
		elseif event == "PLAYER_AURAS_CHANGED" then
			local newOffset = stanceOffset
			if class == "DRUID" then
				local _, _, active = GetShapeshiftFormInfo(3)
				if active then
					newOffset = classMap[IsBuffActive("Prowl") and 6 or 3] or 0
				end
			elseif class == "PRIEST" then
				newOffset = classMap[IsBuffActive("Shadowform") and 1 or 0] or 0
			end
			if stanceOffset ~= newOffset then
				stanceOffset = newOffset
				UpdateBar(1)
			end
		end
	end

	-- 动作条高频事件分发
	if (arg1 == "player" and (event == "UNIT_MANA" or event == "UNIT_HEALTH" or event == "UNIT_RAGE" or event == "UNIT_FOCUS" or event == "UNIT_ENERGY")) or event == "PLAYER_COMBO_POINTS" then
		ForAllButtons(UpdateUsable)
	elseif event == "ACTIONBAR_UPDATE_COOLDOWN" then
		ForAllButtons(UpdateCooldown)
	elseif event == "ACTIONBAR_UPDATE_USABLE" or event == "UPDATE_INVENTORY_ALERTS" or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_AURAS_CHANGED" then
		ForAllButtons(UpdateUsable)
	elseif event == "UNIT_AURASTATE" and (arg1 == "player" or arg1 == "target") then
		ForAllButtons(UpdateUsable)
	elseif event == "ACTIONBAR_UPDATE_STATE" or event == "CRAFT_SHOW" or event == "CRAFT_CLOSE" or event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_CLOSE" then
		ForAllButtons(UpdateState)
	elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
		ForAllButtons(UpdateButton)
	elseif event == "ACTIONBAR_PAGE_CHANGED" then
		if GetActionBarPage then CURRENT_ACTIONBAR_PAGE = GetActionBarPage() end
		UpdateBar(1)
	elseif event == "PLAYER_ENTER_COMBAT" then
		IN_ATTACK_MODE = 1; ForAllButtons(UpdateFlash)
	elseif event == "PLAYER_LEAVE_COMBAT" then
		IN_ATTACK_MODE = nil; ForAllButtons(UpdateFlash)
	elseif event == "START_AUTOREPEAT_SPELL" then
		IN_AUTOREPEAT_MODE = 1; ForAllButtons(UpdateFlash)
	elseif event == "STOP_AUTOREPEAT_SPELL" then
		IN_AUTOREPEAT_MODE = nil; ForAllButtons(UpdateFlash)
	elseif event == "ACTIONBAR_SLOT_CHANGED" then
		for _, bar in pairs(bars) do
			for i = bar.startID, bar.startID + 11 do
				local btn = _G["BActionButton" .. i]
				if btn and GetPagedID(btn:GetID()) == arg1 then UpdateButton(btn) end
			end
		end
	elseif event == "ACTIONBAR_SHOWGRID" then
		showGrid = 1
		ForAllButtons(function(btn) btn:Show() end)
	elseif event == "ACTIONBAR_HIDEGRID" then
		showGrid = nil
		ForAllButtons(function(btn)
			if not HasAction(GetPagedID(btn:GetID())) then btn:Hide() end
		end)
	elseif event == "UPDATE_BINDINGS" then
		ForAllButtons(UpdateHotkeyText)
	end
end)
