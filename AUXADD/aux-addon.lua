-- [aux-addon.lua]
module 'aux'

do
local post = require 'aux.tabs.post'

M.version = 'AUX-emberveil-1.0'

local function aux_print(...)
	local parts = {}
	for i = 1, select('#', ...) do
		parts[i] = tostring(select(i, ...))
	end
	DEFAULT_CHAT_FRAME:AddMessage(LIGHTYELLOW_FONT_COLOR_CODE .. '<aux> ' .. table.concat(parts, ' '))
end
M.print = aux_print

local auction_house_open
local auction_ui_hooked
local bidder_update_generation, owner_update_generation = 0, 0
local current_bidder_page, current_owner_page

function M.bids_loaded() return current_bidder_page ~= nil end
function M.current_bidder_page() return current_bidder_page end
function M.current_owner_page() return current_owner_page end
function M.auction_update_generation(query_type)
	if query_type == 'bidder' then
		return bidder_update_generation
	elseif query_type == 'owner' then
		return owner_update_generation
	end
end
function M.auction_house_is_open() return auction_house_open end

function M.close_auction_house()
	if not auction_house_open then return end
	auction_house_open = nil
	CloseAuctionHouse()
end

local event_frame = CreateFrame'Frame'
for event in pairs({ADDON_LOADED = true, VARIABLES_LOADED = true, PLAYER_LOGIN = true, AUCTION_HOUSE_SHOW = true, AUCTION_HOUSE_CLOSED = true, AUCTION_BIDDER_LIST_UPDATE = true, AUCTION_OWNED_LIST_UPDATE = true}) do
	event_frame:RegisterEvent(event)
end

local set_handler = {}
M.handle = setmetatable({}, {__metatable=false, __newindex=function(_, k, v) set_handler[k](v) end})

