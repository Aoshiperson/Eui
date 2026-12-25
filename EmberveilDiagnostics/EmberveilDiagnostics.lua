-- EmberveilDiagnostics Version 1.0
-- AddonFileAttribution_LineParserFix2_Candidate
-- SuppressDefaultErrorPopup_Candidate
-- LiveRefresh_AutoFollow_SortTitleLine_CopyDetailsBottomRight_Candidate
-- ErrorSorting_Candidate
-- ErrorSearchFilter_CopyPlacementFix_Candidate
-- CopySelectedError_Candidate
-- ErrorLogManagement_Candidate
-- PreExitRuntimeCommit_Candidate
-- ErrorRowSelectionOutlineCentered_Candidate
-- ErrorListPagination_FrameLevelFix_Candidate
-- ErrorListPagination_Candidate
-- ErrorDeduplicationCapturePathFix_Candidate
-- ErrorDeduplicationStableKey_v2_Candidate
-- ErrorDeduplicationFix_Candidate
-- ErrorSelectionWorkflow_Candidate
-- ErrorDetailsTextReferenceFix_v2_Candidate
-- PanelTitleRefinement_Candidate
-- WorkspaceSelectedErrorDetails_Candidate
-- WorkspaceNoScroll_DirectText_TextRestore_Candidate
-- WorkspaceNoScroll_DirectText_Cleanup_Candidate
-- WorkspaceNoScroll_DirectText_FinalIsolation_Candidate
-- WorkspaceNoScroll_TrueIsolation_Candidate

-- Emberveil Diagnostics
-- Version 0.1.91 RenderRelationshipIsolation v8 Candidate
-- Author: ProgFenis
-- Configuration shell with Bartender-style mover regions.

-- ============================================================================
-- 错误消息字体与字号设置 (可直接修改以下数值)
-- ============================================================================
local DIAGNOSTICS_FONT_PATH = nil          -- 留空 nil 则自动使用系统默认字体，也可填如 "Fonts\\FRIZQT__.TTF"
local DIAGNOSTICS_LIST_FONT_SIZE = 11      -- 左侧错误列表字体大小
local DIAGNOSTICS_DETAIL_FONT_SIZE = 12    -- 右侧错误详情字体大小
local DIAGNOSTICS_COPY_FONT_SIZE = 12      -- 复制弹窗内错误文本字体大小

local function ApplyDiagnosticsFont(widget, fontSize)
    if not widget then return end

    local fontPath = DIAGNOSTICS_FONT_PATH
    if (not fontPath or fontPath == "") and GameFontNormal and GameFontNormal.GetFont then
        fontPath = GameFontNormal:GetFont()
    end
    if not fontPath or fontPath == "" then
        fontPath = "Fonts\\FRIZQT__.TTF"
    end

    if widget.SetFont then
        widget:SetFont(fontPath, tonumber(fontSize) or 12)
    elseif widget.SetFontObject and GameFontNormalSmall then
        widget:SetFontObject(GameFontNormalSmall)
    end
end



-- EarlyLoadBootstrap_Candidate:
-- The companion addon !EmberveilDiagnosticsBootstrap installs the global
-- error handler before the main addon loads. Adopt its startup queue here.
-- A fallback queue/handler is retained so the main addon still functions if
-- the bootstrap companion is unavailable for any reason.
local diagnosticsBootstrap = EmberveilDiagnosticsBootstrap or {}
EmberveilDiagnosticsBootstrap = diagnosticsBootstrap

local diagnosticsEarlyErrors = diagnosticsBootstrap.earlyErrors or {}
diagnosticsBootstrap.earlyErrors = diagnosticsEarlyErrors

local diagnosticsPreviousErrorHandler = diagnosticsBootstrap.previousErrorHandler
local diagnosticsBootstrapHandlerInstalled =
    diagnosticsBootstrap.handlerInstalled and true or false

local function DiagnosticsBootstrapTimestampFallback()
    if type(date) == "function" then
        local ok, value = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok and value then
            return tostring(value)
        end
    end
    return "unknown"
end

local function DiagnosticsBootstrapStackFallback()
    if type(debugstack) == "function" then
        local ok, value = pcall(debugstack, 3)
        if ok and value then
            return tostring(value)
        end
    end
    return "<stack unavailable>"
end

local function DiagnosticsQueueEarlyErrorFallback(message)
    local entry = {
        message = tostring(message or "<unknown Lua error>"),
        stack = DiagnosticsBootstrapStackFallback(),
        source = "main-fallback-bootstrap",
        timestamp = DiagnosticsBootstrapTimestampFallback(),
    }

    table.insert(diagnosticsEarlyErrors, entry)

    while table.getn(diagnosticsEarlyErrors) > 25 do
        table.remove(diagnosticsEarlyErrors, 1)
    end
end

local DiagnosticsQueueEarlyError =
    diagnosticsBootstrap.queueEarlyError
    or DiagnosticsQueueEarlyErrorFallback

local DiagnosticsEarlyErrorHandler =
    diagnosticsBootstrap.errorHandler

if type(DiagnosticsEarlyErrorHandler) ~= "function" then
    DiagnosticsEarlyErrorHandler = function(message)
        DiagnosticsQueueEarlyError(message)
    end

    diagnosticsBootstrap.errorHandler = DiagnosticsEarlyErrorHandler

    if type(seterrorhandler) == "function" then
        local ok = pcall(seterrorhandler, DiagnosticsEarlyErrorHandler)
        diagnosticsBootstrapHandlerInstalled = ok and true or false
        diagnosticsBootstrap.handlerInstalled =
            diagnosticsBootstrapHandlerInstalled
    end
end

EmberveilDiagnosticsDB = EmberveilDiagnosticsDB or {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = 0,
}

if not EmberveilDiagnosticsDB.relativePoint then
    EmberveilDiagnosticsDB.relativePoint = EmberveilDiagnosticsDB.point or "CENTER"
end

-- Runtime-memory error storage.
local diagnosticsRuntimeErrors = {}
local diagnosticsRuntimeReady = false
local diagnosticsRuntimeInitialized = false
local diagnosticsRuntimeLastCapturedError = nil
local diagnosticsRuntimeLastCapturedStack = nil
local diagnosticsPreExitCommitBusy = false
local diagnosticsCommittedOnExit = false

-- AddonFileAttribution_LineParserFix2_Candidate:
-- Derive likely addon/file ownership from the error message first, then the
-- captured stack. Message paths are preferred because they normally point
-- at the actual failing file.
local function DiagnosticsPathSeparatorPosition(value)
    local backslashPos = string.find(value or "", "\\", 1, true)
    local slashPos = string.find(value or "", "/", 1, true)

    if backslashPos and slashPos then
        if backslashPos < slashPos then
            return backslashPos
        end
        return slashPos
    end

    return backslashPos or slashPos
end

local function DiagnosticsExtractAddonPathFromText(value)
    local textValue = tostring(value or "")
    if textValue == "" then
        return nil
    end

    local markers = {
        "Interface\\AddOns\\",
        "Interface/AddOns/",
    }

    for _, marker in ipairs(markers) do
        local markerStart = string.find(textValue, marker, 1, true)

        if markerStart then
            local afterMarker = markerStart + string.len(marker)
            local remainder = string.sub(textValue, afterMarker)
            local separatorPos = DiagnosticsPathSeparatorPosition(remainder)

            if separatorPos and separatorPos > 1 then
                local addonName = string.sub(remainder, 1, separatorPos - 1)
                local tail = string.sub(textValue, markerStart)

                local fileEnd = nil
                local luaStart, luaEnd = string.find(tail, "%.lua")
                local xmlStart, xmlEnd = string.find(tail, "%.xml")

                if luaStart and xmlStart then
                    if luaStart < xmlStart then
                        fileEnd = luaEnd
                    else
                        fileEnd = xmlEnd
                    end
                elseif luaStart then
                    fileEnd = luaEnd
                elseif xmlStart then
                    fileEnd = xmlEnd
                end

                if fileEnd then
                    local cleanFile = string.sub(tail, 1, fileEnd)
                    local afterFile = string.sub(tail, fileEnd + 1)

                    -- Proven client formats include:
                    --   Interface/AddOns/Foo/Foo.lua:2131
                    --   [string "Interface/AddOns/Foo/Foo.lua"]:2131
                    --
                    -- The filename has already been isolated, so simply allow
                    -- any non-colon wrapper punctuation before the first colon,
                    -- then capture the following digits.
                    local sourceLine = string.match(
                        afterFile,
                        "^[^:]*:(%d+)"
                    )

                    if sourceLine then
                        cleanFile = cleanFile .. ":" .. tostring(sourceLine)
                    end

                    return {
                        addonName = tostring(addonName or "Unknown"),
                        sourceFile = tostring(cleanFile or "<unknown file>"),
                        sourceLine = sourceLine,
                    }
                end

                local tokenEnd = nil
                local newlinePos = string.find(tail, "\n", 1, true)
                local spacePos = string.find(tail, " ", 1, true)

                if newlinePos and spacePos then
                    tokenEnd = math.min(newlinePos, spacePos) - 1
                elseif newlinePos then
                    tokenEnd = newlinePos - 1
                elseif spacePos then
                    tokenEnd = spacePos - 1
                else
                    tokenEnd = string.len(tail)
                end

                local sourceFile = string.sub(tail, 1, tokenEnd)
                sourceFile = string.gsub(
                    sourceFile,
                    "[%]%[%(%)%,;]+$",
                    ""
                )

                return {
                    addonName = tostring(addonName or "Unknown"),
                    sourceFile = tostring(sourceFile or "<unknown file>"),
                    sourceLine = nil,
                }
            end
        end
    end

    return nil
