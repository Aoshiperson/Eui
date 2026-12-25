module 'aux.gui'

local T = require 'T'
local aux = require 'aux'

local default_font
if GameFontNormal and GameFontNormal.GetFont then
    default_font = GameFontNormal:GetFont()
end
M.font = default_font or STANDARD_TEXT_FONT or [[Fonts/FRIZQT__.TTF]]

-- UI objects are userdata proxies in Emberveil.  Assigning a Lua function to
-- a name that is also a native method (SetWidth, SetText, and so on) does not
-- reliably override the native method, so dependent text layout lives here.
local dropdown_texts = {}
local slider_labels = {}
local slider_visuals = {}
local slider_states = {}
local editbox_states = {}
local item_names = {}

M.font_size = aux.immutable-{
	small = 13,
	medium = 15,
	large = 18,
}

--function aux.handle.LOAD()
--	do
--		local blizzard_backdrop, aux_background, aux_border
--
--		aux_border = DropDownList1:CreateTexture()
--		aux_border:SetTexture(1, 1, 1, .02)
--		aux_border:SetPoint('TOPLEFT', DropDownList1Backdrop, 'TOPLEFT', -2, 2)
--		aux_border:SetPoint('BOTTOMRIGHT', DropDownList1Backdrop, 'BOTTOMRIGHT', 1.5, -1.5)
--		aux_border:SetBlendMode('ADD')
--		aux_background = DropDownList1:CreateTexture(nil, 'OVERLAY')
--		aux_background:SetTexture(aux.color.content.background())
--		aux_background:SetAllPoints(DropDownList1Backdrop)
--		blizzard_backdrop = DropDownList1Backdrop:GetBackdrop()
--		aux.hook('ToggleDropDownMenu', function(...)
--			T.temp(arg)
--			local ret = T.temp-T.list(aux.orig.ToggleDropDownMenu(unpack(arg)))
--			local dropdown = _G[arg[4] or ''] or this:GetParent()
--			if strfind(dropdown:GetName() or '', '^aux.frame%d+$') then
--				set_aux_dropdown_style(dropdown)
--			else
--				set_blizzard_dropdown_style()
--			end
--			return unpack(ret)
--		end)
--
--		function set_aux_dropdown_style(dropdown)
--			DropDownList1Backdrop:SetBackdrop(T.empty)
--			aux_border:Show()
--			aux_background:Show()
--			DropDownList1:SetWidth(dropdown:GetWidth() * .9)
--			DropDownList1:SetHeight(DropDownList1:GetHeight() - 10)
--			DropDownList1:ClearAllPoints()
--			DropDownList1:SetPoint('TOPLEFT', dropdown, 'BOTTOMLEFT', -2, -2)
--			for i = 1, UIDROPDOWNMENU_MAXBUTTONS do
--				local button = _G['DropDownList1Button' .. i]
--				button:SetPoint('TOPLEFT', 0, -((button:GetID() - 1) * UIDROPDOWNMENU_BUTTON_HEIGHT) - 7)
--				button:SetPoint('TOPRIGHT', 0, -((button:GetID() - 1) * UIDROPDOWNMENU_BUTTON_HEIGHT) - 7)
--				local text = button:GetFontString()
--				text:SetFont(font, 14)
--				text:SetPoint('TOPLEFT', 18, 0)
--				text:SetPoint('BOTTOMRIGHT', -8, 0)
--				local highlight = _G['DropDownList1Button' .. i .. 'Highlight']
--				highlight:ClearAllPoints()
--				highlight:SetDrawLayer('OVERLAY')
--				highlight:SetHeight(14)
--				highlight:SetPoint('LEFT', 5, 0)
--				highlight:SetPoint('RIGHT', -3, 0)
--				local check = _G['DropDownList1Button' .. i .. 'Check']
--				check:SetWidth(16)
--				check:SetHeight(16)
--				check:SetPoint('LEFT', 3, -1)
--			end
--		end
--
--		function set_blizzard_dropdown_style()
--			DropDownList1Backdrop:SetBackdrop(blizzard_backdrop)
--			aux_border:Hide()
--			aux_background:Hide()
--			for i = 1, UIDROPDOWNMENU_MAXBUTTONS do
--				local button = _G['DropDownList1Button' .. i]
--				local text = button:GetFontString()
--				text:SetFont([[Fonts\FRIZQT__.ttf]], 10)
--				text:SetShadowOffset(1, -1)
--				local highlight = _G['DropDownList1Button' .. i .. 'Highlight']
--				highlight:SetAllPoints()
--				highlight:SetDrawLayer('BACKGROUND')
--				local check = _G['DropDownList1Button' .. i .. 'Check']
--				check:SetWidth(24)
--				check:SetHeight(24)
--				check:SetPoint('LEFT', 0, 0)
--			end
--		end
--	end
--end

do
	local id = 1
	function M.unique_name()
		id = id + 1
		return 'aux.frame' .. id
	end
end

