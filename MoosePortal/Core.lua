MoosePortal = MoosePortal or {}
local MP = MoosePortal
local L = MP.L

-- Constants
MP.LIST_TYPES = {
    BLOCK = 1,
    ALLOW = 2,
}

MP.ENTRY_TYPES = {
    PLAYER = 1,
    GUILD = 2,
    REALM = 3,
}

MP.SUPPORTED_CHANNELS = {
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_RAID",
    "CHAT_MSG_CHANNEL",
}

-- Lua 5.1 / WoW 1.12 helpers
local function wipe(t)
    for k in pairs(t) do
        t[k] = nil
    end
    return t
end

local function trim(s)
    if type(s) ~= "string" then return "" end
    return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function shortPlayerName(name)
    if type(name) ~= "string" then return "" end
    return (string.gsub(name, "%-.*$", ""))
end

local function getPlayerRealm(name)
    if type(name) == "string" then
        local _, _, r = string.find(name, "%-(.+)$")
        if r and r ~= "" then
            return r
        end
    end
    return GetRealmName() or ""
end

local function mergeDefaults(dst, src)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            mergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

-- ============================================================================
-- 硬编码预设关键词配置（纯内存模式，每次登录/重载界面都会直接按此表初始化）
-- 可在分发或加载插件前直接修改、增删此表中的规则；界面中的修改仅在当前会话生效。
-- ============================================================================
local PRESET_KEYWORDS = {
    -- 预设 1：密语回复 "1" 自动组队（5 人小队）
    {
        active = true,                  -- 是否默认启用该规则（true=启用，false=停用）
        name = "1",                     -- 触发关键词内容（同时作为默认规则名称）
        caseSensitive = false,          -- 是否区分大小写（false=不区分）
        fullMatch = false,               -- 是否要求整条消息完全匹配关键词（false=包含即触发）
        plainMatch = true,              -- 是否纯文本匹配（true=禁用 Lua 正则/模式匹配，false=启用模式匹配）
        friendsOnly = false,            -- 是否仅限好友列表中的玩家触发（true=仅好友，false=所有人）
        maxGroupSize = 5,               -- 最大队伍人数上限（超过该人数后不再发送邀请，范围 2~40）
        convertGroupToRaid = false,     -- 满 5 人时是否自动转为团队（false=不自动转团，true=自动转团）
        inviteThrottleTime = 10,        -- 同一玩家触发该规则的冷却时间（单位：秒）
        channels = {                    -- 监听的聊天频道（true=监听，未写或 false=不监听）
            CHAT_MSG_WHISPER = true,    -- 密语频道（可用频道：WHISPER/SAY/YELL/GUILD/PARTY/RAID/CHANNEL）
        },
        listType = MP.LIST_TYPES.BLOCK, -- 名单过滤模式：BLOCK(黑名单，屏蔽列表内目标) / ALLOW(白名单，仅允许列表内目标)
        list = {},                      -- 过滤名单条目（格式：{ ["角色名"] = MP.ENTRY_TYPES.PLAYER, ... }，支持 PLAYER/GUILD/REALM）
    },
    -- 预设 2：密语或公会频道回复 "inv" 自动邀请（默认关闭，可在界面中手动开启）
    {
        active = false,                 -- 默认关闭，需在插件界面中勾选启用
        name = "inv",                   -- 触发关键词 "inv"
        caseSensitive = false,          -- 不区分大小写（"INV"、"Inv" 均可触发）
        fullMatch = true,               -- 整条消息完全匹配
        plainMatch = true,              -- 纯文本匹配
        friendsOnly = false,            -- 不限好友，所有符合过滤条件的玩家均可触发
        maxGroupSize = 40,              -- 最大人数上限 40（团队规模）
        convertGroupToRaid = false,     -- 不自动转为团队（如需满 5 人自动转团可改为 true）
        inviteThrottleTime = 10,        -- 冷却时间 10 秒
        channels = {
            CHAT_MSG_WHISPER = true,    -- 监听密语频道
            CHAT_MSG_GUILD = true,      -- 监听公会频道
        },
        listType = MP.LIST_TYPES.BLOCK, -- 默认黑名单模式（名单为空即不屏蔽任何人）
        list = {},
        -- 可选动作字段（默认仅开启 doInvite = true，其余均为 false）：
        -- doInvite = true,             -- 发送组队邀请
        -- doGuildInvite = false,       -- 邀请加入公会（需有公会邀请权限）
        -- doPromoteAssist = false,     -- 提升为团队助理(A)（需为团长且对方在团内）
        -- doPromoteLeader = false,     -- 移交队长/团长（强烈建议配合 friendsOnly 或白名单使用）
        -- doPlaySound = false,         -- 播放提示音提醒
        -- doReply = false,             -- 密语自动回复
        -- replyMessage = "",           -- 自动回复内容
        -- onMatch = function(sender, msg, event, data) end, -- 进阶自定义 Lua 回调（仅硬编码可用）
    },
    -- 预设 3：队伍里有人说 "给我队长" 或 "队长给我" 时自动移交队长
    {
        active = true,                  -- 默认启用
        name = "给我队长/队长给我",     -- 用 "/" 分隔多个关键词，任意命中一个即触发
        caseSensitive = false,
        fullMatch = true,               -- 完全匹配，避免聊天讨论提到时误触
        plainMatch = true,
        friendsOnly = false,            -- 如需更安全可改为 true 或配合白名单 list 使用
        maxGroupSize = 40,
        convertGroupToRaid = false,
        inviteThrottleTime = 10,
        channels = {
            CHAT_MSG_PARTY = true,      -- 监听队伍频道
            -- CHAT_MSG_RAID = true,    -- 如需在团队里也能移交团长，取消此行注释
        },
        listType = MP.LIST_TYPES.BLOCK,
        list = {},
        doInvite = false,               -- 不发送组队邀请
        doPromoteLeader = true,         -- 移交队长
    },
    -- 预设 4：公共频道公会邀请
    {
        active = true,                 -- 默认关闭，需在插件界面中勾选启用
        name = "公会/入会/加我入会/拉我入会",                   -- 触发关键词 "inv"
        caseSensitive = false,          -- 不区分大小写（"INV"、"Inv" 均可触发）
        fullMatch = false,               -- 整条消息完全匹配
        plainMatch = false,              -- 纯文本匹配
        friendsOnly = false,            -- 不限好友，所有符合过滤条件的玩家均可触发
        maxGroupSize = 40,              -- 最大人数上限 40（团队规模）
        convertGroupToRaid = false,     -- 不自动转为团队（如需满 5 人自动转团可改为 true）
        inviteThrottleTime = 10,        -- 冷却时间 10 秒
        channels = {
            CHAT_MSG_WHISPER = false,    -- 密语频道（可用频道：WHISPER/SAY/YELL/GUILD/PARTY/RAID/CHANNEL）
            CHAT_MSG_SAY = true,
            CHAT_MSG_YELL = true,
            CHAT_MSG_CHANNEL = true,
        },
        listType = MP.LIST_TYPES.BLOCK, -- 默认黑名单模式（名单为空即不屏蔽任何人）
        list = {},
        -- 可选动作字段（默认仅开启 doInvite = true，其余均为 false）：
            doInvite = false,             -- 发送组队邀请
            doGuildInvite = true,       -- 邀请加入公会（需有公会邀请权限）
        -- doPromoteAssist = false,     -- 提升为团队助理(A)（需为团长且对方在团内）
        -- doPromoteLeader = false,     -- 移交队长/团长（强烈建议配合 friendsOnly 或白名单使用）
        -- doPlaySound = false,         -- 播放提示音提醒
        -- doReply = false,             -- 密语自动回复
        -- replyMessage = "",           -- 自动回复内容
        -- onMatch = function(sender, msg, event, data) end, -- 进阶自定义 Lua 回调（仅硬编码可用）
    },
}

