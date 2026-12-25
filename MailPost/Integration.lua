local _G = _G or getfenv(0)
local E = MailPost

-- ============================================================================
-- 辅助工具
-- ============================================================================

local function modifiers()
    return IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
end

local function emptyCursor()
    return not CursorHasItem()
        and not CursorHasMoney()
        and not CursorHasSpell()
        and not SpellIsTargeting()
end

function E:PostalConflict()
    return Postal ~= nil or (IsAddOnLoaded and IsAddOnLoaded("Postal"))
end

-- ============================================================================
-- 背包与光标 Hook
-- ============================================================================

function E:InstallHooks()
    if self.original then
        return
    end

    local original = {
        PickupContainerItem = PickupContainerItem,
        UseContainerItem = UseContainerItem,
        SplitContainerItem = SplitContainerItem,
        ClearCursor = ClearCursor,
    }
    self.original = original

    local function reserved(bag, slot)
        if E.open and not E.nativeMode and E:Reserved(bag, slot) then
            E:SetStatus("该物品已在邮寄队列中，请先从队列移除。", true)
            return true
        end
    end

    PickupContainerItem = function(bag, slot, ...)
        if reserved(bag, slot) then
            return
        end
        local item = emptyCursor() and E:BagItem(bag, slot)
        original.PickupContainerItem(bag, slot, ...)
        E.cursorOrigin = item and CursorHasItem() and item or nil
    end

    SplitContainerItem = function(bag, slot, ...)
        if reserved(bag, slot) then
            return
        end
        original.SplitContainerItem(bag, slot, ...)
        E.cursorOrigin = nil
    end

    ClearCursor = function(...)
        E.cursorOrigin = nil
        return original.ClearCursor(...)
    end

    for _, source in ipairs({ "PickupInventoryItem", "PickupMerchantItem", "PickupBagFromSlot" }) do
        local pickup = _G[source]
        if type(pickup) == "function" then
            original[source] = pickup
            _G[source] = function(...)
                E.cursorOrigin = nil
                return pickup(...)
            end
        end
    end

    UseContainerItem = function(bag, slot, ...)
        if E:PostalConflict() then
            return original.UseContainerItem(bag, slot, ...)
        end
        if reserved(bag, slot) then
            return
        end

        if not modifiers() and emptyCursor() then
            -- 发信页右键直接加入附件队列
            if E.open and not E.nativeMode and E.ui.frame:IsVisible() and E.tab == "send" then
                E:AddAttachment(bag, slot)
                return
            end

            -- 交易窗口打开时右键放入首个空交易格
            if TradeFrame and TradeFrame:IsVisible() then
                local item = E:BagItem(bag, slot)
                if item and not item.locked then
                    for i = 1, 6 do
                        local link = GetTradePlayerItemLink(i)
                        if not link or link == "" then
                            original.PickupContainerItem(bag, slot)
                            if CursorHasItem() then
                                ClickTradeButton(i)
                            end
                            return
                        end
                    end
                    E:SetStatus("交易栏 6 个物品格已满。", true)
                    return
                end
            end
        end

        return original.UseContainerItem(bag, slot, ...)
    end
end

-- ============================================================================
-- 邮箱会话与原生界面切换
-- ============================================================================

function E:HideNative()
    local frame = MailFrame
    if not frame then
        return
    end

    if self.nativeFrame ~= frame then
        self.nativeFrame = frame
        local onHide = frame:GetScript("OnHide")
        local onShow = frame:GetScript("OnShow")

        frame:SetScript("OnHide", function(...)
            if not E.hidingNative and onHide then
                return onHide(...)
            end
        end)

        frame:SetScript("OnShow", function(...)
            if onShow then
                onShow(...)
            end
            if E.open and not E.nativeMode then
                E.nativeHidePending = true
            end
        end)
    end

    self.hidingNative = true
    local hidePanel = _G.HideUIPanel
    if type(hidePanel) == "function" then
        hidePanel(frame)
    else
        if UIParent then
            for _, slot in ipairs({ "left", "center", "doublewide", "fullscreen" }) do
                if UIParent[slot] == frame then
                    UIParent[slot] = nil
                end
            end
        end
        frame:Hide()
    end
    self.hidingNative = false
