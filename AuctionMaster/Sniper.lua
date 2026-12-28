local AM = AM
local Sniper = {}
AM.Sniper = Sniper

-- 评估某条拍卖是否命中捡漏规则，返回 reason, profit
function Sniper:Evaluate(row)
    local cfg = AM.db.sniper
    if not row or not row.link or not row.key then return nil end
    if cfg.ignored[row.key] then return nil end
    if (row.quality or 0) < (cfg.minQuality or 0) then return nil end

    local money = GetMoney() or 0
    local minProfit = cfg.minimumProfit or 5000
    local buy = (row.buyout and row.buyout > 0 and row.buyout <= money) and row.buyout or nil
    local bid = (row.nextBid and row.nextBid > 0 and row.nextBid <= money) and row.nextBid or nil

    -- 1. 书签捡漏（修复原版 BookmarkSniper 未定义变量）
    if cfg.bookmarkActive and cfg.bookmarks then
        for _, bm in ipairs(cfg.bookmarks) do
            if bm.name and string.find(string.lower(row.name), string.lower(bm.name), 1, true) then
                local maxUnit = bm.maxUnitPrice or 0
                if buy and maxUnit > 0 and row.unitBuyout <= maxUnit then
                    return "书签一口价", (maxUnit - row.unitBuyout) * row.count
                elseif bid and maxUnit > 0 and row.unitBid <= maxUnit then
                    return "书签竞拍", (maxUnit - row.unitBid) * row.count
                end
            end
        end
    end

    -- 2. 卖店套利
    if cfg.sellPriceActive then
        local vendorUnit = AM.ItemKey:GetVendorPrice(row.link)
        if vendorUnit and vendorUnit > 0 then
            local vendorTotal = vendorUnit * row.count
            if buy and vendorTotal > buy then
                return "卖店套利(一口)", vendorTotal - buy
            elseif bid and vendorTotal > bid then
                return "卖店套利(竞拍)", vendorTotal - bid
            end
        end
    end

    -- 3. 分解套利
    if cfg.disenchantActive then
        local deVal = AM.Disenchant:GetValue(row.link)
        if deVal and deVal > 0 then
            if buy and deVal > (buy + minProfit) then
                return "分解套利(一口)", deVal - buy
            elseif bid and deVal > (bid + minProfit) then
                return "分解套利(竞拍)", deVal - bid
            end
        end
    end

    -- 4. 市场价捡漏
    if cfg.marketPriceActive then
        local marketUnit = AM.Statistic:GetMarketPrice(row.key)
        if marketUnit and marketUnit > 0 then
            local marketTotal = marketUnit * row.count
            if buy and marketTotal > (buy + minProfit) then
                return "市场低价(一口)", marketTotal - buy
            elseif bid and marketTotal > (bid + minProfit) then
                return "市场低价(竞拍)", marketTotal - bid
            end
        end
    end

    return nil
end

function Sniper:AddBookmark(name, maxUnitPrice)
    if not name or name == "" or not maxUnitPrice or maxUnitPrice <= 0 then return end
    table.insert(AM.db.sniper.bookmarks, { name = name, maxUnitPrice = math.floor(maxUnitPrice) })
    AM:Print("已添加捡漏书签：" .. name .. " <= " .. AM:FormatMoney(maxUnitPrice, false))
end

function Sniper:OpenCreateDialog()
    if not self.createDialog then
        local d = AM.UI:CreateBackdropFrame("Frame", "AMSnipeCreateDialog", UIParent)
        d:SetWidth(300)
        d:SetHeight(160)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
        d:SetFrameStrata("DIALOG")
        local title = AM.UI:CreateLabel(d, "新建捡漏书签", "GameFontNormal")
        title:SetPoint("TOP", d, "TOP", 0, -12)

        local l1 = AM.UI:CreateLabel(d, "物品关键词：")
        l1:SetPoint("TOPLEFT", d, "TOPLEFT", 18, -42)
        d.nameBox = AM.UI:CreateEditBox(d, 160, 20)
        d.nameBox:SetPoint("LEFT", l1, "RIGHT", 6, 0)

        local l2 = AM.UI:CreateLabel(d, "单价上限：")
        l2:SetPoint("TOPLEFT", d, "TOPLEFT", 18, -76)
        d.priceBox = AM.UI:CreateEditBox(d, 160, 20)
        d.priceBox:SetPoint("LEFT", l2, "RIGHT", 18, 0)
        local hint = AM.UI:CreateLabel(d, "例：1g 50s 或 15000", "GameFontDisableSmall")
        hint:SetPoint("TOPLEFT", d.priceBox, "BOTTOMLEFT", 0, -2)

        AM.UI:CreateButton(d, 90, 22, "添加", function()
            local nm = d.nameBox:GetText()
            local pr = AM:ParseMoney(d.priceBox:GetText())
            if nm ~= "" and pr > 0 then
                Sniper:AddBookmark(nm, pr)
                d:Hide()
            else
                AM:Print("请填写有效关键词和价格上限。")
            end
        end):SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 40, 14)

        AM.UI:CreateButton(d, 90, 22, "关闭", function() d:Hide() end):SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -40, 14)
        self.createDialog = d
    end
    self.createDialog:Show()
end