end

local function DiagnosticsDeriveAttribution(message, stack)
    local fromMessage = DiagnosticsExtractAddonPathFromText(message)
    if fromMessage then
        return fromMessage
    end

    local stackText = tostring(stack or "")
    local fallbackSelf = nil

    for line in string.gmatch(stackText .. "\n", "(.-)\n") do
        local candidate = DiagnosticsExtractAddonPathFromText(line)

        if candidate then
            if candidate.addonName ~= "EmberveilDiagnostics" then
                return candidate
            end

            if not fallbackSelf then
                fallbackSelf = candidate
            end
        end
    end

    if fallbackSelf then
        return fallbackSelf
    end

    return {
        addonName = "Unknown",
        sourceFile = "<unknown file>",
        sourceLine = nil,
    }
end

local function DiagnosticsCopyErrorRecord(entry)
    if type(entry) ~= "table" then
        return nil
    end

    local attribution = DiagnosticsDeriveAttribution(
        entry.message,
        entry.stack
    )

    return {
        message = entry.message,
        stack = entry.stack,
        source = entry.source,
        addonName = attribution.addonName,
        sourceFile = attribution.sourceFile,
        sourceLine = attribution.sourceLine,
        count = tonumber(entry.count) or 1,
        firstSeen = entry.firstSeen,
        lastSeen = entry.lastSeen,
    }
end

local function DiagnosticsCloneErrors(source)
    local result = {}

    if type(source) == "table" then
        for _, entry in ipairs(source) do
            local copy = DiagnosticsCopyErrorRecord(entry)
            if copy then
                table.insert(result, copy)
            end
        end
    end

    return result
end


-- ErrorDeduplicationFix_Candidate
local function DiagnosticsBuildErrorKey(message, stack)
    return tostring(message or "") .. "\n" .. tostring(stack or "")
end

local function DiagnosticsFindExistingError(message, stack)
    if type(diagnosticsRuntimeErrors) ~= "table" then
        return nil
    end

    local key = DiagnosticsBuildErrorKey(message, stack)

    for i, err in ipairs(diagnosticsRuntimeErrors) do
        if err and DiagnosticsBuildErrorKey(err.message, err.stack) == key then
            return err
        end
    end

    return nil
end

local diagnosticsCaptureBusy = false
local diagnosticsMaxErrors = 100
local diagnosticsHandlerInstalled = false
local RefreshDiagnosticsWorkspace
local RefreshDiagnosticsList
local DiagnosticsHandleLiveCapture

local function DiagnosticsCaptureTimestamp()
    if type(date) == "function" then
        local ok, value = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok and value then return tostring(value) end
    end
    return "unknown"
end

local function DiagnosticsCaptureStack()
    if type(debugstack) == "function" then
        local ok, value = pcall(debugstack, 3)
        if ok and value then return tostring(value) end
    end
    return "<stack unavailable>"
end

local function DiagnosticsCaptureError(message, stackOverride, sourceOverride, timestampOverride)
    if diagnosticsCaptureBusy then return end

    local now = timestampOverride or DiagnosticsCaptureTimestamp()
    local messageText = tostring(message or "<unknown Lua error>")
    local stackText = stackOverride or DiagnosticsCaptureStack()
    local sourceText = sourceOverride or "seterrorhandler"

    -- Before the real SavedVariables table has been copied into runtime
    -- memory, retain errors only in the startup queue.
    if not diagnosticsRuntimeReady then
        table.insert(diagnosticsEarlyErrors, {
            message = messageText,
            stack = stackText,
            source = sourceText,
            timestamp = now,
        })

        while table.getn(diagnosticsEarlyErrors) > 25 do
            table.remove(diagnosticsEarlyErrors, 1)
        end
        return
    end

    diagnosticsCaptureBusy = true

    pcall(function()
        local record = DiagnosticsFindExistingError(messageText, stackText)
        local attribution = DiagnosticsDeriveAttribution(
            messageText,
            stackText
        )

        if record then
            record.count = (tonumber(record.count) or 1) + 1
            record.lastSeen = now

            if not record.stack or record.stack == "<stack unavailable>" then
                record.stack = stackText
            end

            -- Re-derive attribution on every matching capture so a newer
            -- parser can improve previously incomplete metadata.
            record.addonName = attribution.addonName
            record.sourceFile = attribution.sourceFile
            record.sourceLine = attribution.sourceLine
        else
            record = {
                message = messageText,
                stack = stackText,
                source = sourceText,
                addonName = attribution.addonName,
                sourceFile = attribution.sourceFile,
                sourceLine = attribution.sourceLine,
                count = 1,
                firstSeen = now,
                lastSeen = now,
            }

            table.insert(diagnosticsRuntimeErrors, record)
            while table.getn(diagnosticsRuntimeErrors) > diagnosticsMaxErrors do
                table.remove(diagnosticsRuntimeErrors, 1)
            end
        end

        diagnosticsRuntimeLastCapturedError = record.message
        diagnosticsRuntimeLastCapturedStack = record.stack

        if DiagnosticsHandleLiveCapture then
            DiagnosticsHandleLiveCapture(record)
        elseif RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace()
        end
    end)

    diagnosticsCaptureBusy = false
end

local function DiagnosticsErrorHandler(message)
    DiagnosticsCaptureError(message, nil, "seterrorhandler", nil)

    -- SuppressDefaultErrorPopup_Candidate:
    -- Intentionally do not forward to the previous/default global handler.
    -- Emberveil Diagnostics becomes the visible error-reporting surface while
    -- enabled, preventing the client popup from appearing.
end

local function InstallDiagnosticsErrorHandler()
    if type(seterrorhandler) ~= "function" then
        diagnosticsHandlerInstalled = false
        return false
    end

    if type(geterrorhandler) == "function" then
        pcall(function()
            local current = geterrorhandler()
            if current
                and current ~= DiagnosticsErrorHandler
                and current ~= DiagnosticsEarlyErrorHandler then
                diagnosticsPreviousErrorHandler = current
            end
        end)
    end

    local ok = pcall(seterrorhandler, DiagnosticsErrorHandler)
    diagnosticsHandlerInstalled = ok and true or false

    if diagnosticsHandlerInstalled and type(geterrorhandler) == "function" then
        local verified = false
        pcall(function()
            verified = (geterrorhandler() == DiagnosticsErrorHandler)
        end)
        diagnosticsHandlerInstalled = verified and true or false
    end

    if diagnosticsHandlerInstalled and diagnosticsBootstrap then
        diagnosticsBootstrap.mainHandlerActive = true
    end

    return diagnosticsHandlerInstalled
end

local function DiagnosticsCountRuntimeErrors()
    if type(diagnosticsRuntimeErrors) == "table" then
        return table.getn(diagnosticsRuntimeErrors)
    end
    return 0
end

local function DiagnosticsCountSavedErrors()
    if type(EmberveilDiagnosticsDB) == "table"
        and type(EmberveilDiagnosticsDB.errors) == "table" then
        return table.getn(EmberveilDiagnosticsDB.errors)
    end
    return 0
end

local function InitializeDiagnosticsRuntimeErrors()
    if diagnosticsRuntimeInitialized then return end

    local savedErrors = nil
    if type(EmberveilDiagnosticsDB) == "table"
        and type(EmberveilDiagnosticsDB.errors) == "table" then
        savedErrors = EmberveilDiagnosticsDB.errors
    end

    diagnosticsRuntimeErrors = DiagnosticsCloneErrors(savedErrors)
    diagnosticsRuntimeInitialized = true
    diagnosticsRuntimeReady = true

    -- Merge queued startup errors only after the persisted table is available.
    if type(diagnosticsEarlyErrors) == "table"
        and table.getn(diagnosticsEarlyErrors) > 0 then

        local pending = diagnosticsEarlyErrors
        diagnosticsEarlyErrors = {}

        if diagnosticsBootstrap then
            diagnosticsBootstrap.earlyErrors = diagnosticsEarlyErrors
        end

        for i = 1, table.getn(pending) do
            local entry = pending[i]
            if type(entry) == "table" then
                DiagnosticsCaptureError(
                    entry.message,
                    entry.stack,
                    entry.source or "early-bootstrap",
                    entry.timestamp
                )
            end
        end
    end
