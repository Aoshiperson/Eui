-- [tabs/bids/core.lua]
module 'aux.tabs.bids'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local scan_util = require 'aux.util.scan'
local scan = require 'aux.core.scan'

local tab = aux.tab '竞标'

auction_records = {}
local bids_scan_id
local abort_find_scan

function tab.OPEN()
    frame:Show()
    scan_bids()
end

function tab.CLOSE()
	if bids_scan_id then
		scan.abort(bids_scan_id)
		bids_scan_id = nil
	end
	if abort_find_scan then
		abort_find_scan()
	end
    frame:Hide()
end

function update_listing()
    listing:SetDatabase(auction_records)
end

function M.scan_bids()

    status_bar:update_status(0, 0)
    status_bar:set_text('正在扫描拍卖行...')

    aux.wipe(auction_records)
    update_listing()
	local started_scan_id
	started_scan_id = scan.start{
        type = 'bidder',
        queries = {{blizzard_query = {}}},
        on_page_loaded = function(page, total_pages)
            status_bar:update_status(page / total_pages, 0)
            status_bar:set_text(format('正在扫描 (第 %d / %d 页)', page, total_pages))
        end,
        on_auction = function(auction_record)
            tinsert(auction_records, auction_record)
        end,
        on_complete = function()
			if bids_scan_id == started_scan_id then bids_scan_id = nil end
            status_bar:update_status(1, 1)
            status_bar:set_text('扫描完成')
            update_listing()
        end,
        on_abort = function()
			if bids_scan_id == started_scan_id then bids_scan_id = nil end
            status_bar:update_status(1, 1)
            status_bar:set_text('扫描已中止')
        end,
    }
	bids_scan_id = started_scan_id
end

do
    local scan_id = 0
    local IDLE, SEARCHING, FOUND = aux.enum(3)
    local state = IDLE
    local found_index

	abort_find_scan = function()
		scan.abort(scan_id)
		scan_id = 0
		state = IDLE
		found_index = nil
		bid_button:Disable()
		buyout_button:Disable()
	end

	local function action_failed(action, record, reason)
		aux.print(action .. ' 失败:', reason or '未知错误')
		state = IDLE
		found_index = nil
		bid_button:Disable()
		buyout_button:Disable()
		if aux.auction_house_is_open() and frame:IsVisible() and listing:ContainsRecord(record) then
			find_auction(record)
		end
	end

    function find_auction(record)
        if not listing:ContainsRecord(record) then return end

        scan.abort(scan_id)
        state = SEARCHING
        scan_id = scan_util.find(
            record,
            status_bar,
            function() state = IDLE end,
            function()
                state = IDLE
                listing:RemoveAuctionRecord(record)
            end,
            function(index)
                state = FOUND
                found_index = index

                if not record.high_bidder then
                    bid_button:SetScript('OnClick', function()
                        if scan_util.test(record, index) and listing:ContainsRecord(record) then
							bid_button:Disable()
							buyout_button:Disable()
							local on_success = (record.buyout_price == 0 or record.bid_price < record.buyout_price) and function()
                                info.bid_update(record)
                                listing:SetDatabase()
							end or function() listing:RemoveAuctionRecord(record) end
							aux.place_bid('bidder', index, record.bid_price, on_success, function(reason)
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
                        if scan_util.test(record, index) and listing:ContainsRecord(record) then
							bid_button:Disable()
							buyout_button:Disable()
							aux.place_bid('bidder', index, record.buyout_price, function()
								listing:RemoveAuctionRecord(record)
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
        if state == IDLE or state == SEARCHING then
            buyout_button:Disable()
            bid_button:Disable()
        end

        if state == SEARCHING then return end

        local selection = listing:GetSelection()
        if not selection then
            state = IDLE
        elseif selection and state == IDLE then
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

-- [tabs/bids/frame.lua]
module 'aux.tabs.bids'

do
local aux = require 'aux'
local info = require 'aux.util.info'
local gui = require 'aux.gui'
local auction_listing = require 'aux.gui.auction_listing'
local search_tab = require 'aux.tabs.search'

frame = CreateFrame('Frame', nil, aux.frame)
frame:SetAllPoints()
frame:SetScript('OnUpdate', on_update)
frame:Hide()

frame.listing = gui.panel(frame)
frame.listing:SetPoint('TOP', frame, 'TOP', 0, -8)
frame.listing:SetPoint('BOTTOMLEFT', aux.frame.content, 'BOTTOMLEFT', 0, 0)
frame.listing:SetPoint('BOTTOMRIGHT', aux.frame.content, 'BOTTOMRIGHT', 0, 0)

listing = auction_listing.new(frame.listing, 20, auction_listing.bids_columns)
listing:SetSort(1, 2, 3, 4, 5, 6, 7, 8)
listing:Reset()
listing:SetHandler('OnClick', function(row, button)
	local record = auction_listing.row_record(row)
	if not record then return end
	if IsAltKeyDown() then
		if listing:GetSelection().record == record then
			if button == 'LeftButton' then
				buyout_button:Click()
			elseif button == 'RightButton' then
				bid_button:Click()
			end
		end
	elseif button == 'RightButton' then
		aux.set_tab(1)
		search_tab.set_filter(strlower(info.item(record.item_id).name) .. '/exact')
		search_tab.execute(nil, false)
	end
end)
listing:SetHandler('OnSelectionChanged', function(rt, datum)
    if not datum then return end
    find_auction(datum.record)
end)

do
	status_bar = gui.status_bar(frame)
    status_bar:SetWidth(265)
    status_bar:SetHeight(25)
    status_bar:SetPoint('TOPLEFT', aux.frame.content, 'BOTTOMLEFT', 0, -6)
    status_bar:update_status(1, 0)
    status_bar:set_text('')
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', status_bar, 'TOPRIGHT', 5, 0)
    btn:SetText('竞标')
    btn:Disable()
    bid_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', bid_button, 'TOPRIGHT', 5, 0)
    btn:SetText('一口价')
    btn:Disable()
    buyout_button = btn
end
do
    local btn = gui.button(frame)
    btn:SetPoint('TOPLEFT', buyout_button, 'TOPRIGHT', 5, 0)
    btn:SetText('刷新')
    btn:SetScript('OnClick', function()
        scan_bids()
    end)
end
end