do
	local menu = CreateFrame('Frame', unique_name(), UIParent, 'UIDropDownMenuTemplate')
            menu:Hide()
	M.menu = T.vararg-function(arg)
		HideDropDownMenu(1)
		UIDropDownMenu_Initialize(menu, function()
			for i = 1, getn(arg), 2 do
				UIDropDownMenu_AddButton(T.map('text', arg[i], 'notCheckable', true, 'func', arg[i + 1]))
			end
		end, 'MENU')
		ToggleDropDownMenu(1, nil, menu, 'cursor')
	end
end

function M.set_size(frame, width, height)
	frame:SetWidth(width)
	frame:SetHeight(height or width)
	refresh_layout(frame)
end

function M.refresh_layout(frame)
	local dropdown_text = dropdown_texts[frame]
	if dropdown_text then
		set_fontstring_bounds(dropdown_text, frame, 13, 4, -9, 0)
	end
	local slider_label = slider_labels[frame]
	if slider_label then
		slider_label:SetWidth(max(1, frame:GetWidth() + 9))
	end
	local slider_state = slider_states[frame]
	if slider_state and slider_state.update_visual then
		slider_state.update_visual()
	end
	if slider_state and slider_state.update_hit_area then
		slider_state.update_hit_area()
	end
	local item_name = item_names[frame]
	if item_name then
		item_name:SetWidth(max(1, frame:GetWidth() - 48))
		item_name:SetHeight(max(1, frame:GetHeight() - 2))
	end
end

-- Emberveil does not derive a usable FontString rectangle from SetAllPoints
-- or from two opposing anchors.  Keep text on one anchor and give it explicit
-- bounds so justification and clipping work consistently.
function M.set_fontstring_bounds(fontstring, parent, inset_x, inset_y, offset_x, offset_y)
	if not fontstring or not parent then return end

	inset_x = tonumber(inset_x) or 0
	inset_y = tonumber(inset_y) or 0
	offset_x = tonumber(offset_x) or 0
	offset_y = tonumber(offset_y) or 0

	fontstring:ClearAllPoints()
	fontstring:SetPoint('CENTER', parent, 'CENTER', offset_x, offset_y)

	local width = parent.GetWidth and tonumber(parent:GetWidth()) or 0
	local height = parent.GetHeight and tonumber(parent:GetHeight()) or 0
	if width > 0 then
		fontstring:SetWidth(max(1, width - 2 * inset_x))
	end
	if height > 0 then
		fontstring:SetHeight(max(1, height - 2 * inset_y))
	end
end

function M.set_frame_style(frame, backdrop_color, border_color, left, right, top, bottom)
	frame:SetBackdrop{bgFile=[[Interface\Buttons\WHITE8X8]], edgeFile=[[Interface\Buttons\WHITE8X8]], edgeSize=1.5, tile=true, insets={left=left, right=right, top=top, bottom=bottom}}
	frame:SetBackdropColor(backdrop_color())
	frame:SetBackdropBorderColor(border_color())
end

function M.set_window_style(frame, left, right, top, bottom)
    set_frame_style(frame, aux.color.window.background, aux.color.window.border, left, right, top, bottom)
end

function M.set_panel_style(frame, left, right, top, bottom)
    set_frame_style(frame, aux.color.panel.background, aux.color.panel.border, left, right, top, bottom)
end

function M.set_content_style(frame, left, right, top, bottom)
    set_frame_style(frame, aux.color.content.background, aux.color.content.border, left, right, top, bottom)
end

function M.panel(parent)
    local panel = CreateFrame('Frame', nil, parent)
    set_panel_style(panel)
    return panel
end

function M.checkbutton(parent, text_height)
    local button = button(parent, text_height)
    button.state = false
    button:SetBackdropColor(aux.color.state.disabled())
    function button:SetChecked(state)
        if state then
            self:SetBackdropColor(aux.color.state.enabled())
            self.state = true
        else
            self:SetBackdropColor(aux.color.state.disabled())
            self.state = false
        end
    end
    function button:GetChecked()
        return self.state
    end
    return button
end

function M.button(parent, text_height)
    text_height = text_height or font_size.large
    -- Emberveil accepts Button:SetText on a plain button, but unlike the
    -- legacy client it does not create a drawable caption for it.  The stock
    -- template supplies the native $parentText region that SetText expects.
    local name = unique_name()
    local button = CreateFrame('Button', name, parent, 'UIPanelButtonTemplate')
    set_size(button, 80, 24)
	button:SetNormalTexture(nil)
	button:SetPushedTexture(nil)
	button:SetDisabledTexture(nil)
	button:SetHighlightTexture(nil)
    set_content_style(button)
    local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
    highlight:SetAllPoints()
    highlight:SetTexture(1, 1, 1, .2)
    button.highlight = highlight
	do
		local label = _G[name .. 'Text']
		if not label and button.GetFontString then
			label = button:GetFontString()
		end
		if label then
        label:SetFont(font, text_height)
        label:SetJustifyH('CENTER')
        label:SetJustifyV('CENTER')
        label:SetTextColor(aux.color.text.enabled())
		end
	end

    return button
