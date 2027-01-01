-- [core/cache.lua]
module 'aux.util.info'

local aux = require 'aux'
local persistence = require 'aux.util.persistence'

local items_schema = {'tuple', '#', {name='string'}, {quality='number'}, {level='number'}, {class='string'}, {subclass='string'}, {slot='string'}, {max_stack='number'}, {texture='string'}}
local merchant_buy_schema = {'tuple', '#', {unit_price='number'}, {limited='boolean'}}

do
	local characters = {}
	function M.is_player(name)
		return not not characters[name]
	end
	function aux.handle.LOAD()
		characters = aux.realm_data.characters
		local now = time()
		for k, v in pairs(characters) do
			if now > v + 60 * 60 * 24 * 30 then
				characters[k] = nil
			end
		end
		characters[UnitName'player'] = now
	end
end

function M.merchant_info(item_id)
	local buy_info
	if aux.account_data.merchant_buy[item_id] then
		buy_info = persistence.read(merchant_buy_schema, aux.account_data.merchant_buy[item_id])
	end
	return aux.account_data.merchant_sell[item_id], buy_info and buy_info.unit_price, buy_info and buy_info.limited
end

function M.item_info(item_id)
	local data_string = aux.account_data.items[item_id]
	if data_string then
		local cached_data = persistence.read(items_schema, data_string)
		return {
			name = cached_data.name,
			itemstring = 'item:' .. item_id .. ':0:0:0',
			quality = cached_data.quality,
			level = cached_data.level,
			class = cached_data.class,
			subclass = cached_data.subclass,
			slot = cached_data.slot,
			max_stack = cached_data.max_stack,
			texture = cached_data.texture,
		}
	end
end

function M.cache_item_data(item_id, name, quality, level, class, subclass, max_stack, slot, texture)
	if not item_id or not name then return end
	local lower_name = strlower(name)
	if not aux.account_data.item_ids[lower_name] then
		aux.account_data.item_ids[lower_name] = item_id
	end
	if not aux.account_data.items[item_id] then
		aux.account_data.items[item_id] = persistence.write(items_schema, {
			name = name,
			quality = quality,
			level = level,
			class = class,
			subclass = subclass,
			slot = slot,
			max_stack = max_stack,
			texture = texture and gsub(texture, '\\', '/') or '',
		})
	end
end

function M.item_id(item_name)
	return aux.account_data.item_ids[strlower(item_name)]
end

-- [util/info.lua]
module 'aux.util.info'

do
local aux = require 'aux'

CreateFrame('GameTooltip', 'AuxTooltip', nil, 'GameTooltipTemplate')
AuxTooltip:SetScript('OnTooltipAddMoney', function()
	this.money = arg1
end)

do
	local inventory_index_map = {
		INVTYPE_AMMO = {0},
		INVTYPE_HEAD = {1},
		INVTYPE_NECK = {2},
		INVTYPE_SHOULDER = {3},
		INVTYPE_BODY = {4},
		INVTYPE_CHEST = {5},
		INVTYPE_ROBE = {5},
		INVTYPE_WAIST = {6},
		INVTYPE_LEGS = {7},
		INVTYPE_FEET = {8},
		INVTYPE_WRIST = {9},
		INVTYPE_HAND = {10},
		INVTYPE_FINGER = {11, 12},
		INVTYPE_TRINKET = {13, 14},
		INVTYPE_CLOAK = {15},
		INVTYPE_2HWEAPON = {16, 17},
		INVTYPE_WEAPONMAINHAND = {16, 17},
		INVTYPE_WEAPON = {16, 17},
		INVTYPE_WEAPONOFFHAND = {16, 17},
		INVTYPE_HOLDABLE = {16, 17},
		INVTYPE_SHIELD = {16, 17},
		INVTYPE_RANGED = {18},
		INVTYPE_RANGEDRIGHT = {18},
		INVTYPE_TABARD = {19},
	}
	function M.inventory_index(slot)
	    return unpack(inventory_index_map[slot] or {})
	end
end

