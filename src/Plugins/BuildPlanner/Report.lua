-- Snapshot the outputs of the upstream PoB calculation engine.
local locale = require("Modules.Localization")
local configOptions = require("Plugins.BuildPlanner.Settings").options
local array = { __jsontype = "array" }
local metricKeys = {
	"TotalDPS", "CombinedDPS", "FullDPS", "FullDotDPS", "TotalDotDPS", "TotalDot", "AverageHit",
	"IgniteDPS", "BleedDPS", "PoisonDPS", "TotalPoisonDPS", "ImpaleDPS", "MirageDPS",
	"CritChance", "CritMultiplier", "HitChance", "Speed", "ManaCost",
	"ManaPerSecondCost", "ManaRegenRecovery", "AreaOfEffectRadiusMetres",
	"ActiveMinionLimit", "HitSpeed", "PoisonChance", "PoisonDuration", "PoisonStacks",
	"Life", "LifeUnreserved", "Mana", "ManaUnreserved", "EnergyShield", "Ward", "TotalEHP",
	"Armour", "Evasion", "FireResist", "ColdResist", "LightningResist", "ChaosResist",
	"PhysicalMaximumHitTaken", "FireMaximumHitTaken", "ColdMaximumHitTaken", "LightningMaximumHitTaken",
	"ChaosMaximumHitTaken", "SpellSuppressionChance", "BlockChance", "SpellBlockChance",
}
for _, kind in ipairs({ "Physical", "Fire", "Cold", "Lightning", "Chaos" }) do
	metricKeys[#metricKeys + 1] = kind .. "HitAverage"
	metricKeys[#metricKeys + 1] = kind .. "Dot"
end
local metricSet = {}
for _, key in ipairs(metricKeys) do metricSet[key] = true end
local metricLabels = {
	TotalDPS = "主技能击中 DPS", CombinedDPS = "主技能综合 DPS", FullDPS = "汇总 DPS",
	FullDotDPS = "汇总持续伤害 DPS", IgniteDPS = "点燃 DPS", BleedDPS = "流血 DPS",
	TotalPoisonDPS = "中毒 DPS", TotalEHP = "有效生命池", Life = "生命上限",
}
local damageKinds = {
	["Full Poison DPS"] = "poison", ["Best Ignite DPS"] = "ignite", ["Best Bleed DPS"] = "bleed",
	["Full Impale DPS"] = "impale", ["Full DoT DPS"] = "damage_over_time",
	["Full Culling DPS"] = "culling", ["Full Decay DPS"] = "decay",
	["Best Caustic Ground DPS"] = "caustic_ground", ["Best Burning Ground DPS"] = "burning_ground",
	["Corrupting Blood DPS"] = "corrupting_blood",
}

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function stats(output)
	local values = {}
	for _, key in ipairs(metricKeys) do
		if finite(output[key]) then values[key] = output[key] end
	end
	return values
end

local function snapshot(build)
	local env = build.calcsTab.mainEnv
	local output = build.calcsTab.mainOutput
	local skill = env.player.mainSkill.activeEffect.grantedEffect
	local skills, warnings, missing = setmetatable({}, array), setmetatable({}, array), setmetatable({}, array)
	local equipment, groups = setmetatable({}, array), setmetatable({}, array)
	local requirementsMet = true
	for _, entry in ipairs(output.SkillDPS or {}) do
		if finite(entry.dps) and finite(entry.count) then
			skills[#skills + 1] = { name = locale.gem(entry.name), dps = entry.dps, count = entry.count,
				total_dps = entry.dps * entry.count, kind = damageKinds[entry.name] or "skill",
				part = entry.skillPart or "", source = entry.source or entry.trigger or "" }
		end
	end
	for index, group in ipairs(build.skillsTab.socketGroupList) do
		local gems = setmetatable({}, array)
		for _, gem in ipairs(group.gemList) do
			if gem.gemId and gem.gemData then
				gems[#gems + 1] = { id = gem.gemId, name = locale.gem(gem.nameSpec), level = gem.level,
					quality = gem.quality, enabled = gem.enabled == true, count = gem.count or 1 }
			end
		end
		groups[#groups + 1] = { index = index, label = group.label or "", enabled = group.enabled == true,
			include_in_full_dps = group.includeInFullDPS == true, gems = gems }
		if group.enabled then
			for _, gem in ipairs(group.gemList) do
				if gem.enabled and (gem.reqLevel or 0) > build.characterLevel then
					warnings[#warnings + 1] = locale.gem(gem.nameSpec) .. " requires level " .. gem.reqLevel
					requirementsMet = false
				end
			end
		end
	end
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		local item = build.itemsTab.items[slot.selItemId]
		if item then
			equipment[#equipment + 1] = { slot = slot.slotName, item = locale.item(item) }
		end
	end
	for slotName, item in pairsSortByKey(env.player.itemList) do
		local level = item.requirements and item.requirements.level
		if level and level > build.characterLevel then
			warnings[#warnings + 1] = slotName .. " requires level " .. level
			requirementsMet = false
		end
		for _, lines in ipairs({item.implicitModLines or {}, item.explicitModLines or {}}) do
			for _, line in ipairs(lines) do
				if line.extra and item:CheckModLineVariant(line) then
					warnings[#warnings + 1] = slotName .. " has a modifier PoB did not fully parse: " .. line.line
				end
			end
		end
	end
	for _, attribute in ipairs({ "Str", "Dex", "Int", "Omni" }) do
		local required = output["Req" .. attribute] or 0
		if required > (output[attribute] or 0) then
			warnings[#warnings + 1] = attribute .. " requirement: " .. required .. " required, " .. (output[attribute] or 0) .. " available."
			requirementsMet = false
		end
	end
	for _, resource in ipairs({ "Life", "Mana", "Rage", "ES" }) do
		if output[resource .. "CostWarning"] then warnings[#warnings + 1] = resource .. " cost exceeds the available pool." end
	end
	local used, ascendancy, secondary = build.spec:CountAllocNodes()
	local allocated = setmetatable({}, array)
	for id in pairsSortByKey(build.spec.allocNodes) do
		allocated[#allocated + 1] = { id = id, mastery_effect_id = build.spec.masterySelections[id] }
	end
	local maxPassive = build.characterLevel - 1 + 23 + (output.ExtraPoints or 0)
	if used > maxPassive then
		warnings[#warnings + 1] = "Passive allocation exceeds the level-based budget even with all quest points."
		requirementsMet = false
	end
	if ascendancy - secondary > 8 or secondary > 8 then
		warnings[#warnings + 1] = "Ascendancy allocation exceeds the point budget."
		requirementsMet = false
	end
	for _, key in ipairs(metricKeys) do
		if output[key] == math.huge then missing[#missing + 1] = key end
	end
	local configuration = setmetatable({}, array)
	for id, value in pairsSortByKey(build.configTab.input) do
		if configOptions[id] and (type(value) == "boolean" or type(value) == "string" or finite(value)) then
			configuration[#configuration + 1] = { id = id, value = value }
		end
	end
	local wither = { configured_stacks = build.configTab.input.multiplierWitheredStackCount or 0,
		max_stacks = 15, effect_per_stack = env.player.modDB:Max(nil, "WitherEffectStack") or 0 }
	wither.effective_stacks = wither.effect_per_stack > 0
		and math.min(wither.max_stacks, env.enemy.modDB:GetMultiplier("WitheredStack")) or 0
	wither.source = "unknown"
	if env.minion and env.minion.modDB:Flag(nil, "UnholyMight") then
		wither.source = "minion_unholy_might"
		wither.chance_on_hit = 25
		for id, node in pairs(build.spec.allocNodes) do
			if node.dn == "Unnatural Strength" or node.name == "Unnatural Strength" then
				wither.passive_id = id
				wither.passive_name = locale.passive(node.dn or node.name)
				break
			end
		end
	elseif env.player.modDB:Flag(nil, "UnholyMight") then
		wither.source = "player_unholy_might"
		wither.chance_on_hit = 25
	elseif wither.configured_stacks > 0 then
		wither.source = "configured"
	end
	if wither.configured_stacks > wither.max_stacks then
		warnings[#warnings + 1] = "Configured Wither stacks exceed the game's 15-stack cap."
	end
	local poison = {
		configured_enemy_stacks = build.configTab.input.multiplierPoisonOnEnemy or 0,
		effective_enemy_stacks = env.enemy.modDB:GetMultiplier("PoisonStack"),
		origin = build.configTab.input.multiplierPoisonOnEnemy ~= nil and "manual" or "engine",
	}
	local result = { name = build.buildName, level = build.characterLevel, class = build.spec.curClassName,
		ascendancy = build.spec.curAscendClassName, main_skill = locale.gem(skill.name),
		main_group = build.mainSocketGroup, enemy_level = build.configTab.enemyLevel,
		enemy_type = build.configTab.input.enemyIsBoss or build.configTab:GetDefaultState("enemyIsBoss") or "None",
		passive_points = used, passive_point_budget = maxPassive, requirements_met = requirementsMet,
		allocated_passives = allocated,
		stats = stats(output), full_dps_skills = skills, warnings = warnings, unbounded_stats = missing,
		equipment = equipment, skill_groups = groups, configuration = configuration, wither = wither, poison = poison }
	if output.Minion then result.minion_stats = stats(output.Minion) end
	return result
end

return { snapshot = snapshot, metricKeys = metricKeys, metricSet = metricSet, metricLabels = metricLabels, finite = finite }
