-- [core/stack.lua]
module 'aux.core.stack'

do
local aux = require 'aux'
local info = require 'aux.util.info'

local state

function aux.handle.CLOSE()
	stop()
end

function stack_size(slot)
    local container_item_info = info.container_item(unpack(slot))
    return container_item_info and container_item_info.count or 0
end

function charges(slot)
    local container_item_info = info.container_item(unpack(slot))
	return container_item_info and container_item_info.charges
end

function max_stack(slot)
	local container_item_info = info.container_item(unpack(slot))
	return container_item_info and container_item_info.max_stack
end

function locked(slot)
	local container_item_info = info.container_item(unpack(slot))
	return container_item_info and container_item_info.locked
end

function find_item_slot(partial)
	local fallback
	for slot in info.inventory() do
		if matching_item(slot, partial) and not aux.eq(slot, state.target_slot) then
			-- Prefer a stack which already has the requested size. This avoids an
			-- unnecessary split (and the need for another bag slot) when another
			-- matching stack can be posted as-is.
			if not partial and stack_size(slot) == state.target_size then
				return slot
			end
			fallback = fallback or slot
		end
	end
	return fallback
end

function matching_item(slot, partial)
	local item_info = info.container_item(unpack(slot))
	return item_info and item_info.item_key == state.item_key and info.auctionable(item_info.tooltip, nil, true) and (not partial or item_info.count < item_info.max_stack)
end

function slot_empty(slot)
	-- Emberveil always returns five values. Empty slots use an empty texture
	-- string and a zero count; neither a nil-only test nor the item link is
	-- reliable on this client.
	local texture, count = GetContainerItemInfo(unpack(slot))
	return (not texture or texture == '' or texture == 0) and (tonumber(count) or 0) == 0
end

function find_empty_slots(preferred_bag)
	local preferred, backpack, other = {}, {}, {}
	for slot in info.inventory() do
		if slot_empty(slot) then
			if slot[1] == preferred_bag then
				tinsert(preferred, slot)
			elseif slot[1] == 0 then
				tinsert(backpack, slot)
			else
				tinsert(other, slot)
			end
		end
	end
	local slots = {}
	for _, slot in pairs(preferred) do tinsert(slots, slot) end
	for _, slot in pairs(backpack) do tinsert(slots, slot) end
	for _, slot in pairs(other) do tinsert(slots, slot) end
	return slots
end

function find_charge_item_slot()
	for slot in info.inventory() do
		if matching_item(slot) and charges(slot) == state.target_size then
			return slot
		end
	end
end

function move_item(from_slot, to_slot, amount, k)
	if locked(from_slot) or locked(to_slot) then
		return aux.wait(k)
	end

	amount = min(max_stack(from_slot) - stack_size(to_slot), stack_size(from_slot), amount)
	local expected_size = stack_size(to_slot) + amount

	ClearCursor()
	SplitContainerItem(from_slot[1], from_slot[2], amount)
	PickupContainerItem(unpack(to_slot))

	return aux.when(function() return stack_size(to_slot) == expected_size end, k)
end

function move_surplus(from_slot, amount, k)
	if locked(from_slot) then
		return aux.wait(k)
	end

	local original_size = stack_size(from_slot)
	local expected_source_size = original_size - amount
	local candidates = find_empty_slots(from_slot[1])

	ClearCursor()
	SplitContainerItem(from_slot[1], from_slot[2], amount)
	if not CursorHasItem() then
		return aux.wait(k)
	end

	-- GetInventoryItemLink cannot identify equipped bags on Emberveil (bag
	-- buttons are slots 20-23, while that API only accepts 1-19). Therefore do
	-- not guess bag types. Try each truly empty slot: an incompatible specialty
	-- bag leaves the split stack on the cursor, while a compatible slot clears it.
	for _, to_slot in pairs(candidates) do
		PickupContainerItem(unpack(to_slot))
		if not CursorHasItem() then
			local move_timeout = aux.later(3)
			local function moved()
				return stack_size(from_slot) == expected_source_size and stack_size(to_slot) == amount
			end
			return aux.when(function()
				return moved() or move_timeout()
			end, function()
				if moved() then return k() end
				stop('拆分堆叠后背包未更新')
			end)
		end
	end

	-- No compatible slot accepted the split. Merge it back before reporting the
	-- error so the player is never left holding an item on the cursor.
	PickupContainerItem(unpack(from_slot))
	if CursorHasItem() then ClearCursor() end
	local restore_timeout = aux.later(2)
	return aux.when(function()
		return not CursorHasItem() and stack_size(from_slot) == original_size or restore_timeout()
	end, function()
		stop('拆分堆叠需要一个可用的空背包格')
	end)
