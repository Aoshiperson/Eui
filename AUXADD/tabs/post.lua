-- [tabs/post/core.lua]
module 'aux.tabs.post'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local sort_util = require 'aux.util.sort'
local persistence = require 'aux.util.persistence'
local money = require 'aux.util.money'
local scan_util = require 'aux.util.scan'
local post = require 'aux.core.post'
local scan = require 'aux.core.scan'
local history = require 'aux.core.history'
local item_listing = require 'aux.gui.item_listing'
local al = require 'aux.gui.auction_listing'
local gui = require 'aux.gui'

local tab = aux.tab '出售'

local settings_schema = {'tuple', '#', {duration='number'}, {start_price='number'}, {buyout_price='number'}, {hidden='boolean'}}

local scan_id, inventory_records, bid_records, buyout_records = 0, {}, {}, {}
local scan_busy, post_busy = false, false

M.DURATION_2, M.DURATION_8, M.DURATION_24 = 120, 480, 1440

refresh = true

selected_item = nil

function get_default_settings()
	return {duration = aux.account_data.post_duration, start_price = 0, buyout_price = 0, hidden = false}
end

function aux.handle.LOAD2()
	data = aux.faction_data.post
end

function read_settings(item_key)
	item_key = item_key or selected_item.key
	return data[item_key] and persistence.read(settings_schema, data[item_key]) or get_default_settings()
end
function write_settings(settings, item_key)
	item_key = item_key or selected_item.key
	data[item_key] = persistence.write(settings_schema, settings)
end

do
	local bid_selections, buyout_selections = {}, {}
	function get_bid_selection()
		return bid_selections[selected_item.key]
	end
	function set_bid_selection(record)
		bid_selections[selected_item.key] = record
	end
	function get_buyout_selection()
		return buyout_selections[selected_item.key]
	end
	function set_buyout_selection(record)
		buyout_selections[selected_item.key] = record
	end
end

function refresh_button_click()
	if scan_busy or post_busy then return end
	scan.abort(scan_id)
	refresh_entries()
	refresh = true
end

function tab.OPEN()
    frame:Show()
    update_inventory_records()
    refresh = true
end

function tab.CLOSE()
    selected_item = nil
    frame:Hide()
end


function get_unit_start_price()
	return selected_item and read_settings().start_price or 0
end

function set_unit_start_price(amount)
	local settings = read_settings()
	settings.start_price = amount
	write_settings(settings)
end

function get_unit_buyout_price()
	return selected_item and read_settings().buyout_price or 0
end

function set_unit_buyout_price(amount)
	local settings = read_settings()
	settings.buyout_price = amount
	write_settings(settings)
end

function update_inventory_listing()
	local records = aux.values(aux.filter(aux.copy(inventory_records), function(record)
		local settings = read_settings(record.key)
		return record.aux_quantity > 0 and (not settings.hidden or gui.checkbox_get(show_hidden_checkbox))
	end))
	sort(records, function(a, b) return a.name < b.name end)
	item_listing.populate(inventory_listing, records)
end

