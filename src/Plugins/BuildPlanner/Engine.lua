-- Host adapter. Detached builds use upstream loaders and isolated caches.
local adapter = {}

function adapter.isolated(fn)
	local previous = GlobalCache.cachedData
	GlobalCache.cachedData = { MAIN = {}, CALCS = {}, CALCULATOR = {} }
	local ok, result = pcall(fn)
	GlobalCache.cachedData = previous
	if not ok then error(result, 0) end
	return result
end

function adapter.newDetached(name, xml)
	local build = LoadModule("Modules/Build")
	build.detached = true
	build:Init(false, name, xml, true)
	assert(build.calcsTab and build.calcsTab.mainEnv, "Could not initialize a detached PoB build.")
	build.characterLevelAutoMode = false
	return build
end

function adapter.recalculate(build)
	build.configTab:BuildModList()
	build.skillsTab:UpdateSocketGroups()
	wipeGlobalCache()
	build.calcsTab:BuildOutput()
end

function adapter.withSnapshot(build, args, action)
	if not args.source_xml then return action(build, args) end
	return adapter.isolated(function()
		return action(adapter.newDetached(args.source_name or "MCP snapshot", args.source_xml), args)
	end)
end

return adapter