end

local function CommitDiagnosticsRuntimeErrors(reason)
    if diagnosticsPreExitCommitBusy then return end
    if not diagnosticsRuntimeReady then return end

    diagnosticsPreExitCommitBusy = true

    pcall(function()
        if type(EmberveilDiagnosticsDB) ~= "table" then
            EmberveilDiagnosticsDB = {}
        end

        local runtimeCount = DiagnosticsCountRuntimeErrors()
        local savedBefore = DiagnosticsCountSavedErrors()

        EmberveilDiagnosticsDB.errors = DiagnosticsCloneErrors(diagnosticsRuntimeErrors)
        EmberveilDiagnosticsDB.lastCapturedError = diagnosticsRuntimeLastCapturedError
        EmberveilDiagnosticsDB.lastCapturedStack = diagnosticsRuntimeLastCapturedStack
        EmberveilDiagnosticsDB.lastCapturedCount = runtimeCount

        -- Commit metadata is written only at the same pre-exit boundary.
        EmberveilDiagnosticsDB.lastCommitReason = tostring(reason or "unknown")
        EmberveilDiagnosticsDB.lastCommitRuntimeCount = runtimeCount
        EmberveilDiagnosticsDB.lastCommitSavedBefore = savedBefore
        EmberveilDiagnosticsDB.lastCommitSavedAfter = DiagnosticsCountSavedErrors()
        EmberveilDiagnosticsDB.lastCommitTimestamp = DiagnosticsCaptureTimestamp()
        if reason ~= "PLAYER_LOGOUT_FALLBACK" then
            diagnosticsCommittedOnExit = true
        end
    end)

    diagnosticsPreExitCommitBusy = false
end

local diagnosticsOriginalReloadUI = nil
local diagnosticsOriginalLogout = nil
local diagnosticsOriginalQuit = nil
local diagnosticsReloadUIWrapper = nil
local diagnosticsLogoutWrapper = nil
local diagnosticsQuitWrapper = nil

diagnosticsReloadUIWrapper = function()
    CommitDiagnosticsRuntimeErrors("ReloadUI")
    if diagnosticsOriginalReloadUI then
        return diagnosticsOriginalReloadUI()
    end
end

diagnosticsLogoutWrapper = function()
    CommitDiagnosticsRuntimeErrors("Logout")
    if diagnosticsOriginalLogout then
        return diagnosticsOriginalLogout()
    end
end

diagnosticsQuitWrapper = function()
    CommitDiagnosticsRuntimeErrors("Quit")
    if diagnosticsOriginalQuit then
        return diagnosticsOriginalQuit()
    end
end

local function InstallDiagnosticsExitWrappers()
    if type(ReloadUI) == "function" and ReloadUI ~= diagnosticsReloadUIWrapper then
        diagnosticsOriginalReloadUI = ReloadUI
        ReloadUI = diagnosticsReloadUIWrapper
    end

    if type(Logout) == "function" and Logout ~= diagnosticsLogoutWrapper then
        diagnosticsOriginalLogout = Logout
        Logout = diagnosticsLogoutWrapper
    end

    if type(Quit) == "function" and Quit ~= diagnosticsQuitWrapper then
        diagnosticsOriginalQuit = Quit
        Quit = diagnosticsQuitWrapper
    end
end

InstallDiagnosticsErrorHandler()

local diagnosticsStatusFrame = CreateFrame("Frame")
diagnosticsStatusFrame:RegisterEvent("ADDON_LOADED")
diagnosticsStatusFrame:RegisterEvent("VARIABLES_LOADED")
diagnosticsStatusFrame:RegisterEvent("PLAYER_LOGIN")
diagnosticsStatusFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
diagnosticsStatusFrame:RegisterEvent("PLAYER_LOGOUT")

diagnosticsStatusFrame:SetScript("OnEvent", function()
    local eventName = event or arg1

    if eventName == "PLAYER_LOGOUT" then
        -- Fallback only; the normal path commits before ReloadUI/Logout/Quit.
        if not diagnosticsCommittedOnExit then
            CommitDiagnosticsRuntimeErrors("PLAYER_LOGOUT_FALLBACK")
        end
        return
    end

    InstallDiagnosticsErrorHandler()
    InstallDiagnosticsExitWrappers()

    if eventName == "VARIABLES_LOADED"
        or eventName == "PLAYER_LOGIN"
        or eventName == "PLAYER_ENTERING_WORLD" then
        InitializeDiagnosticsRuntimeErrors()
    end
end)

-- Reassert global handler ownership and pre-exit wrappers if another addon
-- replaces them later in the session.
local diagnosticsWatchElapsed = 0

diagnosticsStatusFrame:SetScript("OnUpdate", function(self, elapsed)
    local delta = tonumber(elapsed) or tonumber(arg1) or 0
    diagnosticsWatchElapsed = diagnosticsWatchElapsed + delta

    if diagnosticsWatchElapsed < 2 then return end
    diagnosticsWatchElapsed = 0

    if type(geterrorhandler) == "function" then
        local ok, current = pcall(geterrorhandler)
        if ok and current ~= DiagnosticsErrorHandler then
            InstallDiagnosticsErrorHandler()
        end
    end

    InstallDiagnosticsExitWrappers()
end)

local window

local function SavePosition()
    if not window then return end

    local wx, wy = window:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not wx or not wy or not ux or not uy then
        return
    end

    EmberveilDiagnosticsDB.point = "CENTER"
    EmberveilDiagnosticsDB.relativePoint = "CENTER"
    EmberveilDiagnosticsDB.x = wx - ux
    EmberveilDiagnosticsDB.y = wy - uy
end

local function RestorePosition()
    window:ClearAllPoints()
    window:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        EmberveilDiagnosticsDB.x or 0,
        EmberveilDiagnosticsDB.y or 0
    )
end

local function CenterWindow()
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    SavePosition()
end

local function EnsureWindowOnScreen()
    if not window or not UIParent then return end
    local left, right = window:GetLeft(), window:GetRight()
    local top, bottom = window:GetTop(), window:GetBottom()
    local uiWidth, uiHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if not left or not right or not top or not bottom or not uiWidth or not uiHeight then return end
    if left < 0 or right > uiWidth or bottom < 0 or top > uiHeight then
        CenterWindow()
    end
end

local function MakeMover(parent, point1, point2)
    local mover = CreateFrame("Button", nil, parent)
    mover:SetPoint(point1[1], point1[2], point1[3], point1[4], point1[5])
    mover:SetPoint(point2[1], point2[2], point2[3], point2[4], point2[5])
    mover:RegisterForDrag("LeftButton")

    mover:SetScript("OnDragStart", function()
        window:StartMoving()
    end)

    mover:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        SavePosition()
    end)

    return mover
end

local function CreateWindow()

