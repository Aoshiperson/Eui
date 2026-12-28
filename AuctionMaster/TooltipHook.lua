local AM = AM
local TH = {}
AM.TooltipHook = TH

local function addAuctionLines(tooltip, link, count)
    if not AM.db or not AM.db.tooltip or not AM.db.tooltip.activated or not link then return end
    local cfg = AM.db.tooltip
    local lower, med, hist, num, outdated = AM.Statistic:GetPrices(link)
    local deVal = cfg.showDisenchant and AM.Disenchant:GetValue(link) or 0
    if not lower and not med and not hist and deVal <= 0 then return end

    count = math.max(1, tonumber(count) or 1)
    if cfg.showLabel then
        tooltip:AddLine("|cff00ccffAuctionMaster|r")
    end

    local function addPriceLine(label, unitPrice, color)
        if not unitPrice or unitPrice <= 0 then return end
        local txt = AM:FormatMoney(unitPrice, nil, true)
        if count > 1 then
            txt = txt .. " (" .. AM:FormatMoney(unitPrice * count, nil, true) .. ")"
        end
        tooltip:AddDoubleLine((color or "|cffffffff") .. label .. "|r", txt)
    end

    local showHistOnly = outdated or (not lower and not med)
    local histColor = (showHistOnly and cfg.historicOnlyColor) and "|cffaaaaaa" or "|cffffd100"

    if not showHistOnly then
        if cfg.showLower and lower then
            addPriceLine(string.format("最低 [%d]", num or 0), lower, "|cff00ff00")
        end
        if cfg.showMedian and med then
            addPriceLine("中位", med, "|cffffff00")
        end
    end
    if cfg.showHistoric and hist and (cfg.alwaysHistoric or showHistOnly) then
        addPriceLine("历史", hist, histColor)
    end
    if deVal and deVal > 0 then
        addPriceLine("分解估值", deVal, "|cffcc88ff")
    end
    tooltip:Show()
end

function TH:Install()
    if self.installed then return end
    self.installed = true

    local function wrap(method, resolver)
        local orig = GameTooltip[method]
        if type(orig) ~= "function" then return end
        GameTooltip[method] = function(self, ...)
            local r1, r2, r3 = orig(self, ...)
            local link, count = resolver(...)
            if link then addAuctionLines(self, link, count) end
            return r1, r2, r3
        end
    end

    wrap("SetBagItem", function(bag, slot)
        local link = GetContainerItemLink(bag, slot)
        local _, count = GetContainerItemInfo(bag, slot)
        return link, count
    end)

    wrap("SetAuctionItem", function(listType, index)
        local link = GetAuctionItemLink(listType, index)
        local _, _, count = GetAuctionItemInfo(listType, index)
        return link, count
    end)

    wrap("SetInventoryItem", function(unit, slot)
        return GetInventoryItemLink(unit, slot), 1
    end)

    wrap("SetHyperlink", function(link)
        return link, 1
    end)

    wrap("SetAuctionSellItem", function()
        local name = GetAuctionSellItemInfo()
        if not name then return nil end
        return AM.Seller and AM.Seller.currentItemLink, AM.Seller and AM.Seller.currentStackSize or 1
    end)
end
