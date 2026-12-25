--[[
  FastQuest.lua —— Emberveil (1.12.1 / Lua 5.1) 重构精简版（无设置表、无追踪框）
  /fq  切换自动接任务/对话（不影响队友分享的任务）
--]]

-- ============================================================================
-- 本地化字符串（保留全局定义以兼容外部引用）
-- ============================================================================
FQ_QUEST_PROGRESS  = "任务进度: ";
FQ_QUEST_COMPLETED = " (已完成)";
FQ_QUEST           = "任务";
FQ_QUEST_ACCEPTED  = "已接受！";
FQ_QUEST_ISDONE    = "已完成！";
FQ_QUEST_TURNEDIN  = "已交付！";
FQ_QUEST_ABANDONED = "已放弃！";
FQ_LOADED          = "FastQuest 已加载 (Emberveil)。";

FQ_EPA_PATTERN1 = "(.+)死亡了";
FQ_EPA_PATTERN2 = "(.+)消灭了";
FQ_EPA_PATTERN3 = "(.+)已被击杀";
FQ_EPA_PATTERN4 = "(.+)获得了";
FQ_EPA_PATTERN5 = "(.+)得到了";
FQ_EPA_PATTERN6 = "(.+)收集了";
FQ_EPA_PATTERN7 = "(.+)捡起了";

-- ============================================================================
-- 开关与状态
-- ============================================================================
local AUTO_ACCEPT = true;  -- 自动接任务（/fq 切换）
local AUTO_TURNIN = true;  -- 自动交任务
local AUTO_SKIP   = true;  -- 自动跳过只有一个选项的 NPC 对话（/fq 同步切换）

local qDoneState         = {};
local qScanned           = false;
local pendingAcceptTitle = nil;

local strfind = string.find;

local EPA_TestPatterns = {
	FQ_EPA_PATTERN1,
	FQ_EPA_PATTERN2,
	FQ_EPA_PATTERN3,
	FQ_EPA_PATTERN4,
	FQ_EPA_PATTERN5,
	FQ_EPA_PATTERN6,
	FQ_EPA_PATTERN7,
};

-- ============================================================================
-- 工具函数
-- ============================================================================
local function qOut(msg)
	if (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage and msg) then
		DEFAULT_CHAT_FRAME:AddMessage(msg);
	end
end

local function GetChatChannel()
	if (GetNumRaidMembers and GetNumRaidMembers() > 0) then
		return "RAID";
	elseif (GetNumPartyMembers and GetNumPartyMembers() > 0) then
		return "PARTY";
	end
	return "SAY";
end

local function Broadcast(msg)
	if (msg and msg ~= "") then
		SendChatMessage(msg, GetChatChannel());
	end
end

local function AnnounceQuest(qTitle, suffix)
	if (qTitle and qTitle ~= "") then
		Broadcast(FQ_QUEST .. " [" .. qTitle .. "] " .. suffix);
	end
end

local function CheckAndBroadcastPatterns(message)
	if (not message) then
		return;
	end
	for _, pattern in ipairs(EPA_TestPatterns) do
		if (strfind(message, pattern)) then
			Broadcast(message .. "  ");
			break;
		end
	end
end

-- 一次扫描构建已完成任务标题集合（仅认 isComplete == 1）
local function BuildCompleteQuestSet()
	local done = {};
	local numEntries = GetNumQuestLogEntries();
	for i = 1, numEntries do
		local qTitle, _, _, isHeader, _, isComplete = GetQuestLogTitle(i);
		if (qTitle and not isHeader and isComplete == 1) then
			done[qTitle] = true;
		end
	end
	return done;
end

