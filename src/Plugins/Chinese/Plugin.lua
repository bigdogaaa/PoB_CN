return function(settings)
	local text = require("Plugins.Chinese.ChineseGameText")()
	local labels = require("Plugins.Chinese.Interface")
	local details = require("Plugins.Chinese.DetailLabels")
	local term = require("Plugins.Chinese.ChineseTerms")
	text.ui = function(label)
		local translated = labels[label] or details[label] or term(label)
		if translated ~= label or type(label) ~= "string" then return translated end
		local start = 1
		while label:byte(start) == 94 do
			local code = label:match("^%^x%x%x%x%x%x%x", start) or label:match("^%^%d", start)
			if not code then break end
			start = start + #code
		end
		if start == 1 and label:sub(-1) ~= ":" then return label end
		local name, colon = label:sub(start):match("^(.-)(:?)$")
		local localized = labels[name .. colon] or labels[name] or details[name] or term(name)
		if localized == name then return label end
		return label:sub(1, start - 1) .. localized .. (colon == ":" and not labels[name .. colon] and "：" or "")
	end
	text.term = text.ui
	text.calcValue = function(value)
		local low, high = value:match("^([%d,.+%-]+) to ([%d,.+%-]+)$")
		return low and (low .. " 至 " .. high) or text.gem(value)
	end
	text.treeVersion = function(label)
		local version, mode = label:match("^(.-) %(([^()]+)%)$")
		return version and (version .. "（" .. text.ui(mode) .. "）") or label
	end
	text.calcDetail = require("Plugins.Chinese.CalcDetails")(text)
	text.timelessStat = require("Plugins.Chinese.TimelessLabels")(text)
	local gemTags = require("Plugins.Chinese.GemTags")
	text.gemTags = function(tags)
		return (tags:gsub("[^,]+", function(tag)
			tag = tag:match("^%s*(.-)%s*$")
			return gemTags[tag] or text.ui(tag)
		end):gsub(",", "、"))
	end
	text.helpFile = "Plugins/Chinese/Help.txt"
	local help = require("Plugins.Chinese.ConfigHelp")
	text.configHelp = function(id, original) return help[id] or text.ui(original) end
	text.configChoice = function(label) return text.ui(label:match("^(.-)  +") or label) end
	if settings.chineseSearch ~= false then
		text.search = require("Plugins.Chinese.Search")
	end
	local style = require("Plugins.Chinese.Typography")
	text.readingSize, text.buttonSize, text.fitLabel = style.readingSize, style.buttonSize, style.fitLabel
	text.startRendering = function() return require("Plugins.Chinese.CjkText") end
	text.windowsInput = require("Plugins.Chinese.WindowsInput")
	text.pasteText = function()
		return (text.windowsInput.paste and text.windowsInput.paste()) or Paste()
	end
	local provider = require("Plugins.Chinese.TranslationProvider")
	provider.install(text, settings.translationFallbacks)
	require("Plugins.Chinese.ItemLabels")(text)
	text.itemSource = require("Plugins.Chinese.ItemSources")(text)
	return text
end