function update_auction_listing(listing, records, reference)
	local rows = {}
	if selected_item then
		local historical_value = history.value(selected_item.key)
		local stack_size = gui.slider_get_value(stack_size_slider)
		for _, record in pairs(records[selected_item.key] or {}) do
			local price_color = undercut(record, gui.slider_get_value(stack_size_slider), listing == 'bid') < reference and aux.color.red
			local price = record.unit_price * (listing == 'bid' and record.stack_size / gui.slider_get_value(stack_size_slider) or 1)
			tinsert(rows, {
	cols = {
				{value = record.own and aux.color.green(record.count) or record.count},
				{value = al.time_left(record.duration)},
				{value = record.stack_size == stack_size and aux.color.green(record.stack_size) or record.stack_size},
				{value = money.to_string(price, true, nil, price_color)},
				{value = historical_value and gui.percentage_historical(aux.round(price / historical_value * 100)) or '---'}
			},
	record = record,
})
		end
		if historical_value then
			tinsert(rows, {
	cols = {
				{value = '---'},
				{value = '---'},
				{value = '---'},
				{value = money.to_string(historical_value, true, nil, aux.color.green)},
				{value = historical_value and gui.percentage_historical(100) or '---'}
			},
	record = {historical_value = true, stack_size = stack_size, unit_price = historical_value, own = true},
})
		end
		sort(rows, function(a, b)
			return sort_util.multi_lt(
				a.record.unit_price * (listing == 'bid' and a.record.stack_size or 1),
				b.record.unit_price * (listing == 'bid' and b.record.stack_size or 1),

				a.record.historical_value and 1 or 0,
				b.record.historical_value and 1 or 0,

				b.record.own and 0 or 1,
				a.record.own and 0 or 1,

				a.record.stack_size,
				b.record.stack_size,

				a.record.duration,
				b.record.duration
			)
		end)
	end
	if listing == 'bid' then
		bid_listing:SetData(rows)
	elseif listing == 'buyout' then
		buyout_listing:SetData(rows)
	end
end

function update_auction_listings()
	update_auction_listing('bid', bid_records, get_unit_start_price())
	update_auction_listing('buyout', buyout_records, get_unit_buyout_price())
end

function M.select_item(item_key)
    for _, inventory_record in pairs(aux.filter(aux.copy(inventory_records), function(record) return record.aux_quantity > 0 end)) do
        if inventory_record.key == item_key then
            update_item(inventory_record)
            return
        end
    end
end

function price_update()
    if selected_item then
        local historical_value = history.value(selected_item.key)
        if get_bid_selection() or get_buyout_selection() then
	        set_unit_start_price(undercut(get_bid_selection() or get_buyout_selection(), gui.slider_get_value(stack_size_slider), get_bid_selection()))
	        if not unit_start_price_input:IsEditing() then
	            unit_start_price_input:SetAmount(get_unit_start_price())
	        end
        end
        if get_buyout_selection() then
	        set_unit_buyout_price(undercut(get_buyout_selection(), gui.slider_get_value(stack_size_slider)))
	        if not unit_buyout_price_input:IsEditing() then
	            unit_buyout_price_input:SetAmount(get_unit_buyout_price())
	        end
        end
        start_price_percentage:SetText(historical_value and gui.percentage_historical(aux.round(get_unit_start_price() / historical_value * 100)) or '---')
        buyout_price_percentage:SetText(historical_value and gui.percentage_historical(aux.round(get_unit_buyout_price() / historical_value * 100)) or '---')
    end
end

function commit_quantities()
	-- A button click does not always make an Emberveil EditBox lose focus.
	-- Read both visible fields directly so Post uses what the player typed,
	-- even when Enter was not pressed first.
	local requested_stack_size = gui.numberbox_get_number(gui.slider_get_editbox(stack_size_slider))
	local requested_stack_count = gui.numberbox_get_number(gui.slider_get_editbox(stack_count_slider))
	local stack_size = set_slider_value(stack_size_slider, requested_stack_size)
	quantity_update()
	local stack_count = set_slider_value(stack_count_slider, requested_stack_count)
	return stack_size, stack_count
end

function has_autoprice_source(start_price, buyout_price)
	if not selected_item then return false end
	start_price = tonumber(start_price) or get_unit_start_price()
	buyout_price = tonumber(buyout_price) or get_unit_buyout_price()
	if start_price > 0 or buyout_price > 0 then return true end
	if history.value(selected_item.key) or history.market_value(selected_item.key) then return true end
	if selected_item.unit_vendor_price and selected_item.unit_vendor_price > 0 then return true end
	local merchant_sell, merchant_buy = info.merchant_info(selected_item.item_id)
	if (tonumber(merchant_buy) or 0) > 0 then return true end
	if (tonumber(merchant_sell) or 0) > 0 then return true end
	return ShaguTweaks and ShaguTweaks.SellValueDB and (tonumber(ShaguTweaks.SellValueDB[selected_item.item_id]) or 0) > 0 and true or false
end

