local AM = AM
local ItemKey = {}
AM.ItemKey = ItemKey

function ItemKey:FromLink(link)
    if not link or type(link) ~= "string" then return nil end
    local id, ench, suff = string.match(link, "item:(%d+):(%d+):(%d+)")
    if not id then
        id = string.match(link, "item:(%d+)")
        if not id then return nil end
        return id .. ":0:0"
    end
    return id .. ":" .. ench .. ":" .. suff
end

function ItemKey:GetItemId(linkOrKey)
    if not linkOrKey then return nil end
    local id = string.match(tostring(linkOrKey), "item:(%d+)") or string.match(tostring(linkOrKey), "^(%d+)")
    return tonumber(id)
end

-- 1.12.1 GetItemInfo 返回 9 值
function ItemKey:GetInfo(linkOrKey)
    if not linkOrKey then return nil end
    local query = linkOrKey
    if not string.find(tostring(linkOrKey), "item:") then
        query = "item:" .. tostring(linkOrKey) .. ":0:0:0"
    end
    local name, link, quality, minLevel, itemType, itemSubType, stackCount, equipLoc, texture = GetItemInfo(query)
    if not name then return nil end
    return {
        name = name,
        link = link,
        quality = quality or 1,
        minLevel = minLevel or 0,
        itemType = itemType or "",
        itemSubType = itemSubType or "",
        stackCount = stackCount or 1,
        equipLoc = equipLoc or "",
        texture = texture,
    }
end

-- 按需查询 NPC 卖价并缓存（无无效 MERCHANT_SHOW 扫描）
function ItemKey:GetVendorPrice(linkOrKey)
    local id = self:GetItemId(linkOrKey)
    if not id then return 0 end
    if AM.vendorPrices and AM.vendorPrices[id] then
        return AM.vendorPrices[id]
    end
    if type(GetSellValue) == "function" then
        local v = GetSellValue(id)
        if v and v > 0 then
            AM.vendorPrices[id] = math.floor(v)
            return AM.vendorPrices[id]
        end
    end
    return 0
end

function ItemKey:SetVendorPrice(linkOrKey, unitCopper)
    local id = self:GetItemId(linkOrKey)
    if id and unitCopper and unitCopper > 0 and AM.vendorPrices then
        AM.vendorPrices[id] = math.floor(unitCopper)
    end
end

function ItemKey:GetSettings(key)
    if not key or not AM.itemSettingsDB then return {} end
    if not AM.itemSettingsDB[key] then
        AM.itemSettingsDB[key] = {}
    end
    return AM.itemSettingsDB[key]
end
