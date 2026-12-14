-- Draft and compare builds through the PoB adapter.
local passives = require("Plugins.BuildPlanner.Passives")
local engine = require("Plugins.BuildPlanner.Engine")
local report = require("Plugins.BuildPlanner.Report")
local configure = require("Plugins.BuildPlanner.Settings").apply
local snapshot, finite, metricSet = report.snapshot, report.finite, report.metricSet
local isolated, newDetached, recalculate = engine.isolated, engine.newDetached, engine.recalculate
local planner = {}
local array = { __jsontype = "array" }

local function setSkills(build, groups, mainGroup)
	local tab = build.skillsTab
	if groups then
		wipeTable(tab.socketGroupList)
		for _, group in ipairs(groups) do
			assert(not group.slot or build.itemsTab.slots[group.slot], "Unknown gem socket slot.")
			local socketGroup = { gemList = {}, label = group.label, slot = group.slot, enabled = group.enabled,
				includeInFullDPS = group.include_in_full_dps, mainActiveSkill = group.active_skill,
				mainActiveSkillCalcs = group.active_skill }
			local activeGems = 0
			for _, input in ipairs(group.gems) do
				local gem = assert(build.data.gems[input.id], "Unknown gem ID. Use search_gems: " .. input.id)
				assert(not gem.grantedEffect.unsupported, "PoB does not calculate this gem: " .. gem.name)
				if input.enabled and not gem.grantedEffect.support then activeGems = activeGems + 1 end
				local level = input.level or gem.naturalMaxLevel
				assert(gem.grantedEffect.levels[level], "Unavailable gem level for " .. gem.name)
				socketGroup.gemList[#socketGroup.gemList + 1] = { gemId = input.id, nameSpec = gem.name,
					level = level, quality = input.quality, enabled = input.enabled, count = input.count,
					enableGlobal1 = true, enableGlobal2 = input.include_vaal, skillPart = input.skill_part }
			end
			assert(not group.enabled or activeGems > 0, "An enabled gem group must contain an enabled active gem.")
			tab:ProcessSocketGroup(socketGroup)
			tab.socketGroupList[#tab.socketGroupList + 1] = socketGroup
		end
	end
	if mainGroup or groups then
		mainGroup = mainGroup or 1
		assert(tab.socketGroupList[mainGroup] and tab.socketGroupList[mainGroup].enabled, "The selected main skill group is unavailable.")
		build.mainSocketGroup = mainGroup
	end
end

local function editGems(build, changes)
	for _, change in ipairs(changes or {}) do
		local group = assert(build.skillsTab.socketGroupList[change.group], "Unknown skill group.")
		local gem
		for _, candidate in ipairs(group.gemList) do
			if candidate.gemId == change.id then
				assert(not gem, "This gem ID occurs twice in the group. Replace the skill group to edit it.")
				gem = candidate
			end
		end
		assert(gem, "The selected skill group does not contain this gem ID.")
		if change.level then
			assert(build.data.gems[gem.gemId].grantedEffect.levels[change.level], "Unavailable gem level.")
			gem.level = change.level
		end
		if change.quality then gem.quality = change.quality end
		if change.enabled ~= nil then gem.enabled = change.enabled end
		if change.count then gem.count = change.count end
		build.skillsTab:ProcessSocketGroup(group)
	end
end

local function setEquipment(build, changes, jewels)
	local tab = build.itemsTab
	tab:UpdateSockets()
	local expected = {}
	local ordered = {}
	for index, change in ipairs(changes or {}) do
		local isJewel = change.slot:match("^Jewel ") ~= nil
		if isJewel == jewels then
			local priority = change.slot:match("^Weapon 1") and 0 or change.slot:find("Abyssal Socket", 1, true) and 2 or 1
			ordered[#ordered + 1] = { change = change, index = index, priority = priority }
		end
	end
	table.sort(ordered, function(a, b)
		return a.priority < b.priority or (a.priority == b.priority and a.index < b.index)
	end)
	local updatedSockets = false
	for _, entry in ipairs(ordered) do
		local change = entry.change
		if entry.priority == 2 and not updatedSockets then
			tab:PopulateSlots()
			updatedSockets = true
		end
		local slot = assert(tab.slots[change.slot], "Unknown equipment slot: " .. change.slot)
		assert(not slot.inactive, "Inactive equipment slot: " .. change.slot)
		assert(expected[change.slot] == nil, "Duplicate equipment slot: " .. change.slot)
		local count = (change.unique_id and 1 or 0) + (change.item_text and 1 or 0) + (change.remove and 1 or 0)
		assert(count == 1, "Specify exactly one of unique_id, item_text, or remove for " .. change.slot)
		if change.remove then
			slot:SetSelItemId(0)
			expected[change.slot] = 0
		else
			local raw = change.item_text
			if change.unique_id then
				raw = assert(main.uniqueDB.list[change.unique_id], "Unknown unique ID. Use search_equipment.").raw
			end
			local item = new("Item"):Item(raw)
			assert(item.base and item.type, item.importError or "PoB could not parse the item's base.")
			assert(tab:IsItemValidForSlot(item, change.slot), "The item does not fit " .. change.slot)
			tab:AddItem(item, true)
			slot:SetSelItemId(item.id)
			expected[change.slot] = item.id
		end
		if change.active ~= nil then
			assert(change.slot:match("^Flask %d+$"), "active is supported for flask slots.")
			slot.active = change.active
			tab.activeItemSet[change.slot].active = change.active
		end
	end
	tab:PopulateSlots()
	for slotName, id in pairs(expected) do
		assert(tab.slots[slotName] and tab.slots[slotName].selItemId == id, "PoB invalidated equipment in " .. slotName)
	end
	return expected
end

function planner.calculate(build, args)
	return engine.withSnapshot(build, args, function(candidate)
		local items = candidate.itemsTab
		for _, expected in ipairs(args.verify_slots or {}) do
			local slot = items.slots[expected.slot]
			local item = slot and items.items[slot.selItemId]
			if expected.equipped then
				assert(item and not slot.inactive and items:IsItemValidForSlot(item, expected.slot),
					"Reference item did not fit active slot " .. expected.slot)
			else
				assert(not item, "PoB did not replace the original socket item in " .. expected.slot)
			end
		end
		return snapshot(candidate)
	end)
end

local function editBuild(build, args)
	local spec = build.spec
	if args.class_id then
		assert(spec.tree.classes[args.class_id], "Unknown class. Use search_build_options.")
		if spec.curClassId ~= args.class_id then spec:SelectClass(args.class_id) end
	end
	if args.ascendancy_id then
		assert(args.ascendancy_id == 0 or spec.curClass.classes[args.ascendancy_id], "Unknown ascendancy for the selected class.")
		if spec.curAscendClassId ~= args.ascendancy_id then spec:SelectAscendClass(args.ascendancy_id) end
	end
	build.characterLevel = args.level or build.characterLevel
	configure(build, args.configuration)
	setSkills(build, args.skill_groups, args.main_group)
	editGems(build, args.gem_changes)
	setEquipment(build, args.equipment, false)
	local steps = setmetatable({}, array)
	for _, step in ipairs(args.passive_steps or {}) do
		local result
		if step.refund then
			assert(not step.effect_id, "A refund cannot also select a mastery effect.")
			result = passives.deallocate(build, step)
			assert(not result.allocated, "PoB did not refund node " .. step.node_id)
		else
			result = step.effect_id and passives.selectMastery(build, step) or passives.allocate(build, step)
			assert(result.allocated, "PoB did not allocate node " .. step.node_id)
		end
		steps[#steps + 1] = result
	end
	setEquipment(build, args.equipment, true)
	recalculate(build)
	return steps
end

function planner.plan(active, args)
	local xml = args.source_xml or (args.base == "current" and assert(active:SaveDB("MCP base build")))
	return isolated(function()
		local build = newDetached(args.name or args.source_name or (xml and active.buildName or "MCP build"), xml or nil)
		local steps = editBuild(build, args)
		return { build = snapshot(build), passive_steps = steps, xml = assert(build:SaveDB("MCP planned build")) }
	end)
end

function planner.compare(active, args)
	assert(metricSet[args.objective], "Unsupported objective. Use a stat key returned by calculate_build.")
	for _, floor in ipairs(args.minimums) do assert(metricSet[floor.stat], "Unsupported threshold stat: " .. floor.stat) end
	local xml = args.source_xml or assert(active:SaveDB("MCP comparison baseline"))
	local baselineName = args.source_name or active.buildName
	return isolated(function()
		local baseline = snapshot(newDetached(baselineName, xml))
		local ranked, rejected, best, bestXml = setmetatable({}, array), setmetatable({}, array)
		local labels = {}
		for index, candidate in ipairs(args.candidates) do
			assert(not labels[candidate.name], "Candidate names must be unique: " .. candidate.name)
			labels[candidate.name] = true
			local ok, result, trialXml = pcall(function()
				if args.max_cost then
					assert(candidate.cost ~= nil, "Cost is required with max_cost.")
					assert(candidate.cost <= args.max_cost, "Exceeds max_cost.")
				end
				local trial = newDetached(baselineName, xml)
				editBuild(trial, candidate)
				local report = snapshot(trial)
				assert(not args.require_usable or report.requirements_met, "Character, gem, equipment or point requirements are not met.")
				local score = report.stats[args.objective]
				assert(score ~= nil, "PoB did not produce a finite value for the objective.")
				for _, floor in ipairs(args.minimums) do
					assert(report.stats[floor.stat] and report.stats[floor.stat] >= floor.value, "Below minimum " .. floor.stat)
				end
				local delta = {}
				for key, value in pairs(report.stats) do
					if baseline.stats[key] and finite(value - baseline.stats[key]) then delta[key] = value - baseline.stats[key] end
				end
				local row = { name = candidate.name, score = score, cost = candidate.cost, build = report, delta = delta, index = index }
				if args.compact then
					row.build = nil
					row.xml = assert(trial:SaveDB("MCP compared build"))
				end
				return row, row.xml or assert(trial:SaveDB("MCP compared build"))
			end)
			if ok then
				ranked[#ranked + 1] = result
				if not best or (args.direction == "min" and result.score < best.score)
					or (args.direction == "max" and result.score > best.score) then
					best, bestXml = result, trialXml
				end
			else
				rejected[#rejected + 1] = { name = candidate.name,
					reason = tostring(result):gsub("^.-%.lua:%d+:%s*", "") }
			end
		end
		table.sort(ranked, function(a, b)
			if a.score == b.score then return a.index < b.index end
			if args.direction == "min" then return a.score < b.score end
			return a.score > b.score
		end)
		for _, row in ipairs(ranked) do row.index = nil end
		return { baseline = baseline, objective = args.objective, direction = args.direction, ranked = ranked,
			rejected = rejected, best_xml = bestXml }
	end)
end

function planner.optimize(active, args)
	local combinations, slots = 1, {}
	for _, pool in ipairs(args.pools) do
		assert(not slots[pool.slot], "Duplicate equipment pool: " .. pool.slot)
		slots[pool.slot] = true
		combinations = combinations * #pool.options
		assert(combinations <= 16, "The candidate pools exceed 16 combinations. Narrow the pools before running an exhaustive comparison.")
	end
	local candidates = {}
	local function expand(index, equipment, names, cost)
		if not args.pools[index] then
			candidates[#candidates + 1] = { name = table.concat(names, " / "), equipment = copyTable(equipment), cost = cost }
			return
		end
		local pool = args.pools[index]
		local labels = {}
		for _, choice in ipairs(pool.options) do
			assert(not labels[choice.name], "Duplicate option name for " .. pool.slot)
			labels[choice.name] = true
			equipment[index] = { slot = pool.slot, unique_id = choice.unique_id, item_text = choice.item_text,
				remove = choice.remove, active = choice.active }
			names[index] = pool.slot .. ": " .. choice.name
			expand(index + 1, equipment, names, cost and choice.cost and cost + choice.cost)
		end
		equipment[index], names[index] = nil, nil
	end
	expand(1, {}, {}, 0)
	args.candidates = candidates
	local result = planner.compare(active, args)
	result.combinations = combinations
	return result
end

return planner