function M.container_item(bag, slot)
	local link = GetContainerItemLink(bag, slot)
    if link then
        local item_id, suffix_id, unique_id, enchant_id = parse_link(link)
        local item_info = item(item_id, suffix_id, unique_id, enchant_id)

        local texture, count, locked, quality, readable, lootable = GetContainerItemInfo(bag, slot) -- quality not working?
		count = max(1, floor(tonumber(count) or 1))
		-- Some Emberveil item-cache entries report a missing/one-item maximum
		-- even when the bag already contains a larger legal stack. Never return a
		-- maximum below the stack that the server itself placed in this slot.
		local max_stack = max(count, floor(tonumber(item_info.max_stack) or 1))
        local tooltip, tooltip_money = tooltip('bag', bag, slot)
        local max_charges = max_item_charges(item_id)
        local charges = max_charges and item_charges(tooltip)
        local aux_quantity = charges or count
        return {
	item_id = item_id,
	suffix_id = suffix_id,
	unique_id = unique_id,
	enchant_id = enchant_id,
	link = link,
	itemstring = item_info.itemstring,
	item_key = item_id .. ':' .. suffix_id,
	name = item_info.name,
	texture = texture,
	level = item_info.level,
	type = item_info.type,
	subtype = item_info.subtype,
	slot = item_info.slot,
	quality = item_info.quality,
	max_stack = max_stack,
	count = count,
	locked = locked,
	readable = readable,
	lootable = lootable,
	tooltip = tooltip,
	tooltip_money = tooltip_money,
	max_charges = max_charges,
	charges = charges,
	aux_quantity = aux_quantity,
}
    end
end

function M.auction_sell_item()
	local name, texture, count, quality, usable, vendor_price = GetAuctionSellItemInfo()
	if name then
        return {
	name = name,
	texture = texture,
	quality = quality,
	count = count,
	usable = usable,
	vendor_price = vendor_price -- it seems for charge items this is always the price for full charges,
}
	end
end

function M.auction(index, query_type)
    query_type = query_type or 'list'

    local link = GetAuctionItemLink(query_type, index)
	if link then
        local item_id, suffix_id, unique_id, enchant_id = parse_link(link)
        local item_info = item(item_id, suffix_id, unique_id, enchant_id)

        local name, texture, count, quality, usable, level, start_price, min_increment, buyout_price, high_bid, high_bidder, owner, sale_status = GetAuctionItemInfo(query_type, index)

    	local duration = GetAuctionItemTimeLeft(query_type, index)
        local tooltip, tooltip_money = tooltip('auction', query_type, index)
        local max_charges = max_item_charges(item_id)
        local charges = max_charges and item_charges(tooltip)
        local aux_quantity = charges or count
        local blizzard_bid = high_bid > 0 and high_bid or start_price
        local bid_price = high_bid > 0 and (high_bid + min_increment) or start_price

        return {
	item_id = item_id,
	suffix_id = suffix_id,
	unique_id = unique_id,
	enchant_id = enchant_id,
	link = link,
	itemstring = item_info.itemstring,
	item_key = item_id .. ':' .. suffix_id,
	search_signature = table.concat({item_id, suffix_id, enchant_id, start_price, buyout_price, bid_price, aux_quantity, duration, query_type == 'owner' and high_bidder or (high_bidder and 1 or 0), aux.account_data.ignore_owner and (is_player(owner) and 0 or 1) or (owner or '?')}, ':'),
	sniping_signature = table.concat({item_id, suffix_id, enchant_id, start_price, buyout_price, aux_quantity, aux.account_data.ignore_owner and (is_player(owner) and 0 or 1) or (owner or '?')}, ':'),
	name = name,
	texture = texture,
	level = item_info.level,
	type = item_info.type,
	subtype = item_info.subtype,
	slot = item_info.slot,
	quality = quality,
	max_stack = item_info.max_stack,
	count = count,
	start_price = start_price,
	high_bid = high_bid,
	min_increment = min_increment,
	blizzard_bid = blizzard_bid,
	bid_price = bid_price,
	buyout_price = buyout_price,
	unit_blizzard_bid = blizzard_bid / aux_quantity,
	unit_bid_price = bid_price / aux_quantity,
	unit_buyout_price = buyout_price / aux_quantity,
	high_bidder = high_bidder,
	owner = owner,
	sale_status = sale_status,
	duration = duration,
	usable = usable,
	tooltip = tooltip,
	tooltip_money = tooltip_money,
	max_charges = max_charges,
	charges = charges,
	aux_quantity = aux_quantity,
}
    end
end

function M.bid_update(auction_record)
    auction_record.high_bid = auction_record.bid_price
    auction_record.blizzard_bid = auction_record.bid_price
    auction_record.min_increment = max(1, floor(auction_record.bid_price / 100) * 5)
    auction_record.bid_price = auction_record.bid_price + auction_record.min_increment
    auction_record.unit_blizzard_bid = auction_record.blizzard_bid / auction_record.aux_quantity
    auction_record.unit_bid_price = auction_record.bid_price / auction_record.aux_quantity
    auction_record.high_bidder = 1
    auction_record.search_signature = table.concat({auction_record.item_id, auction_record.suffix_id, auction_record.enchant_id, auction_record.start_price, auction_record.buyout_price, auction_record.bid_price, auction_record.aux_quantity, auction_record.duration, 1, aux.account_data.ignore_owner and (is_player(auction_record.owner) and 0 or 1) or (auction_record.owner or '?')}, ':')
