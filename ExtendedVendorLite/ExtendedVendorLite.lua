----------------------------------------------------------------
-- Extended Vendor UI Lite (Emberveil Native Rewrite)
----------------------------------------------------------------
local ADDON_NAME = "ExtendedVendorLite"

local CONFIG = {
    frameWidth   = 690,

    -- 商品页：4 列 x 5 行 = 20 格
    merchantCols = 4,
    merchantRows = 5,
    itemStartX   = 24,
    itemStartY   = -72,
    itemStepX    = 162,
    itemStepY    = 56,

    -- 回购页：3 列 x 4 行 = 12 格
    buybackCols  = 3,
    buybackStartX = 64,
    buybackStartY = -72,
    buybackStepX  = 195,
    buybackStepY  = 68,
}

local ITEMS_PER_PAGE = CONFIG.merchantCols * CONFIG.merchantRows
local itemFrames = {}
local initialized = false

----------------------------------------------------------------
-- 按钮缓存与槽位框修正
----------------------------------------------------------------
local function EnsureItemFrames()
    for i = 1, ITEMS_PER_PAGE do
        local name = "MerchantItem" .. i
        local frame = _G[name]
        if not frame then
            frame = CreateFrame("Frame", name, MerchantFrame, "MerchantItemTemplate")
        end
        itemFrames[i] = frame

        local slotTex = _G[name .. "SlotTexture"]
        if slotTex then
            slotTex:ClearAllPoints()
            slotTex:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
        end

        local slot = _G[name .. "Slot"]
        if slot then
            slot:ClearAllPoints()
            slot:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        end
    end
end

----------------------------------------------------------------
-- 网格布局
----------------------------------------------------------------
local function ApplyGridLayout(count, cols, startX, startY, stepX, stepY)
    for i = 1, count do
        local button = itemFrames[i]
        if button then
            local idx = i - 1
            local row = math.floor(idx / cols)
            local col = math.fmod(idx, cols)

            button:ClearAllPoints()
            button:SetPoint(
                "TOPLEFT",
                MerchantFrame,
                "TOPLEFT",
                startX + col * stepX,
                startY - row * stepY
            )
        end
    end
end

local function UpdateMerchantPositions()
    ApplyGridLayout(
        ITEMS_PER_PAGE,
        CONFIG.merchantCols,
        CONFIG.itemStartX,
        CONFIG.itemStartY,
        CONFIG.itemStepX,
        CONFIG.itemStepY
    )
end

local function UpdateBuybackPositions()
    local buybackCount = BUYBACK_ITEMS_PER_PAGE or 12

    ApplyGridLayout(
        buybackCount,
        CONFIG.buybackCols,
        CONFIG.buybackStartX,
        CONFIG.buybackStartY,
        CONFIG.buybackStepX,
        CONFIG.buybackStepY
    )

    for i = buybackCount + 1, ITEMS_PER_PAGE do
        local button = itemFrames[i]
        if button then
            button:Hide()
        end
    end
end

----------------------------------------------------------------
-- 底部控件重排
----------------------------------------------------------------
local function LayoutControls()
    MerchantFrame:SetWidth(CONFIG.frameWidth)

    if MerchantBuyBackItem then
        MerchantBuyBackItem:ClearAllPoints()
        MerchantBuyBackItem:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMLEFT", 24, 92)
    end

    if MerchantPageText then
        MerchantPageText:ClearAllPoints()
        MerchantPageText:SetPoint("BOTTOM", MerchantFrame, "BOTTOM", 160, 108)
    end

    if MerchantPrevPageButton and MerchantPageText then
        MerchantPrevPageButton:ClearAllPoints()
        MerchantPrevPageButton:SetPoint("RIGHT", MerchantPageText, "LEFT", -28, 0)
    end

    if MerchantNextPageButton and MerchantPageText then
        MerchantNextPageButton:ClearAllPoints()
        MerchantNextPageButton:SetPoint("LEFT", MerchantPageText, "RIGHT", 28, 0)
    end

    if MerchantRepairAllButton then
        MerchantRepairAllButton:ClearAllPoints()
        MerchantRepairAllButton:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -165, 92)
    end

    if MerchantRepairItemButton and MerchantRepairAllButton then
        MerchantRepairItemButton:ClearAllPoints()
        MerchantRepairItemButton:SetPoint("RIGHT", MerchantRepairAllButton, "LEFT", -8, 0)
    end

    if MerchantMoneyFrame then
        MerchantMoneyFrame:ClearAllPoints()
        MerchantMoneyFrame:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -32, 62)
    end
end

----------------------------------------------------------------
-- 初始化与加载
----------------------------------------------------------------
local function Init()
    if initialized or not MerchantFrame then
        return false
    end

    initialized = true
    MERCHANT_ITEMS_PER_PAGE = ITEMS_PER_PAGE

    EnsureItemFrames()
    LayoutControls()

    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", UpdateMerchantPositions)
    hooksecurefunc("MerchantFrame_UpdateBuybackInfo", UpdateBuybackPositions)

    if MerchantFrame:IsShown() then
        if MerchantFrame.selectedTab == 2 then
            UpdateBuybackPositions()
        else
            UpdateMerchantPositions()
        end
    end

    return true
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, addonName)
    if (event == "ADDON_LOADED" and addonName == ADDON_NAME) or event == "PLAYER_LOGIN" then
        if Init() then
            self:UnregisterAllEvents()
        end
    end
end)
