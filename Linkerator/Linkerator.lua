------------------------------------------------------
-- Linkerator.lua (Emberveil 1.12.1 / Lua 5.1)
------------------------------------------------------

local ADDON_NAME = "Linkerator"
local COMPLETE_DELAY_DEFAULT = 0.25
local UPDATE_INTERVAL = 1.0
local MAX_SCAN_ITEM_ID = 35000
local SCAN_BATCH_SIZE = 500
local FETCH_BATCH_SIZE = 200
local FETCH_TIMEOUT = 3.0
local PENDING_RETRY_INTERVAL = 0.5
local PENDING_MAX_ATTEMPTS = 5
local MAX_POPUP_ROWS = 8
local POPUP_ROW_HEIGHT = 20

local EL = {
	Locale = GetLocale(),
	CompleteDelay = COMPLETE_DELAY_DEFAULT,
	Debug = false,

	-- IDE + 行内混合自动补全状态
	PartialText = nil,
	Matches = nil,
	MatchIndex = 0,
	LastCompletion = nil,
	CompleteQueued = nil,
	CompletionBox = nil,
	PrevText = "",
	SettingText = false,

	-- 扫描 / 查询任务状态
	ScanActive = false,
	ScanCursor = 1,
	ScanMax = MAX_SCAN_ITEM_ID,
	ScanFound = 0,

	FetchActive = false,
	FetchStart = 1,
	FetchCursor = 1,
	FetchEnd = MAX_SCAN_ITEM_ID,
	FetchFound = 0,
	FetchQueued = {},
	FetchLastPrint = 0,

	PendingIDs = {},
	PendingTimer = 0,

	AuctionLinks = {},
	AuctionLastPage = nil,
	TradeSkillLock = {
		NeedScan = false,
		Locked = false,
		EventCooldown = 0,
		EventCooldownTime = 1,
	},
}

local ChatMessageTypes = {
	"CHAT_MSG_SYSTEM",
	"CHAT_MSG_SAY",
	"CHAT_MSG_TEXT_EMOTE",
	"CHAT_MSG_YELL",
	"CHAT_MSG_WHISPER",
	"CHAT_MSG_PARTY",
	"CHAT_MSG_GUILD",
	"CHAT_MSG_OFFICER",
	"CHAT_MSG_CHANNEL",
	"CHAT_MSG_RAID",
	"CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_LOOT",
}

local INVENTORY_SLOT_LIST = {
	{ name = "HeadSlot" },
	{ name = "NeckSlot" },
	{ name = "ShoulderSlot" },
	{ name = "BackSlot" },
	{ name = "ChestSlot" },
	{ name = "ShirtSlot" },
	{ name = "TabardSlot" },
	{ name = "WristSlot" },
	{ name = "HandsSlot" },
	{ name = "WaistSlot" },
	{ name = "LegsSlot" },
	{ name = "FeetSlot" },
	{ name = "Finger0Slot" },
	{ name = "Finger1Slot" },
	{ name = "Trinket0Slot" },
	{ name = "Trinket1Slot" },
	{ name = "MainHandSlot" },
	{ name = "SecondaryHandSlot" },
	{ name = "RangedSlot" },
}

------------------------------------------------------
-- 工具函数与数据库初始化
------------------------------------------------------

local function Print(msg, r, g, b)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99[Linkerator]|r " .. tostring(msg), r or 1, g or 1, b or 1)
	end
end

local function DebugLog(msg)
	if EL.Debug then
		Print("|cffaaaaaa[Debug]|r " .. tostring(msg))
	end
end

local function Hilite(text)
	return "|cffffff00" .. tostring(text) .. "|r"
end

local function EscapePattern(str)
	return string.gsub(str, "([%$%(%)%.%[%]%*%+%-%?%^%%])", "%%%1")
end

local function UTF8Len(str)
	local count = 0
	for _ in string.gmatch(str or "", "[%z\1-\127\194-\244][\128-\191]*") do
		count = count + 1
	end
	return count
end

local function GetRarityHex(rarity)
	local colorInfo = rarity and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[rarity]
	return (colorInfo and colorInfo.hex) or "|cffffffff"
end

local function InitDB()
	if not Linkerator_DB then
		Linkerator_DB = {}
	end
	if not Linkerator_DB.SeenItems then
		Linkerator_DB.SeenItems = {}
	end
	if not Linkerator_DB.CacheItems then
		Linkerator_DB.CacheItems = {}
	end
	if not Linkerator_DB.RandomItemIDs then
		Linkerator_DB.RandomItemIDs = {}
	end
	if not Linkerator_DB.RandomPropIDs then
		Linkerator_DB.RandomPropIDs = {}
	end
	if not Linkerator_DB.RandomPropIDs[EL.Locale] then
		Linkerator_DB.RandomPropIDs[EL.Locale] = {}
	end
	if not Linkerator_DB.RandomItemCombos then
		Linkerator_DB.RandomItemCombos = {}
	end
	if not Linkerator_DB.RandomItemCombos[EL.Locale] then
		Linkerator_DB.RandomItemCombos[EL.Locale] = {}
	end
	if Linkerator_DB.CompleteDelay then
		EL.CompleteDelay = Linkerator_DB.CompleteDelay
	else
		Linkerator_DB.CompleteDelay = COMPLETE_DELAY_DEFAULT
	end
end

local function DecomposeItemLink(link)
	if type(link) ~= "string" then
		return nil
	end
	local id, enchant, g1, g2, g3, g4, rand, uniq = string.match(
		link,
		"item:(%d+):(-?%d+):(-?%d+):(-?%d+):(-?%d+):(-?%d+):(-?%d+):(-?%d+)"
	)
	if id then
		return tonumber(id), tonumber(enchant), tonumber(rand), tonumber(uniq)
	end
	local id4, enchant4, rand4, uniq4 = string.match(link, "item:(%d+):(-?%d+):(-?%d+):(-?%d+)")
	if id4 then
		return tonumber(id4), tonumber(enchant4), tonumber(rand4), tonumber(uniq4)
	end
	local idOnly = string.match(link, "item:(%d+)")
	if idOnly then
		return tonumber(idOnly), 0, 0, 0
	end
	return nil
end

local function BuildItemString(itemID, enchant, randProp, uniqueID)
	return string.format("item:%d:%d:%d:%d", itemID, enchant or 0, randProp or 0, uniqueID or 0)
end