end

function process()
	if not state.target_slot or not matching_item(state.target_slot) then
		state.target_slot = find_item_slot()
		if not state.target_slot then
			return stop('背包中已找不到该物品')
		end
	end
	if charges(state.target_slot) then
		state.target_slot = find_charge_item_slot()
		if state.target_slot then
			return stop()
		else
			return stop('没有符合指定使用次数的物品')
		end
	end
	if stack_size(state.target_slot) > state.target_size then
		local slot = find_item_slot(true)
		if slot then
			return move_item(
				state.target_slot,
				slot,
				stack_size(state.target_slot) - state.target_size,
				process
			)
		end
		return move_surplus(
			state.target_slot,
			stack_size(state.target_slot) - state.target_size,
			process
		)
	elseif stack_size(state.target_slot) < state.target_size then
		local slot = find_item_slot()
		if slot then
			return move_item(
				slot,
				state.target_slot,
				state.target_size - stack_size(state.target_slot),
				process
			)
		end
		return stop('剩余物品数量不足以凑成指定堆叠')
	end
	return stop()
end

function M.stop(reason)
	if state then
		aux.kill_thread(state.thread_id)
		local callback, slot = state.callback, state.target_slot
		local ready = slot and matching_item(slot) and (
			charges(slot) and charges(slot) == state.target_size or
			not charges(slot) and stack_size(slot) == state.target_size
		)
		slot = ready and slot or nil
		if not slot and not reason then reason = '无法整理出所需数量的堆叠' end
		state = nil
		do (callback or pass)(slot, reason) end
	end
end

function M.start(item_key, size, callback)
	stop()
	state = {
		thread_id = aux.thread(process),
		item_key = item_key,
		target_size = size,
		callback = callback,
	}
end
end

-- [core/post.lua]
module 'aux.core.post'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local stack = require 'aux.core.stack'
local history = require 'aux.core.history'

local state

function aux.handle.CLOSE()
	stop()
end

function process()
	if state.posted < state.count then

		local send_signal, signal_received = aux.signal()
		aux.when(signal_received, function()
			local result = signal_received()
			local slot, reason = result[1], result[2]
			if slot then
				return post_auction(slot, process)
			else
				return stop(reason or '无法整理出所需数量的堆叠')
			end
		end)

		return stack.start(state.item_key, state.stack_size, send_signal)
	end

	return stop()
end

