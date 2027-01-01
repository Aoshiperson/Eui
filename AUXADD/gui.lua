-- [gui/core.lua]
module 'aux.gui'

do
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
	M.menu = function(...) local arg = { n = select('#', ...), ... }
		HideDropDownMenu(1)
		UIDropDownMenu_Initialize(menu, function()
			for i = 1, #arg, 2 do
				UIDropDownMenu_AddButton({text = arg[i], notCheckable = true, func = arg[i + 1]})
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
	local mt = {__index={}}
	local tab_groups = {}
	function mt.__index:create_tab(text)
		local id = #self._tabs + 1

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

		if #self._tabs == 0 then
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._frame, 'TOPLEFT', 4, -1)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._frame, 'BOTTOMLEFT', 4, 1)
			end
		else
			if self._orientation == 'UP' then
				tab:SetPoint('BOTTOMLEFT', self._tabs[#self._tabs], 'BOTTOMRIGHT', 4, 0)
			elseif self._orientation == 'DOWN' then
				tab:SetPoint('TOPLEFT', self._tabs[#self._tabs], 'TOPRIGHT', 4, 0)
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
		for _, tab in pairs(self._tabs) do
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
			_tabs = {},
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
end

-- [frame.lua]
module 'aux'

do
local gui = require 'aux.gui'
local scan = require 'aux.core.scan'
local stock_return_button

-- Emberveil forwards keys to game bindings even while an addon EditBox has
-- focus. Override-binding APIs are absent in this client, but the ordinary
-- binding API is present. Snapshot every keyboard binding while AUX is open,
-- clear it only in memory, and restore the exact command when AUX closes.
local suspended_bindings

local function is_keyboard_key(key)
	if not key or key == '' then return false end
	local upper = strupper(tostring(key))
	return not strfind(upper, 'BUTTON') and not strfind(upper, 'MOUSEWHEEL')
end

local function restore_keyboard_bindings()
	if not suspended_bindings or not SetBinding then return end
	for key, command in pairs(suspended_bindings) do
		pcall(SetBinding, key, command)
	end
	suspended_bindings = nil
end

local function reassert_suspended_bindings()
	if not suspended_bindings or not SetBinding then return end
	for key in pairs(suspended_bindings) do
		local action = GetBindingAction and GetBindingAction(key) or nil
		if not GetBindingAction or action ~= '' then
			pcall(SetBinding, key)
		end
	end
end

local function suspend_keyboard_bindings()
	if suspended_bindings then
		reassert_suspended_bindings()
		return
	end
	if not SetBinding or not GetNumBindings or not GetBinding then return end
	local ok, count = pcall(GetNumBindings)
	count = tonumber(count)
	if not ok or not count or count < 1 then return end

	local bindings = {}
	local function remember(key, command)
		if is_keyboard_key(key) and command and command ~= '' then
			bindings[key] = command
		end
	end
	for index = 1, count do
		local command_ok, command, key1, key2 = pcall(GetBinding, index)
		if command_ok and command and command ~= '' then
			remember(key1, command)
			remember(key2, command)
			-- The official Emberveil API returns every chord here, whereas
			-- GetBinding(index) exposes only the first two.
			if GetBindingKey then
				local keys = {pcall(GetBindingKey, command)}
				if keys[1] then
					for key_index = 2, #keys do
						remember(keys[key_index], command)
					end
				end
			end
		end
	end

	suspended_bindings = bindings
	reassert_suspended_bindings()
end

-- EditBoxes call this again when they gain focus. This closes the small gap
-- left by another addon reloading the live binding profile while AUX is open.
M.suspend_keyboard_bindings = suspend_keyboard_bindings
M.restore_keyboard_bindings = restore_keyboard_bindings

function show_stock_ui()
	gui.release_slider_mouse_capture()
	scan.abort()
	if not stock_return_button then
		stock_return_button = gui.button(AuctionFrame, gui.font_size.small)
		gui.set_size(stock_return_button, 70, 22)
		stock_return_button:SetPoint('TOPRIGHT', AuctionFrame, 'TOPRIGHT', -42, -13)
		stock_return_button:SetText('AUXADD')
		stock_return_button:SetFrameLevel(AuctionFrame:GetFrameLevel() + 10)
		stock_return_button:SetScript('OnClick', function()
			if not initialization_ready() then
				print('AUXADD 初始化未完成，暂时不可用。更新插件后请重启游戏。')
				return
			end
			showing_blizzard_ui = nil
			AuctionFrame:Hide()
			frame:Show()
		end)
	end
	if initialization_ready() then
		stock_return_button:Show()
	else
		stock_return_button:Hide()
	end
	showing_blizzard_ui = true
	frame:Hide()
	ShowUIPanel(AuctionFrame)
end

function handle.LOAD()
	for _, v in ipairs(tab_info) do
		tabs:create_tab(v.name)
	end
end

do
	local frame = CreateFrame('Frame', 'aux_frame', UIParent)
	tinsert(UISpecialFrames, 'aux_frame')
	gui.set_window_style(frame)
	gui.set_size(frame, 768, 447)
	frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
	frame:SetFrameStrata('DIALOG')
	frame:SetFrameLevel(10)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', function() this:StartMoving() end)
	frame:SetScript('OnDragStop', function() this:StopMovingOrSizing() end)
	-- Make the whole auction window modal. Emberveil forwards clicks through
	-- ordinary addon Frames, including into the 3D world, so a real full-screen
	-- Button must sit below AUX while it is visible.
	local screen_blocker = CreateFrame('Button', 'aux_screen_mouse_blocker', UIParent, 'UIPanelButtonTemplate')
	screen_blocker:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 0, 0)
	screen_blocker:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', 0, 0)
	screen_blocker:SetFrameStrata('DIALOG')
	screen_blocker:SetFrameLevel(9)
	screen_blocker:EnableMouse(true)
	screen_blocker:RegisterForClicks('LeftButtonDown', 'LeftButtonUp', 'RightButtonDown', 'RightButtonUp')
	screen_blocker:SetNormalTexture(nil)
	screen_blocker:SetPushedTexture(nil)
	screen_blocker:SetHighlightTexture(nil)
	screen_blocker:SetDisabledTexture(nil)
	screen_blocker:SetScript('OnClick', function() end)
	screen_blocker:Hide()

	-- A second catcher covers transparent gaps inside the AUX frame.
	local mouse_blocker = CreateFrame('Button', 'aux_modal_mouse_blocker', frame, 'UIPanelButtonTemplate')
	mouse_blocker:SetPoint('CENTER', frame, 'CENTER', 0, 0)
	mouse_blocker:SetWidth(frame:GetWidth())
	mouse_blocker:SetHeight(frame:GetHeight())
	-- Keep the real Button catcher above the window/background but below every
	-- child control. At +1 it tied with bottom buttons and won hit testing on
	-- Emberveil, making Close and Blizzard UI appear clickable but do nothing.
	mouse_blocker:SetFrameLevel(frame:GetFrameLevel())
	mouse_blocker:EnableMouse(true)
	mouse_blocker:RegisterForClicks('LeftButtonDown', 'LeftButtonUp', 'RightButtonDown', 'RightButtonUp')
	mouse_blocker:SetNormalTexture(nil)
	mouse_blocker:SetPushedTexture(nil)
	mouse_blocker:SetHighlightTexture(nil)
	mouse_blocker:SetDisabledTexture(nil)
	mouse_blocker:SetScript('OnClick', function() end)
	mouse_blocker:RegisterForDrag('LeftButton')
	mouse_blocker:SetScript('OnDragStart', function() frame:StartMoving() end)
	mouse_blocker:SetScript('OnDragStop', function() frame:StopMovingOrSizing() end)
	frame:Hide()
	frame:SetScript('OnShow', function()
		if not initialization_ready() then
			if AuctionFrame then
				show_stock_ui()
			end
			return
		end
		screen_blocker:Show()
		PlaySound('AuctionWindowOpen')
	end)
	frame:SetScript('OnUpdate', nil)
	frame:SetScript('OnHide', function()
		gui.release_slider_mouse_capture()
		screen_blocker:Hide()
		restore_keyboard_bindings()
		PlaySound('AuctionWindowClose')
		if not showing_blizzard_ui then
			close_auction_house()
		end
	end)
	frame.content = CreateFrame('Frame', nil, frame)
	frame.content:SetFrameLevel(frame:GetFrameLevel() + 2)
	frame.content:SetPoint('TOPLEFT', 4, -80)
	frame.content:SetPoint('BOTTOMRIGHT', -4, 35)
	M.frame = frame
end
do
	tabs = gui.tabs(frame, 'DOWN')
	tabs._on_select = function(id)
		gui.release_slider_mouse_capture()
		on_tab_click(id)
	end
	function M.set_tab(id) tabs:select(id) end
end
do
	local btn = gui.button(frame)
	btn:SetFrameLevel(frame:GetFrameLevel() + 20)
	btn:SetPoint('BOTTOMRIGHT', -5, 5)
	gui.set_size(btn, 60, 24)
	btn:SetText('关闭')
	btn:SetScript('OnClick', function() frame:Hide() end)
	close_button = btn
end
do
	local btn = gui.button(frame, gui.font_size.small)
	btn:SetFrameLevel(frame:GetFrameLevel() + 20)
	btn:SetPoint('RIGHT', close_button, 'LEFT' , -5, 0)
	gui.set_size(btn, 60, 24)
	btn:SetText(color.blizzard'暴雪界面')
	btn:SetScript('OnClick',function()
		if AuctionFrame:IsVisible() then
			if initialization_ready() then
				AuctionFrame:Hide()
				frame:Show()
			end
		else
			show_stock_ui()
		end
	end)
end
do
	-- A real but disabled button directly below the lower-right corner, mirroring
	-- the navigation tabs that extend below the lower-left corner.
	local credit = gui.button(frame, gui.font_size.small)
	credit:SetFrameLevel(frame:GetFrameLevel() + 20)
	credit:SetPoint('TOPRIGHT', frame, 'BOTTOMRIGHT', -5, 1)
	gui.set_size(credit, 125, 24)
	credit:SetText('Emberveil 精简汉化版')
	credit:Disable()
end
end

-- [gui/listing.lua]
module 'aux.gui.listing'

do
local aux = require 'aux'
local gui = require 'aux.gui'

local ROW_HEIGHT = 15
local ROW_TEXT_SIZE = 14
-- Keep two-line column titles inside the header on Emberveil.
local HEAD_HEIGHT = 33
local HEAD_SPACE = 2
local DEFAULT_COL_INFO = {{width=1}}

-- Emberveil frame objects cannot reliably retain Lua tables.  Keep every
-- controller and row collection in ordinary Lua state instead.
local controller_by_frame = {}
local row_state = {}
local cell_state = {}

local handlers = {
    OnEnter = function()
		local state = row_state[this]
		local st = state and state.st
		if not state or not st then return end
		state.mouseover = true
		if not state.data then return end
		if not st.highlightDisabled then
			state.highlight:Show()
		end

		local handler = st.handlers.OnEnter
		if handler then
			handler(st, state.data, this)
		end
    end,

    OnLeave = function()
		local state = row_state[this]
		local st = state and state.st
		if not state or not st then return end
		state.mouseover = false
		if not state.data then return end
		if not (st.selected and st.selected(state.data)) then
			state.highlight:Hide()
		end

		local handler = st.handlers.OnLeave
		if handler then
			handler(st, state.data, this)
		end
    end,

    OnClick = function()
		local state = row_state[this]
		local st = state and state.st
		if not state or not st or not state.data then return end
		local handler = st.handlers.OnClick
		if handler then
			handler(st, state.data, this, arg1)
		end
    end,

	OnDoubleClick = function()
		local state = row_state[this]
		local st = state and state.st
		if not state or not st or not state.data then return end

		local handler = st.handlers.OnDoubleClick
		if handler then
			handler(st, state.data, this, arg1)
		end
	end,
}

local methods = {
    Update = function(self)
	    if #self.colInfo > 1 or self.colInfo[1].name then
		    self.headHeight = HEAD_HEIGHT
	    else
		    self.headHeight = 0
	    end

	    if #(self.rowData or {}) > self.numRows then
		    self.contentFrame:SetPoint('BOTTOMRIGHT', -15, 0)
	    else
		    self.contentFrame:SetPoint('BOTTOMRIGHT', 0, 0)
	    end

	    local width = self.contentFrame:GetRight() - self.contentFrame:GetLeft()

	    while #self.headCols < #self.colInfo do
		    self:AddColumn()
	    end

	    for i, col in pairs(self.headCols) do
		    if self.colInfo[i] then
			    col:Show()
			    col:SetWidth(self.colInfo[i].width * width)
			    col:SetHeight(self.headHeight)
				gui.set_fontstring_bounds(cell_state[col].text, col, 1, 1, 0, 0)
			    cell_state[col].text:SetText(self.colInfo[i].name or '')
			    cell_state[col].text:SetJustifyH(self.colInfo[i].headAlign or 'CENTER')
		    else
			    col:Hide()
		    end
	    end

	    while #self.rows < self.numRows do
		    self:AddRow()
	    end

	    for i, row in pairs(self.rows) do
		    if i > self.numRows then
			    row_state[row].data = nil
			    row:Hide()
		    else
			    row:Show()
			    while #row_state[row].cols < #self.colInfo do
				    self:AddCell(i)
			    end
			    for j, col in pairs(row_state[row].cols) do
				    if self.headCols[j] and self.colInfo[j] then
					    col:Show()
					    col:SetWidth(self.colInfo[j].width * width)
						gui.set_fontstring_bounds(cell_state[col].text, col, 1, 1)
						cell_state[col].text:SetJustifyH(self.colInfo[j].align or 'LEFT')
				    else
					    col:Hide()
				    end
			    end
		    end
	    end
	    
        if not self.rowData then return end
        FauxScrollFrame_Update(self.scrollFrame, #self.rowData, self.numRows, ROW_HEIGHT)
        local offset = FauxScrollFrame_GetOffset(self.scrollFrame)
        self.offset = offset

        for i = 1, self.numRows do
	        local row = self.rows[i]
	        row_state[row].data = nil
            if i > #self.rowData then
	            row:Hide()
            else
	            row:Show()
                local data = self.rowData[i + offset]
                if not data then break end
	            row_state[row].data = data

	            if row_state[row].mouseover or self.selected and self.selected(data) then
	                row_state[row].highlight:Show()
	            else
	                row_state[row].highlight:Hide()
	            end

	            for j, col in pairs(row_state[row].cols) do
	                if self.colInfo[j] then
	                    local colData = data.cols[j]
	                    if type(colData.value) == 'function' then
	                        cell_state[col].text:SetText(colData.value(unpack(colData.args)))
	                    else
	                        cell_state[col].text:SetText(colData.value)
                        end
                    end
                end
            end
        end
    end,

    SetData = function(self, rowData)
	    for _, row in pairs(self.rowData or {}) do
		    for _, col in pairs(row.cols) do  end
	    end
        self.rowData = rowData
        self.updateSort = true
        self:Update()
    end,

    AddColumn = function(self)
        local colNum = #self.headCols + 1
        local col = CreateFrame('Frame', nil, self.contentFrame)
        if colNum == 1 then
            col:SetPoint('TOPLEFT', 0, 0)
        else
            col:SetPoint('TOPLEFT', self.headCols[colNum - 1], 'TOPRIGHT')
        end
	    local text = col:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	    text:SetFont(gui.font, 12)
		text:SetJustifyV('CENTER')
	    text:SetTextColor(aux.color.label.enabled())
	    cell_state[col] = {text=text, st=self}

	    local tex = col:CreateTexture(nil, 'BACKGROUND')
	    tex:SetAllPoints()
	    tex:SetTexture([[Interface/AddOns/AUXADD/WORLDSTATEFINALSCORE-HIGHLIGHT]])
	    tex:SetTexCoord(.017, 1, .083, .909)
	    tex:SetAlpha(.5)

        tinsert(self.headCols, col)
        
	    for i, row in pairs(self.rows) do
	        while #row_state[row].cols < #self.headCols do
	            self:AddCell(i)
            end
        end
    end,

    AddCell = function(self, rowNum)
        local row = self.rows[rowNum]
	    local colNum = #row_state[row].cols + 1
        local cell = CreateFrame('Frame', nil, row)
        local text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	    cell_state[cell] = {text=text, st=self}
        text:SetFont(gui.font, ROW_TEXT_SIZE)
        text:SetJustifyV('CENTER')
        cell:SetHeight(ROW_HEIGHT)
	    if colNum == 1 then
	        cell:SetPoint('TOPLEFT', 0, 0)
        else
	        cell:SetPoint('TOPLEFT', row_state[row].cols[colNum - 1], 'TOPRIGHT')
	    end
	    tinsert(row_state[row].cols, cell)
    end,

    AddRow = function(self)
        local row = CreateFrame('Button', nil, self.contentFrame)
        row:SetHeight(ROW_HEIGHT)
        row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
        for name, func in pairs(handlers) do
	        row:SetScript(name, func)
        end
        local rowNum = #self.rows + 1
        if rowNum == 1 then
            row:SetPoint('TOPLEFT', 0, -(self.headHeight + HEAD_SPACE))
            row:SetPoint('TOPRIGHT', 0, -(self.headHeight + HEAD_SPACE))
        else
            row:SetPoint('TOPLEFT', 0, -(self.headHeight + HEAD_SPACE + (rowNum - 1) * ROW_HEIGHT))
            row:SetPoint('TOPRIGHT', 0, -(self.headHeight + HEAD_SPACE + (rowNum - 1) * ROW_HEIGHT))
        end
		local highlight = row:CreateTexture(nil, 'HIGHLIGHT')
        highlight:SetAllPoints()
        highlight:SetTexture(1, .9, 0, .4)
        highlight:Hide()
	    row_state[row] = {highlight=highlight, st=self, cols={}}
	    self.rows[rowNum] = row
        for _ = 1, #self.colInfo do
            self:AddCell(rowNum)
        end
    end,

	SetSelection = function(self, f)
		self.selected = f
	end,

    SetHandler = function(self, event, handler)
	    self.handlers[event] = handler
    end,

    SetColInfo = function(self, colInfo)
        colInfo = colInfo or DEFAULT_COL_INFO
        self.colInfo = colInfo
        self:Update()
    end,
}

function M.new(parent)
	local frame = CreateFrame('Frame', gui.unique_name(), parent)
	frame:SetAllPoints()
	local st = {frame=frame}
	controller_by_frame[frame] = st

    st.numRows = max(floor((parent:GetHeight() - HEAD_HEIGHT - HEAD_SPACE) / ROW_HEIGHT), 0)

	local contentFrame = CreateFrame('Frame', nil, frame)
    contentFrame:SetPoint('TOPLEFT', 0, 0)
    contentFrame:SetPoint('BOTTOMRIGHT', 0, 0)
    st.contentFrame = contentFrame

	local scrollFrame = CreateFrame('ScrollFrame', frame:GetName() .. 'ScrollFrame', frame, 'FauxScrollFrameTemplate')
    scrollFrame:SetScript('OnVerticalScroll', function()
        FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, function() st:Update() end)
    end)
    scrollFrame:SetAllPoints(contentFrame)
    st.scrollFrame = scrollFrame

    local scroll_bar = _G[scrollFrame:GetName() .. 'ScrollBar']
    scroll_bar:ClearAllPoints()
	    scroll_bar:SetPoint('TOPRIGHT', frame, -4, -HEAD_HEIGHT)
	    scroll_bar:SetPoint('BOTTOMRIGHT', frame, -4, 4)
    scroll_bar:SetWidth(10)
    local thumbTex = scroll_bar:GetThumbTexture()
    thumbTex:SetPoint('CENTER', 0, 0)
    thumbTex:SetTexture(aux.color.content.background())
    thumbTex:SetHeight(150)
    thumbTex:SetWidth(scroll_bar:GetWidth())
--    _G[scroll_bar:GetName() .. 'ScrollUpButton']:Hide()
--    _G[scroll_bar:GetName() .. 'ScrollDownButton']:Hide()

	setmetatable(st, {__index=methods})
	function st:Show() self.frame:Show() end
	function st:Hide() self.frame:Hide() end
	function st:IsVisible() return self.frame:IsVisible() end
	
    st.headCols = {}
    st.rows = {}
    st.handlers = {}
    st.colInfo = DEFAULT_COL_INFO

    return st
end
end

-- [gui/item_listing.lua]
module 'aux.gui.item_listing'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local gui = require 'aux.gui'

local ROW_HEIGHT = 39
local row_records = {}
local row_visuals = {}

function M:render()
	self:ensure_rows()
	local item_records = self.item_records or {}

	self.content_frame:ClearAllPoints()
	self.content_frame:SetPoint('TOPLEFT', 0, 0)
	if #item_records > #self.rows then
		self.content_frame:SetPoint('BOTTOMRIGHT', -15, 0)
	else
		self.content_frame:SetPoint('BOTTOMRIGHT', 0, 0)
	end

	-- The item widget defaults to 260px, while the Post inventory panel is
	-- narrower. Give every row an explicit width so long names wrap before the
	-- scrollbar instead of continuing outside the panel.
	local scrollbar_space = #item_records > #self.rows and 19 or 4
	local item_width = max(1, self.parent:GetWidth() - scrollbar_space)
	for _, row in pairs(self.rows) do
		row.item:SetWidth(item_width)
		gui.refresh_layout(row.item)
	end

	FauxScrollFrame_Update(self.scroll_frame, #item_records, #self.rows, ROW_HEIGHT)
	local offset = FauxScrollFrame_GetOffset(self.scroll_frame)

	local rows = self.rows

	for i, row in pairs(rows) do
		local item_record = item_records[i + offset]

		if item_record then
			row_records[row] = item_record
			if self.selected and self.selected(item_record) or row_visuals[row].mouseover then
				row_visuals[row].highlight:Show()
			elseif not row_visuals[row].mouseover then
				row_visuals[row].highlight:Hide()
			end
			row.item.texture:SetTexture(item_record.texture)
			row.item.name:SetText('[' .. item_record.name .. ']')
			local color = ITEM_QUALITY_COLORS[item_record.quality]
			row.item.name:SetTextColor(color.r, color.g, color.b)
			if item_record.aux_quantity > 1 then
				row.item.count:SetText(item_record.aux_quantity)
			else
				row.item.count:SetText()
			end
            row:Show()
		else
			row_records[row] = nil
			row:Hide()
		end
	end

	if #item_records == 0 then
		self.empty_label:Show()
	else
		self.empty_label:Hide()
	end
end

function M.new(parent, on_click, selected)
	local content_frame = CreateFrame('Frame', nil, parent)
	content_frame:SetAllPoints()

	local item_listing
	local scroll_frame = CreateFrame('ScrollFrame', gui.unique_name(), parent, 'FauxScrollFrameTemplate')
	scroll_frame:SetScript('OnVerticalScroll', function()
		FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, function() render(item_listing) end)
	end)
	scroll_frame:SetAllPoints(content_frame)

	local scroll_bar = _G[scroll_frame:GetName() .. 'ScrollBar']
	scroll_bar:ClearAllPoints()
	scroll_bar:SetPoint('TOPRIGHT', parent, -4, -16)
	scroll_bar:SetPoint('BOTTOMRIGHT', parent, -4, 16)
	scroll_bar:SetWidth(10)
	local thumbTex = scroll_bar:GetThumbTexture()
	thumbTex:SetPoint('CENTER', 0, 0)
	thumbTex:SetTexture(aux.color.content.background())
	thumbTex:SetHeight(150)
	thumbTex:SetWidth(scroll_bar:GetWidth())
--	_G[scroll_bar:GetName() .. 'ScrollUpButton']:Hide()
--	_G[scroll_bar:GetName() .. 'ScrollDownButton']:Hide()

	local rows = {}
	local function create_row(row_index)
		local row = CreateFrame('Frame', nil, content_frame)
		row:SetHeight(ROW_HEIGHT)
		row:SetPoint('TOPLEFT', content_frame, 0, -((row_index - 1) * ROW_HEIGHT))
		row:SetPoint('TOPRIGHT', content_frame, 0, -((row_index - 1) * ROW_HEIGHT))
		row:EnableMouse(true)
		row:SetScript('OnMouseUp', function()
			if row_records[this] then
				on_click(row_records[this], arg1)
			end
		end)
		row:SetScript('OnEnter', function()
			row_visuals[row].mouseover = true
			row_visuals[row].highlight:Show()
		end)
		row:SetScript('OnLeave', function()
			row_visuals[row].mouseover = false
			if not selected(row_records[row]) then
				row_visuals[row].highlight:Hide()
			end
		end)

		row.item = gui.item(row)
		row.item:SetPoint('LEFT', 2, 0)
		row.item:SetWidth(max(1, parent:GetWidth() - 4))
		row.item:SetHeight(ROW_HEIGHT)
		gui.refresh_layout(row.item)
		row.item.button:SetScript('OnClick', function()
			if row_records[row] then
				on_click(row_records[row], arg1)
			end
		end)
		row.item.button:SetScript('OnEnter', function()
			local item_record = row_records[row]
			if item_record then
				row_visuals[row].mouseover = true
				row_visuals[row].highlight:Show()
				info.set_tooltip(item_record.itemstring, this, 'ANCHOR_RIGHT')
			end
		end)
		row.item.button:SetScript('OnLeave', function()
			row_visuals[row].mouseover = false
			if not selected(row_records[row]) then
				row_visuals[row].highlight:Hide()
			end
			GameTooltip:Hide()
		end)

		local highlight = row:CreateTexture(nil, 'BACKGROUND')
		highlight:SetAllPoints(row)
		highlight:Hide()
		highlight:SetTexture(1, .9, 0, .4)
		row_visuals[row] = {highlight=highlight}

		rows[row_index] = row
		return row
	end

	local empty_label = gui.label(content_frame, gui.font_size.small)
	empty_label:SetPoint('CENTER', content_frame, 'CENTER', 0, 0)
	empty_label:SetText('背包中没有可拍卖的物品')
	empty_label:Hide()

	item_listing = {
		parent = parent,
		selected = selected,
		content_frame = content_frame,
		scroll_frame = scroll_frame,
		rows = rows,
		empty_label = empty_label,
	}

	function item_listing:ensure_rows()
		-- Hidden, fully anchored frames report height 0 while the addon is
		-- loading on Emberveil. Allocate rows after the Post tab has a size.
		local height = min(self.content_frame:GetHeight() or 0, self.parent:GetHeight() or 0)
		local required = max(1, floor(height / ROW_HEIGHT))
		while #self.rows < required do
			create_row(#self.rows + 1)
		end
	end

	return item_listing
end

function M.populate(item_listing, item_records)
	item_listing.item_records = item_records
	render(item_listing)
end
end

-- [gui/auction_listing.lua]
module 'aux.gui.auction_listing'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local sort_util = require 'aux.util.sort'
local money = require 'aux.util.money'
local history = require 'aux.core.history'
local gui = require 'aux.gui'

local price_per_unit = false

-- Emberveil renders multiline FontStrings lower than the stock 1.12 client.
-- Give both header lines enough vertical room without enlarging auction rows.
local HEAD_HEIGHT = 33
local HEAD_SPACE = 2
local header_state = {}
local row_state = {}
local cell_text = {}
local item_cell_state = {}
local money_cell_state = {}

local function money_column_init(rt, cell)
	local font_size = 11
	local icon_size = 10

	local c_icon = cell:CreateTexture(nil, 'OVERLAY')
	c_icon:SetWidth(icon_size)
	c_icon:SetHeight(icon_size)
	c_icon:SetPoint('RIGHT', cell, 'RIGHT', -2, 0)
	c_icon:SetTexture([[Interface/MoneyFrame/UI-MoneyIcons]])
	c_icon:SetTexCoord(0.5, 0.75, 0, 1)

	local c_text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	c_text:SetFont(gui.font, font_size)
	c_text:SetJustifyH('RIGHT')
	c_text:SetJustifyV('CENTER')
	c_text:SetWidth(16)
	c_text:SetHeight(rt.ROW_HEIGHT)
	c_text:SetPoint('RIGHT', c_icon, 'LEFT', -1, 0)

	local s_icon = cell:CreateTexture(nil, 'OVERLAY')
	s_icon:SetWidth(icon_size)
	s_icon:SetHeight(icon_size)
	s_icon:SetPoint('RIGHT', c_text, 'LEFT', 2, 0)
	s_icon:SetTexture([[Interface/MoneyFrame/UI-MoneyIcons]])
	s_icon:SetTexCoord(0.25, 0.5, 0, 1)

	local s_text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	s_text:SetFont(gui.font, font_size)
	s_text:SetJustifyH('RIGHT')
	s_text:SetJustifyV('CENTER')
	s_text:SetWidth(16)
	s_text:SetHeight(rt.ROW_HEIGHT)
	s_text:SetPoint('RIGHT', s_icon, 'LEFT', -1, 0)

	local g_icon = cell:CreateTexture(nil, 'OVERLAY')
	g_icon:SetWidth(icon_size)
	g_icon:SetHeight(icon_size)
	g_icon:SetPoint('RIGHT', s_text, 'LEFT', 2, 0)
	g_icon:SetTexture([[Interface/MoneyFrame/UI-MoneyIcons]])
	g_icon:SetTexCoord(0, 0.25, 0, 1)

	local g_text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
	g_text:SetFont(gui.font, font_size)
	g_text:SetJustifyH('RIGHT')
	g_text:SetJustifyV('CENTER')
	g_text:SetWidth(36)
	g_text:SetHeight(rt.ROW_HEIGHT)
	g_text:SetPoint('RIGHT', g_icon, 'LEFT', -1, 0)

	money_cell_state[cell] = {
		g_icon = g_icon, g_text = g_text,
		s_icon = s_icon, s_text = s_text,
		c_icon = c_icon, c_text = c_text,
	}
end

local function set_money_cell(cell, price, pad, price_color)
	local m = money_cell_state[cell]
	if not m then
		cell.text:SetText(price and money.to_string(price, pad, false, price_color) or '---')
		return
	end
	if not price then
		m.g_icon:Hide(); m.g_text:Hide()
		m.s_icon:Hide(); m.s_text:Hide()
		m.c_icon:Hide(); m.c_text:Hide()
		cell.text:Show()
		cell.text:SetText('---')
		return
	end
	cell.text:Hide()
	local g, s, c = money.to_gsc(abs(price))
	local r, gr, b, a = 1, 1, 1, 1
	if price_color then
		r, gr, b, a = price_color()
	end
	local c_str = (pad and (g > 0 or s > 0)) and format('%02d', c) or tostring(c)
	m.c_text:SetText(c_str)
	m.c_text:SetTextColor(r, gr, b, a)
	m.c_text:Show(); m.c_icon:Show()

	if g > 0 or s > 0 then
		local s_str = (pad and g > 0) and format('%02d', s) or tostring(s)
		m.s_text:SetText(s_str)
		m.s_text:SetTextColor(r, gr, b, a)
		m.s_text:Show(); m.s_icon:Show()
	else
		m.s_text:Hide(); m.s_icon:Hide()
	end

	if g > 0 then
		m.g_text:SetText(tostring(g))
		m.g_text:SetTextColor(r, gr, b, a)
		m.g_text:Show(); m.g_icon:Show()
	else
		m.g_text:Hide(); m.g_icon:Hide()
	end
end

local TIME_LEFT_STRINGS = {
	aux.color.red'30m', -- Short
	aux.color.orange'2h', -- Medium
	aux.color.yellow'8h', -- Long
	aux.color.blue'24h', -- Very Long
}

function item_column_init(rt, cell)
    local spacer = CreateFrame('Frame', nil, cell)
    spacer:SetPoint('TOPLEFT', 0, 0)
    spacer:SetHeight(rt.ROW_HEIGHT)
    spacer:SetWidth(1)

    local iconBtn = CreateFrame('Button', nil, cell)
    iconBtn:SetPoint('TOPLEFT', spacer, 'TOPRIGHT')
    iconBtn:SetHeight(rt.ROW_HEIGHT)
    iconBtn:SetWidth(rt.ROW_HEIGHT)
    iconBtn:SetScript('OnEnter', rt.OnIconEnter)
    iconBtn:SetScript('OnLeave', rt.OnIconLeave)
    iconBtn:SetScript('OnClick', rt.OnIconClick)
    iconBtn:SetScript('OnDoubleClick', rt.OnIconDoubleClick)
    local icon = iconBtn:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('TOPLEFT', 2, -2)
    icon:SetPoint('BOTTOMRIGHT', -2, 2)
    icon:SetTexCoord(.08, .92, .08, .92)

	item_cell_state[cell] = {spacer=spacer, iconBtn=iconBtn, icon=icon}

	local text = cell_text[cell]
	text:ClearAllPoints()
	text:SetPoint('LEFT', iconBtn, 'RIGHT', 2, 0)
	text:SetHeight(max(1, cell:GetHeight() - 2))
end

local function fit_cell_text(cell)
	local text = cell_text[cell]
	local item_state = item_cell_state[cell]
	if item_state then
		text:ClearAllPoints()
		text:SetPoint('LEFT', item_state.iconBtn, 'RIGHT', 2, 0)
		text:SetWidth(max(1, cell:GetWidth() - item_state.spacer:GetWidth() - item_state.iconBtn:GetWidth() - 3))
		text:SetHeight(max(1, cell:GetHeight() - 2))
	else
		gui.set_fontstring_bounds(text, cell, 1, 1)
	end
end

function item_column_fill(cell, record, _, _, _, indented)
	local state = item_cell_state[cell]
	local text = cell_text[cell]
	state.icon:SetTexture(record.texture)
	if indented then
		state.spacer:SetWidth(10)
		state.icon:SetAlpha(.5)
		text:SetAlpha(.7)
	else
		state.spacer:SetWidth(1)
		state.icon:SetAlpha(1)
		text:SetAlpha(1)
	end
	fit_cell_text(cell)
	text:SetText(gsub(record.link, '[%[%]]', ''))
end

M.search_columns = {
    {
        title = '物品',
        width = .31,
        init = item_column_init,
        fill = item_column_fill,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.name, record_b.name, desc)
        end,
    },
    {
        title = '等级',
        width = .04,
        align = 'CENTER',
        fill = function(cell, record)
            local display_level = max(record.level, 1)
            display_level = UnitLevel'player' < record.level and aux.color.red(display_level) or display_level
            cell.text:SetText(display_level)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.level, record_b.level, desc)
        end,
    },
    {
        title = '组数',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record, count, own, expandable)
            local numAuctionsText = expandable and aux.color.link(count) or count
            if own > 0 then
                numAuctionsText = numAuctionsText .. (' ' .. aux.color.yellow('(' .. own .. ')'))
            end
            cell.text:SetText(numAuctionsText)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.EQ
--            if sortKey == 'numAuctions' then
--                if a.children then
--                    aVal = a.totalAuctions
--                    bVal = b.totalAuctions
--                else
--                    aVal = a.numAuctions
--                    bVal = b.numAuctions
--                end
--            end
        end,
    },
    {
        title = '每组',
        width = .05,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(record.aux_quantity)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.aux_quantity, record_b.aux_quantity, desc)
        end,
    },
    {
        title = '剩余\n时间',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(TIME_LEFT_STRINGS[record.duration or 0] or '?')
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.duration, record_b.duration, desc)
        end,
    },
    {
        title = '卖家',
        width = .11,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(info.is_player(record.owner) and (aux.color.yellow(record.owner)) or (record.owner or '?'))
        end,
        cmp = function(record_a, record_b, desc)
            if not record_a.owner and not record_b.owner then
                return sort_util.EQ
            elseif not record_a.owner then
                return sort_util.GT
            elseif not record_b.owner then
                return sort_util.LT
            else
                return sort_util.compare(record_a.owner, record_b.owner, desc)
            end
        end,
    },
    {
        title = {'竞标价\n(单价)', '竞标价\n(总价)'},
        width = .14,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price_color
            if record.high_bidder then
	            price_color = aux.color.green
            elseif record.high_bid ~= 0 then
	            price_color = aux.color.orange
            end
            local price
            if record.high_bidder then
                price = price_per_unit and ceil(record.high_bid / record.aux_quantity) or record.high_bid
            else
                price = price_per_unit and ceil(record.unit_bid_price) or record.bid_price
            end
            set_money_cell(cell, price, true, price_color)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a
            if record_a.high_bidder then
                price_a = price_per_unit and record_a.high_bid / record_a.aux_quantity or record_a.high_bid
            else
                price_a = price_per_unit and record_a.unit_bid_price or record_a.bid_price
            end
            local price_b
            if record_b.high_bidder then
                price_b = price_per_unit and record_b.high_bid / record_b.aux_quantity or record_b.high_bid
            else
                price_b = price_per_unit and record_b.unit_bid_price or record_b.bid_price
            end
            if record_a.high_bidder and not record_b.high_bidder then
	            return sort_util.GT
            elseif record_b.high_bidder and not record_a.high_bidder then
	            return sort_util.LT
            end
            if price_a == price_b then
				if record_a.high_bid == 0 and record_b.high_bid ~= 0 then
		            return sort_util.GT
	            elseif record_b.high_bid == 0 and record_a.high_bid ~= 0 then
		            return sort_util.LT
	            end
            end
            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = {'一口价\n(单价)', '一口价\n(总价)'},
        width = .14,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price = price_per_unit and ceil(record.unit_buyout_price) or record.buyout_price
            set_money_cell(cell, price > 0 and price or nil, true)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a = price_per_unit and record_a.unit_buyout_price or record_a.buyout_price
            local price_b = price_per_unit and record_b.unit_buyout_price or record_b.buyout_price
            price_a = price_a > 0 and price_a or (desc and -aux.huge or aux.huge)
            price_b = price_b > 0 and price_b or (desc and -aux.huge or aux.huge)

            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = '历史\n价%',
        width = .08,
        align = 'CENTER',
        fill = function(cell, record)
            local pct, bidPct = record_percentage(record)
            cell.text:SetText((pct or bidPct) and gui.percentage_historical(pct or bidPct, not pct) or '?')
        end,
        cmp = function(record_a, record_b, desc)
            local pct_a = record_percentage(record_a) or (desc and -aux.huge or aux.huge)
            local pct_b = record_percentage(record_b) or (desc and -aux.huge or aux.huge)
            return sort_util.compare(pct_a, pct_b, desc)
        end,
    },
}

