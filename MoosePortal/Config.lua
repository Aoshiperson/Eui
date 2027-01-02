MoosePortal = MoosePortal or {}
local MP = MoosePortal

-- 名单过滤常量（供预设规则使用，勿删）
MP.LIST_TYPES = {
    BLOCK = 1,  -- 黑名单：屏蔽列表内目标
    ALLOW = 2,  -- 白名单：仅允许列表内目标
}

MP.ENTRY_TYPES = {
    PLAYER = 1, -- 角色名
    GUILD  = 2, -- 公会名
    REALM  = 3, -- 服务器名
}

-- ============================================================================
--  MoosePortal 集中配置文件（纯内存模式，每次登录/重载界面均按此文件初始化）
--  更新插件时只要保留此文件，就不会丢失你的自定义规则、字体和主题。
-- ============================================================================
MP.Config = {

    -- ------------------------------------------------------------------------
    -- 1. 字体设置（所有界面文字均直接调用 SetFont，不使用系统字体对象）
    -- ------------------------------------------------------------------------
    font = {
        path  = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", -- 字体文件路径（如 "Fonts\\ZYHei.ttf"）
        flags = "",        -- 描边样式：""(无) / "OUTLINE"(细描边) / "THICKOUTLINE"(粗描边)

        -- 各处字号（按需微调即可）
        title    = 13,     -- 主窗口标题、自动接受面板标题
        input    = 12,     -- 普通输入框（关键词、冷却、过滤名单）
        normal   = 11,     -- 正文标签、复选框、按钮、标签页、列表项、回复内容框
        sliderNo = 10,     -- 滑块两端数字、说明小字
    },

    -- ------------------------------------------------------------------------
    -- 2. 扁平深色主题配色（格式：{ 红, 绿, 蓝, 透明度 }，范围 0~1）
    --    想换强调色，直接改 accent 和 accentBg 即可：
    --      暖金色（默认）：{ 0.95, 0.74, 0.20, 1.00 } / { 0.95, 0.74, 0.20, 0.14 }
    --      冰蓝色：        { 0.30, 0.72, 1.00, 1.00 } / { 0.30, 0.72, 1.00, 0.14 }
    --      翠绿色：        { 0.24, 0.85, 0.50, 1.00 } / { 0.24, 0.85, 0.50, 0.14 }
    -- ------------------------------------------------------------------------
    theme = {
        accent        = { 0.95, 0.74, 0.20, 1.00 }, -- 主强调色（标题、选中条、高亮边框、下划线）
        accentBg      = { 0.95, 0.74, 0.20, 0.14 }, -- 选中项浅色底

        bgMain        = { 0.06, 0.07, 0.09, 0.95 }, -- 主窗口背景
        bgHeader      = { 0.09, 0.11, 0.14, 0.98 }, -- 顶部标题栏 / 未选中标签背景
        bgPanel       = { 0.08, 0.09, 0.12, 0.85 }, -- 左右面板背景
        bgCard        = { 0.11, 0.13, 0.16, 0.72 }, -- 分区卡片背景
        bgInput       = { 0.04, 0.05, 0.07, 0.92 }, -- 输入框背景
        bgBtn         = { 0.14, 0.16, 0.21, 0.95 }, -- 普通按钮 / 列表项背景
        bgBtnHover    = { 0.20, 0.23, 0.30, 0.98 }, -- 普通按钮悬停背景
        bgDanger      = { 0.30, 0.11, 0.11, 0.92 }, -- 删除 / 关闭按钮背景
        bgDangerHover = { 0.48, 0.15, 0.15, 0.98 }, -- 删除 / 关闭按钮悬停背景
        bgRowAlt      = { 1.00, 1.00, 1.00, 0.03 }, -- 名单列表偶数行斑马纹

        borderMain    = { 0.22, 0.25, 0.31, 1.00 }, -- 主窗口 / 输入框边框
        borderCard    = { 0.19, 0.22, 0.27, 0.85 }, -- 面板 / 卡片边框
        borderBtn     = { 0.26, 0.30, 0.37, 1.00 }, -- 普通按钮边框
        borderDanger  = { 0.52, 0.20, 0.20, 1.00 }, -- 删除 / 关闭按钮边框

        green         = { 0.24, 0.85, 0.45, 1.00 }, -- 规则启用圆点色
        gray          = { 0.45, 0.48, 0.54, 0.90 }, -- 规则停用圆点色
        textMain      = { 0.93, 0.94, 0.96, 1.00 }, -- 主文字色
        textDim       = { 0.52, 0.55, 0.60, 1.00 }, -- 次要 / 置灰文字色
    },

    -- ------------------------------------------------------------------------
    -- 3. 全局默认选项（自动接受与公会缓存等待）
    -- ------------------------------------------------------------------------
    checkDelay = 0.8, -- 当规则使用公会过滤名单时，刷新公会名单后等待的秒数

    autoAccept = {
        invite               = true,  -- 自动接受组队邀请
        inviteFriendsOnly    = false, -- 仅接受好友的组队邀请
        inviteGuildOnly      = false, -- 仅接受公会成员的组队邀请
        summon               = true,  -- 自动接受召唤（拉人）
        summonOutOfCombat    = true,  -- 仅在脱战时自动接受召唤
        resurrect            = true,  -- 自动接受复活
        resurrectOutOfCombat = true,  -- 仅在脱战时自动接受复活
    },

    -- ------------------------------------------------------------------------
    -- 4. 预设关键词规则
    --    说明：
    --      - 多关键词：name 中用 "/" 分隔，如 "给我队长/队长给我"（任意命中即触发）
    --      - 可用频道：CHAT_MSG_WHISPER(密语) / CHAT_MSG_SAY(说) / CHAT_MSG_YELL(大喊)
    --                  CHAT_MSG_GUILD(公会) / CHAT_MSG_PARTY(队伍) / CHAT_MSG_RAID(团队)
    --                  CHAT_MSG_CHANNEL(所有公共频道)
    --      - 可选动作（不写默认仅 doInvite = true，其余为 false）：
    --          doInvite        发送组队邀请（maxGroupSize / convertGroupToRaid 仅在此项开启时生效）
    --          doGuildInvite   邀请加入公会（需有公会邀请权限）
    --          doPromoteAssist 提升为团队助理(A)（需为团长且对方已在团内）
    --          doPromoteLeader 移交队长/团长（建议配合 friendsOnly 或白名单使用）
    --          doPlaySound     播放提示音提醒
    --          doReply         密语自动回复（配合 replyMessage 使用）
    --          onMatch         自定义 Lua 回调：function(sender, msg, event, data) ... end
    -- ------------------------------------------------------------------------
    presets = {
        -- 预设 1：密语包含 "1" 自动组队（5 人小队）
        {
            active = true,
            name = "1",
            caseSensitive = false,
            fullMatch = false,              -- false = 包含 "1" 即触发
            plainMatch = true,
            friendsOnly = false,
            maxGroupSize = 5,               -- 满 5 人停止邀请
            convertGroupToRaid = false,
            inviteThrottleTime = 10,        -- 同一玩家触发冷却（秒）
            channels = {
                CHAT_MSG_WHISPER = true,
            },
            listType = MP.LIST_TYPES.BLOCK,
            list = {},
        },

        -- 预设 2：密语或公会频道回复 "inv" 自动邀请（默认关闭）
        {
            active = false,
            name = "inv",
            caseSensitive = false,
            fullMatch = true,               -- true = 整条消息完全匹配
            plainMatch = true,
            friendsOnly = false,
            maxGroupSize = 40,
            convertGroupToRaid = false,
            inviteThrottleTime = 10,
            channels = {
                CHAT_MSG_WHISPER = true,
                CHAT_MSG_GUILD = true,
            },
            listType = MP.LIST_TYPES.BLOCK,
            list = {},
        },

        -- 预设 3：队伍里有人说 "给我队长" 或 "队长给我" 时自动移交队长
        {
            active = true,
            name = "给我队长/队长给我",
            caseSensitive = false,
            fullMatch = true,
            plainMatch = true,
            friendsOnly = false,            -- 如需更安全可改为 true 或配合白名单 list 使用
            inviteThrottleTime = 10,
            channels = {
                CHAT_MSG_PARTY = true,
                -- CHAT_MSG_RAID = true,    -- 如需在团队里也自动移交团长，取消此行注释
            },
            listType = MP.LIST_TYPES.BLOCK,
            list = {},
            doInvite = false,               -- 不发送组队邀请
            doPromoteLeader = true,         -- 移交队长
        },

        -- 预设 4：全参数示例模板（默认停用，复制此块改名即可快速新增规则）
        {
            -- 基础与匹配规则
            active = false,                 -- 是否默认启用（true=启用，false=停用）
            name = "完整示例模板/示例词2",  -- 触发关键词，支持用 "/" 分隔多个关键词（系统会自动生成 keyword）
            caseSensitive = false,          -- 是否区分大小写（false=不区分）
            fullMatch = true,               -- 是否完全匹配整条消息（false=包含即触发）
            plainMatch = true,              -- 是否纯文本匹配（仅 fullMatch=false 时生效；false=启用 Lua 模式匹配）
            friendsOnly = false,            -- 是否仅允许好友触发（true=仅好友，false=所有人）
            inviteThrottleTime = 10,        -- 同一玩家触发该规则的冷却时间（秒，所有动作共用）

            -- 监听频道（true=监听，false=不监听）
            channels = {
                CHAT_MSG_WHISPER = true,    -- 密语
                CHAT_MSG_SAY     = false,   -- 说
                CHAT_MSG_YELL    = false,   -- 大喊
                CHAT_MSG_GUILD   = false,   -- 公会
                CHAT_MSG_PARTY   = false,   -- 队伍
                CHAT_MSG_RAID    = false,   -- 团队
                CHAT_MSG_CHANNEL = false,   -- 所有公共频道
            },

            -- 触发动作（可多选组合）
            doInvite = true,                -- 发送组队邀请
            maxGroupSize = 5,               -- 最大队伍人数上限（2~40，仅 doInvite=true 时生效）
            convertGroupToRaid = false,     -- 满 5 人自动转为团队（仅 doInvite=true 时生效）
            doGuildInvite = false,          -- 邀请加入公会（需有公会邀请权限）
            doPromoteAssist = false,        -- 提升为团队助理(A)（需为团长且对方在团内）
            doPromoteLeader = false,        -- 移交队长/团长（需为当前队长且对方在队/团内）
            doPlaySound = false,            -- 播放提示音提醒
            doReply = false,                -- 密语自动回复
            replyMessage = "",              -- 自动回复内容（仅 doReply=true 时生效）
            onMatch = nil,                  -- 进阶自定义 Lua 回调：function(sender, msg, event, data) ... end

            -- AFK / DND 状态保护（仅 doInvite=true 时生效）
            statusProtection = {
                AFK = {
                    blockInvites = false,   -- 暂离(AFK)时阻止发送邀请
                    sendMessage = false,    -- 阻止时是否密语回复对方
                    returnMessage = "我现在暂离中，稍后再组。", -- 暂离回复内容
                },
                DND = {
                    blockInvites = false,   -- 勿扰(DND)时阻止发送邀请
                    sendMessage = false,    -- 阻止时是否密语回复对方
                    returnMessage = "我现在勿扰中，稍后再组。", -- 勿扰回复内容
                },
            },

            -- 名单过滤与拦截提示
            listType = MP.LIST_TYPES.BLOCK, -- BLOCK=黑名单(屏蔽列表内) / ALLOW=白名单(仅允许列表内)
            list = {                        -- 过滤名单条目（留空即不过滤），示例：
                -- ["角色名"]   = MP.ENTRY_TYPES.PLAYER,
                -- ["公会名"]   = MP.ENTRY_TYPES.GUILD,
                -- ["服务器名"] = MP.ENTRY_TYPES.REALM,
            },
            showInviteBlockMessage = false, -- 命中拦截条件时是否在本地聊天框打印提示
            customBlockMessage = "",        -- 自定义拦截提示文字（留空则使用默认提示）
        },
--邀请入会
        {
            active = true,                 -- 是否默认启用（true=启用，false=停用）
            name = "加我入会/求拉公会/公会",  -- 触发关键词，支持用 "/" 分隔多个关键词（系统会自动生成 keyword）
            caseSensitive = false,          -- 是否区分大小写（false=不区分）
            fullMatch = false,               -- 是否完全匹配整条消息（false=包含即触发）
            plainMatch = true,              -- 是否纯文本匹配（仅 fullMatch=false 时生效；false=启用 Lua 模式匹配）
            friendsOnly = false,            -- 是否仅允许好友触发（true=仅好友，false=所有人）
            inviteThrottleTime = 10,        -- 同一玩家触发该规则的冷却时间（秒，所有动作共用）

            -- 监听频道（true=监听，false=不监听）
            channels = {
                CHAT_MSG_WHISPER = true,    -- 密语
                CHAT_MSG_SAY     = false,   -- 说
                CHAT_MSG_YELL    = false,   -- 大喊
                CHAT_MSG_CHANNEL = true,   -- 所有公共频道
            },

            -- 触发动作（可多选组合）
            doInvite = false,                -- 发送组队邀请
            maxGroupSize = 5,               -- 最大队伍人数上限（2~40，仅 doInvite=true 时生效）
            convertGroupToRaid = false,     -- 满 5 人自动转为团队（仅 doInvite=true 时生效）
            doGuildInvite = true,          -- 邀请加入公会（需有公会邀请权限）
            doPromoteAssist = false,        -- 提升为团队助理(A)（需为团长且对方在团内）
            doPromoteLeader = false,        -- 移交队长/团长（需为当前队长且对方在队/团内）
            doPlaySound = false,            -- 播放提示音提醒
            doReply = false,                -- 密语自动回复
            replyMessage = "",              -- 自动回复内容（仅 doReply=true 时生效）
            onMatch = nil,                  -- 进阶自定义 Lua 回调：function(sender, msg, event, data) ... end

            -- AFK / DND 状态保护（仅 doInvite=true 时生效）
            statusProtection = {
                AFK = {
                    blockInvites = false,   -- 暂离(AFK)时阻止发送邀请
                    sendMessage = false,    -- 阻止时是否密语回复对方
                    returnMessage = "我现在暂离中，稍后再组。", -- 暂离回复内容
                },
                DND = {
                    blockInvites = false,   -- 勿扰(DND)时阻止发送邀请
                    sendMessage = false,    -- 阻止时是否密语回复对方
                    returnMessage = "我现在勿扰中，稍后再组。", -- 勿扰回复内容
                },
            },

            -- 名单过滤与拦截提示
            listType = MP.LIST_TYPES.BLOCK, -- BLOCK=黑名单(屏蔽列表内) / ALLOW=白名单(仅允许列表内)
            list = {                        -- 过滤名单条目（留空即不过滤），示例：
                -- ["角色名"]   = MP.ENTRY_TYPES.PLAYER,
                -- ["公会名"]   = MP.ENTRY_TYPES.GUILD,
                -- ["服务器名"] = MP.ENTRY_TYPES.REALM,
            },
            showInviteBlockMessage = false, -- 命中拦截条件时是否在本地聊天框打印提示
            customBlockMessage = "",        -- 自定义拦截提示文字（留空则使用默认提示）
        }
    },
}
