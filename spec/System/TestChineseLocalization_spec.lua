describe("Chinese localization plugin", function()
	local install = require("Plugins.Chinese.Plugin")
	local text = install({ priceTracker = true })

	it("preserves rolls, signs and colours in item tooltips", function()
		assert.are.equal("^7+(8-12) 力量", text.stat("^7+(8-12) to Strength"))
		local line = text.stat("Adds (3-5) to (8-12) Fire Damage to Attacks")
		assert.is_truthy(line:find("%(3%-5%).-%(8%-12%)"))
		assert.is_truthy(line:find("火焰伤害", 1, true))
		assert.are.equal("野蛮之", text.affix("of the Brute", "Strength1"))
		assert.are.equal("Unknown modifier +3", text.stat("Unknown modifier +3"))
	end)

	it("prefers equipment wording when the same client stat has a skill-panel description", function()
		local localized, source = text.resolveStat("Adds 1 to (4-5) Lightning Damage to Spells", "SpellAddedLightningDamage1")
		assert.are.equal("client-id", source)
		assert.are.equal("法术附加 1 - (4-5) 基础闪电伤害", localized)
	end)

	it("keeps the sign of client action-speed modifiers across language display markers", function()
		assert.are.equal("行动速度加快 4%", text.stat("4% increased Action Speed", "ActionSpeedImplicitEldritchImplicit1"))
		assert.are.equal("行动速度减慢 4%", text.stat("4% reduced Action Speed"))
	end)

	it("uses the client condition and action speed for the exact Eldritch modifier ID", function()
		local zh, source = text.resolveStat("While a Pinnacle Atlas Boss is in your Presence, 6% increased Action Speed",
			"ActionSpeedImplicitEldritchImplicitPinnaclePresence1")
		assert.are.equal("有一个异界图鉴最终首领出现在你面前：行动速度加快 6%", zh)
		assert.are.equal("client-id", source)
		local _, uniqueSource = text.resolveStat("While a Unique Enemy is in your Presence, 6% increased Action Speed",
			"ActionSpeedImplicitEldritchImplicitPinnaclePresence1")
		assert.is_true(uniqueSource ~= "client-id")
	end)

	it("matches one official description across the line break that PoB joins", function()
		local line = "Strength's Damage Bonus instead grants 3% increased Melee"
		local continuation = "Physical Damage per 10 Strength"
		local rows = text.modEntries({ line, continuation }, "StrengthDamageBonus3Per10Unique__1")
		assert.are.equal(1, #rows)
		assert.are.equal(2, rows[1].last)
		assert.are.equal("不再通过力量获得伤害加成，每 10 点力量会使\n近战物理伤害提高 3%", rows[1].text)
		local merged, source = text.resolveStat(line .. " " .. continuation)
		assert.are.equal(rows[1].text, merged)
		assert.are.equal("client-joined", source)
		local independent = text.modEntries({ "+10 to Strength", "+10 to Dexterity" })
		assert.are.equal(2, #independent)
		newBuild()
		local mastery = build.spec.tree.masteryEffects[31564]
		local localized = text.treeEntries(mastery.sd, mastery.mods)
		assert.are.equal(1, #localized)
		assert.are.equal("若你的主手武器有红色与绿色插槽，则护甲与闪避值提高 30%", localized[1].text)
		assert.is_truthy(mastery.mods[1].extra)
	end)

	it("uses ID-backed wording for passive nodes and unique modifier rolls", function()
		assert.are.equal("护甲提高 8%", text.identityStat("passive", 15543, "8% increased Armour", "8% increased Armour"))
		assert.are.equal(nil, text.identityStat("passive", -1, "8% increased Armour", "8% increased Armour"))
		assert.are.equal("致盲效果提高 40%", text.identityStat("mastery", 43524, "40% increased Blind Effect", "40% increased Blind Effect"))
		assert.are.equal("^7敌人的晕眩时间延长 25%", text.identityStat(
			"unique", "Bear's Girdle", "(20-30)% increased Stun Duration on Enemies", "^725% increased Stun Duration on Enemies"))
	end)

	it("distinguishes weapon-local damage and preserves the source of reviewed item wording", function()
		local damage, source = text.identityStat("unique", "Arborix",
			"Adds (60-70) to (180-210) Physical Damage", "Adds 65 to 195 Physical Damage")
		assert.are.equal("该装备附加 65 - 195 基础物理伤害", damage)
		assert.are.equal("client-identity", source)
		local pierce = "Socketed Gems are Supported by Level 15 Pierce Support"
		assert.are.equal("此物品上的技能石受到 15 级的 穿透 辅助",
			text.identityStat("unique", "Lioneye's Vision", pierce, pierce))
		local duration, durationSource = text.identityStat("unique", "Bottled Faith",
			"(15-30)% reduced Duration", "22% reduced Duration")
		assert.are.equal("生效时间缩短 22%", duration)
		assert.are.equal("client-identity", durationSource)
		local evasion, evasionSource = text.identityStat("unique", "Foxshade",
			"+150 to Evasion Rating while on Full Life", "+150 to Evasion Rating while on Full Life")
		assert.are.equal("满血时闪避值提高 +150", evasion)
		assert.are.equal("tracker-reviewed", evasionSource)
	end)

	it("reads grants from node IDs and preserves the separate mine mastery trigger", function()
		newBuild()
		local tree = build.spec.tree
		local passive = tree.nodes[16287]
		local rows = text.treeEntries(passive.stats, passive.mods, nil, nil, "passive", 16287)
		assert.are.equal("赋予 20 级 召唤食骨者", rows[1].text)
		assert.are.equal("client-grant", rows[1].source)
		local points = "Grants 2 Passive Skill Points"
		assert.are.equal("赋予 2 天赋点数", text.identityStat("passive", 24755, points, points))
		assert.is_nil(text.identityStat("passive", -1, points, points))
		local mastery = tree.masteryEffects[21313]
		rows = text.treeEntries(mastery.sd, mastery.mods, nil, nil, "mastery", 21313)
		assert.are.equal("赋予 1 级 引爆地雷", rows[1].text)
		assert.are.equal("client-composed", rows[1].source)
		assert.are.equal("当你移动时触发引爆地雷", rows[2].text)
	end)

	it("uses the client support gem name with PoB's selected roll", function()
		local label, source = text.identityStat("unique", "Forbidden Shako",
			"Socketed Gems are Supported by Level (25-35) Barrage Support",
			"Socketed Gems are Supported by Level 31 Barrage Support")
		assert.are.equal("镶嵌的宝石被 31 级 弹幕（辅） 辅助", label)
		assert.are.equal("client-composed", source)
	end)

	it("draws the client's complete two-line description for the selected unique variant", function()
		local active = require("Modules.Localization")
		if active.ui("Create") == "Create" then return end
		newBuild()
		local item = new("Item"):Item(main.uniqueDB.list["The Untouched Soul, Gold Amulet"].raw)
		for variant, value in ipairs({ 18, 12 }) do
			item.variant = variant
			local tooltip = new("Tooltip"):Tooltip()
			build.itemsTab:AddItemTooltip(tooltip, item, nil, true)
			local lines = {}
			for _, row in ipairs(tooltip.lines) do
				if row.text then lines[#lines + 1] = row.text end
			end
			local displayed = table.concat(lines, "\n")
			assert.is_truthy(displayed:find("空的白色插槽", 1, true))
			assert.is_truthy(displayed:find("玩家所有元素抗性 +" .. value .. "%", 1, true))
			assert.is_nil(displayed:find("on any Equipped Item", 1, true))
		end
	end)

	it("preserves the list of effects in a seven-line item tooltip", function()
		local active = require("Modules.Localization")
		if active.ui("Create") == "Create" then return end
		newBuild()
		local item = main.uniqueDB.list["Bound Fate, Cloth Belt"]
		local tooltip = new("Tooltip"):Tooltip()
		build.itemsTab:AddItemTooltip(tooltip, item, nil, true)
		local lines = {}
		for _, row in ipairs(tooltip.lines) do
			if row.text then lines[#lines + 1] = row.text end
		end
		local displayed = table.concat(lines, "\n")
		assert.is_truthy(displayed:find("每隔 5 秒，获得以下效果之一，持续 5 秒", 1, true))
		assert.is_truthy(displayed:find("对你的击中伤害特别幸运", 1, true))
		assert.is_nil(displayed:find("Damage of Hits against you is Lucky", 1, true))
	end)

	it("uses the enum value of each Shaper Memory variant in its tooltip", function()
		local active = require("Modules.Localization")
		if active.ui("Create") == "Create" then return end
		newBuild()
		local item = new("Item"):Item(main.uniqueDB.list["Legacy of the Rose, Judgement Staff"].raw)
		for variant, skill in ipairs({ "绝望", "怒火", "毁灭" }) do
			item.variant = variant
			local tooltip = new("Tooltip"):Tooltip()
			build.itemsTab:AddItemTooltip(tooltip, item, nil, true)
			local found
			for _, row in ipairs(tooltip.lines) do
				if row.text and row.text:find("塑界者的" .. skill .. "，由塑界者的记忆使用", 1, true) then
					found = true
				end
			end
			assert.is_true(found)
		end
	end)

	it("resolves the current item modifier tables without leaking numeric placeholders", function()
		local files = {
			"Explicit", "Corrupted", "Delve", "Eldritch", "Flask", "Foulborn", "Graft",
			"ItemExclusive", "Jewel", "JewelAbyss", "JewelCharm", "JewelCluster", "Master",
			"Mercenary", "Necropolis", "Scourge", "Synthesis", "Tincture", "Veiled",
		}
		for _, file in ipairs(files) do
			for id, affix in pairs(dofile("Data/Mod" .. file .. ".lua")) do
				if file == "Explicit" and affix.affix and affix.affix ~= "" then
					assert.is_truthy(text.affix(affix.affix, id):find("[\128-\255]"), id)
				end
				for _, line in ipairs(affix) do
					local localized = text.stat(line)
					assert.is_truthy(localized:find("[\128-\255]"), line)
					assert.is_nil(localized:match("{%d+}"), line)
					assert.is_nil(localized:match("%+%+"), line)
				end
			end
		end
	end)

	it("keeps crafting and the config mod browser on canonical values", function()
		local active = require("Modules.Localization")
		local localised = active.ui("Create") ~= "Create"
		newBuild()
		build.itemsTab:CraftItem()
		local craft = main.popups[1].controls
		assert.are.equal(active.ui("Create"), craft.save.label)
		craft.save.onClick()
		local item = build.itemsTab.displayItem
		local prefix = build.itemsTab.controls.displayItemAffix1
		prefix:SetSel(2)
		local id = item.prefixes[1].modId
		assert.is_true(id ~= "None")
		local copy = new("Item"):Item(item:BuildRaw())
		assert.are.equal(id, copy.prefixes[1].modId)

		local block = { text = "" }
		require("Modules.ConfigModBrowser").OpenAddModPopup(build.configTab, block)
		local controls = main.popups[1].controls
		controls.search:SetText(localised and "最大生命" or "maximum Life", true)
		local row = controls.listControl.list[1]
		assert.is_true(controls.save.enabled())
		assert.are.equal(active.stat(row.text), row.displayText)
		controls.save.onClick()
		assert.are.equal(row.text, block.text)
	end)

	it("accepts Chinese modifier names and pastes Chinese into crafting search", function()
		newBuild()
		local active = require("Modules.Localization")
		if not active.search then return end
		assert.is_true(active.search.matches("＋35％ 火焰抗性", "+35% 火焰抗性"))
		assert.is_false(active.search.matches("最大生命", "生命回复"))
		build.itemsTab:CraftItem()
		main.popups[1].controls.save.onClick()
		local drop = build.itemsTab.controls.displayItemAffix1
		drop.dropped = true
		local paste, keyDown = Paste, IsKeyDown
		Paste = function() return "法术　伤害" end
		IsKeyDown = function(key) return key == "CTRL" end
		local ok, err = pcall(function() drop:OnKeyDown("v") end)
		Paste, IsKeyDown = paste, keyDown
		assert.is_true(ok, err)
		assert.is_true(drop:GetMatchCount() > 0)
	end)

	it("keeps larger Chinese labels and wrapped item modifiers inside their bounds", function()
		newBuild()
		local active = require("Modules.Localization")
		if not active.fitLabel then return end
		local size = active.readingSize(16)
		local mod = { line = "附加闪电伤害，获得额外的最大生命与能量护盾" }
		local clipped = active.fitLabel(mod.line, size, 96)
		assert.is_true(clipped:sub(-3) == "...")
		assert.is_true(DrawStringWidth(size, "VAR", clipped) <= 96)

		local tooltip = new("Tooltip"):Tooltip()
		tooltip.maxWidth = 112
		tooltip:AddLine(size, mod.line, "VAR", mod)
		assert.is_true(#tooltip.lines > 1)
		assert.are.equal(#tooltip.lines * (size + 2), tooltip.blocks[1].height)
		for _, row in ipairs(tooltip.lines) do
			assert.are.equal(mod, row.modLine)
			assert.is_true(DrawStringWidth(size, row.font, row.text) <= 100)
		end

		local wrapped = false
		for _, control in pairs(build.configTab.varControls) do
			if control.labelFontSize then
				local label = control:GetProperty("label")
				assert.is_true(DrawStringWidth(control.labelFontSize, "VAR", label) <= 224)
				local _, breaks = label:gsub("\n", "")
				assert.are.equal((breaks + 1) * control.labelFontSize, control.labelHeight)
				wrapped = wrapped or breaks > 0
			end
		end
		assert.is_true(wrapped)
	end)

	it("can load the base plugin without the tracker provider", function()
		local base = install({ priceTracker = false })
		assert.are.equal("力量", base.term("Strength"))
		assert.are.equal("火球", base.gem("Fireball"))
		assert.are.equal(text.affix("of the Brute", "Strength1"), base.affix("of the Brute", "Strength1"))
	end)
end)