end

do
	local mt = {__index=T.acquire()}
	local tab_groups = {}
	function mt.__index:create_tab(text)
		local id = getn(self._tabs) + 1

		local tab = CreateFrame('Button', unique_name(), self._frame)
		tab.id = id
		tab_groups[tab] = self
		tab:SetHeight(24)
		set_panel_style(tab)
		local dock = tab:CreateTexture(nil, 'OVERLAY')
		dock:SetHeight(3)
		if self._orientation == 'UP' then
			dock:SetPoint('BOTTOMLEFT', 1, -1)
			dock:SetPoint('BOTTOMRIGHT', -1, -1)
		elseif self._orientation == 'DOWN' then
			dock:SetPoint('TOPLEFT', 1, 1)
			dock:SetPoint('TOPRIGHT', -1, 1)
		end
		dock:SetTexture(aux.color.panel.background())
		tab.dock = dock
		local highlight = tab:CreateTexture(nil, 'HIGHLIGHT')
		highlight:SetAllPoints()
		highlight:SetTexture(1, 1, 1, .2)
		tab.highlight = highlight

		tab.text = tab:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
		tab.text:SetJustifyH('CENTER')
		tab.text:SetJustifyV('CENTER')
		tab.text:SetFont(font, font_size.large)

		tab.text:SetText(text)

		tab:SetScript('OnClick', function()
			local group = tab_groups[this]
			if group and this.id ~= group._selected then
				PlaySound('igCharacterInfoTab')
				group:select(this.id)
			end
		end)

		if getn(self._tabs) == 0 then
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._frame, 'TOPLEFT', 4, -1)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._frame, 'BOTTOMLEFT', 4, 1)
			end
		else
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._tabs[getn(self._tabs)], 'BOTTOMRIGHT', 4, 0)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._tabs[getn(self._tabs)], 'TOPRIGHT', 4, 0)
			end
		end

		tab:SetWidth(tab.text:GetStringWidth() + 14)
		set_fontstring_bounds(tab.text, tab, 2, 1)

		tinsert(self._tabs, tab)
	end
	function mt.__index:select(id)
		self._selected = id
		self:update()
		do (self._on_select or pass)(id) end
	end
	function mt.__index:update()
		for _, tab in self._tabs do
			if self._selected == tab.id then
				tab.text:SetTextColor(aux.color.label.enabled())
				tab:Disable()
				tab:SetBackdropColor(aux.color.panel.background())
				tab.dock:Show()
				tab:SetHeight(29)
			else
				tab.text:SetTextColor(aux.color.text.enabled())
				tab:Enable()
				tab:SetBackdropColor(aux.color.content.background())
				tab.dock:Hide()
				tab:SetHeight(24)
			end
			set_fontstring_bounds(tab.text, tab, 2, 1)
		end
	end
	function M.tabs(parent, orientation)
		local self = {
			_frame = parent,
			_orientation = orientation,
			_tabs = T.acquire(),
		}
	    return setmetatable(self, mt)
	end
end

function M.editbox(parent)
	-- Keep Emberveil's native text buffer and caret authoritative. In
	-- particular, never rewrite the text from OnTextChanged/OnChar: SetText and
	-- SetNumber deliberately move the native caret to the end.
	local editbox = CreateFrame('EditBox', nil, parent)
	local state = {}
	editbox_states[editbox] = state
	editbox:EnableMouse(true)
	editbox:EnableKeyboard(true)
	editbox:SetAutoFocus(false)
	editbox:SetHeight(24)
	editbox:SetFontObject(GameFontNormal)
	editbox:SetTextColor(aux.color.text.enabled())
	editbox:SetJustifyH('LEFT')
	editbox:SetJustifyV('CENTER')
	editbox:SetTextInsets(2, 2, 3, 3)
	editbox:SetMaxLetters(255)
	editbox:SetAltArrowKeyMode(false)
	set_content_style(editbox)

	editbox:SetScript('OnEscapePressed', function()
		this:ClearFocus()
		do (this.escape or pass)() end
	end)
	editbox:SetScript('OnEnterPressed', function()
		do (this.change or pass)() end
		if this.enter then
			this.enter()
		else
			this:ClearFocus()
		end
	end)
	editbox:SetScript('OnEditFocusGained', function()
		state.focused = true
		if aux.suspend_keyboard_bindings then
			aux.suspend_keyboard_bindings()
		end
		if state.begin_selection then state.begin_selection() end
		do (this.focus_gain or pass)() end
	end)
	editbox:SetScript('OnEditFocusLost', function()
		if state.finish_selection then state.finish_selection() end
		state.focused = nil
		if aux.restore_keyboard_bindings then
			aux.restore_keyboard_bindings()
		end
		do (this.change or pass)() end
		do (this.focus_loss or pass)() end
	end)
	editbox:SetScript('OnHide', function()
		if state.focused then this:ClearFocus() end
	end)

	function editbox:SetAlignment(alignment)
		self:SetJustifyH(alignment)
	end
	function editbox:SetFontSize(size)
		-- FEditBox::SetFont is not registered by Emberveil. Calling the inherited
		-- FontInstance method leaves its native text editor partially initialized
		-- and the first inserted character dereferences a null pointer. pfUI uses
		-- SetFontObject exclusively, so keep that exact behavior here.
		self:SetFontObject(GameFontNormal)
	end
	function editbox:SetDigitLimit(limit)
		-- This is the documented input limit. It affects characters inserted by
		-- the user without replacing the current text or moving the caret.
		self:SetMaxLetters(max(1, floor(tonumber(limit) or 1)))
	end
	function editbox:SetDisplayInsets(left, right)
		self:SetTextInsets(tonumber(left) or 0, tonumber(right) or 0, 3, 3)
	end

	return editbox
