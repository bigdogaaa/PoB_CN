local damageTypes = { Physical = "物理", Fire = "火焰", Cold = "冰霜", Lightning = "闪电", Chaos = "混沌" }
local weapons = { Axe = "斧", Bow = "弓", Claw = "爪", Dagger = "匕首", ["Mace or Sceptre"] = "锤或权杖", Staff = "长杖", Sword = "剑", Wand = "法杖" }
local spellConditions = { ["Dual Wielding"] = "双持", ["holding a Shield"] = "持盾", ["wielding a Two Handed Weapon"] = "持双手武器" }
local damageTargets = { Attacks = "攻击", Spells = "法术" }
local range = "([%d().%-]+) to ([%d().%-]+)"

return function(text)
	return function(label)
		local translated = text.stat(label)
		if translated ~= label then return (translated:gsub("该装备的", "")) end
		local low, high, damage, weapon = label:match("^" .. range .. " Added (%a+) Damage with (.+) Attacks$")
		if damageTypes[damage] and weapons[weapon] then
			return ("使用%s攻击时附加 %s 至 %s 点%s伤害"):format(weapons[weapon], low, high, damageTypes[damage])
		end
		local condition
		low, high, damage, condition = label:match("^" .. range .. " Added Spell (%a+) Damage while (.+)$")
		if damageTypes[damage] and spellConditions[condition] then
			return ("%s时，法术附加 %s 至 %s 点%s伤害"):format(spellConditions[condition], low, high, damageTypes[damage])
		end
		local target
		low, high, damage, target = label:match("^Adds " .. range .. " (%a+) Damage to (%a+)$")
		if damageTypes[damage] and damageTargets[target] then
			return ("%s附加 %s 至 %s 点%s伤害"):format(damageTargets[target], low, high, damageTypes[damage])
		end
		low, high, damage = label:match("^Minions deal " .. range .. " additional (%a+) Damage$")
		if damageTypes[damage] then
			return ("召唤生物附加 %s 至 %s 点%s伤害"):format(low, high, damageTypes[damage])
		end
		local body, note = label:match("^(.-) (（.-）)$")
		if body then
			local localized = text.ui(body)
			if localized ~= body then return localized .. " " .. note end
		end
		local name = body or label
		return text.ui(text.passive(name)) .. (note and (" " .. note) or "")
	end
end
