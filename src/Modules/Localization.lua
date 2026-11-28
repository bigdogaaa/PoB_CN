-- Display boundary. Build data and parser inputs always use upstream identifiers.
local function identity(value) return value end
local function englishLines(lines) return table.concat(lines, "/") end
local function englishEntries(lines, _, first, last)
	local rows = {}
	for i = first or 1, last or #lines do
		rows[#rows + 1] = { first = i, last = i, original = lines[i], text = lines[i] }
	end
	return rows
end
local english = {
	readingSize = identity, buttonSize = identity,
	ui = identity, term = identity, stat = identity, affix = identity,
	gem = identity, description = identity, passive = identity, base = identity,
	slot = identity, lines = englishLines, modEntries = englishEntries, treeEntries = englishEntries,
	item = function(item) return item.name end,
	group = function(group) return group.displayLabel or "?" end,
	startRendering = function() return function() return false end end,
}

local function optional(module)
	local file = io.open(module:gsub("%.", "/") .. ".lua", "rb")
	if not file then return end
	file:close()
	return require(module)
end

local settings = optional("Plugins.Installed")
if settings and settings.language then
	local install = optional("Plugins." .. settings.language .. ".Plugin")
	if install then return install(settings) end
end
return english
