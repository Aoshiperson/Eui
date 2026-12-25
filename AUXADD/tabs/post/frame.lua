module 'aux.tabs.post'

local aux = require 'aux'
local info = require 'aux.util.info'
local money = require 'aux.util.money'
local gui = require 'aux.gui'
local listing = require 'aux.gui.listing'
local item_listing = require 'aux.gui.item_listing'
local search_tab = require 'aux.tabs.search'

frame = CreateFrame('Frame', nil, aux.frame)
frame:SetAllPoints()
frame:SetScript('OnUpdate', on_update)
frame:Hide()

frame.content = CreateFrame('Frame', nil, frame)
frame.content:SetPoint('TOP', frame, 'TOP', 0, -8)
frame.content:SetPoint('BOTTOMLEFT', aux.frame.content, 'BOTTOMLEFT', 0, 0)
frame.content:SetPoint('BOTTOMRIGHT', aux.frame.content, 'BOTTOMRIGHT', 0, 0)

frame.inventory = gui.panel(frame.content)
frame.inventory:SetWidth(212)
frame.inventory:SetHeight(404)
frame.inventory:SetPoint('TOPLEFT', 0, 0)
frame.inventory:SetPoint('BOTTOMLEFT', 0, 0)

frame.parameters = gui.panel(frame.content)
frame.parameters:SetHeight(173)
frame.parameters:SetPoint('TOPLEFT', frame.inventory, 'TOPRIGHT', 2.5, 0)
frame.parameters:SetPoint('TOPRIGHT', 0, 0)

frame.bid_listing = gui.panel(frame.content)
frame.bid_listing:SetHeight(212)
frame.bid_listing:SetWidth(271.5)
frame.bid_listing:SetPoint('BOTTOMLEFT', frame.inventory, 'BOTTOMRIGHT', 2.5, 0)

frame.buyout_listing = gui.panel(frame.content)
frame.buyout_listing:SetHeight(212)
frame.buyout_listing:SetWidth(271.5)
frame.buyout_listing:SetPoint('BOTTOMRIGHT', 0, 0)

do
    local checkbox = gui.checkbox(frame.inventory)
    checkbox:SetPoint('TOPLEFT', 49, -15)
	checkbox:SetHitRectInsets(-4, -135, -4, -4)
    checkbox:SetScript('OnClick', function()
        refresh = true
    end)
    local label = gui.label(frame.inventory, gui.font_size.small)
    label:SetPoint('LEFT', checkbox, 'RIGHT', 4, 0)
    label:SetWidth(135)
    label:SetHeight(18)
    label:SetJustifyH('LEFT')
    label:SetJustifyV('CENTER')
    label:SetText('Show hidden items')
    checkbox.label = label
    show_hidden_checkbox = checkbox
end

gui.horizontal_line(frame.inventory, -45)

do
	local f = CreateFrame('Frame', nil, frame.inventory)
	f:SetWidth(212)
	f:SetHeight(353)
	f:SetPoint('TOPLEFT', 0, -51)
	f:SetPoint('BOTTOMRIGHT', 0, 0)
	inventory_listing = item_listing.new(
		f,
	    function(item_record, button)
	        if button == 'LeftButton' then
	            update_item(item_record)
	        elseif button == 'RightButton' then
	            aux.set_tab(1)
	            search_tab.set_filter(strlower(info.item(item_record.item_id).name) .. '/exact')
	            search_tab.execute(nil, false)
	        end
	    end,
	    function(item_record)
	        return item_record == selected_item
	    end
	)
end

bid_listing = listing.new(frame.bid_listing)
bid_listing:SetColInfo{
    {name='Auctions', width=.17, align='CENTER'},
    {name='Time\nLeft', width=.11, align='CENTER'},
    {name='Stack\nSize', width=.11, align='CENTER'},
    {name='Auction Bid\n(per item)', width=.4, align='RIGHT'},
    {name='% Hist.\nValue', width=.21, align='CENTER'},
}
bid_listing:SetSelection(function(data)
	return data.record == get_bid_selection() or data.record.historical_value and get_bid_selection() and get_bid_selection().historical_value
end)
bid_listing:SetHandler('OnClick', function(table, row_data, column, button)
	if button == 'RightButton' and row_data.record == get_bid_selection() or row_data.record.historical_value and get_bid_selection() and get_bid_selection().historical_value then
		set_bid_selection()
	else
		set_bid_selection(row_data.record)
	end
	refresh = true
end)
bid_listing:SetHandler('OnDoubleClick', function(table, row_data, column, button)
	gui.slider_set_value(stack_size_slider, row_data.record.stack_size)
	refresh = true
end)

