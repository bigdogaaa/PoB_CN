local metricNames = {
	["Attack/Cast Speed"] = "攻击／施法速度", ["Bleed Chance"] = "流血几率",
	["Eff. Maximum Hit Taken"] = "最大可承受击中伤害", ["Energy Shield leech"] = "能量护盾偷取",
	["Energy Shield regen"] = "能量护盾再生", ["Freeze Chance"] = "冰冻几率",
	["Ignite Chance"] = "点燃几率", ["Impale + Hit DPS"] = "穿刺与击中 DPS",
	["Life leech"] = "生命偷取", ["Life regen"] = "生命再生", ["Light Radius"] = "照亮范围",
	["Mana leech"] = "魔力偷取", ["Mana regen"] = "魔力再生", ["Move speed"] = "移动速度",
	["Melee avoid chance"] = "近战伤害避免几率", ["Projectile avoid chance"] = "投射物伤害避免几率",
	["Recoverable ES"] = "可回复能量护盾", ["Shock Chance"] = "感电几率",
	["Spell avoid chance"] = "法术伤害避免几率", ["Total Attributes"] = "总属性",
	["Taken Chaos dmg"] = "承受的混沌伤害", ["Taken Cold dmg"] = "承受的冰霜伤害",
	["Taken Fire dmg"] = "承受的火焰伤害", ["Taken Lightning dmg"] = "承受的闪电伤害",
	["Taken Phys dmg"] = "承受的物理伤害",
}
local categories = {
	["Physical & Chaos Damage"] = "物理与混沌伤害", ["Life & Mana"] = "生命与魔力",
	Defense = "防御", Elemental = "元素", Critical = "暴击", Caster = "施法",
	Talisman = "魔符", Blightcore = "菌核", Rune = "符文", Thrusting = "细剑",
	Hybrid = "复合", Utility = "功能", Abyss = "深渊", Timeless = "永恒",
	Cluster = "星团", Warstaff = "战杖", ["Rune Dagger"] = "符文匕首",
	Attack = "攻击", Speed = "速度", Attribute = "属性",
}
local abbreviated = require("Plugins.Chinese.ItemVariantTerms")
local leagues = {
	Abyss = "深渊", Affliction = "苦痛异界", Allflame = "万焰", Ambush = "伏击", Anarchy = "混乱", Ancestor = "先祖试炼",
	Bestiary = "猎魔", Betrayal = "反叛", Beyond = "超越", Blight = "菌潮", Bloodlines = "血族", Breach = "裂隙",
	Covens = "女巫集会", Crucible = "熔炉", Delirium = "惊悸迷雾", Delve = "掘狱", Domination = "支配",
	Expedition = "先祖秘藏", Harbinger = "神谕", Harvest = "庄园", Heist = "夺宝奇兵", Incursion = "穿越",
	Invasion = "入侵", Kalandra = "卡兰德之湖", Legion = "军团", ["Mercenaries of Trarthus"] = "特拉瑟斯的佣兵",
	Mirage = "幻景", Necropolis = "墓地", Nemesis = "复仇", Onslaught = "猛攻", Perandus = "普兰德斯",
	["Race Events"] = "竞速活动", Rampage = "暴走", Ritual = "祭坛", Sanctum = "禁忌圣域",
	Sentinel = "哨兵", Settlers = "卡尔葛拓荒者", ["Settlers of Kalguur"] = "卡尔葛拓荒者",
	Synthesis = "忆境", Talisman = "魔符", ["Talisman Hardcore"] = "魔符专家模式", ["Talisman Standard"] = "魔符标准模式",
	Tempest = "风暴", Torment = "折磨", Ultimatum = "致命贪婪", Warbands = "战团",
}
local variantParts = {
	["+2 AoE Gems + inc AoE"] = "范围技能石等级 +2、范围效果提高",
	["+2 Gems"] = "技能石等级 +2",
	["+2 Melee Gems + Strike Range"] = "近战技能石等级 +2、打击距离",
	["+2 Proj Gems + Pierce"] = "投射物技能石等级 +2、穿透",
	["+1 Projectile"] = "额外 1 个投射物", ["+1 Poison"] = "额外 1 层中毒",
	["QoL Test Variant"] = "便利性测试变体", Everything = "全部效果",
	["Cold and Lightning taken as Fire"] = "承受的冰霜和闪电伤害转为火焰",
	["Dexterity and Quality"] = "敏捷与品质", ["Strength and Quality"] = "力量与品质", ["Intelligence and Quality"] = "智慧与品质",
	Acceleration = "加速", Brutal = "残暴", Diamond = "钻石", Echoing = "回响", Gloom = "幽暗",
	["Greater Freezing"] = "高阶冰冻", ["Greater Shocking"] = "高阶感电", ["Greater Skeletal"] = "高阶骸骨",
	["Holy Armaments"] = "圣洁武装", Impenetrable = "坚不可摧", Massive = "巨型", Replenishing = "补给", Resonating = "共鸣",
	["Ignite Freeze Shock"] = "点燃、冰冻和感电", ["Ignite Leech"] = "点燃偷取",
	["Ignite Spread"] = "点燃扩散", ["Ignited enemies have Malediction"] = "被点燃的敌人受到咒虐",
	["Less souls"] = "灵魂消耗总量降低",
	["Minion Attack Speed affects you"] = "召唤生物攻击速度也影响你",
	["Minion Cast Speed affects you"] = "召唤生物施法速度也影响你",
	["Minion Damage affects you"] = "召唤生物伤害也影响你",
	["Sentinels of Absolution"] = "赦罪哨兵", ["Sentinels of Dominance"] = "霸气哨兵", ["Sentinels of Purity"] = "纯净哨兵",
	Rhoa = "恐喙鸟", Snake = "蛇", Ursa = "巨熊",
	["Take no Crit Damage if Recharge"] = "充能时不承受暴击伤害",
	["Unaffected by Freeze"] = "不受冰冻影响", ["Immune to Curses"] = "免疫诅咒",
	["Unaffected by Bleeding"] = "不受流血影响", ["Unaffected by Ignite"] = "不受点燃影响", ["Unaffected by Shock"] = "不受感电影响",
	["Immune to Exposure"] = "免疫曝露", ["Immune to Reflected Damage"] = "免疫反射伤害",
	["Mana Added As ES"] = "获得等同于魔力的额外能量护盾", ["ES Recovery Rate"] = "能量护盾回复率",
	["Mana Recovery Rate"] = "魔力回复率", ["Red. Mana Cost"] = "魔力消耗降低",
	["Damage Over Time Mult"] = "持续伤害加成", ["Life And ES Recovery Rate"] = "生命和能量护盾回复率",
	["Inc Crit Strike Mult"] = "暴击伤害加成提高", ["Critical Strike Multiplier"] = "暴击伤害加成",
	["Take Phys As Cold"] = "承受的物理伤害转为冰霜伤害", ["Take Phys As Ice"] = "承受的物理伤害转为冰霜伤害",
	["Take Phys As Fire"] = "承受的物理伤害转为火焰伤害", ["Take Phys As Lightning"] = "承受的物理伤害转为闪电伤害",
	["Damage Life Leech"] = "伤害转化为生命偷取", ["Flat Life Regen"] = "固定生命再生",
	["Life Recovery Rate"] = "生命回复率", Onslaught = "猛攻",
	["Coursing Current"] = "奔雷疾走",
	["High Level"] = "高等级", ["Low Level"] = "低等级", Current = "当前版本",
	Legacy = "旧版", Default = "默认", Uber = "终极", ["Uber Uber"] = "终极巅峰",
	["Weapon Swap"] = "备用武器组", ["No Enemy Pen"] = "无敌方抗性穿透",
	["Phys Damage Add As Cold"] = "获得等同于物理伤害的额外冰霜伤害",
	["Life + Mana Regen"] = "生命与魔力再生", ["Aura Effect"] = "光环效果",
	["Maximum Spell Block Chance"] = "法术格挡率上限", ["Faster Start Of Recharge"] = "更快开始充能",
	["Intimidate On Hit"] = "击中时威吓", ["Lucky Damage"] = "伤害幸运",
	["Lightning Damage Mana Leech"] = "闪电伤害偷取魔力",
	["Fire and Cold Damage"] = "火焰与冰霜伤害", Penetration = "抗性穿透",
	["Movement Speed"] = "移动速度", ["Add Lightning Damage"] = "附加闪电伤害",
	Endurance = "耐力球", Frenzy = "狂怒球", Power = "暴击球",
	["Endurance Charge"] = "耐力球", ["Frenzy Charge"] = "狂怒球", ["Power Charge"] = "暴击球",
	["Passive Tree"] = "天赋树", Maven = "贤主",
}
local templateTerms = {
	["+3 Bow"] = "技能石等级 +3 弓",
	["1H Axe"] = "单手斧", ["1H Mace"] = "单手锤", ["1H Sword"] = "单手剑",
	["2H Axe"] = "双手斧", ["2H Mace"] = "双手锤", ["2H Sword"] = "双手剑",
	Chest = "胸甲", Helm = "头盔", Minion = "召唤生物", Spell = "法术", Quiver = "箭袋",
	["Additional Curse Hunter Chest"] = "额外诅咒·狩猎者胸甲",
	["Shaper Gain On Block Shield"] = "格挡时回复·塑界者盾牌",
	["Synthesised Charge Ring"] = "能量球·忆境戒指",
	["Synthesised Curse Ring"] = "诅咒·忆境戒指",
	["Vagan Dagger"] = "瓦甘匕首", ["Chaos Resistance Ring"] = "混沌抗性戒指",
}

