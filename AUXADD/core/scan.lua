-- [util/filter.lua]
module 'aux.util.filter'
do
local aux = require 'aux'
local info = require 'aux.util.info'

function M.quote(name)
	return '<' .. name .. '>'
end

function M.unquote(name)
	return select(3, strfind(name, '^<(.*)>$')) or name
end

function M.parse_filter_string(str)
	local parts = str and aux.map(aux.split(str, '/'), function(part) return strlower(aux.trim(part)) end) or {}
	local name = parts[1] and unquote(parts[1]) or ''
	if strlen(name) > 63 then
		return nil, '物品名称不能超过 63 个字符'
	end
	local exact = parts[2] == 'exact' and name ~= ''
	local blizzard = { name = name, exact = exact and 1 or nil }
	local components = {}
	if name ~= '' then
		tinsert(components, {'blizzard', 'name', name, name})
	end
	if exact then
		tinsert(components, {'blizzard', 'exact', 'exact', 1})
	end
	return { components = components, blizzard = blizzard, post = {} }
end

local function build_blizzard_query(filter)
	local f = filter.blizzard
	local query = { name = f.name }
	local item_id = f.name and f.name ~= '' and info.item_id(f.name)
	local item_info = item_id and info.item(item_id)
	if f.exact and item_info then
		local class_index = info.item_class_index(item_info.class)
		local subclass_index = info.item_subclass_index(class_index or 0, item_info.subclass)
		local slot_index = info.item_slot_index(class_index or 0, subclass_index or 0, item_info.slot)
		query.min_level = item_info.level
		query.max_level = item_info.level
		query.usable = item_info.usable
		query.class = class_index
		query.subclass = subclass_index
		query.slot = slot_index
		query.quality = item_info.quality
	end
	return query
end

function M.query(filter_string)
	local filter, err = parse_filter_string(filter_string)
	if not filter then
		return nil, {}, err
	end
	local exact_name = filter.blizzard.exact and filter.blizzard.name
	return {
		blizzard_query = build_blizzard_query(filter),
		validator = function(record)
			if not exact_name then return true end
			local item_info = info.item(record.item_id)
			return item_info and strlower(item_info.name) == exact_name
		end,
		prettified = exact_name and (info.display_name(info.item_id(exact_name)) or aux.color.orange('[' .. exact_name .. ']')) or filter.blizzard.name,
	}, {}
end

function M.queries(filter_string)
	local parts = aux.split(filter_string or '', ';')
	local queries = {}
	for _, str in ipairs(parts) do
		local q, _, err = query(str)
		if not q then
			return nil, err
		end
		tinsert(queries, q)
	end
	return queries
end
end

-- [core/scan.lua]
module 'aux.core.scan'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local history = require 'aux.core.history'

local PAGE_SIZE = 50

function aux.handle.CLOSE()
	abort()
end

do
	local scan_states = {}

	function M.start(params)
		local old_state = scan_states[params.type]
		if old_state then
			abort(old_state.id)
		end
		do (params.on_scan_start or pass)() end
		local thread_id = aux.thread(scan)
		scan_states[params.type] = {
			id = thread_id,
			params = params,
		}
		return thread_id
	end

	function M.abort(scan_id)
		local aborted = {}
		for type, state in pairs(scan_states) do
			if not scan_id or state.id == scan_id then
				if state.listener_id then
					aux.kill_listener(state.listener_id)
					state.listener_id = nil
				end
				aux.kill_thread(state.id)
				scan_states[type] = nil
				tinsert(aborted, state)
			end
		end
		for _, state in pairs(aborted) do
			do (state.params.on_abort or pass)() end
		end
	end

	function M.stop()
		get_state().stopped = true
	end

	function complete()
		local state = get_state()
		local on_complete = state.params.on_complete
		if state.listener_id then
			aux.kill_listener(state.listener_id)
			state.listener_id = nil
		end
		scan_states[state.params.type] = nil
		do (on_complete or pass)() end
	end

	function get_state()
		for _, state in pairs(scan_states) do
			if state.id == aux.thread_id() then
				return state
			end
		end
	end
end

function get_query()
	return get_state().params.queries[get_state().query_index]
end

function total_pages(total_auctions)
    return ceil(total_auctions / PAGE_SIZE)
end

function last_page(total_auctions)
    local last_page = max(total_pages(total_auctions) - 1, 0)
    local last_page_limit = get_query().blizzard_query.last_page or last_page
    return min(last_page_limit, last_page)
end

function scan()
	get_state().query_index = get_state().query_index and get_state().query_index + 1 or 1
	if get_query() and not get_state().stopped then
		do (get_state().params.on_start_query or pass)(get_state().query_index) end
		if get_query().blizzard_query then
			if (get_query().blizzard_query.first_page or 0) <= (get_query().blizzard_query.last_page or aux.huge) then
				get_state().page = get_query().blizzard_query.first_page or 0
				return submit_query()
			end
		else
			get_state().page = nil
			return scan_page()
		end
	end
	return complete()
