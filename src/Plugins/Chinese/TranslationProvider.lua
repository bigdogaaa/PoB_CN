-- Loads the shipped translation data at runtime.
local M = {}

function M.install(text, useAuxiliary)
	local file, openError = io.open("Plugins/Chinese/Data/translations-runtime.json", "rb")
	if not file and not useAuxiliary then return end
	assert(file, openError)
	local json = file:read("*a")
	file:close()
	local data, _, err = require("dkjson").decode(json)
	assert(data, err)
	if not useAuxiliary then
		data.conditional, data.trade, data.reference, data.referenceGuarded = {}, {}, {}, {}
		data.item, data.gem, data.affix, data.ui = {}, {}, {}, {}
	end
	local client = data.clientTerms or {}
	local previousGem = text.gem
	text.gem = function(name)
		local direct = client.gem and client.gem[name]
		if direct then return direct end
		local result = previousGem(name)
		if result ~= name then return result end
		return data.gem[name] or data.gem[(name:gsub(" Support$", ""))] or name
	end
	local previousPassive = text.passive
	text.passive = function(name) return client.passive and client.passive[name] or previousPassive(name) end
	text.setModifierProvider(data)
	local previousBase = text.base
	text.base = function(name)
		local base = client.base and client.base[name]
		if base then return base end
		local localized = previousBase(name)
		return localized ~= name and localized or data.item[name] or name
	end
	local previousAffix = text.affix
	text.affix = function(name, id)
		local result = previousAffix(name, id)
		return result ~= name and result or data.affix[name] or name
	end

	local previousUI = text.ui
	text.ui = function(label)
		local own = previousUI(label)
		if own ~= label or type(label) ~= "string" then return own end
		local plain = label:gsub("%^x%x%x%x%x%x%x", ""):gsub("%^%d", "")
		local before, key, after = plain:match("^(%s*)(.-)(%s*)$")
		local translated = data.ui[key] or data.ui[key .. ":"]
		if not translated then return label end
		local prefix = label:match("^(%^x%x%x%x%x%x%x)") or label:match("^(%^%d)") or ""
		if not key:match(":$") then translated = translated:gsub(":$", ""):gsub("：$", "") end
		return prefix .. before .. translated .. after
	end
	text.term = text.ui
end

return M
