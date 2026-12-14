local reverse = require("Plugins.Chinese.ReverseModifiers")
local cluster = require("Plugins.Chinese.PobStatAdaptations").clusterSmallPassive
local damageNames = { ["物理"] = "Physical", ["火焰"] = "Fire", ["冰霜"] = "Cold",
	["闪电"] = "Lightning", ["混沌"] = "Chaos" }

local rarities = {
	["普通"] = "NORMAL", ["魔法"] = "MAGIC", ["稀有"] = "RARE",
	["传奇"] = "UNIQUE", ["傳奇"] = "UNIQUE", ["暗金"] = "UNIQUE",
	Normal = "NORMAL", Magic = "MAGIC", Rare = "RARE", Unique = "UNIQUE",
}
local properties = {
	["物品等级"] = "Item Level", ["物品等級"] = "Item Level", ["品质"] = "Quality", ["品質"] = "Quality",
	["插槽"] = "Sockets", ["护甲"] = "Armour", ["護甲"] = "Armour", ["闪避值"] = "Evasion",
	["闪避"] = "Evasion", ["能量护盾"] = "Energy Shield", ["能量護盾"] = "Energy Shield",
	["格挡率"] = "Chance to Block", ["攻击格挡率"] = "Chance to Block", ["物理伤害"] = "Physical Damage",
	["格挡几率"] = "Chance to Block", ["攻击暴击率"] = "Critical Strike Chance",
	["火焰,冰霜,闪电伤害"] = "Elemental Damage",
	["元素伤害"] = "Elemental Damage", ["混沌伤害"] = "Chaos Damage", ["暴击率"] = "Critical Strike Chance",
	["攻击速度"] = "Attacks per Second", ["每秒攻击次数"] = "Attacks per Second", ["武器范围"] = "Weapon Range",
	["等级"] = "Level", ["力量"] = "Str", ["敏捷"] = "Dex", ["智慧"] = "Int", ["智力"] = "Int", ["记忆丝线"] = "Memory Strands",
}
local states = {
	["需求"] = "Requirements:", ["需求:"] = "Requirements:", ["需求："] = "Requirements:",
	["需要"] = "Requirements:", ["需要:"] = "Requirements:", ["需要："] = "Requirements:",
	["已腐化"] = "Corrupted", ["已污染"] = "Corrupted", ["未鉴定"] = "Unidentified", ["未鑑定"] = "Unidentified",
	["已镜像"] = "Mirrored", ["已複製"] = "Mirrored", ["已分割"] = "Split", ["分裂"] = "Split",
	["忆境物品"] = "Synthesised Item", ["破裂物品"] = "Fractured Item", ["破碎物品"] = "Fractured Item",
	["塑界者物品"] = "Shaper Item", ["裂界者物品"] = "Elder Item", ["尊师物品"] = "Elder Item",
	["救赎者物品"] = "Redeemer Item", ["圣战者物品"] = "Crusader Item",
	["狩猎者物品"] = "Hunter Item", ["督军物品"] = "Warlord Item",
}
local markers = {
	{ "固定", "implicit" }, { "基底属性", "implicit" }, { "隐性", "implicit" }, { "隱性", "implicit" }, { "工艺", "crafted" },
	{ "制作", "crafted" }, { "附魔", "enchant" }, { "腐化", "corrupted" },
	{ "破裂", "fractured" }, { "破碎", "fractured" },
}
local function trim(line) return line:match("^%s*(.-)%s*$") end
local function isChinese(line) return line:find("[\228-\233][\128-\191][\128-\191]") ~= nil end
local function hasHeader(raw)
	local first = raw:match("^\239\187\191%s*([^\r\n]+)") or raw:match("^%s*([^\r\n]+)") or ""
	first = reverse.surface(first)
	return first:find("^稀有度") ~= nil or first:find("^物品类别") ~= nil or first:find("^物品類別") ~= nil
end

