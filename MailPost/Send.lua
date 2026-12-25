local E = MailPost

function E:AddAttachment(bag, slot, fromCursor)
    if not self:CanAct() or self.tab ~= "send" then return false end
    if type(bag) ~= "number" or bag < 0 or bag > 4 then self:SetStatus("只能添加背包中的物品。", true); return false end
    if self:Reserved(bag, slot) then self:SetStatus("该组物品已在队列中。"); return false end
    if #self.attachments >= self.maxAttachments then self:SetStatus("队列最多容纳 21 组物品。", true); return false end
    if self.cod and #self.attachments >= 1 then self:SetStatus("货到付款每次仅支持 1 组物品，请先移除已队列物品。", true); return false end
    local item = self:BagItem(bag, slot)
    if not item then self:SetStatus("该背包格子为空或尚未缓存。", true); return false end
    if item.locked and not fromCursor then self:SetStatus("该物品已锁定，请稍后再试。", true); return false end
    local ok, reason = self:CheckMailable(item)
    if not ok then self:SetStatus(reason, true); return false end
    table.insert(self.attachments, item)
    self:SetStatus("已加入队列 " .. #self.attachments .. "/21 组（每组将作为单独邮件发送）。")
    return true
end

function E:AddSameNameAttachments(bag, slot)
    if not self:CanAct() or self.tab ~= "send" then return 0 end
    local target = self:BagItem(bag, slot)
    if not target then self:SetStatus("该背包格子为空或尚未缓存。", true); return 0 end
    if self.cod then
        return self:AddAttachment(bag, slot) and 1 or 0
    end
    local added, skippedLocked, skippedReason = 0, 0, nil
    for b = 0, 4 do
        for s = 1, GetContainerNumSlots(b) do
            if #self.attachments >= self.maxAttachments then break end
            if not self:Reserved(b, s) then
                local item = self:BagItem(b, s)
                if item and item.name == target.name and item.texture == target.texture then
                    if item.locked then
                        skippedLocked = skippedLocked + 1
                    else
                        local ok, reason = self:CheckMailable(item)
                        if ok then
                            table.insert(self.attachments, item)
                            added = added + 1
                        else
                            skippedReason = reason
                        end
                    end
                end
            end
        end
        if #self.attachments >= self.maxAttachments then break end
    end
    if added > 0 then
        local extra = skippedLocked > 0 and ("（跳过 " .. skippedLocked .. " 组锁定物品）") or ""
        self:SetStatus(string.format("已批量加入 %d 组“%s”，当前队列 %d/21 组。%s",
            added, self.Display(target.name), #self.attachments, extra))
    elseif skippedReason then
        self:SetStatus(skippedReason, true)
    else
        self:SetStatus("背包中没有更多可加入的同名物品。")
    end
    return added
end

function E:DropAttachment()
    if self:Busy() or not self.open or self.tab ~= "send" then return end
    local item = self.cursorOrigin
    if not CursorHasItem() or not item then
        self:SetStatus("请从背包拖入整组物品，或使用“添加物品”按钮。", true); return
    end
    if not self:SameBagItem(item, true) then
        self:SetStatus("拖动的物品堆叠已发生变化，请放回背包后重新选择。", true); return
    end
    if self:AddAttachment(item.bag, item.slot, true) then ClearCursor(); self.cursorOrigin = nil end
end

function E:RemoveAttachment(index)
    if self:Busy() then return end
    table.remove(self.attachments, index)
    self:SetStatus("已从队列移除该物品（物品仍在你的背包中）。")
end

function E:ValidateDraft(draft)
    draft.to = self.Trim(draft.to)
    draft.subject = self.Trim(draft.subject)
    if draft.to == "" or #draft.to > 48 or draft.to:find("[%c|]") then return nil, "请输入有效的收件人姓名（不超过 48 字节）。" end
    if string.lower(draft.to) == string.lower(UnitName("player") or "") then return nil, "不能给自己发送邮件，请更换收件人。" end
    if draft.subject == "" then
        local first = self.attachments[1]
        draft.subject = first and self.Clip(self.Display(first.name):gsub("[%c]", " "), 64) or "[无主题]"
    end
    if #draft.subject > 64 or draft.subject:find("[%c|]") then return nil, "主题不能超过 64 字节，且不能包含控制字符或竖线(|)。" end
    draft.body = draft.body or ""
    if #draft.body > 5000 then return nil, "正文长度不能超过 5000 字节。" end
    if not draft.amount or draft.amount < 0 or draft.amount > 2000000000 or draft.amount ~= math.floor(draft.amount) then return nil, "无效的金币数量。" end
    if draft.cod and (#self.attachments == 0 or draft.amount == 0) then return nil, "货到付款需要附加 1 组物品且金额大于 0。" end
    if draft.cod and #self.attachments > 1 then return nil, "货到付款每次仅支持 1 组物品，请移除多余附件。" end
    local total = math.max(1, #self.attachments)
    local cost = GetSendMailPrice() * total + (not draft.cod and draft.amount or 0)
    if cost > GetMoney() then return nil, "金币不足，无法支付邮资及随信附带的金币。" end
    if CursorHasItem() or CursorHasMoney() or CursorHasSpell() or SpellIsTargeting() then return nil, "请先放下鼠标上的物品、金币或法术瞄准。" end
    if GetSendMailItem() or GetSendMailMoney() > 0 or GetSendMailCOD() > 0 then return nil, "原生邮箱存在未清空的草稿，请先切换原生界面清空。" end
    for _, item in ipairs(self.attachments) do
        if not self:SameBagItem(item) then return nil, "队列中有物品被移动、数量变化或已锁定，请移除后重新选择。" end
    end
    return total
end

function E:StartSend(draft)
    if not self:CanAct() then return end
    local total, errorText = self:ValidateDraft(draft)
    if not total then self:SetStatus(errorText, true); return end
    local queue = {}
    for i, item in ipairs(self.attachments) do queue[i] = item end
    local text = string.format("确认向 %s 发送 %d 封邮件？\n主题：%s\n邮资：%s", self.Display(draft.to), total, self.Display(draft.subject), self.Money(GetSendMailPrice() * total))
    if draft.amount > 0 then
        text = text .. "\n" .. (draft.cod and "货到付款金额：" or "随第一封邮件附带金币：") .. self.Money(draft.amount)
    end
    text = text .. "\n发出的物品和金币无法撤回。"
    self:Confirm("确认发送邮件", text, function()
        if not self.open or self.job or self.sendUncertain then return end
        if #queue ~= #self.attachments then self:SetStatus("附件队列已变化，请重新确认。", true); return end
        for i, item in ipairs(queue) do if self.attachments[i] ~= item then self:SetStatus("附件队列已变化，请重新确认。", true); return end end
        local valid, why = self:ValidateDraft(draft)
        if not valid then self:SetStatus(why, true); return end
        self.job = { kind = "send", queue = queue, draft = draft, total = total, pos = 1, confirmed = 0,
            phase = "prepare", nextAt = GetTime() + self.sendInterval }
        self:SetStatus("正在准备第 1/" .. total .. " 封邮件...")
    end)
end

function E:TickSend(now)
    local job = self.job
    if job.phase == "sending" then
        if now - job.sentAt > self.timeout then self:Stop("发送确认超时。请等待结果或重启客户端，并检查背包后再试（仅重新打开邮箱无法解除此锁）。", true) end
        return
    end
    if job.phase == "settling" then
        local bagPending = job.sentItem and self:SameBagItem(job.sentItem, true)
        local moneyPending = GetMoney() ~= job.expectedBalance
        if not job.reconciled and (bagPending or moneyPending) then
            if now - job.ackAt > self.timeout then
                return self:Stop("客户端报告发送成功，但" .. (bagPending and "背包格子尚未更新" or "邮资/金币余额不匹配") .. "。后续邮件未发送，请重启客户端并检查背包后再试。", true)
            end
            job.nextAt = now + self.sendInterval
            return
        end
        if not job.reconciled then
            job.reconciled, job.confirmed = true, job.confirmed + 1
            if job.sentItem then
                for i = #self.attachments, 1, -1 do
                    if self.attachments[i] == job.sentItem then table.remove(self.attachments, i); break end
                end
            end
            self:TraceMail("Send reconciled")
            self:SetStatus("已确认发送 " .. job.confirmed .. "/" .. job.total .. " 封，准备继续...")
        end
        local pause = job.pos > job.total and self.sendInterval or self.sendPause
        if now < job.ackAt + pause then
            job.nextAt = job.ackAt + pause
            return
        end
        if self.ownsDraft then ClearSendMail(); self.ownsDraft = false end
        job.phase, job.nextAt = "prepare", now + self.sendInterval
        return
    end
    if job.pos > job.total then
        self.job, self.ownsDraft = nil, false
        self:Remember(job.draft.to)
        self:ClearComposer()
        self:SetStatus("已成功向 " .. self.Display(job.draft.to) .. " 发送 " .. job.total .. " 封邮件。")
        return
    end
    if CursorHasItem() or CursorHasMoney() or CursorHasSpell() or SpellIsTargeting() then return self:Stop("鼠标上出现了物品或法术，发送前已停止。") end
    if job.phase == "prepare" then
        for i = job.pos, #job.queue do
            if not self:SameBagItem(job.queue[i]) then return self:Stop("队列中有物品移动、变化或被锁定，发送前已停止。") end
        end
        if GetSendMailItem() or GetSendMailMoney() > 0 or GetSendMailCOD() > 0 then return self:Stop("检测到其他待发附件或金额，已安全停止。") end
        self.ownsDraft = true
        ClearSendMail()
        local item = job.queue[job.pos]
        if item then
            self.preparingCursor = true
            self.original.PickupContainerItem(item.bag, item.slot)
            if not CursorHasItem() then return self:Stop("无法拾取队列中的物品。") end
            ClickSendMailItemButton()
            if self.job ~= job then return end
            if CursorHasItem() then ClearCursor(); return self:Stop("客户端拒绝了该附件，本封邮件未发送。") end
            self.preparingCursor = nil
        end
        job.phase, job.preparedAt, job.nextAt = "verify", now, now + self.sendInterval
        return
    end
    local item = job.queue[job.pos]
    local name, texture, count = GetSendMailItem()
    if item then
        if not name or name ~= item.name or count ~= item.count or texture ~= item.texture or not self:SameBagItem(item, true) then
            return self:Stop("待发附件与选中物品不匹配，本封邮件未发送。")
        end
    elseif name then return self:Stop("检测到意外的待发附件，本封邮件未发送。") end
    local amount = job.pos == 1 and job.draft.amount or 0
    local cost = GetSendMailPrice() * (job.total - job.pos + 1) + (not job.draft.cod and amount or 0)
    if GetMoney() < cost then return self:Stop("金币不足，无法支付剩余邮件费用。") end
    if amount > 0 then
        if job.draft.cod then SetSendMailCOD(amount) else SetSendMailMoney(amount) end
        if self.job ~= job then return end
    end
    local expectedMoney = not job.draft.cod and amount or 0
    local expectedCOD = job.draft.cod and amount or 0
    if GetSendMailMoney() ~= expectedMoney or GetSendMailCOD() ~= expectedCOD then
        return self:Stop("客户端金币/COD 金额校验不匹配：已清空草稿，本封邮件未发送。")
    end
    local suffix = job.total > 1 and string.format(" (第%d/%d封)", job.pos, job.total) or ""
    local subject = self.Clip(job.draft.subject, 64 - #suffix) .. suffix
    job.expectedBalance = GetMoney() - GetSendMailPrice() - expectedMoney
    job.phase, job.sentAt = "sending", now
    self:TraceMail("SendMail")
    self:SetStatus("正在向 " .. self.Display(job.draft.to) .. " 发送第 " .. job.pos .. "/" .. job.total .. " 封...")
    SendMail(job.draft.to, subject, job.draft.body)
end

function E:SendSucceeded()
    local job = self.job
    if self.sendUncertain and not job then
        if self.sendVerificationFailed then
            self:SetStatus("收到新的成功通知，但此前中断的交易未能核实。请重启客户端并检查背包。")
            return
        end
        self.sendUncertain = false
        if self.ownsDraft then ClearSendMail(); self.ownsDraft = false end
        self:SetStatus("已停止的发送请求现已确认成功，请检查背包（队列不会自动继续）。", true)
        return
    end
    if not self.open or not job or job.kind ~= "send" or job.phase ~= "sending" then return end
    local item = job.queue[job.pos]
    job.sentItem, job.ackAt = item, GetTime()
    job.successFailure, job.reconciled = nil, nil
    job.pos, job.phase, job.nextAt = job.pos + 1, "settling", GetTime() + self.sendInterval
    self:SetStatus("第 " .. (job.pos-1) .. "/" .. job.total .. " 封已报告成功，正在核对背包与邮资...")
    self.dirty = true
end