function post_auctions()
	if selected_item and not scan_busy and not post_busy then
		-- Include the value still being edited when Post is clicked directly.
		unit_start_price_input:Commit()
		unit_buyout_price_input:Commit()
        local unit_start_price = get_unit_start_price()
		local unit_buyout_price = get_unit_buyout_price()
		if unit_buyout_price > 0 and unit_start_price > unit_buyout_price then return end
		if not has_autoprice_source() then
			status_bar:set_text('请输入起拍价或一口价')
			return
		end
		local stack_size, stack_count = commit_quantities()
        local duration = UIDropDownMenu_GetSelectedValue(duration_dropdown)
		local key = selected_item.key

        local duration_code
		if duration == DURATION_2 then
            duration_code = 2
		elseif duration == DURATION_8 then
            duration_code = 3
		elseif duration == DURATION_24 then
            duration_code = 4
		end

		post_busy = true
		status_bar:set_text('正在上架...')
		post_button:Disable()
		refresh_button:Disable()
		post.start(
			key,
			stack_size,
			duration,
            unit_start_price,
            unit_buyout_price,
			stack_count,
			function(posted, actual_unit_start_price, actual_unit_buyout_price, stop_reason)
				post_busy = false
				refresh = true
				if not frame:IsShown() then
					return
				end
				actual_unit_start_price = actual_unit_start_price or unit_start_price
				actual_unit_buyout_price = actual_unit_buyout_price or unit_buyout_price
				for i = 1, posted do
					record_auction(key, stack_size, actual_unit_start_price, actual_unit_buyout_price, duration_code, UnitName'player')
                end
                update_inventory_records()
				local same
                for _, record in pairs(inventory_records) do
                    if record.key == key then
	                    same = record
	                    break
                    end
                end
                if same then
	                update_item(same)
                else
                    selected_item = nil
                end
				status_bar:update_status(1, 1)
				status_bar:set_text(posted > 0 and format('已成功上架 %d 组', posted) or stop_reason or '上架已停止')
			end
		)
	end
end

function M.post_auctions_bind()
	return post_auctions()
end

function validate_parameters()
	if not selected_item or scan_busy or post_busy then
		refresh_button:Disable()
	else
		refresh_button:Enable()
	end
    if not selected_item or scan_busy or post_busy then
        post_button:Disable()
        return
    end
	local pending_start_price = unit_start_price_input:GetAmount()
	local pending_buyout_price = unit_buyout_price_input:GetAmount()
	if pending_buyout_price > 0 and pending_start_price > pending_buyout_price then
        post_button:Disable()
		status_bar:set_text('起拍价高于一口价')
        return
    end
	if not has_autoprice_source(pending_start_price, pending_buyout_price) then
		post_button:Disable()
		status_bar:set_text('请输入起拍价或一口价')
		return
	end
    if gui.slider_get_value(stack_count_slider) == 0 then
        post_button:Disable()
        return
    end
    post_button:Enable()
end

function update_item_configuration()
	if not selected_item then
        refresh_button:Disable()

        item.texture:SetTexture(nil)
        item.count:SetText()
        item.name:SetTextColor(aux.color.label.enabled())
        item.name:SetText('未选择物品')

        unit_start_price_input:Hide()
        unit_buyout_price_input:Hide()
        stack_size_slider:Hide()
        stack_count_slider:Hide()
        deposit:Hide()
		vendor_price:Hide()
        duration_dropdown:Hide()
        hide_checkbox:Hide()
    else
		unit_start_price_input:Show()
        unit_buyout_price_input:Show()
        stack_size_slider:Show()
        stack_count_slider:Show()
        deposit:Show()
		vendor_price:Show()
        duration_dropdown:Show()
        hide_checkbox:Show()

        item.texture:SetTexture(selected_item.texture)
        item.name:SetText('[' .. selected_item.name .. ']')
		do
	        local color = ITEM_QUALITY_COLORS[selected_item.quality]
	        item.name:SetTextColor(color.r, color.g, color.b)
        end
		if selected_item.aux_quantity > 1 then
            item.count:SetText(selected_item.aux_quantity)
		else
            item.count:SetText()
        end

        do
            local deposit_factor = UnitFactionGroup'npc' and .05 or .25
            local duration_factor = UIDropDownMenu_GetSelectedValue(duration_dropdown) / 120
			local stack_size, stack_count = selected_item.max_charges and 1 or gui.slider_get_value(stack_size_slider), gui.slider_get_value(stack_count_slider)
            local amount = floor(selected_item.unit_vendor_price * deposit_factor * stack_size) * stack_count * duration_factor
            deposit:SetText('保管费: ' .. money.to_string(amount, nil, nil, aux.color.text.enabled))
			vendor_price:SetText('单件商店价: ' .. money.to_string(selected_item.unit_vendor_price, nil, nil, aux.color.text.enabled))
        end

		if scan_busy or post_busy then
			refresh_button:Disable()
		else
			refresh_button:Enable()
		end
	end
