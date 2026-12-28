local AM = AM
local DE = {}
AM.Disenchant = DE

-- 1.12.1 经典材料 ID
local MAT = {
    [10940] = "奇异之尘", [11083] = "灵魂之尘", [11137] = "幻象之尘", [11176] = "梦境之尘", [16204] = "幻影之尘",
    [10938] = "次级魔法精华", [10939] = "强效魔法精华",
    [10998] = "次级星界精华", [11082] = "强效星界精华",
    [11134] = "次级秘法精华", [11135] = "强效秘法精华",
    [11174] = "次级虚空精华", [11175] = "强效虚空精华",
    [16202] = "次级不灭精华", [16203] = "强效不灭精华",
    [10978] = "小块微光碎片", [11084] = "大块微光碎片",
    [11138] = "小块闪光碎片", [11139] = "大块闪光碎片",
    [11177] = "小块强光碎片", [11178] = "大块强光碎片",
    [14343] = "小块魔光碎片", [14344] = "大块魔光碎片",
    [20725] = "连结水晶",
}
DE.MAT_NAMES = MAT

-- 格式: { minLvl, maxLvl, quality(2绿/3蓝/4紫), isWeapon(0护甲/1武器), { {itemId, prob, avgQty}, ... } }
DE.DEFAULT_RULES = {
    -- 绿色护甲
    { 1, 15, 2, 0, { {10940, 0.80, 1.5}, {10938, 0.20, 1.5} } },
    { 16, 20, 2, 0, { {10940, 0.75, 2.5}, {10939, 0.20, 1.5}, {10978, 0.05, 1.0} } },
    { 21, 25, 2, 0, { {10940, 0.75, 4.5}, {10998, 0.20, 1.5}, {10978, 0.05, 1.0} } },
    { 26, 30, 2, 0, { {11083, 0.75, 1.5}, {11082, 0.20, 1.5}, {11084, 0.05, 1.0} } },
    { 31, 35, 2, 0, { {11083, 0.75, 3.5}, {11134, 0.20, 1.5}, {11084, 0.05, 1.0} } },
    { 36, 40, 2, 0, { {11137, 0.75, 1.5}, {11135, 0.20, 1.5}, {11138, 0.05, 1.0} } },
    { 41, 45, 2, 0, { {11137, 0.75, 3.5}, {11174, 0.20, 1.5}, {11139, 0.05, 1.0} } },
    { 46, 50, 2, 0, { {11176, 0.75, 1.5}, {11175, 0.20, 1.5}, {11177, 0.05, 1.0} } },
    { 51, 55, 2, 0, { {11176, 0.75, 3.5}, {16202, 0.20, 1.5}, {11178, 0.05, 1.0} } },
    { 56, 65, 2, 0, { {16204, 0.75, 2.5}, {16203, 0.20, 1.5}, {14343, 0.05, 1.0} } },
    -- 绿色武器（精华概率更高）
    { 1, 15, 2, 1, { {10938, 0.80, 1.5}, {10940, 0.20, 1.5} } },
    { 16, 20, 2, 1, { {10939, 0.75, 1.5}, {10940, 0.20, 2.5}, {10978, 0.05, 1.0} } },
    { 21, 25, 2, 1, { {10998, 0.75, 1.5}, {10940, 0.20, 4.5}, {10978, 0.05, 1.0} } },
    { 26, 30, 2, 1, { {11082, 0.75, 1.5}, {11083, 0.20, 1.5}, {11084, 0.05, 1.0} } },
    { 31, 35, 2, 1, { {11134, 0.75, 1.5}, {11083, 0.20, 3.5}, {11084, 0.05, 1.0} } },
    { 36, 40, 2, 1, { {11135, 0.75, 1.5}, {11137, 0.20, 1.5}, {11138, 0.05, 1.0} } },
    { 41, 45, 2, 1, { {11174, 0.75, 1.5}, {11137, 0.20, 3.5}, {11139, 0.05, 1.0} } },
    { 46, 50, 2, 1, { {11175, 0.75, 1.5}, {11176, 0.20, 1.5}, {11177, 0.05, 1.0} } },
    { 51, 55, 2, 1, { {16202, 0.75, 1.5}, {11176, 0.20, 3.5}, {11178, 0.05, 1.0} } },
    { 56, 65, 2, 1, { {16203, 0.75, 1.5}, {16204, 0.20, 2.5}, {14343, 0.05, 1.0} } },
    -- 蓝色装备（100% 碎片）
    { 1, 25, 3, -1, { {10978, 1.0, 1.0} } },
    { 26, 30, 3, -1, { {11084, 1.0, 1.0} } },
    { 31, 35, 3, -1, { {11138, 1.0, 1.0} } },
    { 36, 40, 3, -1, { {11139, 1.0, 1.0} } },
    { 41, 45, 3, -1, { {11177, 1.0, 1.0} } },
    { 46, 50, 3, -1, { {11178, 1.0, 1.0} } },
    { 51, 55, 3, -1, { {14343, 1.0, 1.0} } },
    { 56, 65, 3, -1, { {14344, 0.995, 1.0}, {20725, 0.005, 1.0} } },
    -- 紫色装备
    { 40, 50, 4, -1, { {11178, 1.0, 2.5} } },
    { 51, 55, 4, -1, { {14344, 1.0, 2.5} } },
    { 56, 70, 4, -1, { {20725, 1.0, 1.0} } },
}

function DE:LoadDB()
    self.rules = (AuctionMasterDB and AuctionMasterDB.disenchantDB) or self.DEFAULT_RULES
end

function DE:ResetDB()
    if AuctionMasterDB then AuctionMasterDB.disenchantDB = nil end
    self.rules = self.DEFAULT_RULES
    AM:Print("分解数据库已恢复默认。")
end

function DE:GetDrops(link)
    local info = AM.ItemKey:GetInfo(link)
    if not info then return nil end
    local q = info.quality
    if q < 2 or q > 4 then return nil end
    if info.equipLoc == "" or info.equipLoc == "INVTYPE_BAG" or info.equipLoc == "INVTYPE_TABARD" then
        return nil
    end
    local isWep = (info.equipLoc == "INVTYPE_WEAPON" or info.equipLoc == "INVTYPE_2HWEAPON" or
        info.equipLoc == "INVTYPE_WEAPONMAINHAND" or info.equipLoc == "INVTYPE_WEAPONOFFHAND" or
        info.equipLoc == "INVTYPE_RANGED" or info.equipLoc == "INVTYPE_RANGEDRIGHT") and 1 or 0
    -- 1.12.1 GetItemInfo 无物品等级，用使用等级 + 品质偏移近似
    local lvl = info.minLevel or 1
    if lvl <= 0 then lvl = 1 end
    local rules = self.rules or self.DEFAULT_RULES
    for _, r in ipairs(rules) do
        if lvl >= r[1] and lvl <= r[2] and q == r[3] and (r[4] == -1 or r[4] == isWep) then
            return r[5]
        end
    end
    return nil
end

function DE:GetValue(link)
    local drops = self:GetDrops(link)
    if not drops then return 0 end
    local total = 0
    for _, d in ipairs(drops) do
        local price = AM.Statistic:GetMarketPrice(d[1])
        if price and price > 0 then
            total = total + price * d[2] * d[3]
        end
    end
    return math.floor(total + 0.5)
end