end

do
	local function submit()
		if get_state().resume_index then
			get_state().refresh_attempts = (get_state().refresh_attempts or 0) + 1
		end
		if get_state().params.type == 'bidder' then
			get_state().update_generation = aux.auction_update_generation('bidder') or 0
			aux.note_bidder_page_request(get_state().page)
			GetBidderAuctionItems(get_state().page)
		elseif get_state().params.type == 'owner' then
			get_state().update_generation = aux.auction_update_generation('owner') or 0
			aux.note_owner_page_request(get_state().page)
			GetOwnerAuctionItems(get_state().page)
		else
			get_state().last_list_query = GetTime()
			if get_state().attempt_query == get_state().query_index and get_state().attempt_page == get_state().page then
				get_state().query_attempts = (get_state().query_attempts or 0) + 1
			else
				get_state().attempt_query = get_state().query_index
				get_state().attempt_page = get_state().page
				get_state().query_attempts = 1
			end
			local blizzard_query = get_query().blizzard_query or {}
			QueryAuctionItems(
				blizzard_query.name,
				blizzard_query.min_level,
				blizzard_query.max_level,
				blizzard_query.slot,
				blizzard_query.class,
				blizzard_query.subclass,
				get_state().page,
				blizzard_query.usable,
				blizzard_query.quality
			)
		end
		return wait_for_results()
	end
	function submit_query()
		if get_state().stopped then return end
		if get_state().params.type ~= 'list' then
			return aux.when(function() return not aux.bid_in_progress() and not aux.cancel_in_progress() end, submit)
		else
			return aux.when(function() return not aux.bid_in_progress() and not aux.cancel_in_progress() and CanSendAuctionQuery() end, submit)
		end
	end
end

function scan_page(i)
	if get_state().stopped then return complete() end
	i = i or 1

	if i > PAGE_SIZE then
		do (get_state().params.on_page_scanned or pass)() end
		if get_query().blizzard_query and get_state().page < last_page(get_state().total_auctions) then
			get_state().page = get_state().page + 1
			return submit_query()
		else
			return scan()
		end
	end

	local auction_info = info.auction(i, get_state().params.type)
	if auction_info and (auction_info.owner or get_state().params.ignore_owner or aux.account_data.ignore_owner) then
		auction_info.index = i
		auction_info.page = get_state().page
		auction_info.blizzard_query = get_query().blizzard_query
		auction_info.query_type = get_state().params.type
		
		history.process_auction(auction_info)
		
		if not get_query().validator or get_query().validator(auction_info) then
			do (get_state().params.on_auction or pass)(auction_info) end
		end
	end

	return scan_page(i + 1)
end

function wait_for_results()
    if get_state().params.type == 'bidder' then
		return wait_for_paged_results('bidder')
    elseif get_state().params.type == 'owner' then
		return wait_for_paged_results('owner')
    elseif get_state().params.type == 'list' then
        return wait_for_list_results()
    end
end

function accept_results()
	local state = get_state()
	_, state.total_auctions = GetNumAuctionItems(state.params.type)
	if state.resume_index then
		local current = info.auction(state.resume_index, state.params.type)
		local stale = current and current.search_signature == state.resume_signature
		if stale then
			if (state.refresh_attempts or 0) < 3 then
				return submit_query()
			end
			aux.print('买断后拍卖列表未刷新，已中止扫描以防重复购买。')
			return abort(state.id)
		end

		local resume_index = state.resume_index
		state.resume_index = nil
		state.resume_signature = nil
		state.refresh_attempts = nil
		state.attempt_query = nil
		state.attempt_page = nil
		state.query_attempts = nil
		return scan_page(resume_index)
	end
	do
		(state.params.on_page_loaded or pass)(
			state.page - (get_query().blizzard_query.first_page or 0) + 1,
			last_page(state.total_auctions) - (get_query().blizzard_query.first_page or 0) + 1,
			total_pages(state.total_auctions) - 1
		)
	end
	return scan_page()
end

function wait_for_paged_results(query_type)
	local submitted_generation = get_state().update_generation or 0
	local timeout = aux.later(10)
	return aux.when(function()
		return (aux.auction_update_generation(query_type) or 0) > submitted_generation or timeout()
	end, function()
		if (aux.auction_update_generation(query_type) or 0) > submitted_generation then
			return accept_results()
		end
		aux.print('拍卖 ' .. query_type .. ' 请求超时。')
		return abort(get_state().id)
	end)
end