end

function undercut(record, stack_size, stack)
    local price = ceil(record.unit_price * (stack and record.stack_size or stack_size))
    if not record.own then
	    price = price - 1
    end
    return price / stack_size
end

function set_slider_value(slider, value)
	local min_value, max_value = gui.slider_get_minmax(slider)
	min_value = tonumber(min_value) or 1
	max_value = tonumber(max_value) or min_value
	value = floor(tonumber(value) or min_value)
	value = max(min_value, min(max_value, value))
	return gui.slider_set_value(slider, value)
end

function quantity_update(maximize_count)
    if selected_item then
	    local stack_size = set_slider_value(stack_size_slider, gui.slider_get_value(stack_size_slider))
		local total_available = max(1, floor(tonumber(selected_item.availability[0]) or tonumber(selected_item.aux_quantity) or 1))
	    local max_stack_count = selected_item.max_charges and selected_item.availability[stack_size] or floor(total_available / stack_size)
	    max_stack_count = max(1, floor(tonumber(max_stack_count) or 1))
		gui.slider_set_minmax(stack_count_slider, 1, max_stack_count)
        if maximize_count then
	        set_slider_value(stack_count_slider, max_stack_count)
	    else
	        set_slider_value(stack_count_slider, gui.slider_get_value(stack_count_slider))
        end
    end
    refresh = true
end

function unit_vendor_price(item_key)
    for slot in info.inventory() do
        local item_info = info.container_item(unpack(slot))
        if item_info and item_info.item_key == item_key then
            if info.auctionable(item_info.tooltip, nil, true) and not item_info.lootable then
                ClearCursor()
                PickupContainerItem(unpack(slot))
                ClickAuctionSellItemButton()
                local auction_sell_item = info.auction_sell_item()
                ClearCursor()
                ClickAuctionSellItemButton()
                ClearCursor()
                if auction_sell_item then
                    return auction_sell_item.vendor_price / auction_sell_item.count
                end
            end
        end
    end
end

function update_item(item)
    local settings = read_settings(item.key)

    item.unit_vendor_price = unit_vendor_price(item.key)
    if not item.unit_vendor_price then
        settings.hidden = true
        write_settings(settings, item.key)
        refresh = true
        return
    end

    scan.abort(scan_id)

    selected_item = item

    UIDropDownMenu_Initialize(duration_dropdown, initialize_duration_dropdown)
    UIDropDownMenu_SetSelectedValue(duration_dropdown, settings.duration)

	gui.checkbox_set(hide_checkbox, settings.hidden)
	
	local ii = 1
	if selected_item.max_charges then
		for i = selected_item.max_charges, 1, -1 do
			if selected_item.availability[i] > 0 then
				gui.slider_set_minmax(stack_size_slider, 1, i)
				ii=i
				break
			end
		end
	else
		local total_available = max(1, floor(tonumber(selected_item.availability[0]) or tonumber(selected_item.aux_quantity) or 1))
		local item_max_stack = max(1, floor(tonumber(selected_item.max_stack) or total_available))
		ii = max(1, min(item_max_stack, total_available))
		gui.slider_set_minmax(stack_size_slider, 1, ii)
	end
		
	if not aux.account_data.post_stack then	
		-- Predictable single-item auctions: one item in each stack, with the
		-- second slider initialized to the maximum number of such stacks.
		set_slider_value(stack_size_slider, 1)
	else
		-- The stock client clamps aux.huge to the Slider maximum. Emberveil
		-- keeps the infinite value, which produces a blank size and a '*' count.
		set_slider_value(stack_size_slider, ii)
	end

    quantity_update(true)

    unit_start_price_input:SetAmount(settings.start_price)
    unit_buyout_price_input:SetAmount(settings.buyout_price)

    if not bid_records[selected_item.key] then
        refresh_entries()
    end

    write_settings(settings, item.key)

    refresh = true