M.auctions_columns = {
    {
        title = '物品',
        width = .35,
        init = item_column_init,
        fill = item_column_fill,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.name, record_b.name, desc)
        end,
    },
    {
        title = '等级',
        width = .035,
        align = 'CENTER',
        fill = function(cell, record)
            local display_level = max(record.level, 1)
            display_level = UnitLevel('player') < record.level and aux.color.red(display_level) or display_level
            cell.text:SetText(display_level)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.level, record_b.level, desc)
        end,
    },
    {
        title = '数量',
        width = .06,
        align = 'CENTER',
        fill = function(cell, record, count, own, expandable)
            local numAuctionsText = expandable and aux.color.link(count) or count
            cell.text:SetText(numAuctionsText)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.EQ
            --            if sortKey == 'numAuctions' then
            --                if a.children then
            --                    aVal = a.totalAuctions
            --                    bVal = b.totalAuctions
            --                else
            --                    aVal = a.numAuctions
            --                    bVal = b.numAuctions
            --                end
            --            end
        end,
    },
    {
        title = '每组\n数量',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(record.aux_quantity)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.aux_quantity, record_b.aux_quantity, desc)
        end,
    },
    {
        title = '剩余\n时间',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(TIME_LEFT_STRINGS[record.duration or 0] or '?')
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.duration, record_b.duration, desc)
        end,
    },
    {
        title = {'竞标价\n(单价)', '竞标价\n(总价)'},
        width = .125,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price
            if record.high_bidder then
                price = price_per_unit and ceil(record.high_bid / record.aux_quantity) or record.high_bid
            else
                price = price_per_unit and ceil(record.start_price / record.aux_quantity) or record.start_price
            end
            set_money_cell(cell, price, true)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a
            if record_a.high_bidder then
                price_a = price_per_unit and record_a.high_bid / record_a.aux_quantity or record_a.high_bid
            else
                price_a = price_per_unit and record_a.start_price / record_b.aux_quantity or record_a.start_price
            end
            local price_b
            if record_b.high_bidder then
                price_b = price_per_unit and record_b.high_bid / record_b.aux_quantity or record_b.high_bid
            else
                price_b = price_per_unit and record_b.start_price / record_b.aux_quantity or record_b.start_price
            end
            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = {'一口价\n(单价)', '一口价\n(总价)'},
        width = .125,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price = price_per_unit and ceil(record.unit_buyout_price) or record.buyout_price
            set_money_cell(cell, price > 0 and price or nil, true)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a = price_per_unit and record_a.unit_buyout_price or record_a.buyout_price
            local price_b = price_per_unit and record_b.unit_buyout_price or record_b.buyout_price
            price_a = price_a > 0 and price_a or (desc and -aux.huge or aux.huge)
            price_b = price_b > 0 and price_b or (desc and -aux.huge or aux.huge)

            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = '最高出价',
        width = .21,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(record.high_bidder or aux.color.red '无人竞标')
        end,
        cmp = function(record_a, record_b, desc)
            if not record_a.high_bidder and not record_b.high_bidder then
                return sort_util.EQ
            elseif not record_a.high_bidder then
                return sort_util.GT
            elseif not record_b.high_bidder then
                return sort_util.LT
            else
                return sort_util.compare(record_a.high_bidder, record_b.high_bidder, desc)
            end
        end,
    },
}

