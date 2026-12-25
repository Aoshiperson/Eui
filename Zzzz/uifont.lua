------------------------------------------------------------
-- 字体与宽度调整（1.12 API / Lua 5.1）
------------------------------------------------------------
local _G = _G

-- hooksecurefunc 补丁：Emberveil 没有时才定义
if not hooksecurefunc then
    function hooksecurefunc(a, b, c)
        local tbl, name, hook
        if type(a) == "table" then
            tbl, name, hook = a, b, c
        else
            tbl, name, hook = _G, a, b
        end

        local orig = tbl[name]
        if type(orig) ~= "function" or type(hook) ~= "function" then
            return
        end

        tbl[name] = function(...)
            local n = select("#", ...)
            local args = { ... }
            -- 先执行原函数，保留所有返回值
            local ret = { orig(unpack(args, 1, n)) }
            hook(unpack(args, 1, n))
            return unpack(ret)
        end
    end
end

-- 字体（LCD_FONT 在 1.12 里不一定有，做后备）
local TEXT_FONT = STANDARD_TEXT_FONT
local NUM_FONT  = "Interface\\AddOns\\Fonts\\ledfont.TTF"

-- 设置单个 FontString 的字体和宽度，不存在就跳过
local function Apply(name, font, size, width)
    local fs = _G[name]
    if not fs then return false end
    fs:SetFont(font, size)
    if width then fs:SetWidth(width) end
    return true
end

-- 按配置表批量处理一行
-- cols: { {后缀, 字体, 字号, 宽度}, ... }
local function ApplyRow(prefix, cols)
    for _, c in ipairs(cols) do
        Apply(prefix .. c[1], c[2], c[3], c[4])
    end
end

-- 挂钩一个刷新函数：遍历 1..maxRows 行，首行不存在则整体跳过
local function HookList(funcName, maxRows, rows)
    if type(_G[funcName]) ~= "function" then return end

    hooksecurefunc(funcName, function()
        for i = 1, maxRows do
            if not _G[rows[1].prefix .. i .. rows[1].cols[1][1]] then
                break
            end
            for _, r in ipairs(rows) do
                ApplyRow(r.prefix .. i, r.cols)
            end
        end
    end)
end

------------------------------------------------------------
-- 公会面板
------------------------------------------------------------
HookList("GuildStatus_Update", GUILDMEMBERS_TO_DISPLAY or 13, {
    {
        prefix = "GuildFrameButton",
        cols = {
            { "Name",  TEXT_FONT, 9, 90  },
            { "Zone",  TEXT_FONT, 9, 100 },
            { "Level", NUM_FONT,  10, 20  },
            { "Class", TEXT_FONT, 9, 40  },
        },
    },
    {
        prefix = "GuildFrameGuildStatusButton",
        cols = {
            { "Name", TEXT_FONT, 9 },
            { "Rank", TEXT_FONT, 9 },
        },
    },
})

------------------------------------------------------------
-- 查找面板
------------------------------------------------------------
HookList("WhoList_Update", WHOS_TO_DISPLAY or 17, {
    {
        prefix = "WhoFrameButton",
        cols = {
            { "Name",     TEXT_FONT, 10, 90  },
            { "Level",    NUM_FONT,  10,  20  },
            { "Variable", TEXT_FONT, 9,  100 },
            { "Class",    TEXT_FONT, 9,  40  },
        },
    },
})