do
	local handlers, handlers2 = {}, {}
	local load_running, load_complete, load_index = false, false, 1
	local load2_running, load2_complete, load2_index = false, false, 1
	local load_failed, load2_failed
	local startup_announced = false
	local variables_loaded = false

	function M.initialization_ready()
		return load_complete and load2_complete and not load_failed and not load2_failed
	end

	function M.print_last_load_error()
		local account = type(_G.aux) == 'table' and _G.aux.account
		local error_info = type(account) == 'table' and account.last_load_error
		if type(error_info) ~= 'table' then
			aux_print('未记录到 AUXADD 初始化错误。')
			return false
		end
		aux_print(format(
			'初始化 %s #%s 失败: %s',
			tostring(error_info.stage or '?'),
			tostring(error_info.index or '?'),
			tostring(error_info.message or '未知错误')
		))
		return true
	end

	local function report_load_failure(stage, index, error_message)
		local message = tostring(error_message or '未知错误')
		if type(_G.aux) == 'table' then
			if type(_G.aux.account) ~= 'table' then
				_G.aux.account = {}
			end
			_G.aux.account.last_load_error = {
				stage = stage,
				index = index,
				message = message,
			}
		end
		aux_print(format('初始化 %s #%d 失败: %s', stage, index, message))
	end

	local function player_identity_ready()
		local player_name = UnitName and UnitName('player')
		local realm = realm_name()
		return player_name and player_name ~= '' and realm and realm ~= '' and realm ~= 'Unknown Realm'
	end

	local function run_load_handlers()
		if load_complete then return true end
		if load_failed then return false end
		if not variables_loaded or load_running or not player_identity_ready() then return false end
		load_running = true
		while handlers[load_index] do
			local ok, error_message = pcall(handlers[load_index])
			if not ok then
				load_running = false
				load_failed = true
				report_load_failure('LOAD', load_index, error_message)
				return false
			end
			load_index = load_index + 1
		end
		load_running = false
		load_complete = true
		return true
	end

	local function run_load2_handlers()
		if load2_complete then return true end
		if load2_failed then return false end
		if load2_running or not run_load_handlers() then return false end
		local faction = UnitFactionGroup and UnitFactionGroup('player')
		if not faction or faction == '' then return false end
		load2_running = true
		while handlers2[load2_index] do
			local ok, error_message = pcall(handlers2[load2_index])
			if not ok then
				load2_running = false
				load2_failed = true
				report_load_failure('LOAD2', load2_index, error_message)
				return false
			end
			load2_index = load2_index + 1
		end
		load2_running = false
		load2_complete = true
		if type(_G.aux) == 'table' and type(_G.aux.account) == 'table' then
			_G.aux.account.last_load_error = nil
		end
		if not startup_announced then
			startup_announced = true
			DEFAULT_CHAT_FRAME:AddMessage(version)
		end
		return true
	end

	function set_handler.LOAD(f)
		tinsert(handlers, f)
	end
	function set_handler.LOAD2(f)
		tinsert(handlers2, f)
	end
	event_frame:SetScript('OnEvent', function()
		if event == 'ADDON_LOADED' then
			local addon_name = strlower(arg1 or '')
			if addon_name == 'auxadd' or addon_name == 'aux-addon' then
				run_load2_handlers()
			elseif arg1 == 'Blizzard_AuctionUI' then
                auction_ui_loaded()
			end
		elseif event == 'VARIABLES_LOADED' then
			variables_loaded = true
			run_load2_handlers()
		elseif event == 'PLAYER_LOGIN' then
			run_load2_handlers()
		else
			if event ~= 'AUCTION_HOUSE_SHOW' or run_load2_handlers() then
				_M[event]()
			else
				if load_failed or load2_failed then
					aux_print('AUXADD 初始化失败；本次会话改用暴雪原生拍卖行界面。')
					print_last_load_error()
					-- AUCTION_HOUSE_SHOW belongs to a real server-side auction
					-- session even when AUXADD failed to initialize.  Remember it so
					-- closing Blizzard UI calls CloseAuctionHouse; otherwise the
					-- server never sends a second AUCTION_HOUSE_SHOW event.
					auction_house_open = true
					if not AuctionFrame then
						ensure_auction_ui()
					end
					if show_stock_ui and AuctionFrame then
						local ok, error_message = pcall(show_stock_ui)
						if not ok then
							aux_print('无法显示暴雪拍卖行界面: ' .. tostring(error_message))
							close_auction_house()
						end
					else
						aux_print('暴雪拍卖行界面不可用。')
						close_auction_house()
					end
				else
					aux_print('初始化尚未完成，请重新打开拍卖行。')
				end
			end
		end
	end)
end

function handle.LOAD()
	local function ensure_table(parent, key)
		if type(parent[key]) ~= 'table' then
			parent[key] = {}
		end
		return parent[key]
	end

	if type(_G.aux) ~= 'table' then
		_G.aux = {}
	end
	local saved = _G.aux
	local account = ensure_table(saved, 'account')
	local realms = ensure_table(saved, 'realm')
	ensure_table(saved, 'faction')
	local characters = ensure_table(saved, 'character')

    M.account_data = assign(account, {
        scale = .51,
        ignore_owner = true,
        post_bid = false,
        post_duration = post.DURATION_24,
		post_stack = true,
        items = {},
        item_ids = {},
        auctionable_items = {},
        merchant_buy = {},
        merchant_sell = {},
    })
	ensure_table(account_data, 'items')
	ensure_table(account_data, 'item_ids')
	ensure_table(account_data, 'auctionable_items')
	ensure_table(account_data, 'merchant_buy')
	ensure_table(account_data, 'merchant_sell')
    do
        local key = format('%s|%s', realm_name(), UnitName'player')
		local character = ensure_table(characters, key)
        M.character_data = character
    end
    do
        local key = realm_name()
		local realm = ensure_table(realms, key)
        M.realm_data = assign(realm, {
            characters = {},
        })
		ensure_table(realm_data, 'characters')
		for name, last_seen in pairs(realm_data.characters) do
			if type(name) ~= 'string' or type(last_seen) ~= 'number' then
				realm_data.characters[name] = nil
			end
		end
    end
end

