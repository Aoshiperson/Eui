module 'aux'

local gui = require 'aux.gui'
local scan = require 'aux.core.scan'
local stock_return_button

-- Emberveil forwards keys to game bindings even while an addon EditBox has
-- focus. Override-binding APIs are absent in this client, but the ordinary
-- binding API is present. Snapshot every keyboard binding while AUX is open,
-- clear it only in memory, and restore the exact command when AUX closes.
local suspended_bindings

local function is_keyboard_key(key)
	if not key or key == '' then return false end
	local upper = strupper(tostring(key))
	return not strfind(upper, 'BUTTON') and not strfind(upper, 'MOUSEWHEEL')
end

local function restore_keyboard_bindings()
	if not suspended_bindings or not SetBinding then return end
	for key, command in pairs(suspended_bindings) do
		pcall(SetBinding, key, command)
	end
	suspended_bindings = nil
end

local function reassert_suspended_bindings()
	if not suspended_bindings or not SetBinding then return end
	for key in pairs(suspended_bindings) do
		local action = GetBindingAction and GetBindingAction(key) or nil
		if not GetBindingAction or action ~= '' then
			pcall(SetBinding, key)
		end
	end
end

local function suspend_keyboard_bindings()
	if suspended_bindings then
		reassert_suspended_bindings()
		return
	end
	if not SetBinding or not GetNumBindings or not GetBinding then return end
	local ok, count = pcall(GetNumBindings)
	count = tonumber(count)
	if not ok or not count or count < 1 then return end

	local bindings = {}
	local function remember(key, command)
		if is_keyboard_key(key) and command and command ~= '' then
			bindings[key] = command
		end
	end
	for index = 1, count do
		local command_ok, command, key1, key2 = pcall(GetBinding, index)
		if command_ok and command and command ~= '' then
			remember(key1, command)
			remember(key2, command)
			-- The official Emberveil API returns every chord here, whereas
			-- GetBinding(index) exposes only the first two.
			if GetBindingKey then
				local keys = {pcall(GetBindingKey, command)}
				if keys[1] then
					for key_index = 2, getn(keys) do
						remember(keys[key_index], command)
					end
				end
			end
		end
	end

	suspended_bindings = bindings
	reassert_suspended_bindings()
end

-- EditBoxes call this again when they gain focus. This closes the small gap
-- left by another addon reloading the live binding profile while AUX is open.
M.suspend_keyboard_bindings = suspend_keyboard_bindings
M.restore_keyboard_bindings = restore_keyboard_bindings

function show_stock_ui()
	gui.release_slider_mouse_capture()
	scan.abort()
	if not stock_return_button then
		stock_return_button = gui.button(AuctionFrame, gui.font_size.small)
		gui.set_size(stock_return_button, 70, 22)
		stock_return_button:SetPoint('TOPRIGHT', AuctionFrame, 'TOPRIGHT', -42, -13)
		stock_return_button:SetText('AUXADD')
		stock_return_button:SetFrameLevel(AuctionFrame:GetFrameLevel() + 10)
		stock_return_button:SetScript('OnClick', function()
			if not initialization_ready() then
				print('AUXADD is unavailable because initialization did not complete. Restart the game after updating the addon.')
				return
			end
			showing_blizzard_ui = nil
			AuctionFrame:Hide()
			frame:Show()
		end)
	end
	if initialization_ready() then
		stock_return_button:Show()
	else
		stock_return_button:Hide()
	end
	showing_blizzard_ui = true
	frame:Hide()
	ShowUIPanel(AuctionFrame)
end

function handle.LOAD()
	for _, v in ipairs(tab_info) do
		tabs:create_tab(v.name)
	end
end

