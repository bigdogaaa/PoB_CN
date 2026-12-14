-- The stock SimpleGraphic fonts only contain ASCII. Draw CJK glyphs from a
-- paged atlas, keeping native font metrics for the surrounding Latin text.
local nativeDraw, nativeWidth, nativeCursor = DrawString, DrawStringWidth, DrawStringCursorIndex
local pages = {}
local function glyphIndex(a, b, c)
	local cp = (a - 224) * 4096 + (b - 128) * 64 + c - 128
	if cp >= 0x4E00 and cp <= 0x9FFF then return cp - 0x4E00 end
	if cp >= 0x3000 and cp <= 0x303F then return 0x5200 + cp - 0x3000 end
	if cp >= 0xFF01 and cp <= 0xFF60 then return 0x5240 + cp - 0xFF01 end
	if cp >= 0x2010 and cp <= 0x203F then return 0x52A0 + cp - 0x2010 end
end

local function needsAtlas(text)
	return type(text) == "string" and text:find("[\226-\239][\128-\191][\128-\191]")
end

-- Emit native runs, individual atlas glyphs, and SimpleGraphic colour escapes.
local function runs(line)
	local start = 1
	return function()
		if start > #line then return end
		local i = start
		while i <= #line do
			local a, b, c = line:byte(i, i + 2)
			local index, colour
			if a >= 226 and a <= 239 and c and b >= 128 and b < 192 and c >= 128 and c < 192 then
				index = glyphIndex(a, b, c)
			elseif a == 94 then
				colour = line:match("^%^%d", i) or line:match("^%^x%x%x%x%x%x%x", i)
			end
			if index or colour then
				if i > start then break end
				start = i + (colour and #colour or 3)
				return i, nil, index, colour
			end
			i = i + 1
		end
		local pos = start
		start = i
		return pos, line:sub(pos, i - 1)
	end
end

local function lineWidth(height, font, line)
	local width = 0
	for _, str, index in runs(line) do
		width = width + (index and height or str and nativeWidth(height, font, str) or 0)
	end
	return width
end

function DrawStringWidth(height, font, text)
	if not needsAtlas(text) then return nativeWidth(height, font, text) end
	local width = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		width = math.max(width, lineWidth(height, font, line))
	end
	return width
end

local function drawGlyph(index, x, y, height)
	local page = math.floor(index / 1024)
	if not pages[page] then
		local image = NewImageHandle()
		image:Load("Plugins/Chinese/Fonts/glyphs-" .. page .. ".png", "CLAMP")
		pages[page] = image
	end
	local u = index % 32 / 32
	local v = math.floor(index % 1024 / 32) / 32
	DrawImage(pages[page], x, y, height, height, u, v, u + 1/32, v + 1/32)
end

function DrawString(left, top, align, height, font, text)
	if not needsAtlas(text) then return nativeDraw(left, top, align, height, font, text) end
	local r, g, b, a = GetDrawColor()
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local x = left
		if align and align ~= "LEFT" then
			local width = lineWidth(height, font, line)
			if align == "CENTER_X" then x = left - width / 2
			elseif align == "RIGHT_X" then x = left - width
			elseif align == "CENTER" then x = left + (GetVirtualScreenSize() - width) / 2
			elseif align == "RIGHT" then x = GetVirtualScreenSize() - left - width end
			x = math.floor(x)
		end
		for _, str, index, colour in runs(line) do
			if index then
				drawGlyph(index, x, top, height)
				x = x + height
			elseif colour then
				SetDrawColor(colour)
			else
				nativeDraw(x, top, "LEFT", height, font, str)
				x = x + nativeWidth(height, font, str)
			end
		end
		top = top + height
	end
	SetDrawColor(r, g, b, a)
end

-- EditControl uses one-based UTF-8 byte positions for carets and selections.
function DrawStringCursorIndex(height, font, text, cursorX, cursorY)
	if not needsAtlas(text) then return nativeCursor(height, font, text, cursorX, cursorY) end
	local offset = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		if cursorY <= height or offset + #line == #text then
			for pos, str, index in runs(line) do
				if index then
					if cursorX <= height / 2 then return offset + pos end
					cursorX = cursorX - height
				elseif str then
					local width = nativeWidth(height, font, str)
					if cursorX <= width then
						return offset + pos - 1 + nativeCursor(height, font, str, cursorX, 0)
					end
					cursorX = cursorX - width
				end
			end
			return offset + #line + 1
		end
		offset = offset + #line + 1
		cursorY = cursorY - height
	end
	return #text + 1
end

-- Chinese sentences can wrap between glyphs without an intervening space.
-- Keep Latin words together and carry an inline colour across a line break.
local closing = { ["，"] = true, ["。"] = true, ["："] = true, ["、"] = true,
	["！"] = true, ["？"] = true, ["；"] = true, ["）"] = true, ["」"] = true,
	["】"] = true, ["》"] = true, ["”"] = true, ["’"] = true }
return function(text, height, width, lines)
	if not needsAtlas(text) then return false end
	local current, used, colour = "", 0, ""
	local function append(token, advance, following)
		local reserve = math.min(following or 0, math.max(0, width - advance))
		if used > 0 and used + advance + reserve > width then
			lines[#lines + 1] = current
			current, used = colour, 0
		end
		current, used = current .. token, used + advance
	end
	for pos, str, index, escape in runs(text) do
		if escape then
			colour = escape
			current = current .. colour
		elseif index then
			local following = 0
			for nextPos = pos + 3, #text, 3 do
				if not closing[text:sub(nextPos, nextPos + 2)] then break end
				following = following + height
			end
			append(text:sub(pos, pos + 2), height, following)
		else
			for token in str:gmatch("%s*%S+%s*") do
				local advance = nativeWidth(height, "VAR", token)
				if advance <= width then
					append(token, advance)
				else
					-- A single unbroken identifier may itself exceed a narrow tooltip.
					for char in token:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
						append(char, nativeWidth(height, "VAR", char))
					end
				end
			end
			if str:match("^%s+$") then append(str, nativeWidth(height, "VAR", str)) end
		end
	end
	lines[#lines + 1] = current
	return true
end