end

function M.editbox_has_focus(editbox)
	local state = editbox_states[editbox]
	return state and state.focused and true or false
end

function M.numberbox(parent)
	local numberbox = editbox(parent)
	local state = editbox_states[numberbox]
	-- Emberveil renders numeric-mode input as password bullets. GetNumber and
	-- SetNumber work without that flag, so keep ordinary visible text editing.
	numberbox:SetNumeric(false)
	numberbox:SetAltArrowKeyMode(false)

	-- EditBox has no working HighlightText in this client. Emulate "select all"
	-- without touching the caret: keep the old number in a highlighted overlay,
	-- empty the native buffer, and let the first typed digit replace it. If the
	-- player leaves the field without typing, restore the saved value.
	local selection = numberbox:CreateTexture(nil, 'ARTWORK')
	selection:SetPoint('TOPLEFT', numberbox, 'TOPLEFT', 2, -2)
	selection:SetPoint('BOTTOMRIGHT', numberbox, 'BOTTOMRIGHT', -2, 2)
	selection:SetTexture(.18, .38, .62, .9)
	selection:Hide()
	local selection_text = numberbox:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
	selection_text:SetPoint('TOPLEFT', numberbox, 'TOPLEFT', 2, -2)
	selection_text:SetPoint('BOTTOMRIGHT', numberbox, 'BOTTOMRIGHT', -2, 2)
	selection_text:SetJustifyH('CENTER')
	selection_text:SetJustifyV('CENTER')
	selection_text:SetTextColor(aux.color.text.enabled())
	selection_text:Hide()
	state.selection = selection
	state.selection_text = selection_text

	state.begin_selection = function()
		if state.selection_pending then return end
		state.saved_number = numberbox:GetNumber()
		state.selection_pending = true
		state.internal_text_change = true
		numberbox:SetText('')
		state.internal_text_change = nil
		selection_text:SetText(tostring(state.saved_number))
		selection:Show()
		selection_text:Show()
	end
	state.finish_selection = function()
		if state.selection_pending and numberbox:GetNumLetters() == 0 then
			numberbox:SetNumber(state.saved_number or 0)
		end
		state.selection_pending = nil
		selection:Hide()
		selection_text:Hide()
	end
	numberbox:SetScript('OnTextChanged', function()
		if state.internal_text_change then return end
		if state.selection_pending then
			state.selection_pending = nil
			selection:Hide()
			selection_text:Hide()
		end
	end)
	numberbox:SetScript('OnKeyDown', function()
		if state.selection_pending and (arg1 == 'BACKSPACE' or arg1 == 'DELETE') then
			state.selection_pending = nil
			selection:Hide()
			selection_text:Hide()
		end
	end)
	numberbox:SetScript('OnMouseUp', function()
		if arg1 == 'LeftButton' or not arg1 then
			state.begin_selection()
		end
	end)
	local original_alignment = numberbox.SetAlignment
	function numberbox:SetAlignment(alignment)
		original_alignment(self, alignment)
		selection_text:SetJustifyH(alignment)
	end
	return numberbox
end

-- A focused number box can display its saved value in the blue select-all
-- overlay while its native EditBox buffer is deliberately empty. Callers must
-- read that saved value instead of interpreting the empty buffer as zero.
function M.numberbox_get_number(numberbox)
	local state = editbox_states[numberbox]
	if state and state.selection_pending then
		return tonumber(state.saved_number) or 0
	end
	return tonumber(numberbox:GetNumber()) or 0
end

function M.textbox(parent)
	return editbox(parent)
end