function handle.LOAD2()
	local key = format('%s|%s', realm_name(), UnitFactionGroup'player')
	if type(_G.aux.faction[key]) ~= 'table' then
		_G.aux.faction[key] = {}
	end
	M.faction_data = assign(_G.aux.faction[key], {
		history = {},
		post = {},
	})
	if type(faction_data.history) ~= 'table' then faction_data.history = {} end
	if type(faction_data.post) ~= 'table' then faction_data.post = {} end

	-- Emberveil maps the 768-high legacy UI canvas to the physical display.
	-- A 1.0 addon scale therefore makes this 768x447 window much larger than
	-- the reference layout. Migrate both the original default and the earlier
	-- 0.68 Emberveil value to the scale measured from the supplied reference.
	if tonumber(account_data.scale) == 1 or tonumber(account_data.scale) == .68 then
		account_data.scale = .51
	end
	account_data.emberveil_scale_migrated = true
	local scale = tonumber(account_data.scale) or .51
	local max_width_scale = (UIParent:GetWidth() - 20) / frame:GetWidth()
	local max_height_scale = (UIParent:GetHeight() - 20) / frame:GetHeight()
	scale = max(.35, min(scale, max_width_scale, max_height_scale))
	account_data.scale = scale
	frame:SetScale(scale)
end

function realm_name()
	local name
	if GetRealmName then
		name = GetRealmName()
	end
	if not name or name == '' then
		name = GetCVar'realmName'
	end
	return name or 'Unknown Realm'
end

tab_info = {}
function M.tab(name)
	local tab = {name = name}
	local tab_event = {
		OPEN = function(f) tab.OPEN = f end,
		CLOSE = function(f) tab.CLOSE = f end,
		USE_ITEM = function(f) tab.USE_ITEM = f end,
		CLICK_LINK = function(f) tab.CLICK_LINK = f end,
	}
	tinsert(tab_info, tab)
	return setmetatable({}, {__metatable=false, __newindex=function(_, k, v) tab_event[k](v) end})
end

do
	local index
	function M.get_tab() return tab_info[index] end
	function on_tab_click(i)
		CloseDropDownMenus()
		do (index and get_tab().CLOSE or pass)() end
		index = i
		do (index and get_tab().OPEN or pass)() end
	end
end

M.orig = setmetatable({[_G]={}}, {__index=function(self, key) return self[_G][key] end})
M.hook = function(...) local arg = { n = select('#', ...), ... }
	local name, object, handler
	if #arg == 3 then
		name, object, handler = unpack(arg)
	else
		object, name, handler = _G, unpack(arg)
	end
	handler = handler or getfenv(3)[name]
	orig[object] = orig[object] or {}
	assert(not orig[object][name], '"' .. name .. '" is already hooked into.')
	orig[object][name], object[name] = object[name], handler
	return hook
end

do
	local bid_state = { locked = nil }
	local cancel_state = { locked = nil }

	local function run_locked_action(state, label, expected_msg, busy_msg, on_success, on_failure, action_fn)
		local function fail(reason)
			if on_failure then
				on_failure(reason)
			else
				aux_print(label .. ' failed: ' .. reason)
			end
		end
		if state.locked then
			fail(busy_msg)
			return
		end
		state.locked = true
		local finished, listener_id
		local function finish(success, reason)
			if finished then return end
			finished = true
			if listener_id then kill_listener(listener_id) end
			state.locked = nil
			if success then
				if on_success then on_success() end
			else
				fail(reason)
			end
		end
		listener_id = event_listener('CHAT_MSG_SYSTEM', function()
			if arg1 == expected_msg then
				finish(true)
			end
		end)
		local ok, error_message = pcall(action_fn)
		if not ok then
			finish(false, tostring(error_message))
			return
		end
		thread(when, later(8), function() finish(false, '等待服务器确认超时') end)
	end

	function M.bid_in_progress() return bid_state.locked end
	function M.place_bid(type, index, amount, on_success, on_failure)
		local function fail(reason)
			if on_failure then on_failure(reason) else aux_print('竞标失败: ' .. reason) end
		end
		if not amount or amount < 1 or amount > 2000000000 then
			fail('竞标金额无效')
			return
		end
		local _, _, _, _, _, _, _, _, _, current_bid, high_bidder = GetAuctionItemInfo(type, index)
		local credit = high_bidder and (current_bid or 0) or 0
		if GetMoney() + credit < amount then
			fail('金币不足')
			return
		end
		run_locked_action(
			bid_state,
			'Bid',
			ERR_AUCTION_BID_PLACED,
			'已有另一笔竞标正在处理中',
			on_success,
			on_failure,
			function() return PlaceAuctionBid(type, index, amount) end
		)
	end

	function M.cancel_in_progress() return cancel_state.locked end
	function M.cancel_auction(index, on_success, on_failure)
		run_locked_action(
			cancel_state,
			'Cancel',
			ERR_AUCTION_REMOVED,
			'已有另一笔取消正在处理中',
			on_success,
			on_failure,
			function() return CancelAuction(index) end
		)
	end
