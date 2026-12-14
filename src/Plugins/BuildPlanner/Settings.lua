-- Read and write PoB configuration through a shared option index.
local settings = {}
local configList = require("Modules.ConfigOptions")
local configOptions = {}
for _, option in ipairs(configList) do
	if option.var then configOptions[option.var] = option end
end

settings.options = configOptions

local function finite(value)
	return type(value) == "number" and math.abs(value) < math.huge
end

function settings.apply(build, changes)
	for _, entry in ipairs(changes or {}) do
		local option = assert(configOptions[entry.id], "Unknown configuration option: " .. entry.id)
		local value, kind = entry.value, option.type
		if entry.id == "multiplierWitheredStackCount" then
			assert(finite(value) and value >= 0 and value <= 15, "Wither stacks must be between 0 and 15.")
		end
		if kind == "list" then
			assert(isValueInArrayPred(option.list, function(choice) return choice.val == value end), "Invalid choice for " .. entry.id)
		elseif kind == "check" then
			assert(type(value) == "boolean", "Expected a boolean for " .. entry.id)
		elseif kind == "text" then
			assert(type(value) == "string", "Expected a string for " .. entry.id)
		else
			assert(finite(value) and (kind == "float" or value % 1 == 0)
				and ((kind ~= "count" and kind ~= "float") or value >= 0), "Invalid number for " .. entry.id)
		end
		build.configTab.input[entry.id] = value
	end
	build.configTab:UpdateControls()
end

return settings