local function MakeHyperlink(itemString, name, rarity)
	if not itemString or not name then
		return nil
	end
	return GetRarityHex(rarity) .. "|H" .. itemString .. "|h[" .. name .. "]|h|r"
end

local function BuildHyperlinkFromID(itemInfo)
	local name, itemString, rarity = GetItemInfo(itemInfo)
	if not name then
		return nil
	end
	if not itemString or not string.find(itemString, "^item:") then
		if tonumber(itemInfo) then
			itemString = BuildItemString(tonumber(itemInfo), 0, 0, 0)
		else
			itemString = tostring(itemInfo)
		end
	end
	return MakeHyperlink(itemString, name, rarity), name, itemString, rarity
end

------------------------------------------------------
-- 隐藏 Tooltip（用于服务器查询与属性匹配）
------------------------------------------------------

local LinkeratorTip = CreateFrame("GameTooltip", "LinkeratorTip", UIParent, "GameTooltipTemplate")
LinkeratorTip:SetOwner(UIParent, "ANCHOR_NONE")

local function QueryServerItem(itemStringOrID)
	local itemStr = tonumber(itemStringOrID) and ("item:" .. itemStringOrID) or tostring(itemStringOrID)
	LinkeratorTip:ClearLines()
	LinkeratorTip:SetHyperlink(itemStr)
end

------------------------------------------------------
-- 物品缓存写入与检索
------------------------------------------------------

local function SaveItemRecord(targetTable, itemID, name, rarity, itemString, itemType, subType, equipLoc)
	if not itemID or not name or name == "" then
		return false
	end
	local isNew = (targetTable[itemID] == nil)
	targetTable[itemID] = {
		id = itemID,
		name = name,
		rarity = rarity or 1,
		link = itemString or BuildItemString(itemID, 0, 0, 0),
		type = itemType,
		subType = subType,
		equipLoc = equipLoc,
	}
	return isNew
end

local function SaveSeenItem(itemInfo, sourceLink)
	local itemID, enchant, randProp, uniqueID = DecomposeItemLink(sourceLink or tostring(itemInfo))
	if not itemID then
		itemID = tonumber(itemInfo)
	end
	if not itemID then
		return nil
	end

	local name, itemString, rarity, _, itemType, subType, _, equipLoc = GetItemInfo(sourceLink or itemID)
	if not name and sourceLink then
		name, itemString, rarity, _, itemType, subType, _, equipLoc = GetItemInfo(itemID)
	end
	if not name then
		return nil
	end

	local cleanStr = itemString or BuildItemString(itemID, enchant, randProp, uniqueID)
	if not randProp or randProp == 0 then
		SaveItemRecord(Linkerator_DB.SeenItems, itemID, name, rarity, cleanStr, itemType, subType, equipLoc)
	end
	return MakeHyperlink(cleanStr, name, rarity)
end

local function SaveCacheItem(itemID)
	local name, itemString, rarity, _, itemType, subType, _, equipLoc = GetItemInfo(itemID)
	if not name then
		return false
	end
	return SaveItemRecord(
		Linkerator_DB.CacheItems,
		itemID,
		name,
		rarity,
		itemString or BuildItemString(itemID, 0, 0, 0),
		itemType,
		subType,
		equipLoc
	)
end

local function AddRandomPropertyItem(name, link)
	local itemID, _, randProp, uniqueID = DecomposeItemLink(link)
	if not itemID or not randProp or randProp == 0 then
		return nil
	end
	local baseName = GetItemInfo(itemID)
	if not baseName then
		return nil
	end

	Linkerator_DB.RandomItemIDs[itemID] = true
	local lowerName = string.lower(name)
	local searchBase = EscapePattern(string.lower(baseName))
	local propFormat = string.gsub(lowerName, searchBase, "%%s")

	Linkerator_DB.RandomPropIDs[EL.Locale][randProp] = propFormat
	if not Linkerator_DB.RandomItemCombos[EL.Locale][itemID] then
		Linkerator_DB.RandomItemCombos[EL.Locale][itemID] = {}
	end
	Linkerator_DB.RandomItemCombos[EL.Locale][itemID][randProp] = uniqueID or 0

	local cleanLink = BuildItemString(itemID, 0, randProp, uniqueID)
	return BuildHyperlinkFromID(cleanLink)
end

local function AddLink(name, link)
	local itemID, _, randProp = DecomposeItemLink(link)
	if not itemID then
		itemID = tonumber(link)
	end
	if not itemID then
		return nil
	end

	QueryServerItem(itemID)
	if randProp and randProp ~= 0 then
		return AddRandomPropertyItem(name, link)
	else
		return SaveSeenItem(itemID, link)
	end
end

local function ProcessLinks(text)
	if type(text) ~= "string" then
		return nil
	end
	local lastLink
	for link, name in string.gmatch(text, "|c%x+|H(item:[-%d:]+)|h%[(.-)%]|h|r") do
		if link and name and name ~= "" then
			local res = AddLink(name, link)
			if res then
				lastLink = res
				QueryServerItem(link)
			end
		end
	end
	return lastLink
end

------------------------------------------------------
-- 名称匹配、Tooltip 描述消歧与前缀补全
------------------------------------------------------

local function ItemMatchesDescriptor(rec, description)
	if not rec or not description then
		return false
	end
	if rec.type and string.find(string.lower(rec.type), description, 1, true) then
		return true
	end
	if rec.subType and string.find(string.lower(rec.subType), description, 1, true) then
		return true
	end
	local eqText = rec.equipLoc and _G[rec.equipLoc]
	if eqText and string.find(string.lower(eqText), description, 1, true) then
		return true
	end
	return false
end

local function FindInItemTooltip(description, itemString)
	QueryServerItem(itemString)
	local numLines = LinkeratorTip:NumLines()
	for i = 1, numLines do
		local leftObj = _G["LinkeratorTipTextLeft" .. i]
		local rightObj = _G["LinkeratorTipTextRight" .. i]
		local leftText = leftObj and leftObj:GetText()
		local rightText = rightObj and rightObj:GetText()
		if leftText and string.find(string.lower(leftText), description, 1, true) then
			return true
		end
		if rightText and string.find(string.lower(rightText), description, 1, true) then
			return true
		end
	end
	return false
end

