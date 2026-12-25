-- --------------------------
-- Improved Loot Frame (Emberveil 兼容修改版)
-- By Cybeloras of Detheroc/Mal'Ganis
-- --------------------------

local LovelyLootLoaded = IsAddOnLoaded("LovelyLoot")

if not LovelyLootLoaded then
	local i = 1
	while true do
		local r = select(i, LootFrame:GetRegions())
		if not r then break end
		if r.GetText and r:GetText() == ITEMS then
			r:ClearAllPoints()
			r:SetPoint("TOP", 12, -5)
		end
		i = i + 1
	end
end

if LootButton1 then
	-- Calculate base height of the loot frame
	local p, r, x, y = "TOP", "BOTTOM", 0, -4
	local buttonHeight = LootButton1:GetHeight() + abs(y)
	local baseHeight = LootFrame:GetHeight() - (buttonHeight * (LOOTFRAME_NUMBUTTONS or 4))
	if not LovelyLootLoaded then
		baseHeight = baseHeight - 5
	end

	LootFrame.OverflowText = LootFrame:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
	local OverflowText = LootFrame.OverflowText

	OverflowText:SetPoint("TOP", LootFrame, "TOP", 0, -26)
	OverflowText:SetPoint("LEFT", LootFrame, "LEFT", 60, 0)
	OverflowText:SetPoint("RIGHT", LootFrame, "RIGHT", -8, 0)
	OverflowText:SetPoint("BOTTOM", LootFrame, "TOP", 0, -65)

	if LovelyLootLoaded then
		OverflowText:SetPoint("LEFT", LootFrame, "RIGHT", 10, 0)
		OverflowText:SetPoint("RIGHT", LootFrame, "RIGHT", -10 + LootFrame:GetWidth(), 0)
	end

	OverflowText:SetSize(1, 1)
	OverflowText:SetJustifyH("LEFT")
	OverflowText:SetJustifyV("TOP")
	OverflowText:SetText("Hit 50-mob limit! Take some, then re-loot for more.")
	OverflowText:Hide()

	local t = {}
	local function CalculateNumMobsLooted()
		-- 兼容判断：如果 Emberveil 没有实现 GetLootSourceInfo 则跳过统计
		if not GetLootSourceInfo then return 0 end

		wipe(t)

		for i = 1, GetNumLootItems() do
			for n = 1, select("#", GetLootSourceInfo(i)), 2 do
				local GUID, num = select(n, GetLootSourceInfo(i))
				if GUID then
					t[GUID] = true
				end
			end
		end

		local n = 0
		for k, v in pairs(t) do
			n = n + 1
		end

		return n
	end

	-- 核心修改：将 hooksecurefunc("LootFrame_Show", ...) 改为 HookScript("OnShow", ...)
	LootFrame:HookScript("OnShow", function(self, ...)
		local maxButtons = floor(UIParent:GetHeight() / LootButton1:GetHeight() * 0.7)
		
		local num = GetNumLootItems()

		if self.AutoLootTable then
			num = #self.AutoLootTable
		end

		self.AutoLootDelay = 0.4 + (num * 0.05)
		
		num = min(num, maxButtons)
		
		LootFrame:SetHeight(baseHeight + (num * buttonHeight))
		for i = 1, num do
			if i > (LOOTFRAME_NUMBUTTONS or 4) then
				local button = _G["LootButton"..i]
				if not button then
					button = CreateFrame(ItemButtonMixin and "ItemButton" or "Button", "LootButton"..i, LootFrame, "LootButtonTemplate", i)
				end
				LOOTFRAME_NUMBUTTONS = i
			end
			if i > 1 then
				local button = _G["LootButton"..i]
				if button then
					button:ClearAllPoints()
					button:SetPoint(p, "LootButton"..(i-1), r, x, y)
				end
			end
		end

		if CalculateNumMobsLooted() >= 50 then
			OverflowText:Show()
		else
			OverflowText:Hide()
		end
		
		-- 兼容判断：仅当全局存在 LootFrame_Update 时调用
		if LootFrame_Update then
			LootFrame_Update()
		end
	end)
else
	LootFrame.panelMaxHeight = UIParent:GetHeight() * .7
end
