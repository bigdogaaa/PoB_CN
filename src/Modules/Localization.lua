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
	gem = identity, minion = identity, area = identity, description = identity, passive = identity, base = identity,
	slot = identity, lines = englishLines, modEntries = englishEntries, treeEntries = englishEntries,
	item = function(item) return item.name end,
	itemBase = function(item) return (item.baseName:gsub(" %(.+%)", "")) end,
	itemFlavour = function(_, lines) return lines end,
	itemSourceTerm = identity,
	itemTitle = function(item) return item.title end,
	gemTags = identity,
	calcValue = identity,
	calcDetail = identity,
	timelessStat = identity,
	treeVersion = identity,
	itemVariant = identity, itemMetric = identity, itemCategory = identity, itemCatalyst = identity, itemLeague = identity,
	itemImport = identity,
	isLocalizedItem = function() return false end,
	configHelp = function(_, text) return text end,
	configChoice = function(text) return text end,
	pasteText = function() return Paste() end,
	group = function(group) return group.displayLabel or "?" end,
	startRendering = function() return function() return false end end,
}

local host = require("Modules.PluginHost")
local settings = host.settings
if settings.language then
	local install = host.optional("Plugins." .. settings.language .. ".Plugin")
	if install then return install(settings) end
end
return english