M.bids_columns = {
    {
        title = '物品',
        width = .35,
        init = item_column_init,
        fill = item_column_fill,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.name, record_b.name, desc)
        end,
    },
    {
        title = '数量',
        width = .06,
        align = 'CENTER',
        fill = function(cell, record, count, own, expandable)
            local numAuctionsText = expandable and aux.color.link(count) or count
            cell.text:SetText(numAuctionsText)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.EQ
            --            if sortKey == 'numAuctions' then
            --                if a.children then
            --                    aVal = a.totalAuctions
            --                    bVal = b.totalAuctions
            --                else
            --                    aVal = a.numAuctions
            --                    bVal = b.numAuctions
            --                end
            --            end
        end,
    },
    {
        title = '每组\n数量',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(record.aux_quantity)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.aux_quantity, record_b.aux_quantity, desc)
        end,
    },
    {
        title = '剩余\n时间',
        width = .055,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(TIME_LEFT_STRINGS[record.duration or 0] or '?')
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.duration, record_b.duration, desc)
        end,
    },
    {
        title = '卖家',
        width = .13,
        align = 'CENTER',
        fill = function(cell, record)
            cell.text:SetText(info.is_player(record.owner) and (aux.color.yellow(record.owner)) or (record.owner or '?'))
        end,
        cmp = function(record_a, record_b, desc)
            if not record_a.owner and not record_b.owner then
                return sort_util.EQ
            elseif not record_a.owner then
                return sort_util.GT
            elseif not record_b.owner then
                return sort_util.LT
            else
                return sort_util.compare(record_a.owner, record_b.owner, desc)
            end
        end,
    },
    {
        title = {'竞标价\n(单价)', '竞标价\n(总价)'},
        width = .125,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price
            if record.high_bidder then
                price = price_per_unit and ceil(record.high_bid / record.aux_quantity) or record.high_bid
            else
                price = price_per_unit and ceil(record.unit_bid_price) or record.bid_price
            end
            set_money_cell(cell, price, true)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a
            if record_a.high_bidder then
                price_a = price_per_unit and record_a.high_bid / record_a.aux_quantity or record_a.high_bid
            else
                price_a = price_per_unit and record_a.unit_bid_price or record_a.bid_price
            end
            local price_b
            if record_b.high_bidder then
                price_b = price_per_unit and record_b.high_bid / record_b.aux_quantity or record_b.high_bid
            else
                price_b = price_per_unit and record_b.unit_bid_price or record_b.bid_price
            end
            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = {'一口价\n(单价)', '一口价\n(总价)'},
        width = .125,
        align = 'RIGHT',
        isPrice = true,
        init = money_column_init,
        fill = function(cell, record)
            local price = price_per_unit and ceil(record.unit_buyout_price) or record.buyout_price
            set_money_cell(cell, price > 0 and price or nil, true)
        end,
        cmp = function(record_a, record_b, desc)
            local price_a = price_per_unit and record_a.unit_buyout_price or record_a.buyout_price
            local price_b = price_per_unit and record_b.unit_buyout_price or record_b.buyout_price
            price_a = price_a > 0 and price_a or (desc and -aux.huge or aux.huge)
            price_b = price_b > 0 and price_b or (desc and -aux.huge or aux.huge)

            return sort_util.compare(price_a, price_b, desc)
        end,
    },
    {
        title = '状态',
        width = .115,
        align = 'CENTER',
        fill = function(cell, record)
            local status
            if record.high_bidder then
                status = aux.color.yellow'出价最高'
            else
                status = aux.color.red'已被超过'
            end
            cell.text:SetText(status)
        end,
        cmp = function(record_a, record_b, desc)
            return sort_util.compare(record_a.high_bidder and 1 or 0, record_b.high_bidder and 1 or 0, desc)
        end,
    },
}