local DEFAULTS = {
    checkDelay = 0.8,
    keywords = {},
    guildCache = {},
    autoAccept = {
        invite = true,
        inviteFriendsOnly = false,
        inviteGuildOnly = false,
        summon = true,
        summonOutOfCombat = true,
        resurrect = true,
        resurrectOutOfCombat = true,
    },
}

local KEYWORD_DEFAULTS = {
    active = true,
    name = "",
    keyword = "",
    caseSensitive = false,
    fullMatch = true,
    plainMatch = true,
    friendsOnly = false,
    maxGroupSize = 40,
    convertGroupToRaid = false,
    inviteThrottleTime = 10,
    statusProtection = {
        AFK = {
            blockInvites = false,
            sendMessage = false,
            returnMessage = L["DEFAULT_AFK_MSG"],
        },
        DND = {
            blockInvites = false,
            sendMessage = false,
            returnMessage = L["DEFAULT_DND_MSG"],
        },
    },
    doInvite = true,
    doGuildInvite = false,
    doPromoteAssist = false,
    doPromoteLeader = false,
    doPlaySound = false,
    doReply = false,
    replyMessage = "",
    onMatch = nil,
    showInviteBlockMessage = false,
    customBlockMessage = "",
    listType = MP.LIST_TYPES.BLOCK,
    list = {},
    channels = {
        CHAT_MSG_WHISPER = true,
        CHAT_MSG_SAY = false,
        CHAT_MSG_YELL = false,
        CHAT_MSG_GUILD = false,
        CHAT_MSG_CHANNEL = false,
    },
}

