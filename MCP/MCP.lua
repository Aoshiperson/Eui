-- MCP - Master Control Program

local MAX_ADDONS = 20;
local LINE_HEIGHT = 16;
local MOUSEWHEEL_LINES = 3;
local DEFAULT_TOOLTIP_COLOR = { r = 1.0, g = 0.82, b = 0 };
local entries = {};

local ADDON_STATUS = {
	LOADED = "已加载",
	DISABLED = "已禁用",
	DEP_DISABLED = "依赖已禁用",
	MISSING = "缺失",
	INCOMPATIBLE = "版本不兼容",
	INTERFACE_VERSION = "版本过期",
	BANNED = "已被禁用",
	CORRUPT = "文件损坏",
	DEMAND_LOADED = "按需加载",
};

UIPanelWindows["MCP_AddonList"] = { area = "center", pushable = 1, whileDead = 1 };
StaticPopupDialogs["MCP_RELOADUI"] = {
	text = "是否重新加载界面?",
	button1 = ACCEPT,
	button2 = CANCEL,
	OnAccept = function()
		ReloadUI();
	end,
	timeout = 0,
	hideOnEscape = 1,
};

local frame = CreateFrame("Frame", "MCP_AddonList", UIParent);
frame:Hide();
frame:SetToplevel(true);
frame:EnableMouse(true);
frame:SetMovable(true);
frame:SetWidth(640);
frame:SetHeight(512);
frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0);
frame:SetHitRectInsets(0, 44, 0, 13);

local function AddBgTex(path, w, h, point, x, y)
	local tex = frame:CreateTexture(nil, "BACKGROUND");
	tex:SetTexture(path);
	tex:SetWidth(w);
	tex:SetHeight(h);
	tex:SetPoint(point, frame, point, x or 0, y or 0);
end

AddBgTex("Interface\\HelpFrame\\HelpFrame-TopLeft", 256, 256, "TOPLEFT");
AddBgTex("Interface\\HelpFrame\\HelpFrame-Top", 256, 256, "TOPLEFT", 256, 0);
AddBgTex("Interface\\HelpFrame\\HelpFrame-TopRight", 128, 256, "TOPRIGHT");
AddBgTex("Interface\\HelpFrame\\HelpFrame-BotLeft", 256, 256, "BOTTOMLEFT");
AddBgTex("Interface\\HelpFrame\\HelpFrame-Bottom", 256, 256, "BOTTOMLEFT", 256, 0);
AddBgTex("Interface\\HelpFrame\\HelpFrame-BotRight", 128, 256, "BOTTOMRIGHT");

local header = frame:CreateTexture("MCP_AddonListHeader", "ARTWORK");
header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header");
header:SetWidth(536);
header:SetHeight(64);
header:SetPoint("TOP", frame, "TOP", -12, 12);

local headerTitle = frame:CreateFontString("MCP_AddonListHeaderTitle", "ARTWORK", "GameFontNormal");
headerTitle:SetPoint("TOP", header, "TOP", 0, -14);
headerTitle:SetText("Master Control Program");

local closeBtn = CreateFrame("Button", "MCP_AddonListCloseButton", frame, "UIPanelCloseButton");
closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -42, -3);
closeBtn:SetScript("OnClick", function()
	HideUIPanel(frame);
end);

local scrollFrame = CreateFrame("ScrollFrame", "MCP_AddonList_ScrollFrame", frame, "FauxScrollFrameTemplate");
scrollFrame:SetWidth(510);
scrollFrame:SetHeight(410);
scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 49, -53);

local scrollBar = getglobal(scrollFrame:GetName().."ScrollBar");

local scrollTop = scrollFrame:CreateTexture("MCP_AddonList_ScrollFrameTop", "BACKGROUND");
scrollTop:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-ScrollBar");
scrollTop:SetWidth(31);
scrollTop:SetHeight(256);
scrollTop:SetPoint("TOPLEFT", scrollFrame, "TOPRIGHT", -2, 5);
scrollTop:SetTexCoord(0, 0.484375, 0, 1.0);

local scrollBottom = scrollFrame:CreateTexture("MCP_AddonList_ScrollFrameBottom", "BACKGROUND");
scrollBottom:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-ScrollBar");
scrollBottom:SetWidth(31);
scrollBottom:SetHeight(106);
scrollBottom:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMRIGHT", -2, -2);
scrollBottom:SetTexCoord(0.515625, 1.0, 0, 0.4140625);

