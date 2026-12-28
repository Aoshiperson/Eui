local AM = AM
local AH = {}
AM.AuctionHouse = AH

local customTabs = {}
local tabPanels = {}

local function hideAllCustom()
    for _, p in pairs(tabPanels) do p:Hide() end
end

local function showCustom(id)
    PlaySound("igCharacterInfoTab")
    hideAllCustom()
    if AuctionFrameBrowse then AuctionFrameBrowse:Hide() end
    if AuctionFrameBid then AuctionFrameBid:Hide() end
    if AuctionFrameAuctions then AuctionFrameAuctions:Hide() end
    local p = tabPanels[id]
    if p then
        p:Show()
        if id == "sell" and AM.Seller then AM.Seller:RefreshBags() end
        if id == "auctions" and AM.OwnAuctions then AM.OwnAuctions:Refresh() end
    end
end

function AH:Init()
    AM:RegisterEvent("AUCTION_HOUSE_SHOW", function()
        AH:Attach()
        if AM.db.defaultTab and tabPanels[AM.db.defaultTab] then
            AM:After(0.05, function() showCustom(AM.db.defaultTab) end)
        end
    end)
    AM:RegisterEvent("AUCTION_HOUSE_CLOSED", function()
        hideAllCustom()
        AM.Scanner:Stop()
    end)
end

function AH:Attach()
    if self.attached or not AuctionFrame then return end
    self.attached = true

    tabPanels.search = AM.SearchTab:Build(AuctionFrame)
    tabPanels.sell = AM.Seller:Build(AuctionFrame)
    tabPanels.auctions = AM.OwnAuctions:Build(AuctionFrame)
    hideAllCustom()

    -- 右上角设置入口
    local cfgBtn = AM.UI:CreateButton(AuctionFrame, 60, 20, "AM设置", function() AM:ToggleConfig() end)
    cfgBtn:SetPoint("TOPRIGHT", AuctionFrame, "TOPRIGHT", -36, -14)

    -- 底部自定义标签按钮（不破坏原生 Tab 索引）
    local defs = {
        { id = "search", label = "AM 搜索" },
        { id = "sell", label = "AM 上架" },
        { id = "auctions", label = "AM 我的" },
    }
    local prev
    for _, d in ipairs(defs) do
        local b = AM.UI:CreateButton(AuctionFrame, 76, 22, d.label, function() showCustom(d.id) end)
        if not prev then
            b:SetPoint("BOTTOMLEFT", AuctionFrame, "BOTTOMLEFT", 310, 12)
        else
            b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        end
        prev = b
        customTabs[d.id] = b
    end

    -- 切回原生标签时隐藏 AM 面板
    if AuctionFrameTab1 then
        AuctionFrameTab1:HookScript("OnClick", hideAllCustom)
    end
    if AuctionFrameTab2 then
        AuctionFrameTab2:HookScript("OnClick", hideAllCustom)
    end
    if AuctionFrameTab3 then
        AuctionFrameTab3:HookScript("OnClick", hideAllCustom)
        if not AM.db.showBlizzardAuctionsTab then AuctionFrameTab3:Hide() end
    end
end

-- 原生精简设置窗口（/am 打开）
function AM:ToggleConfig()
    if self.configFrame then
        if self.configFrame:IsShown() then self.configFrame:Hide() else self.configFrame:Show() end
        return
    end
    local f = AM.UI:CreateBackdropFrame("Frame", "AMConfigFrame", UIParent)
    f:SetWidth(360)
    f:SetHeight(340)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    f:SetFrameStrata("DIALOG")

    AM.UI:CreateLabel(f, "AuctionMaster 设置 (Emberveil)", "GameFontNormal"):SetPoint("TOP", f, "TOP", 0, -12)

    local y = -42
    local function addCheck(label, getFn, setFn)
        local cb = AM.UI:CreateCheckButton(f, label, setFn)
        cb:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
        cb:SetChecked(getFn())
        y = y - 24
    end

    addCheck("使用金币图标", function() return AM.db.moneyIcons end, function(v) AM.db.moneyIcons = v end)
    addCheck("点击背包物品直接选中上架", function() return AM.db.pickupByClick end, function(v) AM.db.pickupByClick = v end)
    addCheck("启用 Tooltip 价格增强", function() return AM.db.tooltip.activated end, function(v) AM.db.tooltip.activated = v end)
    addCheck("Tooltip 显示分解估值", function() return AM.db.tooltip.showDisenchant end, function(v) AM.db.tooltip.showDisenchant = v end)
    addCheck("启用书签捡漏", function() return AM.db.sniper.bookmarkActive end, function(v) AM.db.sniper.bookmarkActive = v end)
    addCheck("启用卖店套利捡漏", function() return AM.db.sniper.sellPriceActive end, function(v) AM.db.sniper.sellPriceActive = v end)
    addCheck("启用分解套利捡漏", function() return AM.db.sniper.disenchantActive end, function(v) AM.db.sniper.disenchantActive = v end)
    addCheck("启用市场低价捡漏", function() return AM.db.sniper.marketPriceActive end, function(v) AM.db.sniper.marketPriceActive = v end)

    AM.UI:CreateButton(f, 110, 22, "重置分解库", function() AM.Disenchant:ResetDB() end):SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 42)
    AM.UI:CreateButton(f, 110, 22, "重置全部数据", function() AM:ResetDB() end):SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 42)
    AM.UI:CreateButton(f, 90, 22, "关闭", function() f:Hide() end):SetPoint("BOTTOM", f, "BOTTOM", 0, 12)

    self.configFrame = f
end
