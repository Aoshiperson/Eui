-- EmberveilDiagnostics Bootstrap Version 1.0
-- Emberveil Diagnostics Early Load Bootstrap
-- Loads before EmberveilDiagnostics and captures errors thrown while later
-- addons are still loading.

EmberveilDiagnosticsBootstrap = EmberveilDiagnosticsBootstrap or {}
local bootstrap = EmberveilDiagnosticsBootstrap

bootstrap.earlyErrors = bootstrap.earlyErrors or {}
bootstrap.mainHandlerActive = false

local function BootstrapTimestamp()
    if type(date) == "function" then
        local ok, value = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok and value then
            return tostring(value)
        end
    end
    return "unknown"
end

local function BootstrapStack()
    if type(debugstack) == "function" then
        local ok, value = pcall(debugstack, 3)
        if ok and value then
            return tostring(value)
        end
    end
    return "<stack unavailable>"
end

local function QueueEarlyError(message)
    local entry = {
        message = tostring(message or "<unknown Lua error>"),
        stack = BootstrapStack(),
        source = "early-load-bootstrap",
        timestamp = BootstrapTimestamp(),
    }

    table.insert(bootstrap.earlyErrors, entry)

    while table.getn(bootstrap.earlyErrors) > 25 do
        table.remove(bootstrap.earlyErrors, 1)
    end
end

local function EarlyErrorHandler(message)
    QueueEarlyError(message)

    -- Emberveil Diagnostics intentionally owns visible Lua error reporting.
    -- Do not forward to the default handler, so the red popup remains hidden.
end

bootstrap.timestamp = BootstrapTimestamp
bootstrap.stack = BootstrapStack
bootstrap.queueEarlyError = QueueEarlyError
bootstrap.errorHandler = EarlyErrorHandler

if type(geterrorhandler) == "function" then
    pcall(function()
        local current = geterrorhandler()

        if current and current ~= EarlyErrorHandler then
            bootstrap.previousErrorHandler = current
        end
    end)
end

local function InstallEarlyHandler()
    if bootstrap.mainHandlerActive then
        return
    end

    if type(seterrorhandler) ~= "function" then
        bootstrap.handlerInstalled = false
        return
    end

    local ok = pcall(seterrorhandler, EarlyErrorHandler)
    bootstrap.handlerInstalled = ok and true or false
end

InstallEarlyHandler()

-- Reassert after each addon completes loading until the full Diagnostics
-- handler explicitly takes ownership.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("VARIABLES_LOADED")

watcher:SetScript("OnEvent", function()
    if bootstrap.mainHandlerActive then
        watcher:UnregisterEvent("ADDON_LOADED")
        watcher:UnregisterEvent("VARIABLES_LOADED")
        return
    end

    if type(geterrorhandler) == "function" then
        local ok, current = pcall(geterrorhandler)

        if ok and current ~= EarlyErrorHandler then
            InstallEarlyHandler()
        end
    else
        InstallEarlyHandler()
    end
end)


