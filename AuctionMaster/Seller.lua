local AM = AM
local Seller = {}
AM.Seller = Seller

local PRICE_MODELS = {
    { text = "固定价", value = "FIX" },
    { text = "当前最低", value = "CURRENT" },
    { text = "压低最低", value = "LOWER" },
    { text = "压指定单", value = "UNDERCUT" },
    { text = "市场均价", value = "MARKET" },
    { text = "卖价倍率", value = "MULTIPLIER" },
}

local DURATIONS = {
    { text = "2 小时", value = 120 },
    { text = "8 小时", value = 480 },
    { text = "24 小时", value = 1440 },
}

Seller.currentItemLink = nil
Seller.currentKey = nil
Seller.currentBag = nil
Seller.currentSlot = nil
Seller.currentStackSize = 1
Seller.selectedModel = "LOWER"
Seller.selectedDuration = 480
Seller.undercutTarget = nil

function Seller:Build(parent)
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "AMSellerTabFrame", parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -72)
    f:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 38)
    self.frame = f

    -- 左侧背包物品列表
    local bagCols = {
        { id = "name", title = "背包物品", width = 180, align = "LEFT", render = function(r)
            local _, _, _, hex = AM:GetQualityColor(r.quality)
            return hex .. r.name .. "|r"
        end },
        { id = "total", title = "数量", width = 46, align = "RIGHT" },
    }
    self.bagTbl = AM.UI:CreateTable(f, 248, 310, bagCols, 20)
    self.bagTbl:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -6)
    self.bagTbl.onSelect = function(r)
        if r and AM.db.pickupByClick then
            Seller:SelectBagItem(r)
        end
    end

    -- 右侧上架控制区
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", f, "TOPLEFT", 260, -6)
    p:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -6)
    p:SetHeight(130)

    p.itemLbl = AM.UI:CreateLabel(p, "点击左侧物品开始上架", "GameFontNormal")
    p.itemLbl:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -2)

    local mLbl = AM.UI:CreateLabel(p, "定价模式")
    mLbl:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -28)
    p.modelDD = AM.UI:CreateDropDown(p, "AMSellerModelDD", 92, PRICE_MODELS, function() return Seller.selectedModel end, function(v)
        Seller.selectedModel = v
        Seller:RecalcPrices()
    end)
    p.modelDD:SetPoint("LEFT", mLbl, "RIGHT", -8, -2)

    local dLbl = AM.UI:CreateLabel(p, "时长")
    dLbl:SetPoint("LEFT", p.modelDD, "RIGHT", -4, 2)
    p.durDD = AM.UI:CreateDropDown(p, "AMSellerDurDD", 80, DURATIONS, function() return Seller.selectedDuration end, function(v)
        Seller.selectedDuration = v
    end)
    p.durDD:SetPoint("LEFT", dLbl, "RIGHT", -8, -2)

    local sLbl = AM.UI:CreateLabel(p, "每组数量")
    sLbl:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -60)
    p.stackSizeBox = AM.UI:CreateEditBox(p, 46, 20, true)
    p.stackSizeBox:SetPoint("LEFT", sLbl, "RIGHT", 6, 0)
    p.stackSizeBox:SetText("1")

    local nLbl = AM.UI:CreateLabel(p, "挂单组数")
    nLbl:SetPoint("LEFT", p.stackSizeBox, "RIGHT", 14, 0)
    p.stackCountBox = AM.UI:CreateEditBox(p, 46, 20, true)
    p.stackCountBox:SetPoint("LEFT", nLbl, "RIGHT", 6, 0)
    p.stackCountBox:SetText("1")

    local bLbl = AM.UI:CreateLabel(p, "起拍价")
    bLbl:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -90)
    p.bidBox = AM.UI:CreateEditBox(p, 110, 20)
    p.bidBox:SetPoint("LEFT", bLbl, "RIGHT", 6, 0)

    local boLbl = AM.UI:CreateLabel(p, "一口价")
    boLbl:SetPoint("LEFT", p.bidBox, "RIGHT", 14, 0)
    p.buyoutBox = AM.UI:CreateEditBox(p, 110, 20)
    p.buyoutBox:SetPoint("LEFT", boLbl, "RIGHT", 6, 0)

    AM.UI:CreateButton(p, 80, 22, "刷新价", function() Seller:ScanCurrent() end):SetPoint("LEFT", p.buyoutBox, "RIGHT", 10, 0)
    AM.UI:CreateButton(p, 90, 24, "开始上架", function() Seller:StartPosting() end):SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -4, 4)

    p.warnLbl = AM.UI:CreateLabel(p, "", "GameFontHighlightSmall")
    p.warnLbl:SetPoint("TOPLEFT", bLbl, "BOTTOMLEFT", 0, -8)

    self.panel = p

    -- 右下在售竞品列表（右键/点击可指定压价目标）
    local compCols = {
        { id = "owner", title = "卖家", width = 110, align = "LEFT" },
        { id = "count", title = "数量", width = 46, align = "RIGHT" },
        { id = "timeLeft", title = "时间", width = 46, align = "CENTER", render = function(r) return AM:FormatTimeLeft(r.timeLeft) end },
        { id = "unitBid", title = "单件竞价", width = 100, align = "RIGHT", render = function(r) return AM:FormatMoney(r.unitBid, nil, true) end },
        { id = "unitBuyout", title = "单件一口", width = 105, align = "RIGHT", render = function(r)
            return (r.unitBuyout and r.unitBuyout > 0) and AM:FormatMoney(r.unitBuyout, nil, true) or "-"
        end },
    }
    self.compTbl = AM.UI:CreateTable(f, 500, 176, compCols, 20)
    self.compTbl:SetPoint("TOPLEFT", f, "TOPLEFT", 260, -140)
    self.compTbl.onSelect = function(r)
        if r and r.unitBuyout and r.unitBuyout > 0 then
            Seller.undercutTarget = r.unitBuyout
            Seller.selectedModel = "UNDERCUT"
            Seller.panel.modelDD:Refresh()
            Seller:RecalcPrices()
        end
    end

    self:RefreshBags()
    return f
