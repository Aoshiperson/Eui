-- [tabs/search/core.lua]
module 'aux.tabs.search'
do
local aux = require 'aux'

local tab = aux.tab '搜索'

StaticPopupDialogs.AUX_SEARCH_TABLE_FULL = {
	text = '列表已满！\n后续搜索结果仍会被处理，但不再显示在列表中。',
	button1 = '确定',
	showAlert = 1,
	timeout = 0,
	hideOnEscape = 1,
}

function tab.OPEN()
	if not aux.initialization_ready() or not search_frame_ready then
		if aux.show_stock_ui then
			aux.show_stock_ui()
		end
		return
	end
	frame:Show()
end

function tab.CLOSE()
	if search_table then
		search_table:SetSelectedRecord()
	end
	frame:Hide()
end

function M.set_filter(filter_string)
	if not search_box then return false end
	search_box:SetFocus()
	search_box:SetText(filter_string or '')
	return true
end

function blizzard_page_index(str)
	if tonumber(str) then
		return max(0, tonumber(str) - 1)
	end
end
end

-- [tabs/search/results.lua]
module 'aux.tabs.search'
do
local aux = require 'aux'
local info = require 'aux.util.info'
local filter_util = require 'aux.util.filter'
local scan_util = require 'aux.util.scan'
local scan = require 'aux.core.scan'

search_scan_id = 0

local search_state

function aux.handle.LOAD()
	if not search_frame_ready or not search_status_bar or not search_table then
		error('Search UI did not finish loading (checkpoint: ' .. tostring(search_frame_load_stage or 'before frame.lua') .. ')')
	end
	search_state = {
		records = {},
		filter_string = nil,
		first_page = nil,
		last_page = nil,
		active = false,
		continuation = nil,
		status_bar = search_status_bar,
		table = search_table,
	}
	search_state.status_bar:update_status(1, 1)
	search_state.status_bar:set_text('')
	search_state.table:SetSort(1, 2, 3, 4, 5, 6, 7, 8, 9)
	search_state.table:Reset()
	search_state.table:SetDatabase(search_state.records)
	frame:SetScript('OnUpdate', on_update)
end

function current_search()
	return search_state
end

function clear_control_focus()
	search_box:ClearFocus()
	first_page_input:ClearFocus()
	last_page_input:ClearFocus()
end

function update_continuation()
	if search_state.continuation then
		resume_button:Show()
		search_box:SetPoint('RIGHT', resume_button, 'LEFT', -4, 0)
	else
		resume_button:Hide()
		search_box:SetPoint('RIGHT', start_button, 'LEFT', -4, 0)
	end
end

function discard_continuation()
	scan.abort(search_scan_id)
	search_state.continuation = nil
	update_continuation()
end

function update_start_stop()
	if search_state.active then
		stop_button:Show()
		start_button:Hide()
	else
		start_button:Show()
		stop_button:Hide()
	end
end