local function IterateAllKnownItems(callback)
	local visited = {}
	for itemID, rec in pairs(Linkerator_DB.SeenItems) do
		if type(rec) == "table" then
			visited[itemID] = true
			if callback(itemID, rec) then
				return
			end
		end
	end
	for itemID, rec in pairs(Linkerator_DB.CacheItems) do
		if type(rec) == "table" and not visited[itemID] then
			visited[itemID] = true
			if callback(itemID, rec) then
				return
			end
		end
	end
	if type(Linkerator_StaticDB) == "table" then
		for itemID, entry in pairs(Linkerator_StaticDB) do
			if not visited[itemID] then
				local rec
				if type(entry) == "string" then
					rec = { id = itemID, name = entry, rarity = 1, link = BuildItemString(itemID, 0, 0, 0) }
				elseif type(entry) == "table" and entry[1] then
					rec = { id = itemID, name = entry[1], rarity = entry[2] or 1, link = BuildItemString(itemID, 0, 0, 0) }
				end
				if rec and callback(itemID, rec) then
					return
				end
			end
		end
	end
end

local function GetLinkByName(text, returnAll)
	if not text or text == "" then
		return nil
	end
	if string.find(text, "^%d+$") then
		return nil
	end
	if string.find(text, "^(item:[-%d:]+)$") then
		return BuildHyperlinkFromID(text)
	elseif string.find(text, "^#%d+$") then
		local id = tonumber(string.sub(text, 2))
		local link = BuildHyperlinkFromID(id)
		if link then
			SaveSeenItem(id)
		end
		return link
	end

	local lowerText = string.lower(text)
	local allResults = {}

	local exactMatch = nil
	IterateAllKnownItems(function(itemID, rec)
		if not Linkerator_DB.RandomItemIDs[itemID] and rec.name and string.lower(rec.name) == lowerText then
			local link = BuildHyperlinkFromID(rec.link or itemID) or MakeHyperlink(rec.link, rec.name, rec.rarity)
			if link then
				if returnAll then
					table.insert(allResults, link)
				else
					exactMatch = link
					return true
				end
			end
		end
	end)
	if exactMatch then
		return exactMatch
	end

	for itemID in pairs(Linkerator_DB.RandomItemIDs) do
		local baseName = GetItemInfo(itemID)
		if baseName then
			local lowerBase = string.lower(baseName)
			if string.find(lowerText, lowerBase, 1, true) then
				local combos = Linkerator_DB.RandomItemCombos[EL.Locale][itemID]
				if combos then
					for propID, uniqueID in pairs(combos) do
						local propFmt = Linkerator_DB.RandomPropIDs[EL.Locale][propID]
						if propFmt then
							local fullName = string.format(propFmt, lowerBase)
							if fullName == lowerText then
								local fullStr = BuildItemString(itemID, 0, propID, uniqueID)
								local link = BuildHyperlinkFromID(fullStr)
								if link then
									if returnAll then
										table.insert(allResults, link)
									else
										return link
									end
								end
							end
						end
					end
				end
			end
		end
	end

	local namePart, descPart = string.match(lowerText, "^(.-)%s*%((.-)%)%s*$")
	if namePart and descPart and namePart ~= "" and descPart ~= "" then
		local candidates = {}
		IterateAllKnownItems(function(itemID, rec)
			if not Linkerator_DB.RandomItemIDs[itemID] and rec.name and string.lower(rec.name) == namePart then
				table.insert(candidates, rec)
			end
		end)

		if not returnAll and #candidates == 1 then
			local rec = candidates[1]
			return BuildHyperlinkFromID(rec.link or rec.id) or MakeHyperlink(rec.link, rec.name, rec.rarity)
		elseif #candidates >= 1 then
			for _, rec in ipairs(candidates) do
				if ItemMatchesDescriptor(rec, descPart) then
					local link = BuildHyperlinkFromID(rec.link or rec.id) or MakeHyperlink(rec.link, rec.name, rec.rarity)
					if link then
						if returnAll then
							table.insert(allResults, link)
						else
							return link
						end
					end
				end
			end
			for _, rec in ipairs(candidates) do
				if FindInItemTooltip(descPart, rec.link or ("item:" .. rec.id)) then
					local link = BuildHyperlinkFromID(rec.link or rec.id) or MakeHyperlink(rec.link, rec.name, rec.rarity)
					if link then
						if returnAll then
							table.insert(allResults, link)
						else
							return link
						end
					end
				end
			end
		end
	end

	if returnAll and #allResults > 0 then
		return allResults
	end
	return nil
end