end

function update_inventory_records()
    local auctionable_map = {}
    for slot in info.inventory() do
	    local item_info = info.container_item(unpack(slot))
        if item_info then
            local charge_class = item_info.charges or 0
            if info.auctionable(item_info.tooltip, nil, true) and not item_info.lootable then
                if not auctionable_map[item_info.item_key] then
                    local availability = {}
                    for i = 0, 10 do
                        availability[i] = 0
                    end
					local item_count = max(1, floor(tonumber(item_info.count) or 1))
					availability[charge_class] = item_count
					auctionable_map[item_info.item_key] = {
	item_id = item_info.item_id,
	suffix_id = item_info.suffix_id,
	key = item_info.item_key,
	itemstring = item_info.itemstring,
	name = item_info.name,
	texture = item_info.texture,
	quality = item_info.quality,
	aux_quantity = item_info.charges or item_count,
	max_stack = max(item_count, floor(tonumber(item_info.max_stack) or 1)),
	max_charges = item_info.max_charges,
	availability = availability,
}
                else
                    local auctionable = auctionable_map[item_info.item_key]
					local item_count = max(1, floor(tonumber(item_info.count) or 1))
					auctionable.availability[charge_class] = (auctionable.availability[charge_class] or 0) + item_count
					auctionable.aux_quantity = auctionable.aux_quantity + (item_info.charges or item_count)
					auctionable.max_stack = max(tonumber(auctionable.max_stack) or 1, tonumber(item_info.max_stack) or 1, item_count)
                end
            end
        end
    end
    inventory_records = aux.values(auctionable_map)
    refresh = true
end

function refresh_entries()
	if selected_item then
		-- Finish our previous request first so its abort callback cannot clear
		-- the busy flag belonging to the new request.
		scan.abort(scan_id)
		scan_busy = true
		post_button:Disable()
		refresh_button:Disable()
        local item_key = selected_item.key
		set_bid_selection()
        set_buyout_selection()
        bid_records[item_key], buyout_records[item_key] = nil, nil
        local query = scan_util.item_query(selected_item.item_id)
        status_bar:update_status(0, 0)
        status_bar:set_text('正在扫描拍卖行...')

		scan_id = scan.start{
            type = 'list',
            ignore_owner = true,
			queries = {query},
			on_page_loaded = function(page, total_pages)
                status_bar:update_status(page / total_pages, 0) -- TODO
                status_bar:set_text(format('正在扫描第 %d / %d 页', page, total_pages))
			end,
			on_auction = function(auction_record)
				if auction_record.item_key == item_key then
                    record_auction(
                        auction_record.item_key,
                        auction_record.aux_quantity,
                        auction_record.unit_blizzard_bid,
                        auction_record.unit_buyout_price,
                        auction_record.duration,
                        auction_record.owner
                    )
				end
			end,
			on_abort = function()
				scan_busy = false
				bid_records[item_key], buyout_records[item_key] = nil, nil
				refresh = true
                status_bar:update_status(1, 1)
                status_bar:set_text('扫描已中止')
			end,
			on_complete = function()
				scan_busy = false
				bid_records[item_key] = bid_records[item_key] or {}
				buyout_records[item_key] = buyout_records[item_key] or {}
                refresh = true
                status_bar:update_status(1, 1)
                status_bar:set_text('扫描完成')
            end,
		}
	end
