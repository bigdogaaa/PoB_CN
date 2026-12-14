-- Reading sizes and measured truncation for the Chinese UI.
local style = {}

style.readingSize = function(size) return size + 4 end

style.buttonSize = function(size, label, width)
	if type(label) == "string" and label:find("[\228-\233][\128-\191][\128-\191]") and not label:find("\n", 1, true)
		and DrawStringWidth(size + 2, "VAR", label) <= width then return size + 2 end
	return size
end

style.fitLabel = function(label, size, width)
	if not label or DrawStringWidth(size, "VAR", label) <= width then return label end
	local dots = "..."
	local available = width - DrawStringWidth(size, "VAR", dots)
	if available < 0 then return "" end
	local cut = DrawStringCursorIndex(size, "VAR", label, available, 0)
	local prefix = label:sub(1, math.max(cut - 1, 0))
	-- The cursor rounds to the nearest edge. Remove the final whole
	-- character if that edge is beyond the space reserved for the dots.
	while #prefix > 0 and DrawStringWidth(size, "VAR", prefix) > available do
		local last = prefix:match("()[%z\1-\127\194-\244][\128-\191]*$") or #prefix
		prefix = prefix:sub(1, last - 1)
	end
	return prefix .. dots
end

return style