function start_search(queries, continuation)
	local current_query, current_page, start_query, start_page
	local search = search_state
	local total_queries = #queries

	if continuation then
		start_query, start_page = unpack(continuation)
		for _ = 1, start_query - 1 do
			tremove(queries, 1)
		end
		queries[1].blizzard_query.first_page = (queries[1].blizzard_query.first_page or 0) + start_page - 1
		search.table:SetSelectedRecord()
	else
		start_query, start_page = 1, 1
	end

	search_scan_id = scan.start{
		type = 'list',
		queries = queries,
		on_scan_start = function()
			search.status_bar:update_status(0, 0)
			search.status_bar:set_text(continuation and '正在继续扫描...' or '正在扫描拍卖行...')
		end,
		on_page_loaded = function(_, total_scan_pages)
			current_page = current_page + 1
			total_scan_pages = max(total_scan_pages + (start_page - 1), 1)
			current_page = min(current_page, total_scan_pages)
			search.status_bar:update_status((current_query - 1) / #queries, current_page / total_scan_pages)
			search.status_bar:set_text(format('正在扫描 %d / %d (第 %d / %d 页)', current_query, total_queries, current_page, total_scan_pages))
		end,
		on_page_scanned = function()
			search.table:SetDatabase()
		end,
		on_start_query = function()
			current_query = current_query and current_query + 1 or start_query
			current_page = current_page and 0 or start_page - 1
		end,
		on_auction = function(auction_record)
			if #search.records < 2000 then
				tinsert(search.records, auction_record)
				if #search.records == 2000 then
					StaticPopup_Show('AUX_SEARCH_TABLE_FULL')
				end
			end
		end,
		on_complete = function()
			search.status_bar:update_status(1, 1)
			search.status_bar:set_text('扫描完成')
			search.active = false
			update_start_stop()
		end,
		on_abort = function()
			search.status_bar:update_status(1, 1)
			search.status_bar:set_text('扫描已暂停')
			search.continuation = current_query and {current_query, current_page + 1} or {start_query, start_page}
			update_continuation()
			search.active = false
			update_start_stop()
		end,
	}
end

function M.execute(resume)
	if not search_state then return end
	if resume then
		search_box:SetText(search_state.filter_string or '')
	end
	local filter_string = search_box:GetText()
	local first_page = blizzard_page_index(first_page_input:GetNumLetters() > 0 and first_page_input:GetNumber() or nil)
	local last_page = blizzard_page_index(last_page_input:GetNumLetters() > 0 and last_page_input:GetNumber() or nil)

	local queries, err = filter_util.queries(filter_string)
	if not queries then
		aux.print('无效的搜索条件:', err)
		return
	end

	if resume then
		search_state.table:SetSelectedRecord()
	else
		search_state.filter_string = filter_string
		search_state.first_page = first_page
		search_state.last_page = last_page
		search_state.records = {}
		search_state.table:Reset()
		search_state.table:SetDatabase(search_state.records)
	end

	local continuation = resume and search_state.continuation
	discard_continuation()
	search_state.active = true
	update_start_stop()
	clear_control_focus()
	for _, query in ipairs(queries) do
		query.blizzard_query.first_page = search_state.first_page
		query.blizzard_query.last_page = search_state.last_page
	end
	start_search(queries, continuation)
end

do
	local scan_id = 0
	local IDLE, SEARCHING, FOUND = aux.enum(3)
	local state = IDLE
	local found_index

	local function action_failed(action, record, reason)
		aux.print(action .. ' 失败:', reason or '未知错误')
		state = IDLE
		found_index = nil
		bid_button:Disable()
		buyout_button:Disable()
		if aux.auction_house_is_open() and frame:IsVisible() and search_state.table:ContainsRecord(record) then
			find_auction(record)
		end
	end

	function find_auction(record)
		if not search_state.table:ContainsRecord(record) or info.is_player(record.owner) then
			return
		end
		scan.abort(scan_id)
		state = SEARCHING
		scan_id = scan_util.find(
			record,
			search_state.status_bar,
			function() state = IDLE end,
			function()
				state = IDLE
				search_state.table:RemoveAuctionRecord(record)
			end,
			function(index)
				local sel = search_state.table:GetSelection()
				if sel and sel.record ~= record then return end
				state = FOUND
				found_index = index

				if not record.high_bidder then
					bid_button:SetScript('OnClick', function()
						if scan_util.test(record, index) and search_state.table:ContainsRecord(record) then
							bid_button:Disable()
							buyout_button:Disable()
							local on_success = (record.buyout_price == 0 or record.bid_price < record.buyout_price) and function()
								info.bid_update(record)
								search_state.table:SetDatabase()
							end or function() search_state.table:RemoveAuctionRecord(record) end
							aux.place_bid('list', index, record.bid_price, on_success, function(reason)
								action_failed('竞标', record, reason)
							end)
						end
					end)
					bid_button:Enable()
				else
					bid_button:Disable()
				end

				if record.buyout_price > 0 then
					buyout_button:SetScript('OnClick', function()
						if scan_util.test(record, index) and search_state.table:ContainsRecord(record) then
							bid_button:Disable()
							buyout_button:Disable()
							aux.place_bid('list', index, record.buyout_price, function()
								search_state.table:RemoveAuctionRecord(record)
							end, function(reason)
								action_failed('一口价', record, reason)
							end)
						end
					end)
					buyout_button:Enable()
				else
					buyout_button:Disable()
				end
			end
		)
	end

	local last_verify = 0
	function on_update()
		if not search_state or not search_state.table then
			if buyout_button then buyout_button:Disable() end
			if bid_button then bid_button:Disable() end
			return
		end
		if state == IDLE or state == SEARCHING then
			buyout_button:Disable()
			bid_button:Disable()
		end
		if state == SEARCHING then return end

		local selection = search_state.table:GetSelection()
		if not selection then
			state = IDLE
		elseif state == IDLE then
			find_auction(selection.record)
		elseif state == FOUND then
			local now = GetTime()
			if now - last_verify >= .25 then
				last_verify = now
				if not scan_util.test(selection.record, found_index) then
					buyout_button:Disable()
					bid_button:Disable()
					if not aux.bid_in_progress() then state = IDLE end
				end
			end
		end
	end
end
end

-- [tabs/search/frame.lua]
module 'aux.tabs.search'
do
local aux = require 'aux'
local scan = require 'aux.core.scan'
local gui = require 'aux.gui'
local auction_listing = require 'aux.gui.auction_listing'

search_frame_load_stage = 'controls'
search_frame_ready = false

frame = CreateFrame('Frame', nil, aux.frame)
frame:SetAllPoints()
frame:SetScript('OnUpdate', nil)
frame:Hide()

frame.results = gui.panel(frame)
frame.results:SetPoint('TOPLEFT', frame, 4, -44)
frame.results:SetPoint('BOTTOMRIGHT', aux.frame.content, 'BOTTOMRIGHT', 0, 0)

do
	local label = gui.label(frame, gui.font_size.small)
	label:SetPoint('TOPLEFT', 8, -14)
	label:SetText('页码:')
	range_label = label
end
do
	local function change()
		if this:GetNumLetters() == 0 then return end
		local page = max(1, floor(tonumber(this:GetNumber()) or 1))
		if this:GetNumber() ~= page then this:SetNumber(page) end
	end
	local editbox1 = gui.numberbox(frame)
	editbox1:SetDigitLimit(4)
	editbox1:SetPoint('LEFT', range_label, 'RIGHT', 4, 0)
	editbox1:SetWidth(40)
	editbox1:SetHeight(25)
	gui.refresh_layout(editbox1)
	editbox1:SetAlignment('CENTER')
	editbox1.select_all_on_focus = true
	editbox1:SetScript('OnTabPressed', function()
		if not IsShiftKeyDown() then last_page_input:SetFocus() end
	end)
	editbox1.enter = execute
	editbox1.change = change
	local dash = gui.label(editbox1, gui.font_size.medium)
	dash:SetPoint('LEFT', editbox1, 'RIGHT', 0, 0)
	dash:SetTextColor(aux.color.label.enabled())
	dash:SetText('-')
	first_page_input = editbox1

	local editbox2 = gui.numberbox(frame)
	editbox2:SetDigitLimit(4)
	editbox2:SetPoint('LEFT', first_page_input, 'RIGHT', 6, 0)
	editbox2:SetWidth(40)
	editbox2:SetHeight(25)
	gui.refresh_layout(editbox2)
	editbox2:SetAlignment('CENTER')
	editbox2.select_all_on_focus = true
	editbox2:SetScript('OnTabPressed', function()
		if IsShiftKeyDown() then first_page_input:SetFocus() else search_box:SetFocus() end
	end)
	editbox2.enter = execute
	editbox2.change = change
	last_page_input = editbox2
end
do
	local btn = gui.button(frame)
	btn:SetHeight(25)
	btn:SetPoint('TOPRIGHT', -5, -8)
	btn:SetText('搜索')
	btn:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	btn:SetScript('OnClick', function()
		if arg1 == 'RightButton' then
			set_filter(current_search().filter_string)
		end
		execute()
	end)
	start_button = btn
end
do
	local btn = gui.button(frame)
	btn:SetHeight(25)
	btn:SetPoint('TOPRIGHT', -5, -8)
	btn:SetText('暂停')
	btn:SetScript('OnClick', function() scan.abort(search_scan_id) end)
	btn:Hide()
	stop_button = btn
end
do
	local btn = gui.button(frame)
	btn:SetHeight(25)
	btn:SetPoint('RIGHT', start_button, 'LEFT', -4, 0)
	btn:SetBackdropColor(aux.color.state.enabled())
	btn:SetText('继续')
	btn:SetScript('OnClick', function() execute(true) end)
	btn:Hide()
	resume_button = btn
end
do
	local editbox = gui.textbox(frame)
	editbox:EnableMouse(1)
	editbox.formatter = nil
	editbox.escape = function() this:SetText(current_search().filter_string or '') end
	editbox:SetHeight(25)
	editbox:SetPoint('LEFT', last_page_input, 'RIGHT', 6, 0)
	editbox:SetPoint('RIGHT', start_button, 'LEFT', -4, 0)
	gui.refresh_layout(editbox)
	editbox:SetScript('OnTabPressed', function()
		if IsShiftKeyDown() then last_page_input:SetFocus() end
	end)
	local placeholder = gui.label(editbox, gui.font_size.small)
	placeholder:SetPoint('LEFT', editbox, 'LEFT', 6, 0)
	placeholder:SetTextColor(.55, .55, .55, .9)
	placeholder:SetText('输入物品名搜索...')
	local function update_placeholder()
		if (editbox:GetText() or '') == '' and not gui.editbox_has_focus(editbox) then
			placeholder:Show()
		else
			placeholder:Hide()
		end
	end
	editbox.focus_gain = update_placeholder
	editbox.focus_loss = update_placeholder
	editbox:SetScript('OnTextChanged', update_placeholder)
	editbox.enter = execute
	search_box = editbox
end
gui.horizontal_line(frame, -40)
do
	local f = CreateFrame('Frame', nil, frame)
	f:SetWidth(265)
	f:SetHeight(25)
	f:SetPoint('TOPLEFT', aux.frame.content, 'BOTTOMLEFT', 0, -6)
	status_bar_frame = f
end
do
	local btn = gui.button(frame.results)
	btn:SetPoint('TOPLEFT', status_bar_frame, 'TOPRIGHT', 5, 0)
	btn:SetText('竞标')
	btn:Disable()
	bid_button = btn
end
do
	local btn = gui.button(frame.results)
	btn:SetPoint('TOPLEFT', bid_button, 'TOPRIGHT', 5, 0)
	btn:SetText('一口价')
	btn:Disable()
	buyout_button = btn
end
do
	local btn = gui.button(frame.results)
	btn:SetPoint('TOPLEFT', buyout_button, 'TOPRIGHT', 5, 0)
	btn:SetText('清空')
	btn:SetScript('OnClick', function()
		while tremove(current_search().records) do end
		current_search().table:SetDatabase()
	end)
end

search_frame_load_stage = 'auction table'

search_status_bar = gui.status_bar(frame)
search_status_bar:SetAllPoints(status_bar_frame)

search_table = auction_listing.new(frame.results, 18, auction_listing.search_columns)
search_table:SetHandler('OnClick', function(row, button)
	local record = auction_listing.row_record(row)
	if not record then return end
	if IsAltKeyDown() then
		local sel = search_table:GetSelection()
		if sel and sel.record == record then
			if button == 'LeftButton' then
				buyout_button:Click()
			elseif button == 'RightButton' then
				bid_button:Click()
			end
		end
	end
end)
search_table:SetHandler('OnSelectionChanged', function(_, datum)
	bid_button:Disable()
	buyout_button:Disable()
	if not datum then return end
	find_auction(datum.record)
end)

search_frame_load_stage = 'ready'
search_frame_ready = true
end