do
	local frame = CreateFrame('Frame', 'aux_frame', UIParent)
	tinsert(UISpecialFrames, 'aux_frame')
	gui.set_window_style(frame)
	gui.set_size(frame, 768, 447)
	frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
	frame:SetFrameStrata('DIALOG')
	frame:SetFrameLevel(10)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', function() this:StartMoving() end)
	frame:SetScript('OnDragStop', function() this:StopMovingOrSizing() end)
	-- Make the whole auction window modal. Emberveil forwards clicks through
	-- ordinary addon Frames, including into the 3D world, so a real full-screen
	-- Button must sit below AUX while it is visible.
	local screen_blocker = CreateFrame('Button', 'aux_screen_mouse_blocker', UIParent, 'UIPanelButtonTemplate')
	screen_blocker:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 0, 0)
	screen_blocker:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', 0, 0)
	screen_blocker:SetFrameStrata('DIALOG')
	screen_blocker:SetFrameLevel(9)
	screen_blocker:EnableMouse(true)
	screen_blocker:RegisterForClicks('LeftButtonDown', 'LeftButtonUp', 'RightButtonDown', 'RightButtonUp')
	screen_blocker:SetNormalTexture(nil)
	screen_blocker:SetPushedTexture(nil)
	screen_blocker:SetHighlightTexture(nil)
	screen_blocker:SetDisabledTexture(nil)
	screen_blocker:SetScript('OnClick', function() end)
	screen_blocker:Hide()

	-- A second catcher covers transparent gaps inside the AUX frame.
	local mouse_blocker = CreateFrame('Button', 'aux_modal_mouse_blocker', frame, 'UIPanelButtonTemplate')
	mouse_blocker:SetPoint('CENTER', frame, 'CENTER', 0, 0)
	mouse_blocker:SetWidth(frame:GetWidth())
	mouse_blocker:SetHeight(frame:GetHeight())
	-- Keep the real Button catcher above the window/background but below every
	-- child control. At +1 it tied with bottom buttons and won hit testing on
	-- Emberveil, making Close and Blizzard UI appear clickable but do nothing.
	mouse_blocker:SetFrameLevel(frame:GetFrameLevel())
	mouse_blocker:EnableMouse(true)
	mouse_blocker:RegisterForClicks('LeftButtonDown', 'LeftButtonUp', 'RightButtonDown', 'RightButtonUp')
	mouse_blocker:SetNormalTexture(nil)
	mouse_blocker:SetPushedTexture(nil)
	mouse_blocker:SetHighlightTexture(nil)
	mouse_blocker:SetDisabledTexture(nil)
	mouse_blocker:SetScript('OnClick', function() end)
	mouse_blocker:RegisterForDrag('LeftButton')
	mouse_blocker:SetScript('OnDragStart', function() frame:StartMoving() end)
	mouse_blocker:SetScript('OnDragStop', function() frame:StopMovingOrSizing() end)
	frame:Hide()
	frame:SetScript('OnShow', function()
		if not initialization_ready() then
			if AuctionFrame then
				show_stock_ui()
			end
			return
		end
		screen_blocker:Show()
		PlaySound('AuctionWindowOpen')
	end)
	frame:SetScript('OnUpdate', nil)
	frame:SetScript('OnHide', function()
		gui.release_slider_mouse_capture()
		screen_blocker:Hide()
		restore_keyboard_bindings()
		PlaySound('AuctionWindowClose')
		if not showing_blizzard_ui then
			close_auction_house()
		end
	end)
	frame.content = CreateFrame('Frame', nil, frame)
	frame.content:SetFrameLevel(frame:GetFrameLevel() + 2)
	frame.content:SetPoint('TOPLEFT', 4, -80)
	frame.content:SetPoint('BOTTOMRIGHT', -4, 35)
	M.frame = frame
end
do
	tabs = gui.tabs(frame, 'DOWN')
	tabs._on_select = function(id)
		gui.release_slider_mouse_capture()
		on_tab_click(id)
	end
	function M.set_tab(id) tabs:select(id) end
end
do
	local btn = gui.button(frame)
	btn:SetFrameLevel(frame:GetFrameLevel() + 20)
	btn:SetPoint('BOTTOMRIGHT', -5, 5)
	gui.set_size(btn, 60, 24)
	btn:SetText('Close')
	btn:SetScript('OnClick', function() frame:Hide() end)
	close_button = btn
end
do
	local btn = gui.button(frame, gui.font_size.small)
	btn:SetFrameLevel(frame:GetFrameLevel() + 20)
	btn:SetPoint('RIGHT', close_button, 'LEFT' , -5, 0)
	gui.set_size(btn, 60, 24)
	btn:SetText(color.blizzard'Blizzard UI')
	btn:SetScript('OnClick',function()
		if AuctionFrame:IsVisible() then
			if initialization_ready() then
				AuctionFrame:Hide()
				frame:Show()
			end
		else
			show_stock_ui()
		end
	end)
end
do
	-- A real but disabled button directly below the lower-right corner, mirroring
	-- the navigation tabs that extend below the lower-left corner.
	local credit = gui.button(frame, gui.font_size.small)
	credit:SetFrameLevel(frame:GetFrameLevel() + 20)
	credit:SetPoint('TOPRIGHT', frame, 'BOTTOMRIGHT', -5, 1)
	gui.set_size(credit, 125, 24)
	credit:SetText('Adapted by AlexBBS')
	credit:Disable()
end


