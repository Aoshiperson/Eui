local AM = AM
local Stat = {}
AM.Statistic = Stat

-- 剔除标准差范围外的异常值并求均值
local function trimmedMean(values, lowMul, highMul)
    local n = #values
    if n == 0 then return 0 end
    if n <= 2 then
        local s = 0
        for i = 1, n do s = s + values[i] end
        return s / n
    end
    local sum = 0
    for i = 1, n do sum = sum + values[i] end
    local mean = sum / n
    local sq = 0
    for i = 1, n do
        local d = values[i] - mean
        sq = sq + d * d
    end
    local std = math.sqrt(sq / n)
    local lo = mean - std * (lowMul or 1.5)
    local hi = mean + std * (highMul or 1.5)
    local fSum, fCnt = 0, 0
    for i = 1, n do
        local v = values[i]
        if v >= lo and v <= hi then
            fSum = fSum + v
            fCnt = fCnt + 1
        end
    end
    return fCnt > 0 and (fSum / fCnt) or mean
end

local function median(values)
    local n = #values
    if n == 0 then return 0 end
    table.sort(values)
    local mid = math.floor((n + 1) / 2)
    if n % 2 == 1 then
        return values[mid]
    else
        return (values[mid] + values[mid + 1]) / 2
    end
end

-- 将一次扫描快照写入统计库
-- snapshot: { [itemKey] = { buyouts = {unit1, unit2, ...}, totalQty = N } }
function Stat:CommitSnapshot(snapshot)
    if not snapshot or not AM.statsDB then return end
    local now = time()
    local maxHist = (AM.db and AM.db.movingAverage) or 12
    local lowMul = (AM.db and AM.db.lowerStdDevMul) or 1.5
    local highMul = (AM.db and AM.db.largerStdDevMul) or 1.5

    for key, data in pairs(snapshot) do
        local b = data.buyouts
        if b and #b > 0 then
            table.sort(b)
            local lower = b[1]
            local med = math.floor(median(b) + 0.5)
            local avg = math.floor(trimmedMean(b, lowMul, highMul) + 0.5)

            local entry = AM.statsDB[key]
            if not entry then
                entry = { hist = {} }
                AM.statsDB[key] = entry
            end
            entry.lower = lower
            entry.median = med
            entry.num = data.totalQty or #b
            entry.time = now

            entry.hist = entry.hist or {}
            table.insert(entry.hist, avg)
            while #entry.hist > maxHist do
                table.remove(entry.hist, 1)
            end
            entry.historic = math.floor(trimmedMean(entry.hist, lowMul, highMul) + 0.5)
        end
    end
end

-- 返回: lower, median, historic, numAuctions, isOutdated
function Stat:GetPrices(linkOrKey)
    if not linkOrKey or not AM.statsDB then return nil end
    local key = string.find(tostring(linkOrKey), "item:") and AM.ItemKey:FromLink(linkOrKey) or tostring(linkOrKey)
    local entry = key and AM.statsDB[key]
    if not entry then return nil end
    local timeout = (AM.db and AM.db.outDatedTimeout) or (14 * 86400)
    local outdated = entry.time and ((time() - entry.time) > timeout) or false
    return entry.lower, entry.median, entry.historic, entry.num or 0, outdated
end

function Stat:GetMarketPrice(linkOrKey)
    local lower, med, hist, _, outdated = self:GetPrices(linkOrKey)
    if hist and hist > 0 and outdated then return hist end
    return hist or med or lower or 0
end

-- 对外兼容接口（修复原版 item -> itemLink 的 Bug）
local origGetAuctionBuyout = GetAuctionBuyout
function GetAuctionBuyout(itemLink)
    local lower, med, hist = Stat:GetPrices(itemLink)
    local price = lower or med or hist
    if price and price > 0 then
        return price
    end
    if type(origGetAuctionBuyout) == "function" then
        return origGetAuctionBuyout(itemLink)
    end
    return nil
end
