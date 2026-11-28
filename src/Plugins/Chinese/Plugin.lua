return function(settings)
	local text = require("Plugins.Chinese.ChineseGameText")()
	local labels = require("Plugins.Chinese.Interface")
	local term = require("Plugins.Chinese.ChineseTerms")
	text.ui = function(label) return labels[label] or term(label) end
	text.term = text.ui
	if settings.chineseSearch ~= false then
		text.search = require("Plugins.Chinese.Search")
	end
	local style = require("Plugins.Chinese.Typography")
	text.readingSize, text.buttonSize, text.fitLabel = style.readingSize, style.buttonSize, style.fitLabel
	text.startRendering = function() return require("Plugins.Chinese.CjkText") end
	local provider = require("Plugins.Chinese.PriceTracker")
	provider.install(text, settings.priceTracker)
	return text
end
