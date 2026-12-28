local _G = _G or getfenv(0)
local E = MailPost
local function encode(v)
    local s = tostring(v or "")
    return #s .. ":" .. s
end

-- Classification uses cached header presentation only. It must never call
-- GetInboxText while listing mail because doing so marks unread mail as read.
function E.MailCategory(sender, subject, cod, returned, gm)
    sender, subject = string.lower(tostring(sender or "")), string.lower(tostring(subject or ""))
    if gm then return "GM", "GM 邮件" end
    if returned then return "退信", "退回的邮件" end
    local auction = sender:find("auction house", 1, true) or sender:find("拍卖行", 1, true)
        or subject:find("auction", 1, true) or subject:find("拍卖", 1, true)
    if auction then
        if subject:find("expired", 1, true) or subject:find("过期", 1, true) or subject:find("流拍", 1, true) then return "过期", "拍卖已过期" end
        if subject:find("outbid", 1, true) or subject:find("被超越", 1, true) or subject:find("更高", 1, true) then return "被超", "竞拍被超越" end
        if subject:find("cancelled", 1, true) or subject:find("canceled", 1, true) or subject:find("取消", 1, true) then return "取消", "拍卖已取消" end
        if subject:find("successful", 1, true) or subject:find("sold", 1, true) or subject:find("售出", 1, true) or subject:find("成功", 1, true) then return "售出", "拍卖售出成功" end
        if subject:find("won", 1, true) or subject:find("赢得", 1, true) or subject:find("拍得", 1, true) then return "拍得", "竞拍成功" end
        if subject:find("pending", 1, true) or subject:find("待", 1, true) then return "待收", "待结算拍卖" end
        return "拍卖", "拍卖行邮件"
    end
    if (cod or 0) > 0 then return "付款", "货到付款 (COD)" end
    if sender == "" or sender:find("postmaster", 1, true) or sender:find("customer support", 1, true)
        or sender:find("邮政", 1, true) or sender:find("客服", 1, true) then
        return "系统", "系统邮件"
    end
    return "玩家", "玩家邮件"
end

function E.MailCategoryPrefix(mail, titleUsesSubject)
    if not mail or not mail.category then return "" end
    if titleUsesSubject then
        local subject = string.lower(tostring(mail.subject or ""))
        local words = {
            ["过期"] = {"expired", "过期", "流拍"},
            ["售出"] = {"successful", "sold", "售出", "成功"},
            ["拍得"] = {"won", "赢得", "拍得"},
            ["被超"] = {"outbid", "被超越", "更高"},
            ["取消"] = {"cancelled", "canceled", "取消"},
            ["待收"] = {"pending", "待"},
            ["拍卖"] = {"auction", "拍卖"},
        }
        for _, word in ipairs(words[mail.category] or {}) do
            if subject:find(word, 1, true) then return "" end
        end
    end
    return "[" .. mail.category .. "] "
end

function E:ReadMail(index)
    local icon, stationery, sender, subject, money, cod, days, hasItem, read, returned, copied, reply, gm = GetInboxHeaderInfo(index)
    if subject == nil then return nil end
    local name, texture, count, quality = GetInboxItem(index)
    local mail = { index = index, icon = texture or icon or stationery, texture = texture or "", sender = sender or "",
        subject = subject, money = money or 0, cod = cod or 0, days = days or 0,
        hasItem = not not hasItem, read = not not read, returned = not not returned,
        copied = not not copied, reply = not not reply, gm = not not gm,
        itemName = name or "", count = count or 0, quality = quality or 1 }
    mail.category, mail.categoryDetail = E.MailCategory(mail.sender, mail.subject, mail.cod, mail.returned, mail.gm)
    mail.base = encode(subject) .. encode(returned) .. encode(reply) .. encode(gm)
    mail.key = E.MailKey(mail.base, mail.money, mail.cod, mail.hasItem, mail.copied)
    return mail
end

function E:Snapshot()
    local list = {}
    for i = 1, GetInboxNumItems() do
        local mail = self:ReadMail(i)
        if not mail then return nil end
        list[i] = mail
    end
    return list