-- ErrorDetailsTextReferenceFix_v2_LocalAlias
-- Workspace text object remains managed by the no-scroll UI branch.
    if window then return end

    window = CreateFrame("Frame", "EmberveilDiagnosticsWindow", UIParent)
    window:SetWidth(760)
    window:SetHeight(520)
    window:SetMovable(true)
    window:SetToplevel(true)
    window:SetFrameStrata("DIALOG")

    RestorePosition()

    local bg = window:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(0.08, 0.08, 0.08, 0.78)


    -- Native WoW-style close button.
    local closeButton = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -6, -6)
    closeButton:SetScript("OnClick", function()
        window:Hide()
    end)

    local title = window:CreateFontString(nil, "OVERLAY")
    title:SetPoint("TOP", 0, -18)
    title:SetText("Emberveil Diagnostics")

    -- Drag regions: title and empty shell only.
    local headerMover = MakeMover(
        window,
        {"TOPLEFT", window, "TOPLEFT", 0, 0},
        {"TOPRIGHT", window, "TOPRIGHT", 0, -55}
    )

    local bottomMover = MakeMover(
        window,
        {"BOTTOMLEFT", window, "BOTTOMLEFT", 0, 0},
        {"BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 45}
    )
        closeButton:SetFrameLevel(window:GetFrameLevel() + 10)
    local left = CreateFrame("Frame", nil, window)
    left:SetPoint("TOPLEFT", 18, -95)
    left:SetWidth(190)
    left:SetHeight(330)

    local lbg = left:CreateTexture(nil, "BACKGROUND")
    lbg:SetAllPoints()
    lbg:SetTexture(0.03, 0.03, 0.03, 0.55)

    local right = CreateFrame("Frame", nil, window)
    right:SetPoint("TOPRIGHT", -18, -95)
    right:SetWidth(510)
    right:SetHeight(330)

    local rbg = right:CreateTexture(nil, "BACKGROUND")
    rbg:SetAllPoints()
    rbg:SetTexture(0.03, 0.03, 0.03, 0.45)

    local lt = left:CreateFontString(nil, "OVERLAY")
    lt:SetPoint("BOTTOMLEFT", left, "TOPLEFT", 12, 4)
    lt:SetText("Errors")

    local rt = right:CreateFontString(nil, "OVERLAY")
    rt:SetPoint("BOTTOMLEFT", right, "TOPLEFT", 12, 4)
    rt:SetText("Error Details")


    -- ErrorListPagination_Candidate
    -- Paginated Errors list. No ScrollFrame is used.
    local selectedDiagnosticIndex = nil
    local diagnosticRows = {}
    local diagnosticsPage = 1
    local diagnosticRowsPerPage = 14
    local diagnosticsSearchQuery = ""
    local diagnosticsSortMode = "Newest First"

    -- LiveRefresh_AutoFollow_SortTitleLine_CopyDetailsBottomRight_Candidate:
    local function DiagnosticsTrimQuery(value)
        local query = string.lower(tostring(value or ""))
        query = string.gsub(query, "^%s+", "")
        query = string.gsub(query, "%s+$", "")
        return query
    end

    local function DiagnosticsEntryMatchesQuery(errorIndex, entry, query)
        if query == "" then
            return true
        end
        if type(entry) ~= "table" then
            return false
        end

        local haystack = string.lower(
            "error " .. tostring(errorIndex)
            .. "\n" .. tostring(entry.message or "")
            .. "\n" .. tostring(entry.stack or "")
            .. "\n" .. tostring(entry.source or "")
            .. "\n" .. tostring(entry.addonName or "")
            .. "\n" .. tostring(entry.sourceFile or "")
            .. "\n" .. tostring(entry.sourceLine or "")
        )

        return string.find(haystack, query, 1, true) ~= nil
    end

    local function DiagnosticsEntryMatchesCurrentSearch(errorIndex)
        if type(diagnosticsRuntimeErrors) ~= "table" then
            return false
        end
        local query = DiagnosticsTrimQuery(diagnosticsSearchQuery)
        return DiagnosticsEntryMatchesQuery(errorIndex, diagnosticsRuntimeErrors[errorIndex], query)
    end

    -- ErrorSorting_Candidate:
    -- Display-only sort modes. Underlying runtime error records keep their
    -- original indices and are never reordered.
    local diagnosticsSortModes = {
        "Newest First",
        "Oldest First",
        "Highest Count",
        "Error Number",
    }

    local function DiagnosticsGetSortTimestamp(entry)
        if type(entry) ~= "table" then return "" end
        return tostring(entry.lastSeen or entry.firstSeen or "")
    end

    local function SortFilteredDiagnosticIndices(indices)
        if type(indices) ~= "table" then return indices end

        table.sort(indices, function(a, b)
            local entryA = diagnosticsRuntimeErrors[a]
            local entryB = diagnosticsRuntimeErrors[b]

            if diagnosticsSortMode == "Newest First" then
                local timeA = DiagnosticsGetSortTimestamp(entryA)
                local timeB = DiagnosticsGetSortTimestamp(entryB)

                if timeA == timeB then
                    return a > b
                end

                return timeA > timeB

            elseif diagnosticsSortMode == "Oldest First" then
                local timeA = DiagnosticsGetSortTimestamp(entryA)
                local timeB = DiagnosticsGetSortTimestamp(entryB)

                if timeA == timeB then
                    return a < b
                end

                return timeA < timeB

            elseif diagnosticsSortMode == "Highest Count" then
                local countA = type(entryA) == "table"
                    and (tonumber(entryA.count) or 1)
                    or 0
                local countB = type(entryB) == "table"
                    and (tonumber(entryB.count) or 1)
                    or 0

                if countA == countB then
                    local timeA = DiagnosticsGetSortTimestamp(entryA)
                    local timeB = DiagnosticsGetSortTimestamp(entryB)

                    if timeA == timeB then
                        return a > b
                    end

                    return timeA > timeB
                end

                return countA > countB
            end

            -- Error Number
            return a < b
        end)

        return indices
    end

    -- ErrorSearchFilter_CopyPlacementFix_Candidate:
    -- Display-only filtering across error number, message, stack, and source.
    local function BuildFilteredDiagnosticIndices()
        local result = {}

        if type(diagnosticsRuntimeErrors) ~= "table" then
            return result
        end

        local query = DiagnosticsTrimQuery(diagnosticsSearchQuery)

        for i, entry in ipairs(diagnosticsRuntimeErrors) do
            if DiagnosticsEntryMatchesQuery(i, entry, query) then
                table.insert(result, i)
            end
        end

        SortFilteredDiagnosticIndices(result)
        return result
    end

    local searchLabel = left:CreateFontString(nil, "OVERLAY")
    searchLabel:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -10)
    searchLabel:SetFontObject(GameFontNormal)
    searchLabel:SetText("Search:")

    local searchEditBox = CreateFrame("EditBox", nil, left)
    searchEditBox:SetWidth(88)
    searchEditBox:SetHeight(18)
    searchEditBox:SetPoint("TOPLEFT", left, "TOPLEFT", 58, -7)
    if searchEditBox.SetAutoFocus then
        searchEditBox:SetAutoFocus(false)
    end
    if searchEditBox.SetMaxLetters then
        searchEditBox:SetMaxLetters(80)
    end
    if searchEditBox.SetFontObject then
        searchEditBox:SetFontObject(ChatFontNormal)
    end
    if searchEditBox.SetTextColor then
        searchEditBox:SetTextColor(1, 1, 1)
    end

    local searchBg = searchEditBox:CreateTexture(nil, "BACKGROUND")
    searchBg:SetAllPoints()
    searchBg:SetTexture(0, 0, 0, 0.65)

    local searchTop = searchEditBox:CreateTexture(nil, "ARTWORK")
    searchTop:SetTexture(0.65, 0.65, 0.65)
    searchTop:SetPoint("TOPLEFT", searchEditBox, "TOPLEFT", 0, 0)
    searchTop:SetPoint("TOPRIGHT", searchEditBox, "TOPRIGHT", 0, 0)
    searchTop:SetHeight(1)

    local searchBottom = searchEditBox:CreateTexture(nil, "ARTWORK")
    searchBottom:SetTexture(0.65, 0.65, 0.65)
    searchBottom:SetPoint("BOTTOMLEFT", searchEditBox, "BOTTOMLEFT", 0, 0)
    searchBottom:SetPoint("BOTTOMRIGHT", searchEditBox, "BOTTOMRIGHT", 0, 0)
    searchBottom:SetHeight(1)

    local searchLeft = searchEditBox:CreateTexture(nil, "ARTWORK")
    searchLeft:SetTexture(0.65, 0.65, 0.65)
    searchLeft:SetPoint("TOPLEFT", searchEditBox, "TOPLEFT", 0, 0)
    searchLeft:SetPoint("BOTTOMLEFT", searchEditBox, "BOTTOMLEFT", 0, 0)
    searchLeft:SetWidth(1)

    local searchRight = searchEditBox:CreateTexture(nil, "ARTWORK")
    searchRight:SetTexture(0.65, 0.65, 0.65)
    searchRight:SetPoint("TOPRIGHT", searchEditBox, "TOPRIGHT", 0, 0)
    searchRight:SetPoint("BOTTOMRIGHT", searchEditBox, "BOTTOMRIGHT", 0, 0)
    searchRight:SetWidth(1)

    local searchClearButton = CreateFrame("Button", nil, left)
    searchClearButton:SetWidth(28)
    searchClearButton:SetHeight(18)
    searchClearButton:SetPoint("TOPRIGHT", left, "TOPRIGHT", -8, -7)

    local searchClearText = searchClearButton:CreateFontString(nil, "OVERLAY")
    searchClearText:SetPoint("CENTER", searchClearButton, "CENTER", 0, 0)
    searchClearText:SetFontObject(GameFontNormal)
    searchClearText:SetText("X")

    -- ErrorRowSelectionOutlineCentered_Candidate:
    -- Show a thin outline centered around the selected error row's visible text.
    local function SetDiagnosticRowSelected(row, isSelected)
        if not row or type(row.selectionOutline) ~= "table" then return end

        for _, texture in ipairs(row.selectionOutline) do
            if texture then
                if isSelected then
                    texture:Show()
                else
                    texture:Hide()
                end
            end
        end
    end

    local function RefreshDiagnosticSelectionOutline()
        for _, row in ipairs(diagnosticRows) do
            if row then
                SetDiagnosticRowSelected(
                    row,
                    row.errorIndex == selectedDiagnosticIndex
                )
            end
        end
    end

    local previousPageButton = CreateFrame("Button", nil, window)
    previousPageButton:SetWidth(72)
    previousPageButton:SetHeight(20)
    previousPageButton:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -8)
    if previousPageButton.SetFrameLevel and window.GetFrameLevel then
        previousPageButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    local previousPageText = previousPageButton:CreateFontString(nil, "OVERLAY")
    previousPageText:SetPoint("CENTER", previousPageButton, "CENTER", 0, 0)
    previousPageText:SetFontObject(GameFontNormal)
    previousPageText:SetText("< Previous")

    local nextPageButton = CreateFrame("Button", nil, window)
    nextPageButton:SetWidth(62)
    nextPageButton:SetHeight(20)
    nextPageButton:SetPoint("TOPRIGHT", left, "BOTTOMRIGHT", 0, -8)
    if nextPageButton.SetFrameLevel and window.GetFrameLevel then
        nextPageButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    local nextPageText = nextPageButton:CreateFontString(nil, "OVERLAY")
    nextPageText:SetPoint("CENTER", nextPageButton, "CENTER", 0, 0)
    nextPageText:SetFontObject(GameFontNormal)
    nextPageText:SetText("Next >")

    local pageIndicator = window:CreateFontString(nil, "OVERLAY")
    pageIndicator:SetPoint("TOP", left, "BOTTOM", 0, -12)
    pageIndicator:SetFontObject(GameFontNormal)
    pageIndicator:SetText("Page 1 of 1")

    -- ErrorLogManagement_Candidate:
    -- Runtime-only log management controls. Persistence still occurs only at
    -- the approved pre-exit commit boundaries.
    local clearSelectedButton = CreateFrame("Button", nil, window)
    clearSelectedButton:SetWidth(96)
    clearSelectedButton:SetHeight(18)
    clearSelectedButton:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -32)
    if clearSelectedButton.SetFrameLevel and window.GetFrameLevel then
        clearSelectedButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    local clearSelectedText = clearSelectedButton:CreateFontString(nil, "OVERLAY")
    clearSelectedText:SetPoint("CENTER", clearSelectedButton, "CENTER", 0, 0)
    clearSelectedText:SetFontObject(GameFontNormal)
    clearSelectedText:SetText("Clear Selected")

    local clearAllButton = CreateFrame("Button", nil, window)
    clearAllButton:SetWidth(72)
    clearAllButton:SetHeight(18)
    clearAllButton:SetPoint("TOPRIGHT", left, "BOTTOMRIGHT", 0, -32)
    if clearAllButton.SetFrameLevel and window.GetFrameLevel then
        clearAllButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    local clearAllText = clearAllButton:CreateFontString(nil, "OVERLAY")
    clearAllText:SetPoint("CENTER", clearAllButton, "CENTER", 0, 0)
    clearAllText:SetFontObject(GameFontNormal)
    clearAllText:SetText("Clear All")
    if clearAllText.SetTextColor then
        clearAllText:SetTextColor(1, 0.35, 0.35)
    end

    local clearAllConfirmArmed = false

    local function ResetClearAllConfirmation()
        clearAllConfirmArmed = false
        clearAllText:SetText("Clear All")
        if clearAllText.SetTextColor then
            clearAllText:SetTextColor(1, 0.35, 0.35)
        end
    end

    RefreshDiagnosticsList = function()
        for i, row in ipairs(diagnosticRows) do
            if row then
                row:Hide()
            end
        end

        diagnosticRows = {}

        if type(diagnosticsRuntimeErrors) ~= "table" then
            pageIndicator:SetText("Page 1 of 1")
            return
        end

        local filteredIndices = BuildFilteredDiagnosticIndices()
        local total = table.getn(filteredIndices)
        local totalPages = 1

        if total > 0 then
            totalPages = math.floor((total - 1) / diagnosticRowsPerPage) + 1
        end

        if diagnosticsPage < 1 then diagnosticsPage = 1 end
        if diagnosticsPage > totalPages then diagnosticsPage = totalPages end

        pageIndicator:SetText(
            "Page " .. tostring(diagnosticsPage) .. " of " .. tostring(totalPages)
        )

        local firstIndex = ((diagnosticsPage - 1) * diagnosticRowsPerPage) + 1
        local lastIndex = firstIndex + diagnosticRowsPerPage - 1
        if lastIndex > total then lastIndex = total end

        local visibleRow = 0

        for filteredPosition = firstIndex, lastIndex do
            local errorIndex = filteredIndices[filteredPosition]
            local row = CreateFrame("Button", nil, left)
            row:SetWidth(170)
            row:SetHeight(20)
            row:SetPoint("TOPLEFT", 12, -34 - (visibleRow * 20))
            row.errorIndex = errorIndex

            local rowText = row:CreateFontString(nil, "OVERLAY")
            rowText:SetPoint("TOPLEFT", 0, 0)
            rowText:SetWidth(170)
            rowText:SetJustifyH("LEFT")
            ApplyDiagnosticsFont(rowText, DIAGNOSTICS_LIST_FONT_SIZE)
            rowText:SetTextColor(1, 0.82, 0)
            local rowEntry = diagnosticsRuntimeErrors[errorIndex]
            local rowAddon = "Unknown"
            local rowMessage = ""

            if type(rowEntry) == "table" then
                rowAddon = tostring(rowEntry.addonName or "Unknown")
                rowMessage = tostring(rowEntry.message or "")
            end

            if string.len(rowAddon) > 12 then
                rowAddon = string.sub(rowAddon, 1, 12)
            end

            rowText:SetText(
                "Error " .. tostring(errorIndex)
                .. " [" .. rowAddon .. "]: "
                .. string.sub(rowMessage, 1, 16)
            )

            local outlineWidth = 166
            if rowText.GetStringWidth then
                local measuredWidth = rowText:GetStringWidth() or 0
                if measuredWidth > 0 then
                    outlineWidth = measuredWidth + 8
                end
            end
            if outlineWidth > 176 then outlineWidth = 176 end
            if outlineWidth < 24 then outlineWidth = 24 end

            local selectionBox = CreateFrame("Frame", nil, row)
            selectionBox:SetWidth(outlineWidth)
            selectionBox:SetHeight(18)
            selectionBox:SetPoint("LEFT", rowText, "LEFT", -4, 0)
            if selectionBox.SetFrameLevel and row.GetFrameLevel then
                selectionBox:SetFrameLevel((row:GetFrameLevel() or 0) + 1)
            end

            local selectionTop = selectionBox:CreateTexture(nil, "ARTWORK")
            selectionTop:SetTexture(1, 0.82, 0)
            selectionTop:SetAlpha(0.9)
            selectionTop:SetPoint("TOPLEFT", selectionBox, "TOPLEFT", 0, 0)
            selectionTop:SetPoint("TOPRIGHT", selectionBox, "TOPRIGHT", 0, 0)
            selectionTop:SetHeight(1)

            local selectionBottom = selectionBox:CreateTexture(nil, "ARTWORK")
            selectionBottom:SetTexture(1, 0.82, 0)
            selectionBottom:SetAlpha(0.9)
            selectionBottom:SetPoint("BOTTOMLEFT", selectionBox, "BOTTOMLEFT", 0, 0)
            selectionBottom:SetPoint("BOTTOMRIGHT", selectionBox, "BOTTOMRIGHT", 0, 0)
            selectionBottom:SetHeight(1)

            local selectionLeft = selectionBox:CreateTexture(nil, "ARTWORK")
            selectionLeft:SetTexture(1, 0.82, 0)
            selectionLeft:SetAlpha(0.9)
            selectionLeft:SetPoint("TOPLEFT", selectionBox, "TOPLEFT", 0, 0)
            selectionLeft:SetPoint("BOTTOMLEFT", selectionBox, "BOTTOMLEFT", 0, 0)
            selectionLeft:SetWidth(1)

            local selectionRight = selectionBox:CreateTexture(nil, "ARTWORK")
            selectionRight:SetTexture(1, 0.82, 0)
            selectionRight:SetAlpha(0.9)
            selectionRight:SetPoint("TOPRIGHT", selectionBox, "TOPRIGHT", 0, 0)
            selectionRight:SetPoint("BOTTOMRIGHT", selectionBox, "BOTTOMRIGHT", 0, 0)
            selectionRight:SetWidth(1)

            row.selectionOutline = {
                selectionTop,
                selectionBottom,
                selectionLeft,
                selectionRight,
            }

            SetDiagnosticRowSelected(row, false)

            row.text = rowText
            row:SetScript("OnClick", function()
                selectedDiagnosticIndex = errorIndex
                RefreshDiagnosticSelectionOutline()

                if RefreshDiagnosticsWorkspace then
                    RefreshDiagnosticsWorkspace(errorIndex)
                end
            end)

            row:SetScript("OnEnter", function()
                rowText:SetTextColor(1, 1, 0)
            end)

            row:SetScript("OnLeave", function()
                rowText:SetTextColor(1, 0.82, 0)
            end)

            diagnosticRows[visibleRow + 1] = row
            row:Show()
            visibleRow = visibleRow + 1
        end

        RefreshDiagnosticSelectionOutline()
    end

    local function RefreshSearchSelection()
        local filteredIndices = BuildFilteredDiagnosticIndices()

        if diagnosticsSearchQuery ~= "" then
            local selectedMatches = false

            for _, errorIndex in ipairs(filteredIndices) do
                if errorIndex == selectedDiagnosticIndex then
                    selectedMatches = true
                    break
                end
            end

            if not selectedMatches then
                selectedDiagnosticIndex = filteredIndices[1]
            end
        elseif selectedDiagnosticIndex == nil
            and type(diagnosticsRuntimeErrors) == "table"
            and table.getn(diagnosticsRuntimeErrors) > 0 then
            selectedDiagnosticIndex = 1
        end
    end

    local function DiagnosticsPageForError(errorIndex)
        local filteredIndices = BuildFilteredDiagnosticIndices()

        for position, candidateIndex in ipairs(filteredIndices) do
            if candidateIndex == errorIndex then
                return math.floor((position - 1) / diagnosticRowsPerPage) + 1
            end
        end

        return nil
    end

    DiagnosticsHandleLiveCapture = function(record)
        if not window or not window:IsShown() then
            return
        end

        local errorIndex = nil

        if type(diagnosticsRuntimeErrors) == "table" then
            for i, candidate in ipairs(diagnosticsRuntimeErrors) do
                if candidate == record then
                    errorIndex = i
                    break
                end
            end
        end

        if errorIndex
            and DiagnosticsEntryMatchesCurrentSearch(errorIndex) then

            selectedDiagnosticIndex = errorIndex

            local targetPage = DiagnosticsPageForError(errorIndex)
            if targetPage then
                diagnosticsPage = targetPage
            end
        end

        if RefreshDiagnosticsList then
            RefreshDiagnosticsList()
        end

        if RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace(selectedDiagnosticIndex)
        end
    end

    local function ApplyDiagnosticsSearch()
        diagnosticsSearchQuery = string.lower(
            tostring(searchEditBox:GetText() or "")
        )
        diagnosticsSearchQuery = string.gsub(diagnosticsSearchQuery, "^%s+", "")
        diagnosticsSearchQuery = string.gsub(diagnosticsSearchQuery, "%s+$", "")

        diagnosticsPage = 1
        RefreshSearchSelection()
        RefreshDiagnosticsList()

        if RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace(selectedDiagnosticIndex)
        end
    end

    searchEditBox:SetScript("OnTextChanged", function()
        ApplyDiagnosticsSearch()
    end)

    local function ClearDiagnosticsSearch()
        searchEditBox:SetText("")
        diagnosticsSearchQuery = ""
        diagnosticsPage = 1

        if searchEditBox.ClearFocus then
            searchEditBox:ClearFocus()
        end

        RefreshSearchSelection()
        RefreshDiagnosticsList()

        if RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace(selectedDiagnosticIndex)
        end
    end

    searchEditBox:SetScript("OnEscapePressed", function()
        ClearDiagnosticsSearch()
    end)

    searchClearButton:SetScript("OnClick", function()
        ClearDiagnosticsSearch()
    end)

    previousPageButton:SetScript("OnClick", function()
        if diagnosticsPage > 1 then
            diagnosticsPage = diagnosticsPage - 1
            RefreshDiagnosticsList()
        end
    end)

    nextPageButton:SetScript("OnClick", function()
        if type(diagnosticsRuntimeErrors) ~= "table" then
            return
        end

        local filteredIndices = BuildFilteredDiagnosticIndices()
        local total = table.getn(filteredIndices)
        local totalPages = 1

        if total > 0 then
            totalPages = math.floor((total - 1) / diagnosticRowsPerPage) + 1
        end

        if diagnosticsPage < totalPages then
            diagnosticsPage = diagnosticsPage + 1
            RefreshDiagnosticsList()
        end
    end)

    -- Initialize the first available selection without changing the page.
    if selectedDiagnosticIndex == nil
        and type(diagnosticsRuntimeErrors) == "table"
        and table.getn(diagnosticsRuntimeErrors) > 0 then
        selectedDiagnosticIndex = 1
    end

    -- v0.1.52: read-only Workspace error display using a plain ScrollFrame child.
    local workspaceText = right:CreateFontString(nil, "OVERLAY")
    workspaceText:SetDrawLayer("OVERLAY", 5)
    workspaceText:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -10)
    workspaceText:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -10, 10)
    workspaceText:SetJustifyH("LEFT")
    workspaceText:SetJustifyV("TOP")
    ApplyDiagnosticsFont(workspaceText, DIAGNOSTICS_DETAIL_FONT_SIZE)
    workspaceText:SetTextColor(1, 1, 1)

    local function FormatDiagnosticsWorkspaceError(index)
        if type(diagnosticsRuntimeErrors) ~= "table" then
            return "No captured errors."
        end

        local total = table.getn(diagnosticsRuntimeErrors)
        if total < 1 then
            return "No captured errors."
        end

        local selected = index or selectedDiagnosticIndex

        if selected == nil then
            if diagnosticsSearchQuery ~= "" then
                return "No matching errors."
            end
            return "No captured errors."
        end

        local entry = diagnosticsRuntimeErrors[selected]
        if type(entry) ~= "table" then
            if diagnosticsSearchQuery ~= "" then
                return "No matching errors."
            end
            return "No captured errors."
        end

        local lines = {}
        table.insert(lines, "Error " .. tostring(selected) .. " of " .. tostring(total))
        table.insert(lines, "")
        table.insert(lines, "Message:")
        table.insert(lines, tostring(entry.message or "<no message>"))
        table.insert(lines, "")
        table.insert(
            lines,
            "Addon: " .. tostring(entry.addonName or "Unknown")
        )
        table.insert(
            lines,
            "File: " .. tostring(entry.sourceFile or "<unknown file>")
        )
        table.insert(lines, "")
        table.insert(lines, "Count: " .. tostring(entry.count or 1))
        table.insert(lines, "First Seen: " .. tostring(entry.firstSeen or "unknown"))
        table.insert(lines, "Last Seen: " .. tostring(entry.lastSeen or "unknown"))
        table.insert(lines, "")
        table.insert(lines, "Stack:")
        table.insert(lines, tostring(entry.stack or "<stack unavailable>"))
        return table.concat(lines, "\n")
    end

    -- CopySelectedError_Candidate:
    -- Dedicated selectable copy window. No ScrollFrame is introduced.
    local copySelectedButton = CreateFrame("Button", nil, window)
    copySelectedButton:SetWidth(96)
    copySelectedButton:SetHeight(18)
    copySelectedButton:SetPoint("TOPRIGHT", right, "BOTTOMRIGHT", 0, -8)
    if copySelectedButton.SetFrameLevel and window.GetFrameLevel then
        copySelectedButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    -- Sort control aligned on the same line as the Errors title.
    local sortButton = CreateFrame("Button", nil, window)
    sortButton:SetWidth(122)
    sortButton:SetHeight(18)
    sortButton:SetPoint("BOTTOMRIGHT", left, "TOPRIGHT", -4, 2)
    if sortButton.SetFrameLevel and window.GetFrameLevel then
        sortButton:SetFrameLevel((window:GetFrameLevel() or 0) + 20)
    end

    local sortButtonText = sortButton:CreateFontString(nil, "OVERLAY")
    sortButtonText:SetPoint("CENTER", sortButton, "CENTER", 0, 0)
    sortButtonText:SetFontObject(GameFontNormal)
    sortButtonText:SetText("Sort: Newest First")

    local copySelectedText = copySelectedButton:CreateFontString(nil, "OVERLAY")
    copySelectedText:SetPoint("CENTER", copySelectedButton, "CENTER", 0, 0)
    copySelectedText:SetFontObject(GameFontNormal)
    copySelectedText:SetText("Copy Selected")

    local copyFrame = CreateFrame("Frame", nil, window)
    copyFrame:SetWidth(620)
    copyFrame:SetHeight(350)
    copyFrame:SetPoint("CENTER", window, "CENTER", 0, 0)
    if copyFrame.SetFrameStrata then
        copyFrame:SetFrameStrata("DIALOG")
    end
    if copyFrame.SetFrameLevel and window.GetFrameLevel then
        copyFrame:SetFrameLevel((window:GetFrameLevel() or 0) + 40)
    end
    if copyFrame.EnableMouse then
        copyFrame:EnableMouse(true)
    end

    local copyBg = copyFrame:CreateTexture(nil, "BACKGROUND")
    copyBg:SetAllPoints()
    copyBg:SetTexture(0.02, 0.02, 0.02, 0.96)

    local copyTitle = copyFrame:CreateFontString(nil, "OVERLAY")
    copyTitle:SetPoint("TOP", copyFrame, "TOP", 0, -14)
    copyTitle:SetFontObject(GameFontNormal)
    copyTitle:SetText("Copy Selected Error")

    local copyInstructions = copyFrame:CreateFontString(nil, "OVERLAY")
    copyInstructions:SetPoint("BOTTOM", copyFrame, "BOTTOM", 0, 14)
    ApplyDiagnosticsFont(copyInstructions, DIAGNOSTICS_DETAIL_FONT_SIZE)
    copyInstructions:SetText("Text is selected. Press Ctrl+C to copy. Escape closes this window.")

    local copyCloseButton = CreateFrame("Button", nil, copyFrame, "UIPanelCloseButton")
    copyCloseButton:SetPoint("TOPRIGHT", copyFrame, "TOPRIGHT", -4, -4)
    copyCloseButton:SetScript("OnClick", function()
        copyFrame:Hide()
    end)

    local copyEditBox = CreateFrame("EditBox", nil, copyFrame)
    copyEditBox:SetWidth(574)
    copyEditBox:SetHeight(270)
    copyEditBox:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 22, -44)
    if copyEditBox.SetMultiLine then
        copyEditBox:SetMultiLine(true)
    end
    if copyEditBox.SetAutoFocus then
        copyEditBox:SetAutoFocus(false)
    end
    if copyEditBox.SetMaxLetters then
        copyEditBox:SetMaxLetters(65535)
    end
    ApplyDiagnosticsFont(copyEditBox, DIAGNOSTICS_COPY_FONT_SIZE)
    if copyEditBox.SetTextColor then
        copyEditBox:SetTextColor(1, 1, 1)
    end

    copyEditBox:SetScript("OnEscapePressed", function()
        copyFrame:Hide()
    end)

    sortButton:SetScript("OnClick", function()
        local currentIndex = 1

        for i, mode in ipairs(diagnosticsSortModes) do
            if mode == diagnosticsSortMode then
                currentIndex = i
                break
            end
        end

        currentIndex = currentIndex + 1
        if currentIndex > table.getn(diagnosticsSortModes) then
            currentIndex = 1
        end

        diagnosticsSortMode = diagnosticsSortModes[currentIndex]
        sortButtonText:SetText("Sort: " .. tostring(diagnosticsSortMode))

        diagnosticsPage = 1
        RefreshSearchSelection()
        RefreshDiagnosticsList()

        if RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace(selectedDiagnosticIndex)
        end
    end)

    copySelectedButton:SetScript("OnClick", function()
        ResetClearAllConfirmation()

        local copyText = FormatDiagnosticsWorkspaceError(selectedDiagnosticIndex)
        copyEditBox:SetText(copyText)

        copyFrame:Show()

        if copyEditBox.SetFocus then
            copyEditBox:SetFocus()
        end
        if copyEditBox.HighlightText then
            copyEditBox:HighlightText()
        end
    end)

    copyFrame:Hide()

    RefreshDiagnosticsWorkspace = function(errorIndex)
        if not workspaceText or not right then return end
        workspaceText:SetText(FormatDiagnosticsWorkspaceError(errorIndex))
    end

    local function RefreshAfterRuntimeLogChange()
        local total = 0
        if type(diagnosticsRuntimeErrors) == "table" then
            total = table.getn(diagnosticsRuntimeErrors)
        end

        if total < 1 then
            selectedDiagnosticIndex = nil
            diagnosticsPage = 1
        else
            if selectedDiagnosticIndex == nil then
                selectedDiagnosticIndex = 1
            end

            if selectedDiagnosticIndex > total then
                selectedDiagnosticIndex = total
            end
            if selectedDiagnosticIndex < 1 then
                selectedDiagnosticIndex = 1
            end

            RefreshSearchSelection()

            local filteredIndices = BuildFilteredDiagnosticIndices()
            local filteredTotal = table.getn(filteredIndices)
            local totalPages = 1

            if filteredTotal > 0 then
                totalPages = math.floor((filteredTotal - 1) / diagnosticRowsPerPage) + 1
            end

            if diagnosticsPage > totalPages then
                diagnosticsPage = totalPages
            end
            if diagnosticsPage < 1 then
                diagnosticsPage = 1
            end
        end

        RefreshDiagnosticsList()
        RefreshDiagnosticsWorkspace()
    end

    clearSelectedButton:SetScript("OnClick", function()
        ResetClearAllConfirmation()

        if type(diagnosticsRuntimeErrors) ~= "table" then return end
        if selectedDiagnosticIndex == nil then return end

        local total = table.getn(diagnosticsRuntimeErrors)
        if selectedDiagnosticIndex < 1 or selectedDiagnosticIndex > total then
            return
        end

        table.remove(diagnosticsRuntimeErrors, selectedDiagnosticIndex)
        RefreshAfterRuntimeLogChange()
    end)

    clearAllButton:SetScript("OnClick", function()
        if not clearAllConfirmArmed then
            clearAllConfirmArmed = true
            clearAllText:SetText("Confirm")
            if clearAllText.SetTextColor then
                clearAllText:SetTextColor(1, 0.82, 0)
            end
            return
        end

        diagnosticsRuntimeErrors = {}
        diagnosticsRuntimeLastCapturedError = nil
        diagnosticsRuntimeLastCapturedStack = nil
        selectedDiagnosticIndex = nil
        diagnosticsPage = 1

        ResetClearAllConfirmation()
        RefreshAfterRuntimeLogChange()
    end)

    if right.EnableMouseWheel then
        right:SetScript("OnMouseWheel", function()
            if not this or not this.GetVerticalScroll or not this.SetVerticalScroll then return end
            local current = this:GetVerticalScroll() or 0
            local target = current - (arg1 or 0) * 24
            local maxScroll = 0
            if this.GetVerticalScrollRange then
                maxScroll = this:GetVerticalScrollRange() or 0
            end
            if target < 0 then target = 0 end
            if target > maxScroll then target = maxScroll end
            this:SetVerticalScroll(target)
        end)
    end

    window:SetScript("OnShow", function()
        ResetClearAllConfirmation()
        if copyFrame then
            copyFrame:Hide()
        end
        if sortButtonText then
            sortButtonText:SetText("Sort: " .. tostring(diagnosticsSortMode))
        end
        RefreshDiagnosticsList()
        if RefreshDiagnosticsWorkspace then
            RefreshDiagnosticsWorkspace(selectedDiagnosticIndex)
        end
    end)

    RefreshDiagnosticsList()
    RefreshDiagnosticsWorkspace()
    window:Hide()