end

function M.set_tooltip(itemstring, owner, anchor)
    GameTooltip:SetOwner(owner, anchor)
    GameTooltip:SetHyperlink(itemstring)
end

function M.set_shopping_tooltip(slot)
    local index1, index2 = inventory_index(slot)
    local tooltips = {}
    if index1 then
        local tooltip = tooltip('inventory', 'player', index1)
        if #tooltip > 0 then
            tinsert(tooltips, tooltip)
        end
    end
    if index2 then
        local tooltip = tooltip('inventory', 'player', index2)
        if #tooltip > 0 then
            tinsert(tooltips, tooltip)
        end
    end

    if tooltips[1] then
        tinsert(tooltips[1], 1, {left_text = '当前装备', left_color = {.5, .5, .5}})
        ShoppingTooltip1:SetOwner(GameTooltip, 'ANCHOR_NONE')
        ShoppingTooltip1:SetPoint('TOPLEFT', GameTooltip, 'TOPRIGHT', 0, -10)
        load_tooltip(ShoppingTooltip1, tooltips[1])
    end

    if tooltips[2] then
        tinsert(tooltips[2], 1, {left_text = '当前装备', left_color = {.5, .5, .5}})
        ShoppingTooltip2:SetOwner(ShoppingTooltip1, 'ANCHOR_NONE')
        ShoppingTooltip2:SetPoint('TOPLEFT', ShoppingTooltip1, 'TOPRIGHT')
        load_tooltip(ShoppingTooltip2, tooltips[2])
    end
end

function M.tooltip_match(entry, tooltip)
    return aux.any(tooltip, function(line)
        local left_match = line.left_text and strupper(line.left_text) == strupper(entry)
        local right_match = line.right_text and strupper(line.right_text) == strupper(entry)
        return left_match or right_match
    end)
end

function M.tooltip_find(pattern, tooltip)
    local count = 0
    for _, line in pairs(tooltip) do
        if line.left_text and strfind(line.left_text, pattern) then
            count = count + 1
        end
        if line.right_text and strfind(line.right_text, pattern) then
            count = count + 1
        end
    end
    return count
end

function M.load_tooltip(frame, tooltip)
    frame:ClearLines()
    for _, line in ipairs(tooltip) do
        if line.right_text then
            frame:AddDoubleLine(line.left_text, line.right_text, line.left_color[1], line.left_color[2], line.left_color[3], line.right_color[1], line.right_color[2], line.right_color[3])
        else
            frame:AddLine(line.left_text, line.left_color[1], line.left_color[2], line.left_color[3], true)
        end
    end
    for i = 1, #tooltip do -- TODO why is this needed?
	    _G[frame:GetName() .. 'TextLeft' .. i]:SetJustifyH('LEFT')
	    _G[frame:GetName() .. 'TextRight' .. i]:SetJustifyH('LEFT')
    end
    frame:Show()
end

function M.display_name(item_id, no_brackets, no_color)
	local item_info = item(item_id)
    if item_info then
        local name = item_info.name
        if not no_brackets then
            name = '[' .. name .. ']'
        end
        if not no_color then
            name = select(4, GetItemQualityColor(item_info.quality)) .. name .. FONT_COLOR_CODE_CLOSE
        end
        return name
    end
end

function M.auctionable(tooltip, quality, strict)
    local status = tooltip[2] and tooltip[2].left_text
    local durability, max_durability = durability(tooltip)
    return (not quality or quality < 6)
            and status ~= ITEM_BIND_ON_PICKUP
            and status ~= ITEM_BIND_QUEST
            and status ~= ITEM_SOULBOUND
            and (not tooltip_match(ITEM_CONJURED, tooltip) or tooltip_find(ITEM_MIN_LEVEL, tooltip) > 1)
            and not (strict and durability and durability < max_durability)
end