end

function AUCTION_HOUSE_SHOW()
	if not ensure_auction_ui() then
		aux_print('无法加载 Blizzard_AuctionUI 组件。')
		return
	end
	auction_house_open = true
	showing_blizzard_ui = nil
	if AuctionFrame and AuctionFrame:IsVisible() then
		AuctionFrame:Hide()
	end
	local was_visible = frame:IsVisible()
	frame:Show()
	if not was_visible then
		set_tab(1)
	end
end

do
	local handlers = {}
	function set_handler.CLOSE(f)
		tinsert(handlers, f)
	end
	function AUCTION_HOUSE_CLOSED()
		auction_house_open = nil
		current_bidder_page = nil
		current_owner_page = nil
		for _, handler in pairs(handlers) do
			handler()
		end
		set_tab()
		frame:Hide()
	end
end

function AUCTION_BIDDER_LIST_UPDATE()
	bidder_update_generation = bidder_update_generation + 1
	current_bidder_page = last_bidder_page_requested or 0
end

do
	last_bidder_page_requested = nil
	last_owner_page_requested = nil
	function M.note_bidder_page_request(index)
		last_bidder_page_requested = index
	end
	function M.note_owner_page_request(index)
		last_owner_page_requested = index
	end
	function GetBidderAuctionItems(index)
		last_bidder_page_requested = index
		return orig.GetBidderAuctionItems(index)
	end
	function GetOwnerAuctionItems(index)
		last_owner_page_requested = index
		return orig.GetOwnerAuctionItems(index)
	end
	function AUCTION_OWNED_LIST_UPDATE()
		owner_update_generation = owner_update_generation + 1
		current_owner_page = last_owner_page_requested or 0
	end
end

function ensure_auction_ui()
	if not AuctionFrame then
		if AuctionFrame_LoadUI then
			AuctionFrame_LoadUI()
		elseif LoadAddOn then
			LoadAddOn('Blizzard_AuctionUI')
		end
	end
	if AuctionFrame then
		auction_ui_loaded()
	end
	return auction_ui_hooked
end

function auction_ui_loaded()
	if auction_ui_hooked or not AuctionFrame or not AuctionFrameAuctions then return auction_ui_hooked end
	AuctionFrame:SetScript('OnHide', function()
		if PlaySound then PlaySound('AuctionWindowClose') end
		if StaticPopup_Hide then
			StaticPopup_Hide('BUYOUT_AUCTION')
			StaticPopup_Hide('CANCEL_AUCTION')
		end
		if HideUIPanel and AuctionDressUpFrame and AuctionDressUpFrame:IsVisible() then
			HideUIPanel(AuctionDressUpFrame)
		end
		if showing_blizzard_ui then
			showing_blizzard_ui = nil
			if event ~= 'AUCTION_HOUSE_CLOSED' then
				close_auction_house()
			end
		end
	end)
	hook('AuctionFrame_Show', _G, pass)
	hook('ShowUIPanel', function(...) local arg = { n = select('#', ...), ... }
		if arg[1] == AuctionFrame then return AuctionFrame:Show() end
		return orig.ShowUIPanel(unpack(arg))
	end)
	hook 'GetBidderAuctionItems' 'GetOwnerAuctionItems' 'SetItemRef' 'UseContainerItem' 'AuctionFrameBrowse_OnEvent' 'AuctionFrameBid_OnEvent' 'AuctionFrameAuctions_OnEvent'
	auction_ui_hooked = true
	return true