do
	local function update_bar()
		if this:GetValue() < 1 then
			this:SetAlpha(1 - (sin(GetTime() * 180) + 1) / 4)
		else
			this:SetAlpha(1)
		end
	end
	function M.status_bar(parent)
	    local self = CreateFrame('Frame', nil, parent)
	    local level = parent:GetFrameLevel()
	    self:SetFrameLevel(level + 1)
	    do
	        local status_bar = CreateFrame('StatusBar', nil, self, 'TextStatusBar')
	        status_bar:SetOrientation('HORIZONTAL')
	        status_bar:SetMinMaxValues(0, 1)
	        status_bar:SetAllPoints()
	        status_bar:SetStatusBarTexture([[Interface\Buttons\WHITE8X8]])
	        status_bar:SetStatusBarColor(.42, .42, .42, .7)
	        status_bar:SetFrameLevel(level + 2)
	        status_bar:SetScript('OnUpdate', update_bar)
	        self.secondary_status_bar = status_bar
	    end
	    do
	        local status_bar = CreateFrame('StatusBar', nil, self, 'TextStatusBar')
	        status_bar:SetOrientation('HORIZONTAL')
	        status_bar:SetMinMaxValues(0, 1)
	        status_bar:SetAllPoints()
	        status_bar:SetStatusBarTexture([[Interface\Buttons\WHITE8X8]])
	        status_bar:SetStatusBarColor(.19, .22, .33, .9)
	        status_bar:SetFrameLevel(level + 3)
	        status_bar:SetScript('OnUpdate', update_bar)
	        self.primary_status_bar = status_bar
	    end
	    do
	        local text_frame = CreateFrame('Frame', nil, self)
	        text_frame:SetFrameLevel(level + 4)
	        text_frame:SetAllPoints(self)
	        local text = label(text_frame, font_size.medium)
	        text:SetTextColor(aux.color.text.enabled())
	        text:SetPoint('CENTER', 0, 0)
	        self.text = text
	    end
	    function self:update_status(primary_status, secondary_status)
	        if primary_status then
	            self.primary_status_bar:SetValue(primary_status)
	        end
	        if secondary_status then
	            self.secondary_status_bar:SetValue(secondary_status)
	        end
	    end
	    function self:set_text(text)
	        self.text:SetText(text)
	    end
	    return self
	end
end

function M.item(parent)
    local item = CreateFrame('Frame', nil, parent)
    set_size(item, 260, 40)

    -- Emberveil does not reliably create the named Icon/Count regions from
    -- ActionButtonTemplate. Plain regions work on both supported runtimes.
    local btn = CreateFrame('Button', nil, item)
    item.button = btn
    btn:SetPoint('LEFT', item, 'LEFT', 2, 0)
    set_size(btn, 36, 36)
    btn:RegisterForClicks('LeftButtonUp', 'RightButtonUp')

    item.texture = item:CreateTexture(nil, 'ARTWORK')
    item.texture:SetAllPoints(btn)
    item.texture:SetTexCoord(.06, .94, .06, .94)

    item.name = label(item, font_size.medium)
    item.name:SetJustifyH('LEFT')
	item.name:SetJustifyV('CENTER')
	if item.name.SetNonSpaceWrap then
		-- Wrap only at spaces; do not split item-name words in the middle.
		item.name:SetNonSpaceWrap(false)
	end
    item.name:SetPoint('LEFT', btn, 'RIGHT', 8, 0)
	item_names[item] = item.name
	refresh_layout(item)

    -- NumberFontNormalLarge is the stock outlined item-count font. Passing
    -- 'OUTLINE' to FontString:SetFont is ignored by Emberveil, which is why the
    -- old gray digits disappeared into light item icons.
    item.count = item:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalLarge')
    item.count:SetPoint('BOTTOMRIGHT', item.texture, 'BOTTOMRIGHT', -2, 2)
    item.count:SetJustifyH('RIGHT')
    return item
end

function M.label(parent, size)
    local label = parent:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
    label:SetFont(font, size or font_size.small)
    label:SetTextColor(aux.color.label.enabled())
    return label
end

function M.horizontal_line(parent, y_offset, inverted_color)
    local texture = parent:CreateTexture()
    texture:SetPoint('TOPLEFT', parent, 'TOPLEFT', 2, y_offset)
    texture:SetPoint('TOPRIGHT', parent, 'TOPRIGHT', -2, y_offset)
    texture:SetHeight(2)
    if inverted_color then
        texture:SetTexture(aux.color.panel.background())
    else
        texture:SetTexture(aux.color.content.background())
    end
    return texture
end

function M.vertical_line(parent, x_offset, top_offset, bottom_offset, inverted_color)
    local texture = parent:CreateTexture()
    texture:SetPoint('TOPLEFT', parent, 'TOPLEFT', x_offset, top_offset or -2)
    texture:SetPoint('BOTTOMLEFT', parent, 'BOTTOMLEFT', x_offset, bottom_offset or 2)
    texture:SetWidth(2)
    if inverted_color then
        texture:SetTexture(aux.color.panel.background())
    else
        texture:SetTexture(aux.color.content.background())
    end
    return texture
end

function M.dropdown(parent)
    local dropdown = CreateFrame('Frame', unique_name(), parent, 'UIDropDownMenuTemplate')
	set_content_style(dropdown, 0, 0, 4, 4)

    _G[dropdown:GetName() .. 'Left']:Hide()
    _G[dropdown:GetName() .. 'Middle']:Hide()
    _G[dropdown:GetName() .. 'Right']:Hide()

    local button = _G[dropdown:GetName() .. 'Button']
    button:ClearAllPoints()
    button:SetScale(.9)
    button:SetPoint('RIGHT', dropdown, 0, 0)
    dropdown.button = button

	local text = _G[dropdown:GetName() .. 'Text']
    text:SetFont(font, font_size.medium)
    text:SetShadowColor(0, 0, 0, 0)
	text:SetJustifyH('CENTER')
	text:SetJustifyV('CENTER')
	dropdown_texts[dropdown] = text
	set_fontstring_bounds(text, dropdown, 13, 4, -9, 0)

    return dropdown
