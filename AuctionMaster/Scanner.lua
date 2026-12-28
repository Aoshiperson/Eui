local AM = AM
local Scanner = {}
AM.Scanner = Scanner

local state = {
    active = false,
    mode = nil,       -- "query" | "snipe" | "item" | "own"
    page = 0,
    totalPages = 1,
    query = nil,
    results = {},
    snapshot = {},
    startTime = 0,
    onDone = nil,
    onProgress = nil,
    waitingForUpdate = false,
}

-- 进度条浮窗
local function ensureProgressBar()
    if Scanner.progress then return Scanner.progress end
    local f = AM.UI:CreateBackdropFrame("Frame", "AMScanProgress", UIParent, 0.05, 0.05, 0.08, 0.92)
    f:SetWidth(260)
    f:SetHeight(56)
    f:SetPoint("TOP", UIParent, "TOP", 0, -90)
    f:SetFrameStrata("DIALOG")
    f.text = AM.UI:CreateLabel(f, "正在扫描...", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    f.text:SetWidth(200)
    f.bar = CreateFrame("StatusBar", nil, f)
    f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
    f.bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -56, 10)
    f.bar:SetHeight(14)
    f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    f.bar:SetStatusBarColor(0.2, 0.7, 1.0)
    f.bar:SetMinMaxValues(0, 1)
    f.bar:SetValue(0)
    f.stopBtn = AM.UI:CreateButton(f, 44, 20, "停止", function() Scanner:Stop() end)
    f.stopBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    f:Hide()
    Scanner.progress = f
    return f
end

function Scanner:ShowProgress(msg, cur, maxVal)
    local f = ensureProgressBar()
    f.text:SetText(msg or "扫描中...")
    f.bar:SetMinMaxValues(0, math.max(1, maxVal or 1))
    f.bar:SetValue(cur or 0)
    f:Show()
end

function Scanner:HideProgress()
    if self.progress then self.progress:Hide() end
end

function Scanner:IsBusy()
    return state.active
end

function Scanner:Stop()
    if not state.active then return end
    state.active = false
    state.waitingForUpdate = false
    self:HideProgress()
    AM:Print("扫描已停止。")
end

local function sendNextPage()
    if not state.active then return end
    if not CanSendAuctionQuery() then
        AM:After(AM.db.scanSpeed or 0.25, sendNextPage)
        return
    end
    local q = state.query
    state.waitingForUpdate = true
    -- 1.12.1 QueryAuctionItems（9 参数）
    QueryAuctionItems(
        q.name or "",
        q.minLevel or "",
        q.maxLevel or "",
        q.invTypeIndex or 0,
        q.classIndex or 0,
        q.subclassIndex or 0,
        state.page,
        q.isUsable or 0,
        q.qualityIndex or 0
    )
    Scanner:ShowProgress(string.format("扫描第 %d / %d 页...", state.page + 1, math.max(1, state.totalPages)), state.page, state.totalPages)
end

-- 读取当前页结果（1.12.1 GetAuctionItemInfo 返回 13 值）
local function collectPage()
    local batch, total = GetNumAuctionItems("list")
    total = total or 0
    batch = batch or 0
    state.totalPages = math.max(1, math.ceil(total / 50))

    for i = 1, batch do
        local name, texture, count, quality, canUse, level, minBid, minInc, buyout, bidAmount, highBidder, owner, saleStatus = GetAuctionItemInfo("list", i)
        local link = GetAuctionItemLink("list", i)
        local timeLeft = GetAuctionItemTimeLeft("list", i)
        if name and link then
            count = math.max(1, count or 1)
            local curBid = (bidAmount and bidAmount > 0) and (bidAmount + (minInc or 0)) or (minBid or 0)
            local unitBuyout = (buyout and buyout > 0) and math.floor(buyout / count) or 0
            local key = AM.ItemKey:FromLink(link)

            -- 记入统计快照
            if key and unitBuyout > 0 then
                local s = state.snapshot[key]
                if not s then
                    s = { buyouts = {}, totalQty = 0 }
                    state.snapshot[key] = s
                end
                table.insert(s.buyouts, unitBuyout)
                s.totalQty = s.totalQty + count
            end

            local row = {
                index = i,
                page = state.page,
                name = name,
                texture = texture,
                count = count,
                quality = quality or 1,
                level = level or 0,
                minBid = minBid or 0,
                minInc = minInc or 0,
                bidAmount = bidAmount or 0,
                nextBid = curBid,
                buyout = buyout or 0,
                unitBuyout = unitBuyout,
                unitBid = math.floor(curBid / count),
                highBidder = highBidder,
                owner = owner or "",
                timeLeft = timeLeft or 0,
                link = link,
                key = key,
            }

            if state.mode == "snipe" then
                local reason, profit = AM.Sniper:Evaluate(row)
                if reason then
                    row.snipeReason = reason
                    row.profit = profit or 0
                    table.insert(state.results, row)
                end
            else
                table.insert(state.results, row)
            end
        end
    end