end

function Seller:RefreshBags()
    if not self.bagTbl then return end
    local grouped, list = {}, {}
    for bag = 0, 4 do
        for slot = 1, (GetContainerNumSlots(bag) or 0) do
            local link = GetContainerItemLink(bag, slot)
            local _, count, locked = GetContainerItemInfo(bag, slot)
            if link and count and count > 0 and not locked then
                local info = AM.ItemKey:GetInfo(link)
                local key = AM.ItemKey:FromLink(link)
                if info and key then
                    local g = grouped[key]
                    if not g then
                        g = { key = key, link = link, name = info.name, quality = info.quality, total = 0, bag = bag, slot = slot }
                        grouped[key] = g
                        table.insert(list, g)
                    end
                    g.total = g.total + count
                end
            end
        end
    end
    self.bagTbl:SetData(list)
end

function Seller:SelectBagItem(row)
    self.currentItemLink = row.link
    self.currentKey = row.key
    self.currentBag = row.bag
    self.currentSlot = row.slot
    self.undercutTarget = nil

    local cfg = AM.ItemKey:GetSettings(row.key)
    self.selectedModel = cfg.priceModel or (AM.db.autoPriceModel and "LOWER" or "CURRENT")
    self.selectedDuration = cfg.duration or AM.db.defaultDuration or 480
    self.panel.itemLbl:SetText(row.name .. " (库存 " .. row.total .. ")")
    self.panel.stackSizeBox:SetText(tostring(cfg.stackSize or 1))
    self.panel.stackCountBox:SetText(tostring(cfg.stackCount or 1))
    self.panel.modelDD:Refresh()
    self.panel.durDD:Refresh()
    self:RecalcPrices()
    self:ScanCurrent()
end

function Seller:ScanCurrent()
    if not self.currentItemLink then return end
    local info = AM.ItemKey:GetInfo(self.currentItemLink)
    if not info then return end
    AM.Scanner:StartQuery({ name = info.name }, function(rows)
        local filtered = {}
        for _, r in ipairs(rows) do
            if r.key == Seller.currentKey then
                table.insert(filtered, r)
            end
        end
        Seller.compTbl:SetData(filtered)
        Seller:RecalcPrices()
    end, nil, "item")