end

-- Slider state is deliberately AUX-owned. Emberveil's native Slider value and
-- its EditBox can drift apart when one OnValueChanged callback changes the
-- range of another slider. The native widget is now only an anchor/geometry
-- object; one plain Lua state drives the handle and the number shown at right.
local function replace_slider_number(editbox, value)
	if not editbox then return end
	local edit_state = editbox_states[editbox]
	if edit_state then
		edit_state.selection_pending = nil
		if edit_state.selection then edit_state.selection:Hide() end
		if edit_state.selection_text then edit_state.selection_text:Hide() end
		edit_state.internal_text_change = true
	end
	-- A slider movement replaces the complete old number; it never inserts at
	-- the current caret position.
	editbox:SetText('')
	editbox:SetNumber(value)
	if edit_state then edit_state.internal_text_change = nil end
end

local function set_owned_slider_value(slider, value, notify)
	local state = slider_states[slider]
	if not state then return 0 end
	local min_value = tonumber(state.min_value) or 0
	local max_value = tonumber(state.max_value) or min_value
	value = floor((tonumber(value) or min_value) + .5)
	value = max(min_value, min(max_value, value))
	local changed = value ~= state.value
	state.value = value
	if state.update_visual then state.update_visual() end
	if state.editbox and not editbox_has_focus(state.editbox) then
		replace_slider_number(state.editbox, value)
	end
	if changed and notify and state.change then state.change(value) end
	return value
end

function M.slider_get_value(slider)
	local state = slider_states[slider]
	return state and state.value or tonumber(slider:GetValue()) or 0
end

function M.slider_get_minmax(slider)
	local state = slider_states[slider]
	if state then return state.min_value, state.max_value end
	return slider:GetMinMaxValues()
end

function M.slider_get_editbox(slider)
	local state = slider_states[slider]
	return state and state.editbox
end

function M.slider_get_label(slider)
	local state = slider_states[slider]
	return state and state.label
end

function M.slider_get_visual(slider)
	local state = slider_states[slider]
	return state and state.visual
end

function M.release_slider_mouse_capture()
	for _, state in pairs(slider_states) do
		if state.capture then state.capture:Hide() end
	end
end

function M.slider_set_change(slider, handler)
	local state = slider_states[slider]
	if not state then return end
	state.change = handler
end

function M.slider_set_minmax(slider, min_value, max_value)
	min_value = floor(tonumber(min_value) or 0)
	max_value = floor(tonumber(max_value) or min_value)
	if max_value < min_value then max_value = min_value end
	local state = slider_states[slider]
	if state then
		state.min_value = min_value
		state.max_value = max_value
	end
	-- Keep the documented native range coherent for inspection, but do not use
	-- its OnValueChanged as application state.
	slider:SetMinMaxValues(min_value, max_value)
	if state then
		set_owned_slider_value(slider, state.value, false)
	end
end

function M.slider_set_value(slider, value)
	local state = slider_states[slider]
	if state then
		return set_owned_slider_value(slider, value, true)
	end
	slider:SetValue(value)
	return floor((tonumber(slider:GetValue()) or 0) + .5)
end

