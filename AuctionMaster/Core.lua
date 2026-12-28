AM = AM or {}
local AM = AM

AM.VERSION = "1.0-emberveil"
AM.PREFIX = "|cff00ccffAuctionMaster|r: "

function AM:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(self.PREFIX .. tostring(msg))
    end
end

local function mergeDefaults(dst, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            mergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

AM.DEFAULT_DB = {
    profile = {
        defaultTab = "search",
        showBlizzardAuctionsTab = true,
        moneyIcons = true,
        scanSpeed = 0.25,
        pickupByClick = true,
        defaultDuration = 480,
        bidCalc = true,
        bidMul = 0.90,
        autoPriceModel = true,
        currentBuyoutMul = 1.00,
        lowerBuyoutMul = 0.99,
        marketBuyoutMul = 1.00,
        multiplierBuyoutMul = 3.00,
        lowerMarketThreshold = 0.30,
        upperMarketThreshold = 3.00,
        movingAverage = 12,
        lowerStdDevMul = 1.5,
        largerStdDevMul = 1.5,
        outDatedTimeout = 14 * 86400,
        tooltip = {
            activated = true,
            showLabel = true,
            showLower = true,
            showMedian = true,
            showHistoric = true,
            alwaysHistoric = false,
            historicOnlyColor = true,
            showDisenchant = true,
        },
        sniper = {
            minimumProfit = 5000,
            minQuality = 1,
            bookmarkActive = true,
            sellPriceActive = true,
            disenchantActive = true,
            marketPriceActive = true,
            bookmarks = {},
            ignored = {},
        },
        savedSearches = {},
    },
    realm = {},
    vendorPrices = {},
    disenchantDB = nil,
}

function AM:GetRealmKey()
    return (GetRealmName() or "Default") .. "-" .. (UnitFactionGroup("player") or "Neutral")
end

function AM:InitDB()
    AuctionMasterDB = AuctionMasterDB or {}
    mergeDefaults(AuctionMasterDB, self.DEFAULT_DB)
    self.db = AuctionMasterDB.profile
    local rk = self:GetRealmKey()
    AuctionMasterDB.realm[rk] = AuctionMasterDB.realm[rk] or { stats = {}, itemSettings = {} }
    self.realmDB = AuctionMasterDB.realm[rk]
    self.statsDB = self.realmDB.stats
    self.itemSettingsDB = self.realmDB.itemSettings
    self.vendorPrices = AuctionMasterDB.vendorPrices
end

function AM:ResetDB()
    AuctionMasterDB = {}
    self:InitDB()
    if AM.Disenchant and AM.Disenchant.LoadDB then AM.Disenchant:LoadDB() end
    self:Print("数据库已重置为默认值。")
end

-- 原生事件总线
local eventFrame = CreateFrame("Frame", "AMEventFrame")
local handlers = {}

eventFrame:SetScript("OnEvent", function()
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        list[i](event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    end
end)

function AM:RegisterEvent(evt, fn)
    if not handlers[evt] then
        handlers[evt] = {}
        eventFrame:RegisterEvent(evt)
    end
    table.insert(handlers[evt], fn)
end

-- 单次 OnUpdate 定时器（替代 C_Timer）
local timers = {}
local timerFrame = CreateFrame("Frame")
timerFrame:Hide()

timerFrame:SetScript("OnUpdate", function()
    local now = GetTime()
    local active = false
    for i = #timers, 1, -1 do
        local t = timers[i]
        if now >= t.expires then
            table.remove(timers, i)
            t.fn(t.arg)
        else
            active = true
        end
    end
    if not active and #timers == 0 then
        timerFrame:Hide()
    end
end)

function AM:After(delay, fn, arg)
    table.insert(timers, { expires = GetTime() + (delay or 0), fn = fn, arg = arg })
    timerFrame:Show()
end

-- 金额格式化（合并图标与纯文字分支，使用 Lua 5.1 的 %）
function AM:FormatMoney(copper, useIcons, compact)
    copper = math.floor((tonumber(copper) or 0) + 0.5)
    local neg = copper < 0
    if neg then copper = -copper end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local pre = neg and "-" or ""

    if useIcons == nil then useIcons = self.db and self.db.moneyIcons end
    local ig, is, ic, close
    if useIcons then
        ig, is, ic, close = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t", "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t", ""
        if compact and g >= 100 then return pre .. g .. ig end
        if g > 0 then return pre .. g .. ig .. " " .. s .. is .. (compact and "" or (" " .. c .. ic)) end
        if s > 0 then return pre .. s .. is .. (compact and "" or (" " .. c .. ic)) end
        return pre .. c .. ic
    else
        ig, is, ic, close = "|cffffd700", "|cffc7c7cf", "|cffeda55f", "|r"
        if compact and g >= 100 then return pre .. ig .. g .. "g" .. close end
        if g > 0 then return pre .. ig .. g .. "g" .. close .. " " .. is .. s .. "s" .. close .. (compact and "" or (" " .. ic .. c .. "c" .. close)) end
        if s > 0 then return pre .. is .. s .. "s" .. close .. (compact and "" or (" " .. ic .. c .. "c" .. close)) end
        return pre .. ic .. c .. "c" .. close
    end
end

function AM:ParseMoney(str)
    if not str or str == "" then return 0 end
    str = string.lower(tostring(str))
    local g = tonumber(string.match(str, "(%d+)%s*g")) or 0
    local s = tonumber(string.match(str, "(%d+)%s*s")) or 0
    local c = tonumber(string.match(str, "(%d+)%s*c")) or 0
    if g == 0 and s == 0 and c == 0 then
        return math.floor(tonumber(str) or 0)
    end
    return g * 10000 + s * 100 + c
end

function AM:Clamp(val, minVal, maxVal)
    if val < minVal then return minVal end
    if val > maxVal then return maxVal end
    return val
end

function AM:GetQualityColor(q)
    q = tonumber(q) or 1
    if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        return c.r, c.g, c.b, c.hex
    end
    return 1, 1, 1, "|cffffffff"
end

function AM:FormatTimeLeft(code)
    if code == 1 then return "短"
    elseif code == 2 then return "中"
    elseif code == 3 then return "长"
    elseif code == 4 then return "极长"
    end
    return "-"
end

-- 斜杠命令
SLASH_AUCTIONMASTER1 = "/am"
SLASH_AUCTIONMASTER2 = "/auctionmaster"
SlashCmdList["AUCTIONMASTER"] = function(msg)
    msg = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
    if msg == "reset" then
        AM:ResetDB()
    elseif msg == "scan" then
        if AM.Scanner and AuctionFrame and AuctionFrame:IsShown() then
            AM.Scanner:StartSnipeScan()
        else
            AM:Print("请先打开拍卖行再执行扫描。")
        end
    else
        if AM.ToggleConfig then AM:ToggleConfig() end
    end
end

AM:RegisterEvent("ADDON_LOADED", function(_, name)
    if name ~= "AuctionMaster" then return end
    AM:InitDB()
    if AM.Disenchant then AM.Disenchant:LoadDB() end
    if AM.TooltipHook then AM.TooltipHook:Install() end
    if AM.AuctionHouse then AM.AuctionHouse:Init() end
    AM:Print("v" .. AM.VERSION .. " 已加载。输入 /am 打开设置。")
end)