local function normalize(line)
	line = trim(line:gsub("：", ":"):gsub("％", "%%"):gsub("＋", "+"):gsub("−", "-")
		:gsub("－", "-"):gsub("–", "-"):gsub("—", "-"):gsub("（", "("):gsub("）", ")")
		:gsub("，", ","):gsub(" ", " "):gsub(" ", " "):gsub("　", " "))
	for digit, wide in ipairs({ "０", "１", "２", "３", "４", "５", "６", "７", "８", "９" }) do
		line = line:gsub(wide, tostring(digit - 1))
	end
	local label, rest = line:match("^([^:]+):%s*(.*)$")
	if label then
		local compact = reverse.surface(label)
		if compact == "稀有度" or compact == "物品类别" or compact == "物品類別" then line = compact .. ": " .. rest end
	end
	return line
end

local function property(line)
	local label, value = line:match("^([^:]+):%s*(.+)$")
	local id = label and properties[reverse.surface(label)]
	if id == "Sockets" then
		local colours = { ["红"] = "R", ["绿"] = "G", ["蓝"] = "B", ["白"] = "W", ["深渊"] = "A" }
		for zh, en in pairs(colours) do value = value:gsub(zh, en) end
		if value:find("[^RGBWA%s%-]") then return end
	end
	if id then
		return id .. ": " .. value:gsub("%s*%(已提高%)", ""):gsub("%s*%(已增加%)", "")
	end
end

local function isClipboardNote(line)
	return line:match("^出售获得通货%s*:") or line:match("^出售獲得通貨%s*:")
		or line:match("^点击右键以喝下药剂") or line:match("^右键点击激活")
		or line:match("^放入天赋树上配置好的") or line:match("^%([^%d].*%)%s*$")
end

local function isPanelMetadata(line, base, itemClass)
	if line == itemClass or line == "单手剑" or line == "双手剑" or line == "单手斧" or line == "双手斧" then return true end
	if base.flask then
		return line:match("^持续 .- 秒$") or line:match("^[%d.]+.- 秒内回复 %d+ 生命")
			or line:match("^[%d.]+.- 秒内回复 %d+ 魔力")
			or line:match("^每次使用会从") or line:match("^目前有 %d+ 充能次数")
	end
	if base.tincture then return line:match("^每 .- 秒造成魔力燃烧") or line:match("^失效后冷却时间") end
end

