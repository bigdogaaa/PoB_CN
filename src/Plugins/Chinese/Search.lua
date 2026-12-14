-- Literal Chinese search, with imported English identities left on the original controls.
local function normalize(value)
	return StripEscapes(value):lower():gsub("　", ""):gsub("%s+", "")
		:gsub("％", "%%"):gsub("＋", "+"):gsub("－", "-"):gsub("：", ":")
end

local search = {}

function search.isChinese(input)
	return input:find("[\228-\233][\128-\191][\128-\191]") ~= nil
end

function search.matches(input, label)
	if not label or not search.isChinese(input) then return false end
	for piece in input:gsub("　", " "):gmatch("%S+") do
		if not normalize(label):find(normalize(piece), 1, true) then return false end
	end
	return true
end

return search