buyout_listing = listing.new(frame.buyout_listing)
buyout_listing:SetColInfo{
	{name='Auctions', width=.17, align='CENTER'},
	{name='Time\nLeft', width=.11, align='CENTER'},
	{name='Stack\nSize', width=.12, align='CENTER'},
	{name='Auction Buyout\n(per item)', width=.4, align='RIGHT'},
	{name='% Hist.\nValue', width=.20, align='CENTER'},
}
buyout_listing:SetSelection(function(data)
	return data.record == get_buyout_selection() or data.record.historical_value and get_buyout_selection() and get_buyout_selection().historical_value
end)
buyout_listing:SetHandler('OnClick', function(table, row_data, column, button)
	if button == 'RightButton' and row_data.record == get_buyout_selection() or row_data.record.historical_value and get_buyout_selection() and get_buyout_selection().historical_value then
		set_buyout_selection()
	else
		set_buyout_selection(row_data.record)
	end
	refresh = true
end)
buyout_listing:SetHandler('OnDoubleClick', function(table, row_data, column, button)
	gui.slider_set_value(stack_size_slider, row_data.record.stack_size)
	refresh = true
end)

do
	status_bar = gui.status_bar(frame)
    status_bar:SetWidth(265)
    status_bar:SetHeight(25)
    status_bar:SetPoint('TOPLEFT', aux.frame.content, 'BOTTOMLEFT', 0, -6)
    status_bar:update_status(1, 1)
    status_bar:set_text('')
end
do
    local btn = gui.button(frame.parameters)
    btn:SetPoint('TOPLEFT', status_bar, 'TOPRIGHT', 5, 0)
    btn:SetText('Post')
    btn:SetScript('OnClick', post_auctions)
    post_button = btn
end
do
    local btn = gui.button(frame.parameters)
    btn:SetPoint('TOPLEFT', post_button, 'TOPRIGHT', 5, 0)
    btn:SetText('Refresh')
    btn:SetScript('OnClick', refresh_button_click)
    refresh_button = btn
end
do
	item = gui.item(frame.parameters)
    item:SetPoint('TOPLEFT', 10, -6)
    item.button:SetScript('OnEnter', function()
        if selected_item then
            info.set_tooltip(selected_item.itemstring, this, 'ANCHOR_RIGHT')
        end
    end)
    item.button:SetScript('OnLeave', function()
        GameTooltip:Hide()
    end)
end
do
    local slider = gui.slider(frame.parameters)
    slider:SetValueStep(1)
    -- Its edit box now shares the same top edge as Unit Starting Price.
    slider:SetPoint('TOPLEFT', 13, -68)
	slider:SetWidth(190)
	gui.refresh_layout(slider)
	gui.slider_set_change(slider, function()
	        -- Changing stack size may only clamp an impossible stack count; it
	        -- must not maximize and overwrite the second slider every time.
	        quantity_update()
	    end)
	local editbox = gui.slider_get_editbox(slider)
	editbox.change = function()
	    set_slider_value(slider, gui.numberbox_get_number(this))
	end
	editbox:SetScript('OnTabPressed', function()
	        if IsShiftKeyDown() then
	            unit_buyout_price_input:FocusLast()
	        elseif gui.slider_get_editbox(stack_count_slider):IsVisible() then
	            gui.slider_get_editbox(stack_count_slider):SetFocus()
        else
            unit_start_price_input:FocusFirst()
        end
    end)
	editbox:SetDigitLimit(3)
	gui.slider_get_label(slider):SetText('Items per Stack')
    stack_size_slider = slider
end
do
    local slider = gui.slider(frame.parameters)
    slider:SetValueStep(1)
    -- Align this edit box with Unit Buyout Price.
    slider:SetPoint('TOPLEFT', stack_size_slider, 'BOTTOMLEFT', 0, -35)
	slider:SetWidth(190)
	gui.refresh_layout(slider)
	gui.slider_set_change(slider, function()
	        -- Stack count has no dependent range. Only repaint deposit/buttons.
	        refresh = true
	    end)
	local editbox = gui.slider_get_editbox(slider)
	editbox.change = function()
	    set_slider_value(slider, gui.numberbox_get_number(this))
	    end
	editbox:SetScript('OnTabPressed', function()
	        if IsShiftKeyDown() then
	            gui.slider_get_editbox(stack_size_slider):SetFocus()
        else
            unit_start_price_input:FocusFirst()
        end
    end)
	gui.slider_get_label(slider):SetText('Number of Stacks')
    stack_count_slider = slider