local function requirements(line)
	local value = line:match("^需求:%s*(.+)$") or line:match("^需要:%s*(.+)$")
	if not value then return end
	local fields = { "Requirements:" }
	for part in value:gmatch("[^,]+") do
		part = trim(part)
		local label, amount = part:match("^(.-)%s+(%d+)$")
		if not label then amount, label = part:match("^(%d+)%s*(.-)$") end
		local key = label and properties[trim(label)]
		if not (key == "Level" or key == "Str" or key == "Dex" or key == "Int") then return end
		fields[#fields + 1] = key .. ": " .. amount
	end
	if #fields > 1 then return table.concat(fields, "\n") end
end

-- Retain flags from both advanced-copy headings and standard clipboard suffixes.
local function tags(line)
	local flags = {}
	for _, marker in ipairs(markers) do
		if line:find(marker[1], 1, true) then flags[marker[2]] = true end
	end
	return flags
end

local function appendMod(out, line, flags)
	for _, id in ipairs({ "crafted", "fractured", "corrupted" }) do
		if flags[id] then line = "{" .. id .. "}" .. line end
	end
	if flags.enchant then line = line .. " (enchant)"
	elseif flags.implicit then line = line .. " (implicit)" end
	out[#out + 1] = line
end

local function extractRolls(line)
	local ranges = {}
	local rolls = line:gsub("()([+-]?%d+%.?%d*)%s*(%(%s*[+-]?[%d%.]+%s*%-%s*[+-]?[%d%.]+%s*%))", function(pos, value, range)
		local number = tonumber(value)
		if value:sub(1, 1) == "-" and line:sub(pos - 1, pos - 1):find("[%d)]") then number = -number end
		ranges[number] = ranges[number] == nil and range:gsub("%s+", "") or false
		return value
	end)
	return rolls, ranges
end

local function itemSpecific(line)
	local lead, low, high, damage = line:match("^(.-)附加%s*(%d+%.?%d*)%s*%-%s*(%d+%.?%d*)%s*基础(.-)伤害$")
	if damage and damageNames[damage] and (lead == "该装备" or lead == "攻击和法术" or lead == "法术和攻击") then
		return "Adds " .. low .. " to " .. high .. " " .. damageNames[damage] .. " Damage"
			.. (lead == "该装备" and "" or " to Attacks and Spells")
	end
	local block = line:match("^%+?(%d+%.?%d*)%% 攻击伤害格挡几率$")
	if block then return "+" .. block .. "% Chance to Block Attack Damage" end
	local size = line:match("^角色体型缩小%s*(%d+%.?%d*)%%$")
	if size then return size .. "% reduced Character Size" end
	if line == "敌人无法偷取你的生命" then return "Enemies Cannot Leech Life From you" end
	local blind = line:match("^近战武器击中时有%s*(%d+)%%%s*的几率致盲敌人$")
	if blind then return blind .. "% chance to Blind Enemies on Hit with Melee Weapons" end
	local effect = line:match("^近战武器造成的致盲效果提高%s*(%d+)%%$")
	if effect then return effect .. "% increased Effect of Blind from Melee Weapons" end
	local stacks, time = line:match("^近战武器击中施加%s*(%d+)%s*层死亡凋零减益,%s*持续%s*(%d+)%s*秒$")
	if stacks then return "Melee Weapon Hits Inflict " .. stacks .. " Withered Debuffs for " .. time .. " seconds" end
	local vines = line:match("^近战武器击中时有%s*(%d+)%%%s*的几率施加一层缓速藤蔓$")
	if vines then return vines .. "% chance to inflict a Grasping Vine on Melee Weapon Hit" end
	local elemental = line:match("^元素伤害提高%s*(%d+%.?%d*)%%$")
	if elemental then return elemental .. "% increased Elemental Damage" end
	local mana = line:match("^魔力再生速度加快%s*(%d+%.?%d*)%%$")
	if mana then return mana .. "% increased Mana Regeneration Rate" end
end

local function restoreRolls(line, ranges)
	if not next(ranges) then return line end
	local counts = {}
	for value in line:gmatch("[+-]?%d+%.?%d*") do
		local number = tonumber(value)
		counts[number] = (counts[number] or 0) + 1
	end
	return (line:gsub("[+-]?%d+%.?%d*", function(value)
		local number = tonumber(value)
		return counts[number] == 1 and ranges[number] and value .. ranges[number] or value
	end))
end

return function(text, words, equipment, provider, shape, adaptations)
	local bases, unique, flavours, translate, clusterNotables
	local affixNamesByPool = {}
	local function findModifierIds(pool, name)
		local byName = affixNamesByPool[pool]
		if not byName then
			byName = {}
			for id, mod in pairs(pool) do
				if mod.affix and mod.affix ~= "" then
					local key = reverse.surface(text.affix(mod.affix, id))
					byName[key] = byName[key] or {}
					byName[key][#byName[key] + 1] = id
				end
			end
			affixNamesByPool[pool] = byName
		end
		return byName[reverse.surface(name)]
	end
	local function warm()
		translate = reverse.new(shape, words.stat, provider, adaptations)
		bases, unique, flavours, clusterNotables = {}, {}, {}, {}
		local function add(index, zh, en)
			if not zh or not isChinese(zh) then return end
			local key = reverse.surface(normalize(zh))
			local values = index[key] or {}
			values[en] = true
			index[key] = values
		end
		local clientBases = (provider.clientTerms or {}).base or {}
		for en, itemBase in pairs(data.itemBases) do
			for _, alias in ipairs({ text.base(en), clientBases[en] or en, words.item[en] or en,
				equipment.base_by_id[itemBase.baseId] or en }) do
				add(bases, alias, en)
			end
		end
		for en, zh in pairs(words.item) do add(unique, zh, en) end
		for en, zh in pairs(equipment.item) do add(unique, zh, en) end
		for en, zh in pairs(provider.item or {}) do add(unique, zh, en) end
		for node in pairs((data.clusterJewels or {}).notables or {}) do
			if type(node) == "string" then add(clusterNotables, text.passive(node), node) end
		end
		for _, group in ipairs({ equipment.flavour, equipment.base_flavour }) do
			for _, lines in pairs(group) do
				for _, flavour in ipairs(lines) do flavours[reverse.surface(normalize(flavour))] = true end
			end
		end
	end
	local function sole(candidates)
		local first = next(candidates or {})
		if first and not next(candidates, first) then return first end
	end
	local function resolveBase(line, magic)
		if data.itemBases[line] then return line end
		local key = reverse.surface(line)
		local exact = sole(bases[key])
		if exact or not magic then return exact end
		local best, length = {}, 0
		for alias, candidates in pairs(bases) do
			if #alias >= length and key:find(alias, 1, true) then
				if #alias > length then best, length = {}, #alias end
				for name in pairs(candidates) do best[name] = true end
			end
		end
		return sole(best)
	end
	return function(raw)
		if not hasHeader(raw) then return raw end
		if not translate then warm() end
		local lines = {}
		for line in raw:gsub("^\239\187\191", ""):gmatch("[^\r\n]+") do
			line = normalize(line)
			if line ~= "" then lines[#lines + 1] = line end
		end
		local start = lines[1] and (lines[1]:find("^物品类别:") or lines[1]:find("^物品類別:")) and 2 or 1
		local itemClass = start == 2 and lines[1]:match(":%s*(.+)$")
		local rarity = lines[start] and (lines[start]:match("^稀有度:%s*(.+)$") or lines[start]:match("^Rarity:%s*(.+)$"))
		rarity = rarity and (rarities[rarity] or rarity)
		if rarity ~= "NORMAL" and rarity ~= "MAGIC" and rarity ~= "RARE" and rarity ~= "UNIQUE" then
			return nil, "无法识别中文装备的稀有度。请复制完整的装备文本。"
		end
		local names = {}
		local i = start + 1
		while lines[i] and lines[i] ~= "--------" do names[#names + 1] = lines[i]; i = i + 1 end
		local unidentified = false
		for _, line in ipairs(lines) do if states[line] == "Unidentified" then unidentified = true; break end end
		local hasTitle = (rarity == "RARE" or rarity == "UNIQUE") and not unidentified
		local baseLine = names[hasTitle and 2 or 1]
		local base = baseLine and resolveBase(baseLine, rarity == "MAGIC")
		if not base then return nil, "无法唯一识别装备底材：" .. (baseLine or "未找到底材") end
		local title = names[1]
		if rarity == "UNIQUE" and hasTitle and isChinese(title) then
			local candidates = unique[reverse.surface(title)] or {}
			local matching = {}
			for en in pairs(candidates) do
				if main and main.uniqueDB and main.uniqueDB.list and main.uniqueDB.list[en .. ", " .. base] then matching[en] = true end
			end
			title = sole(matching) or sole(candidates)
			if not title then return nil, "无法唯一识别传奇装备：" .. names[1] end
		end
		local out = { "Rarity: " .. rarity }
		if hasTitle then out[#out + 1] = title end
		out[#out + 1] = base
		local flags, modifierIds, seenLevel = {}, nil, false
		local itemBase = data.itemBases[base]
		local affixes = (itemBase.subType and data.itemMods[itemBase.type .. itemBase.subType])
			or data.itemMods[itemBase.type] or data.itemMods.Item or {}
		local identity = provider.identity or {}
		local uniqueLines = rarity == "UNIQUE" and identity.unique and identity.unique[title]
		local uniqueBlocks = rarity == "UNIQUE" and identity["unique-block"] and identity["unique-block"][title]
		while lines[i] do
			local line = lines[i]
			local mapped = states[line] or property(line) or requirements(line)
			if line == "--------" then
				flags, modifierIds = {}, nil
				out[#out + 1] = line
			elseif mapped then
				if mapped:match("^Item Level:") then seenLevel = true end
				out[#out + 1] = mapped
			elseif line:find("^{") and isChinese(line) then
				local name = line:match("“(.-)”") or line:match('"(.-)"') or line:match("「(.-)」")
				flags = tags(line:match("^(.-)“") or line:match('^(.-)"') or line:match("^(.-)「") or line)
				modifierIds = name and findModifierIds(affixes, name)
				-- A native advanced-copy header keeps displayed rolls independent of quality.
				local names = { "Explicit" }
				for _, flag in ipairs({ "crafted", "fractured", "corrupted", "implicit" }) do
					if flags[flag] then names[#names + 1] = flag:gsub("^%l", string.upper) end
				end
				out[#out + 1] = "{ " .. table.concat(names, " ") .. " Modifier }"
			elseif not isChinese(line) then
				out[#out + 1] = line
			elseif isClipboardNote(line) or not seenLevel and isPanelMetadata(line, itemBase, itemClass) then
				-- PoB derives the displayed panel from the base and parsed modifiers.
			elseif not flavours[reverse.surface(line)] then
				local suffix = line:match("%s*%(([^()]+)%)$")
				local formatter = suffix and tags(suffix)
				if suffix == "enchant" or suffix == "implicit" or suffix == "crafted" or suffix == "fractured" then
					formatter = { [suffix] = true }
				end
				local effective = {}
				for key in pairs(flags) do effective[key] = true end
				if formatter and next(formatter) then
					for key in pairs(formatter) do effective[key] = true end
					line = trim(line:gsub("%s*%([^()]+%)$", ""))
				end
				if not isClipboardNote(line) then
					local rolls, ranges = extractRolls(line)
					local combined, consumed
					for ahead = 3, 1, -1 do
						if lines[i + ahead] then
							local possible = table.concat(lines, "\n", i, i + ahead)
							if not possible:find("--------", 1, true) then
								local whole, wholeRanges = extractRolls(possible)
								combined = translate(whole, uniqueBlocks, modifierIds)
								if combined then consumed, ranges = ahead, wholeRanges; break end
							end
						end
					end
					rolls = rolls:gsub("%s*%-%s*数值不可调整$", "")
					mapped = combined or translate(rolls, uniqueLines, modifierIds) or itemSpecific(rolls)
					local clusterText = normalize(cluster.zh)
					local also, effect = rolls:match("^(增加的小天赋还获得:)%s*(.+)$")
					if not mapped and also then
						effect = translate(effect, nil, modifierIds) or itemSpecific(effect)
						if effect then mapped = "Added Small Passive Skills also grant: " .. effect end
					end
					if not mapped and rolls:sub(1, #clusterText) == clusterText then
						local effect = translate(trim(rolls:sub(#clusterText + 1)), nil, modifierIds)
						if effect then mapped = cluster.en .. effect end
					end
					local notable = rolls:match("^其中%s*1%s*个增加的天赋为%s*(.+)$")
					if not mapped and notable then
						local en = sole(clusterNotables[reverse.surface(notable)])
						if en then mapped = "1 Added Passive Skill is " .. en end
					end
					if not mapped then return nil, "无法可靠识别装备词缀：" .. line end
					mapped = restoreRolls(mapped, ranges)
					for part in mapped:gmatch("[^\n]+") do appendMod(out, part, effective) end
					i = i + (consumed or 0)
				end
			end
			i = i + 1
		end
		return table.concat(out, "\n")
	end, hasHeader
end