-- State
MP.isAFK = false
MP.isDND = false
MP.throttle = {}
MP.timers = {}
MP.registeredChannels = {}

function MP:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff209f9b[MoosePortal]|r " .. tostring(msg))
    end
end

function MP:Printf(fmt, ...)
    self:Print(string.format(fmt, ...))
end

-- Main Frame & Lightweight OnUpdate Timer
local frame = CreateFrame("Frame", "MoosePortalFrame")
MP.frame = frame

local function OnUpdateHandler(self, el)
    local now = GetTime()
    local hasPending = false

    for i = #MP.timers, 1, -1 do
        local t = MP.timers[i]
        if now >= t.runAt then
            table.remove(MP.timers, i)
            t.func(unpack(t.args))
        else
            hasPending = true
        end
    end

    if not hasPending and #MP.timers == 0 then
        frame:SetScript("OnUpdate", nil)
    end
end

function MP:ScheduleTimer(delay, func, ...)
    table.insert(self.timers, {
        runAt = GetTime() + (delay or 0.1),
        func = func,
        args = { ... },
    })
    frame:SetScript("OnUpdate", OnUpdateHandler)
end

-- Event Registration
function MP:RegisterAllChannels()
    for ch in pairs(self.registeredChannels) do
        frame:UnregisterEvent(ch)
    end
    wipe(self.registeredChannels)

    if not self.db then return end

    for _, data in pairs(self.db.keywords) do
        if data.active and type(data.channels) == "table" then
            for ch, enabled in pairs(data.channels) do
                if enabled and not self.registeredChannels[ch] then
                    frame:RegisterEvent(ch)
                    self.registeredChannels[ch] = true
                end
            end
        end
    end
end

-- 1.12 Group, Friend & Invite Helpers
function MP:IsFriend(playerName)
    local target = shortPlayerName(playerName)
    if target == "" then return false end
    local numFriends = GetNumFriends() or 0
    for i = 1, numFriends do
        local name = GetFriendInfo(i)
        if name and shortPlayerName(name) == target then
            return true
        end
    end
    return false
end

function MP:IsGuildMember(playerName)
    local target = shortPlayerName(playerName)
    if target == "" or not IsInGuild() then return false end
    local numMembers = GetNumGuildMembers(true) or 0
    for i = 1, numMembers do
        local name = GetGuildRosterInfo(i)
        if name and shortPlayerName(name) == target then
            return true
        end
    end
    if self.db and self.db.guildCache and self.db.guildCache[target] then
        local myGuild = GetGuildInfo("player")
        if myGuild and self.db.guildCache[target] == myGuild then
            return true
        end
    end
    return false
end

function MP:GetGroupSize()
    local raid = GetNumRaidMembers()
    if raid and raid > 0 then
        return raid
    end
    local party = GetNumPartyMembers()
    if party and party > 0 then
        return party + 1
    end
    return 1
end

function MP:CanInvite()
    local raid = GetNumRaidMembers()
    if raid and raid > 0 then
        return IsRaidLeader() or IsRaidOfficer()
    end
    local party = GetNumPartyMembers()
    if party and party > 0 then
        return IsPartyLeader()
    end
    return true
end

function MP:EnsureRaidIfNeeded(targetName, data)
    local raid = GetNumRaidMembers()
    local party = GetNumPartyMembers()
    if (not raid or raid == 0) and party and party >= 4 then
        if data.convertGroupToRaid then
            ConvertToRaid()
            return true
        else
            self:Printf(L["MAX_PARTY_REACHED"], targetName)
            return false
        end
    end
    return true
end