end

function E:OpenMailbox()
    if self:PostalConflict() then
        self:SetStatus("检测到原版 Postal 插件，请禁用并重启客户端后再使用 MailPost。", true)
        return
    end

    self:Initialize()
    if self.open then
        return
    end

    self.open = true
    self.nativeMode = false
    self.selected = {}
    self.readerIndex = nil
    self.page = 1
    self.inbox = self:Snapshot() or {}
    self.nativeHidePending = true
    self.nextPoll = 0
    self.dirty = true

    -- 每次打开邮箱时重新按当前屏幕尺寸校准缩放与位置
    self:RestorePosition()
    self.ui.frame:Show()
    self:RegisterEscape()
    self:SetStatus("邮箱已就绪：批量收取会自动跳过 COD，删除空信为可选项。")

    if self.sendUncertain or self.inboxUncertain then
        self:CanAct()
    end
    CheckInbox()
end

function E:EndSession()
    if not self.open then
        return
    end

    if self.job then
        self:Stop("邮箱已关闭，队列已停止（已完成的操作无法撤销）。")
    end

    self.open = false
    self.nativeMode = false
    self.nativeHidePending = nil
    self.confirmAction = nil
    self.cursorOrigin = nil
    self.readerIndex = nil
    self.ownsDraft = false

    self:ClearEscapeRegistration()
    self:SetInputState(false)
    self.ui.modal:Hide()

    self.hidingOwn = true
    self.ui.frame:Hide()
    self.hidingOwn = false

    self:ClearComposer()
    self.selected = {}
end

function E:CloseMailbox()
    if not self.open then
        return
    end
    self:EndSession()
    CloseMail()
end

function E:NativeMailbox()
    if not self.open then
        self:SetStatus("请先打开邮箱。", true)
        return
    end
    if self.job or self.sendUncertain or self.inboxUncertain then
        self:SetStatus("存在进行中或未确认的请求，无法切换界面。请等待结果或重启客户端。", true)
        return
    end
    if not MailFrame then
        self:SetStatus("当前客户端未公开 MailFrame，如需原生界面请关闭邮箱并禁用 MailPost。", true)
        return
    end

    self.confirmAction = nil
    self.ui.modal:Hide()
    self:ClearComposer()

    self.nativeMode = true
    self.nativeHidePending = nil
    self:ClearEscapeRegistration()
    self:SetInputState(false)

    self.hidingOwn = true
    self.ui.frame:Hide()
    self.hidingOwn = false

    MailFrame:Show()
    self:SetStatus("本次访问已切换为原生邮箱，输入 /mailpost 可恢复 MailPost。")
end

-- ============================================================================
-- 错误处理与事件追踪
-- ============================================================================

function E:MailError(message)
    local job = self.job
    if not job then
        return
    end

    message = type(message) == "string" and message or "未知客户端邮件错误"

    if ERR_ITEM_MAX_COUNT and message == ERR_ITEM_MAX_COUNT
        and job.kind == "collect" and job.all
        and job.pending and job.pending.action == "item"
    then
        job.skipKeys = job.skipKeys or {}
        job.skipKeys[job.pending.before.key] = true
        job.pending = nil
        job.uniqueSkipped = (job.uniqueSkipped or 0) + 1
        job.nextAt = GetTime() + self.collectInterval
        self:SetStatus("唯一物品数量上限：已跳过该邮件并继续全部收取。", true)
        return
    end

    if ERR_ITEM_MAX_COUNT and message == ERR_ITEM_MAX_COUNT
        and job.kind == "collect"
        and job.pending and job.pending.action == "item"
        and self.SameInboxSet(job.expected, self:Snapshot())
    then
        job.pending = nil
        job.pos = job.pos + 1
        job.uniqueSkipped = (job.uniqueSkipped or 0) + 1
        job.nextAt = GetTime() + self.interval
        self:SetStatus("唯一物品数量上限：已跳过该邮件，物品仍保留在收件箱。", true)
        return
    end

    if job.kind ~= "send" and (
        (ERR_INV_FULL and message == ERR_INV_FULL)
        or (ERR_ITEM_MAX_COUNT and message == ERR_ITEM_MAX_COUNT)
    ) then
        job.pending = nil
    end

    self:Stop(
        "收到客户端错误提示并停止：" .. self.Display(message) .. "。请检查邮箱后再试。",
        job.kind == "send" and job.phase == "sending"
    )