function wait_for_list_results()
    local updated, last_update
	local listener_id = aux.event_listener('AUCTION_ITEM_LIST_UPDATE', function()
		last_update = GetTime()
		updated = true
	end)
	get_state().listener_id = listener_id
    local timeout = aux.later(5, get_state().last_list_query)
    local ignore_owner = get_state().params.ignore_owner or aux.account_data.ignore_owner
	return aux.when(function()
		if not last_update and timeout() then
			return true
		end
		if last_update and GetTime() - last_update > 5 then
			return true
		end
		-- short circuiting order important, owner_data_complete must be called iif an update has happened.
		if updated and (ignore_owner or owner_data_complete()) then
			return true
		end
		updated = false
	end, function()
		aux.kill_listener(listener_id)
		if get_state() then get_state().listener_id = nil end
		if not last_update and timeout() then
			if get_state().query_attempts < 3 then
				return submit_query()
			end
			aux.print('拍卖列表请求连续 3 次超时。')
			return abort(get_state().id)
		else
			return accept_results()
		end
	end)
end

function owner_data_complete()
    for i = 1, PAGE_SIZE do
        local auction_info = info.auction(i, 'list')
        if auction_info and not auction_info.owner then
	        return false
        end
    end
    return true
end
end

-- [util/scan.lua]
module 'aux.util.scan'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local filter_util = require 'aux.util.filter'
local scan = require 'aux.core.scan'

function M.test(record, index)
	if not record or not index then return false end
	if record.max_charges then
		local auction_record = info.auction(index, record.query_type)
		return auction_record and auction_record.search_signature == record.search_signature
	end

	local link = GetAuctionItemLink(record.query_type, index)
	if not link then return false end

	local item_id, suffix_id, _, enchant_id = info.parse_link(link)
	local _, _, count, _, _, _, start_price, min_increment, buyout_price, high_bid, high_bidder, owner = GetAuctionItemInfo(record.query_type, index)
	if not count then return false end

	local duration = GetAuctionItemTimeLeft(record.query_type, index)
	local bid_price = high_bid > 0 and (high_bid + min_increment) or start_price
	local bidder_flag = record.query_type == 'owner' and (high_bidder or '') or (high_bidder and 1 or 0)
	local owner_flag = aux.account_data.ignore_owner and (info.is_player(owner) and 0 or 1) or (owner or '?')

	local sig = item_id .. ':' .. suffix_id .. ':' .. enchant_id .. ':' .. start_price .. ':' .. buyout_price .. ':' .. bid_price .. ':' .. count .. ':' .. duration .. ':' .. bidder_flag .. ':' .. owner_flag
	return sig == record.search_signature
end

function M.find(auction_record, status_bar, on_abort, on_failure, on_success)

    local queries = {{}}

    if auction_record.blizzard_query then
        local blizzard_query1 = aux.copy(auction_record.blizzard_query)
        blizzard_query1.first_page = auction_record.page
        blizzard_query1.last_page = auction_record.page
        tinsert(queries, {blizzard_query = blizzard_query1})

        if auction_record.page > 0 then
            local blizzard_query2 = aux.copy(auction_record.blizzard_query)
            blizzard_query2.first_page = auction_record.page - 1
            blizzard_query2.last_page = auction_record.page - 1
            tinsert(queries, {blizzard_query = blizzard_query2})
        end

        local item_query = item_query(auction_record.item_id, 0, 0)
        if not aux.eq(auction_record.blizzard_query, item_query.blizzard_query) then
            tinsert(queries, item_query)
        end
    end

    local found
    return scan.start{
        type = auction_record.query_type,
        queries = queries,
        on_scan_start = function()
            status_bar:update_status(0, 0)
            status_bar:set_text('正在校验该拍卖...')
        end,
        on_start_query = function(query_index)
            status_bar:update_status((query_index - 1) / #queries, 0)
        end,
        on_auction = function(record)
            if test(auction_record, record.index) then
                found = true
                scan.stop()
                status_bar:update_status(1, 1)
                status_bar:set_text('已选中，可竞标或一口价')
                return on_success(record.index)
            end
        end,
        on_abort = function()
            if not found then
                status_bar:update_status(1, 1)
                status_bar:set_text('该拍卖已失效')
                return on_abort()
            end
        end,
        on_complete = function()
	        if not found then
	            status_bar:update_status(1, 1)
	            status_bar:set_text('该拍卖已失效')
	            return on_failure()
	        end
        end,
    }
end

function M.item_query(item_id, first_page, last_page)
	local item_info = info.item(item_id)
    if item_info then
        local query = filter_util.query(item_info.name .. '/exact')
        query.blizzard_query.first_page = first_page
        query.blizzard_query.last_page = last_page
        return {validator = query.validator, blizzard_query = query.blizzard_query}
    end
end
end

