AutoEquip = AutoEquip or {}
local SELFAQ = AutoEquip

SELFAQ.optionsCategories = {}
SELFAQ.optionsTabs = {}

local function EnsureOptionsFrame()
    if SELFAQ.optionsFrame then
        return SELFAQ.optionsFrame
    end
    local opt = CreateFrame("Frame", "AutoEquipOptionsFrame", UIParent)
    opt:SetWidth(700)
    opt:SetHeight(560)
    opt:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    opt:SetFrameStrata("DIALOG")
    opt:EnableMouse(true)
    opt:SetMovable(true)
    opt:RegisterForDrag("LeftButton")
    opt:SetScript("OnDragStart", function() (this or opt):StartMoving() end)
    opt:SetScript("OnDragStop", function() (this or opt):StopMovingOrSizing() end)
    opt:Hide()

    opt:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })

    local title = opt:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", opt, "TOPLEFT", 20, -16)
    title:SetText("AutoEquip " .. SELFAQ.version)

    local closeBtn = CreateFrame("Button", nil, opt, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", opt, "TOPRIGHT", -6, -6)
    closeBtn:SetScript("OnClick", function() opt:Hide() end)

    local content = CreateFrame("Frame", nil, opt)
    content:SetPoint("TOPLEFT", opt, "TOPLEFT", 18, -72)
    content:SetPoint("BOTTOMRIGHT", opt, "BOTTOMRIGHT", -28, 18)
    opt.content = content

    table.insert(UISpecialFrames, "AutoEquipOptionsFrame")
    SELFAQ.optionsFrame = opt
    return opt
end

local function SelectOptionsCategory(panel)
    local opt = EnsureOptionsFrame()
    for i, cat in ipairs(SELFAQ.optionsCategories) do
        if cat == panel then
            cat:Show()
            cat:UpdateScrollChildRect()
            SELFAQ.optionsTabs[i]:LockHighlight()
        else
            cat:Hide()
            SELFAQ.optionsTabs[i]:UnlockHighlight()
        end
    end
end

function SELFAQ.CreateScrollPanel(name, parent)
    local sf = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", name and (name .. "Child") or nil, sf)
    content:SetPoint("TOPLEFT", sf, "TOPLEFT", 0, 0)
    sf:SetScrollChild(content)

    sf.scrollChild = content
    sf.scrollBar = name and _G[name .. "ScrollBar"] or nil

    sf:SetScript("OnShow", function()
        local s = this or sf
        s:UpdateScrollChildRect()
    end)

    return sf, content
end

SELFAQ.AddOptionsCategory = function(panel)
    local opt = EnsureOptionsFrame()
    table.insert(SELFAQ.optionsCategories, panel)
    local idx = #SELFAQ.optionsCategories

    panel:SetParent(opt.content)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", opt.content, "TOPLEFT", 0, 0)
    panel:SetPoint("BOTTOMRIGHT", opt.content, "BOTTOMRIGHT", -18, 0)
    panel:Hide()

    local tab = CreateFrame("Button", "AutoEquipOptionsTab"..idx, opt, "GameMenuButtonTemplate")
    tab:SetWidth(105)
    tab:SetHeight(24)
    if idx == 1 then
        tab:SetPoint("TOPLEFT", opt, "TOPLEFT", 20, -42)
    else
        tab:SetPoint("LEFT", SELFAQ.optionsTabs[idx - 1], "RIGHT", 4, 0)
    end
    tab:SetText(panel.name or ("Tab "..idx))
    tab:SetScript("OnClick", function()
        SelectOptionsCategory(panel)
    end)
    SELFAQ.optionsTabs[idx] = tab

    if idx == 1 then
        SelectOptionsCategory(panel)
    end
end

SELFAQ.OpenOptionsCategory = function(panel)
    local opt = EnsureOptionsFrame()
    opt:Show()
    local target = panel or SELFAQ.optionsCategories[1]
    if target then
        SelectOptionsCategory(target)
    end
end


local debug = SELFAQ.debug
local clone = SELFAQ.clone
local diff = SELFAQ.diff
local L = SELFAQ.L
local GetItemLink = SELFAQ.GetItemLink
local player = SELFAQ.player

-- 设置菜单初始化
function SELFAQ.settingInit()

    if SELFAQ.f ~= nil then
        return
    end

    local p, f = SELFAQ.CreateScrollPanel("AutoEquipGeneralScrollFrame", UIParent)
    local queueOption, queueFrame = SELFAQ.CreateScrollPanel("AutoEquipQueueScrollFrame", UIParent)
    local helpOption, helpFrame = SELFAQ.CreateScrollPanel("AutoEquipHelpScrollFrame", UIParent)
    
    SELFAQ.general = p
    SELFAQ.f = f

    SELFAQ.queueOption = queueOption
    SELFAQ.queueFrame = queueFrame

    SELFAQ.helpOption = helpOption
    SELFAQ.helpFrame = helpFrame

    p.name = L["General"]
    p.parent = "AutoEquip"

    queueOption.name = L["Usable Queue"]
    queueOption.parent = "AutoEquip"

    helpOption.name = L["Help"]
    helpOption.parent = "AutoEquip"

    SELFAQ.lastHeight = -475
    SELFAQ.lastHeightQueue = -30
    SELFAQ.lastHeightHelp = 30

    -- 缓存主动饰品下拉框
    f.dropdown = {}
    -- 缓存常驻饰品下拉框
    f.resident = {}
    -- 缓存单选框
    f.checkbox = {}
    f.pveCheckbox = {}
    f.pvpCheckbox = {}
    f.raidCheckbox = {}
    f.queue13 = {}
    f.queue14 = {}

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        t:SetText(L["AutoEquip "]..SELFAQ.version)
        t:SetPoint("TOPLEFT", f, 25, -20)
    end

    -- 构建主动饰品组
    local function makeDropDownInit(dropdown)
      return function(level)
        local self = dropdown
        level = level or 1;
        if (level == 1) then
            local slot_id = self.slot
         for k, v in ipairs(AQSV.usableItems[slot_id]) do
           local info = {};
           -- info.hasArrow = true; -- creates submenu
           info.text = GetItemLink(v);
           info.value = v

            local index = self.index
            local key = k

           info.func = function( frame )
                -- 选择的不是当前顺序的饰品
                if index ~= key then
                    -- 交换数据table中两个饰品的顺序
                    local value = AQSV.usableItems[slot_id][key]
                    AQSV.usableItems[slot_id][key] = AQSV.usableItems[slot_id][index]
                    AQSV.usableItems[slot_id][index] = value

                    -- 根据新的数据table更新选中状态
                    for k,v in ipairs(AQSV.usableItems[slot_id]) do
                        UIDropDownMenu_SetSelectedValue(f.dropdown[slot_id][k], v, 0)
                        UIDropDownMenu_SetText(GetItemLink(v), f.dropdown[slot_id][k]) 
                        f.pveCheckbox[slot_id][k]:SetChecked(AQSV.pveTrinkets[v])
                        f.pvpCheckbox[slot_id][k]:SetChecked(AQSV.pvpTrinkets[v])
                        f.raidCheckbox[slot_id][k]:SetChecked(AQSV.raidTrinkets[v])

                        if slot_id == 13 then
                            f.queue13[k]:SetChecked(AQSV.queue13[v])
                            f.queue14[k]:SetChecked(AQSV.queue14[v])
                        end
                    end


                end
            end
           UIDropDownMenu_AddButton(info, level);
         end 
        end
      end
    end

    -- 构建常驻饰品组
    local function makeResidentInit(dropdown)
      return function(level)
        local self = dropdown
        level = level or 1;
        if (level == 1) then
            local slot_id = self.slot
         for k, v in ipairs(SELFAQ.items[slot_id]) do
           local info = {};
           -- info.hasArrow = true; -- creates submenu
           info.text = GetItemLink(v);
           info.value = v

            local index = self.index
            local key = k
            
           info.func = function( frame )
                -- 选中现有饰品则无效
                
                if v ~= AQSV.slotStatus[slot_id].backup then
                    UIDropDownMenu_SetSelectedValue(f.resident[slot_id], v, 0)
                    UIDropDownMenu_SetText(GetItemLink(v), f.resident[slot_id]) 
                end

                if slot_id == 13 or slot_id == 14 then
                    local one = AQSV.slotStatus[slot_id].backup
                    -- 如果跟另一个饰品一样，则更换
                    if v == AQSV.slotStatus[27 - slot_id].backup and v ~= 0 then
                        UIDropDownMenu_SetSelectedValue(f.resident[27-slot_id], one, 0)
                        UIDropDownMenu_SetText(GetItemLink(one), f.resident[27-slot_id]) 
                        AQSV.slotStatus[27 - slot_id].backup = one
                    end
                end

                AQSV.slotStatus[slot_id].backup = v


                -- if v ~= AQSV.slot13 and v ~= AQSV.slot14 then
                --     UIDropDownMenu_SetSelectedValue(f.resident[index], v, 0)
                --     UIDropDownMenu_SetText(GetItemLink(v), f.resident[index]) 
                --     -- 更新数据
                --     AQSV["slot"..(12+index)] = v
                -- end
            end
           UIDropDownMenu_AddButton(info, level);
         end
        end
      end
    end

    

    -- 构建两个饰品组
    local function buildDropdownGroup(slot_id)

        if not AQSV.usableItems[slot_id] then
            return
        end

        local line = CreateFrame("Button", nil, queueFrame)

        line:SetWidth(570)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue)

        line:SetBackdrop({bgFile = "Interface/Tooltips/UI-Tooltip-Background"});
        line:SetBackdropColor(0.8,0.8,0.8,0.8);

        SELFAQ.lastHeightQueue = SELFAQ.lastHeightQueue - 25

        do
            local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            t:SetFont(STANDARD_TEXT_FONT, 20)
            if slot_id == 13 then
                t:SetText(SELFAQ.color("FF4500", L["Trinkets"]))
            else
                t:SetText(SELFAQ.color("FF4500", SELFAQ.slotToName[slot_id]))
            end
            t:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue)
        end

        do
            local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            t:SetText(L["Queue:"])
            t:SetPoint("TOPLEFT", queueFrame, 284, SELFAQ.lastHeightQueue)
        end

        if slot_id == 13 then
            do
                local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                t:SetText(L["Trinket Slot:"])
                t:SetPoint("TOPLEFT", queueFrame, 509, SELFAQ.lastHeightQueue)
            end
        end

        local height = 0
        f.dropdown[slot_id] = {}
        f.pveCheckbox[slot_id] = {}
        f.pvpCheckbox[slot_id] = {}
        f.raidCheckbox[slot_id] = {}
        -- 主动饰品
        for k,v in ipairs(AQSV.usableItems[slot_id]) do
            local dropdown = CreateFrame("Frame", SELFAQ.NextFrameName("AutoEquipQueueDD"), queueFrame, "UIDropDownMenuTemplate");
            dropdown:SetPoint("TOPLEFT", 100, SELFAQ.lastHeightQueue + 5 - k*35)
            -- 保存当前选项序号
            dropdown.index = k
            dropdown.slot = slot_id
            -- 缓存到父框架中，供后续调用
            f.dropdown[slot_id][k] = dropdown

            local l = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            l:SetText(L["Usable "]..k)
            l:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue - k*35)

            -- 保存最后一个下拉框的位置
            height = SELFAQ.lastHeightQueue - k*35

            UIDropDownMenu_SetButtonWidth(130, dropdown)
            UIDropDownMenu_Initialize(dropdown, makeDropDownInit(dropdown))
            UIDropDownMenu_SetSelectedValue(dropdown, v, 0)
            
            UIDropDownMenu_SetText(GetItemLink(v), dropdown) 
            
            
            UIDropDownMenu_SetWidth(130, dropdown)
            UIDropDownMenu_JustifyText("LEFT", dropdown)

            -- 后面追加checkbox
            do
                local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                b:SetPoint("TOPLEFT", 280, SELFAQ.lastHeightQueue + 7 - k*35)
                b:SetChecked(AQSV.pveTrinkets[v])
                f.pveCheckbox[slot_id][k] = b

                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                b.text:SetText(L["Default"])
                b.text:SetFont(STANDARD_TEXT_FONT, 12)
                b:SetScript("OnClick", function()
                    local vaule = UIDropDownMenu_GetSelectedValue(dropdown)
                    AQSV.pveTrinkets[vaule] = not AQSV.pveTrinkets[vaule]
                    b:SetChecked(AQSV.pveTrinkets[vaule])
                end)
            end

            do
                local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                b:SetPoint("TOPLEFT", 365, SELFAQ.lastHeightQueue + 7 - k*35)
                b:SetChecked(AQSV.raidTrinkets[v])
                f.raidCheckbox[slot_id][k] = b

                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                b.text:SetText("Raid")
                b.text:SetFont(STANDARD_TEXT_FONT, 12)

                b.dtext = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                b.dtext:SetPoint("LEFT", b, "RIGHT", 0, 0)
                b.dtext:SetText("Raid")
                b.dtext:SetFont(STANDARD_TEXT_FONT, 12)
                b.dtext:SetTextColor(0.5,0.5,0.5,0.7)

                if AQSV.enableRaidQueue then
                    b:Enable()
                    b.dtext:Hide()
                    b.text:Show()
                else
                    b:Disable()
                    b.dtext:Show()
                    b.text:Hide()
                end

                b:SetScript("OnClick", function()
                    local vaule = UIDropDownMenu_GetSelectedValue(dropdown)
                    AQSV.raidTrinkets[vaule] = not AQSV.raidTrinkets[vaule]
                    b:SetChecked(AQSV.raidTrinkets[vaule])
                end)
            end

            do
                local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                b:SetPoint("TOPLEFT", 435, SELFAQ.lastHeightQueue + 7 - k*35)
                b:SetChecked(AQSV.pvpTrinkets[v])
                f.pvpCheckbox[slot_id][k] = b

                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                b.text:SetText("PVP")
                b.text:SetFont(STANDARD_TEXT_FONT, 12)
                b:SetScript("OnClick", function()
                    local vaule = UIDropDownMenu_GetSelectedValue(dropdown)
                    AQSV.pvpTrinkets[vaule] = not AQSV.pvpTrinkets[vaule]
                    b:SetChecked(AQSV.pvpTrinkets[vaule])
                end)
            end

            if slot_id == 13 then
                do
                    local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                    b:SetPoint("TOPLEFT", 505, SELFAQ.lastHeightQueue + 7 - k*35)
                    b:SetChecked(AQSV.queue13[v])
                    f.queue13[k] = b

                    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                    b.text:SetText("1")
                    b.text:SetFont(STANDARD_TEXT_FONT, 12)
                    b:SetScript("OnClick", function()
                        local vaule = UIDropDownMenu_GetSelectedValue(dropdown)
                        AQSV.queue13[vaule] = not AQSV.queue13[vaule]
                        b:SetChecked(AQSV.queue13[vaule])
                    end)
                end

                do
                    local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                    b:SetPoint("TOPLEFT", 555, SELFAQ.lastHeightQueue + 7 - k*35)
                    b:SetChecked(AQSV.queue14[v])
                    f.queue14[k] = b

                    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                    b.text:SetText("2")
                    b.text:SetFont(STANDARD_TEXT_FONT, 12)
                    b:SetScript("OnClick", function()
                        local vaule = UIDropDownMenu_GetSelectedValue(dropdown)
                        AQSV.queue14[vaule] = not AQSV.queue14[vaule]
                        b:SetChecked(AQSV.queue14[vaule])
                    end)
                end
            end
        end

        

        -- 没有主动饰品的情况
        if #AQSV.usableItems[slot_id] == 0 then
            local l = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            l:SetText(L["<There is no suitable trinkets>"])
            l:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue - 35)

            height = SELFAQ.lastHeightQueue - 35
        end

        SELFAQ.lastHeightQueue = height

        do
            local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            t:SetText(L["Backup (Be equiped when usable items are all on CD):"] )
            t:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue - 45)
        end

        

        local max = 1
        if slot_id == 13 then
            max = 2
        end

        for k=1, max do
            f.resident[slot_id -1 +k] = {}

            local dropdown = CreateFrame("Frame", SELFAQ.NextFrameName("AutoEquipQueueDD"), queueFrame, "UIDropDownMenuTemplate");
            dropdown:SetPoint("TOPLEFT", 100, SELFAQ.lastHeightQueue-(40 + k*35))
            dropdown.index = k
            dropdown.slot = slot_id -1 +k

            f.resident[dropdown.slot] = dropdown

            local l = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")

            if dropdown.slot == 13 then
                l:SetText(L["Priority "]..1)
            elseif dropdown.slot  == 14 then
                l:SetText(L["Priority "]..2)
            else
                l:SetText(L["Priority "])
            end

            
            l:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue-(45 + k*35))

            UIDropDownMenu_SetButtonWidth(130, dropdown)
            UIDropDownMenu_Initialize(dropdown, makeResidentInit(dropdown))

            local seleted = AQSV.slotStatus[dropdown.slot].backup

            UIDropDownMenu_SetSelectedValue(dropdown, seleted, 0)
            UIDropDownMenu_SetText(GetItemLink(seleted), dropdown)      
            
            UIDropDownMenu_SetWidth(130, dropdown)
            UIDropDownMenu_JustifyText("LEFT", dropdown)

            -- 固定模式选项
            if dropdown.slot == 13 then
                do
                    local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                    b:SetPoint("TOPLEFT", 280, SELFAQ.lastHeightQueue -(38 + k*35))
                    b:SetChecked(AQSV.enableFixedPosition)

                    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                    b.text:SetText(L["Fixed position: Priority 1 = Slot 1, Priority 2 = Slot 2"])
                    b.text:SetFont(STANDARD_TEXT_FONT, 12)
                    b:SetScript("OnClick", function()
                        AQSV.enableFixedPosition = not AQSV.enableFixedPosition
                    end)
                end
            end

            height = SELFAQ.lastHeightQueue-(45 + k*35)
        end

        -- naxx
        if slot_id == 13 then

            height = height - 43

            do
                local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                t:SetText(L["NAXX / Argent Dawn Trinket:"] )
                t:SetPoint("TOPLEFT", queueFrame, 25, height)
            end

            if SELFAQ.undeadTrinket == 0 then

                do
                    local l = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
                    l:SetText(L["<There is no suitable trinkets>"])
                    l:SetPoint("TOPLEFT", queueFrame, 25, height - 35)
                end

                height = height - 35

            else

                do

                    local function Undead_Init(level)
                        level = level or 1;
                        if (level == 1) then
                            for i=1,2 do
                                
                                local number = i

                                local info = {};
                               info.text = L["Priority "]..number
                               info.value = number

                               info.func = function( frame )
                                    current = number
                                    UIDropDownMenu_SetSelectedValue(queueFrame.undeadDropdown, number, 0)
                                    UIDropDownMenu_SetText(L["Priority "]..number, queueFrame.undeadDropdown) 

                                    -- 更新页面中的数据
                                    AQSV.undeadPosition = number
                               end

                               UIDropDownMenu_AddButton(info, level)

                            end
                        end
                    end

                    local dropdown = CreateFrame("Frame", SELFAQ.NextFrameName("AutoEquipUndeadDD"), queueFrame, "UIDropDownMenuTemplate")

                    dropdown:SetPoint("TOPLEFT", 6, height-  30)

                    queueFrame.undeadDropdown = dropdown

                    UIDropDownMenu_SetButtonWidth(70, dropdown)
                    UIDropDownMenu_Initialize(dropdown, Undead_Init)

                    -- 默认显示第一套
                    UIDropDownMenu_SetSelectedValue(dropdown, AQSV.undeadPosition, 0)
                    UIDropDownMenu_SetText(L["Priority "]..AQSV.undeadPosition, dropdown)
                    
                    UIDropDownMenu_SetWidth(70, dropdown)
                    UIDropDownMenu_JustifyText("LEFT", dropdown)

                end

                do
                    local l = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
                    l:SetText(L["Select the position to insert "]..GetItemLink(SELFAQ.undeadTrinket))
                    l:SetPoint("TOPLEFT", queueFrame, 120, height-  35)
                end

                -- 副本里
                do
                    local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                    b:SetPoint("TOPLEFT", queueFrame, 25, height - 65)
                    b:SetChecked(AQSV.enableInUndeadInstance)

                    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                    b.text:SetText(L["Enable in Naxxramas / Scholomance / Stratholme"])
                    b.text1 = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text1:SetPoint("LEFT", b, "RIGHT", 0, -20)
                    b.text1:SetText(L["(Disable automatically when the target is not undead is NAXX)"])
                    b:SetScript("OnClick", function()
                        AQSV.enableInUndeadInstance = not AQSV.enableInUndeadInstance
                        b:SetChecked(AQSV.enableInUndeadInstance)
                    end)
                end

                -- 副本外
                do
                    local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
                    b:SetPoint("TOPLEFT", queueFrame, 25, height - 110)
                    b:SetChecked(AQSV.enableTargetUndead)

                    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
                    b.text:SetText(L["Enable when the target is undead out of instance"])
                    b:SetScript("OnClick", function()
                        AQSV.enableTargetUndead = not AQSV.enableTargetUndead
                        b:SetChecked(AQSV.enableTargetUndead)
                    end)
                end

                height = height - 120

            end

        end

        SELFAQ.lastHeightQueue = height - 43

    end

    local function buildCheckbox(text, key, pos, x)

        local posX = 20

        if x ~= nil then
            posX = x
        end

        local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), f, "UICheckButtonTemplate")
        b:SetPoint("TOPLEFT", f, posX, pos)
        b:SetChecked(AQSV[key])

        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
        b.text:SetText(text)
        b:SetScript("OnClick", function()
            AQSV[key] = not AQSV[key]
            b:SetChecked(AQSV[key])

            if key == "enableItemBar" then  
                -- 装备栏的开关
                if SELFAQ.bar then
                    if not AQSV.enableItemBar then
                        SELFAQ.bar:Hide()
                    else
                        SELFAQ.bar:Show()
                    end
                end
            end

            if key == "locked" then
                SELFAQ.lockItemBar()
            end

            if key == "hideBackdrop" then
                SELFAQ.hideBackdrop()
            end

            if key == "reverseCooldownUnit" then
                SELFAQ.renderQuickButton()
            end

            if key == "hideQuickButton" then
                SELFAQ.renderQuickButton()
            end

            if key == "hideTakeoffButton" then
                SELFAQ.renderQuickButton()
            end

            if key == "quickButtonLocked" then
                SELFAQ.renderQuickButton()
            end
        end)

        f.checkbox[key] = b
    end

    local function buildLine( y )
        local line = CreateFrame("Button", nil, f)

        line:SetWidth(10)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", f, 53, y)

        line:SetBackdrop({bgFile = "Interface/Tooltips/UI-Tooltip-Background"});
        line:SetBackdropColor(0.8,0.8,0.8,0.8);
    end

    buildCheckbox(SELFAQ.color("FF4500", L["Enable AutoEquip function"]), "enable", -60)
    buildCheckbox(SELFAQ.color("FF4500", L["Enable Equipment Bar"]), "enableItemBar", -85)
    buildCheckbox(L["Lock frame"], "locked", -85, 190)
    buildCheckbox(L["Hide black translucent border"], "hideBackdrop", -110, 190)

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["Zoom"])
        t:SetPoint("TOPLEFT", f, 320, -93-10)
    end

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["#Effective after ENTER"])
        t:SetPoint("TOPLEFT", f, 430, -93-10)
    end

    do
        local e = CreateFrame("EditBox", SELFAQ.NextFrameName("AutoEquipInput"), f, "InputBoxTemplate")
        e:SetFontObject("GameFontHighlight")
        e:SetWidth(50)
        e:SetHeight(40)
        e:SetJustifyH("CENTER")
        e:SetPoint("TOPLEFT", f, 370,  -80-10)
        e:SetAutoFocus(false)
        e:SetText(AQSV.barZoom)
        e:SetCursorPosition(0)

        e:SetScript("OnEnterPressed", function(self)
            self = self or this
            self:ClearFocus()

            local v = self:GetText()
            v = tonumber(v)

            if not v then
                v = 1
            end

            self:SetText(v)
            AQSV.barZoom = v

            if SELFAQ.bar then SELFAQ.bar:SetScale(AQSV.barZoom) end

        end)
    end

    local otherHight = -165

    buildCheckbox(SELFAQ.color("FF4500", L["Separate Quick Button and move it separately (Need reload UI)"]), "splitQuickButton", otherHight+25)
    buildCheckbox(L["Lock frame"], "quickButtonLocked", otherHight)

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["Zoom"])
        t:SetPoint("TOPLEFT", f, 320-130, otherHight-8)
    end

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["#Effective after ENTER"])
        t:SetPoint("TOPLEFT", f, 430-130, otherHight-8)
    end

    do
        local e = CreateFrame("EditBox", SELFAQ.NextFrameName("AutoEquipInput"), f, "InputBoxTemplate")
        e:SetFontObject("GameFontHighlight")
        e:SetWidth(50)
        e:SetHeight(40)
        e:SetJustifyH("CENTER")
        e:SetPoint("TOPLEFT", f, 370-130,  otherHight+5)
        e:SetAutoFocus(false)
        e:SetText(AQSV.quickButtonZoom)
        e:SetCursorPosition(0)

        e:SetScript("OnEnterPressed", function(self)
            self = self or this
            self:ClearFocus()

            local v = self:GetText()
            v = tonumber(v)

            if not v then
                v = 1
            end

            self:SetText(v)
            AQSV.quickButtonZoom = v

            if SELFAQ.quickButton.split then
                SELFAQ.quickButton:SetScale(AQSV.quickButtonZoom)
            end

        end)
    end

    otherHight = -225
    buildCheckbox(SELFAQ.color("FF4500", L["Enable Minimap Icon (Need reload UI)"]), "enableMinimapIcon", otherHight-5)

    otherHight = otherHight - 45 - 15 -25

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["AutoEquip Function:"])
        t:SetPoint("TOPLEFT", f, 25, otherHight+30)
    end

    otherHight = otherHight+5

    buildCheckbox(L["Automatic switch to PVP queue in Battleground"], "enableBattleground", otherHight)
    buildCheckbox(L["Disable Slot 2"], "disableSlot14", otherHight-25)
    buildCheckbox(L["Equip item by priority forcibly even if the item in slot is aviilable"], "forcePriority", otherHight-50)

    otherHight = otherHight-100

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Auto Acceleration Function:"])
        t:SetPoint("TOPLEFT", f, 25, otherHight)
    end

    otherHight = otherHight-25

    buildCheckbox(SELFAQ.color("FF4500", L["enable_carrot"]), "enableCarrot", otherHight)
    buildCheckbox(SELFAQ.color("FF4500", L["enable_swim"]), "enableSwim", otherHight-25)

    buildLine(otherHight-60+3)

    buildCheckbox(L["When |cffffffffYou|r target an |cFFFF0000enemy|r, takeoff acceleration items"], "pauseAccWhenTarget", otherHight-60)
    buildCheckbox(L["When |cffffffffYou|r target a |cFF00FF00friend|r, takeoff acceleration items"], "pauseAccWhenTargetFriend", otherHight-60-25)
    buildCheckbox(L["When |cffffffffRaid members|r target |cFFFF0000enemies|r, takeoff acceleration items"], "pauseAccWhenTargetMember", otherHight-85-25)

    buildLine(otherHight-120+3-25)

    buildCheckbox(L["When equipment bar is locked, Auto Acceleration function also takes effect"], "forceAcc", otherHight-120-25)

    buildLine(otherHight-155+3-25)

    buildCheckbox(L["In Instance and Battleground, enable Auto Acceleration function"], "enableAccInstance", otherHight-155-25)

    otherHight = otherHight-180-45

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Equipment Bar:"])
        t:SetPoint("TOPLEFT", f, 25, otherHight)
    end

    buildCheckbox(L["Item queue is displayed above the Equipment Bar"], "reverseCooldownUnit", otherHight-25)
    buildCheckbox(L["In combat |cFF00FF00shift + left-click|r equipment button to display the item list"], "shiftLeftShowDropdown", otherHight-50)

    buildLine(otherHight-85+3)

    buildCheckbox(L["Hide tooltip when the mouse moves over the button"], "hideTooltip", otherHight-85)
    buildCheckbox(L["Show simple tooltip (only item name)"], "simpleTooltip", otherHight-110)
    
    buildLine(otherHight-145+2-25)

    buildCheckbox(L["Click Left button to equip trinket 1, Right button trinket 2"], "enableLR", otherHight-145-25)

    otherHight = otherHight-145-45-25

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["More:"])
        t:SetPoint("TOPLEFT", f, 25, otherHight)
    end

    buildCheckbox(L["Hide popup addon info at the top of screen"], "hidePopupInfo", otherHight-25)
    buildCheckbox(L["Hide addon info in the chat box"], "hideChatInfo", otherHight-50)

    buildLine(otherHight-85+3)

    buildCheckbox(L["Hide quick buttons"], "hideQuickButton", otherHight-85)
    buildCheckbox(L["Disable the takeoff quick button"], "hideTakeoffButton", otherHight-110)

    otherHight = otherHight - 110

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["#When the equippable items you carry have changed"])
        t:SetPoint("TOPLEFT", f, 135, otherHight-45)

        local b = CreateFrame("Button", nil, f, "GameMenuButtonTemplate")
        b:SetText(L["Reload UI"])
        b:SetWidth(100)
        b:SetHeight(30)
        b:SetPoint("TOPLEFT", f, 23, otherHight-35)
        b:SetScript("OnClick", function(self)
            ReloadUI()
        end)
    end

    do
        local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Go to 'General' page and add the unidentified usable items manually"])
        t:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue)
    end
    do
        local t = queueFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Not only trinkets, any equippable usable item is acceptable"])
        t:SetPoint("TOPLEFT", queueFrame, 25, SELFAQ.lastHeightQueue - 25)
    end

    do
        local b = CreateFrame("CheckButton", SELFAQ.NextFrameName("AutoEquipCB"), queueFrame, "UICheckButtonTemplate")
        b:SetPoint("TOPLEFT", queueFrame, 20, SELFAQ.lastHeightQueue - 50)
        b:SetChecked(AQSV.enableRaidQueue)

        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("LEFT", b, "RIGHT", 0, 0)
        b.text:SetText(L["Enable Raid checkbox / Automatic switch to Raid queue in Instance"])
        b:SetScript("OnClick", function()
            
            AQSV.enableRaidQueue = not AQSV.enableRaidQueue
            b:SetChecked(AQSV.enableRaidQueue)

            for k,v in pairs(f.raidCheckbox) do

                for k1,v1 in pairs(v) do
                    
                    if AQSV.enableRaidQueue then
                        v1:Enable()
                        v1.dtext:Hide()
                        v1.text:Show()
                    else
                        v1:Disable()
                        v1.dtext:Show()
                        v1.text:Hide()
                    end

                end
            end


        end)
    end

    SELFAQ.lastHeightQueue = SELFAQ.lastHeightQueue - 95

    SELFAQ.loopSlots(buildDropdownGroup)

    SELFAQ.lastHeight = otherHight - 40

    -- 添加主动装备
    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Append Usable Items (not only trinket):"])
        t:SetPoint("TOPLEFT", f, 25, SELFAQ.lastHeight-60)
    end

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["Unidentified usable items need to be added manually by yourself"])
        t:SetPoint("TOPLEFT", f, 25, SELFAQ.lastHeight - 85)
    end

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["Format - ItemID/BuffTime,ItemID/BuffTime"])
        t:SetPoint("TOPLEFT", f, 25, SELFAQ.lastHeight - 110)
    end

    do

        local s = CreateFrame("ScrollFrame", SELFAQ.NextFrameName("AutoEquipScroll"), f, "UIPanelScrollFrameTemplate") -- or you actual parent instead
        s:SetWidth(350); s:SetHeight(80)
        s:SetPoint("TOPLEFT", f, 26, SELFAQ.lastHeight - 135)
        s:SetBackdrop({edgeFile = "Interface/Tooltips/UI-Tooltip-Background", edgeSize = 2});
        s:SetBackdropBorderColor(1,1,1,0.7);
        local e = CreateFrame("EditBox", nil, s)
        e:SetMultiLine(true)
        e:SetFontObject("GameFontHighlight")
        e:SetWidth(350)
        e:SetText(AQSV.additionItems)
        e:SetTextInsets(8,8,8,8)
        e:SetAutoFocus(false)

        s:SetScrollChild(e)
        s:UpdateScrollChildRect()

        local b = CreateFrame("Button", nil, f, "GameMenuButtonTemplate")
        b:SetText(L["Save & Reload UI"])
        b:SetWidth(160)
        b:SetHeight(30)
        b:SetPoint("TOPLEFT", f, 410, SELFAQ.lastHeight - 131)
        b:SetScript("OnClick", function(self)
            AQSV.additionItems = e:GetText()
            ReloadUI()
        end)
    end

    SELFAQ.lastHeight = SELFAQ.lastHeight - 185


    -- 屏蔽物品
    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Block Items:"])
        t:SetPoint("TOPLEFT", f, 25, SELFAQ.lastHeight-60)
    end

    do
        local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["Format - ItemID,ItemID,ItemID"])
        t:SetPoint("TOPLEFT", f, 25, SELFAQ.lastHeight - 85)
    end

    do

        local s = CreateFrame("ScrollFrame", SELFAQ.NextFrameName("AutoEquipScroll"), f, "UIPanelScrollFrameTemplate") -- or you actual parent instead
        s:SetWidth(350); s:SetHeight(80)
        s:SetPoint("TOPLEFT", f, 26, SELFAQ.lastHeight - 110)
        s:SetBackdrop({edgeFile = "Interface/Tooltips/UI-Tooltip-Background", edgeSize = 2});
        s:SetBackdropBorderColor(1,1,1,0.7);
        local e = CreateFrame("EditBox", nil, s)
        e:SetMultiLine(true)
        e:SetFontObject("GameFontHighlight")
        e:SetWidth(350)
        e:SetText(AQSV.blockItems)
        e:SetTextInsets(8,8,8,8)
        e:SetAutoFocus(false)

        s:SetScrollChild(e)
        s:UpdateScrollChildRect()

        local b = CreateFrame("Button", nil, f, "GameMenuButtonTemplate")
        b:SetText(L["Save & Reload UI"])
        b:SetWidth(160)
        b:SetHeight(30)
        b:SetPoint("TOPLEFT", f, 410, SELFAQ.lastHeight - 131)
        b:SetScript("OnClick", function(self)
            AQSV.blockItems = e:GetText()
            ReloadUI()
        end)
    end

    SELFAQ.lastHeight = SELFAQ.lastHeight - 220

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Command (/aq /autoequip are valid):"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 60)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 85)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Enable/disable AutoEquip function"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 85)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae settings"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 105)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Open settings"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 105)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae pvp"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 125)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Enable/disable PVP queue manually"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 125)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae unlock"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 145)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Unlock Equipment Bar (AutoEquip function is invalid when locked)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 145)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText("/ae 60(63/64)")
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 165)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Equip Suit "]..L[60].."/"..L[63].."/"..L[64])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 165)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText("/ae lock")
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 185)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Lock Equipment Bar"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 185)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText("/ae takeoff")
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 205)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Takeoff all equipments"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 205)
    end

    SELFAQ.lastHeightHelp = SELFAQ.lastHeightHelp - 20 - 20

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Advanced Settings:"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 205)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae ipc 5"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 230)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Set 5 items per column in dropdown list (default 4)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 230)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae ceb 5,13,16"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 250)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Customize equipment bar (enter 0 to disable)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 250)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae hiq 1(0)"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 270)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Hide the usable items queue (hide 1, show 0)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 270)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae bs 1"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 290)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Set equipment button spacing to 1 (default 3)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 290)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae dm 1"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 310)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Disable the display of item list when moseover (enable 0)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 310)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae pp 0,0"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 330)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Set popup info to the center of screen (default 0,320)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 330)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae rm 3"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 350)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Set threshold of member's target to 3 (default 1)"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 350)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae resetp"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 370)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Reset equipment bar position"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 370)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["/ae resetpb"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 390)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["-- Reset quick button position after separation"])
        t:SetPoint("TOPLEFT", helpFrame, 170, SELFAQ.lastHeightHelp - 390)
    end

    SELFAQ.lastHeightHelp = SELFAQ.lastHeightHelp - 335 - 40

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        t:SetText(L["Tips:"])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 60)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["1. Equip item manually through the Equipment Bar will temporarily lock the button."])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 85)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["2. Right click or use the '/ae unlock' command will unlock the button."])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 105)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["3. Before using item, the button will be unlocked automatically."])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 125)
    end

    do
        local t = helpFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        t:SetText(L["4. AutoEquip/Equipment Bar can be enabled/disabled independently."])
        t:SetPoint("TOPLEFT", helpFrame, 25, SELFAQ.lastHeightHelp - 145)
    end

    SELFAQ.lastHeightHelp = SELFAQ.lastHeightHelp - 200
    p:SetScrollChild(f)
    f:SetWidth(640); f:SetHeight(-SELFAQ.lastHeight); p:UpdateScrollChildRect()
    queueOption:SetScrollChild(queueFrame)
    queueFrame:SetWidth(640); queueFrame:SetHeight(-SELFAQ.lastHeightQueue); queueOption:UpdateScrollChildRect()
    helpOption:SetScrollChild(helpFrame)
    helpFrame:SetWidth(640); helpFrame:SetHeight(-SELFAQ.lastHeightHelp); helpOption:UpdateScrollChildRect()

    SELFAQ.AddOptionsCategory(p)
    SELFAQ.AddOptionsCategory(queueOption)

    -- top:SetScript('OnShow', function(self)
    --     SELFAQ.OpenOptionsCategory(p);
    --     SELFAQ.OpenOptionsCategory(p);
    -- end)

    -- 运行两遍才行
    -- InterfaceOptionsFrame_OpenToCategory("AutoEquip");
    -- InterfaceOptionsFrame_OpenToCategory("AutoEquip");
end