end

function E.SameInbox(a, b)
    if not a or not b or #a ~= #b then return false end
    for i = 1, #a do if a[i].key ~= b[i].key then return false end end
    return true
end

function E.MailKey(base, money, cod, hasItem, copied)
    return base .. encode(money) .. encode(cod) .. encode(hasItem) .. encode(copied)
end

function E.CollectActionKey(mail)
    return mail.key .. encode(mail.itemName) .. encode(mail.count) .. encode(mail.texture)
end

local function keyCounts(list)
    local counts = {}
    for _, mail in ipairs(list or {}) do counts[mail.key] = (counts[mail.key] or 0) + 1 end
    return counts
end

function E.SameInboxSet(a, b)
    if not a or not b or #a ~= #b then return false end
    local counts = keyCounts(a)
    for _, mail in ipairs(b) do
        local n = counts[mail.key]
        if not n or n == 0 then return false end
        counts[mail.key] = n - 1
    end
    for _, n in pairs(counts) do if n ~= 0 then return false end end
    return true
end

function E.ExactInboxKeyChange(old, new, removeKey, addKey)
    if not old or not new or not removeKey or #new ~= #old + (addKey and 0 or -1) then return false end
    local counts = keyCounts(old)
    if not counts[removeKey] or counts[removeKey] == 0 then return false end
    counts[removeKey] = counts[removeKey] - 1
    if addKey then counts[addKey] = (counts[addKey] or 0) + 1 end
    for _, mail in ipairs(new) do
        local n = counts[mail.key]
        if not n or n == 0 then return false end
        counts[mail.key] = n - 1
    end
    for _, n in pairs(counts) do if n ~= 0 then return false end end
    return true
end

