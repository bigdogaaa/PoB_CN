local phrases = {
	["No longer obtainable"] = "现已无法获得",
	["Steal from a Curio Display during a Grand Heist"] = "从夺宝奇兵蓝图的奇珍陈列柜中夺取",
	["Vendor Recipe"] = "商店配方",
	["Vaal Aspect Combination"] = "组合瓦尔之相",
	["Fishing"] = "钓鱼",
	["Labyrinth"] = "帝王迷宫",
	["The Eternal Labyrinth"] = "终极帝王迷宫",
	["The Lord's Labyrinth"] = "帝王迷宫",
	["Created from Primordial Fragments obtained from Uber bosses"] = "使用终极首领掉落的原初碎片合成",
	["Created from item parts obtained from Boss in The Beachhead"] = "用滩头首领掉落的装备部件合成",
	["Created from 4 different Grattus family corpses in the Necropolis"] = "在墓地使用四具不同的格拉图斯家族尸体制作",
	["Double Corrupting Sacrificial Garb"] = "对祭礼束衣进行双重腐化",
	["Kingsmarch Shipping to Ngakanu or Te Onui"] = "从君锋镇发船至纳卡努或特奥努伊",
	["Obtained from Shipping in Kingsmarch"] = "通过君锋镇航运获得",
	["Obtained from divination card Cursed Words"] = "通过命运卡「诅咒之语」获得",
	["Purchase from Ritual Reward"] = "从祭坛奖励中购买",
	["Reward from Mercenary duel"] = "佣兵决斗奖励",
	["Reward from Nameless Ritual, and rarely a regular Ritual"] = "无名祭坛奖励，普通祭坛也有小概率出现",
	["Reward from Ultimatum encounters"] = "致命贪婪遭遇奖励",
	["The King in the Mists in the Crux of Nothingness"] = "虚无枢纽中的迷雾之王",
	["King of The Mists"] = "迷雾之王",
	["Opening Experimental Chest in Hybridisation Chamber"] = "开启杂交密室中的实验宝箱",
	["Opening Fireproof Chest in Crucible of Flame"] = "开启烈焰熔炉中的防火宝箱",
	["Opening Fortified Casket in Defense Research Lab"] = "开启防御研究室中的强化宝箱",
	["Opening Grove Vessel in Toxic Grove"] = "开启剧毒林地中的林地容器",
	["Opening Pools Coffer in Sanctum of Immortality"] = "开启不朽圣所中的水池宝箱",
	["Opening Thunder Coffer in Conduit of Lightning"] = "开启闪电导管中的雷霆宝箱",
}
local subjects = {
	["Abyssal Liches in Abyssal Depths"] = "深渊地底的深渊巫妖",
	["Abyssal Liches"] = "深渊巫妖", ["Abyssal Depths"] = "深渊地底",
	["Altered/Augmented/Rewritten/Twisted Synthete"] = "改造、增幅、重写或扭曲的合成体",
	["Amanamu, Liege of the Lightless"] = "无光之主阿姆纳姆",
	["Ulaman, Sovereign of the Well"] = "深井之主乌拉曼",
	["Atziri, Queen of the Vaal"] = "瓦尔女王阿兹里",
	["The Apex of Sacrifice"] = "献祭之巅", ["The Alluring Abyss"] = "诱惑深渊",
	["Aul, the Crystal King"] = "水晶之王奥尔", ["The Vinktar Square"] = "维克塔广场",
	["Avatar of Thunder"] = "雷霆化身", ["Breachlord"] = "裂隙领主", ["a Flawless Breachstone"] = "无瑕裂隙石",
	["Ahuatotli, the Blind"] = "盲眼阿胡托特里",
	["Admiral Valerius"] = "瓦莱里乌斯上将", ["Shipping encounters"] = "航运遭遇",
	["Admiral Darnaw"] = "达尔纳上将", ["Contract: Death to Darnaw"] = "契约「达尔纳之死」",
	["Brinerot Warband monsters"] = "布琳洛特战团怪物",
	["Mutewind Mercenary monsters"] = "寂风佣兵怪物",
	["Redblade Mercenary monsters"] = "红刃佣兵怪物",
	["Renegade Warband monsters"] = "叛军战团怪物",
	["Captainsbane"] = "船长克星", ["The Fathomless Depths"] = "无底深渊",
	["Catarina"] = "卡塔莉娜", ["Mastermind's Lair"] = "密教首领巢穴",
	["Catarina, Master of Undeath"] = "不死之主卡塔莉娜",
	["Craiceann, First of the Deep"] = "深海初子克林斯昂",
	["Farrul, First of the Plains"] = "平原初子费尔罗",
	["Fenumus, First of the Night"] = "黑夜初子菲努姆丝",
	["Saqawal, First of the Sky"] = "苍空初子萨奇沃",
	["Crucible monsters"] = "熔炉怪物", ["Expedition monsters"] = "先祖秘藏怪物",
	["Eternal Legion"] = "永恒军团", ["Karui Legion"] = "卡鲁军团",
	["Maraketh Legion"] = "马拉克斯军团", ["Templar Legion"] = "圣堂军团", ["Vaal Legion"] = "瓦尔军团",
	["The Sacred Grove"] = "神圣树林", ["Oshabi, Avatar of the Grove"] = "树林化身奥莎比",
	["Ersi, Mother of Thorns"] = "荆棘之母厄茜", ["Janaar, the Omen"] = "预兆贾纳尔", ["Namharim, Born of Night"] = "夜生者纳姆哈里姆",
	["Effulgent Blightworm"] = "辉光菌潮蠕虫", ["a Mycotic Blight encounter"] = "菌化菌潮遭遇",
	["Elreon, Light's Judge"] = "光明裁决者艾尔雷恩", ["Betrayal encounters"] = "背叛遭遇",
	["Filthscrabble"] = "污泥爬行者", ["Fortification Leaders"] = "防御部门首领", ["Safehouses"] = "安全屋",
	["Intervention Leaders"] = "干预部门首领", ["Research Leaders"] = "研究部门首领", ["Transportation Leaders"] = "运输部门首领",
	["Friedrich Tarollo, Slave Merchant"] = "奴隶商人弗里德里希·塔罗洛", ["Contract: The Slaver King"] = "契约「奴隶之王」",
	["Helial, the Day Unending"] = "永昼赫利亚尔", Hillock = "希拉克",
	["Incarnation of Dread"] = "畏惧化身", ["Incarnation of Fear"] = "恐惧化身", ["Incarnation of Neglect"] = "忽视化身",
	["Moment of Reverence"] = "敬畏时刻", ["Moment of Trauma"] = "创伤时刻", ["Moment of Loneliness"] = "孤独时刻",
	["It That Was Esh"] = "昔日之艾许", ["It That Was Tul"] = "昔日之托沃", ["Hive Colony"] = "蜂巢聚落",
	["K'Tash, the Hate Shepherd"] = "仇恨牧者卡塔什", ["Lycia, Herald of the Scourge"] = "灾魇先驱莉西亚",
	["The Beyond"] = "超越领域", ["The Original Scripture"] = "原初经文", ["Relic Altar"] = "遗物祭坛",
	["Kurgal, the Blackblooded"] = "黑血者库尔加",
	["Legion in Mirage"] = "幻景中的军团", ["Expedition Logbook"] = "先祖秘藏日志",
	["Medved, Feller of Heroes"] = "英雄杀手梅德韦德", ["Olroth, Origin of the Fall"] = "陨落之源奥尔罗斯",
	["Uhtred, Covetous Traitor"] = "贪婪叛徒乌特雷德", ["Vorana, Last to Fall"] = "最后陨落者沃拉娜",
	["Nashta, The Usurper"] = "篡位者纳什塔", ["Contract: Heart of Glory"] = "契约「荣耀之心」",
	["Nightmare of Catarina"] = "卡塔莉娜的梦魇", ["Nightmare of Uhtred"] = "乌特雷德的梦魇",
	["Nightmare of the Depraved Trinity"] = "堕落三相的梦魇",
	["Ziggurat Map"] = "阶梯神庙地图", ["Citadel Map"] = "要塞地图", ["Abomination Map"] = "憎恶地图",
	["Rigwald, The Wolven King"] = "狼王瑞佛", ["Rigwald, the Wolven King"] = "狼王瑞佛",
	["Saresh, of the Weeping Black"] = "黑泣者萨雷什", ["Sasan, the Bandit Lord"] = "强盗之王萨桑",
	["Selenia, the Endless Night"] = "永夜塞莱尼娅", ["The Twilight Temple"] = "暮光圣殿",
	["Sirus, Awakener of Worlds"] = "觉醒者赛勒斯", ["Synthete Nightmare"] = "合成体梦魇", ["The Cortex"] = "畸变亡域",
	["Talin, Faithbreaker"] = "破誓者塔林", ["Pillars of Arun"] = "阿伦之柱",
	["The Apex Assembly"] = "顶点构装体", ["Doryani's Machinarium"] = "多里亚尼的机械迷城",
	["The Black Knight"] = "黑骑士", ["a Starfall Crater"] = "陨星坑",
	["The Black Star"] = "黑星", ["The Infinite Hunger"] = "无尽饥饿", ["The Coven Queen"] = "女巫集会女王",
	["The Eater of Worlds"] = "吞噬天地", ["The Elder"] = "裂界者", ["The Shaper"] = "塑界者", ["The Maven"] = "贤主",
	["The Searing Exarch"] = "焚界者", ["The Trialmaster"] = "试炼大师",
	["The Unbreakable"] = "坚不可摧者", ["Contract: Breaking the Unbreakable"] = "契约「打破坚不可摧」",
	["The Vaal Omnitect"] = "瓦尔全知者", ["Treasure Clam chests"] = "宝藏贝壳箱",
	["Velka, the Tide Witch"] = "潮汐女巫维尔卡", ["Vic Vox and Vinny Vox"] = "维克与维尼·沃克斯",
	["Contract: The Twins"] = "契约「双子」", ["Viridian Wildwood and Ritual monsters"] = "翠绿荒林和祭坛怪物",
	Zorath = "佐拉斯", ["Zorath, Vile Assembled"] = "邪秽聚合体佐拉斯",
	["a boss empowered by a Fate that rewards this item"] = "受对应命运强化的首领",
	["the Simulacrum Encounter"] = "惊悸迷雾遭遇", ["unique Delirium bosses in maps"] = "地图内的惊悸迷雾传奇首领",
	["Blight-ravaged Maps"] = "荒芜菌潮地图", ["Blighted Maps"] = "菌潮地图",
	["Unrelenting Domain of Timeless Conflict"] = "无情的永恒斗争之域",
	["Chayula Breach"] = "夏乌拉裂隙", ["Chayula, Who Dreamt"] = "梦境之主夏乌拉",
	["Esh Breach"] = "艾许裂隙", ["Esh, Forked Thought"] = "分裂思维艾许",
	["Tul Breach"] = "托沃裂隙", ["Tul, Creeping Avalanche"] = "蔓延雪崩托沃",
	["Uul-Netol Breach"] = "乌尔尼多裂隙", ["Uul-Netol, Unburdened Flesh"] = "无拘血肉乌尔尼多",
	["Xoph Breach"] = "索伏裂隙", ["Xoph, Dark Embers"] = "黑暗余烬索伏",
	["Mercenary after winning a duel"] = "决斗中战胜的佣兵",
	["Vic Vox"] = "维克·沃克斯", ["Vinny Vox"] = "维尼·沃克斯",
}

