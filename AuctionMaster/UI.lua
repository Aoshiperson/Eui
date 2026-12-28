local AM = AM
local UI = {}
AM.UI = UI

local scrollSeq = 0

function UI:CreateSolidTex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(r or 0, g or 0, b or 0, a or 1)
    return t
end

function UI:CreateBackdropFrame(frameType, name, parent, bgR, bgG, bgB, bgA)
    local f = CreateFrame(frameType or "Frame", name, parent or UIParent)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(bgR or 0.08, bgG or 0.08, bgB or 0.1, bgA or 0.94)
    f:SetBackdropBorderColor(0.45, 0.45, 0.48, 1)
    return f
end

function UI:CreateButton(parent, width, height, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(width or 90)
    b:SetHeight(height or 22)
    b:SetText(text or "")
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function UI:CreateCheckButton(parent, label, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetWidth(22)
    cb:SetHeight(22)
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(label or "")
    cb.label = fs
    if onClick then
        cb:SetScript("OnClick", function() onClick(cb:GetChecked() == 1) end)
    end
    return cb
end

function UI:CreateEditBox(parent, width, height, isNumeric)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetWidth(width or 110)
    eb:SetHeight(height or 20)
    eb:SetAutoFocus(false)
    if isNumeric then eb:SetNumeric(true) end
    eb:SetScript("OnEscapePressed", function() eb:ClearFocus() end)
    return eb
end

function UI:CreateLabel(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
    fs:SetText(text or "")
    return fs
end

-- 原生 UIDropDownMenu 封装
function UI:CreateDropDown(parent, name, width, items, getVal, onSelect)
    local dd = CreateFrame("Frame", name, parent, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(width or 110, dd)
    UIDropDownMenu_Initialize(dd, function()
        for _, it in ipairs(items) do
            local info = {}
            info.text = it.text
            info.value = it.value
            info.checked = (getVal and getVal() == it.value) or nil
            info.func = function()
                UIDropDownMenu_SetSelectedValue(dd, it.value)
                UIDropDownMenu_SetText(it.text, dd)
                if onSelect then onSelect(it.value, it.text) end
            end
            UIDropDownMenu_AddButton(info)
        end
    end)
    function dd:Refresh()
        local cur = getVal and getVal()
        for _, it in ipairs(items) do
            if it.value == cur then
                UIDropDownMenu_SetSelectedValue(dd, cur)
                UIDropDownMenu_SetText(it.text, dd)
                return
            end
        end
    end
    dd:Refresh()
    return dd
end

-- 精简滚动表格：每行 1 个 Button + N 个 FontString（无多余单元格 Frame）
function UI:CreateTable(parent, width, height, columns, rowHeight)
    scrollSeq = scrollSeq + 1
    local tbl = CreateFrame("Frame", nil, parent)
    tbl:SetWidth(width)
    tbl:SetHeight(height)
    tbl.columns = columns
    tbl.rowHeight = rowHeight or 20
    tbl.data = {}
    tbl.selectedIndex = nil
    tbl.sortCol = columns[1] and columns[1].id
    tbl.sortAsc = true

    local header = CreateFrame("Frame", nil, tbl)
    header:SetPoint("TOPLEFT", tbl, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -16, 0)
    header:SetHeight(21)
    local hbg = self:CreateSolidTex(header, "BACKGROUND", 0.14, 0.14, 0.18, 0.95)
    hbg:SetAllPoints(header)

    local xOff = 0
    for _, col in ipairs(columns) do
        local btn = CreateFrame("Button", nil, header)
        btn:SetPoint("TOPLEFT", header, "TOPLEFT", xOff, 0)
        btn:SetWidth(col.width)
        btn:SetHeight(21)
        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetAllPoints(btn)
        fs:SetJustifyH(col.align or "LEFT")
        fs:SetText(col.title or "")
        local cRef = col
        btn:SetScript("OnClick", function()
            if tbl.sortCol == cRef.id then
                tbl.sortAsc = not tbl.sortAsc
            else
                tbl.sortCol = cRef.id
                tbl.sortAsc = true
            end
            tbl:SortData()
            tbl:Refresh()
        end)
        xOff = xOff + col.width
    end

    local sfName = "AMScroll_" .. scrollSeq
    local scroll = CreateFrame("ScrollFrame", sfName, tbl)
    scroll:SetPoint("TOPLEFT", tbl, "TOPLEFT", 0, -22)
    scroll:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", -16, 0)
    scroll:EnableMouseWheel(true)

    local slider = CreateFrame("Slider", sfName .. "_S", tbl)
    slider:SetOrientation("VERTICAL")
    slider:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", 0, -22)
    slider:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", 0, 0)
    slider:SetWidth(13)
    slider:SetMinMaxValues(0, 0)
    slider:SetValueStep(tbl.rowHeight)
    slider:SetValue(0)
    local sbg = self:CreateSolidTex(slider, "BACKGROUND", 0.08, 0.08, 0.1, 0.8)
    sbg:SetAllPoints(slider)
    local thumb = self:CreateSolidTex(slider, "OVERLAY", 0.45, 0.45, 0.55, 0.9)
    thumb:SetWidth(11)
    thumb:SetHeight(26)
    slider:SetThumbTexture(thumb)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetWidth(width - 16)
    child:SetHeight(tbl.rowHeight)
    scroll:SetScrollChild(child)

    local function applyScroll(offset)
        local maxScroll = math.max(0, child:GetHeight() - scroll:GetHeight())
        offset = AM:Clamp(offset, 0, maxScroll)
        scroll:SetVerticalScroll(offset)
        slider:SetValue(offset)
    end
    slider:SetScript("OnValueChanged", function() applyScroll(slider:GetValue()) end)
    scroll:SetScript("OnMouseWheel", function()
        applyScroll(slider:GetValue() - (arg1 or 0) * tbl.rowHeight * 2)
    end)

    tbl.scroll, tbl.slider, tbl.child, tbl.rows = scroll, slider, child, {}

    function tbl:SetData(data)
        self.data = data or {}
        self.selectedIndex = nil
        self:SortData()
        self:Refresh()
    end

    function tbl:SortData()
        local col
        for _, c in ipairs(self.columns) do
            if c.id == self.sortCol then col = c break end
        end
        if not col then return end
        local key = col.sortKey or col.id
        local asc = self.sortAsc
        table.sort(self.data, function(a, b)
            local va, vb = a[key], b[key]
            if va == vb then return false end
            if va == nil then return false end
            if vb == nil then return true end
            if asc then return va < vb else return va > vb end
        end)
    end

    function tbl:GetSelected()
        return self.selectedIndex and self.data[self.selectedIndex] or nil
    end

    function tbl:UpdateSelection()
        for i, rf in ipairs(self.rows) do
            if rf:IsShown() then
                if i == self.selectedIndex then
                    rf.bg:SetTexture(0.20, 0.38, 0.58, 0.72)
                else
                    rf.bg:SetTexture(0.12, 0.12, 0.15, (i % 2 == 0) and 0.45 or 0.18)
                end
            end
        end
    end

    function tbl:Refresh()
        local count = #self.data
        local rh = self.rowHeight
        local totalH = math.max(rh, count * rh)
        self.child:SetHeight(totalH)
        self.scroll:UpdateScrollChildRect()
        local maxScroll = math.max(0, totalH - self.scroll:GetHeight())
        self.slider:SetMinMaxValues(0, maxScroll)
        if self.slider:GetValue() > maxScroll then self.slider:SetValue(maxScroll) end

        for i = 1, count do
            local rf = self.rows[i]
            if not rf then
                rf = CreateFrame("Button", nil, self.child)
                rf:SetHeight(rh)
                rf:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -(i - 1) * rh)
                rf:SetPoint("TOPRIGHT", self.child, "TOPRIGHT", 0, -(i - 1) * rh)
                rf.bg = UI:CreateSolidTex(rf, "BACKGROUND", 0.12, 0.12, 0.15, (i % 2 == 0) and 0.45 or 0.18)
                rf.bg:SetAllPoints(rf)
                rf.cols = {}
                local cx = 0
                for ci, col in ipairs(self.columns) do
                    local fs = rf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    fs:SetPoint("LEFT", rf, "LEFT", cx + 2, 0)
                    fs:SetWidth(col.width - 4)
                    fs:SetHeight(rh)
                    fs:SetJustifyH(col.align or "LEFT")
                    rf.cols[ci] = fs
                    cx = cx + col.width
                end
                local idx = i
                rf:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                rf:SetScript("OnClick", function()
                    self.selectedIndex = idx
                    if self.onSelect then self.onSelect(self.data[idx], idx, arg1) end
                    self:UpdateSelection()
                end)
                rf:SetScript("OnEnter", function()
                    if self.onEnter and self.data[idx] then self.onEnter(rf, self.data[idx]) end
                end)
                rf:SetScript("OnLeave", function() GameTooltip:Hide() end)
                self.rows[i] = rf
            end
            rf:Show()
            local rowData = self.data[i]
            for ci, col in ipairs(self.columns) do
                local fs = rf.cols[ci]
                if col.render then
                    fs:SetText(col.render(rowData, i) or "")
                else
                    fs:SetText(tostring(rowData[col.id] or ""))
                end
            end
        end
        for i = count + 1, #self.rows do
            self.rows[i]:Hide()
        end
        self:UpdateSelection()
    end

    return tbl
end
