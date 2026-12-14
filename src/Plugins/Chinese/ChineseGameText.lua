-- Only use this module at presentation and search boundaries. Imports, saved
-- builds, wiki links and damage calculations use the original English names.
local function dictionary(name)
	local file = assert(io.open("Plugins/Chinese/Data/" .. name .. ".json", "rb"))
	local json = file:read("*a")
	file:close()
	local words, _, err = require("dkjson").decode(json)
	return assert(words, err)
end
local words = dictionary("zh-CN")
local affixes = dictionary("affix-names")
local equipment = dictionary("equipment-client")
local clientDetails = dictionary("detail-text-client")
local worldNames = dictionary("world-text-client")
local reviewedDetails = dictionary("detail-text-review")
local variantNames = require("Plugins.Chinese.ItemVariantTerms")
local flavourFallback = require("Plugins.Chinese.ItemFlavour")
local clientLabels = {}

for name, chinese in pairs(words.gem) do
	words.gem[name] = chinese:gsub("%(辅%)", "（辅）")
end
for _, dictionary in ipairs({ words.gem, words.passive, words.item }) do
	for english, chinese in pairs(dictionary) do
		local key = english:lower()
		local existing = clientLabels[key]
		if existing == nil then
			clientLabels[key] = chinese
		elseif existing ~= chinese then
			clientLabels[key] = false
		end
	end
end

