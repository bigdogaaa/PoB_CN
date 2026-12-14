-- The live PassiveSpec owns graph traversal, dependencies, and node identities.
local locale = require("Modules.Localization")
local passives = {}
local array = { __jsontype = "array" }

local function getNode(spec, id)
	return assert(spec.nodes[id], "Unknown node ID in the active tree. Use search_passives.")
end

local function points(spec)
	local passive, ascendancy, secondary, sockets = spec:CountAllocNodes()
	return { passive = passive, ascendancy = ascendancy - secondary, secondary_ascendancy = secondary, jewel_sockets = sockets }
end

function passives.inspect(build, args)
	local spec = build.spec
	local node = getNode(spec, args.node_id)
	local neighbors, path, refund, effects = setmetatable({}, array), setmetatable({}, array),
		setmetatable({}, array), setmetatable({}, array)
	for _, neighbor in ipairs(node.linked) do neighbors[#neighbors + 1] = neighbor.id end
	table.sort(neighbors)
	if not node.alloc and node.path then
		if #node.intuitiveLeapLikesAffecting > 0 then
			path[1] = node.id
		else
			-- PassiveSpec stores paths target-first. Return purchase order.
			for i = #node.path, 1, -1 do
				if not node.path[i].alloc then path[#path + 1] = node.path[i].id end
			end
		end
	elseif node.alloc then
		for _, dependent in ipairs(node.depends) do
			if dependent.alloc then refund[#refund + 1] = dependent.id end
		end
		table.sort(refund)
	end
	for _, option in ipairs(node.masteryEffects or {}) do
		local effect = spec.tree.masteryEffects[option.effect]
		if effect then
			local owner = isValueInTable(spec.masterySelections, effect.id)
			local stats = setmetatable({}, array)
			for _, row in ipairs(locale.treeEntries(effect.sd, effect.mods, nil, nil, "mastery", effect.id)) do
				stats[#stats + 1] = row.text
			end
			effects[#effects + 1] = { id = effect.id, stats = stats, available = not owner or owner == node.id,
				selected_at_node_id = owner or nil }
		end
	end
	return { node_id = node.id, name = locale.passive(node.dn), type = node.type, allocated = node.alloc == true,
		reachable = node.alloc == true or node.path ~= nil, neighbor_ids = neighbors, allocation_path = path,
		refund_nodes = refund, mastery_effects = effects, selected_effect_id = spec.masterySelections[node.id],
		points = points(spec) }
end

local function change(build, id, apply)
	local spec = build.spec
	local node = getNode(spec, id)
	assert(node.type ~= "ClassStart" and node.type ~= "AscendClassStart",
		"Class and ascendancy starting nodes cannot be edited by these tools.")
	local before, previousPoints = {}, points(spec)
	for allocatedId in pairs(spec.allocNodes) do before[allocatedId] = true end
	local previousEffect = spec.masterySelections[id]
	apply(node, spec)
	local added, removed = setmetatable({}, array), setmetatable({}, array)
	for allocatedId in pairs(spec.allocNodes) do
		if not before[allocatedId] then added[#added + 1] = allocatedId end
	end
	for allocatedId in pairs(before) do
		if not spec.allocNodes[allocatedId] then removed[#removed + 1] = allocatedId end
	end
	table.sort(added)
	table.sort(removed)
	local effect = spec.masterySelections[id]
	return { node_id = id, allocated = spec.allocNodes[id] ~= nil, selected_effect_id = effect,
		changed = #added > 0 or #removed > 0 or previousEffect ~= effect, allocated_nodes = added,
		deallocated_nodes = removed, points_before = previousPoints, points_after = points(spec) }
end

function passives.allocate(build, args)
	return change(build, args.node_id, function(node, spec)
		if node.alloc then return end
		assert(node.type ~= "Mastery", "Use inspect_passive and select_mastery to allocate a mastery.")
		assert(node.path, "This node has no valid path from the current tree. Use inspect_passive.")
		spec:AllocNode(node)
		spec:AddUndoState()
		build.buildFlag = true
	end)
end

function passives.deallocate(build, args)
	return change(build, args.node_id, function(node, spec)
		if not node.alloc then return end
		spec:DeallocNode(node)
		spec:AddUndoState()
		build.buildFlag = true
	end)
end

function passives.selectMastery(build, args)
	return change(build, args.node_id, function(node, spec)
		if node.alloc and spec.masterySelections[node.id] == args.effect_id then return end
		assert(build.treeTab:SelectMasteryEffect(node, args.effect_id))
	end)
end

return passives