end

AuctionFrameBrowse_OnEvent = function(...) local arg = { n = select('#', ...), ... }
	-- AUXADD queries the auction list while Blizzard's Browse frame is hidden.
	-- Its stock handler assumes OnShow already initialized .page and crashes
	-- when AUCTION_ITEM_LIST_UPDATE arrives first.
	if AuctionFrameBrowse:IsVisible() then
		AuctionFrameBrowse.page = AuctionFrameBrowse.page or 0
		return orig.AuctionFrameBrowse_OnEvent(unpack(arg))
	end
end

AuctionFrameBid_OnEvent = function(...) local arg = { n = select('#', ...), ... }
	-- The bidder frame has the same deferred .page initialization as Browse.
	if AuctionFrameBid:IsVisible() then
		AuctionFrameBid.page = AuctionFrameBid.page or 0
		return orig.AuctionFrameBid_OnEvent(unpack(arg))
	end
end

AuctionFrameAuctions_OnEvent = function(...) local arg = { n = select('#', ...), ... }
    if AuctionFrameAuctions:IsVisible() then
	    AuctionFrameAuctions.page = AuctionFrameAuctions.page or 0
	    return orig.AuctionFrameAuctions_OnEvent(unpack(arg))
    end
end

if AuctionFrame then
	auction_ui_loaded()
end
end

-- [control.lua]
module 'aux'


do
local event_frame = CreateFrame'Frame'

local listeners, threads = {}, {}

local thread_id
function M.thread_id() return thread_id end

function handle.LOAD()
	event_frame:SetScript('OnUpdate', UPDATE)
	event_frame:SetScript('OnEvent', EVENT)
end

function EVENT()
	for id, listener in pairs(listeners) do
		if listener.killed then
			listeners[id] = nil
		elseif event == listener.event then
			listener.cb(listener.kill)
		end
	end
end

do
	function UPDATE()
		for _, listener in pairs(listeners) do
			local event, needed = listener.event, false
			for _, listener in pairs(listeners) do
				needed = needed or listener.event == event and not listener.killed
			end
			if not needed then
				event_frame:UnregisterEvent(event)
			end
		end

		for id, thread in pairs(threads) do
			if thread.killed or not thread.k then
				threads[id] = nil
			else
				local k = thread.k
				thread.k = nil
				thread_id = id
				k()
				thread_id = nil
			end
		end
	end
end

do
	local id = 0
	function unique_id()
		id = id + 1
		return id
	end
end

function M.kill_listener(listener_id)
	local listener = listeners[listener_id]
	if listener then
		listener.killed = true
	end
end

function M.kill_thread(thread_id)
	local thread = threads[thread_id]
	if thread then
		thread.killed = true
	end
end

function M.event_listener(event, cb)
	local listener_id = unique_id()
	listeners[listener_id] = {
	event = event,
	cb = cb,
	kill = function(...) local arg = { n = select('#', ...), ... } if arg.n == 0 or arg[1] then kill_listener(listener_id) end end,
}
	event_frame:RegisterEvent(event)
	return listener_id
end

function M.on_next_event(event, callback)
	event_listener(event, function(kill) callback(); kill() end)
end

do
	local mt = {
		__call = function(self)
			return self.f(unpack(self))
		end,
	}

	M.thread = function(...) local arg = { n = select('#', ...), ... }
		arg.f = tremove(arg, 1)
		local thread_id = unique_id()
		threads[thread_id] = {k = setmetatable(arg, mt)}
		return thread_id
	end

	M.wait = function(...) local arg = { n = select('#', ...), ... }
		arg.f = tremove(arg, 1)
		threads[thread_id].k = setmetatable(arg, mt)
	end
end

M.when = function(...) local arg = { n = select('#', ...), ... }
	local c = tremove(arg, 1)
	local k = tremove(arg, 1)
	if c() then
		return k(unpack(arg))
	else
		return wait(when, c, k, unpack(arg))
	end
end
end

