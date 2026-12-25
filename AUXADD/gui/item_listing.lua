module 'aux.gui.item_listing'

local T = require 'T'
local aux = require 'aux'
local info = require 'aux.util.info'
local gui = require 'aux.gui'

local ROW_HEIGHT = 39
local row_records = {}
local row_visuals = {}

function M:render()
	self:ensure_rows()
	local item_records = self.item_records or T.empty

	self.content_frame:ClearAllPoints()
	self.content_frame:SetPoint('TOPLEFT', 0, 0)
	if getn(item_records) > getn(self.rows) then
		self.content_frame:SetPoint('BOTTOMRIGHT', -15, 0)
	else
		self.content_frame:SetPoint('BOTTOMRIGHT', 0, 0)
	end

	-- The item widget defaults to 260px, while the Post inventory panel is
	-- narrower. Give every row an explicit width so long names wrap before the
	-- scrollbar instead of continuing outside the panel.
	local scrollbar_space = getn(item_records) > getn(self.rows) and 19 or 4
	local item_width = max(1, self.parent:GetWidth() - scrollbar_space)
	for _, row in self.rows do
		row.item:SetWidth(item_width)
		gui.refresh_layout(row.item)
	end

	FauxScrollFrame_Update(self.scroll_frame, getn(item_records), getn(self.rows), ROW_HEIGHT)
	local offset = FauxScrollFrame_GetOffset(self.scroll_frame)

	local rows = self.rows

	for i, row in rows do
		local item_record = item_records[i + offset]

		if item_record then
			row_records[row] = item_record
			if self.selected and self.selected(item_record) or row_visuals[row].mouseover then
				row_visuals[row].highlight:Show()
			elseif not row_visuals[row].mouseover then
				row_visuals[row].highlight:Hide()
			end
			row.item.texture:SetTexture(item_record.texture)
			row.item.name:SetText('[' .. item_record.name .. ']')
			local color = ITEM_QUALITY_COLORS[item_record.quality]
			row.item.name:SetTextColor(color.r, color.g, color.b)
			if item_record.aux_quantity > 1 then
				row.item.count:SetText(item_record.aux_quantity)
			else
				row.item.count:SetText()
			end
            row:Show()
		else
			row_records[row] = nil
			row:Hide()
		end
	end

	if getn(item_records) == 0 then
		self.empty_label:Show()
	else
		self.empty_label:Hide()
	end
end

function M.new(parent, on_click, selected)
	local content_frame = CreateFrame('Frame', nil, parent)
	content_frame:SetAllPoints()

	local item_listing
	local scroll_frame = CreateFrame('ScrollFrame', gui.unique_name(), parent, 'FauxScrollFrameTemplate')
	scroll_frame:SetScript('OnVerticalScroll', function()
		FauxScrollFrame_OnVerticalScroll(ROW_HEIGHT, function() render(item_listing) end)
	end)
	scroll_frame:SetAllPoints(content_frame)

	local scroll_bar = _G[scroll_frame:GetName() .. 'ScrollBar']
	scroll_bar:ClearAllPoints()
	scroll_bar:SetPoint('TOPRIGHT', parent, -4, -16)
	scroll_bar:SetPoint('BOTTOMRIGHT', parent, -4, 16)
	scroll_bar:SetWidth(10)
	local thumbTex = scroll_bar:GetThumbTexture()
	thumbTex:SetPoint('CENTER', 0, 0)
	thumbTex:SetTexture(aux.color.content.background())
	thumbTex:SetHeight(150)
	thumbTex:SetWidth(scroll_bar:GetWidth())
--	_G[scroll_bar:GetName() .. 'ScrollUpButton']:Hide()
--	_G[scroll_bar:GetName() .. 'ScrollDownButton']:Hide()

	local rows = T.acquire()
	local function create_row(row_index)
		local row = CreateFrame('Frame', nil, content_frame)
		row:SetHeight(ROW_HEIGHT)
		row:SetPoint('TOPLEFT', content_frame, 0, -((row_index - 1) * ROW_HEIGHT))
		row:SetPoint('TOPRIGHT', content_frame, 0, -((row_index - 1) * ROW_HEIGHT))
		row:EnableMouse(true)
		row:SetScript('OnMouseUp', function()
			if row_records[this] then
				on_click(row_records[this], arg1)
			end
		end)
		row:SetScript('OnEnter', function()
			row_visuals[row].mouseover = true
			row_visuals[row].highlight:Show()
		end)
		row:SetScript('OnLeave', function()
			row_visuals[row].mouseover = false
			if not selected(row_records[row]) then
				row_visuals[row].highlight:Hide()
			end
		end)

		row.item = gui.item(row)
		row.item:SetPoint('LEFT', 2, 0)
		row.item:SetWidth(max(1, parent:GetWidth() - 4))
		row.item:SetHeight(ROW_HEIGHT)
		gui.refresh_layout(row.item)
		row.item.button:SetScript('OnClick', function()
			if row_records[row] then
				on_click(row_records[row], arg1)
			end
		end)
		row.item.button:SetScript('OnEnter', function()
			local item_record = row_records[row]
			if item_record then
				row_visuals[row].mouseover = true
				row_visuals[row].highlight:Show()
				info.set_tooltip(item_record.itemstring, this, 'ANCHOR_RIGHT')
			end
		end)
		row.item.button:SetScript('OnLeave', function()
			row_visuals[row].mouseover = false
			if not selected(row_records[row]) then
				row_visuals[row].highlight:Hide()
			end
			GameTooltip:Hide()
		end)

		local highlight = row:CreateTexture(nil, 'BACKGROUND')
		highlight:SetAllPoints(row)
		highlight:Hide()
		highlight:SetTexture(1, .9, 0, .4)
		row_visuals[row] = {highlight=highlight}

		rows[row_index] = row
		return row
	end

	local empty_label = gui.label(content_frame, gui.font_size.small)
	empty_label:SetPoint('CENTER', content_frame, 'CENTER', 0, 0)
	empty_label:SetText('No auctionable items found in bags')
	empty_label:Hide()

	item_listing = {
		parent = parent,
		selected = selected,
		content_frame = content_frame,
		scroll_frame = scroll_frame,
		rows = rows,
		empty_label = empty_label,
	}

	function item_listing:ensure_rows()
		-- Hidden, fully anchored frames report height 0 while the addon is
		-- loading on Emberveil. Allocate rows after the Post tab has a size.
		local height = min(self.content_frame:GetHeight() or 0, self.parent:GetHeight() or 0)
		local required = max(1, floor(height / ROW_HEIGHT))
		while getn(self.rows) < required do
			create_row(getn(self.rows) + 1)
		end
	end

	return item_listing
end

function M.populate(item_listing, item_records)
	item_listing.item_records = item_records
	render(item_listing)
end