function M.tooltip(setter, arg1, arg2)
    AuxTooltip:SetOwner(UIParent, 'ANCHOR_NONE')
    AuxTooltip.money = 0
    if setter == 'auction' then
	    AuxTooltip:SetAuctionItem(arg1, arg2)
    elseif setter == 'bag' then
	    AuxTooltip:SetBagItem(arg1, arg2)
    elseif setter == 'inventory' then
	    AuxTooltip:SetInventoryItem(arg1, arg2)
    elseif setter == 'link' then
	    AuxTooltip:SetHyperlink(arg1)
    end
    local tooltip = {}
    for i = 1, AuxTooltip:NumLines() do
        tinsert(tooltip, {
	left_text = _G['AuxTooltipTextLeft' .. i]:GetText(),
	left_color = {_G['AuxTooltipTextLeft' .. i]:GetTextColor()},
	right_text = _G['AuxTooltipTextRight' .. i]:IsVisible() and _G['AuxTooltipTextRight' .. i]:GetText(),
	right_color = {_G['AuxTooltipTextRight' .. i]:GetTextColor()},
})
    end
    return tooltip, AuxTooltip.money
end

do
	local pattern = '^' .. gsub(gsub(ITEM_SPELL_CHARGES_P1, '%%d', '(%%d+)'), '%%%d+%$d', '(%%d+)') .. '$'
	function item_charges(tooltip)
		for _, line in pairs(tooltip) do
	        local _, _, left_charges_string = strfind(line.left_text or '', pattern)
	        local _, _, right_charges_string = strfind(line.right_text or '', pattern)

	        local charges = tonumber(left_charges_string) or tonumber(right_charges_string)
			if charges then
				return max(1, charges) -- TODO kronos bug? should never be 0
			end
	    end
	    return 1
	end
end

do
	local data = {
		-- wizard oil
		[20744] = 5,
		[20746] = 5,
		[20750] = 5,
		[20749] = 5,

		-- mana oil
		[20745] = 5,
		[20747] = 5,
		[20748] = 5,

		-- discombobulator
		[4388] = 5,

		-- recombobulator
		[4381] = 10,
		[18637] = 10,

        -- deflector
        [4376] = 5,
        [4386] = 5,

		-- ... TODO
	}
	function M.max_item_charges(item_id)
	    return data[item_id]
	end
end

do
	local pattern = '^' .. gsub(gsub(DURABILITY_TEMPLATE, '%%d', '(%%d+)'), '%%%d+%$d', '(%%d+)') .. '$'
	function M.durability(tooltip)
	    for _, line in pairs(tooltip) do
	        local _, _, left_durability_string, left_max_durability_string = strfind(line.left_text or '', pattern)
	        local _, _, right_durability_string, right_max_durability_string = strfind(line.right_text or '', pattern)
	        local durability = tonumber(left_durability_string) or tonumber(right_durability_string)
	        local max_durability = tonumber(left_max_durability_string) or tonumber(right_max_durability_string)
	        if durability then
	            return durability, max_durability
	        end
	    end
	end
end

function M.item_key(link)
    local item_id, suffix_id = parse_link(link)
    return item_id .. ':' .. suffix_id
end

function M.parse_link(link)
    local _, _, item_id, enchant_id, suffix_id, unique_id, name = strfind(link, '|c%x%x%x%x%x%x%x%x|Hitem:(%d*):(%d*):(%d*):(%d*)[:0-9]*|h%[(.-)%]|h|r')
    return tonumber(item_id) or 0, tonumber(suffix_id) or 0, tonumber(unique_id) or 0, tonumber(enchant_id) or 0, name
end

function M.itemstring(item_id, suffix_id, unique_id, enchant_id)
    return 'item:' .. (item_id or 0) .. ':' .. (enchant_id or 0) .. ':' .. (suffix_id or 0) .. ':' .. (unique_id or 0)
end

function M.item(item_id, suffix_id)
    local itemstring = 'item:' .. (item_id or 0) .. ':0:' .. (suffix_id or 0) .. ':0'
    local name, itemstring, quality, level, class, subclass, max_stack, slot, texture = GetItemInfo(itemstring)
    if name then
        cache_item_data(item_id, name, quality, level, class, subclass, max_stack, slot, texture)
        return {
	name = name,
	itemstring = itemstring,
	quality = quality,
	level = level,
	class = class,
	subclass = subclass,
	slot = slot,
	max_stack = max_stack,
	texture = texture,
}
    end
    return item_info(item_id)
end

function M.item_class_index(item_class)
    for i, class in ipairs({GetAuctionItemClasses()}) do
        if strupper(class) == strupper(item_class) then
            return i, class
        end
    end
end

function M.item_subclass_index(class_index, item_subclass)
    for i, subclass in ipairs({GetAuctionItemSubClasses(class_index)}) do
        if strupper(subclass) == strupper(item_subclass) then
            return i, subclass
        end
    end
end

function M.item_slot_index(class_index, subclass_index, slot_name)
    for i, slot in ipairs({GetAuctionInvTypes(class_index, subclass_index)}) do
        if strupper(_G[slot]) == strupper(slot_name) then
            return i, _G[slot]
        end
    end