return function()
	local text = {}
	function text.clientItemLabel(name)
		local key = name:lower()
		return clientLabels[key] or clientLabels[key .. " support"] or name
	end

	function text.passive(name)
		return worldNames.passive[name] or words.passive[name] or clientDetails[name] or reviewedDetails[name] or words.stat[name] or name
	end

	function text.minion(name, id)
		local corpse = words.item[name .. " Corpse"]
		return worldNames.minion_by_id[id] or worldNames.minion[name] or words.item[name]
			or (corpse and (corpse:gsub("的尸体$", ""):gsub("尸体$", ""))) or text.gem(name)
	end

	function text.area(name)
		local area, qualifier = name:match("^(.-) %((.+)%)$")
		local act = qualifier and qualifier:match("^Act (%d+)$")
		if area and qualifier == "Map" then
			return (worldNames.area[area] or area) .. "（地图）"
		elseif area and act then
			return (worldNames.area[area] or area) .. "（第 " .. act .. " 章）"
		end
		return worldNames.area[name] or text.ui(name)
	end

	function text.gem(name)
		if type(name) ~= "string" then return name end
		local label = words.gem[name] or words.gem[name .. " Support"] or clientDetails[name]
			or reviewedDetails[name] or variantNames[name] or (text.ui and text.ui(name)) or name
		if label == name then
			local actor, skill = name:match("^(.-): (.+)$")
			if actor then
				local localActor, localSkill = text.minion(actor), text.gem(skill)
				if localActor ~= actor or localSkill ~= skill then return localActor .. "：" .. localSkill end
			end
		end
		return label
	end

	function text.group(group)
		local name = group.displayLabel or "?"
		if group.label and group.label ~= "" then return name end
		if name == "<No active skills>" then return "<无主动技能>" end
		return (name:gsub("[^,]+", function(part)
			local space, gem = part:match("^(%s*)(.*)$")
			return space .. text.gem(gem)
		end))
	end

	function text.description(line)
		if type(line) ~= "string" then return line end
		local detail = clientDetails[line] or words.skillDescription[line] or reviewedDetails[line:match("^%s*(.-)%s*$")]
		if detail then return detail end
		local reminder = clientDetails[line:match("^%((.+)%)$")]
		if reminder then return "（" .. reminder .. "）" end
		if line:find("\n", 1, true) then return (line:gsub("[^\n]+", text.description)) end
		return line
	end

	function text.base(name)
		local foulborn = name:match("^Foulborn (.+)$")
		if foulborn then
			local title = text.base(foulborn)
			if title ~= foulborn then return "秽生·" .. title end
		end
		return equipment.item[name] or equipment.base[name] or words.item[name] or name
	end

	function text.itemFlavour(id, lines, base)
		local localized = equipment.flavour[id] or equipment.base_flavour[base] or flavourFallback[id] or lines
		local clean = {}
		for index, line in ipairs(localized) do
			clean[index] = line:gsub("<default>{([^}]+)}", "%1")
		end
		return clean
	end

	function text.itemSourceTerm(name)
		return equipment.upgrade_terms[name] or text.base(name)
	end

	function text.itemBase(item)
		return (item.base and equipment.base_by_id[item.base.baseId])
			or text.base((item.baseName:gsub(" %(.+%)", "")))
	end

	function text.item(item)
		local base = item.baseName and text.itemBase(item)
		if base and item.type == "Viscera" then
			local tier = item.name:match("^(Greater) ") or item.name:match("^(Lesser) ")
			if tier and base == text.base(item.baseName) then
				return (tier == "Greater" and "高阶" or "低阶") .. base
			end
			return base
		end
		if item.title and base then
			local title = item.rarity == "UNIQUE" or item.rarity == "RELIC"
			return (title and text.base(item.title) or text.itemTitle(item)) .. ", " .. base
		end
		if base and item.namePrefix and item.nameSuffix then
			local suffix = item.nameSuffix:match("^%s*(.-)%s*$")
			local prefix = item.namePrefix:match("^%s*(.-)%s*$")
			local localizedSuffix = text.affix(suffix)
			local localizedPrefix = text.affix(prefix)
			if suffix ~= "" and localizedSuffix == suffix then
				return localizedPrefix .. (prefix ~= "" and " " or "") .. base .. " " .. suffix
			end
			return localizedSuffix .. localizedPrefix .. (localizedPrefix:match("[A-Za-z]$") and " " or "") .. base
		end
		return text.base(item.name)
	end

	local slots = {
		Weapon = "武器", Helmet = "头盔", ["Body Armour"] = "胸甲", Gloves = "手套",
		Boots = "鞋子", Amulet = "项链", Ring = "戒指", Belt = "腰带",
		Flask = "药剂", Graft = "移植物", Abyssal = "深渊插槽",
		Tincture = "萃取液", Charm = "咒符", Relic = "圣物", Socket = "插槽",
	}

	function text.slot(name)
		local swap = name:match("^(.+) Swap$")
		if swap then return text.slot(swap) .. "（备用）" end
		local label, suffix = name:match("^(.-)(%s*#?%d*)$")
		return slots[label] and slots[label] .. suffix or text.ui(name)
	end

	function text.setModifierProvider(provider)
		local resolver, shape = require("Plugins.Chinese.ModifierText")(words.stat, provider, text.gem, text.passive)
		text.itemImport, text.isLocalizedItem = require("Plugins.Chinese.ItemImport")(text, words, equipment, provider or {}, shape,
			require("Plugins.Chinese.PobStatAdaptations").lines)
		text.preserveItemUnicode = true
		text.resolveStat = resolver
		text.stat = function(line, modId) return (text.resolveStat(line, modId)) end
		local identity = provider and provider.identity or {}
		local blockSizes = {}
		for title, records in pairs(identity["unique-block"] or {}) do
			for _, record in pairs(records) do
				blockSizes[title] = math.max(blockSizes[title] or 0, type(record) == "table" and record.parts or 2)
			end
		end
		text.hasUniqueBlocks = function(title)
			return blockSizes[title]
		end
		text.identityStat = function(kind, id, original, display)
			local index = identity[kind]
			local record = index and index[tostring(id)]
			local translated = record and record[original]
			if not translated then return end
			-- Only use exact client evidence when the tooltip still shows those values.
			local color = display:match("^(%^x%x%x%x%x%x%x)") or display:match("^(%^%d)") or ""
			local body = display:sub(#color + 1)
			if type(translated) == "string" then
				if body == original then return color .. translated, "client-identity" end
				return
			end
			if body == original then return color .. translated.zh, translated.source or "client-identity" end
			if not translated.template then return end
			local originalKey = shape(original)
			local key, values = shape(body)
			if key ~= originalKey then return end
			for index, value in pairs(translated.guards) do
				if values[tonumber(index)] ~= value then return end
			end
			return color .. translated.template:gsub("([+-]?){(%d+)}", function(sign, index)
				local value = values[tonumber(index)]
				if sign ~= "" then return sign .. value:gsub("^[+-]", "") end
				return value
			end), translated.source or "client-identity"
		end
	end
	text.setModifierProvider(nil)

	local function colorPrefix(label)
		return label:match("^(%^x%x%x%x%x%x%x)") or label:match("^(%^%d)") or ""
	end

	function text.uniqueBlock(title, lines, first, limit, format)
		local raw, result, last, origin, marker, resultMarker
		local visualColor
		for index = first, math.min(#lines, first + limit - 1) do
			local row = lines[index]
			local formatted, annotation = format(row)
			if not formatted then break end
			local color = colorPrefix(formatted)
			if formatted:sub(#color + 1) ~= row.line then break end
			if visualColor and color ~= visualColor then
				local plain = colorCodes.MAGIC
				local unsupported = colorCodes.UNSUPPORTED
				if (visualColor == plain and color == unsupported) or (visualColor == unsupported and color == plain) then
					visualColor = unsupported
				else
					break
				end
			end
			if marker and annotation and marker ~= annotation then break end
			visualColor, marker = visualColor or color, marker or annotation
			raw = raw and (raw .. "\n" .. row.line) or row.line
			if index > first then
				local label, source
				if title then
					label, source = text.identityStat("unique-block", title, raw, visualColor .. raw)
				else
					label, source = text.resolveStat(visualColor .. raw, nil, "exact")
				end
				if source then result, last, origin, resultMarker = label, index, source, marker end
			end
		end
		return result, last, origin, resultMarker
	end
	function text.affix(name, id)
		if id and affixes.byId[id] then return affixes.byId[id] end
		local prefix, key, suffix = name:match("^(%s*)(.-)(%s*)$")
		return affixes.byName[key] and (prefix .. affixes.byName[key] .. suffix) or name
	end

	-- Merge for display only after PoB has identified a single modifier.
	local function translatedRows(lines, id, continuation, first, last, kind, nodeId)
		local result = {}
		local index = first or 1
		last = last or #lines
		while index <= last do
			local stop = continuation(lines, index, last, id)
			local combined = stop > index and table.concat(lines, "\n", index, stop)
			local label, source
			if combined and kind then
				label, source = text.identityStat(kind, nodeId, combined, combined)
			end
			if combined and not source then label, source = text.resolveStat(combined, id, true) end
			if source then
				result[#result + 1] = { first = index, last = stop, original = combined, text = label, source = source }
			else
				for i = index, stop do
					local single, origin = text.resolveStat(lines[i], id)
					result[#result + 1] = { first = i, last = i, original = lines[i], text = single, source = origin }
				end
			end
			index = stop + 1
		end
		return result
	end

	local function itemContinuation(lines, index, last, id)
		if index >= last or not itemLib or not modLib then return index end
		local mods, extra = modLib.parseMod(itemLib.applyRange(lines[index], 1))
		if mods and not extra then return index end
		mods, extra = itemLib.parseCombinedModLines(lines[index], lines[index + 1], 1)
		if mods and not extra then return index + 1 end
		local nextMods, nextExtra = modLib.parseMod(itemLib.applyRange(lines[index + 1], 1))
		if not nextMods or nextExtra then
			-- When the parser cannot model an effect, an exact client line break
			-- can still establish the boundary for two incomplete fragments.
			local _, source = text.resolveStat(lines[index] .. "\n" .. lines[index + 1], id, "exact")
			if source then return index + 1 end
		end
		return index
	end

	function text.modEntries(mod, id)
		return translatedRows(mod, id, itemContinuation)
	end

	function text.treeEntries(stats, mods, first, last, kind, id)
		local rows = translatedRows(stats, nil, function(lines, index, limit)
			local stop = index
			if kind then
				for following = limit, index + 1, -1 do
					local block = table.concat(lines, "\n", index, following)
					if text.identityStat(kind, id, block, block) then return following end
				end
			end
			while mods and stop < limit and mods[stop + 1] and mods[stop + 1].combined do
				stop = stop + 1
			end
			if stop == index and mods and mods[index] and (not mods[index].list or mods[index].extra) then
				for following = index + 1, limit do
					local nextMod = mods[following]
					if not nextMod or (nextMod.list and not nextMod.extra) then break end
					local _, source = text.resolveStat(table.concat(lines, "\n", index, following), nil, "exact")
					if source then return following end
				end
			end
			return stop
		end, first, last, kind, id)
		if kind then
			for _, row in ipairs(rows) do
				local official, source = text.identityStat(kind, id, row.original, row.original)
				if official then
					row.text, row.source = official, source
				end
			end
		end
		for _, row in ipairs(rows) do
			if not row.source and text.ui then row.text = text.ui(row.text) end
		end
		return rows
	end

	function text.lines(mod, modId)
		local labels = {}
		for i, row in ipairs(text.modEntries(mod, modId)) do labels[i] = row.text:gsub("\n", " ") end
		return table.concat(labels, "/")
	end

	return text
end
