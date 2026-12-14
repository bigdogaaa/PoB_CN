-- Tool handlers for PoB on its main thread.
local locale = require("Modules.Localization")
local passives = require("Plugins.BuildPlanner.Passives")
local nativePreview = require("Plugins.BuildPlanner.NativePreview")
local tools = {}
local pages = { IMPORT = true, NOTES = true, CONFIG = true, TREE = true, SKILLS = true,
	ITEMS = true, CALCS = true, PARTY = true, COMPARE = true }

local function currentBuild(main)
	assert(main.mode == "BUILD", "Open a build first.")
	local build = main.modes.BUILD
	assert(build.calcsTab and build.calcsTab.mainOutput and build.targetVersion, "Build is not ready.")
	return build
end

local function unique(main, name)
	assert(not main.uniqueDB.loading, "Equipment database is still loading.")
	return assert(main.uniqueDB.list[name], "Unique equipment ID not found. Use search_equipment and pass an id from its items array.")
end

function tools.get_build(main)
	local build = currentBuild(main)
	local slots = setmetatable({}, { __jsontype = "array" })
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		local item = build.itemsTab.items[slot.selItemId]
		if item then
			slots[#slots + 1] = { slot = slot.slotName, label = locale.slot(slot.slotName), item = locale.item(item) }
		end
	end
	local output, stats = build.calcsTab.mainOutput, {}
	for _, key in ipairs({ "Life", "EnergyShield", "Mana", "TotalDPS", "CombinedDPS", "FullDPS", "TotalEHP" }) do
		local value = output[key]
		if type(value) == "number" and value == value and math.abs(value) < math.huge then stats[key] = value end
	end
	return { name = build.buildName, level = build.characterLevel, view = build.viewMode, stats = stats, equipment = slots }
end

function tools.set_view(main, args)
	assert(pages[args.view], "Unknown PoB tab.")
	currentBuild(main).viewMode = args.view
	return { view = args.view }
end

-- Used by local preview capture after switching to and drawing a build tab.
function tools.prepare_native_view(main, args)
	assert(pages[args.view], "Unknown PoB tab.")
	local build = currentBuild(main)
	main.nativePlannerPreview = nil
	build.viewMode = args.view
	if args.view == "SKILLS" then
		local tab = build.skillsTab
		local group = tab.socketGroupList[build.mainSocketGroup]
		if group then tab:SetDisplayGroup(group) end
	end
	return { view = build.viewMode, name = build.buildName }
end

function tools.capture_native_view(main)
	local build = currentBuild(main)
	ConExecute("screenshot png")
	local regions = build.viewMode == "ITEMS" and nativePreview.equipmentRegions(build, main) or nil
	return { view = build.viewMode, name = build.buildName, regions = regions }
end

function tools.prepare_native_tooltips(main, args)
	return nativePreview.prepareTooltips(currentBuild(main), main, args.slots)
end

-- Extract the same translated, ordered lines drawn by PoB's item tooltip.
function tools.preview_equipped_tooltips(main)
	local build = currentBuild(main)
	local result = {}
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		local item = build.itemsTab.items[slot.selItemId]
		if item then
			local tooltip = new("Tooltip"):Tooltip()
			build.itemsTab:AddItemTooltip(tooltip, item, nil, true)
			local lines = setmetatable({}, { __jsontype = "array" })
			for _, line in ipairs(tooltip.lines) do
				if line.text then
					lines[#lines + 1] = { text = line.text, modifier = line.modLine ~= nil and line.modLine ~= false }
				else
					lines[#lines + 1] = { separator = true }
				end
			end
			result[slot.slotName] = { rarity = item.rarity, lines = lines }
		end
	end
	return result
end

function tools.import_build(main, args)
	local doc = assert(common.xml.ParseXML(args.xml))
	assert(doc[1] and doc[1].elem == "PathOfBuilding", "Expected PathOfBuilding XML.")
	assert(not main.popups[1], "Close the current PoB dialog before importing.")
	main.nativePlannerPreview = nil
	main:SetMode("BUILD", false, args.name or "Imported Build", args.xml, true)
	return { queued = true }
end

function tools.export_build(main)
	return { xml = assert(currentBuild(main):SaveDB("MCP export")) }
end

function tools.search_equipment(main, args)
	local build = currentBuild(main)
	assert(not main.uniqueDB.loading, "Equipment database is still loading.")
	local db = build.itemsTab.controls.uniqueDB
	local rows = setmetatable({}, { __jsontype = "array" })
	for key, item in pairsSortByKey(main.uniqueDB.list) do
		if db:DoesItemMatchFilters(item, args.query) then
			rows[#rows + 1] = { id = key, name = locale.item(item), base = locale.itemBase(item) }
			if #rows >= args.limit then break end
		end
	end
	return { query = args.query, items = rows }
end

function tools.inspect_equipment(main, args)
	local build = currentBuild(main)
	local item = unique(main, args.id)
	local tooltip = new("Tooltip"):Tooltip()
	build.itemsTab:AddItemTooltip(tooltip, item, nil, true, math.max(180, main.screenW - 30))
	local lines = setmetatable({}, { __jsontype = "array" })
	for _, line in ipairs(tooltip.lines) do
		if line.text then lines[#lines + 1] = { text = StripEscapes(line.text), modifier = line.modLine ~= nil and line.modLine ~= false } end
	end
	local width, height = tooltip:GetSize()
	return { id = args.id, lines = lines, width = width, height = height }
end

function tools.equip_unique(main, args)
	local build = currentBuild(main)
	local item = unique(main, args.id)
	local tab = build.itemsTab
	local slot = args.slot or item:GetPrimarySlot()
	assert(tab.slots[slot] and tab:IsItemValidForSlot(item, slot), "Equipment cannot be equipped in that slot. Omit slot to use the item's default, or pass a compatible PoB slot.")
	local copy = new("Item"):Item(item.raw)
	tab:AddItem(copy, true)
	tab.slots[slot]:SetSelItemId(copy.id)
	tab:PopulateSlots()
	tab:AddUndoState()
	build.buildFlag = true
	return { item_id = copy.id, slot = slot }
end

local function searchPassives(build, args)
	local viewer = build.treeTab.viewer
	local searchParams = viewer:PrepareSearch(args.query)
	local rows = setmetatable({}, { __jsontype = "array" })
	for id, node in pairsSortByKey(build.spec.nodes) do
		if viewer:DoesNodeMatchSearchParams(node, searchParams) then
			local names = setmetatable({}, { __jsontype = "array" })
			for i, line in ipairs(node.sd) do names[i] = locale.stat(line) end
			rows[#rows + 1] = { id = id, name = locale.passive(node.dn), type = node.type, stats = names,
				allocated = build.spec.allocNodes[id] ~= nil }
			if #rows >= args.limit then break end
		end
	end
	return { query = args.query, nodes = rows }
end

function tools.search_passives(main, args)
	return require("Plugins.BuildPlanner.Engine").withSnapshot(currentBuild(main), args, searchPassives)
end

function tools.inspect_passive(main, args)
	return require("Plugins.BuildPlanner.Engine").withSnapshot(currentBuild(main), args, passives.inspect)
end

function tools.allocate_passive(main, args)
	return passives.allocate(currentBuild(main), args)
end

function tools.deallocate_passive(main, args)
	return passives.deallocate(currentBuild(main), args)
end

function tools.select_mastery(main, args)
	return passives.selectMastery(currentBuild(main), args)
end

function tools.inspect_layout(main)
	local build = currentBuild(main)
	local measurements = setmetatable({}, { __jsontype = "array" })
	local function add(name, control)
		if not control:IsShown() then return end
		local x, y = control:GetPos()
		local width, height = control:GetSize()
		measurements[#measurements + 1] = {
			control = name, x = x, y = y, width = width, height = height, text = control.buf,
			outside_window = x < 0 or y < 0 or x + width > main.screenW or y + height > main.screenH,
		}
	end
	if build.viewMode == "CONFIG" then
		add("search", build.configTab.controls.search)
		add("show_all", build.configTab.controls.toggleConfigs)
	elseif build.viewMode == "TREE" then
		add("search", build.treeTab.controls.treeSearch)
	elseif build.viewMode == "ITEMS" then
		local db = build.itemsTab.controls.uniqueDB
		if db:IsShown() then add("search", db.controls.search) end
	end
	local input = locale.windowsInput and locale.windowsInput.status and locale.windowsInput.status()
	return { view = build.viewMode, width = main.screenW, height = main.screenH, controls = measurements,
		windows_input = input }
end

function tools.set_search(main, args)
	local build = currentBuild(main)
	local controls = {
		CONFIG = build.configTab.controls.search, TREE = build.treeTab.controls.treeSearch,
		ITEMS = build.itemsTab.controls.uniqueDB.controls.search,
	}
	local control = assert(controls[args.view], "The selected tab has no supported search.")
	build.viewMode = args.view
	control:SetText(args.query, true)
	return { query = control.buf }
end

function tools.search_modifiers(main, args)
	local browser = require("Modules.ConfigModBrowser")
	return { modifiers = browser.Search(currentBuild(main).configTab, args.query, args.limit) }
end

function tools.search_gems(main, args)
	return require("Plugins.BuildPlanner.Discovery").searchGems(currentBuild(main), args)
end

function tools.search_build_options(main, args)
	return require("Plugins.BuildPlanner.Engine").withSnapshot(currentBuild(main), args, require("Plugins.BuildPlanner.Discovery").searchOptions)
end

function tools.calculate_build(main, args)
	return require("Plugins.BuildPlanner.Planner").calculate(currentBuild(main), args)
end

function tools.plan_build(main, args)
	return require("Plugins.BuildPlanner.Planner").plan(currentBuild(main), args)
end

function tools.compare_loadouts(main, args)
	return require("Plugins.BuildPlanner.Planner").compare(currentBuild(main), args)
end

function tools.optimize_equipment(main, args)
	return require("Plugins.BuildPlanner.Planner").optimize(currentBuild(main), args)
end

return tools