function MP:IsInCurrentGroup(playerName)
    local target = shortPlayerName(playerName)
    if target == "" then return false end
    local raid = GetNumRaidMembers()
    if raid and raid > 0 then
        for i = 1, raid do
            local name = GetRaidRosterInfo(i)
            if name and shortPlayerName(name) == target then
                return true
            end
        end
    else
        local party = GetNumPartyMembers()
        if party and party > 0 then
            for i = 1, party do
                local name = UnitName("party" .. i)
                if name and shortPlayerName(name) == target then
                    return true
                end
            end
        end
    end
    return false
end

function MP:IsCurrentLeader()
    local raid = GetNumRaidMembers()
    if raid and raid > 0 then
        return IsRaidLeader() and true or false
    end
    local party = GetNumPartyMembers()
    if party and party > 0 then
        return IsPartyLeader() and true or false
    end
    return false
end

function MP:InvitePlayer(rawName, kwId, data)
    local name = shortPlayerName(rawName)
    if name == "" or name == UnitName("player") then
        return false
    end

    if self:GetGroupSize() >= (data.maxGroupSize or 40) then
        return false
    end

    local sp = data.statusProtection
    if sp then
        if self.isAFK and sp.AFK and sp.AFK.blockInvites then
            if sp.AFK.sendMessage and sp.AFK.returnMessage and sp.AFK.returnMessage ~= "" then
                SendChatMessage(sp.AFK.returnMessage, "WHISPER", nil, name)
            end
            return false
        end
        if self.isDND and sp.DND and sp.DND.blockInvites then
            if sp.DND.sendMessage and sp.DND.returnMessage and sp.DND.returnMessage ~= "" then
                SendChatMessage(sp.DND.returnMessage, "WHISPER", nil, name)
            end
            return false
        end
    end

    if not self:CanInvite() then
        return false
    end

    if not self:EnsureRaidIfNeeded(name, data) then
        return false
    end

    InviteByName(name)
    return true
end

function MP:ExecuteActions(id, sender, data, msg, event)
    local name = shortPlayerName(sender)
    if name == "" or name == UnitName("player") then
        return
    end

    local now = GetTime()
    local cooldown = tonumber(data.inviteThrottleTime) or 10
    local throttleKey = tostring(id) .. ":" .. name
    if (self.throttle[throttleKey] or 0) > now then
        return
    end
    self.throttle[throttleKey] = now + cooldown

    -- 1. 组队邀请
    if data.doInvite then
        self:InvitePlayer(sender, id, data)
    end

    -- 2. 邀请入会
    if data.doGuildInvite and IsInGuild() and GuildInviteByName then
        if not CanGuildInvite or CanGuildInvite() then
            GuildInviteByName(name)
            self:Printf(L["ACTION_GUILD_INVITED"], name)
        end
    end

    -- 3. 提升为团队助理(A)
    if data.doPromoteAssist and PromoteToAssistant then
        local raid = GetNumRaidMembers()
        if raid and raid > 0 and IsRaidLeader() and self:IsInCurrentGroup(name) then
            PromoteToAssistant(name)
            self:Printf(L["ACTION_PROMOTED_ASSIST"], name)
        end
    end

    -- 4. 移交队长/团长（建议配合好友限制或白名单）
    if data.doPromoteLeader and PromoteToLeader then
        if self:IsCurrentLeader() and self:IsInCurrentGroup(name) then
            PromoteToLeader(name)
            self:Printf(L["ACTION_PROMOTED_LEADER"], name)
        end
    end

    -- 5. 自动回复（统一走密语，避免公共频道机器人互刷）
    if data.doReply then
        local reply = trim(data.replyMessage)
        if reply ~= "" then
            SendChatMessage(reply, "WHISPER", nil, name)
        end
    end

    -- 6. 播放提示音提醒
    if data.doPlaySound and PlaySound then
        PlaySound("TellMessage")
    end

    -- 7. 硬编码自定义 Lua 回调（仅在 PRESET_KEYWORDS / 规则表中定义时触发）
    if type(data.onMatch) == "function" then
        pcall(data.onMatch, sender, msg, event, data)
    end
end

-- Guild Cache (1.12)
function MP:UpdateGuildRosterCache()
    if not IsInGuild() then return end
    local guildName = GetGuildInfo("player")
    if type(guildName) ~= "string" or guildName == "" then return end

    local numMembers = GetNumGuildMembers(true)
    if not numMembers or numMembers <= 0 then return end

    for i = 1, numMembers do
        local name = GetGuildRosterInfo(i)
        if name and name ~= "" then
            self.db.guildCache[shortPlayerName(name)] = guildName
        end
    end