local function LinkPrefixMatches(prefix)
	local lowerPrefix = string.lower(prefix)
	local pLen = #lowerPrefix
	local matches = {}
	local seenKeys = {}

	IterateAllKnownItems(function(itemID, rec)
		if not Linkerator_DB.RandomItemIDs[itemID] and rec.name then
			if string.sub(string.lower(rec.name), 1, pLen) == lowerPrefix then
				local key = rec.name .. ":" .. tostring(rec.id)
				if not seenKeys[key] then
					seenKeys[key] = true
					table.insert(matches, {
						name = rec.name,
						rarity = rec.rarity or 1,
						linkStr = rec.link or BuildItemString(itemID, 0, 0, 0),
						id = itemID,
					})
				end
			end
		end
	end)

	for itemID in pairs(Linkerator_DB.RandomItemIDs) do
		local baseName, _, baseRarity = GetItemInfo(itemID)
		if baseName then
			local lowerBase = string.lower(baseName)
			if string.sub(lowerPrefix, 1, #lowerBase) == lowerBase then
				local combos = Linkerator_DB.RandomItemCombos[EL.Locale][itemID]
				if combos then
					for propID, uniqueID in pairs(combos) do
						local propFmt = Linkerator_DB.RandomPropIDs[EL.Locale][propID]
						if propFmt then
							local fullName = string.format(propFmt, lowerBase)
							if string.sub(fullName, 1, pLen) == lowerPrefix and not seenKeys[fullName] then
								seenKeys[fullName] = true
								table.insert(matches, {
									name = fullName,
									rarity = baseRarity or 2,
									linkStr = BuildItemString(itemID, 0, propID, uniqueID),
									id = itemID,
								})
							end
						end
					end
				end
			elseif string.sub(lowerBase, 1, pLen) == lowerPrefix and not seenKeys[baseName] then
				seenKeys[baseName] = true
				table.insert(matches, {
					name = baseName,
					rarity = baseRarity or 1,
					linkStr = BuildItemString(itemID, 0, 0, 0),
					id = itemID,
				})
			end
		end
	end

	table.sort(matches, function(a, b)
		if a.name == b.name then
			return (a.id or 0) < (b.id or 0)
		end
		return a.name < b.name
	end)
	return matches
end

local function LinkifyName(head, text, tail)
	if head ~= "|h" and tail ~= "|h" then
		local link = GetLinkByName(text)
		if link then
			return link
		end
	end
	return head .. "[" .. text .. "]" .. tail
end

local function ParseChatMessage(text)
	return string.gsub(text, "(|?h?)%[(.-)%](|?h?)", LinkifyName)
end

------------------------------------------------------
-- IDE 悬浮候选列表 + 行内高亮补全
------------------------------------------------------

local PopupFrame = CreateFrame("Frame", "LinkeratorPopupFrame", UIParent)
PopupFrame:SetWidth(300)
PopupFrame:SetHeight(40)
PopupFrame:SetFrameStrata("DIALOG")
PopupFrame:SetBackdrop({
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true,
	tileSize = 16,
	edgeSize = 12,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
PopupFrame:SetBackdropColor(0.06, 0.07, 0.10, 0.94)
PopupFrame:SetBackdropBorderColor(0.25, 0.65, 1.0, 0.9)
PopupFrame:Hide()

local PopupHeader = PopupFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
PopupHeader:SetPoint("TOPLEFT", PopupFrame, "TOPLEFT", 8, -6)
PopupHeader:SetJustifyH("LEFT")

local PopupRows = {}

local function ResetCompletion()
	EL.PartialText = nil
	EL.Matches = nil
	EL.MatchIndex = 0
	EL.LastCompletion = nil
	EL.CompleteQueued = nil
	PopupFrame:Hide()
end

local function SetEditBoxTextSafely(editBox, newText)
	EL.SettingText = true
	editBox:SetText(newText)
	EL.PrevText = newText
	EL.SettingText = false
end

local function ConfirmMatchItem(editBox, matchItem, hasClosingBracket)
	if not editBox or not matchItem then
		return false
	end
	local link = BuildHyperlinkFromID(matchItem.linkStr or matchItem.id)
		or MakeHyperlink(matchItem.linkStr, matchItem.name, matchItem.rarity)
	if not link then
		return false
	end

	local text = editBox:GetText() or ""
	local safeLink = string.gsub(link, "%%", "%%%%")
	local newText
	if hasClosingBracket then
		newText = string.gsub(text, "%[([^%]]-)%]$", safeLink)
	else
		newText = string.gsub(text, "%[([^%]]-)$", safeLink)
	end

	SetEditBoxTextSafely(editBox, newText)
	ResetCompletion()
	return true
end

local function RenderPopupList(editBox)
	if not editBox or not EL.Matches or #EL.Matches == 0 then
		PopupFrame:Hide()
		return
	end

	local total = #EL.Matches
	if EL.MatchIndex < 1 or EL.MatchIndex > total then
		EL.MatchIndex = 1
	end

	local typedText = EL.PartialText or (editBox:GetText() or "")
	local query = string.match(typedText, "%[([^%]]-)$") or ""
	local qLen = #query

	local visibleCount = math.min(total, MAX_POPUP_ROWS)
	local startIdx = 1
	if total > MAX_POPUP_ROWS then
		startIdx = math.max(1, math.min(EL.MatchIndex - math.floor(MAX_POPUP_ROWS / 2), total - MAX_POPUP_ROWS + 1))
	end

	PopupHeader:SetText(string.format("候选物品 (%d/%d)  |cff888888Tab/↑↓ 切换 · ] 或点击确认|r", EL.MatchIndex, total))

	local maxWidth = PopupHeader:GetStringWidth() or 200
	for r = 1, MAX_POPUP_ROWS do
		local row = PopupRows[r]
		local idx = startIdx + r - 1
		if r <= visibleCount and EL.Matches[idx] then
			local item = EL.Matches[idx]
			row.matchItem = item

			local matchedPart = (qLen > 0) and string.sub(item.name, 1, qLen) or ""
			local restPart = (qLen > 0) and string.sub(item.name, qLen + 1) or item.name
			row.Text:SetText("|cffffff00" .. matchedPart .. "|r" .. GetRarityHex(item.rarity) .. restPart .. "|r")

			local w = row.Text:GetStringWidth() or 120
			if w > maxWidth then
				maxWidth = w
			end
			if idx == EL.MatchIndex then
				row.SelectedBg:Show()
			else
				row.SelectedBg:Hide()
			end
			row:Show()
		else
			row.matchItem = nil
			row:Hide()
		end
	end

	local boxWidth = math.max(260, maxWidth + 28)
	PopupFrame:SetWidth(boxWidth)
	for r = 1, visibleCount do
		PopupRows[r]:SetWidth(boxWidth - 12)
	end
	PopupFrame:SetHeight(24 + visibleCount * POPUP_ROW_HEIGHT + 6)
	PopupFrame:ClearAllPoints()
	PopupFrame:SetPoint("BOTTOMLEFT", editBox, "TOPLEFT", 0, 4)
	PopupFrame:Show()
end

local function ApplyCompletionToBoxAndPopup(editBox)
	if not editBox or not EL.Matches or #EL.Matches == 0 then
		PopupFrame:Hide()
		return
	end
	local item = EL.Matches[EL.MatchIndex] or EL.Matches[1]
	local typedText = EL.PartialText or (editBox:GetText() or "")
	local query = string.match(typedText, "%[([^%]]-)$") or ""
	local escaped = EscapePattern(string.lower(query))
	local completion = string.gsub(item.name, "^" .. escaped, query)
	local newText = string.gsub(typedText, "%[([^%]]-)$", "[" .. completion)

	EL.LastCompletion = completion
	SetEditBoxTextSafely(editBox, newText)
	editBox:HighlightText(UTF8Len(typedText), UTF8Len(newText))
	RenderPopupList(editBox)
end

for i = 1, MAX_POPUP_ROWS do
	local row = CreateFrame("Button", nil, PopupFrame)
	row:SetHeight(POPUP_ROW_HEIGHT)
	row:SetPoint("TOPLEFT", PopupFrame, "TOPLEFT", 6, -(22 + (i - 1) * POPUP_ROW_HEIGHT))
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

	local selBg = row:CreateTexture(nil, "BACKGROUND")
	selBg:SetAllPoints(row)
	selBg:SetTexture(0.18, 0.50, 0.90, 0.45)
	selBg:Hide()
	row.SelectedBg = selBg

	local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", row, "LEFT", 6, 0)
	fs:SetJustifyH("LEFT")
	row.Text = fs

	row:SetScript("OnClick", function(self)
		if self.matchItem and EL.CompletionBox then
			ConfirmMatchItem(EL.CompletionBox, self.matchItem, false)
			EL.CompletionBox:SetFocus()
		end
	end)
	PopupRows[i] = row
end

------------------------------------------------------
-- 聊天输入框检测与按键处理
------------------------------------------------------

local function GetCurrentChatEditBox()
	if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
		return ChatFrameEditBox
	end
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox and DEFAULT_CHAT_FRAME.editBox:IsVisible() then
		return DEFAULT_CHAT_FRAME.editBox
	end
	if ChatFrame1EditBox and ChatFrame1EditBox:IsVisible() then
		return ChatFrame1EditBox
	end
	return ChatFrameEditBox or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
end

local function ShouldComplete(editBox)
	if not editBox then
		return false
	end
	local text = editBox:GetText() or ""
	local command = string.match(text, "^(/[^%s]+)") or ""
	command = string.lower(command)

	for i = 1, 10 do
		local slash = _G["SLASH_SCRIPT" .. i]
		if not slash then
			break
		end
		if command == slash then
			return false
		end
	end
	if command == "/dump" then
		return false
	end
	if IsSecureCmd and IsSecureCmd(command) then
		return false
	end
	return true
end

local function EnsureEditBoxKeyHook(editBox)
	if not editBox or editBox.LinkeratorKeyHooked then
		return
	end
	editBox.LinkeratorKeyHooked = true
	local origOnKeyDown = editBox:GetScript("OnKeyDown")
	editBox:SetScript("OnKeyDown", function(self, key)
		if PopupFrame:IsVisible() and EL.Matches and #EL.Matches > 0 then
			if key == "UP" then
				EL.MatchIndex = EL.MatchIndex - 1
				if EL.MatchIndex < 1 then
					EL.MatchIndex = #EL.Matches
				end
				ApplyCompletionToBoxAndPopup(self)
				return
			elseif key == "DOWN" then
				EL.MatchIndex = EL.MatchIndex + 1
				if EL.MatchIndex > #EL.Matches then
					EL.MatchIndex = 1
				end
				ApplyCompletionToBoxAndPopup(self)
				return
			end
		end
		if origOnKeyDown then
			return origOnKeyDown(self, key)
		end
	end)
end

local function ChatEdit_Complete(editBox)
	if not ShouldComplete(editBox) then
		return
	end
	local text = editBox:GetText() or ""
	local query = string.match(text, "%[([^%]]-)$")
	if query and #query > 0 then
		EL.PartialText = text
		EL.CompletionBox = editBox
		EL.Matches = LinkPrefixMatches(query)
		EL.MatchIndex = 1
		if EL.Matches and #EL.Matches > 0 then
			ApplyCompletionToBoxAndPopup(editBox)
		else
			PopupFrame:Hide()
		end
	else
		ResetCompletion()
	end
end

local function OnEditBoxTextPoll(editBox)
	if EL.SettingText then
		return
	end
	EnsureEditBoxKeyHook(editBox)

	local text = editBox:GetText() or ""
	if text == EL.PrevText then
		return
	end
	EL.PrevText = text

	if not ShouldComplete(editBox) then
		ResetCompletion()
		return
	end

	-- 按 ']' 时立即用当前高亮候选项（或精确名称）转成超链接
	if string.sub(text, -1) == "]" then
		if EL.Matches and EL.MatchIndex > 0 and EL.Matches[EL.MatchIndex] then
			if ConfirmMatchItem(editBox, EL.Matches[EL.MatchIndex], true) then
				return
			end
		end
		local linkified = ParseChatMessage(text)
		if linkified ~= text then
			SetEditBoxTextSafely(editBox, linkified)
			ResetCompletion()
			return
		end
	end

	local query = string.match(text, "%[([^%]]-)$")
	if query and #query > 0 then
		EL.PartialText = text
		EL.LastCompletion = nil
		EL.CompletionBox = editBox
		EL.CompleteQueued = GetTime()
	else
		ResetCompletion()
	end
end

------------------------------------------------------
-- 原生聊天框 Hook
------------------------------------------------------

local Orig_ChatEdit_OnTabPressed = ChatEdit_OnTabPressed
function ChatEdit_OnTabPressed(self, ...)
	local editBox = self or GetCurrentChatEditBox()
	if not ShouldComplete(editBox) then
		if Orig_ChatEdit_OnTabPressed then
			return Orig_ChatEdit_OnTabPressed(self, ...)
		end
		return
	end

	local text = editBox:GetText() or ""
	local query = string.match(text, "%[([^%]]-)$")
	if query and #query > 0 then
		if not EL.Matches or (not EL.LastCompletion and EL.PartialText ~= text) then
			EL.PartialText = text
			EL.CompletionBox = editBox
			EL.Matches = LinkPrefixMatches(query)
			EL.MatchIndex = 1
		elseif #EL.Matches == 1 then
			ConfirmMatchItem(editBox, EL.Matches[1], false)
			return
		elseif #EL.Matches > 1 then
			EL.MatchIndex = EL.MatchIndex + 1
			if EL.MatchIndex > #EL.Matches then
				EL.MatchIndex = 1
			end
		end

		if EL.Matches and #EL.Matches > 0 then
			if #EL.Matches == 1 and not PopupFrame:IsVisible() then
				ConfirmMatchItem(editBox, EL.Matches[1], false)
			else
				ApplyCompletionToBoxAndPopup(editBox)
			end
			return
		end
	end

	if Orig_ChatEdit_OnTabPressed then
		return Orig_ChatEdit_OnTabPressed(self, ...)
	end
end

local Orig_SendChatMessage = SendChatMessage
function SendChatMessage(message, chatType, language, channel)
	if type(message) == "string" then
		message = ParseChatMessage(message)
		ResetCompletion()
		EL.PrevText = ""
	end
	return Orig_SendChatMessage(message, chatType, language, channel)
end

if ChatEdit_OnEscapePressed then
	hooksecurefunc("ChatEdit_OnEscapePressed", function()
		ResetCompletion()
		EL.PrevText = ""
	end)
end
if ChatEdit_OnEnterPressed then
	hooksecurefunc("ChatEdit_OnEnterPressed", function()
		ResetCompletion()
		EL.PrevText = ""
	end)
end

------------------------------------------------------
-- 各类游戏内物品扫描钩子
------------------------------------------------------

local function InspectUnit(unit)
	for _, slot in ipairs(INVENTORY_SLOT_LIST) do
		if slot.id then
			local link = GetInventoryItemLink(unit, slot.id)
			if link then
				ProcessLinks(link)
			end
		end
	end
end

local function ScanInventory()
	for bag = 0, 4 do
		local size = GetContainerNumSlots(bag)
		if size and size > 0 then
			for slot = size, 1, -1 do
				local link = GetContainerItemLink(bag, slot)
				if link then
					ProcessLinks(link)
				end
			end
		end
	end
end

local function ScanBank()
	local bagList = { BANK_CONTAINER }
	for i = NUM_BAG_SLOTS + 1, NUM_BAG_SLOTS + NUM_BANKBAGSLOTS do
		table.insert(bagList, i)
	end
	for _, bag in ipairs(bagList) do
		local size = GetContainerNumSlots(bag)
		if size and size > 0 then
			for slot = size, 1, -1 do
				local link = GetContainerItemLink(bag, slot)
				if link then
					ProcessLinks(link)
				end
			end
		end
	end
end

local function ScanQuestgiver()
	for i = 1, GetNumQuestItems() do
		local link = GetQuestItemLink("required", i)
		if link then ProcessLinks(link) end
	end
	for i = 1, GetNumQuestChoices() do
		local link = GetQuestItemLink("choice", i)
		if link then ProcessLinks(link) end
	end
	for i = 1, GetNumQuestRewards() do
		local link = GetQuestItemLink("reward", i)
		if link then ProcessLinks(link) end
	end
end

local function ScanTradeSkill()
	if not TradeSkillFrame or not TradeSkillFrame:IsVisible() or EL.TradeSkillLock.Locked then
		return
	end
	EL.TradeSkillLock.Locked = true
	local skillLineName = GetTradeSkillLine()
	if not skillLineName then
		EL.TradeSkillLock.NeedScan = true
		return
	end
	for id = 1, GetNumTradeSkills() do
		local _, skillType = GetTradeSkillInfo(id)
		if skillType ~= "header" then
			local itemLink = GetTradeSkillItemLink(id)
			if itemLink then
				ProcessLinks(itemLink)
				for i = 1, GetTradeSkillNumReagents(id) do
					local rLink = GetTradeSkillReagentItemLink(id, i)
					if rLink then
						ProcessLinks(rLink)
					end
				end
			end
		end
	end
end

local function ScanAuction()
	local numBatch = GetNumAuctionItems("list")
	if numBatch and numBatch > 0 and AuctionFrameBrowse and AuctionFrameBrowse.page ~= EL.AuctionLastPage then
		EL.AuctionLastPage = AuctionFrameBrowse.page
		for i = 1, numBatch do
			local link = GetAuctionItemLink("list", i)
			if link then
				table.insert(EL.AuctionLinks, link)
			end
		end
	end
end

if QuestLog_UpdateQuestDetails then
	local Orig_QuestLog_UpdateQuestDetails = QuestLog_UpdateQuestDetails
	function QuestLog_UpdateQuestDetails(...)
		for i = 1, GetNumQuestLogChoices() do
			local link = GetQuestLogItemLink("choice", i)
			if link then ProcessLinks(link) end
		end
		for i = 1, GetNumQuestLogRewards() do
			local link = GetQuestLogItemLink("reward", i)
			if link then ProcessLinks(link) end
		end
		return Orig_QuestLog_UpdateQuestDetails(...)
	end
end

if SortAuctionClearSort then
	hooksecurefunc("SortAuctionClearSort", function() EL.AuctionLastPage = nil end)
end
if SortAuctionSetSort then
	hooksecurefunc("SortAuctionSetSort", function() EL.AuctionLastPage = nil end)
end

------------------------------------------------------
-- 手动本地扫描 & 服务器批量查询 (/link scan, /link get)
------------------------------------------------------

local function StartLocalScan(maxID)
	EL.FetchActive = false
	EL.ScanActive = true
	EL.ScanCursor = 1
	EL.ScanMax = maxID or MAX_SCAN_ITEM_ID
	EL.ScanFound = 0
	Print(string.format("开始扫描本地缓存 (ID 1 - %d)...", EL.ScanMax))
end

local function StartServerFetch(startID, endID)
	EL.ScanActive = false
	EL.FetchActive = true
	EL.FetchStart = startID or 1
	EL.FetchCursor = EL.FetchStart
	EL.FetchEnd = endID or MAX_SCAN_ITEM_ID
	EL.FetchFound = 0
	EL.FetchQueued = {}
	EL.FetchLastPrint = GetTime()
	Print(string.format("开始向服务器批量查询物品 (ID %d - %d)，输入 %s 可随时停止。", EL.FetchCursor, EL.FetchEnd, Hilite("/link stop")))
end

local function StopAllTasks()
	local stopped = false
	if EL.ScanActive then
		EL.ScanActive = false
		Print(string.format("已停止本地扫描，共缓存 %s 个物品。", Hilite(EL.ScanFound)))
		stopped = true
	end
	if EL.FetchActive then
		EL.FetchActive = false
		Print(string.format("已停止服务器查询，当前已收录 %s 个物品。", Hilite(EL.FetchFound)))
		stopped = true
	end
	if not stopped then
		Print("当前没有正在进行的扫描或查询任务。")
	end
end

local function StepLocalScan()
	if not EL.ScanActive then
		return
	end
	local batchEnd = math.min(EL.ScanCursor + SCAN_BATCH_SIZE - 1, EL.ScanMax)
	for id = EL.ScanCursor, batchEnd do
		if SaveCacheItem(id) then
			EL.ScanFound = EL.ScanFound + 1
		end
	end
	EL.ScanCursor = batchEnd + 1
	if EL.ScanCursor > EL.ScanMax then
		EL.ScanActive = false
		Print(string.format("本地缓存扫描完成！本次处理/收录 %s 个物品。", Hilite(EL.ScanFound)))
	end
end

local function StepServerFetch()
	if not EL.FetchActive then
		return
	end

	local now = GetTime()

	-- 检查已发出的异步查询（超过 FETCH_TIMEOUT 秒无返回视为无效/空 ID）
	local pendingCount = 0
	for qid, sentTime in pairs(EL.FetchQueued) do
		if GetItemInfo(qid) then
			if SaveCacheItem(qid) then
				EL.FetchFound = EL.FetchFound + 1
			end
			EL.FetchQueued[qid] = nil
		elseif now - sentTime >= FETCH_TIMEOUT then
			EL.FetchQueued[qid] = nil
		else
			pendingCount = pendingCount + 1
		end
	end

	if EL.FetchCursor <= EL.FetchEnd then
		local batchEnd = math.min(EL.FetchCursor + FETCH_BATCH_SIZE - 1, EL.FetchEnd)
		for id = EL.FetchCursor, batchEnd do
			if GetItemInfo(id) then
				if SaveCacheItem(id) then
					EL.FetchFound = EL.FetchFound + 1
				end
			else
				QueryServerItem(id)
				EL.FetchQueued[id] = now
				pendingCount = pendingCount + 1
			end
		end
		EL.FetchCursor = batchEnd + 1
	elseif pendingCount == 0 then
		EL.FetchActive = false
		Print(string.format("服务器批量查询完成！本次新收录 %s 个物品。", Hilite(EL.FetchFound)))
		return
	end

	if now - (EL.FetchLastPrint or 0) >= 1.0 then
		EL.FetchLastPrint = now
		local total = math.max(1, EL.FetchEnd - EL.FetchStart + 1)
		local done = math.min(total, math.max(0, EL.FetchCursor - EL.FetchStart))
		local pct = (done / total) * 100
		Print(string.format(
			"查询进度: %s / %s (%.1f%%) | 新收录: %s | 等待返回: %s",
			Hilite(done), Hilite(total), pct, Hilite(EL.FetchFound), Hilite(pendingCount)
		))
	end
end

------------------------------------------------------
-- 斜杠命令 (/link, /linkerator)
------------------------------------------------------

local function PrintLinkSearch(msg)
	local numID = tonumber(msg)
	if numID then
		local link = BuildHyperlinkFromID(numID)
		if link then
			SaveSeenItem(numID)
			Print("Item ID " .. numID .. ": " .. link)
		else
			QueryServerItem(numID)
			EL.PendingIDs[numID] = 1
			Print(string.format("本地未缓存物品 %s，已向服务器发起查询...", Hilite(numID)))
		end
		return true
	end

	local itemLink = string.match(msg, "(item:[-%d:]+)")
	if itemLink then
		local link = BuildHyperlinkFromID(itemLink)
		if link then
			SaveSeenItem(itemLink, itemLink)
			Print(itemLink .. ": " .. link)
		else
			QueryServerItem(itemLink)
			Print(itemLink .. " 本地未知，已尝试向服务器查询。")
		end
		return true
	end

	local lowerMsg = string.lower(msg)
	local foundCount = 0

	IterateAllKnownItems(function(itemID, rec)
		if not Linkerator_DB.RandomItemIDs[itemID] and rec.name then
			local lowerName = string.lower(rec.name)
			if lowerName ~= lowerMsg and string.find(lowerName, lowerMsg, 1, true) then
				local link = BuildHyperlinkFromID(rec.link or itemID) or MakeHyperlink(rec.link, rec.name, rec.rarity)
				if link then
					Print(EL.Debug and (link .. " (" .. itemID .. ")") or link)
					foundCount = foundCount + 1
				end
			end
		end
	end)

	local exactLinks = GetLinkByName(msg, true)
	if exactLinks then
		for _, aLink in ipairs(exactLinks) do
			Print(aLink)
			foundCount = foundCount + 1
		end
	end

	if foundCount > 0 then
		Print(string.format("共找到 %s 个匹配 '%s' 的链接。", Hilite(foundCount), Hilite(msg)))
	else
		Print(string.format("未在记录中找到 '%s'。输入 %s 查看帮助。", Hilite(msg), Hilite("/link help")))
	end
	return true
end

local function SlashHandler(msg)
	msg = string.gsub(msg or "", "^%s*(.-)%s*$", "%1")
	if msg == "" or msg == "help" then
		Print("命令列表 (/link 或 /linkerator):")
		Print("- " .. Hilite("<物品名称>") .. " - 搜索并输出物品链接")
		Print("- " .. Hilite("<物品ID>") .. " - 输出指定 ID 的物品链接（未缓存时自动向服务器查询并保存）")
		Print("- " .. Hilite("<item:...>") .. " - 解析完整的 item 字符串")
		Print("- " .. Hilite("scan [maxID]") .. " - 扫描本地缓存并保存 (默认 1-" .. MAX_SCAN_ITEM_ID .. ")")
		Print("- " .. Hilite("get [startID] [endID]") .. " - 向服务器批量查询物品并保存 (默认 1-" .. MAX_SCAN_ITEM_ID .. ")")
		Print("- " .. Hilite("stop") .. " - 停止正在进行的扫描或查询")
		Print("- " .. Hilite("delay <秒|reset>") .. " - 设置聊天框自动补全延迟")
		Print("- " .. Hilite("stats") .. " - 查看已记忆的物品数量")
		Print("- " .. Hilite("debug") .. " - 切换调试输出")
		return
	end

	if msg == "debug" then
		EL.Debug = not EL.Debug
		Print("调试模式: " .. (EL.Debug and Hilite("开启") or "关闭"))
		return
	end

	if msg == "stop" then
		StopAllTasks()
		return
	end

	if msg == "stats" then
		local seenCount, cacheCount, staticCount = 0, 0, 0
		for _ in pairs(Linkerator_DB.SeenItems) do seenCount = seenCount + 1 end
		for _ in pairs(Linkerator_DB.CacheItems) do cacheCount = cacheCount + 1 end
		if type(Linkerator_StaticDB) == "table" then
			for _ in pairs(Linkerator_StaticDB) do staticCount = staticCount + 1 end
		end
		Print(string.format(
			"已记忆见过: %s | 查询缓存: %s | 离线静态库: %s",
			Hilite(seenCount), Hilite(cacheCount), Hilite(staticCount)
		))
		return
	end

	if msg == "scan" or string.find(msg, "^scan%s+") then
		local maxID = tonumber(string.match(msg, "^scan%s+(%d+)"))
		StartLocalScan(maxID)
		return
	end

	if msg == "get" or string.find(msg, "^get%s+") then
		local sID, eID = string.match(msg, "^get%s+(%d+)%s+(%d+)")
		if not sID then
			sID = string.match(msg, "^get%s+(%d+)")
		end
		StartServerFetch(tonumber(sID) or 1, tonumber(eID) or MAX_SCAN_ITEM_ID)
		return
	end

	if msg == "delay" or string.find(msg, "^delay%s+") then
		local arg = string.match(msg, "^delay%s+(.+)")
		if arg == "reset" then
			EL.CompleteDelay = COMPLETE_DELAY_DEFAULT
			Linkerator_DB.CompleteDelay = EL.CompleteDelay
		elseif tonumber(arg) then
			EL.CompleteDelay = tonumber(arg)
			Linkerator_DB.CompleteDelay = EL.CompleteDelay
		end
		Print(string.format("当前自动补全延迟为 %s 秒。", Hilite(string.format("%.2f", EL.CompleteDelay))))
		return
	end

	PrintLinkSearch(msg)
end

------------------------------------------------------
-- 主框架与事件/帧更新
------------------------------------------------------

local MainFrame = CreateFrame("Frame", "LinkeratorFrame", UIParent)
MainFrame:RegisterEvent("ADDON_LOADED")
MainFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
MainFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
MainFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
MainFrame:RegisterEvent("BAG_UPDATE")
MainFrame:RegisterEvent("BANKFRAME_OPENED")
MainFrame:RegisterEvent("MERCHANT_SHOW")
MainFrame:RegisterEvent("MERCHANT_UPDATE")
MainFrame:RegisterEvent("TRADE_SKILL_SHOW")
MainFrame:RegisterEvent("TRADE_SKILL_UPDATE")
MainFrame:RegisterEvent("QUEST_COMPLETE")
MainFrame:RegisterEvent("QUEST_DETAIL")
MainFrame:RegisterEvent("QUEST_FINISHED")
MainFrame:RegisterEvent("QUEST_PROGRESS")
MainFrame:RegisterEvent("QUEST_GREETING")
MainFrame:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")

for _, evt in ipairs(ChatMessageTypes) do
	MainFrame:RegisterEvent(evt)
end

MainFrame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		InitDB()
		SLASH_LINK1 = "/linkerator"
		SLASH_LINK2 = "/link"
		SlashCmdList["LINK"] = SlashHandler
		for i = 1, #INVENTORY_SLOT_LIST do
			INVENTORY_SLOT_LIST[i].id = GetInventorySlotInfo(INVENTORY_SLOT_LIST[i].name)
		end
		Print("已加载。输入 " .. Hilite("/link help") .. " 查看命令。")
	elseif event == "PLAYER_ENTERING_WORLD" then
		ScanInventory()
		InspectUnit("player")
		self:RegisterEvent("UNIT_INVENTORY_CHANGED")
	elseif event == "PLAYER_LEAVING_WORLD" then
		self:UnregisterEvent("UNIT_INVENTORY_CHANGED")
	elseif event == "UNIT_INVENTORY_CHANGED" and arg1 == "player" then
		ScanInventory()
		InspectUnit("player")
	elseif event == "BAG_UPDATE" then
		ScanInventory()
	elseif event == "PLAYER_TARGET_CHANGED" then
		if UnitIsPlayer("target") and not UnitIsUnit("target", "player") then
			InspectUnit("target")
		end
	elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		for i = 1, GetMerchantNumItems() do
			local link = GetMerchantItemLink(i)
			if link then ProcessLinks(link) end
		end
	elseif event == "BANKFRAME_OPENED" then
		ScanBank()
	elseif event == "AUCTION_ITEM_LIST_UPDATE" then
		ScanAuction()
	elseif event == "QUEST_COMPLETE" or event == "QUEST_DETAIL" or event == "QUEST_FINISHED" or event == "QUEST_PROGRESS" or event == "QUEST_GREETING" then
		ScanQuestgiver()
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
		ScanTradeSkill()
	elseif type(arg1) == "string" then
		ProcessLinks(arg1)
	end
end)

local updateElapsed = 0
MainFrame:SetScript("OnUpdate", function(self, elapsed)
	-- 1. 轮询聊天输入框
	local editBox = GetCurrentChatEditBox()
	if editBox and editBox:IsVisible() then
		OnEditBoxTextPoll(editBox)
	elseif PopupFrame:IsVisible() or EL.PrevText ~= "" then
		ResetCompletion()
		EL.PrevText = ""
	end

	-- 2. 自动补全延迟触发
	if EL.CompleteQueued and (GetTime() - EL.CompleteQueued >= EL.CompleteDelay) then
		local box = EL.CompletionBox or editBox
		EL.CompleteQueued = nil
		if box and box:IsVisible() then
			ChatEdit_Complete(box)
		end
	end

	-- 3. 本地扫描 / 服务器批量查询步进
	if EL.ScanActive then
		StepLocalScan()
	end
	if EL.FetchActive then
		StepServerFetch()
	end

	-- 4. 单条异步查询重试 (/link <id>)
	if next(EL.PendingIDs) then
		EL.PendingTimer = EL.PendingTimer + elapsed
		if EL.PendingTimer >= PENDING_RETRY_INTERVAL then
			EL.PendingTimer = 0
			for id, attempts in pairs(EL.PendingIDs) do
				local link = BuildHyperlinkFromID(id)
				if link then
					SaveSeenItem(id)
					Print("Item ID " .. id .. ": " .. link)
					EL.PendingIDs[id] = nil
				elseif attempts >= PENDING_MAX_ATTEMPTS then
					Print(string.format("物品 %s 查询超时，服务器未返回数据。", Hilite(id)))
					EL.PendingIDs[id] = nil
				else
					QueryServerItem(id)
					EL.PendingIDs[id] = attempts + 1
				end
			end
		end
	end

	-- 5. 周期性队列处理（专业技能与拍卖行）
	updateElapsed = updateElapsed + elapsed
	if updateElapsed < UPDATE_INTERVAL then
		return
	end
	updateElapsed = 0

	if EL.TradeSkillLock.Locked then
		EL.TradeSkillLock.EventCooldown = EL.TradeSkillLock.EventCooldown + UPDATE_INTERVAL
		if EL.TradeSkillLock.EventCooldown > EL.TradeSkillLock.EventCooldownTime then
			EL.TradeSkillLock.EventCooldown = 0
			EL.TradeSkillLock.Locked = false
		end
	end
	if EL.TradeSkillLock.NeedScan then
		EL.TradeSkillLock.NeedScan = false
		ScanTradeSkill()
	end
	if #EL.AuctionLinks > 0 then
		local count = math.min(#EL.AuctionLinks, NUM_AUCTION_ITEMS_PER_PAGE or 50)
		for _ = 1, count do
			ProcessLinks(EL.AuctionLinks[1])
			table.remove(EL.AuctionLinks, 1)
		end
	end
end)