end

AM:RegisterEvent("AUCTION_ITEM_LIST_UPDATE", function()
    if not state.active or not state.waitingForUpdate then return end
    state.waitingForUpdate = false
    collectPage()
    if state.onProgress then state.onProgress(state.results, state.page, state.totalPages) end

    if state.page + 1 < state.totalPages then
        state.page = state.page + 1
        AM:After(AM.db.scanSpeed or 0.25, sendNextPage)
    else
        state.active = false
        AM.Statistic:CommitSnapshot(state.snapshot)
        Scanner:HideProgress()
        local elapsed = math.floor((GetTime() - state.startTime) * 10 + 0.5) / 10
        AM:Print(string.format("扫描完成：共 %d 条（耗时 %.1f 秒）。", #state.results, elapsed))
        if state.onDone then state.onDone(state.results, state.snapshot) end
    end
end)

function Scanner:StartQuery(query, onDone, onProgress, mode)
    if state.active then
        AM:Print("当前已有扫描在进行中。")
        return
    end
    state.active = true
    state.mode = mode or "query"
    state.page = 0
    state.totalPages = 1
    state.query = query or {}
    state.results = {}
    state.snapshot = {}
    state.startTime = GetTime()
    state.onDone = onDone
    state.onProgress = onProgress
    sendNextPage()
end

function Scanner:StartSnipeScan(onDone)
    local q = { qualityIndex = AM.db.sniper.minQuality or 1 }
    self:StartQuery(q, onDone, nil, "snipe")
end

-- 购买/竞拍确认弹窗
function Scanner:OpenBuyDialog(row, isBuyout)
    if not row then return end
    if not self.buyDialog then
        local d = AM.UI:CreateBackdropFrame("Frame", "AMBuyDialog", UIParent)
        d:SetWidth(300)
        d:SetHeight(140)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
        d:SetFrameStrata("DIALOG")
        d.title = AM.UI:CreateLabel(d, "", "GameFontNormal")
        d.title:SetPoint("TOP", d, "TOP", 0, -14)
        d.info = AM.UI:CreateLabel(d, "", "GameFontHighlightSmall")
        d.info:SetPoint("TOP", d, "TOP", 0, -40)
        d.info:SetWidth(270)
        d.okBtn = AM.UI:CreateButton(d, 100, 24, "确认", function()
            local r = d.row
            local price = d.isBuyout and r.buyout or r.nextBid
            if r and price and price > 0 then
                PlaceAuctionBid("list", r.index, price)
                AM:Print((d.isBuyout and "一口价购买：" or "竞拍出价：") .. r.name .. " - " .. AM:FormatMoney(price, false))
            end
            d:Hide()
        end)
        d.okBtn:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 36, 16)
        d.cancelBtn = AM.UI:CreateButton(d, 100, 24, "取消", function() d:Hide() end)
        d.cancelBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -36, 16)
        self.buyDialog = d
    end
    local d = self.buyDialog
    d.row = row
    d.isBuyout = isBuyout
    local price = isBuyout and row.buyout or row.nextBid
    d.title:SetText(isBuyout and "确认一口价购买" or "确认竞拍出价")
    d.info:SetText(string.format("%s x%d\n金额：%s\n卖家：%s", row.name, row.count, AM:FormatMoney(price, false), row.owner or "?"))
    d:Show()
end
