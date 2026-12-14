-- PoB display fragments that have no equivalent single line in the client.
local lines = {
	["Bleeding inflicted by this Skill deals Damage #% Faster"] = "该技能施加的流血造成伤害的速度加快 {1}%",
	["Damaging Ailments inflicted with Supported Skills deal damage #% Faster"] = "被辅助技能施加的伤害型异常状态造成伤害的速度加快 {1}%",
	["Supported Skills deal #% increased Spell Damage"] = "被辅助技能的法术伤害提高 {1}%",
	["If you've Impaled an Enemy Recently, you and Allies within # metres have # to Armour"] = "若你近期穿刺过敌人，则你和 {1} 米内的友军获得 {2} 护甲",
	["While you have at least # Ghastly Eye Jewels socketed: Unholy Might you grant also causes target's Damage to Penetrate #% Chaos Resistance Unholy Might you grant also applies #% Increased Effect of Withered"] = "插有至少 {1} 个苍白之凝珠宝时，你赋予的不洁之力还会使目标的伤害穿透 {2}% 混沌抗性，并使凋零效果提高 {3}%",
	["While you have at least # Hypnotic Eye Jewels socketed: Arcane Surge also grants #% of Damage taken Recouped as Mana to you Arcane Surge also grants #% increased Mana Cost Efficiency to you"] = "插有至少 {1} 个安睡之凝珠宝时，秘术增强还使你将承受伤害的 {2}% 吸纳为魔力，并使魔力消耗效率提高 {3}%",
	["While you have at least # Murderous Eye Jewels socketed: Intimidate you inflict applies an extra #% increased Attack Damage taken Intimidate you inflict causes targets to deal #% less Damage"] = "插有至少 {1} 个极恶之凝珠宝时，你施加的威吓使目标受到的攻击伤害额外提高 {2}%，且造成的总伤害额外降低 {3}%",
	["While you have at least # Searching Eye Jewels socketed: Targets affected by Maim you inflict cannot deal Critical Strikes Maim you inflict causes Hits against the target to have #% more Critical Strike Chance"] = "插有至少 {1} 个锐利之凝珠宝时，被你瘫痪的目标无法造成暴击，对其击中的总暴击率额外提高 {2}%",
	["#% chance when you pay a Skill's Cost to gain that much Mana"] = "支付技能消耗时有 {1}% 的几率获得等量魔力",
	["#% chance to Maim on Hit"] = "击中时有 {1}% 的几率瘫痪敌人",
	["Gain # Endurance, Frenzy or Power Charges every # seconds"] = "每 {2} 秒获得 {1} 个耐力球、狂怒球或暴击球",
	["Gain # Charges when you are Hit by an Enemy"] = "被敌人击中时获得 {1} 点充能",
	["Inflict Brittle on Enemies when you Block their Damage"] = "格挡敌人的伤害时使其脆弱",
	["Sap Enemies when you Block their Damage"] = "格挡敌人的伤害时使其精疲力尽",
	["Scorch Enemies when you Block their Damage"] = "格挡敌人的伤害时灼烧敌人",
	["Spend Energy Shield before Mana for Costs of Socketed Skills"] = "插槽内技能优先消耗能量护盾，其次消耗魔力",
	["Taunts nearby Enemies on use"] = "使用时嘲讽周围敌人",
	["Trap Skills have #% increased Skill Effect Duration"] = "陷阱技能的技能效果持续时间延长 {1}%",
	["Trigger Level # Flame Dash when you use a Socketed Skill"] = "使用插槽内技能时触发 {1} 级烈焰冲刺",
	["Corrupted"] = "已腐化",
	["This item can be anointed by Cassia"] = "卡西娅可以为此物品涂油",
	["Passives affected are Conquered by the Abyssal"] = "受影响的天赋被深渊征服",
	["With at least # Strength in Radius, Heavy Strike has a"] = "范围内至少有 {1} 点力量时，重击有",
	["#% chance to deal Double Damage"] = "{1}% 的几率造成双倍伤害",
	["Bathed in the blood of # sacrificed in the name of Mazcotl"] = "沐浴在以玛兹考特之名献祭的 {1} 人之血中",
	["#% increased Mine Laying Speed"] = "投掷地雷速度提高 {1}%",
	["#% chance to gain an Frenzy Charge on Kill"] = "击败敌人时有 {1}% 的几率获得狂怒球",
	["#% chance to gain an Power Charge on Kill"] = "击败敌人时有 {1}% 的几率获得暴击球",
	["Socketed Gems have #% reduced Mana Reservation Efficiency"] = "插槽内技能石的魔力保留效能降低 {1}%",
	["Regenerate # Life over # second for each Spell you Cast"] = "每施放一次法术，在 {2} 秒内再生 {1} 点生命",
	["affected by Purity of Elements"] = "受到元素净化影响",
	["Prevent #% of Reflected Elemental Damage you would take while"] = "受到以下效果影响时，阻止原本会受到的 {1}% 反射元素伤害",
	["Attack skills can have # additional Totem Summoned at a time"] = "攻击技能同时可额外召唤 {1} 个图腾",
	["With a Ghastly Eye Jewel Socketed, Minions have #% chance to gain Unholy Might on Hit with Spells"] = "插有苍白之凝珠宝时，召唤生物的法术击中有 {1}% 的几率获得不洁之力",
	["Non-Aura Hexes expire upon reaching #% of base Effect"] = "非光环类魔蛊的效果达到基础效果的 {1}% 时失效",
	["Non-Aura Hexes gain #% increased Effect per second"] = "非光环类魔蛊的效果每秒提高 {1}%",
	["Enemies Killed near corpses affected by your Curses explode, dealing"] = "在受你诅咒影响的灵柩附近被击败的敌人会爆炸，造成",
	["#% of their Life as Physical Damage"] = "相当于其生命值 {1}% 的物理伤害",
	["With at least # Intelligence in Radius, Fireball Projectiles gain Area as they travel farther, up to #% increased Area of Effect"] = "范围内至少有 {1} 点智慧时，火球投射物飞得越远，效果区域就越大，最多扩大 {2}%",
	["With at least # Intelligence in Radius, Projectiles gain radius as they travel farther, up to a maximum of # metres to radius"] = "范围内至少有 {1} 点智慧时，投射物飞得越远，半径就越大，最多增加 {2} 米",
	["Gain Defiance for # seconds on losing Life to an Enemy Hit, no"] = "因敌人击中而失去生命时，获得 {1} 秒蔑视，触发频率限制如下",
	["Every # seconds, gain a Ghost Shroud, up to a maximum of #"] = "每 {1} 秒获得一层鬼影缠身，最多 {2} 层",
	["For each corpse within # metres, you and Allies within # metres Regenerate # Mana"] = "你和 {2} 米内的友军每有一具 {1} 米内的灵柩就再生 {3} 点魔力",
	["Grants Primal Aegis"] = "获得原能护盾",
	["Cannot deal non-Fire Damage"] = "无法造成火焰伤害以外的伤害",
	["Cannot deal non-Lightning Damage"] = "无法造成闪电伤害以外的伤害",
	["Cannot deal non-Cold Damage"] = "无法造成冰霜伤害以外的伤害",
	["Unattached Brands gain #% increased Brand Attachment Range per"] = "未附着的烙印的附着范围扩大 {1}%，按以下时长叠加",
	["# to maximum Energy Shield per # Evasion Rating on Equipped Body Armour"] = "已装备胸甲上的每 {2} 点闪避值使最大能量护盾 {1}",
	["#% increased Maximum total Life Recovery per second from"] = "每秒生命偷取总回复上限提高 {1}%，条件如下",
	["Auras from your Skills grant #% increased Attack and Cast"] = "你的技能光环使攻击速度和施法速度提高 {1}%，作用目标如下",
	["as Extra Fire Damage for # seconds"] = "作为额外火焰伤害，持续 {1} 秒",
	["Projectiles deal #% increased Damage with Hits and Ailments for"] = "投射物的击中和异常状态伤害提高 {1}%，按以下次数叠加",
	["for # second per # Rage lost this way"] = "以此方式每失去 {2} 点怒火就持续 {1} 秒",
	["Speed to you and Allies"] = "对你和友军生效",
	["Leech if you've dealt a Critical Strike recently"] = "若你近期造成过暴击，则影响生命偷取",
	["# seconds is Regenerated as Life per second"] = "过去 {1} 秒的数值每秒以生命再生",
	["Grant bonuses to Non-Channelling Skills you use by consuming # Charges from a Flask of"] = "消耗以下类型药剂的 {1} 次充能，使你使用的非引导技能获得加成",
	["Enemies in your Chilling Areas have Cold Damage taken increased by Chill Effect"] = "你造成的冰缓区域内，敌人受到的冰霜伤害按冰缓效果提高",
	["Lose all Rage on reaching Maximum Rage and gain Wild Savagery"] = "达到怒火上限时失去全部怒火并获得野性凶暴",
	["a Rare or Unique Enemy and you have no Mark"] = "稀有或传奇敌人，且你没有施加印记",
	["each Herald affecting you, up to a maximum of #%"] = "每有一个捷技能影响你就叠加一次，最多 {1}%",
	["Enemies Chilled by your Hits have Cold Damage taken increased by Chill Effect"] = "被你击中而冰缓的敌人受到的冰霜伤害按冰缓效果提高",
	["each Unique item they have equipped"] = "他们每装备一件传奇物品生效一次",
	["#% to Critical Strike Multiplier for each Mine Detonated"] = "每引爆一个地雷，暴击伤害加成 {1}%",
	["each remaining Chain, up to a maximum of #%"] = "每剩余一次连锁就叠加一次，最多 {1}%",
	["and Allies within # metres have # to Armour"] = "而 {1} 米内的友军的护甲 {2}",
	["Auras from your Skills have #% increased Effect on you for"] = "你的技能光环对你的效果提高 {1}%，按以下数量叠加",
	["Enemy with a Melee Weapon, no more than once every second"] = "用近战武器击中敌人时生效，每秒最多一次",
	["Grants # Passive Skill Points"] = "获得 {1} 点天赋点",
	["Grants # Passive Skill Point"] = "获得 {1} 点天赋点",
	["Enemy Monsters within # metres have Fire Resistance against"] = "{1} 米内的敌方怪物，其火焰抗性对以下伤害生效",
	["your Link Skill Buffs on your Mercenary at #% of their value"] = "你施加在佣兵身上的羁绊增益按其数值的 {1}% 生效",
	["Flasks adjacent to active Tinctures gain # charges when you Hit an"] = "满足下列击中条件时，启用中的魔瓶相邻的药剂获得 {1} 次充能",
	["Trigger Level # Assassin's Mark on Attack Critical Strike against"] = "攻击暴击时触发 {1} 级刺客印记，目标须符合以下条件",
	["taken from your Mercenary's Life before you"] = "先从你的佣兵生命中扣除，再由你承受",
	["If you've Impaled an Enemy Recently, you"] = "若你近期穿刺过敌人，则你",
	["each Impale on Enemy"] = "敌人身上的每层穿刺",
	["#% chance to Blind Enemies within # metres when you use an Elemental Skill"] = "使用元素技能时有 {1}% 的几率致盲 {2} 米内的敌人",
	["#% increased Critical Strike Chance for each Mine Detonated"] = "每引爆一个地雷，暴击率提高 {1}%",
	["If your Mercenary's Life is higher than your own, #% of Damage from Hits is"] = "若你的佣兵生命高于你，其先承担你受到的击中伤害的 {1}%",
	["Recently, up to #%"] = "近期累计，上限 {1}%",
	["#% of Physical Damage prevented from Hits in the past"] = "过去一段时间内防止的击中物理伤害的 {1}%",
	["each of the following types, if possible:"] = "尽可能从以下每种类型中消耗：",
	["#% of Damage taken Recouped as Life, Mana and Energy Shield"] = "受到的伤害有 {1}% 补偿为生命、魔力和能量护盾",
	["Grants maximum Energy Shield equal to #% of your Reserved Mana to"] = "获得等同于你已保留魔力 {1}% 的最大能量护盾，作用目标如下",
	["Base Ignite Duration is # second"] = "基础点燃持续时间为 {1} 秒",
	["more than once every # seconds"] = "每 {1} 秒最多触发一次",
	["Your Mercenary and their Minions deal #% more Damage for"] = "你的佣兵及其召唤生物总伤害额外提高 {1}%，持续条件如下",
	["#% less Minimum Lightning Damage"] = "最小闪电伤害总降 {1}%",
	["Non-Damaging Elemental Ailments you inflict spread to nearby enemies within # metres"] = "你施加的非伤害型元素异常状态扩散到附近 {1} 米内的敌人",
	["per second, up to # per second"] = "每秒计算，最多每秒 {1}",
	["you and Allies within # metres"] = "你和 {1} 米内的友军",
	["# Mana spent Recently, up to #%"] = "近期每消耗 {1} 点魔力时生效一次，最多 {2}%",
	["You and nearby Allies deal # to # added Physical Damage for"] = "你和附近友军附加 {1} 至 {2} 点物理伤害，按以下数量叠加",
	["Every # seconds, gain #% of Physical Damage"] = "每 {1} 秒获得等同于物理伤害 {2}% 的伤害",
	["Increases and Reductions to Light Radius also apply to Effect of"] = "照亮范围的提高和降低也作用于以下效果",
	["second, up to a maximum of #%"] = "每过一秒叠加一次，最多 {1}%",
}