function M.slider(parent)
	parent:EnableMouse(true)
	-- Use Blizzard's fully initialized stock slider for geometry only. AUX owns
	-- the value and the custom Button below owns all mouse handling.
	local slider_name = unique_name()
	local slider = CreateFrame('Slider', slider_name, parent, 'OptionsSliderTemplate')
	slider:SetOrientation('HORIZONTAL')
	slider:SetMinMaxValues(0, 1)
	slider:SetValueStep(1)
	slider:SetHeight(12)
	slider:SetHitRectInsets(0, 0, -8, -8)
	slider:SetValue(0)
	-- The explicit Button below owns all input. Disabling native mouse handling
	-- removes a second, conflicting source of values.
	slider:EnableMouse(false)
	set_content_style(slider)

	-- Keep the initialized native thumb geometry but hide its stock artwork. AUX
	-- draws a compact explicit handle below; this also prevents the missing
	-- texture glyph that some Emberveil builds render for the stock thumb.
	local native_thumb = slider:GetThumbTexture()
	if native_thumb then
		native_thumb:Hide()
	end
	for _, suffix in ipairs{'Text', 'Low', 'High'} do
		local stock_label = _G[slider_name .. suffix]
		if stock_label then stock_label:Hide() end
	end

	local state = {min_value=0, max_value=1, value=0}
	slider_states[slider] = state

	-- Emberveil accepts a native thumb but does not draw it reliably. Render the
	-- track and handle explicitly from AUX-owned state.
	local track = CreateFrame('Frame', nil, parent)
	track:SetPoint('LEFT', slider, 'LEFT', 0, 0)
	track:SetPoint('RIGHT', slider, 'RIGHT', 0, 0)
	track:SetHeight(8)
	track:SetFrameLevel(slider:GetFrameLevel() + 1)
	track:EnableMouse(false)
	track:SetBackdrop{bgFile=[[Interface\Buttons\WHITE8X8]], edgeFile=[[Interface\Buttons\WHITE8X8]], edgeSize=1}
	track:SetBackdropColor(.10, .10, .10, 1)
	track:SetBackdropBorderColor(.25, .25, .25, 1)
	-- pfUI uses a real Button for the visible handle. Emberveil does not deliver
	-- reliable drag input through a decorative Frame placed over a Slider.
	local visual_handle = CreateFrame('Button', nil, parent)
	visual_handle:SetWidth(10)
	visual_handle:SetHeight(20)
	visual_handle:SetFrameLevel(slider:GetFrameLevel() + 2)
	visual_handle:EnableMouse(true)
	visual_handle:SetBackdrop{bgFile=[[Interface\Buttons\WHITE8X8]], edgeFile=[[Interface\Buttons\WHITE8X8]], edgeSize=1}
	visual_handle:SetBackdropColor(.62, .62, .62, 1)
	visual_handle:SetBackdropBorderColor(.82, .82, .82, 1)
	state.track = track
	state.handle = visual_handle
	state.update_visual = function()
		local min_value = tonumber(state.min_value) or 0
		local max_value = tonumber(state.max_value) or min_value
		local value = tonumber(state.value) or min_value
		local ratio = max_value > min_value and (value - min_value) / (max_value - min_value) or 0
		ratio = max(0, min(1, ratio))
		local handle_width = 10
		local travel = max(0, slider:GetWidth() - handle_width)
		visual_handle:ClearAllPoints()
		visual_handle:SetPoint('CENTER', slider, 'LEFT', handle_width / 2 + travel * ratio, 0)
		if slider:IsVisible() then
			track:Show()
			visual_handle:Show()
		else
			track:Hide()
			visual_handle:Hide()
		end
	end

	local function set_value_from_cursor()
		local left = slider:GetLeft()
		local width = tonumber(slider:GetWidth()) or 0
		if not left or width <= 0 then return end

		local cursor_x = GetCursorPosition()
		-- Emberveil's official API returns both GetCursorPosition() and GetLeft()
		-- in UI pixels. Classic-WoW code commonly divides the cursor by effective
		-- scale here, but doing that a second time shifts/clamps AUX's handle.
		local ratio = (cursor_x - left) / width
		ratio = max(0, min(1, ratio))

		local min_value = tonumber(state.min_value) or 0
		local max_value = tonumber(state.max_value) or min_value
		-- M is write-only in AUXADD's package shim; exported functions are read
		-- directly from the module environment when called internally.
		slider_set_value(slider, floor(min_value + ratio * (max_value - min_value) + .5))
	end

	-- Do not rely on the native Slider for mouse input. Emberveil exposes all of
	-- its value methods but does not consistently start a native thumb drag when
	-- the Slider lives in AUX's modal frame hierarchy. A real templated Button
	-- below starts the drag and this temporary Button owns it until mouse-up.
	local capture_parent = parent:GetParent() or parent
	local capture = CreateFrame('Button', unique_name(), capture_parent, 'UIPanelButtonTemplate')
	capture:SetPoint('TOPLEFT', capture_parent, 'TOPLEFT', 0, 0)
	capture:SetPoint('BOTTOMRIGHT', capture_parent, 'BOTTOMRIGHT', 0, 0)
	capture:SetFrameLevel(parent:GetFrameLevel() + 31)
	capture:EnableMouse(true)
	capture:RegisterForClicks('LeftButtonUp')
	capture:SetNormalTexture(nil)
	capture:SetPushedTexture(nil)
	capture:SetHighlightTexture(nil)
	capture:SetDisabledTexture(nil)
	capture:Hide()
	capture:SetScript('OnUpdate', function()
		set_value_from_cursor()
	end)
	capture:SetScript('OnMouseUp', function()
		set_value_from_cursor()
		this:Hide()
	end)

	local function begin_drag()
		if state.editbox then state.editbox:ClearFocus() end
		set_value_from_cursor()
		capture:Show()
	end

	-- UIPanelButtonTemplate is intentional. Bare Buttons receive ordinary
	-- OnClick in this client, but their down/drag hit state is unreliable inside
	-- a mouse-enabled parent panel. Explicit dimensions also avoid depending on
	-- Emberveil resolving a two-anchor rectangle for an invisible Button.
	local hit_area = CreateFrame('Button', unique_name(), parent, 'UIPanelButtonTemplate')
	hit_area:SetPoint('CENTER', slider, 'CENTER', 0, 0)
	hit_area:SetHeight(28)
	hit_area:SetFrameLevel(parent:GetFrameLevel() + 30)
	hit_area:EnableMouse(true)
	hit_area:RegisterForClicks('LeftButtonDown', 'LeftButtonUp')
	hit_area:RegisterForDrag('LeftButton')
	hit_area:SetNormalTexture(nil)
	hit_area:SetPushedTexture(nil)
	hit_area:SetHighlightTexture(nil)
	hit_area:SetDisabledTexture(nil)
	state.update_hit_area = function()
		hit_area:SetWidth(max(1, (tonumber(slider:GetWidth()) or 0) + 8))
	end
	state.update_hit_area()
	hit_area:SetScript('OnMouseDown', begin_drag)
	hit_area:SetScript('OnDragStart', begin_drag)
	hit_area:SetScript('OnClick', function()
		set_value_from_cursor()
		capture:Hide()
	end)
	visual_handle:SetScript('OnMouseDown', begin_drag)
	hit_area:SetScript('OnMouseUp', function()
		set_value_from_cursor()
		capture:Hide()
	end)
	hit_area:SetScript('OnDragStop', function()
		set_value_from_cursor()
		capture:Hide()
	end)
	state.capture = capture
	state.hit_area = hit_area

	local label = parent:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	label:SetPoint('BOTTOMLEFT', slider, 'TOPLEFT', 0, 8)
	label:SetJustifyH('LEFT')
	label:SetHeight(13)
	label:SetFont(font, font_size.small)
	label:SetTextColor(aux.color.label.enabled())

	local editbox = numberbox(parent)
	editbox:SetPoint('LEFT', slider, 'RIGHT', 8, 0)
	set_size(editbox, 49, 22)
	editbox:SetAlignment('CENTER')
	editbox:SetFontSize(17)
	editbox:SetTextInsets(2, 2, 3, 3)
	state.editbox = editbox
	state.label = label
	state.visual = track

	slider_labels[slider] = label
	slider:SetScript('OnHide', function()
		capture:Hide()
		hit_area:Hide()
		track:Hide()
		visual_handle:Hide()
		label:Hide()
		editbox:Hide()
	end)
	slider:SetScript('OnShow', function()
		state.update_visual()
		state.update_hit_area()
		hit_area:Show()
		label:Show()
		editbox:Show()
	end)
	state.update_visual()

	return slider
