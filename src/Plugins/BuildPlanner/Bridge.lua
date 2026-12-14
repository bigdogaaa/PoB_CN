-- Private request transport, independent of the planner actions.
local json = require("dkjson")
local nativePreview = require("Plugins.BuildPlanner.NativePreview")
local ABI = 1

local function publishResponse(bridge)
	local staged = bridge.folder .. "/response.tmp"
	if not bridge.responseWritten then
		local file = io.open(staged, "wb")
		if not file then return end
		local written = file:write(bridge.response)
		local closed = file:close()
		if not written or not closed then return end
		bridge.responseWritten = true
	end
	if os.rename(staged, bridge.folder .. "/response.json") then
		bridge.response, bridge.responseWritten = nil, nil
	end
end

local function poll(bridge, main)
	if main.uniqueDB.loading then return end
	local now = GetTime()
	if bridge.nextPoll and now < bridge.nextPoll then return end
	bridge.nextPoll = now + 30
	if bridge.response then
		publishResponse(bridge)
		return
	end
	local path = bridge.folder .. "/request.json"
	local file = io.open(path, "rb")
	if not file then return end
	local raw = file:read(4 * 1024 * 1024)
	file:close()
	if not os.remove(path) then return end
	local request = json.decode(raw or "")
	if type(request) ~= "table" or request.token ~= bridge.token then return end
	local ok, result
	if request.abi ~= ABI then
		result = "Incompatible process bridge version."
	elseif request.tool == "_ready" then
		ok, result = true, { abi = ABI }
	else
		ok, result = pcall(function()
			local action = assert(require("Plugins.BuildPlanner.Actions")[request.tool], "Unknown tool.")
			return action(main, request.arguments or {})
		end)
	end
	local reply = { id = request.id, abi = ABI, result = ok and result or nil, error = not ok and tostring(result) or nil }
	local encoded, output = pcall(json.encode, reply)
	if not encoded then output = json.encode({ id = request.id, abi = ABI, error = "Could not encode the PoB result." }) end
	bridge.response = output
	publishResponse(bridge)
end

return function(folder, token)
	local bridge = { folder = folder, token = token }
	return function(main)
		poll(bridge, main)
		nativePreview.draw(main)
	end
end
