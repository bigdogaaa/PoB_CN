-- Discover game and configuration identifiers from the selected build.
local locale = require("Modules.Localization")
local array = { __jsontype = "array" }
local report = require("Plugins.BuildPlanner.Report")
local configOptions = require("Plugins.BuildPlanner.Settings").options
local discovery = {}

local function matches(query, ...)
	for i = 1, select("#", ...) do
		if tostring(select(i, ...) or ""):lower():find(query, 1, true) then return true end
	end
	return false
end

function discovery.searchGems(build, args)
	local rows = setmetatable({}, array)
	local query = args.query:lower()
	for id, gem in pairsSortByKey(build.data.gems) do
		local effect = gem.grantedEffect
		local kind = effect.support and "support" or "active"
		local name = locale.gem(gem.name)
		if not effect.unsupported and (args.kind == "all" or args.kind == kind) and matches(query, id, name, gem.name) then
			rows[#rows + 1] = { id = id, name = name, english_name = gem.name, kind = kind,
				natural_max_level = gem.naturalMaxLevel }
			if #rows >= args.limit then break end
		end
	end
	return { gems = rows }
end

function discovery.searchOptions(build, args)
	local rows = setmetatable({}, array)
	local query = args.query:lower()
	local function add(id, name, kind, values, english, details)
		if #rows < args.limit and matches(query, id, name, english) then
			details = details or {}
			details.id, details.name, details.kind, details.choices = id, name, kind, values
			rows[#rows + 1] = details
		end
	end
	if args.kind == "class" then
		for id, class in pairsSortByKey(build.spec.tree.classes) do
			local choices = setmetatable({}, array)
			for ascendId, ascendancy in pairsSortByKey(class.classes) do
				choices[#choices + 1] = { value = ascendId, label = locale.ui(ascendancy.name) }
			end
			add(id, locale.ui(class.name), "class", choices, class.name)
		end
	elseif args.kind == "slot" then
		for _, slot in ipairs(build.itemsTab.orderedSlots) do
			if not slot.inactive then add(slot.slotName, locale.slot(slot.slotName), "slot") end
		end
	elseif args.kind == "metric" then
		for _, key in ipairs(report.metricKeys) do add(key, report.metricLabels[key] or key, "metric") end
	else
		for id, option in pairsSortByKey(configOptions) do
			local choices
			if option.type == "list" then
				choices = setmetatable({}, array)
				for _, entry in ipairs(option.list) do
					if type(entry.val) == "string" or type(entry.val) == "number" or type(entry.val) == "boolean" then
						choices[#choices + 1] = { value = entry.val, label = StripEscapes(locale.configChoice(entry.label)) }
					end
				end
			end
			local details = { description = type(option.tooltip) == "string" and StripEscapes(locale.configHelp(id, option.tooltip)) or nil,
				value = build.configTab.input[id] }
			if id == "multiplierWitheredStackCount" then
				details.minimum, details.maximum, details.unit = 0, 15, "stacks"
			end
			add(id, StripEscapes(locale.ui(option.label or id)), option.type, choices, option.label, details)
		end
	end
	return { options = rows }
end

return discovery