end
do
    local dropdown = gui.dropdown(frame.parameters)
    -- Separate Duration from the quantity row above. The auction panels were
    -- shortened as well, leaving another clear gap below this row.
    dropdown:SetPoint('TOPLEFT', stack_count_slider, 'BOTTOMLEFT', 0, -24)
    dropdown:SetWidth(90)
	gui.refresh_layout(dropdown)
	local dropdown_text = _G[dropdown:GetName() .. 'Text']
	if dropdown_text then
		gui.set_fontstring_bounds(dropdown_text, dropdown, 13, 4, -9, 0)
	end
    local label = gui.label(frame.parameters, gui.font_size.small)
    label:SetPoint('BOTTOMLEFT', dropdown, 'TOPLEFT', -2, 3)
	label:SetWidth(90)
	label:SetHeight(16)
	label:SetJustifyH('LEFT')
	label:SetJustifyV('BOTTOM')
    label:SetText('Duration')
    UIDropDownMenu_Initialize(dropdown, initialize_duration_dropdown)
    dropdown:SetScript('OnShow', function()
        UIDropDownMenu_Initialize(this, initialize_duration_dropdown)
    end)
    duration_dropdown = dropdown
end
do
    local checkbox = gui.checkbox(frame.parameters)
    checkbox:SetPoint('TOPRIGHT', -83, -6)
	checkbox:SetHitRectInsets(-4, -100, -4, -4)
    checkbox:SetScript('OnClick', function()
        local settings = read_settings()
		settings.hidden = gui.checkbox_get(this)
        write_settings(settings)
		-- When hidden items are not being shown, clear the current selection as
		-- well as removing its row. This makes the action immediate and explicit.
		if settings.hidden and not gui.checkbox_get(show_hidden_checkbox) then
			selected_item = nil
		end
        refresh = true
    end)
    local label = gui.label(frame.parameters, gui.font_size.small)
    label:SetPoint('LEFT', checkbox, 'RIGHT', 4, 0)
    label:SetWidth(90)
    label:SetHeight(18)
    label:SetJustifyH('LEFT')
    label:SetJustifyV('CENTER')
    label:SetText('Hide this item')
    checkbox.label = label
    hide_checkbox = checkbox
end

-- A single free-form price box is awkward for auction work and makes locale
-- parsing ambiguous. Keep the stored value in copper, but edit it through
-- separate gold, silver and copper cells.
local function create_money_input(parent, title)
	local input = {}
	local holder = CreateFrame('Frame', nil, parent)
	holder:SetWidth(180)
	holder:SetHeight(22)
	input.frame = holder
	input.boxes = {}

	local specs = {
		{width=76, suffix=money.GOLD_TEXT, letters=7},
		{width=49, suffix=money.SILVER_TEXT, letters=2},
		{width=49, suffix=money.COPPER_TEXT, letters=2},
	}

	for i, spec in ipairs(specs) do
		local box = gui.numberbox(holder)
		box:SetWidth(spec.width)
		box:SetHeight(22)
		box:SetDigitLimit(spec.letters)
		box:SetAlignment('RIGHT')
		box:SetFontSize(17)
		box:SetTextInsets(2, 14, 3, 3)
		box:SetDisplayInsets(2, 14)
		box.select_all_on_focus = true
		if i == 1 then
			box:SetPoint('TOPLEFT', holder, 'TOPLEFT', 0, 0)
		else
			box:SetPoint('TOPLEFT', input.boxes[i - 1], 'TOPRIGHT', 3, 0)
		end
		local suffix = gui.label(box, 13)
		suffix:SetPoint('RIGHT', box, 'RIGHT', -3, 0)
		suffix:SetWidth(10)
		suffix:SetHeight(20)
		suffix:SetJustifyH('RIGHT')
		suffix:SetJustifyV('CENTER')
		suffix:SetText(spec.suffix)
		input.boxes[i] = box
	end

	input.gold = input.boxes[1]
	input.silver = input.boxes[2]
	input.copper = input.boxes[3]

	local title_label = gui.label(holder, gui.font_size.small)
	title_label:SetPoint('BOTTOMLEFT', holder, 'TOPLEFT', 0, 4)
	title_label:SetWidth(180)
	title_label:SetHeight(16)
	title_label:SetJustifyH('LEFT')
	title_label:SetJustifyV('BOTTOM')
	title_label:SetText(title)

	local percentage = gui.label(holder, 14)
	percentage:SetPoint('LEFT', holder, 'RIGHT', 8, 0)
	percentage:SetWidth(50)
	percentage:SetHeight(22)
	percentage:SetJustifyH('CENTER')
	percentage:SetJustifyV('CENTER')
	input.percentage = percentage

	function input:Show()
		self.frame:Show()
	end
	function input:Hide()
		self.frame:Hide()
	end
	function input:FocusFirst()
		self.boxes[1]:SetFocus()
	end
	function input:FocusLast()
		self.boxes[3]:SetFocus()
	end
	function input:IsEditing()
		for _, box in ipairs(self.boxes) do
			if gui.editbox_has_focus(box) then return true end
		end
		return false
	end
	function input:SetAmount(amount, force)
		if self:IsEditing() and not force then return end
		amount = max(0, aux.round(tonumber(amount) or 0))
		local gold, silver, copper = money.to_gsc(amount)
		self.gold:SetNumber(gold)
		self.silver:SetNumber(silver)
		self.copper:SetNumber(copper)
	end
	function input:GetAmount()
		local gold = max(0, floor(gui.numberbox_get_number(self.gold)))
		local silver = max(0, min(99, floor(gui.numberbox_get_number(self.silver))))
		local copper = max(0, min(99, floor(gui.numberbox_get_number(self.copper))))
		return money.from_gsc(gold, silver, copper)
	end
	function input:Commit()
		local amount = self:GetAmount()
		self:SetAmount(amount, true)
		if self.change then self.change(amount) end
		return amount
	end

	for i, box in ipairs(input.boxes) do
		local index = i
		box.change = function()
			input:Commit()
		end
		box.focus_gain = function()
			if input.focus_gain then input.focus_gain() end
		end
		box.enter = function()
			this:ClearFocus()
		end
		box:SetScript('OnTabPressed', function()
			if IsShiftKeyDown() then
				if index > 1 then
					input.boxes[index - 1]:SetFocus()
				elseif input.previous_focus then
					input.previous_focus()
				end
			else
				if index < 3 then
					input.boxes[index + 1]:SetFocus()
				elseif input.next_focus then
					input.next_focus()
				end
			end
		end)
	end

	return input
