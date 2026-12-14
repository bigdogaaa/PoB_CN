-- Keep each displayed value intact, including tier placeholders and roll ranges.
local function shape(line)
	local parts, values, start, cursor = {}, {}, 1, 1
	while true do
		local pos = line:find("[#%d%(+%-]", cursor)
		if not pos then break end
		local value = line:match("^[+-]?%([+-]?%d+%.?%d*%-[+-]?%d+%.?%d*%)", pos)
			or line:match("^[+-]?#", pos)
			or line:match("^[+-]?%d+%.%d+", pos) or line:match("^[+-]?%d+", pos)
		if value then
			parts[#parts + 1] = line:sub(start, pos - 1) .. "#"
			values[#values + 1] = value
			start = pos + #value
			cursor = start
		else
			cursor = pos + 1
		end
	end
	return table.concat(parts) .. line:sub(start), values
end

local function guarded(rules, values)
	if not rules then return end
	local best, specificity = nil, -1
	for _, rule in ipairs(rules) do
		local matches, count = true, 0
		for index, literal in pairs(rule[1]) do
			if values[tonumber(index)] ~= literal then matches = false; break end
			count = count + 1
		end
		if matches then
			if count > specificity then best, specificity = rule[2], count
			elseif count == specificity and best ~= rule[2] then best = nil end
		end
	end
	return best
end

-- PoB splits some game descriptions across rows and spells out gem names.
local explicit = {
	["#% Chance to Block Spell Damage"] = "{1}% 法术伤害格挡率",
	["#% Chance to Block Attack Damage"] = "{1}% 攻击伤害格挡率",
	["Recover #% of Mana on Kill"] = "击败敌人时回复 {1}% 魔力",
	["Projectiles Pierce an additional Target"] = "投射物额外穿透一个目标",
	["#% chance to Intimidate Enemies for # seconds on Hit"] = "击中时有 {1}% 的几率威吓敌人，持续 {2} 秒",
	["Curse Enemies with Flammability on Hit"] = "击中时对敌人施加易燃诅咒",
	["Enemies within # metres are Blinded"] = "使 {1} 米内的敌人致盲",
	["Trigger a Socketed Spell on Using a Skill, with a # second Cooldown"] = "使用技能时触发一个插槽内的法术，冷却时间为 {1} 秒",
	["Spells Triggered this way have #% more Cost"] = "以此方式触发的法术总消耗额外提高 {1}%",
	["# Valour consumed for that Banner"] = "该旗帜每消耗 {1} 点勇气叠加一次",
	["You and Allies near your Banner have #% to Damage over Time Multiplier per"] = "你和旗帜附近的友军获得 {1}% 持续伤害加成，叠加条件：",
	["#% chance that if you would gain Power Charges, you instead gain up to"] = "获得暴击球时，有 {1}% 的几率直接获得",
	["your maximum number of Power Charges"] = "等同于自身暴击球上限的暴击球",
	["Triggers Level # Spectral Spirits when Equipped"] = "装备时触发 {1} 级幽魂之灵",
	["# to maximum number of Spectral Spirits"] = "{1} 幽魂之灵数量上限",
	["#% chance for Poisons inflicted with this Weapon to deal #% more Damage"] = "此武器造成的中毒有 {1}% 的几率额外造成 {2}% 总伤害",
}
local itemDescriptions = require("Plugins.Chinese.ItemDescriptions")
local damageTypes = { Fire = "火焰", Cold = "冰霜", Lightning = "闪电", Physical = "物理", Chaos = "混沌" }
for damage, label in pairs(damageTypes) do
	local key = "Adds # to # " .. damage .. " Damage"
	local cn = "附加 {1} 至 {2} 点" .. label .. "伤害"
	explicit[key] = cn
	explicit[key .. " to Attacks"] = "攻击" .. cn
	explicit[key .. " to Spells"] = "法术" .. cn
end
local conditions = {
	["While a Unique Enemy is in your Presence"] = "身边有传奇敌人时，",
	["While a Pinnacle Atlas Boss is in your Presence"] = "身边有异界巅峰首领时，",
}
local adaptations = require("Plugins.Chinese.PobStatAdaptations")
return function(fallback, provider, gem, passive)
	local function joinedFoulborn(key, values, id, translate)
		local foulborn = data and data.itemMods and data.itemMods.Foulborn
		if not id or not foulborn then return end
		local ids = data.foulbornMap and data.foulbornMap[id]
		if not ids and foulborn[id] then ids = { id } end
		local result
		for _, modId in pairs(ids or {}) do
			local mod = foulborn[modId]
			if mod and #mod > 1 and shape(table.concat(mod, " ")) == key then
				if result then return end
				local rows, index = {}, 0
				for _, part in ipairs(mod) do
					local partKey = shape(part)
					local original = partKey:gsub("#", function()
						index = index + 1
						return values[index]
					end)
					local translated, source = translate(original, modId, "exact")
					if not source then return end
					rows[#rows + 1] = translated
				end
				result = table.concat(rows, "\n")
			end
		end
		return result
	end

	local function translate(line, modId, clientOnly)
		if type(line) ~= "string" then return line end
		local pos = 1
		while line:byte(pos) == 94 do
			local code = line:match("^%^%d", pos) or line:match("^%^x%x%x%x%x%x%x", pos)
			if not code then break end
			pos = pos + #code
		end
		local plain = line:sub(pos)
		local key, values = shape(plain)
		local template, source
		if provider then
			local flatKey = key:gsub("%s+", " "):match("^ *(.-) *$")
			local context = provider.context and provider.context[modId]
			template = context and (guarded(context[key], values) or
				(clientOnly ~= "exact" and guarded(context[flatKey], values)))
			source = "client-id"
			if not template then
				template = guarded(provider.guarded[key], values) or provider.csd[key]
				source = "client-template"
			end
			if not template and clientOnly ~= "exact" then
				template = provider.csdJoined and
					(guarded(provider.guardedJoined[flatKey], values) or provider.csdJoined[flatKey])
				source = "client-joined"
			end
			if not template and clientOnly ~= "exact" and modId then
				local joined = joinedFoulborn(flatKey, values, modId, translate)
				if joined then return line:sub(1, pos - 1) .. joined, "client-foulborn" end
			end
			if not template and clientOnly then return line end
			if not template then
				template = provider.conditional and provider.conditional[plain]
				source = "localized-condition"
			end
			if not template then
				template = provider.trade[key]
				source = "localized-trade"
			end
			if not template then
				template = guarded(provider.referenceGuarded[key], values) or provider.reference[key]
				source = "community-reference"
			end
		end
		if clientOnly and not template then return line end
		if not template then
			template = fallback[plain] or fallback[key]
			source = "community-glossary"
		end
		if not template then
			template = explicit[key] or itemDescriptions[key] or adaptations.lines[key]
			source = "pob-adaptation"
		end
		if not template then
			template = adaptations.template(key, gem, passive)
			source = "pob-adaptation"
		end
		if not template then
			local cluster = adaptations.clusterSmallPassive
			if plain:sub(1, #cluster.en) == cluster.en then
				local effect = plain:sub(#cluster.en + 1)
				local translated = translate(effect, modId)
				if translated ~= effect then return line:sub(1, pos - 1) .. cluster.zh .. translated, "pob-adaptation" end
			end
			if plain:find("\n", 1, true) then
				local lines = {}
				for row in (plain .. "\n"):gmatch("(.-)\n") do
					local translated = translate(row, modId)
					if translated == row then return line end
					lines[#lines + 1] = translated
				end
				return line:sub(1, pos - 1) .. table.concat(lines, "\n"), "pob-adaptation"
			end
			local condition, effect = plain:match("^([^,]+), (.+)$")
			if conditions[condition] then
				local translated = translate(effect, modId)
				if translated ~= effect then return line:sub(1, pos - 1) .. conditions[condition] .. translated, "pob-adaptation" end
			end
			return line
		end
		return line:sub(1, pos - 1) .. template:gsub("{(%d+)}", function(i) return values[tonumber(i)] end), source
	end
	return translate, shape
end
