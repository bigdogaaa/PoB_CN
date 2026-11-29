-- Optional plug-in entry points. A normal PoB can run with only the host present.
local host = {}

function host.optional(module)
	local file = io.open(module:gsub("%.", "/") .. ".lua", "rb")
	if not file then return end
	file:close()
	return require(module)
end

host.settings = host.optional("Plugins.Installed") or {}

local runtime, resolved
function host.runtime()
	if not resolved then
		resolved = true
		local requested = os.getenv("POB_PLUGIN_RUNTIME")
		local installed = host.settings.runtime
		assert(not requested or requested == installed, "The requested runtime plug-in is disabled or missing.")
		if installed then
			local install = host.optional("Plugins." .. installed .. ".Plugin")
			if install then runtime = install(host.settings) end
		end
		assert(not requested or runtime, "The requested runtime plug-in could not be initialized.")
	end
	return runtime
end

return host
