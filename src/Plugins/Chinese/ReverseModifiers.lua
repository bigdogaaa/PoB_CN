-- Reverse the shipped display templates. Only use values supported by the PoB parser.
local M = {}

function M.surface(value)
	return value:gsub("　", ""):gsub(" ", ""):gsub(" ", ""):gsub("%s+", "")
		:gsub("（", "("):gsub("）", ")"):gsub("％", "%%"):gsub("＋", "+")
		:gsub("−", "-"):gsub("－", "-"):gsub("–", "-"):gsub("—", "-"):gsub("，", ",")
end

local function register(index, surface, shape, en, zh, guards, priority)
	if type(zh) ~= "string" or type(en) ~= "string" or not zh:find("[\128-\255]") then return end
	local signs = {}
	local template = surface(zh:gsub("([+-]?)%{(%d+)%}", function(sign, slot)
		signs[tonumber(slot)] = sign
		return "@" .. slot .. "@"
	end))
	local key, literals = shape(template)
	local source, english = shape(en)
	if key == "" then return end
	local captures = {}
	local cursor = 1
	for i, literal in ipairs(literals) do
		local pos = assert(key:find("#", cursor, true))
		captures[i] = key:sub(pos - 1, pos + 1) == "@#@" and tonumber(literal) or literal
		cursor = pos + 1
	end
	key = key:gsub("@#@", "#")
	-- Copy text can use an alternate Unicode sign and can include an advanced roll range.
	local rows = index[key]
	if not rows then rows = {}; index[key] = rows end
	rows[#rows + 1] = { captures = captures, english = english, template = source, guards = guards, signs = signs, priority = priority }
end

local function numeric(value)
	return tonumber((value:gsub("^[+]", "")))
end

local function semanticKey(line)
	local mods, extra = modLib.parseMod(line)
	if not mods or not mods[1] or extra then return end
	local keys = {}
	for _, mod in ipairs(mods) do
		keys[#keys + 1] = modLib.formatMod(mod)
	end
	table.sort(keys)
	return table.concat(keys, "\n")
end

local function render(row, actual)
	local values = {}
	for i, slot in ipairs(row.captures) do
		local value = actual[i]
		if not value then return end
		if type(slot) == "number" then
			local sign = row.signs[slot]
			if sign == "-" and value:sub(1, 1) ~= "-" or sign == "+" and value:sub(1, 1) == "-" then return end
			if values[slot] and values[slot] ~= value then return end
			values[slot] = value
		elseif numeric(slot) and numeric(value) ~= numeric(slot) or not numeric(slot) and value ~= slot then
			return
		end
	end
	for position, expected in pairs(row.guards or {}) do
		local i = tonumber(position)
		if values[i] and numeric(values[i]) ~= numeric(expected) then return end
		if not values[i] then values[i] = expected end
	end
	local i, complete = 0, true
	local line = row.template:gsub("#", function()
		i = i + 1
		local value = values[i]
		local sign = row.english[i]:match("^([+-]?)#$")
		if not sign then
			if value and numeric(value) ~= numeric(row.english[i]) then complete = false end
			return row.english[i]
		end
		if not value then complete = false
		elseif sign ~= "" then
			if sign == "+" and value:sub(1, 1) == "-" then complete = false end
			value = sign .. value:gsub("^[+-]", "")
		end
		return value or "#"
	end)
	if not complete then return end
	return line
end

function M.new(shape, fallback, provider, adaptations)
	local index = {}
	local function put(en, zh, guards, priority)
		register(index, M.surface, shape, en, zh, guards, priority)
	end
	local function add(dictionary, priority)
		for en, zh in pairs(dictionary or {}) do put(en, zh, nil, priority) end
	end
	local function addGuarded(dictionary, priority)
		for en, rules in pairs(dictionary or {}) do
			for _, rule in ipairs(rules) do put(en, rule[2], rule[1], priority) end
		end
	end
	add(provider.csd, 4)
	add(provider.csdJoined, 4)
	addGuarded(provider.guarded, 4)
	addGuarded(provider.guardedJoined, 4)
	add(provider.conditional, 3)
	add(provider.trade, 3)
	add(fallback, 2)
	add(adaptations, 2)
	add(provider.reference, 1)
	addGuarded(provider.referenceGuarded, 1)
	return function(line, preferred, modifierIds)
		local normalized = M.surface(line)
		local key, actual = shape(normalized)
		local function match(rows, validate)
			local best, signature, priority, ambiguous
			for _, row in ipairs(rows or {}) do
				local en = render(row, actual)
				if en then
					local meaning = en
					if validate then meaning = semanticKey(en) end
					if validate and not meaning and en:match("^%d+.* [Tt]o ") then
						en = "+" .. en
						meaning = semanticKey(en)
					end
					if meaning then
						if not priority or row.priority > priority then
							best, signature, priority, ambiguous = en, meaning, row.priority, false
						elseif priority == row.priority then
							if signature ~= meaning then ambiguous = true
							elseif en < best then best = en end
						end
					end
				end
			end
			if not ambiguous then return best end
		end
		if preferred then
			local candidates = {}
			for en, entry in pairs(preferred) do
				register(candidates, M.surface, shape, en, type(entry) == "table" and entry.zh or entry, nil, 5)
			end
			local mapped = match(candidates[key], false)
			if mapped then return mapped end
		end
		if modifierIds then
			local candidates = {}
			for _, id in ipairs(modifierIds) do
				for en, rules in pairs((provider.context or {})[id] or {}) do
					for _, rule in ipairs(rules) do register(candidates, M.surface, shape, en, rule[2], rule[1], 5) end
				end
			end
			local mapped = match(candidates[key], true)
			if mapped then return mapped end
		end
		return match(index[key], true)
	end
end

return M
