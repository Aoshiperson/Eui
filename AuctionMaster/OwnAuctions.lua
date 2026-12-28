local AM = AM
local OA = {}
AM.OwnAuctions = OA

function OA:Build(parent)
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "AMOwnAuctionsTabFrame", parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -72)
    f:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 38)
    self.frame = f

    local cols = {
        { id = "name", title = "物品", width = 200, align = "LEFT", render = function(r)
            local _, _, _, hex = AM:GetQualityColor(r.quality)
            local tag = r.undercut and "|cffff4444[被压]|r " or ""
            return tag .. hex .. r.name .. "|r"
        end },
        { id = "count", title = "数量", width = 46, align = "RIGHT" },
        { id = "timeLeft", title = "时间", width = 46, align = "CENTER", render = function(r) return AM:FormatTimeLeft(r.timeLeft) end },
        { id = "bidAmount", title = "最高出价", width = 105, align = "RIGHT", render = function(r)
            return (r.bidAmount and r.bidAmount > 0) and AM:FormatMoney(r.bidAmount, nil, true) or "-"
        end },
        { id = "buyout", title = "一口价", width = 110, align = "RIGHT", render = function(r)
            return (r.buyout and r.buyout > 0) and AM:FormatMoney(r.buyout, nil, true) or "-"
        end },
        { id = "marketLower", title = "市场最低", width = 110, align = "RIGHT", render = function(r)
            return (r.marketLower and r.marketLower > 0) and AM:FormatMoney(r.marketLower, nil, true) or "-"
        end },
        { id = "highBidder", title = "出价者", width = 110, align = "LEFT" },
    }
    self.tbl = AM.UI:CreateTable(f, 770, 290, cols, 20)
    self.tbl:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -6)

    AM.UI:CreateButton(f, 80, 22, "刷新", function() OA:Refresh() end):SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 2)
    AM.UI:CreateButton(f, 90, 22, "检测压价", function() OA:CheckUndercut() end):SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 90, 2)
    AM.UI:CreateButton(f, 90, 22, "取消选中", function()
        local r = OA.tbl:GetSelected()
        if r then
            CancelAuction(r.index)
            AM:Print("已取消：" .. r.name)
            AM:After(0.5, function() OA:Refresh() end)
        end
    end):SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -124, 2)
    AM.UI:CreateButton(f, 114, 22, "一键取消被压价", function() OA:CancelUndercut() end):SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 2)

    self:Refresh()
    return f
end

function OA:Refresh()
    if not self.tbl then return end
    local num = GetNumAuctionItems("owner") or 0
    local rows = {}
    for i = 1, num do
        local name, texture, count, quality, canUse, level, minBid, minInc, buyout, bidAmount, highBidder, owner, saleStatus = GetAuctionItemInfo("owner", i)
        if name and saleStatus ~= 1 then
            local link = GetAuctionItemLink("owner", i)
            local key = link and AM.ItemKey:FromLink(link)
            count = math.max(1, count or 1)
            local unitBo = (buyout and buyout > 0) and math.floor(buyout / count) or 0
            local lower = key and AM.Statistic:GetPrices(key) or 0
            local isUndercut = (lower and lower > 0 and unitBo > 0 and lower < unitBo) or false
            table.insert(rows, {
                index = i,
                name = name,
                quality = quality or 1,
                count = count,
                timeLeft = GetAuctionItemTimeLeft("owner", i) or 0,
                bidAmount = bidAmount or 0,
                buyout = buyout or 0,
                unitBuyout = unitBo,
                marketLower = lower or 0,
                undercut = isUndercut,
                highBidder = highBidder or "",
                link = link,
                key = key,
            })
        end
    end
    self.tbl:SetData(rows)
end

function OA:CheckUndercut()
    self:Refresh()
    local seen, queue = {}, {}
    for _, r in ipairs(self.tbl.data) do
        if r.name and not seen[r.name] then
            seen[r.name] = true
            table.insert(queue, r.name)
        end
    end
    local function nextItem()
        if #queue == 0 then
            OA:Refresh()
            AM:Print("被压价检测完成。")
            return
        end
        local nm = table.remove(queue, 1)
        AM.Scanner:StartQuery({ name = nm }, function()
            AM:After(0.3, nextItem)
        end, nil, "own")
    end
    nextItem()
end

function OA:CancelUndercut()
    local indices = {}
    for _, r in ipairs(self.tbl.data) do
        if r.undercut and r.bidAmount == 0 then
            table.insert(indices, r.index)
        end
    end
    table.sort(indices, function(a, b) return a > b end)
    if #indices == 0 then
        AM:Print("没有可取消的被压价拍卖。")
        return
    end
    for _, idx in ipairs(indices) do
        CancelAuction(idx)
    end
    AM:Print("已批量取消 " .. #indices .. " 笔被压价拍卖。")
    AM:After(0.6, function() OA:Refresh() end)
end
