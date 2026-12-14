-- Capture regions and item tooltips from the native PoB renderer.
local preview = {}

function preview.equipmentRegions(build, main)
	local regions = {}
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		if build.itemsTab.items[slot.selItemId] and slot:IsShown() then
			local x, y = slot:GetPos()
			local width, height = slot:GetSize()
			if x >= 0 and y >= 0 and x + width <= main.screenW and y + height <= main.screenH then
				regions[slot.slotName] = { x = x, y = y, width = width, height = height }
			end
		end
	end
	return { width = main.screenW, height = main.screenH, slots = regions }
end

function preview.prepareTooltips(build, main, requested)
	assert(type(requested) == "table" and #requested > 0 and #requested <= 80, "Expected a list of equipped slots.")
	local wanted, slots, entries = {}, {}, {}
	for _, name in ipairs(requested) do
		assert(type(name) == "string", "Expected an equipment slot name.")
		wanted[name] = true
	end
	local startX, gap = 6, 8
	local x, y, rowHeight = startX, startX, 0
	local viewPort = { x = 0, y = 0, width = main.screenW, height = main.screenH - 48 }
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		local item = build.itemsTab.items[slot.selItemId]
		if item and wanted[slot.slotName] then
			local tooltip = new("Tooltip"):Tooltip()
			build.itemsTab:AddItemTooltip(tooltip, item, slot)
			local width, height = tooltip:GetDynamicSize(viewPort)
			width, height = math.ceil(width + 52), math.ceil(height + 6)
			if x + width + gap > viewPort.width then
				x, y, rowHeight = startX, y + rowHeight + gap, 0
			end
			if width + startX + gap <= viewPort.width and y + height + gap <= viewPort.height then
				entries[#entries + 1] = { tooltip = tooltip, x = x, y = y }
				slots[slot.slotName] = { x = x, y = y, width = width, height = height }
				x, rowHeight = x + width + gap, math.max(rowHeight, height)
			end
		end
	end
	assert(next(slots), "No equipped tooltip fit inside the PoB window: " .. table.concat(requested, ", "))
	main.nativePlannerPreview = { entries = entries, viewPort = viewPort }
	return { width = main.screenW, height = main.screenH, slots = slots }
end

function preview.draw(main)
	local capture = main.nativePlannerPreview
	if not capture then return end
	SetDrawLayer(25, 0)
	SetViewport()
	SetDrawColor(0, 0, 0)
	DrawImage(nil, 0, 0, main.screenW, main.screenH)
	SetDrawColor(1, 1, 1)
	for _, entry in ipairs(capture.entries) do
		entry.tooltip:Draw(entry.x, entry.y, nil, nil, capture.viewPort)
	end
	SetDrawLayer(0, 0)
end

return preview
