module 'aux.core.stack'

local T = require 'T'
local aux = require 'aux'
local info = require 'aux.util.info'

local state

function aux.handle.CLOSE()
	stop()
end

function stack_size(slot)
    local container_item_info = T.temp-info.container_item(unpack(slot))
    return container_item_info and container_item_info.count or 0
end

function charges(slot)
    local container_item_info = T.temp-info.container_item(unpack(slot))
	return container_item_info and container_item_info.charges
end

function max_stack(slot)
	local container_item_info = T.temp-info.container_item(unpack(slot))
	return container_item_info and container_item_info.max_stack
end

function locked(slot)
	local container_item_info = T.temp-info.container_item(unpack(slot))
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
	local item_info = T.temp-info.container_item(unpack(slot))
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
	for _, slot in preferred do tinsert(slots, slot) end
	for _, slot in backpack do tinsert(slots, slot) end
	for _, slot in other do tinsert(slots, slot) end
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
	for _, to_slot in candidates do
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
				stop('Bags did not update after splitting the stack')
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
		stop('A free compatible bag slot is required to split this stack')
	end)
end

function process()
	if not state.target_slot or not matching_item(state.target_slot) then
		state.target_slot = find_item_slot()
		if not state.target_slot then
			return stop('Item is no longer available in bags')
		end
	end
	if charges(state.target_slot) then
		state.target_slot = find_charge_item_slot()
		if state.target_slot then
			return stop()
		else
			return stop('Requested charge count is unavailable')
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
		return stop('Not enough items remain for the requested stack')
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
		if not slot and not reason then reason = 'Could not prepare the requested stack' end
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