end

unit_start_price_input = create_money_input(frame.parameters, 'Unit Starting Price')
-- Match the first money-row centre to the Items-per-Stack number field.
unit_start_price_input.frame:SetPoint('TOPRIGHT', frame.parameters, 'TOPRIGHT', -71, -63)
start_price_percentage = unit_start_price_input.percentage
unit_start_price_input.change = function(amount)
	set_bid_selection()
	set_buyout_selection()
	set_unit_start_price(amount)
	refresh = true
end
unit_start_price_input.focus_gain = function()
	-- Manual editing takes ownership of the value immediately. Otherwise a
	-- pending refresh can restore the selected auction price while typing.
	set_bid_selection()
	set_buyout_selection()
end

unit_buyout_price_input = create_money_input(frame.parameters, 'Unit Buyout Price')
-- Match the second money-row centre to the Number-of-Stacks number field.
unit_buyout_price_input.frame:SetPoint('TOPRIGHT', frame.parameters, 'TOPRIGHT', -71, -110)
buyout_price_percentage = unit_buyout_price_input.percentage
unit_buyout_price_input.change = function(amount)
	set_buyout_selection()
	set_unit_buyout_price(amount)
	refresh = true
end
unit_buyout_price_input.focus_gain = function()
	set_buyout_selection()
end

unit_start_price_input.previous_focus = function()
	gui.slider_get_editbox(stack_count_slider):SetFocus()
end
unit_start_price_input.next_focus = function()
	unit_buyout_price_input:FocusFirst()
end
unit_buyout_price_input.previous_focus = function()
	unit_start_price_input:FocusLast()
end
unit_buyout_price_input.next_focus = function()
	gui.slider_get_editbox(stack_size_slider):SetFocus()
end
do
	local label = gui.label(frame.parameters, gui.font_size.medium)
	label:SetPoint('LEFT', duration_dropdown, 'RIGHT', 15, 0)
	label:SetHeight(22)
	label:SetJustifyV('CENTER')
	deposit = label
end
do
	local label = gui.label(frame.parameters, gui.font_size.medium)
	label:SetPoint('LEFT', duration_dropdown, 'LEFT', 277, 0)
	label:SetHeight(22)
	label:SetJustifyV('CENTER')
	vendor_price = label
end

function aux.handle.LOAD()
	if not aux.account_data.post_bid then
		frame.bid_listing:Hide()
		frame.buyout_listing:SetPoint('BOTTOMLEFT', frame.inventory, 'BOTTOMRIGHT', 2.5, 0)
		buyout_listing:SetColInfo{
			{name='Auctions', width=.15, align='CENTER'},
			{name='Time Left', width=.15, align='CENTER'},
			{name='Stack Size', width=.15, align='CENTER'},
			{name='Auction Buyout (per item)', width=.4, align='RIGHT'},
			{name='% Hist. Value', width=.15, align='CENTER'},
		}
	end
end