end

function E:TraceMail(eventName, first, second)
    local job = self.job
    local detail = job and string.format("%s %s %d/%d", job.kind, job.phase or "pending", job.pos, job.total) or "idle"

    if job and job.kind == "send" and job.phase == "settling" then
        detail = string.format("send settling after %d/%d (%d verified)", job.pos - 1, job.total, job.confirmed or 0)
    end
    if job and job.sentAt then
        detail = detail .. string.format(" +%.2fs", GetTime() - job.sentAt)
    end

    for _, value in ipairs({ first == nil and "" or first, second == nil and "" or second }) do
        if type(value) == "string" or type(value) == "number" then
            local safe = self.Clip(self.Display(value):gsub("[%c]", " "), 120)
            if safe ~= "" then
                detail = detail .. " | " .. safe
            end
        end
    end

    self.mailTrace = self.mailTrace or {}
    table.insert(self.mailTrace, string.format("%.2f %s: %s", GetTime(), eventName, detail))
    while #self.mailTrace > 20 do
        table.remove(self.mailTrace, 1)
    end

    return detail
end

function E:MailFailed(first, second)
    local detail = self:TraceMail("MAIL_FAILED", first, second)
    local job = self.job

    if job and job.kind == "send" and job.phase == "settling" then
        job.successFailure = true
        return
    end

    if job and job.kind ~= "send" then
        if job.pending then
            local firstFailure = not job.pending.failureAt
            job.pending.failureReported = true
            job.pending.failureAt = job.pending.failureAt or GetTime()
            job.pending.failureCount = (job.pending.failureCount or 0) + 1
            if job.kind == "collect" and firstFailure then
                job.pause = math.min(
                    self.collectMaxPause,
                    math.max(self.collectBackoff, (job.pause or self.collectPause) * 2)
                )
            end
            job.nextAt = GetTime()
            if job.all then
                self:SetStatus("收到 MAIL_FAILED，正短暂等待背包或收件箱状态更新...")
            end
        end
        return
    end

    if self.job then
        self.job.phase = "failed"
        self:Stop("邮件请求失败（" .. detail .. "），未自动重试，请检查收件箱和背包。可用 /mailpost debug 查看最近事件。")
    elseif self.sendUncertain or self.inboxUncertain then
        if self.sendVerificationFailed then
            self:SetStatus("未核实的交易再次收到失败通知，请重启客户端并检查背包。")
            return
        end
        if self.ownsDraft then
            ClearSendMail()
            self.ownsDraft = false
        end
        self.sendUncertain = false
        self.inboxUncertain = false
        self.stoppedInbox = nil
        self:SetStatus("已停止的邮件请求报告失败，请检查收件箱和背包后再试。", true)
    end
end

-- ============================================================================
-- 事件分发与斜杠命令
-- ============================================================================