end

SLASH_EMBERDIAG1 = "/ediag"
SlashCmdList["EMBERDIAG"] = function(msg)
    local cmd = string.lower(tostring(msg or ""))
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")

    if cmd == "storage" then
        local pendingCount = 0
        if type(diagnosticsEarlyErrors) == "table" then
            pendingCount = table.getn(diagnosticsEarlyErrors)
        end

        local reloadWrapped = type(ReloadUI) == "function" and ReloadUI == diagnosticsReloadUIWrapper
        local logoutWrapped = type(Logout) == "function" and Logout == diagnosticsLogoutWrapper
        local quitWrapped = type(Quit) == "function" and Quit == diagnosticsQuitWrapper

        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Storage mode: runtime memory with pre-exit commit")
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Runtime ready: " .. (diagnosticsRuntimeReady and "YES" or "NO"))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Runtime errors: " .. tostring(DiagnosticsCountRuntimeErrors()))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r SavedVariables errors: " .. tostring(DiagnosticsCountSavedErrors()))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Pending early errors: " .. tostring(pendingCount))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r ReloadUI wrapped: " .. (reloadWrapped and "YES" or "NO"))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Logout wrapped: " .. (logoutWrapped and "YES" or "NO"))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Quit wrapped: " .. (quitWrapped and "YES" or "NO"))
        return
    end

    if cmd == "commitstatus" then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Last reason: " .. tostring(EmberveilDiagnosticsDB and EmberveilDiagnosticsDB.lastCommitReason or "<none>"))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Runtime at commit: " .. tostring(EmberveilDiagnosticsDB and EmberveilDiagnosticsDB.lastCommitRuntimeCount or "<none>"))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Saved before: " .. tostring(EmberveilDiagnosticsDB and EmberveilDiagnosticsDB.lastCommitSavedBefore or "<none>"))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Saved after: " .. tostring(EmberveilDiagnosticsDB and EmberveilDiagnosticsDB.lastCommitSavedAfter or "<none>"))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Timestamp: " .. tostring(EmberveilDiagnosticsDB and EmberveilDiagnosticsDB.lastCommitTimestamp or "<none>"))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Current runtime: " .. tostring(DiagnosticsCountRuntimeErrors()))
        DEFAULT_CHAT_FRAME:AddMessage("|cffffff00[CommitStatus]|r Current saved: " .. tostring(DiagnosticsCountSavedErrors()))
        return
    end

    if cmd == "version" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Loaded version: 1.0")
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Capture version: " .. tostring(EmberveilDiagnosticsDB.captureVersion or "NONE"))
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Capture handler installed: " .. (diagnosticsHandlerInstalled and "YES" or "NO"))

        local captureCount = 0
        if type(diagnosticsRuntimeErrors) == "table" then
            captureCount = table.getn(diagnosticsRuntimeErrors)
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Captured errors: " .. tostring(captureCount))

        if diagnosticsRuntimeLastCapturedError then
            DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Last captured error: " .. tostring(diagnosticsRuntimeLastCapturedError))
        end
        return
    end

    if cmd == "anchorparenttest" then
        local window = _G["EmberveilDiagnosticsWindow"]
        if window then
            if not EmberveilDiagnosticsAnchorParent then
                EmberveilDiagnosticsAnchorParent = CreateFrame("Frame", "EmberveilDiagnosticsAnchorParent", UIParent)
            end
            local x, y = window:GetCenter()
            local ux, uy = UIParent:GetCenter()
            if x and y and ux and uy then
                EmberveilDiagnosticsAnchorParent:ClearAllPoints()
                EmberveilDiagnosticsAnchorParent:SetPoint("CENTER", UIParent, "CENTER", x - ux + 40, y - uy)
                window:ClearAllPoints()
                window:SetPoint("CENTER", EmberveilDiagnosticsAnchorParent, "CENTER", 0, 0)
            end
            DEFAULT_CHAT_FRAME:AddMessage("|cff66ff66[Emberveil Diagnostics]|r Anchor parent test executed")
        end
        return
    end

    CreateWindow()
    window:Show()
    EnsureWindowOnScreen()