function record_percentage(record)
    if not record then return end

    local historical_value = history.value(record.item_key) or 0
    if historical_value > 0 then
        if record.unit_buyout_price > 0 then
            return aux.round(100 * record.unit_buyout_price / historical_value)
        end
        return nil, aux.round(100 * record.unit_bid_price / historical_value)
    end
end

function M.time_left(code)
	return TIME_LEFT_STRINGS[code]
end

function M.row_record(row)
	return row_state[row] and row_state[row].record
end

local methods = {

    ResizeColumns = function(self)
		local weight = 0
		for _, cell in pairs(self.headCells) do
			weight = weight + header_state[cell].column.width
		end
        weight = (self.contentFrame:GetRight() - self.contentFrame:GetLeft()) / weight
		for i, cell in pairs(self.headCells) do
			local width = header_state[cell].column.width * weight
            cell:SetWidth(width)
			local label = header_state[cell].label
			if label then
				gui.set_fontstring_bounds(label, cell, 1, 1, 0, 0)
			end
			for _, row in pairs(self.rows) do
				local row_cell = row_state[row].cells[i]
				row_cell:SetWidth(width)
				fit_cell_text(row_cell)
            end
        end
    end,

    OnHeadColumnClick = function()
		local button = arg1
		local state = header_state[this]
		local rt = state and state.rt
		if not rt then return end

		if button == 'RightButton' and state.column.isPrice then
			price_per_unit = not price_per_unit
			for _, cell in pairs(rt.headCells) do
				local column = header_state[cell].column
				if column.isPrice then
					header_state[cell].label:SetText(column.title[price_per_unit and 1 or 2])
                end
            end
            rt:SetSort()
            return
        end

        local descending = false
		if #rt.sorts > 0 and rt.sorts[1].index == state.index then
            descending = not rt.sorts[1].descending
        end
		rt:SetSort((descending and -1 or 1) * state.index)
    end,

    OnIconEnter = function()
		local row = this:GetParent().row
		local state = row_state[row]
		if state and state.record then
			GameTooltip:SetOwner(this, 'ANCHOR_RIGHT')
			info.load_tooltip(GameTooltip, state.record.tooltip)
			info.set_shopping_tooltip(state.record.slot)
        end
    end,

    OnIconLeave = function()
        GameTooltip:Hide()
    end,

    UpdateRowInfo = function(self)
	    for _, v in ipairs(self.rowInfo) do
		    if type(v) == 'table' then
			    for _, child in pairs(v.children) do
			    end
		    end
	    end
        aux.wipe(self.rowInfo)
        self.rowInfo.numDisplayRows = 0
        self.isSorted = nil
        self:SetSelectedRecord(nil, true)

	    local records = self.records

    local single_item = not records[1] or aux.all(records, function(record) return record.item_key == records[1].item_key end)

        sort(records, function(a, b) return a.search_signature < b.search_signature or a.search_signature == b.search_signature and tostring(a) < tostring(b) end)

        for i = 1, #records do
            local record = records[i]
            local prevRecord = records[i - 1]
			if self.separate_records then
				-- The owner tab represents cancellable auction instances. Even when
				-- item, stack and prices are identical, each server auction must keep
				-- its own row rather than being collapsed into an "Auctions: N" row.
				tinsert(self.rowInfo, {item_key = record.item_key, expandKey = tostring(record), children = {{count = 1, record = record}}})
				self.rowInfo.numDisplayRows = self.rowInfo.numDisplayRows + 1
            elseif prevRecord and record.search_signature == prevRecord.search_signature then
                -- it's an identical auction to the previous row so increment the number of auctions
                self.rowInfo[#self.rowInfo].children[#self.rowInfo[#self.rowInfo].children].count = self.rowInfo[#self.rowInfo].children[#self.rowInfo[#self.rowInfo].children].count + 1
            elseif not single_item and prevRecord and record.item_key == prevRecord.item_key then
                -- it's the same base item as the previous row so insert a new auction
                tinsert(self.rowInfo[#self.rowInfo].children, {count = 1, record = record})
                if self.expanded[self.rowInfo[#self.rowInfo].expandKey] then
                    self.rowInfo.numDisplayRows = self.rowInfo.numDisplayRows + 1
                end
            else
                -- it's a different base item from the previous row
                tinsert(self.rowInfo, {item_key = record.item_key, expandKey = record.item_key, children = {{count = 1, record = record}}})
                self.rowInfo.numDisplayRows = self.rowInfo.numDisplayRows + 1
            end
        end

	    for _, v in ipairs(self.rowInfo) do
            local totalAuctions, totalPlayerAuctions = 0, 0
            for _, childInfo in pairs(v.children) do
                totalAuctions = totalAuctions + childInfo.count
                if info.is_player(childInfo.record.owner) then
                    totalPlayerAuctions = totalPlayerAuctions + childInfo.count
                end
            end
            v.totalAuctions = totalAuctions
            v.totalPlayerAuctions = totalPlayerAuctions
	    end
    end,

    UpdateRows = function(self)
	    if self.rowInfo.numDisplayRows > #self.rows then
		    self.contentFrame:SetPoint('BOTTOMRIGHT', -15, 0)
	    else
		    self.contentFrame:SetPoint('BOTTOMRIGHT', 0, 0)
	    end
	    self:ResizeColumns()

	    FauxScrollFrame_Update(self.scrollFrame, self.rowInfo.numDisplayRows, #self.rows, self.ROW_HEIGHT)

	    local maxOffset = max(self.rowInfo.numDisplayRows - #self.rows, 0)
	    if FauxScrollFrame_GetOffset(self.scrollFrame) > maxOffset then
		    FauxScrollFrame_SetOffset(self.scrollFrame, maxOffset)
	    end

        for _, cell in pairs(self.headCells) do
            local tex = cell:GetNormalTexture()
			tex:SetTexture[[Interface/AddOns/AUXADD/WORLDSTATEFINALSCORE-HIGHLIGHT]]
            tex:SetTexCoord(.017, 1, .083, .909)
            tex:SetAlpha(.5)
        end

        if #self.sorts > 0 then
            local last_sort = self.sorts[1]
            if last_sort.descending then
                self.headCells[last_sort.index]:GetNormalTexture():SetTexture(.8, .6, 1, .8)
            else
                self.headCells[last_sort.index]:GetNormalTexture():SetTexture(.6, .8, 1, .8)
            end
        end

        if not self.isSorted then
            local function sort_helper(a, b)

                local record_a, record_b
                if a.children then
                    record_a = a.children[1].record
                    record_b = b.children[1].record
                else
                    record_a = a.record
                    record_b = b.record
                end

                for _, sort in pairs(self.sorts) do
                    local ordering = self.columns[sort.index].cmp and self.columns[sort.index].cmp(record_a, record_b, sort.descending) or sort_util.EQ

                    if ordering == sort_util.LT then
                        return true
                    elseif ordering == sort_util.GT then
                        return false
                    end
                end

                return tostring(a) < tostring(b)
            end

            for _, v in ipairs(self.rowInfo) do
                sort(v.children, sort_helper)
            end
            sort(self.rowInfo, sort_helper)
            self.isSorted = true
        end

	    for _, row in pairs(self.rows) do
		    row:Hide()
	    end
        local rowIndex = 1 - FauxScrollFrame_GetOffset(self.scrollFrame)
        for _, v in ipairs(self.rowInfo) do
            if self.expanded[v.expandKey] then
                for j, childInfo in ipairs(v.children) do
                    self:SetRowInfo(rowIndex, childInfo.record, childInfo.count, 0, j > 1, false, v.expandKey)
                    rowIndex = rowIndex + 1
                end
            else
                self:SetRowInfo(rowIndex, v.children[1].record, v.totalAuctions, #v.children > 1 and v.totalPlayerAuctions or 0, false, #v.children > 1, v.expandKey)
                rowIndex = rowIndex + 1
            end
        end
    end,

    SetRowInfo = function(self, rowIndex, record, totalAuctions, totalPlayerAuctions, indented, expandable, expandKey)
        if rowIndex <= 0 or rowIndex > #self.rows then return end
		local row = self.rows[rowIndex]
		local state = row_state[row]
		row:Show()
		if self.selected and (self.separate_records and record == self.selected or not self.separate_records and record.search_signature == self.selected.search_signature) then
			state.highlight:Show()
		else
			state.highlight:Hide()
		end

		state.record = record
		state.expandable = expandable
		state.indented = indented
		state.expandKey = expandKey

		for i, column in pairs(self.columns) do
		    column.fill(state.cells[i], record, totalAuctions, totalPlayerAuctions, expandable, indented)
        end
    end,

    SetSelectedRecord = function(self, record, silent)
        self.selected = record
        local selectedData = self:GetSelection()
        self.selected = selectedData and self.selected or nil

		for _, row in pairs(self.rows) do
			local state = row_state[row]
			if self.selected and state.record and (self.separate_records and state.record == self.selected or not self.separate_records and state.record.search_signature == self.selected.search_signature) then
				state.highlight:Show()
			else
				state.highlight:Hide()
            end
        end

        if not silent and self.handlers.OnSelectionChanged then
            self.handlers.OnSelectionChanged(self, selectedData or nil)
        end
    end,

    Reset = function(self)
        aux.wipe(self.expanded)
        self:UpdateRowInfo()
        self:UpdateRows()
        self:SetSelectedRecord()
    end,

    SetDatabase = function(self, database)
        if database and database ~= self.records then
            self.records = database
        end

        local prevSelectedIndex
		if self.selected then
			for i, row in pairs(self.rows) do
				if row:IsVisible() and row_state[row].record == self.selected then
                    prevSelectedIndex = i
                end
            end
        end

        self:UpdateRowInfo()
        self:UpdateRows()

        if not self.selected and prevSelectedIndex then
            -- try to select the same row
			local row = self.rows[prevSelectedIndex]
			if row and row:IsVisible() and row_state[row].record then
				self:SetSelectedRecord(row_state[row].record)
            end
            if not self.selected then
                -- select the first row
                row = self.rows[1]
				if row and row:IsVisible() and row_state[row].record then
					self:SetSelectedRecord(row_state[row].record)
                end
            end
        end
    end,

    RemoveAuctionRecord = function(self, record)
        local index = aux.key(self.records, record)
        if index then
            tremove(self.records, index)
        end
        self:SetDatabase()
    end,

    ContainsRecord = function(self, record)
        if aux.key(self.records, record) then
            return true
        end
    end,

    SetSort = function(...) local arg = { n = select('#', ...), ... }
	    local self = tremove(arg, 1)
        for _, v in ipairs(arg) do
            for i, sort in pairs(self.sorts) do
                if sort.index == abs(v) then
                    tremove(self.sorts, i)
                    break
                end
            end
            tinsert(self.sorts, 1, {index=abs(v), descending=v < 0})
        end

        self.isSorted = nil
        self:UpdateRows()
    end,

    SetHandler = function(self, event, handler)
        self.handlers[event] = handler
    end,

    GetSelection = function(self)
        if not self.selected then return end
        local selectedData
        for _, v in ipairs(self.rowInfo) do
            for _, childInfo in pairs(v.children) do
				if self.separate_records and childInfo.record == self.selected or not self.separate_records and childInfo.record.search_signature == self.selected.search_signature then
                    selectedData = childInfo
                    break
                end
            end
        end
        return selectedData
    end,
}

local controller_mt = {__index=methods}

local function bind_row_handlers(row, rt)
	row:SetScript('OnEnter', function()
		local state = row_state[this]
		if not state or not state.record then return end
		if rt.expanded[state.expandKey] then
			GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
			GameTooltip:AddLine('双击折叠该物品，仅显示最低价拍卖。', 1, 1, 1, true)
			GameTooltip:Show()
		elseif state.expandable then
			GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
			GameTooltip:AddLine('双击展开该物品，显示全部拍卖。', 1, 1, 1, true)
			GameTooltip:Show()
		end
		state.highlight:Show()
	end)
	row:SetScript('OnLeave', function()
		local state = row_state[this]
		GameTooltip:Hide()
		if state and (not rt.selected or not state.record or rt.separate_records and rt.selected ~= state.record or not rt.separate_records and rt.selected.search_signature ~= state.record.search_signature) then
			state.highlight:Hide()
		end
	end)
	row:SetScript('OnClick', function()
		local state = row_state[this]
		if not state or not state.record then return end
		if IsControlKeyDown() then
			DressUpItemLink(state.record.link)
		elseif IsShiftKeyDown() and ChatFrameEditBox:IsVisible() then
			ChatFrameEditBox:Insert(state.record.link)
		else
			local selection = rt:GetSelection()
			if not selection or selection.record ~= state.record then
				rt:SetSelectedRecord(state.record)
			end
			do (rt.handlers.OnClick or pass)(this, arg1) end
		end
	end)
	row:SetScript('OnDoubleClick', function()
		local state = row_state[this]
		if not state or not state.record then return end
		local expand = not rt.expanded[state.expandKey]
		rt.expanded[state.expandKey] = expand
		rt:UpdateRowInfo()
		rt:UpdateRows()
		if not state.indented then
			rt:SetSelectedRecord(state.record)
		end
	end)
end

function M.new(parent, rows, columns)
	local frame = CreateFrame('Frame', nil, parent)
	local rt = setmetatable({frame=frame}, controller_mt)
	rt.columns = columns
	rt.ROW_HEIGHT = (parent:GetHeight() - HEAD_HEIGHT - HEAD_SPACE) / rows
    rt.expanded = {}
    rt.handlers = {}
    rt.sorts = {}
    rt.records = {}
    rt.rowInfo = {numDisplayRows=0}

	function rt:Show() self.frame:Show() end
	function rt:Hide() self.frame:Hide() end
	function rt:IsVisible() return self.frame:IsVisible() end

	frame:SetScript('OnShow', function()
		for _, cell in pairs(rt.headCells) do
			local column = header_state[cell].column
			if column.isPrice then
				header_state[cell].label:SetText(column.title[price_per_unit and 1 or 2])
            end
        end
    end)

	local contentFrame = CreateFrame('Frame', nil, frame)
    contentFrame:SetPoint('TOPLEFT', 0, 0)
    contentFrame:SetPoint('BOTTOMRIGHT', 0, 0)
    rt.contentFrame = contentFrame

	local scrollFrame = CreateFrame('ScrollFrame', gui.unique_name(), frame, 'FauxScrollFrameTemplate')
    scrollFrame:SetScript('OnVerticalScroll', function()
	    FauxScrollFrame_OnVerticalScroll(rt.ROW_HEIGHT, function() rt:UpdateRows() end)
    end)
    scrollFrame:SetAllPoints(contentFrame)
    rt.scrollFrame = scrollFrame
    FauxScrollFrame_Update(rt.scrollFrame, 0, rows, rt.ROW_HEIGHT)

    local scrollBar = _G[scrollFrame:GetName() .. 'ScrollBar']
    scrollBar:ClearAllPoints()
	scrollBar:SetPoint('TOPRIGHT', frame, -4, -HEAD_HEIGHT)
	scrollBar:SetPoint('BOTTOMRIGHT', frame, -4, 4)
    scrollBar:SetWidth(10)
    local thumbTex = scrollBar:GetThumbTexture()
    thumbTex:SetPoint('CENTER', 0, 0)
    thumbTex:SetTexture(aux.color.content.background())
    thumbTex:SetHeight(150)
    thumbTex:SetWidth(scrollBar:GetWidth())
--    _G[scrollBar:GetName() .. 'ScrollUpButton']:Hide()
--    _G[scrollBar:GetName() .. 'ScrollDownButton']:Hide()

    rt.headCells = {}
    for i, column in ipairs(rt.columns) do
		local name = gui.unique_name()
        local cell = CreateFrame('Button', name, rt.contentFrame, 'UIPanelButtonTemplate')
        cell:SetHeight(HEAD_HEIGHT)
		cell:SetNormalTexture(nil)
		cell:SetPushedTexture(nil)
		cell:SetDisabledTexture(nil)
		cell:SetHighlightTexture(nil)
        if i == 1 then
            cell:SetPoint('TOPLEFT', 0, 0)
        else
            cell:SetPoint('TOPLEFT', rt.headCells[i - 1], 'TOPRIGHT')
        end
		-- Do not use UIPanelButtonTemplate's internal caption: Emberveil gives
		-- single- and multiline captions different baselines. A dedicated region
		-- gives every column exactly the same vertical centre.
		local stock_text = _G[name .. 'Text']
		if stock_text then stock_text:Hide() end
		local text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
		header_state[cell] = {rt=rt, column=column, index=i, label=text}
        cell:RegisterForClicks('LeftButtonUp', 'RightButtonUp')

        cell:SetScript('OnClick', rt.OnHeadColumnClick)

		text:SetJustifyH('CENTER')
		text:SetJustifyV('CENTER')
		text:SetFont(gui.font, 12)
		text:SetTextColor(aux.color.label.enabled())
		if not column.isPrice then text:SetText(column.title or '') end

		local tex = cell:CreateTexture(nil, 'BACKGROUND')
        tex:SetAllPoints()
		tex:SetTexture([[Interface/AddOns/AUXADD/WORLDSTATEFINALSCORE-HIGHLIGHT]])
        tex:SetTexCoord(.017, 1, .083, .909)
        tex:SetAlpha(.5)
        cell:SetNormalTexture(tex)

		local tex = cell:CreateTexture(nil, 'HIGHLIGHT')
        tex:SetAllPoints()
        tex:SetTexture([[Interface\Buttons\UI-Listbox-Highlight]])
        tex:SetTexCoord(.025, .957, .087, .931)
        tex:SetAlpha(.2)
        cell:SetHighlightTexture(tex)

        tinsert(rt.headCells, cell)
    end

    rt.rows = {}
    for i = 1, rows do
        local row = CreateFrame('Button', nil, rt.contentFrame)
		row:SetHeight(rt.ROW_HEIGHT)
		row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		bind_row_handlers(row, rt)
        if i == 1 then
	        row:SetPoint('TOPLEFT', 0, -(HEAD_HEIGHT + HEAD_SPACE))
	        row:SetPoint('TOPRIGHT', 0, -(HEAD_HEIGHT + HEAD_SPACE))
        else
	        row:SetPoint('TOPLEFT', 0, -(HEAD_HEIGHT + HEAD_SPACE + (i - 1) * rt.ROW_HEIGHT))
	        row:SetPoint('TOPRIGHT', 0, -(HEAD_HEIGHT + HEAD_SPACE + (i - 1) * rt.ROW_HEIGHT))
        end
        local highlight = row:CreateTexture()
        highlight:SetAllPoints()
        highlight:SetTexture(1, .9, 0, .5)
        highlight:Hide()
		row_state[row] = {highlight=highlight, cells={}}

		for j, column in ipairs(rt.columns) do
			local cell = CreateFrame('Frame', nil, row)
			local text = cell:CreateFontString(nil, 'OVERLAY', 'GameFontWhite')
			cell_text[cell] = text
			-- Column fill callbacks use cell.text. FontStrings are safe frame values;
			-- only Lua tables are kept in the sidecar maps above.
			cell.text = text
            text:SetFont(gui.font, min(14, rt.ROW_HEIGHT))
            text:SetJustifyH(column.align or 'LEFT')
            text:SetJustifyV('CENTER')
            cell:SetHeight(rt.ROW_HEIGHT)
			cell.row = row

            if j == 1 then
                cell:SetPoint('TOPLEFT', 0, 0)
            else
				cell:SetPoint('TOPLEFT', row_state[row].cells[j - 1], 'TOPRIGHT')
            end

            if mod(j, 2) == 1 then
                local tex = cell:CreateTexture()
                tex:SetAllPoints()
                tex:SetTexture(.3, .3, .3, .2)
            end

            if column.init then
                column.init(rt, cell)
            end

			tinsert(row_state[row].cells, cell)
        end

        if mod(i, 2) == 0 then
            local tex = row:CreateTexture()
            tex:SetAllPoints()
            tex:SetTexture(.3, .3, .3, .3)
        end

        tinsert(rt.rows, row)
    end

	frame:SetAllPoints()
    rt:ResizeColumns()
    return rt
end
end