function E:Event(eventName, first, second)
    if eventName == "PLAYER_LOGIN" then
        if not self:PostalConflict() then
            self:Initialize()
        end
    elseif eventName == "MAIL_SHOW" then
        self:OpenMailbox()
    elseif eventName == "MAIL_CLOSED" then
        self:EndSession()
    elseif eventName == "MAIL_SEND_SUCCESS" then
        self:TraceMail(eventName)
        self:SendSucceeded()
    elseif eventName == "MAIL_FAILED" then
        self:MailFailed(first, second)
    elseif eventName == "UI_ERROR_MESSAGE" then
        if self.job then
            self:TraceMail(eventName, first, second)
        end
        self:MailError(type(first) == "string" and first or second)
    elseif eventName == "MAIL_INBOX_UPDATE" then
        self.readerNeedsRefresh = true
        self.dirty = true
    elseif eventName == "BAG_UPDATE" or eventName == "ITEM_LOCK_CHANGED" then
        self:InvalidateBagCache()
        self.dirty = true
    elseif eventName == "DISPLAY_SIZE_CHANGED" then
        if self.ui then
            self:RestorePosition()
        end
    else
        self.dirty = true
    end
end

function E:Slash(command)
    local verb, value = self.Trim(command):match("^(%S*)%s*(.-)$")
    verb = string.lower(verb or "")

    local function chat(message)
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("MailPost: " .. message, 1, 0.82, 0.22)
        end
    end

    if verb == "stop" then
        if self.job then
            self:Stop("已被你手动停止，已完成的操作无法撤销。")
        end
    elseif verb == "native" then
        self:NativeMailbox()
    elseif verb == "debug" then
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("MailPost " .. self.version .. " 最近邮件事件（仅本次会话）：")
            for _, line in ipairs(self.mailTrace or {}) do
                DEFAULT_CHAT_FRAME:AddMessage(line)
            end
        end
    elseif verb == "help" then
        chat("可用命令：")
        chat("/mailpost - 在打开的邮箱处显示 MailPost")
        chat("/mailpost reset | scale " .. self.minScale .. "-" .. self.maxScale .. " - 重置位置或调整缩放")
        chat("/mailpost stop | native | debug | help - 停止任务 / 原生界面 / 调试日志 / 帮助")
    elseif verb == "reset" or verb == "scale" then
        self:Initialize()
        if verb == "reset" then
            self.settings.position = nil
            self.settings.scale = self.defaultScale
            self:RestorePosition(true)
        else
            local scale = tonumber(value)
            if not scale or scale < self.minScale or scale > self.maxScale then
                chat("请使用 /mailpost scale " .. self.minScale .. " 到 " .. self.maxScale)
                return
            end
            self.settings.scale = scale
            self:RestorePosition()
        end
        chat("窗口布局已更新。")
    elseif self.open then
        self.nativeMode = false
        self.nativeHidePending = true
        self:RestorePosition()
        self.ui.frame:Show()
        self:RegisterEscape()
        self.dirty = true
    else
        chat("请先打开邮箱。输入 /mailpost help 查看命令。")
    end
end

-- ============================================================================
-- 注册命令与事件帧
-- ============================================================================

SLASH_MAILPOST1 = "/mailpost"
SLASH_MAILPOST2 = "/mpost"
SlashCmdList = SlashCmdList or {}
SlashCmdList.MAILPOST = function(message)
    E:Slash(message)
end

E.events = CreateFrame("Frame", "MailPostEvents", UIParent)
E.events:SetWidth(1)
E.events:SetHeight(1)
E.events:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)

local EVENTS = {
    "PLAYER_LOGIN",
    "MAIL_SHOW",
    "MAIL_CLOSED",
    "MAIL_INBOX_UPDATE",
    "MAIL_SEND_SUCCESS",
    "MAIL_FAILED",
    "UI_ERROR_MESSAGE",
    "BAG_UPDATE",
    "ITEM_LOCK_CHANGED",
    "PLAYER_MONEY",
    "DISPLAY_SIZE_CHANGED",
    "FRIENDLIST_UPDATE",
    "GUILD_ROSTER_UPDATE",
}
for _, eventName in ipairs(EVENTS) do
    E.events:RegisterEvent(eventName)
end

E.events:SetScript("OnEvent", function(_, eventName, first, second)
    E:Event(eventName or event, first or arg1, second or arg2)
end)

E.events:SetScript("OnUpdate", function()
    E:Tick()
end)