end

function MP:CleanUpCache()
    local usedGuilds = {}
    for _, data in pairs(self.db.keywords) do
        if type(data.list) == "table" then
            for entryName, entryType in pairs(data.list) do
                if entryType == MP.ENTRY_TYPES.GUILD then
                    usedGuilds[entryName] = true
                end
            end
        end
    end

    for playerName, guildName in pairs(self.db.guildCache) do
        if not usedGuilds[guildName] then
            self.db.guildCache[playerName] = nil
        end
    end
    self:Print(L["CACHE_CLEANED"])
end

function MP:ResetCache()
    wipe(self.db.guildCache)
    self:Print(L["CACHE_RESET"])
end

function MP:ApplyPresetKeywords()
    for _, preset in ipairs(PRESET_KEYWORDS) do
        local clean = trim(preset.name)
        if clean ~= "" then
            local id = clean
            local idx = 1
            while self.db.keywords[id] do
                idx = idx + 1
                id = clean .. "_" .. idx
            end
            local entry = mergeDefaults({}, preset)
            entry = mergeDefaults(entry, KEYWORD_DEFAULTS)
            entry.name = clean
            entry.keyword = entry.caseSensitive and clean or string.lower(clean)
            self.db.keywords[id] = entry
        end
    end
end

-- Keyword Management
function MP:AddKeyword(rawKeyword)
    local clean = trim(rawKeyword)
    if clean == "" then return nil end

    local id = clean
    local idx = 1
    while self.db.keywords[id] do
        idx = idx + 1
        id = clean .. "_" .. idx
    end

    local entry = mergeDefaults({}, KEYWORD_DEFAULTS)
    entry.name = clean
    entry.keyword = string.lower(clean)
    self.db.keywords[id] = entry

    self:RegisterAllChannels()
    return id
end

function MP:UpdateKeywordText(id, rawText)
    local data = self.db.keywords[id]
    local clean = trim(rawText)
    if not data or clean == "" then return end
    data.name = clean
    self:UpdateKeywordCase(id)
end

function MP:DeleteKeyword(id)
    if id and self.db.keywords[id] then
        self.db.keywords[id] = nil
        self:RegisterAllChannels()
    end
end

function MP:UpdateKeywordCase(id)
    local data = self.db.keywords[id]
    if not data then return end
    if data.caseSensitive then
        data.keyword = data.name
    else
        data.keyword = string.lower(data.name)
    end
end

function MP:GetKeywordCounts()
    local total, activeCount = 0, 0
    if self.db and self.db.keywords then
        for _, data in pairs(self.db.keywords) do
            total = total + 1
            if data.active then
                activeCount = activeCount + 1
            end
        end
    end
    return activeCount, total
end

-- Matching & Filtering
function MP:IsMessageMatching(data, msg)
    if not data.active or not data.keyword or data.keyword == "" then
        return false
    end

    local text = trim(msg)
    if not data.caseSensitive then
        text = string.lower(text)
    end

    local plain = data.plainMatch and true or false
    local searchText = text
    if not data.fullMatch and not plain then
        searchText = " " .. text .. " "
    end

    local startPos = 1
    local raw = data.keyword
    while true do
        local sep = string.find(raw, "/", startPos, true)
        local part
        if sep then
            part = string.sub(raw, startPos, sep - 1)
            startPos = sep + 1
        else
            part = string.sub(raw, startPos)
        end

        local kw = trim(part)
        if kw ~= "" then
            if not data.caseSensitive then
                kw = string.lower(kw)
            end
            if data.fullMatch then
                if text == kw then
                    return true
                end
            else
                if string.find(searchText, kw, 1, plain) ~= nil then
                    return true
                end
            end
        end

        if not sep then break end
    end

    return false
end

function MP:CheckFilterList(data, playerName)
    if type(data.list) ~= "table" or not next(data.list) then
        return true
    end

    local isAllow = (data.listType == MP.LIST_TYPES.ALLOW)
    local shortName = shortPlayerName(playerName)
    local playerGuild = self.db.guildCache[shortName]
    local playerRealm = getPlayerRealm(playerName)

    for entryName, entryType in pairs(data.list) do
        if entryType == MP.ENTRY_TYPES.PLAYER then
            if shortName == entryName then
                return isAllow
            end
        elseif entryType == MP.ENTRY_TYPES.GUILD then
            if playerGuild and playerGuild == entryName then
                return isAllow
            end
        elseif entryType == MP.ENTRY_TYPES.REALM then
            if playerRealm ~= "" and playerRealm == entryName then
                return isAllow
            end
        end
    end

    return not isAllow