local scrollMiddle = scrollFrame:CreateTexture("MCP_AddonList_ScrollFrameMiddle", "BACKGROUND");
scrollMiddle:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-ScrollBar");
scrollMiddle:SetWidth(31);
scrollMiddle:SetPoint("TOP", scrollTop, "BOTTOM", 0, 0);
scrollMiddle:SetPoint("BOTTOM", scrollBottom, "TOP", 0, 0);
scrollMiddle:SetTexCoord(0, 0.484375, 0.75, 1.0);

local RefreshList;

local function IsSelfAddon(name, title)
	return name == "MCP" or title == "Master Control Program";
end

local function SetAddonEnabled(index, enabled)
	if (enabled) then
		EnableAddOn(index);
	else
		DisableAddOn(index);
	end
	RefreshList();
end

local function LoadAddonNow(index)
	LoadAddOn(index);
	RefreshList();
end

local function SetAllAddOns(enable)
	local player = UnitName("player");
	local numAddons = GetNumAddOns();
	for i = 1, numAddons do
		local name, title = GetAddOnInfo(i);
		local enabled = (GetAddOnEnableState(player, i) or 0) ~= 0;
		if (enable and not enabled) then
			EnableAddOn(i);
		elseif (not enable and enabled and not IsSelfAddon(name, title)) then
			DisableAddOn(i);
		end
	end
	RefreshList();
end

local function ShowTooltip(index, owner)
	if (not index) then
		return;
	end

	local name, title, notes = GetAddOnInfo(index);
	local color = NORMAL_FONT_COLOR or DEFAULT_TOOLTIP_COLOR;

	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT");
	if (title) then
		GameTooltip:AddLine(title, 1, 1, 1, 1);
	elseif (name) then
		GameTooltip:AddLine(name, 0.85, 0.85, 0.85, 1);
	end

	if (notes and notes ~= "") then
		GameTooltip:AddLine(notes, color.r, color.g, color.b, 1);
	else
		GameTooltip:AddLine("无可用信息。", color.r, color.g, color.b, 1);
	end

	GameTooltip:Show();
end

local function GetEntry(i)
	local entry = entries[i];
	if (entry) then
		return entry;
	end

	local name = "MCP_AddonListEntry"..i;
	entry = CreateFrame("Button", name, frame);
	entry:SetWidth(520);
	entry:SetHeight(16);
	entry:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD");
	if (i == 1) then
		entry:SetPoint("TOPLEFT", frame, "TOPLEFT", 37, -62);
	else
		entry:SetPoint("TOP", entries[i - 1], "BOTTOM", 0, -4);
	end

	local checkbox = CreateFrame("CheckButton", name.."Enabled", entry, "OptionsCheckButtonTemplate");
	checkbox:SetWidth(24);
	checkbox:SetHeight(24);
	checkbox:SetPoint("LEFT", entry, "LEFT", 9, 0);
	checkbox:SetScript("OnClick", function(self)
		SetAddonEnabled(self:GetParent().addon, self:GetChecked());
	end);
	entry.checkbox = checkbox;

	local titleText = entry:CreateFontString(name.."Title", "BACKGROUND", "SystemFont");
	titleText:SetWidth(200);
	titleText:SetHeight(12);
	titleText:SetJustifyH("LEFT");
	titleText:SetPoint("LEFT", entry, "LEFT", 42, 0);
	entry.titleText = titleText;

	local status = entry:CreateFontString(name.."Status", "BACKGROUND", "GameFontNormalSmall");
	status:SetWidth(120);
	status:SetHeight(12);
	status:SetJustifyH("LEFT");
	status:SetPoint("LEFT", titleText, "RIGHT", 30, 0);
	entry.status = status;

	local loadnow = CreateFrame("Button", name.."LoadNow", entry, "UIPanelButtonTemplate");
	loadnow:SetWidth(80);
	loadnow:SetHeight(16);
	loadnow:SetPoint("LEFT", status, "RIGHT", 2, 0);
	loadnow:SetText("加载");
	loadnow:SetScript("OnClick", function(self)
		LoadAddonNow(self:GetParent().addon);
	end);
	entry.loadnow = loadnow;

	entry:SetScript("OnEnter", function(self)
		ShowTooltip(self.addon, self);
	end);
	entry:SetScript("OnLeave", function()
		GameTooltip:Hide();
	end);

	entries[i] = entry;
	return entry;
end