function E:TraceInboxMismatch(job, list, stage)
    local first = 0
    local limit = math.max(#job.expected, #list)
    for i = 1, limit do
        if not job.expected[i] or not list[i] or job.expected[i].key ~= list[i].key then first = i; break end
    end
    self:TraceMail("INBOX_MISMATCH", stage,
        string.format("expected=%d current=%d first=%d empty=%d", #job.expected, #list, first, job.emptyRow and job.emptyRow.index or 0))
end

function E:RefreshInbox()
    local list = self:Snapshot()
    if not list then return false end
    local changed = not self.SameInbox(self.inbox, list)
    if changed and not self.job then
        self.selected, self.readerIndex = {}, nil
    end
    self.inbox = list
    return changed
end

function E:StartCollect(all, cleanup)
    if not self:CanAct() then return end
    local list = self:Snapshot()
    if not self.SameInbox(list, self.inbox) then
        self:RefreshInbox(); self:SetStatus("收件箱已发生变化，请查看列表后重新选择。", true); return
    end
    local targets, skipped, empty = {}, 0, 0
    for i = #list, 1, -1 do
        if all or self.selected[i] then
            if list[i].cod > 0 then skipped = skipped + 1
            elseif list[i].hasItem or list[i].money > 0 or cleanup then
                table.insert(targets, { key = list[i].key, itemName = list[i].itemName, count = list[i].count, sender = list[i].sender })
            elseif InboxItemCanDelete(i) then empty = empty + 1
            end
        end
    end
    if #targets == 0 then
        if empty > 0 then
            self:SetStatus("没有可收取的附件或金币。" .. self.EmptyLetterNotice(empty))
        else
            self:SetStatus("没有可收取的邮件（货到付款邮件会自动跳过）。")
        end
        return
    end
    local function start()
        local current = self:Snapshot()
        if not self.open or self.job or not self.SameInboxSet(list, current) then
            self:SetStatus("收件箱已发生变化，已取消收取。", true); return
        end
        self.selected, self.readerIndex = {}, nil
        self.job = { kind = "collect", expected = current, targets = targets, pos = 1, total = #targets, confirmed = 0,
            all = all, cleanup = cleanup, skipped = skipped, items = 0, money = 0,
            pause = all and self.collectPause or self.interval, failureRetries = {},
            nextAt = GetTime() + (all and self.collectInterval or self.interval) }
        self:SetStatus("正在收取邮件（自动跳过 COD），随时可点击停止。")
    end
    if cleanup then self:Confirm("收取并删除空信？", "确认删除已清空的邮件（包括信件正文）？\nCOD 邮件将被跳过，删除后的信件无法恢复。", start)
    else start() end
end

function E:ReadLetter(index)
    if self:Busy() or not self.open then return end
    local list = self:Snapshot()
    if not self.SameInbox(list, self.inbox) then self:RefreshInbox(); return end
    self.readerIndex, self.readerKey = index, list[index] and list[index].key
    if not self.readerKey then return end
    local body, stationery, canCopy, isInvoice = GetInboxText(index)
    self.readerBody, self.canCopy, self.isInvoice = body, canCopy, isInvoice
    self.readerBody = self.readerBody or "（无正文，或内容仍在加载中。）"
    self.readerNeedsRefresh = true
    self.bodyPage = 1
    self.dirty = true
end

function E:SingleAction(action)
    if not self:CanAct() then return end
    local index, list = self.readerIndex, self:Snapshot()
    local mail = index and list and list[index]
    if not mail or mail.key ~= self.readerKey then self:SetStatus("该邮件状态已变化，请重新打开。", true); return end
    local title, message
    if action == "item" then
        if not mail.hasItem then return end
        if mail.cod > GetMoney() then self:SetStatus("金币不足，无法支付该货到付款邮件。", true); return end
        if mail.cod > 0 then title, message = "支付货到付款？", "确认向 " .. self.Display(mail.sender) .. " 支付 " .. self.Money(mail.cod) .. " 以获取 " .. self.Display(mail.itemName) .. "？" end
    elseif action == "money" then if mail.money <= 0 then return end
    elseif action == "delete" then
        if mail.hasItem or mail.money > 0 or mail.cod > 0 or not InboxItemCanDelete(index) then self:SetStatus("此处只能删除空信件。", true); return end
        title, message = "删除信件？", "确定永久删除“" .. self.Display(mail.subject) .. "”及其正文内容？"
    elseif action == "return" then
        if not mail.reply or mail.returned or mail.gm or (not mail.hasItem and mail.money == 0) then self:SetStatus("该邮件无法安全退回。", true); return end
        title, message = "退回邮件？", "确认将此邮件及其附件退回给 " .. self.Display(mail.sender) .. "？"
    elseif action == "copy" then if not self.canCopy or mail.copied then return end
    else return end
    local function start()
        if not self.open or self.job or not self.SameInbox(list, self:Snapshot()) then self:SetStatus("收件箱已发生变化，操作已取消。", true); return end
        self.job = { kind = "single", expected = list, targets = { { key = mail.key } }, pos = 1, total = 1,
            action = action, items = 0, money = 0, skipped = 0, nextAt = GetTime() + self.interval }
        self:SetStatus("正在等待邮箱操作确认...")
    end
    if title then self:Confirm(title, message, start) else start() end
end

local functions = { item = "TakeInboxItem", money = "TakeInboxMoney", delete = "DeleteInboxItem", ["return"] = "ReturnInboxItem", copy = "TakeInboxTextItem" }

function E:InboxTransition(job, nowList)
    local p, old = job.pending, job.expected
    local before = p.before
    if self.SameInboxSet(old, nowList) then return "waiting" end
    if (p.action == "delete" or p.action == "return" or
        (p.action == "item" and before.money == 0) or
        (p.action == "money" and not before.hasItem)) and
        self.ExactInboxKeyChange(old, nowList, before.key, nil) then return "done", true end
    local afterKey
    if p.action == "item" then
        afterKey = self.MailKey(before.base, before.money, 0, false, before.copied)
    elseif p.action == "money" then
        afterKey = self.MailKey(before.base, 0, before.cod, before.hasItem, before.copied)
    elseif p.action == "copy" then
        afterKey = self.MailKey(before.base, before.money, before.cod, before.hasItem, true)
    end
    if afterKey and self.ExactInboxKeyChange(old, nowList, before.key, afterKey) then return "done", false, afterKey end
    return "changed"
end

function E:FindInboxTarget(list, target, allowAmbiguous)
    local matches = {}
    for i = #list, 1, -1 do if list[i].key == target.key then table.insert(matches, i) end end
    if #matches == 1 or (#matches > 0 and allowAmbiguous) then
        local index = matches[1]
        return index, list[index]
    end
    if #matches > 1 and target.itemName and target.itemName ~= "" then
        local found
        for _, index in ipairs(matches) do
            local mail = list[index]
            if mail.itemName == target.itemName and mail.count == target.count then
                if found then return nil end
                found = index
            end
        end
        if found then return found, list[found] end
    end
end

function E.InboxAggregates(list)
    local stacks, money = 0, 0
    for _, mail in ipairs(list or {}) do
        if mail.hasItem then stacks = stacks + 1 end
        money = money + (mail.money or 0)
    end
    return #list, stacks, money
end

function E:CountDeletableEmptyLetters(list)
    local empty = 0
    for i, mail in ipairs(list or {}) do
        if mail.cod == 0 and not mail.hasItem and mail.money == 0 and InboxItemCanDelete(i) then
            empty = empty + 1
        end
    end
    return empty
end

function E.EmptyLetterNotice(count)
    count = tonumber(count) or 0
    if count < 1 then return "" end
    return string.format(" 剩余 %d 封空信件（可勾选“删除空信”）。", count)
end

function E:CountRemainingCollectAll(job, list)
    local remaining = 0
    for i = 1, #list do
        local mail = list[i]
        if mail.cod == 0 and not (job.skipKeys and job.skipKeys[mail.key]) then
            if mail.hasItem or mail.money > 0 or (job.cleanup and InboxItemCanDelete(i)) then
                remaining = remaining + 1
            end
        end
    end
    return remaining
end

function E:FindCollectAllAction(job, list)
    local retry = job.retryTarget
    if retry then
        job.retryTarget = nil
        for i = #list, 1, -1 do
            local mail = list[i]
            if mail.cod == 0 and self.CollectActionKey(mail) == retry.actionKey then
                local available = (retry.action == "item" and mail.hasItem) or
                    (retry.action == "money" and mail.money > 0) or
                    (retry.action == "delete" and job.cleanup and InboxItemCanDelete(i))
                if available then return i, mail, retry.action end
            end
        end
    end
    for i = #list, 1, -1 do
        local mail = list[i]
        if mail.cod == 0 and not (job.skipKeys and job.skipKeys[mail.key]) then
            if mail.hasItem then return i, mail, "item" end
            if mail.money > 0 then return i, mail, "money" end
            if job.cleanup and InboxItemCanDelete(i) then return i, mail, "delete" end
        end
    end
end

function E:TickCollectAll(now)
    local job = self.job
    local list = self:Snapshot()
    if not list then return self:Stop("收件箱数据不可用，已安全停止。") end
    local count, stacks, money = self.InboxAggregates(list)
    if job.pending then
        local p = job.pending
        local inboxDone = (p.action == "item" and stacks < p.stacks) or
            (p.action == "money" and money < p.money) or
            (p.action == "delete" and count < p.count)
        local bagDone = p.action == "item" and p.bagCount and p.before.count > 0 and
            (self:CountBagItem(p.before.itemName, p.before.texture) or p.bagCount) >= p.bagCount + p.before.count
        if inboxDone or bagDone then
            if p.action == "item" then job.items = job.items + 1 end
            if p.action == "money" then job.money = job.money + p.before.money end
            if count < p.count then job.completed = (job.completed or 0) + 1 end
            if bagDone and not inboxDone then
                job.skipKeys = job.skipKeys or {}
                job.skipKeys[p.before.key] = true
                job.cacheConfirmed = (job.cacheConfirmed or 0) + 1
            end
            job.pending, job.expected = nil, list
            local remaining = self:CountRemainingCollectAll(job, list)
            job.confirmed = math.max(0, math.min(job.total, job.total - remaining))
            local mayRemove = (p.action == "item" and p.before.money == 0) or
                (p.action == "money" and not p.before.hasItem) or p.action == "delete"
            if inboxDone and mayRemove and count >= p.count then
                job.settleCount, job.settleUntil = p.count, now + self.collectSettle
            else
                job.settleCount, job.settleUntil = nil, nil
            end
            job.nextAt = now + (job.pause or self.collectPause)
            self.inbox = list
            self:SetStatus(string.format("全部收取：已收 %d 组物品，%s。%s", job.items, self.Money(job.money),
                bagDone and not inboxDone and "物品已进背包，跳过旧缓存行。" or "正在扫描当前收件箱。"))
            return
        end
        local limit = p.failureAt and self.collectFailureGrace or self.timeout
        local since = p.failureAt or p.at
        if now - since > limit then
            local actionKey = p.actionKey or self.CollectActionKey(p.before)
            local retries = job.failureRetries and (job.failureRetries[actionKey] or 0) or 0
            if p.failureAt and retries < self.collectRetryLimit then
                job.failureRetries[actionKey] = retries + 1
                job.retryTarget = { actionKey = actionKey, action = p.action }
                job.pending, job.expected = nil, list
                job.nextAt = now + (job.pause or self.collectBackoff)
                self:SetStatus("客户端拒绝了一次请求，将在冷却后重试该邮件一次。", true)
                return
            end
            job.skipKeys = job.skipKeys or {}
            job.skipKeys[p.before.key] = true
            job.failedSkipped = (job.failedSkipped or 0) + 1
            job.pending, job.expected = nil, list
            local remaining = self:CountRemainingCollectAll(job, list)
            job.confirmed = math.max(0, math.min(job.total, job.total - remaining))
            job.nextAt = now + (job.pause or self.collectPause)
            self:SetStatus(p.failureAt and
                "客户端连续两次拒绝同一邮件请求，已跳过并继续处理其他邮件。" or
                "有一封邮件超时未响应，已跳过并继续处理其他邮件。", true)
            return
        end
        if p.failureAt then
            self:SetStatus(string.format("收到 MAIL_FAILED，正等待最多 %d 秒以确认背包或收件箱更新...",
                math.max(0, math.ceil(self.collectFailureGrace - (now - p.failureAt)))))
        end
        job.nextAt = now + self.collectInterval
        return
    end
    if job.settleUntil then
        if count < (job.settleCount or count) or now >= job.settleUntil then
            job.settleCount, job.settleUntil = nil, nil
        else
            job.nextAt = now + self.collectInterval
            return
        end
    end
    local index, mail, action = self:FindCollectAllAction(job, list)
    if not index then
        self.job, self.readerIndex, self.selected = nil, nil, {}
        self.inbox = list
        local empty = not job.cleanup and self:CountDeletableEmptyLetters(list) or 0
        self:SetStatus(string.format("完成：共收取 %d 组物品，%s；跳过 %d 封 COD、%d 封唯一/失败邮件。%s",
            job.items, self.Money(job.money), job.skipped, (job.uniqueSkipped or 0) + (job.failedSkipped or 0),
            ((job.cacheConfirmed or 0) > 0 and (" 其中 " .. job.cacheConfirmed .. " 件物品已在背包确认。") or "") ..
            self.EmptyLetterNotice(empty)))
        return
    end
    job.expected = list
    job.pending = { index = index, action = action, at = now, before = mail,
        actionKey = self.CollectActionKey(mail),
        count = count, stacks = stacks, money = money,
        bagCount = action == "item" and self:CountBagItem(mail.itemName, mail.texture) or nil }
    _G[functions[action]](index)
end

function E:TickInbox(now)
    local job = self.job
    if job.kind == "collect" and job.all then return self:TickCollectAll(now) end
    local list = self:Snapshot()
    if not list then return self:Stop("收件箱数据不可用，已安全停止。") end
    if job.pending then
        local state, removed, afterKey = self:InboxTransition(job, list)
        if state == "changed" then
            self:TraceInboxMismatch(job, list, "pending")
            return self:Stop("收件箱发生意外变化，已停止，请检查邮箱。")
        end
        if state == "waiting" then
            local p = job.pending
            local limit = p.failureAt and self.collectFailureGrace or self.timeout
            local since = p.failureAt or p.at
            if now - since > limit then
                if job.pending.failureReported then
                    local retryKey = p.before.key .. ":" .. p.action
                    local retries = job.failureRetries[retryKey] or 0
                    if retries < self.collectRetryLimit then
                        job.failureRetries[retryKey] = retries + 1
                        job.pending = nil
                        job.nextAt = now + (job.pause or self.collectBackoff)
                        self:SetStatus("客户端拒绝了选中邮件的请求，将在冷却后重试一次。", true)
                        return
                    end
                    job.pending = nil
                    return self:Stop("客户端连续两次拒绝同一选中邮件请求，已停止，请检查该邮件。")
                end
                return self:Stop("未收到邮箱确认，已停止且未重试。")
            end
            job.nextAt = now + self.interval
            return
        end
        local p = job.pending
        if p.action == "money" then job.money = job.money + p.before.money end
        if p.action == "item" then job.items = job.items + 1 end
        job.expected, job.pending = list, nil
        local target = job.targets[job.pos]
        if target and afterKey then target.key = afterKey end
        if removed or job.kind == "single" then
            job.pos = job.pos + 1
        elseif job.kind == "collect" and (p.action == "item" or p.action == "money") then
            if afterKey and p.before and
                ((p.action == "item" and p.before.money == 0) or
                (p.action == "money" and not p.before.hasItem)) then
                job.emptyRow = { index = p.index, key = afterKey, at = now, advanced = false }
            end
        end
        job.nextAt = now + (job.pause or self.interval)
        self.inbox = list
        self:SetStatus(string.format("已收取 %d 组物品，%s（%d/%d 封）。", job.items, self.Money(job.money), job.pos - 1, job.total))
        return
    end
    if not self.SameInboxSet(job.expected, list) then
        local empty = job.emptyRow
        if empty and self.ExactInboxKeyChange(job.expected, list, empty.key, nil) then
            job.expected, job.emptyRow = list, nil
            if not empty.advanced then job.pos = job.pos + 1 end
            job.nextAt = now + (job.pause or self.interval)
            self.inbox = list
            return
        end
        self:TraceInboxMismatch(job, list, "before next")
        return self:Stop("下一项操作前收件箱发生变化，已安全停止。可用 /mailpost debug 查看详情。")
    end
    job.expected = list
    if job.emptyRow then
        local empty = job.emptyRow
        if now - empty.at < self.inboxRemovePause then
            job.nextAt = now + (job.pause or self.interval)
            return
        end
        if job.cleanup then
            job.emptyRow = nil
        elseif not empty.advanced then
            empty.advanced = true
            job.pos = job.pos + 1
            job.nextAt = now + (job.pause or self.interval)
            return
        else
            job.emptyRow = nil
        end
    end
    local target = job.targets[job.pos]
    if not target then
        self.job, self.readerIndex, self.selected = nil, nil, {}
        if job.kind == "single" then self:SetStatus("邮箱操作已确认。")
        else
            local empty = not job.cleanup and self:CountDeletableEmptyLetters(list) or 0
            self:SetStatus(string.format("完成：共收取 %d 组物品，%s；跳过 %d 封 COD、%d 封唯一限制邮件。%s",
                job.items, self.Money(job.money), job.skipped, job.uniqueSkipped or 0, self.EmptyLetterNotice(empty)))
        end
        return
    end
    local index, mail = self:FindInboxTarget(list, target, job.all)
    if not index or not mail then return self:Stop("队列中的某封邮件在操作前发生变化或消失，已安全停止。") end
    local action = job.action
    if job.kind == "collect" then
        if mail.cod > 0 then return self:Stop("邮件变为 COD（货到付款），已停止收取。") end
        if mail.hasItem then action = "item"
        elseif mail.money > 0 then action = "money"
        elseif job.cleanup and InboxItemCanDelete(index) then action = "delete"
        else job.pos = job.pos + 1; job.nextAt = now + (job.pause or self.interval); return end
    end
    job.pending = { index = index, action = action, at = now, before = mail }
    _G[functions[action]](index)
end