end

function M.item_quality_index(item_quality)
    for i = 0, 4 do
        local quality = _G['ITEM_QUALITY' .. i .. '_DESC']
        if strupper(item_quality) == strupper(quality) then
            return i, quality
        end
    end
end

function M.inventory()
	local bag, slot = 0, 0
	return function()
		-- GetBagName(0) is nil on Emberveil even though bag 0 is the valid
		-- backpack. Iterate by slot count so backpack items are not skipped.
		while bag <= 4 do
			slot = slot + 1
			if slot <= (GetContainerNumSlots(bag) or 0) then
				return {bag, slot}, bag_type(bag)
			end
			bag = bag + 1
			slot = 0
		end
	end
end

function M.bag_type(bag)
	if bag == 0 then return 1 end
	local link = GetInventoryItemLink('player', ContainerIDToInventoryID(bag))
	if link and link ~= '' then
		local item_id = parse_link(link)
		local item_info = item(item_id)
		if item_info and item_info.subclass then
			return item_subclass_index(3, item_info.subclass)
		end
	end
end

function M.vendor_sell_price(item_id)
	local price = merchant_info(item_id)
	if price == nil and ShaguTweaks and ShaguTweaks.SellValueDB and ShaguTweaks.SellValueDB[item_id] ~= nil then
		local charges = max_item_charges(item_id) or 1
		price = ShaguTweaks.SellValueDB[item_id] / charges
	end
	return price
end
end

-- [core/history.lua]
module 'aux.core.history'

do
local aux = require 'aux'

local persistence = require 'aux.util.persistence'

local history_schema = {'tuple', '#', {next_push='number'}, {daily_min_buyout='number'}, {data_points={'list', ';', {'tuple', '@', {value='number'}, {time='number'}}}}}

local value_cache = {}

function aux.handle.LOAD2()
	data = aux.faction_data.history
end

do
	local next_push = 0
	function get_next_push()
		if time() > next_push then
			local date = date('*t')
			date.hour, date.min, date.sec = 24, 0, 0
			next_push = time(date)
		end
		return next_push
	end
end

function new_record()
	return {next_push = get_next_push(), data_points = {}}
end

function read_record(item_key)
	local record = data[item_key] and persistence.read(history_schema, data[item_key]) or new_record()
	if record.next_push <= time() then
		push_record(record)
		write_record(item_key, record)
	end
	return record
end

function write_record(item_key, record)
	data[item_key] = persistence.write(history_schema, record)
	if value_cache[item_key] then
		value_cache[item_key] = nil
	end
end

function M.process_auction(auction_record)
	local item_record = read_record(auction_record.item_key)
	local unit_buyout_price = ceil(auction_record.buyout_price / auction_record.aux_quantity)
	if unit_buyout_price > 0 and unit_buyout_price < (item_record.daily_min_buyout or aux.huge) then
		item_record.daily_min_buyout = unit_buyout_price
		write_record(auction_record.item_key, item_record)
	end
end

function M.data_points(item_key)
	return read_record(item_key).data_points
end

function M.value(item_key)
	if not value_cache[item_key] or value_cache[item_key].next_push <= time() then
		local item_record, value
		item_record = read_record(item_key)
		if #item_record.data_points > 0 then
			local total_weight, weighted_values = 0, {}
			for _, data_point in pairs(item_record.data_points) do
				local weight = .99 ^ aux.round((item_record.data_points[1].time - data_point.time) / (60 * 60 * 24))
				total_weight = total_weight + weight
				tinsert(weighted_values, {value = data_point.value, weight = weight})
			end
			for _, weighted_value in pairs(weighted_values) do
				weighted_value.weight = weighted_value.weight / total_weight
			end
			value = weighted_median(weighted_values)
		else
			value = item_record.daily_min_buyout
		end
		value_cache[item_key] = {value = value, next_push = item_record.next_push}
	end
	return value_cache[item_key].value
end

function M.market_value(item_key)
	return read_record(item_key).daily_min_buyout
end

function weighted_median(list)
	sort(list, function(a,b) return a.value < b.value end)
	local weight = 0
	for _, v in ipairs(list) do
		weight = weight + v.weight
		if weight >= .5 then
			return v.value
		end
	end
end

function push_record(item_record)
	if item_record.daily_min_buyout then
		tinsert(item_record.data_points, 1, {value = item_record.daily_min_buyout, time = item_record.next_push})
		while #item_record.data_points > 11 do
			tremove(item_record.data_points)
		end
	end
	item_record.next_push, item_record.daily_min_buyout = get_next_push(), nil
end
end