-- 提取多返回值中的字符串（Lua 5.1）
local function ExtractTitles(...)
	local list = {};
	local n = select("#", ...);
	for i = 1, n do
		local v = select(i, ...);
		if (type(v) == "string") then
			list[#list + 1] = v;
		end
	end
	return list;
end

-- ============================================================================
-- 核心任务逻辑
-- ============================================================================
local function CheckQuestDone()
	local numEntries = GetNumQuestLogEntries();
	if (numEntries == 0) then
		return;
	end

	local silent = not qScanned;
	qScanned = true;

	local seen = {};
	for i = 1, numEntries do
		local qTitle, _, _, isHeader, _, isComplete = GetQuestLogTitle(i);
		if (qTitle and not isHeader) then
			seen[qTitle] = true;
			if (GetNumQuestLeaderBoards(i) > 0) then
				if (isComplete == 1) then
					if (not qDoneState[qTitle]) then
						qDoneState[qTitle] = true;
						if (not silent) then
							if (UIErrorsFrame and UIErrorsFrame.AddMessage) then
								UIErrorsFrame:AddMessage("|cff00ffff" .. qTitle .. FQ_QUEST_COMPLETED, 1.0, 1.0, 1.0, 1.0, 2);
							end
							AnnounceQuest(qTitle, FQ_QUEST_ISDONE);
						end
					end
				else
					qDoneState[qTitle] = false;
				end
			end
		end
	end

	-- 确认待接任务确实进入任务日志后再通告
	if (pendingAcceptTitle and seen[pendingAcceptTitle]) then
		AnnounceQuest(pendingAcceptTitle, FQ_QUEST_ACCEPTED);
		pendingAcceptTitle = nil;
	end

	-- 清理已离开任务日志的旧状态（避免可重复任务不再提示完成）
	for qTitle in pairs(qDoneState) do
		if (not seen[qTitle]) then
			qDoneState[qTitle] = nil;
		end
	end
end

-- 带对话选项的 NPC（本页无任务且只有 1 个选项时才自动跳过）
local function HandleGossipShow()
	local active = ExtractTitles(GetGossipActiveQuests());
	local avail  = ExtractTitles(GetGossipAvailableQuests());
	local hasQuest = (#active > 0) or (#avail > 0);

	if (AUTO_SKIP and not hasQuest) then
		local opts = { GetGossipOptions() };
		local n = #opts;
		if (n == 2) then
			SelectGossipOption(1);
			return;
		elseif (n > 2) then
			return;
		end
	end

	if (AUTO_TURNIN and #active > 0) then
		local done = BuildCompleteQuestSet();
		for i, title in ipairs(active) do
			if (done[title]) then
				SelectGossipActiveQuest(i);
				return;
			end
		end
	end

	if (AUTO_ACCEPT and #avail > 0) then
		SelectGossipAvailableQuest(1);
	end
end

-- 纯任务 NPC
local function HandleQuestGreeting()
	if (AUTO_TURNIN) then
		local numActive = GetNumActiveQuests();
		if (numActive > 0) then
			local done = BuildCompleteQuestSet();
			for i = 1, numActive do
				if (done[GetActiveTitle(i)]) then
					SelectActiveQuest(i);
					return;
				end
			end
		end
	end

	if (AUTO_ACCEPT and GetNumAvailableQuests() > 0) then
		SelectAvailableQuest(1);
	end
end

-- ============================================================================
-- 交接 / 放弃任务钩子（自动与手动操作均触发通告）
-- ============================================================================
if (AcceptQuest) then
	local orig_AcceptQuest = AcceptQuest;
	AcceptQuest = function()
		local qTitle = GetTitleText and GetTitleText();
		if (qTitle and qTitle ~= "") then
			pendingAcceptTitle = qTitle;
		end
		return orig_AcceptQuest();
	end;
end

if (GetQuestReward) then
	local orig_GetQuestReward = GetQuestReward;
	GetQuestReward = function(choice)
		local qTitle = GetTitleText and GetTitleText();
		local ret = orig_GetQuestReward(choice);
		if (qTitle and qTitle ~= "") then
			qDoneState[qTitle] = nil;
			AnnounceQuest(qTitle, FQ_QUEST_TURNEDIN);
		end
		return ret;
	end;
end

if (AbandonQuest) then
	local orig_AbandonQuest = AbandonQuest;
	AbandonQuest = function()
		local qTitle = GetAbandonQuestName and GetAbandonQuestName();
		local ret = orig_AbandonQuest();
		if (qTitle and qTitle ~= "") then
			qDoneState[qTitle] = nil;
			AnnounceQuest(qTitle, FQ_QUEST_ABANDONED);
		end
		return ret;
	end;
end

-- ============================================================================
-- 事件分发表
-- ============================================================================
local EventHandlers = {
	-- 队友分享的任务：永远接受
	QUEST_ACCEPT_CONFIRM = function(sharer, qTitle)
		if (qTitle and qTitle ~= "") then
			pendingAcceptTitle = qTitle;
		end
		ConfirmAcceptQuest();
		if (StaticPopup_Hide) then
			StaticPopup_Hide("QUEST_ACCEPT");
		end
	end,

	GOSSIP_SHOW = function()
		HandleGossipShow();
	end,

	QUEST_GREETING = function()
		HandleQuestGreeting();
	end,

	-- 任务发布者是玩家（队友分享）时永远接受；NPC 的任务才受开关控制
	QUEST_DETAIL = function()
		if (AUTO_ACCEPT or (UnitExists("npc") and UnitIsPlayer("npc"))) then
			AcceptQuest();
		end
	end,

	QUEST_PROGRESS = function()
		if (AUTO_TURNIN and IsQuestCompletable()) then
			CompleteQuest();
		end
	end,

	QUEST_COMPLETE = function()
		if (AUTO_TURNIN and GetNumQuestChoices() == 0) then
			local choice = (QuestFrameRewardPanel and QuestFrameRewardPanel.itemChoice) or 1;
			GetQuestReward(choice);
		end
	end,

	UI_INFO_MESSAGE = function(message)
		if (not message) then
			return;
		end
		-- 同时兼容全角冒号和半角冒号
		if (strfind(message, "[:：]%s*[-%d]+%s*/%s*[-%d]+%s*$")) then
			Broadcast(FQ_QUEST_PROGRESS .. message);
		else
			CheckAndBroadcastPatterns(message);
		end
	end,

	QUEST_LOG_UPDATE = function()
		CheckQuestDone();
	end,

	CHAT_MSG_SYSTEM = function(message)
		CheckAndBroadcastPatterns(message);
	end,
};

-- ============================================================================
-- 帧与事件注册
-- ============================================================================
local FastQuestFrame = CreateFrame("Frame", "FastQuestFrame", UIParent);
FastQuestFrame:Hide();

for eventName in pairs(EventHandlers) do
	FastQuestFrame:RegisterEvent(eventName);
end

FastQuestFrame:SetScript("OnEvent", function(self, evt, a1, a2)
	if (type(self) ~= "table") then
		evt = getglobal("event");
		a1  = getglobal("arg1");
		a2  = getglobal("arg2");
	end
	local handler = evt and EventHandlers[evt];
	if (handler) then
		handler(a1, a2);
	end
end);

-- ============================================================================
-- /fq 斜杠命令（功能保持不变）
-- ============================================================================
SLASH_FASTQUEST1 = "/fq";
SlashCmdList["FASTQUEST"] = function(msg)
	AUTO_ACCEPT = not AUTO_ACCEPT;
	AUTO_SKIP   = not AUTO_SKIP;
	if (AUTO_ACCEPT) then
		qOut("FastQuest：自动接任务/对话 |cff00ff00已开启|r");
	else
		qOut("FastQuest：自动接任务/对话 |cffff0000已关闭|r");
	end
end;

qOut(FQ_LOADED);