return function(text)
	local function name(value)
		value = value:match("^%a+{([^}]+)}$") or value
		return subjects[value] or phrases[value] or text.itemSourceTerm(value)
	end
	local function subject(value)
		if subjects[value] then return subjects[value] end
		local left, right = value:match("^(.-) or from (.+)$")
		if left then return subject(left) .. "，或由" .. subject(right) end
		left, right = value:match("^(.-) or (.+)$")
		if left then return subject(left) .. "或" .. subject(right) end
		left, right = value:match("^(.-) in (.+)$")
		if left then return subject(right) .. "中的" .. subject(left) end
		left, right = value:match("^(.-) during (.+)$")
		if left then return subject(right) .. "中的" .. subject(left) end
		left, right = value:match("^(.-) and (.+)$")
		if left then return subject(left) .. "和" .. subject(right) end
		local boss = value:match("^Uber (.+)$") or value:match("^(.-) %(Uber%)$")
		if boss then return "终极" .. subject(boss) end
		boss = value:match("^(.-) %(Uber Uber%)$")
		if boss then return "终极巅峰" .. subject(boss) end
		local encounter, level = value:match("^(.-) %(Level (%d+)%+%)$")
		if encounter then return subject(encounter) .. "（" .. level .. " 级及以上）" end
		return name(value)
	end
	return function(line)
		line = line:gsub("%a+{([^}]+)}", "%1")
		if phrases[line] then return phrases[line] end
		if line == "Drops from Atziri, Queen of the Vaal in The Apex of Sacrifice (3 stats) or in The Alluring Abyss (4 stats)" then
			return "由献祭之巅的瓦尔女王阿兹里掉落（3 条属性），或由诱惑深渊的瓦尔女王阿兹里掉落（4 条属性）"
		end
		if line == "Drops from Lycia, Herald of the Scourge in The Beyond while The Original Scripture is active in the Relic Altar" then
			return "在遗物祭坛启用原初经文时，由超越领域的灾魇先驱莉西亚掉落"
		end
		local origin = line:match("^Drops? from (.+)$")
		if origin then return "由" .. subject(origin) .. "掉落" end
		origin = line:match("^Drops in (.+)$")
		if origin then return "在" .. subject(origin) .. "掉落" end
		local item, material = line:match("^Upgraded from (.-) using (.+)$")
		if not item then item, material = line:match("^Upgraded from (.-) via (.+)$") end
		if item then return "用" .. name(material) .. "升级" .. name(item) .. "获得" end
		material, item = line:match("^Use (.-) on (.+)$")
		if material then return "对" .. name(item) .. "使用" .. name(material) end
		return subjects[line]
	end
end