RefreshList = function()
	local player = UnitName("player");
	local numAddons = GetNumAddOns();
	FauxScrollFrame_Update(scrollFrame, numAddons, MAX_ADDONS, LINE_HEIGHT);
	local offset = FauxScrollFrame_GetOffset(scrollFrame);

	for i = 1, MAX_ADDONS do
		local entry = GetEntry(i);
		local addonIdx = offset + i;
		if (addonIdx > numAddons) then
			entry:Hide();
			entry.addon = nil;
		else
			entry:Show();
			entry.addon = addonIdx;

			local name, title, _, _, loadable, reason = GetAddOnInfo(addonIdx);
			if (name) then
				local enabled = (GetAddOnEnableState(player, addonIdx) or 0) ~= 0;
				local loaded = IsAddOnLoaded(name);
				local ondemand = IsAddOnLoadOnDemand(name);

				if (loadable) then
					entry.titleText:SetTextColor(1, 0.78, 0);
				elseif (enabled and reason ~= "DEP_DISABLED") then
					entry.titleText:SetTextColor(1, 0.1, 0.1);
				else
					entry.titleText:SetTextColor(0.5, 0.5, 0.5);
				end

				entry.titleText:SetText(title or name);

				if (IsSelfAddon(name, title)) then
					entry.checkbox:Hide();
				else
					entry.checkbox:Show();
					entry.checkbox:SetChecked(enabled);
				end

				if (reason) then
					entry.status:SetText(ADDON_STATUS[reason] or getglobal("ADDON_"..reason) or reason);
				elseif (loaded) then
					entry.status:SetText(ADDON_STATUS.LOADED);
				elseif (ondemand) then
					entry.status:SetText("按需加载。");
				else
					entry.status:SetText("");
				end

				if (not loaded and enabled and ondemand) then
					entry.loadnow:Show();
				else
					entry.loadnow:Hide();
				end
			else
				entry.titleText:SetText("");
				entry.checkbox:Hide();
				entry.status:SetText("");
				entry.loadnow:Hide();
			end
		end
	end
end

local function CreateTopButton(name, text, point, x, y, onClick)
	local btn = CreateFrame("Button", name, frame, "UIPanelButtonTemplate");
	btn:SetWidth(160);
	btn:SetHeight(25);
	btn:SetPoint(point, frame, point, x, y);
	btn:SetText(text);
	btn:SetScript("OnClick", onClick);
end

CreateTopButton("MCP_AddonList_ReloadUI", "重新加载界面", "TOPLEFT", 14, -25, function()
	StaticPopup_Show("MCP_RELOADUI");
end);
CreateTopButton("MCP_AddonList_EnableAll", "全部启用", "TOPRIGHT", -70, -25, function()
	SetAllAddOns(true);
end);
CreateTopButton("MCP_AddonList_DisableAll", "全部禁用", "TOPRIGHT", -225, -25, function()
	SetAllAddOns(false);
end);

scrollFrame:SetScript("OnVerticalScroll", function()
	FauxScrollFrame_OnVerticalScroll(LINE_HEIGHT, RefreshList);
end);
scrollFrame:SetScript("OnMouseWheel", function(_, delta)
	if (not scrollBar or not scrollBar:IsShown() or not delta) then
		return;
	end
	local distance = LINE_HEIGHT * MOUSEWHEEL_LINES;
	local minVal, maxVal = scrollBar:GetMinMaxValues();
	local current = scrollBar:GetValue();

	if (delta > 0) then
		scrollBar:SetValue(math.max(minVal, current - distance));
	elseif (delta < 0) then
		scrollBar:SetValue(math.min(maxVal, current + distance));
	end
end);

frame:SetScript("OnShow", RefreshList);
frame:SetScript("OnHide", function(self) self:StopMovingOrSizing(); end);
frame:SetScript("OnMouseDown", function(self) self:StartMoving(); end);
frame:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing(); end);

if (GameMenuFrame and GameMenuButtonMacros) then
	local menuBtn = CreateFrame("Button", "GameMenuButtonAddOns", GameMenuFrame, "GameMenuButtonTemplate");
	menuBtn:SetText("插件");
	menuBtn:SetPoint("TOP", GameMenuButtonMacros, "BOTTOM", 0, -1);
	if (GameMenuButtonLogout) then
		GameMenuButtonLogout:SetPoint("TOP", menuBtn, "BOTTOM", 0, -1);
	end
	GameMenuFrame:SetHeight(GameMenuFrame:GetHeight() + 25);
	menuBtn:SetScript("OnClick", function()
		PlaySound("igMainMenuOption");
		HideUIPanel(GameMenuFrame);
		ShowUIPanel(frame);
	end);
end

SlashCmdList["MCPSLASHCMD"] = function()
	ShowUIPanel(frame);
end;
SLASH_MCPSLASHCMD1 = "/mcp";
