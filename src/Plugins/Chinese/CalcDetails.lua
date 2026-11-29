local terms = require("Plugins.Chinese.CalcDetailTerms")
local byFirstWord = {}
for source, target in pairs(terms) do
	local first = source:match("^%a+")
	local entries = byFirstWord[first] or {}
	entries[#entries + 1] = { source = source, target = target }
	byFirstWord[first] = entries
end
for _, entries in pairs(byFirstWord) do
	table.sort(entries, function(a, b) return #a.source > #b.source end)
end

return function(text)
	return function(line)
		if type(line) ~= "string" then return line end
		local whole = text.ui(line)
		if whole ~= line then return whole end
		local plain = StripEscapes(line)
		local color = line:match("^%^x%x%x%x%x%x%x") or line:match("^%^%d") or ""
		local base = text.base(plain)
		if base ~= plain then return color .. base end
		local gem, levelQuality = plain:match("^(.-)( %d+/%d+)$")
		if gem and text.gem(gem) ~= gem then
			return color .. text.gem(gem) .. levelQuality
		end
		line = line:gsub("over (%d+) seconds", "持续 %1 秒")
		local lower = line:lower():gsub("%^x%x%x%x%x%x%x", "        "):gsub("%^%d", "  ")
		local out, cursor = {}, 1
		while cursor <= #line do
			local first, last = lower:find("%a+", cursor)
			if not first then
				out[#out + 1] = line:sub(cursor)
				break
			end
			out[#out + 1] = line:sub(cursor, first - 1)
			local translated
			for _, entry in ipairs(byFirstWord[lower:sub(first, last)] or {}) do
				local ending = first + #entry.source - 1
				if lower:sub(first, ending) == entry.source and not lower:sub(ending + 1, ending + 1):match("%a") then
					last, translated = ending, entry.target
					break
				end
			end
			out[#out + 1] = translated or line:sub(first, last)
			cursor = last + 1
		end
		return table.concat(out)
	end
end
