module 'aux.tabs.auctions'

local T = require 'T'
local aux = require 'aux'
local info = require 'aux.util.info'
local scan_util = require 'aux.util.scan'
local scan = require 'aux.core.scan'

local tab = aux.tab 'Auctions'

auction_records = T.acquire()
local auctions_scan_id
local abort_find_scan

function tab.OPEN()
    frame:Show()
    scan_auctions()
end

function tab.CLOSE()
	if auctions_scan_id then
		scan.abort(auctions_scan_id)
		auctions_scan_id = nil
	end
	if abort_find_scan then
		abort_find_scan()
	end
    frame:Hide()
end

function update_listing()
    listing:SetDatabase(auction_records)
end

function M.scan_auctions()

    status_bar:update_status(0, 0)
    status_bar:set_text('Scanning auctions...')

    T.wipe(auction_records)
    update_listing()
	local started_scan_id
	started_scan_id = scan.start{
        type = 'owner',
        queries = {{blizzard_query = T.acquire()}},
        on_page_loaded = function(page, total_pages)
            status_bar:update_status(page / total_pages, 0)
            status_bar:set_text(format('Scanning (Page %d / %d)', page, total_pages))
        end,
        on_auction = function(auction_record)
            tinsert(auction_records, auction_record)
        end,
        on_complete = function()
			if auctions_scan_id == started_scan_id then auctions_scan_id = nil end
            status_bar:update_status(1, 1)
            status_bar:set_text('Scan complete')
            update_listing()
        end,
        on_abort = function()
			if auctions_scan_id == started_scan_id then auctions_scan_id = nil end
            status_bar:update_status(1, 1)
            status_bar:set_text('Scan aborted')
        end,
    }
	auctions_scan_id = started_scan_id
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
		cancel_button:Disable()
	end

    local function reset_and_refresh()
        state = IDLE
        found_index = nil
        cancel_button:Disable()
        listing:SetSelectedRecord()
        if aux.auction_house_is_open() and frame:IsVisible() then
            scan_auctions()
        end
    end

	local function cancel_failed(reason)
		aux.print('Cancel failed:', reason or 'unknown error')
		reset_and_refresh()
	end

    function find_auction(record)
        if not listing:ContainsRecord(record) then return end

        scan.abort(scan_id)
        state = SEARCHING
        scan_id = scan_util.find(
            record,
            status_bar,
            function() state = IDLE end,
            function() state = IDLE; listing:RemoveAuctionRecord(record) end,
            function(index)
                state = FOUND
                found_index = index

                cancel_button:SetScript('OnClick', function()
                    local current = T.temp-info.auction(index, 'owner')
                    if current and current.search_signature == record.search_signature and (current.sale_status == nil or current.sale_status == 0) and listing:ContainsRecord(record) then
                        cancel_button:Disable()
						aux.cancel_auction(index, function() listing:RemoveAuctionRecord(record) end, cancel_failed)
                    else
                        reset_and_refresh()
                    end
                end)
                cancel_button:Enable()
            end
        )
    end

    local last_verify = 0
    function on_update()
        if state == IDLE or state == SEARCHING then
            cancel_button:Disable()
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
                    cancel_button:Disable()
                    if not aux.cancel_in_progress() then state = IDLE end
                end
            end
        end
    end
end


