module 'aux.core.post'

local aux = require 'aux'
local info = require 'aux.util.info'
local stack = require 'aux.core.stack'
local history = require 'aux.core.history'
local disenchant = require 'aux.core.disenchant'

local state

function aux.handle.CLOSE()
	stop()
end

function process()
	if state.posted < state.count then

		local stacking_complete

		local send_signal, signal_received = aux.signal()
		aux.when(signal_received, function()
			local result = signal_received()
			local slot, reason = result[1], result[2]
			if slot then
				return post_auction(slot, process)
			else
				return stop(reason or 'Could not prepare the requested stack')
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
			local de_value = tonumber(disenchant.value(item_info.slot, item_info.quality, item_info.level, item_info.item_id))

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
				if aux.account_data.merchant_sell[item_info.item_id] ~= nil then
					vendor_price = tonumber(aux.account_data.merchant_sell[item_info.item_id])
				elseif ShaguTweaks and ShaguTweaks.SellValueDB and ShaguTweaks.SellValueDB[item_info.item_id] ~= nil then
					local charges = info.max_item_charges(item_info.item_id) or 1
					vendor_price = ShaguTweaks.SellValueDB[item_info.item_id] / charges
				end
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

			if de_value then
				start_price = max(start_price, 0.85 * de_value)
			end

			start_price = max(start_price, 0.91 * buyout_price)
			buyout_price = max(start_price, buyout_price)

			if de_value and buyout_price < 0.95 * de_value - 30 then
				aux.print('Autopricing recommends disenchanting!')
				return stop('Autopricing recommends disenchanting this item')
			end

			if kz_daily == 1 and vendor_price > 0 then
				if (hist_value and hist_value < 1.35 * vendor_price) or (hist_market and hist_market < 1.35 * vendor_price) then
					aux.print('Autopricing recommends vendoring!')
					return stop('Autopricing recommends selling this item to a vendor')
				end
			end

			if start_price == 0 or (kz_warn == 2 and kz_pricing == 0) then
				aux.print('Insufficient data for autopricing!')
				return stop('No price data; enter a starting or buyout price')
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
			aux.print('Posting failed:', tostring(error_message))
			ClearCursor()
			ClickAuctionSellItemButton()
			ClearCursor()
			return stop('Posting failed: ' .. tostring(error_message))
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
				aux.print('Auction was confirmed, but the sell slot did not clear; stopping.')
				return stop('Auction sell slot did not clear')
			end
			aux.print('Posting timed out; stopping.')
			ClearCursor()
			ClickAuctionSellItemButton()
			ClearCursor()
			return stop('Server did not confirm the auction')
		end)
	else
		return stop('Prepared stack no longer matches the request')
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