end

function MP:HasGuildFilter(data)
    if type(data.list) ~= "table" then return false end
    for _, entryType in pairs(data.list) do
        if entryType == MP.ENTRY_TYPES.GUILD then
            return true
        end
    end
    return false
end

function MP:HasNonInviteAction(data)
    return data.doGuildInvite or data.doPromoteAssist or data.doPromoteLeader
        or data.doPlaySound or data.doReply or type(data.onMatch) == "function"
end

function MP:ProcessMatch(id, sender, msg, event)
    local data = self.db.keywords[id]
    if not data or not data.active then return end

    if not self:HasNonInviteAction(data) and self:GetGroupSize() >= (data.maxGroupSize or 40) then
        return
    end

    if data.friendsOnly and not self:IsFriend(sender) then
        if data.showInviteBlockMessage then
            local custom = trim(data.customBlockMessage)
            if custom ~= "" then
                self:Printf(L["BLOCKED_CUSTOM"], sender, custom)
            else
                self:Printf(L["BLOCKED_NOT_FRIEND"], sender)
            end
        end
        return
    end

    if self:CheckFilterList(data, sender) then
        self:ExecuteActions(id, sender, data, msg, event)
    elseif data.showInviteBlockMessage then
        local custom = trim(data.customBlockMessage)
        if custom ~= "" then
            self:Printf(L["BLOCKED_CUSTOM"], sender, custom)
        elseif data.listType == MP.LIST_TYPES.ALLOW then
            self:Printf(L["BLOCKED_NOT_ALLOWED"], sender)
        else
            self:Printf(L["BLOCKED_ON_BLACKLIST"], sender)
        end
    end
end

function MP:OnChatMessage(event, msg, sender)
    if type(msg) ~= "string" or type(sender) ~= "string" then
        return
    end
    if shortPlayerName(sender) == UnitName("player") then
        return
    end

    for id, data in pairs(self.db.keywords) do
        if data.active and data.channels and data.channels[event] then
            if self:IsMessageMatching(data, msg) then
                if self:HasNonInviteAction(data) or self:GetGroupSize() < (data.maxGroupSize or 40) then
                    if self:HasGuildFilter(data) and not self.db.guildCache[shortPlayerName(sender)] and IsInGuild() then
                        GuildRoster()
                        self:ScheduleTimer(self.db.checkDelay or 0.8, function(kwId, target, m, ev)
                            MP:ProcessMatch(kwId, target, m, ev)
                        end, id, sender, msg, event)
                    else
                        self:ProcessMatch(id, sender, msg, event)
                    end
                end
            end
        end
    end
end

-- Auto-Accept Handlers (Invite / Summon / Resurrect)
function MP:OnPartyInviteRequest(inviter)
    if not self.db or not self.db.autoAccept or not self.db.autoAccept.invite then
        return
    end
    local aa = self.db.autoAccept
    local needFriend = aa.inviteFriendsOnly
    local needGuild = aa.inviteGuildOnly
    if needFriend or needGuild then
        local allowed = false
        if needFriend and self:IsFriend(inviter) then
            allowed = true
        end
        if not allowed and needGuild and self:IsGuildMember(inviter) then
            allowed = true
        end
        if not allowed then
            return
        end
    end
    AcceptGroup()
    if StaticPopup_Hide then
        StaticPopup_Hide("PARTY_INVITE")
    end
    self:Printf(L["AUTO_ACCEPTED_INVITE"], shortPlayerName(inviter or ""))
end

function MP:OnConfirmSummon()
    if not self.db or not self.db.autoAccept or not self.db.autoAccept.summon then
        return
    end
    if self.db.autoAccept.summonOutOfCombat and UnitAffectingCombat("player") then
        return
    end
    ConfirmSummon()
    if StaticPopup_Hide then
        StaticPopup_Hide("CONFIRM_SUMMON")
    end
    self:Print(L["AUTO_ACCEPTED_SUMMON"])
end

