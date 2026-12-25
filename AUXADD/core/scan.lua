module 'aux.core.scan'

local T = require 'T'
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
		local aborted = T.acquire()
		for type, state in scan_states do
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
		for _, state in aborted do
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
		for _, state in scan_states do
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
			local blizzard_query = get_query().blizzard_query or T.acquire()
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
		
		if (get_state().params.auto_buy_validator or pass)(auction_info) and auction_info.buyout_price >0 and auction_info.owner ~= UnitName("player") then
			local send_signal, signal_received = aux.signal()
			aux.when(signal_received, function()
				if signal_received()[1] then
					local state = get_state()
					state.resume_index = i
					state.resume_signature = auction_info.search_signature
					state.refresh_attempts = 0
					state.attempt_query = nil
					state.attempt_page = nil
					state.query_attempts = nil
					return submit_query()
				end
				return scan_page(i + 1)
			end)
			return aux.place_bid(auction_info.query_type, auction_info.index, auction_info.buyout_price, function() send_signal(true) end, function() send_signal(false) end)
		elseif (get_state().params.auto_bid_validator or pass)(auction_info) and auction_info.owner ~= UnitName("player") and auction_info.high_bidder == nil then
			local send_signal, signal_received = aux.signal()
			aux.when(signal_received, function()
				return scan_page(i + 1)
			end)
			return aux.place_bid(auction_info.query_type, auction_info.index, auction_info.bid_price, function() send_signal(true) end, function() send_signal(false) end)
		elseif not get_query().validator or get_query().validator(auction_info) then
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
			aux.print('Auction list did not refresh after buyout; scan aborted to prevent a duplicate purchase.')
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
		aux.print('Auction ' .. query_type .. ' request timed out.')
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
			aux.print('Auction list request timed out after 3 attempts.')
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