return function(text)
	function text.itemLeague(label)
		return (label:gsub("[^,]+", function(part)
			part = part:match("^%s*(.-)%s*$")
			return leagues[part] or text.ui(part)
		end):gsub(",", "、"))
	end
	local function term(label)
		for _, lookup in ipairs({ text.ui, text.passive, text.gem, text.base, text.clientItemLabel, text.stat }) do
			local localized = lookup(label)
			if localized ~= label then return localized end
		end
		return label
	end
	local function category(label)
		return categories[label] or term(label)
	end
	function text.itemMetric(label)
		local minion = label:match("^Minion (.+)$")
		if minion then return "召唤生物" .. text.itemMetric(minion) end
		return metricNames[label] or text.ui(label)
	end
	function text.itemCategory(label)
		local left, right = label:match("^(.+): (.+)$")
		if left then
			right = right:gsub("[^/]+", category):gsub("/", "／")
			return text.slot(left) .. " · " .. right
		end
		local localized = category(label)
		return localized ~= label and localized or text.slot(label)
	end
	function text.itemTitle(item)
		local title = item.title
		if title == "New Item" then return text.ui(title) end
		if not (item.rarity == "RARE" and main and main.rareDB and main.rareDB.list[item.name] == item) then
			return title
		end
		if templateTerms[title] then return templateTerms[title] end
		local first, tail = title:match("^(.-) ([12]H .+)$")
		if not first then first, tail = title:match("^(.*) (%S+)$") end
		if not first then return templateTerms[title] or text.slot(title) end
		local plus, count, effect = first:match("^(%+)(%d*)%s*(.*)$")
		if plus then first = effect end
		local prefix = first:gsub("[^/]+", function(part) return templateTerms[part] or category(part) end):gsub("/", "／")
		if plus and count ~= "" then prefix = prefix .. " +" .. count end
		if plus and count == "" then prefix = "附加" .. prefix end
		return prefix .. (templateTerms[tail] or text.slot(tail))
	end
	function text.itemCatalyst(label)
		local name, tag = label:match("^(.-) %((.-)%)$")
		if not name then return text.ui(label) end
		return text.base(name .. " Catalyst") .. "（" .. category(tag) .. "）"
	end
	local function variant(label)
		local known = variantParts[label] or abbreviated[label] or metricNames[label] or text.ui(label)
		if known ~= label then return known end
		local class, node = label:match("^%(([^()]+)%) (.+)$")
		if class then return "（" .. term(class) .. "）" .. variant(node) end
		local version = label:match("^Pre[ .](%d[%d.]+)$")
		if version then return version .. " 之前" end
		local left, right = label:match("^(.-) / (.+)$")
		if left then return variant(left) .. "／" .. variant(right) end
		left, right = label:match("^(.-): (.+)$")
		if left then return variant(left) .. "：" .. variant(right) end
		left, right = label:match("^(.-) %- (.+)$")
		if left then return variant(left) .. " · " .. variant(right) end
		left, right = label:match("^(.-) %(([^()]+)%)$")
		if left then return variant(left) .. "（" .. variant(right) .. "）" end
		left, right = label:match("^(.-) (Aura Effect)$")
		if left then return variant(left) .. variant(right) end
		left, right = label:match("^(.-) (Pre %d[%d.]+)$")
		if left then return variant(left) .. "（" .. variant(right) .. "）" end
		left, right = label:match("^(Pre %d[%d.]+) (.+)$")
		if left then return variant(right) .. "（" .. variant(left) .. "）" end
		left = label:match("^(.-) Current$")
		if left then return variant(left) .. "（当前版本）" end
		left, right = label:match("^(.-) %+ (.+)$")
		if left then return variant(left) .. "＋" .. variant(right) end
		left, right = label:match("^([^/]+)/(.+)$")
		if left then return variant(left) .. "／" .. variant(right) end
		left, right = label:match("^([A-Za-z]+) (%d+)$")
		if left and term(left) ~= left then return term(left) .. " " .. right end
		local count = label:match("^Adds (%d+) Small Passive Skills?$")
		if count then return "添加 " .. count .. " 个小天赋" end
		return term(label)
	end
	text.itemVariant = function(label) return label and variant(label) end
end