function MP:OnResurrectRequest(caster)
    if not self.db or not self.db.autoAccept or not self.db.autoAccept.resurrect then
        return
    end
    if self.db.autoAccept.resurrectOutOfCombat and UnitAffectingCombat("player") then
        return
    end
    AcceptResurrect()
    if StaticPopup_Hide then
        StaticPopup_Hide("RESURRECT_REQUEST")
    end
    self:Printf(L["AUTO_ACCEPTED_RES"], shortPlayerName(caster or ""))
end

-- AFK / DND System Message Parsing (1.12)
function MP:OnSystemMessage(msg)
    if type(msg) ~= "string" then return end

    local afkPrefix = MARKED_AFK_MESSAGE and string.gsub(MARKED_AFK_MESSAGE, "%%s", "") or "You are now AFK"
    local dndPrefix = MARKED_DND and string.gsub(MARKED_DND, "%%s", "") or "You are now DND"
    local afkClear = CLEARED_AFK or "You are no longer AFK."
    local dndClear = CLEARED_DND or "You are no longer DND."

    if string.find(msg, afkPrefix, 1, true) or string.find(msg, "离开", 1, true) or string.find(msg, "AFK", 1, true) then
        if string.find(msg, afkClear, 1, true) or string.find(msg, "不再", 1, true) then
            self.isAFK = false
        else
            self.isAFK = true
        end
    elseif string.find(msg, dndPrefix, 1, true) or string.find(msg, "请勿打扰", 1, true) or string.find(msg, "DND", 1, true) then
        if string.find(msg, dndClear, 1, true) or string.find(msg, "不再", 1, true) then
            self.isDND = false
        else
            self.isDND = true
        end
    end
end

-- Core Event Dispatcher
function MP:OnEvent(event, arg1Val, arg2Val)
    if event == "ADDON_LOADED" then
        if arg1Val == "MoosePortal" then
            self.db = mergeDefaults({}, DEFAULTS)
            self:ApplyPresetKeywords()
            self:RegisterAllChannels()
            frame:UnregisterEvent("ADDON_LOADED")
        end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        if not self.loginInitialized then
            self.loginInitialized = true
            self:RegisterAllChannels()
            if IsInGuild() then
                GuildRoster()
            end
            if ShowFriends then
                ShowFriends()
            end
            if self.CreateMinimapButton then
                self:CreateMinimapButton()
            end
            self:Print(L["LOADED_MSG"])
        end
    elseif event == "GUILD_ROSTER_UPDATE" then
        self:UpdateGuildRosterCache()
    elseif event == "CHAT_MSG_SYSTEM" then
        self:OnSystemMessage(arg1Val)
    elseif event == "PARTY_INVITE_REQUEST" then
        self:OnPartyInviteRequest(arg1Val)
    elseif event == "CONFIRM_SUMMON" then
        self:OnConfirmSummon()
    elseif event == "RESURRECT_REQUEST" then
        self:OnResurrectRequest(arg1Val)
    elseif self.registeredChannels[event] then
        self:OnChatMessage(event, arg1Val, arg2Val)
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GUILD_ROSTER_UPDATE")
frame:RegisterEvent("CHAT_MSG_SYSTEM")
frame:RegisterEvent("PARTY_INVITE_REQUEST")
frame:RegisterEvent("CONFIRM_SUMMON")
frame:RegisterEvent("RESURRECT_REQUEST")

frame:SetScript("OnEvent", function(self, ev, ...)
    local eventName = ev or event
    local a1, a2 = ...
    if a1 == nil then a1 = arg1 end
    if a2 == nil then a2 = arg2 end
    MP:OnEvent(eventName, a1, a2)
end)

-- Slash Commands
local function HandleSlashCommand(input)
    local msg = trim(input or "")
    local _, _, cmd, rest = string.find(msg, "^(%S+)%s*(.-)$")
    cmd = cmd and string.lower(cmd) or ""
    rest = rest and string.lower(rest) or ""

    if cmd == "" or cmd == "op" or cmd == "option" or cmd == "options" or cmd == "config" then
        if MP.ToggleUI then
            MP:ToggleUI()
        end
    elseif cmd == "cache" then
        if rest == "clean" then
            MP:CleanUpCache()
        elseif rest == "reset" then
            MP:ResetCache()
        else
            MP:Print(L["CMD_HELP"])
        end
    else
        MP:Print(L["CMD_HELP"])
    end
end

SLASH_MOOSEPORTAL1 = "/mp"
SLASH_MOOSEPORTAL2 = "/mooseportal"
SlashCmdList["MOOSEPORTAL"] = HandleSlashCommand