end

function Seller:RecalcPrices()
    if not self.currentKey then return end
    local p = self.panel
    local lower, med, hist = AM.Statistic:GetPrices(self.currentKey)
    local stackSize = math.max(1, tonumber(p.stackSizeBox:GetText()) or 1)
    self.currentStackSize = stackSize
    local cfg = AM.ItemKey:GetSettings(self.currentKey)
    local unitBo = 0

    if self.selectedModel == "FIX" then
        unitBo = cfg.fixedBuyout or lower or hist or 100
    elseif self.selectedModel == "CURRENT" then
        unitBo = math.floor((lower or hist or 100) * (AM.db.currentBuyoutMul or 1))
    elseif self.selectedModel == "LOWER" then
        unitBo = math.max(1, math.floor((lower or hist or 100) * (AM.db.lowerBuyoutMul or 0.99)))
    elseif self.selectedModel == "UNDERCUT" then
        unitBo = math.max(1, (self.undercutTarget or lower or hist or 100) - 1)
    elseif self.selectedModel == "MARKET" then
        unitBo = math.floor((hist or med or lower or 100) * (AM.db.marketBuyoutMul or 1))
    elseif self.selectedModel == "MULTIPLIER" then
        local v = AM.ItemKey:GetVendorPrice(self.currentItemLink)
        unitBo = math.max(100, math.floor((v > 0 and v or 100) * (AM.db.multiplierBuyoutMul or 3)))
    end

    local totalBo = unitBo * stackSize
    local totalBid = AM.db.bidCalc and math.max(1, math.floor(totalBo * (AM.db.bidMul or 0.9))) or totalBo
    p.buyoutBox:SetText(tostring(totalBo))
    p.bidBox:SetText(tostring(totalBid))

    -- 市场价上下限阈值提醒
    p.warnLbl:SetText("")
    if hist and hist > 0 then
        local ratio = unitBo / hist
        if ratio < (AM.db.lowerMarketThreshold or 0.3) then
            p.warnLbl:SetText("|cffff4444警告：定价低于历史均价 " .. math.floor(ratio * 100) .. "%|r")
        elseif ratio > (AM.db.upperMarketThreshold or 3.0) then
            p.warnLbl:SetText("|cffffaa00提示：定价高于历史均价 " .. math.floor(ratio * 100) .. "%|r")
        end
    end
end

function Seller:StartPosting()
    if not self.currentKey or not self.currentBag then
        AM:Print("请先选择要上架的物品。")
        return
    end
    local p = self.panel
    local stackSize = math.max(1, tonumber(p.stackSizeBox:GetText()) or 1)
    local stacks = math.max(1, tonumber(p.stackCountBox:GetText()) or 1)
    local bid = AM:ParseMoney(p.bidBox:GetText())
    local buyout = AM:ParseMoney(p.buyoutBox:GetText())
    if bid <= 0 then
        AM:Print("起拍价必须大于 0。")
        return
    end

    -- 记住单件物品配置
    local cfg = AM.ItemKey:GetSettings(self.currentKey)
    cfg.priceModel = self.selectedModel
    cfg.duration = self.selectedDuration
    cfg.stackSize = stackSize
    cfg.stackCount = stacks
    if self.selectedModel == "FIX" then
        cfg.fixedBuyout = math.floor(buyout / stackSize)
    end

    local posted = 0
    local function postOne()
        if posted >= stacks then
            AM:Print(string.format("上架完成：共 %d 组。", posted))
            Seller:RefreshBags()
            return
        end
        ClearCursor()
        PickupContainerItem(Seller.currentBag, Seller.currentSlot)
        ClickAuctionSellItemButton()
        -- 1.12.1 使用 StartAuction(minBid, buyoutPrice, runTime)
        StartAuction(bid, buyout, Seller.selectedDuration)
        posted = posted + 1
        AM:After(0.45, postOne)
    end
    postOne()
end