end

function record_auction(key, aux_quantity, unit_blizzard_bid, unit_buyout_price, duration, owner)
    bid_records[key] = bid_records[key] or {}
    do
	    local entry
	    for _, record in pairs(bid_records[key]) do
	        if unit_blizzard_bid == record.unit_price and aux_quantity == record.stack_size and duration == record.duration and info.is_player(owner) == record.own then
	            entry = record
	        end
	    end
	    if not entry then
	        entry = {stack_size = aux_quantity, unit_price = unit_blizzard_bid, duration = duration, own = info.is_player(owner), count = 0}
	        tinsert(bid_records[key], entry)
	    end
	    entry.count = entry.count + 1
    end
    buyout_records[key] = buyout_records[key] or {}
    if unit_buyout_price == 0 then return end
    do
	    local entry
	    for _, record in pairs(buyout_records[key]) do
		    if unit_buyout_price == record.unit_price and aux_quantity == record.stack_size and duration == record.duration and info.is_player(owner) == record.own then
			    entry = record
		    end
	    end
	    if not entry then
		    entry = {stack_size = aux_quantity, unit_price = unit_buyout_price, duration = duration, own = info.is_player(owner), count = 0}
		    tinsert(buyout_records[key], entry)
	    end
	    entry.count = entry.count + 1
    end
end

function on_update()
    if refresh then
        refresh = false
        price_update()
        update_item_configuration()
        update_inventory_listing()
        update_auction_listings()
    end
    validate_parameters()
end

function initialize_duration_dropdown()
    local function on_click()
        UIDropDownMenu_SetSelectedValue(duration_dropdown, this.value)
        local settings = read_settings()
        settings.duration = this.value
        write_settings(settings)
        refresh = true
    end
    UIDropDownMenu_AddButton{
        text = '2 小时',
        value = DURATION_2,
        func = on_click,
    }
    UIDropDownMenu_AddButton{
        text = '8 小时',
        value = DURATION_8,
        func = on_click,
    }
    UIDropDownMenu_AddButton{
        text = '24 小时',
        value = DURATION_24,
        func = on_click,
    }
end
end

-- [tabs/post/frame.lua]
module 'aux.tabs.post'

do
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
    label:SetText('显示已隐藏物品')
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
    {name='数量', width=.17, align='CENTER'},
    {name='剩余\n时间', width=.11, align='CENTER'},
    {name='每组\n数量', width=.11, align='CENTER'},
    {name='竞标价\n(单价)', width=.4, align='RIGHT'},
    {name='历史\n价%', width=.21, align='CENTER'},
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
	{name='数量', width=.17, align='CENTER'},
	{name='剩余\n时间', width=.11, align='CENTER'},
	{name='每组\n数量', width=.12, align='CENTER'},
	{name='一口价\n(单价)', width=.4, align='RIGHT'},
	{name='历史\n价%', width=.20, align='CENTER'},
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
    btn:SetText('上架')
    btn:SetScript('OnClick', post_auctions)
    post_button = btn
end
do
    local btn = gui.button(frame.parameters)
    btn:SetPoint('TOPLEFT', post_button, 'TOPRIGHT', 5, 0)
    btn:SetText('刷新')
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
	gui.slider_get_label(slider):SetText('每组数量')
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
	gui.slider_get_label(slider):SetText('出售组数')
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
    label:SetText('持续时间')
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
    label:SetText('隐藏此物品')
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

unit_start_price_input = create_money_input(frame.parameters, '单件起拍价')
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

unit_buyout_price_input = create_money_input(frame.parameters, '单件一口价')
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
			{name='数量', width=.15, align='CENTER'},
			{name='剩余时间', width=.15, align='CENTER'},
			{name='每组数量', width=.15, align='CENTER'},
			{name='一口价 (单价)', width=.4, align='RIGHT'},
			{name='历史价%', width=.15, align='CENTER'},
		}
	end
end
end

