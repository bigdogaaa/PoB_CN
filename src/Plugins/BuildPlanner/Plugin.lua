-- Loads only for a process started by the desktop MCP runtime.
return function()
	local folder = os.getenv("POB_MCP_DIR")
	local token = os.getenv("POB_MCP_TOKEN")
	if not folder or not token then return end
	assert(folder ~= "" and token:match("^%x+$") and #token == 64, "Invalid build planner session.")
	if os.getenv("POB_PLANNER_SCREENSHOTS") == "1" then
		-- The preview process must not pick up hover state from the desktop cursor.
		GetCursorPos = function() return -10000, -10000 end
	end
	return {
		userPath = folder .. "/",
		skipUpdates = true,
		onFrame = require("Plugins.BuildPlanner.Bridge")(folder, token),
	}
end