function post_auction(slot, k)
	local item_info = info.container_item(unpack(slot))
	if item_info and item_info.item_key == state.item_key and info.auctionable(item_info.tooltip, nil, true) and item_info.aux_quantity == state.stack_size then
		
		local start_price = state.unit_start_price
		local buyout_price = state.unit_buyout_price
		
		--use autoprice heuristic if start bid 0 is set
		if start_price == 0 then
			local kz_daily = 0
			local kz_pricing = 0
			local kz_warn = 0
			local vendor_price = 0

			local hist_market = tonumber(history.market_value(state.item_key))
			local hist_value = tonumber(history.value(state.item_key))

			if buyout_price > 0 then
				kz_pricing = 1
				start_price = buyout_price
			end

			if hist_market then
				buyout_price = max(buyout_price, max(1, hist_market - 1))
				kz_daily = 1
			end

			if hist_value then
				if kz_pricing == 1 and kz_daily == 1 then
					buyout_price = max(buyout_price, 0.50 * hist_value)
				elseif kz_daily == 1 then
					start_price = max(start_price, 0.80 * hist_value)
				else
					buyout_price = max(buyout_price, 0.95 * hist_value)
				end
			else
				kz_warn = kz_warn + 1
			end

			local _, merchant_buy = info.merchant_info(item_info.item_id)
			merchant_buy = tonumber(merchant_buy) or 0
			if merchant_buy > 0 then
				start_price = max(start_price, merchant_buy * 1.1)
				buyout_price = max(buyout_price, merchant_buy * 1.15)
			else
				vendor_price = tonumber(info.vendor_sell_price(item_info.item_id)) or 0
				if vendor_price > 0 then
					if kz_daily == 0 then
						start_price = max(start_price, vendor_price * (1.35 + 3.65 * math.exp(-(1 / 4000) * vendor_price)))
					else
						start_price = max(start_price, vendor_price * 1.35)
					end
				else
					kz_warn = kz_warn + 1
				end
			end


			start_price = max(start_price, 0.91 * buyout_price)
			buyout_price = max(start_price, buyout_price)


			if kz_daily == 1 and vendor_price > 0 then
				if (hist_value and hist_value < 1.35 * vendor_price) or (hist_market and hist_market < 1.35 * vendor_price) then
					aux.print('自动定价建议直接卖商店！')
					return stop('自动定价建议将该物品直接出售给商店')
				end
			end

			if start_price == 0 or (kz_warn == 2 and kz_pricing == 0) then
				aux.print('数据不足，无法自动定价！')
				return stop('暂无价格数据，请手动输入起拍价或一口价')
			end
		end

		-- Resolve automatic pricing before moving the bag item into the auction
		-- sell slot. A pricing failure must leave the player's bags untouched.
		ClearCursor()
		ClickAuctionSellItemButton()
		ClearCursor()
		PickupContainerItem(unpack(slot))
		ClickAuctionSellItemButton()
		ClearCursor()
		
		local confirmed
		local post_state = state
		post_state.post_listener_id = aux.event_listener('CHAT_MSG_SYSTEM', function(kill)
			if arg1 == ERR_AUCTION_STARTED then
				confirmed = true
				kill()
			end
		end)

		local total_start_price = max(1, aux.round(start_price * item_info.aux_quantity))
		local total_buyout_price = aux.round(buyout_price * item_info.aux_quantity)
		local ok, error_message = pcall(StartAuction, total_start_price, total_buyout_price, post_state.duration)
		if not ok then
			aux.kill_listener(post_state.post_listener_id)
			post_state.post_listener_id = nil
			aux.print('上架失败:', tostring(error_message))
			ClearCursor()
			ClickAuctionSellItemButton()
			ClearCursor()
			return stop('上架失败: ' .. tostring(error_message))
		end

		local timeout = aux.later(10)
		local function sell_slot_empty()
			local name = GetAuctionSellItemInfo()
			return not name or name == ''
		end
		-- CHAT_MSG_SYSTEM can arrive before Emberveil clears the auction sell
		-- slot. Do not begin the next stack until that slot is actually empty;
		-- otherwise the old item can be picked back up during mass posting.
		return aux.when(function()
			return confirmed and sell_slot_empty() or timeout()
		end, function()
			if state ~= post_state then return end
			if post_state.post_listener_id then
				aux.kill_listener(post_state.post_listener_id)
				post_state.post_listener_id = nil
			end
			if confirmed and sell_slot_empty() then
				post_state.actual_unit_start_price = total_start_price / item_info.aux_quantity
				post_state.actual_unit_buyout_price = total_buyout_price / item_info.aux_quantity
				post_state.posted = post_state.posted + 1
				return k()
			end
			if confirmed then
				aux.print('拍卖已确认，但出售栏未清空，已停止继续上架。')
				return stop('出售栏未清空')
			end
			aux.print('上架超时，已停止。')
			ClearCursor()
			ClickAuctionSellItemButton()
			ClearCursor()
			return stop('服务器未确认上架')
		end)
	else
		return stop('整理后的物品堆叠与请求不符')
	end
end

function M.stop(reason)
	if state then
		if state.post_listener_id then
			aux.kill_listener(state.post_listener_id)
			state.post_listener_id = nil
		end
		aux.kill_thread(state.thread_id)

		local callback = state.callback
		local posted = state.posted
		local actual_unit_start_price = state.actual_unit_start_price
		local actual_unit_buyout_price = state.actual_unit_buyout_price
		local stop_reason = reason or state.stop_reason

		state = nil

		if callback then
			callback(posted, actual_unit_start_price, actual_unit_buyout_price, stop_reason)
		end
	end
end

function M.start(item_key, stack_size, duration, unit_start_price, unit_buyout_price, count, callback)
	stop()
	state = {
		thread_id = aux.thread(process),
		item_key = item_key,
		stack_size = stack_size,
		duration = duration,
		unit_start_price = unit_start_price,
		unit_buyout_price = unit_buyout_price,
		count = count,
		posted = 0,
		callback = callback,
	}
end
end