-- Name fallbacks for legacy skills absent from the installed client tables.
local skills = {
	["Aspect of the Spider"] = "蛛之势", ["Aspect of the Cat"] = "猫之势",
	["Aspect of the Avian"] = "鸟之势", ["Aspect of the Crab"] = "蟹之势", Envy = "嫉妒",
	Taxation = "征税", Encumbrance = "负重", Penance = "忏悔", Destitution = "穷困",
	Lethargy = "迟滞", Mediocrity = "平庸", Poverty = "贫穷", Impotence = "无力",
	Nullification = "无效化", Disempower = "削弱", Diminishment = "衰减", Constriction = "束缚",
}

local function gemName(gem, name)
	local translated = gem(name)
	return translated ~= name and translated or skills[name]
end

local function supportName(gem, name)
	local label = gemName(gem, name) or gemName(gem, name .. " Support")
	return label and label:gsub("（辅）$", "")
end

local slots = { Helmet = "头盔", Gloves = "手套", Boots = "鞋子" }

local function template(key, gem, passive)
	local support = key:match("^Socketed Gems are Supported by Level # (.+)$")
	if support then
		local translated = supportName(gem, support)
		if translated then return "此物品上的技能石受到 {1} 级" .. translated .. "辅助" end
	end

	local slot, support = key:match("^Skills Socketed in your (%a+) are Supported by level # (.+)$")
	if slot and slots[slot] then
		local translated = supportName(gem, support)
		if translated then return slots[slot] .. "插槽内的技能受到 {1} 级" .. translated .. "辅助" end
	end

	local fromTree = key:match("^Skills granted by your Passive Tree are Supported by level # (.+)$")
	if fromTree then
		local translated = supportName(gem, fromTree)
		if translated then return "天赋树提供的技能受到 {1} 级" .. translated .. "辅助" end
	end

	local skill = key:match("^Grants Level # (.+)$")
	if skill then
		local translated = gemName(gem, skill)
		if translated then return "获得 {1} 级" .. translated end
	end

	local leveled = key:match("^# to Level of all (.+) Gems$")
	if leveled then
		local translated = gemName(gem, leveled)
		if translated then return "所有" .. translated .. "技能石的等级 {1}" end
	end

	local radius = key:match("^Passive Skills in radius of (.+) can be allocated without being connected to your tree$")
	if radius then
		local translated = passive(radius)
		if translated ~= radius then return "无需连接到天赋树，即可配置「" .. translated .. "」范围内的天赋" end
	end

	local node, jewel = key:match("^Allocates (.+) if you have the matching modifier on (Forbidden %a+)$")
	if node and (jewel == "Forbidden Flesh" or jewel == "Forbidden Flame") then
		local label = passive(node)
		if label ~= node then
			return "若“" .. (jewel == "Forbidden Flesh" and "禁断之肉" or "禁断之火") .. "”上有匹配的词缀，则配置「" .. label .. "」"
		end
	end
end

return {
	lines = lines,
	template = template,
	clusterSmallPassive = { en = "Added Small Passive Skills grant: ", zh = "增加的小天赋获得：" },
}