end

SLASH_EMBERDIAGCLOSE1 = "/ediagclose"
SlashCmdList["EMBERDIAGCLOSE"] = function()
    if window then
        window:Hide()
    end
end


-- v0.1.34: Minimap relative-frame-level candidate.
local minimapButton = nil

local function PositionDiagnosticsMinimapButton(button)
    if not button or not Minimap then return end
    local angle = 215
    local rad = math.rad(angle)
    local radius = (Minimap:GetWidth() / 2) + 6
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(rad) * radius,
        math.sin(rad) * radius)
end

local function CreateDiagnosticsMinimapButton()
    if minimapButton then return true end
    if type(CreateFrame) ~= "function" or not Minimap then return false end

    local ok, result = pcall(function()
        local b = CreateFrame("Button", "EmberveilDiagnosticsMinimapButton", Minimap)
        b:SetWidth(31)
        b:SetHeight(31)

        b:SetFrameStrata("MEDIUM")
        b:SetFrameLevel(8)

        b:SetMovable(true)
        b:EnableMouse(true)
        b:RegisterForDrag("LeftButton")

        -- v0.1.42: click-to-open only.
        -- Uses mouse down/up position comparison so the proven drag handlers
        -- below remain completely unchanged.
        b:SetScript("OnMouseDown", function()
            if arg1 == "LeftButton" and this then
                local cx, cy = this:GetCenter()
                this.ediagClickStartX = cx
                this.ediagClickStartY = cy
            end
        end)

        b:SetScript("OnMouseUp", function()
            if arg1 ~= "LeftButton" or not this then return end

            local cx, cy = this:GetCenter()
            local sx, sy = this.ediagClickStartX, this.ediagClickStartY
            this.ediagClickStartX = nil
            this.ediagClickStartY = nil

            -- A real drag changes the button center; do not open after dragging.
            if cx and cy and sx and sy then
                if math.abs(cx - sx) > 2 or math.abs(cy - sy) > 2 then
                    return
                end
            end

            CreateWindow()
            window:Show()
            EnsureWindowOnScreen()
        end)

        b:SetScript("OnDragStart", function()
            if this then
                this:StartMoving()
            end
        end)

        b:SetScript("OnDragStop", function()
            if this then
                this:StopMovingOrSizing()

                local bx, by = this:GetCenter()
                local mx, my = Minimap:GetCenter()
                if bx and by and mx and my then
                    EmberveilDiagnosticsDB.minimapFreeX = bx - mx
                    EmberveilDiagnosticsDB.minimapFreeY = by - my
                end
            end
        end)

        b:Show()

        local icon = b:CreateTexture(nil, "BACKGROUND")
        icon:SetWidth(20)
        icon:SetHeight(20)
        icon:SetTexture("Interface\\AddOns\\EmberveilDiagnostics\\DiagnosticsIcon")
        if not icon:GetTexture() then
            icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        end
        icon:SetTexCoord(0.02, 0.98, 0.02, 0.98)
        icon:SetPoint("CENTER", b, "CENTER", 1, 1)

        local border = b:CreateTexture(nil, "OVERLAY")
        border:SetWidth(53)
        border:SetHeight(53)
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

        -- v0.1.47: addon-owned hover glow + proven tooltip pattern.
        local hoverGlow = b:CreateTexture(nil, "ARTWORK")
        hoverGlow:SetWidth(38)
        hoverGlow:SetHeight(38)
        hoverGlow:SetTexture("Interface\\AddOns\\EmberveilDiagnostics\\DiagnosticsHoverGlow")
        hoverGlow:SetPoint("CENTER", b, "CENTER", 1, 1)
        hoverGlow:Hide()
        b.ediagHoverGlow = hoverGlow

        b:SetScript("OnEnter", function()
            if this and this.ediagHoverGlow then
                this.ediagHoverGlow:Show()
            end

            if GameTooltip and this then
                GameTooltip:SetOwner(this, "ANCHOR_LEFT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine("Emberveil Diagnostics", 1, 0.82, 0)
                GameTooltip:AddLine("Left Click: Open Error Log", 1, 1, 1)
                GameTooltip:AddLine("Drag: Move Icon", 0.8, 0.8, 0.8)
                GameTooltip:Show()
            end
        end)

        b:SetScript("OnLeave", function()
            if this and this.ediagHoverGlow then
                this.ediagHoverGlow:Hide()
            end
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)

        PositionDiagnosticsMinimapButton(b)

        if EmberveilDiagnosticsDB.minimapFreeX and EmberveilDiagnosticsDB.minimapFreeY then
            b:ClearAllPoints()
            b:SetPoint(
                "CENTER",
                Minimap,
                "CENTER",
                EmberveilDiagnosticsDB.minimapFreeX,
                EmberveilDiagnosticsDB.minimapFreeY
            )
        end

        return b
    end)

    if not ok then return false end
    minimapButton = result
    return true
end

local function RestoreDiagnosticsMinimapPosition()
    if not minimapButton or not Minimap then return end

    if EmberveilDiagnosticsDB.minimapFreeX and EmberveilDiagnosticsDB.minimapFreeY then
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint(
            "CENTER",
            Minimap,
            "CENTER",
            EmberveilDiagnosticsDB.minimapFreeX,
            EmberveilDiagnosticsDB.minimapFreeY
        )
    else
        PositionDiagnosticsMinimapButton(minimapButton)
    end
end

local minimapInit = CreateFrame("Frame", "EmberveilDiagnosticsInitFrame", UIParent)
minimapInit:RegisterEvent("VARIABLES_LOADED")
minimapInit:RegisterEvent("PLAYER_LOGIN")
minimapInit:SetScript("OnEvent", function()
    CreateDiagnosticsMinimapButton()
    RestoreDiagnosticsMinimapPosition()
end)

-- Keep the icon available immediately when possible, but always restore again
-- after SavedVariables have loaded.
pcall(CreateDiagnosticsMinimapButton)


