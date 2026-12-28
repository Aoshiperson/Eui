local AM = AM
local ST = {}
AM.SearchTab = ST

function ST:Build(parent)
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "AMSearchTabFrame", parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -72)
    f:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 38)
    self.frame = f

    -- 顶部搜索栏
    local nameLbl = AM.UI:CreateLabel(f, "名称")
    nameLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -6)
    f.nameBox = AM.UI:CreateEditBox(f, 160, 20)
    f.nameBox:SetPoint("LEFT", nameLbl, "RIGHT", 6, 0)

    local lvlLbl = AM.UI:CreateLabel(f, "等级")
    lvlLbl:SetPoint("LEFT", f.nameBox, "RIGHT", 12, 0)
    f.minLvl = AM.UI:CreateEditBox(f, 34, 20, true)
    f.minLvl:SetPoint("LEFT", lvlLbl, "RIGHT", 6, 0)
    f.maxLvl = AM.UI:CreateEditBox(f, 34, 20, true)
    f.maxLvl:SetPoint("LEFT", f.minLvl, "RIGHT", 8, 0)

    f.usableCb = AM.UI:CreateCheckButton(f, "可用")
    f.usableCb:SetPoint("LEFT", f.maxLvl, "RIGHT", 8, 0)

    -- 品质下拉
    local qualities = {
        { text = "全部", value = 0 }, { text = "优秀(绿)", value = 2 },
        { text = "精良(蓝)", value = 3 }, { text = "史诗(紫)", value = 4 },
    }
    f.qualityVal = 0
    f.qualityDD = AM.UI:CreateDropDown(f, "AMSearchQualityDD", 82, qualities, function() return f.qualityVal end, function(v) f.qualityVal = v end)
    f.qualityDD:SetPoint("LEFT", f.usableCb, "RIGHT", 30, -2)

    -- 操作按钮
    AM.UI:CreateButton(f, 64, 22, "搜索", function() ST:DoSearch() end):SetPoint("LEFT", f.qualityDD, "RIGHT", 0, 2)
    AM.UI:CreateButton(f, 70, 22, "扫捡漏", function()
        AM.Scanner:StartSnipeScan(function(rows) ST.tbl:SetData(rows) end)
    end):SetPoint("LEFT", f.qualityDD, "RIGHT", 68, 2)
    AM.UI:CreateButton(f, 70, 22, "新书签", function() AM.Sniper:OpenCreateDialog() end):SetPoint("LEFT", f.qualityDD, "RIGHT", 142, 2)

    -- 结果表格
    local cols = {
        { id = "name", title = "物品", width = 200, align = "LEFT", render = function(r)
            local _, _, _, hex = AM:GetQualityColor(r.quality)
            return hex .. r.name .. "|r"
        end },
        { id = "count", title = "数量", width = 44, align = "RIGHT" },
        { id = "level", title = "等级", width = 44, align = "RIGHT" },
        { id = "timeLeft", title = "时间", width = 42, align = "CENTER", render = function(r) return AM:FormatTimeLeft(r.timeLeft) end },
        { id = "owner", title = "卖家", width = 95, align = "LEFT" },
        { id = "nextBid", title = "当前竞价", width = 105, align = "RIGHT", render = function(r) return AM:FormatMoney(r.nextBid, nil, true) end },
        { id = "buyout", title = "一口价", width = 110, align = "RIGHT", render = function(r)
            return (r.buyout and r.buyout > 0) and AM:FormatMoney(r.buyout, nil, true) or "-"
        end },
        { id = "unitBuyout", title = "单价", width = 100, align = "RIGHT", render = function(r)
            return (r.unitBuyout and r.unitBuyout > 0) and AM:FormatMoney(r.unitBuyout, nil, true) or "-"
        end },
    }
    self.tbl = AM.UI:CreateTable(f, 770, 286, cols, 20)
    self.tbl:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -32)
    self.tbl.onEnter = function(rf, r)
        GameTooltip:SetOwner(rf, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(r.link)
        GameTooltip:Show()
    end

    -- 底部操作栏
    AM.UI:CreateButton(f, 80, 22, "保存搜索", function() ST:SaveCurrentSearch() end):SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 2)
    AM.UI:CreateButton(f, 80, 22, "竞拍", function()
        local r = ST.tbl:GetSelected()
        if r then AM.Scanner:OpenBuyDialog(r, false) end
    end):SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -96, 2)
    AM.UI:CreateButton(f, 90, 22, "一口价购买", function()
        local r = ST.tbl:GetSelected()
        if r and r.buyout > 0 then AM.Scanner:OpenBuyDialog(r, true) end
    end):SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)

    -- 收藏夹下拉
    self.savedDD = CreateFrame("Frame", "AMSavedSearchDD", f, "UIDropDownMenuTemplate")
    self.savedDD:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 82, -2)
    UIDropDownMenu_SetWidth(130, self.savedDD)
    UIDropDownMenu_SetText("收藏夹", self.savedDD)
    UIDropDownMenu_Initialize(self.savedDD, function()
        for idx, s in ipairs(AM.db.savedSearches) do
            local info = {}
            info.text = s.name
            info.func = function()
                f.nameBox:SetText(s.name or "")
                f.minLvl:SetText(s.minLevel or "")
                f.maxLvl:SetText(s.maxLevel or "")
                f.qualityVal = s.qualityIndex or 0
                f.qualityDD:Refresh()
                ST:DoSearch()
            end
            UIDropDownMenu_AddButton(info)
        end
    end)

    return f
end

function ST:DoSearch()
    local f = self.frame
    local q = {
        name = f.nameBox:GetText() or "",
        minLevel = f.minLvl:GetText() or "",
        maxLevel = f.maxLvl:GetText() or "",
        isUsable = f.usableCb:GetChecked() and 1 or 0,
        qualityIndex = f.qualityVal or 0,
    }
    AM.Scanner:StartQuery(q, function(rows) ST.tbl:SetData(rows) end, nil, "query")
end

function ST:SaveCurrentSearch()
    local name = self.frame.nameBox:GetText()
    if not name or name == "" then
        AM:Print("请先输入搜索名称。")
        return
    end
    table.insert(AM.db.savedSearches, {
        name = name,
        minLevel = self.frame.minLvl:GetText() or "",
        maxLevel = self.frame.maxLvl:GetText() or "",
        qualityIndex = self.frame.qualityVal or 0,
    })
    AM:Print("已保存搜索：" .. name)
end