end

function M.checkbox_get(checkbox)
	return checkbox and checkbox.aux_checked and true or false
end

function M.checkbox_set(checkbox, state)
	if not checkbox then return end
	checkbox.aux_checked = state and true or false
	if checkbox.checked_texture then
		if checkbox.aux_checked then
			checkbox.checked_texture:Show()
		else
			checkbox.checked_texture:Hide()
		end
	end
end

function M.checkbox(parent)
	-- Emberveil neither renders the stock CheckButton textures nor reliably
	-- toggles its checked state. Use a plain Button plus an explicit Lua state.
	local checkbox = CreateFrame('Button', unique_name(), parent)
    set_size(checkbox, 16, 16)

	local visual = CreateFrame('Frame', nil, parent)
	visual:SetPoint('CENTER', checkbox, 'CENTER', 0, 0)
	set_size(visual, 16, 16)
	visual:EnableMouse(false)
	visual:SetFrameLevel(checkbox:GetFrameLevel())
	set_content_style(visual)

	local checked = CreateFrame('Frame', nil, visual)
	checked:SetPoint('CENTER', visual, 'CENTER', 0, 0)
	set_size(checked, 10, 10)
	checked:SetFrameLevel(visual:GetFrameLevel() + 1)
	checked:SetBackdrop{bgFile=[[Interface\Buttons\WHITE8X8]]}
	checked:SetBackdropColor(.85, .72, .15, 1)
	checked:Hide()

	checkbox.checked_texture = checked
	checkbox:SetScript('OnMouseDown', function()
		if arg1 == 'LeftButton' then
			checkbox_set(this, not checkbox_get(this))
		end
	end)
	checkbox:SetScript('OnHide', function()
		visual:Hide()
		if this.label then this.label:Hide() end
	end)
	checkbox:SetScript('OnShow', function()
		visual:Show()
		if this.label then this.label:Show() end
		checkbox_set(this, checkbox_get(this))
	end)
	checkbox.visual = visual
	checkbox_set(checkbox, false)
    return checkbox
end

do
	local editbox = CreateFrame'EditBox'
	editbox:SetAutoFocus(false)
	function M.clear_focus()
		editbox:SetFocus()
		editbox:ClearFocus()
	end
end

function M.percentage_historical(pct, bid)
	local text = (pct > 10000 and '>10000' or pct) .. '%'
	if bid then
		return aux.color.gray(text)
	elseif pct < 50 then
		return aux.color.blue(text)
	elseif pct < 80 then
		return aux.color.green(text)
	elseif pct < 110 then
		return aux.color.yellow(text)
	elseif pct < 135 then
		return aux.color.orange(text)
	else
		return aux.color.red(text)
	end
end


