class_name ShopPage extends PanelPage

const VaultPanel := preload("res://ui/panels/vault_panel.gd")
const GeneratorRow := preload("res://ui/panels/generator_row.gd")
var area := "production"
var availability: Label
var upgrade_index := 0
var shelf := ""
var vault: VaultPanel
var expanded := ""
var versions := 0
var upgrade_tab: Button
var flush_shortcut: Button
var auto_button: Button
var stock: Array[Dictionary] = []
var groups: Dictionary[String, Button] = {}
var summaries: Dictionary[String, Label] = {}
var choices_by_group: Dictionary[String, Array] = {}
var full_shop: Button
var counts: Dictionary[String, int] = {}
var tab_buttons: Array[Button] = []
var badge_map: Dictionary = {}
var auto_id: String
var quick := false
var offers: Array = []
var odds_labels: Dictionary[String, Label] = {}
var open_odds: Dictionary[String, bool] = {}
var previous_pps: Big
var billing_ready := false
var lock_icon := GeneratorRow.glyph(23)
var pp_icon := GameCatalog.texture("P1_ui/currency/icon_pp.svg")


func go_back() -> void:
	if area == "auto": _change_area("production")
	elif shelf == "decor": switch_to("collection")
	else: super.go_back()


func build() -> void:
	availability = null
	stock.clear()
	groups.clear()
	summaries.clear()
	choices_by_group.clear()
	counts.clear()
	tab_buttons.clear()
	auto_id = data.AUTO_BUY_SPEED_NODE_ID
	quick = tab == "quick"
	billing_ready = game.platform.billing_available()
	if not billing_ready and area == "premium" and tab == "shop":
		area = "production"
	if quick:
		area = "quick"
		headline("quick")
	elif tab in ["boosts","inventory","packages"]:
		area = "premium" if tab == "packages" else "powerups"
		if tab == "packages":
			boost_tabs("store")
		elif shelf == "decor":
			headline("collection")
		else:
			if tab == "inventory" and not shelf: shelf = "effects"
			elif not shelf:
				shelf = "effects" if save.activeBoosts or maxi(save.journey.starterBoost,save.journey.boostUntil) > game.now else "chests"
			boost_tabs("inventory" if shelf == "effects" else shelf)
	else:
		var header := headline("shop")
		auto_button = button(header, tr("P_auto"), _change_area.bind("production" if area == "auto" else "auto"))
		auto_button.custom_minimum_size.x = 78
		auto_button.theme_type_variation = &"Accent"
		var tabs := ["production", "upgrades"]
		segments(tabs, "upgrades" if area == "locked" else area, _change_area)
		upgrade_tab = bar.find_child("Segment_upgrades", true, false)
	match area:
		"locked": state_card(MenuArt.upgrade("more_fiber"),tr("P_upgrades"),tr("V_unlock_upgrade"))
		"production", "upgrades":
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 5)
			bar.add_child(line)
			for index: int in range(data.ECONOMY.buyMultipliers.size() + 1):
				var caption := tr("P_max") if index == data.ECONOMY.buyMultipliers.size() else "×%d" % data.ECONOMY.buyMultipliers[index]
				var btn := button(line, caption, _quantity_selected.bind(index))
				btn.size_flags_horizontal = SIZE_EXPAND_FILL
				btn.add_theme_font_size_override("font_size", 14)
				tab_buttons.append(btn)
			if area == "upgrades":
				_add_upgrades()
				versions = _fingerprint()
				_update_badges()
				return
			if eco.level("run_bulk")>0:
				button(bar,tr("EX_next_bulk"),_bulk,&"Accent" if save.buyMultiplierIndex==4 else &"")
			var ready: Array[Dictionary] = []
			var future: Array[Dictionary] = []
			for gen: Dictionary in eco.visible_generators():
				if eco.unlocked(gen.id) and Big.of(save.currentPP).gte(eco.cost(gen.id,eco.quantity(gen.id))):
					ready.append(gen)
				else:
					future.append(gen)
			# Partition once on entry. Reordering under a finger risks buying a different item.
			_add_list(ready, future)
			button(body, tr("U_quick"), switch_to.bind("quick"))
		"quick":
			entry("next_goal", "")
			var shortcuts := HBoxContainer.new()
			body.add_child(shortcuts)
			for route: String in ["daily", "boosts", "flush"]:
				var btn := button(shortcuts, tr("U_" + route), switch_to.bind(route))
				if route == "flush": flush_shortcut = btn
				btn.size_flags_horizontal = SIZE_EXPAND_FILL
				btn.add_theme_font_size_override("font_size", 14)
			full_shop = button(body, tr("P_full"), switch_to.bind("shop"), &"Accent")
			_add_quick_picks()
		"auto": _add_auto()
		"powerups": _add_inventory()
		"premium":
			entry("remove", tr("P_remove"), tr("P_active" if save.removeAds else "P_unowned"))
			offers = store_offers()
			if offers.is_empty():
				state_card(MenuArt.icon("boosts"),tr("P_no_products"),tr("V_products_hint"))
			for product: Dictionary in offers:
				if product.has("gtp_total"):
					_gtp_offer(product)
					continue
				var details: String = product.description
				if product.id in ["starter_pack","mega_bundle"]: details += "\n" + tr("V_bundle")
				var row := entry(product.id, product.title, details)
				row.button(dispatch.bind("purchase", product.id), product.price)
				if product.id=="plumber_pass": row.highlight(tr("P_pass_until")%ContextOffers.end_date(save.journey.season))
			button(body, tr("P_restore"), dispatch.bind("restore"))
	versions = _fingerprint()
	_update_badges()


func _gtp_offer(product: Dictionary) -> void:
	# Play descriptions are static and can still mention a bonus after redemption.
	var total: int = product.gtp_total
	var base: int = product.gtp_base
	var row := entry(product.id, tr("EX_gtp_total") % total)
	row.button(dispatch.bind("purchase", product.id), product.price)
	if total <= base:
		return
	row.add_theme_stylebox_override("panel", GameStyle.box(Color("#302640"), 16, 12, PanelEntry.HONEY))
	row.heading.add_theme_font_size_override("font_size", 25)
	row.heading.add_theme_color_override("font_color", PanelEntry.HONEY)
	row.highlight(tr("EX_first_buy"), PanelEntry.MINT)
	row.column.move_child(row.note, 0)
	row.describe(tr("EX_gtp_split") % [base, total - base])
	row.detail.add_theme_color_override("font_color", Color.WHITE)


func _add_list(ready: Array[Dictionary], future: Array[Dictionary]) -> void:
	availability = text_line(body, "", 13, PanelEntry.MINT)
	for item: Dictionary in ready + future:
		_add_item(item)


func _quantity_selected(index: int) -> void:
	if area == "upgrades":
		upgrade_index = index
		refresh()
	else:
		dispatch("multiplier", "", index)


func _buy_item(id: String) -> void:
	var amount := 0 if area == "production" else 1
	if area == "upgrades": amount = eco.upgrade_quantity(id, upgrade_index)
	dispatch("buy", id, amount)


func _bulk() -> void:
	dispatch("multiplier","",0 if save.buyMultiplierIndex==4 else 4)
	clear(true)
	build()
	refresh()


func _auto_visible() -> bool:
	return game.progress.journey.reached(1) or save.autoBuyUnlocked or save.gtp >= int(Expansion.RULES.data.autoCosts[0])


func _change_area(value: String) -> void:
	if value == "auto" and not _auto_visible(): return
	if value == "upgrades" and not game.progress.journey.reached(1): value = "locked"
	area = value
	clear()
	build()
	refresh()


func _choose_group(id: String) -> void:
	expanded = "" if expanded == id else id
	clear(true)
	build()
	refresh()
	reveal_after_layout(groups[id])


func _add_item(item: Dictionary) -> void:
	stock.append(item)
	var buy := _buy_item.bind(item.id)
	if item.has("milestones"):
		var generator := GeneratorRow.new(item.id, tr(item.name), buy)
		body.add_child(generator)
		entries[item.id] = generator
		return
	var row := PanelEntry.new(tr(item.name), "", MenuArt.upgrade(item.id))
	var art := row.line.get_child(0) as TextureRect
	art.custom_minimum_size = Vector2(36,36)
	if MenuArt.UPGRADE.get(item.id, -1) >= 0:
		art.modulate = {"tap": GameStyle.HONEY, "idle": GameStyle.MINT, "combo": Color("#bf9aff"), "critical": Color("#ff9673")}.get(item.category, Color.WHITE)
	body.add_child(row)
	entries[item.id] = row
	var purchase := row.button(buy)
	purchase.add_theme_constant_override("icon_max_width", 21)
	purchase.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.column.custom_minimum_size.y = 68
	row.column.size_flags_vertical = SIZE_SHRINK_BEGIN


func _add_quick_picks() -> void:
	# A second click must never buy a different item. Existing offers stay in
	# their slots until the page closes. New advice is appended after them.
	for pick: Dictionary in eco.quick_picks(game.now):
		if entries.has(pick.id):
			continue
		var source: Array = data.GENERATORS if pick.kind == "generator" else data.UPGRADES
		for item: Dictionary in source:
			if item.id == pick.id:
				_add_item(item)
				break
	body.move_child(full_shop, -1)


func _add_upgrades() -> void:
	entry("archetype", tr("P_build"))
	var filters := GridContainer.new()
	filters.columns = 2
	body.add_child(filters)
	var view := eco.visible_upgrades()
	var teaser: Dictionary = {}
	var ready: Array[Dictionary] = []
	var future: Array[Dictionary] = []
	for id: String in ["tap", "combo", "crit", "idle"]:
		var choices: Array = view[id]
		if not choices.any(func(item: Dictionary) -> bool: return eco.unlocked(item.id) or eco.level(item.id) > 0):
			continue
		var group := button(filters, "", _choose_group.bind(id), &"Accent" if id == expanded else &"")
		group.size_flags_horizontal = SIZE_EXPAND_FILL
		group.add_theme_font_size_override("font_size", 13)
		group.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		groups[id] = group
		choices_by_group[id] = choices
		summaries[id] = text_line(body, "", 14, PanelEntry.MUTED)
		summaries[id].visible = expanded == id
		for item: Dictionary in choices:
			if item.get("requiresFlushCount", 0) > save.flushCount:
				if teaser.is_empty() or item.requiresFlushCount < teaser.requiresFlushCount:
					teaser = item
		if expanded == id or expanded.is_empty():
			for item: Dictionary in choices:
				var count := eco.upgrade_quantity(item.id,upgrade_index)
				if eco.unlocked(item.id) and Big.of(save.currentPP).gte(eco.cost(item.id,count)):
					ready.append(item)
				else:
					future.append(item)
	_add_list(ready, future)
	if not teaser.is_empty() and not entries.has(teaser.id):
		entry("teaser", tr(teaser.name), tr("P_flush_req") % teaser.requiresFlushCount)
	_update_summaries()


func _update_summaries() -> void:
	for id: String in groups:
		var level := 0
		var cap := 0
		var next := ""
		for item: Dictionary in choices_by_group[id]:
			level += eco.level(item.id)
			cap += int(item.maxLevel)
			if not next and eco.level(item.id) < item.maxLevel and eco.unlocked(item.id):
				next = tr(item.name)
		var summary := tr("P_level") % level + "/%d" % cap
		if next:
			summary += "  ·  " + tr("P_next") + "  " + next
		summaries[id].text = summary


func _quick_goal() -> void:
	var goals := game.progress.next_goals(game.now)
	var row := entries.next_goal
	row.visible = not goals.is_empty()
	if row.visible:
		var goal: Dictionary = goals.front()
		row.heading.text = goal.title
		row.describe(goal.subtitle)
		row.progress(goal.progress)


func _add_auto() -> void:
	var interval := number(eco.auto_interval() / 1000.0)
	var row := entry("speed", tr("P_auto_buy"), tr("P_interval") % interval)
	if not save.autoBuyUnlocked:
		row.button(dispatch.bind("buy_auto"), "%d GTP" % data.ECONOMY.autoBuyGtpCost)
		if billing_ready:
			row.highlight(tr("P_auto_pack"))
		entry("earn", tr("P_auto_earn"), tr("P_auto_source"))
		var sources := HBoxContainer.new()
		body.add_child(sources)
		for route: String in ["daily", "achieve"]:
			button(sources, tr("U_" + route), switch_to.bind(route)).size_flags_horizontal = SIZE_EXPAND_FILL
		section("strategy")
		for strategy: String in data.AUTO_BUY_STRATEGIES:
			text_line(body, tr("P_strategy_" + strategy) + " · " + tr("P_explain_" + strategy), 14, PanelEntry.MUTED)
		return
	if Expansion.auto_level(save)==1:
		var second := entry("auto2","Auto-Buy II",tr("EX_auto2"))
		second.button(dispatch.bind("buy_auto"),"1500 GTP").disabled=save.gtp<1500
	elif Expansion.auto_level(save)==2:
		var queued := entry("queue",tr("EX_queue"),tr("EX_queue_info"))
		var pick := OptionButton.new()
		pick.fit_to_longest_item = false
		pick.custom_minimum_size.y=44
		queued.column.add_child(pick)
		pick.add_item(tr("EX_add"))
		var ids := [""]
		for item: Dictionary in data.GENERATORS+data.UPGRADES:
			if item.id in save.journey.queue or not eco.unlocked(item.id): continue
			pick.add_item(tr(item.name))
			ids.append(item.id)
		pick.item_selected.connect(func(idx: int)->void: dispatch("queue",ids[idx]))
		for id: String in save.journey.queue:
			button(queued.column,"×  "+find_name(data.GENERATORS+data.UPGRADES,id),dispatch.bind("queue",id))
	toggle("enabled", save.autoBuyEnabled, "auto")
	for key: String in ["generators", "upgrades"]:
		if key=="upgrades" and Expansion.auto_level(save)==1: continue
		toggle(key, save.autoBuyPreferences[key], "auto")
	section("strategy")
	var strategies := GridContainer.new()
	strategies.columns = 2
	body.add_child(strategies)
	for strategy: String in data.AUTO_BUY_STRATEGIES:
		var active: bool = strategy == save.autoBuyStrategy
		var btn := button(strategies, tr("P_strategy_" + strategy), dispatch.bind("strategy", strategy), &"Accent" if active else &"")
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
	for node: Dictionary in data.ROYAL_FLUSH_NODES:
		if node.id == auto_id:
			royal_entry(node)


func show_vault(decor: bool = false) -> void:
	shelf = "decor" if decor else "chests"
	_change_area("powerups")


func _show_view(key: String) -> void:
	shelf = key
	_change_area("powerups")


func _add_inventory() -> void:
	previous_pps = null
	odds_labels.clear()
	var available: bool = game.platform.premium() or not save.activeBoosts.is_empty() or maxi(save.journey.starterBoost,save.journey.boostUntil) > game.now
	if shelf.is_empty():
		shelf = "effects" if available else "chests"
		for tier: String in ChestInventory.TIERS:
			if game.progress.inventory.stock(tier) > 0 or save.inventoryChests[tier] > 0:
				shelf = "chests"
	if tab != "inventory" and not available and shelf == "effects":
		shelf = "chests"
	if tab == "inventory" and shelf == "effects":
		if save.activeBoosts.is_empty() and maxi(save.journey.starterBoost,save.journey.boostUntil) <= game.now and not save.journey.get("stock", {}) and not save.journey.passBoosts and not save.removeAds and not save.autoBuyUnlocked:
			state_card(MenuArt.icon("boosts"),tr("V_empty"),tr("V_fill_bag"))
		if save.removeAds: entry("remove", tr("P_remove"), tr("P_active"))
		if save.autoBuyUnlocked: entry("auto", tr("P_auto"), tr("P_on" if save.autoBuyEnabled else "P_off"))
	vault = VaultPanel.new(self)
	if shelf == "chest_store":
		vault.build_store()
	elif shelf == "decor":
		vault.build_collection()
	elif shelf == "chests":
		vault.build_chests()
		_add_legacy()
		var decor := button(body, tr("VAULT_tab_decor"), show_vault.bind(true))
		decor.name = "VaultTab_decor"
		MenuArt.decorate(decor, "decor")
	else:
		_add_effects()
		_purchase_history()


func _purchase_history() -> void:
	# Product totals only. Never display receipts or treat history as spendable stock.
	var totals := {}
	for value: String in save.purchaseLedger.values():
		var id := value.trim_suffix(":restored")
		if id != "revoked": totals[id] = totals.get(id, 0) + 1
	if totals.is_empty(): return
	section("history")
	for item: Dictionary in data.IAP_PRODUCTS:
		if totals.has(item.id):
			entry("history_" + item.id, tr(item.title), "×%d" % totals[item.id])


func _add_effects() -> void:
	var book := game.progress.journey
	var j: Dictionary = save.journey
	if not save.activeBoosts.is_empty() or maxi(save.journey.starterBoost,save.journey.boostUntil)>game.now:
		section("running_boosts")
		if maxi(save.journey.starterBoost,save.journey.boostUntil)>game.now:
			entry("active_%d"%save.activeBoosts.size(),tr("P_current_bonus")%["2","2"])
		for index: int in save.activeBoosts.size():
			var effect: Dictionary = save.activeBoosts[index]
			var label := tr("P_current_bonus") % [number(effect.tapMultiplier),number(effect.idleMultiplier)]
			match effect.get("label"):
				Expansion.DOUBLE_TAP: label = tr("P_double_tap")
				Expansion.DOUBLE_PRODUCTION: label = tr("P_double_production")
			entry("active_%d" % index, label)
	if j.passBoosts > 0:
		var coupon := entry("coupon", tr("EX_coupon") % j.passBoosts)
		coupon.button(dispatch.bind("coupon", "", 0), tr("P_use"))
		coupon.action.disabled = not book.can_use_stock("coupon", 0, game.now)
	for kind: String in ["tap", "production", "timed", "skip"]:
		var cap := Journey.stock_limit(kind)
		for i: int in ([3, 4, 0, 1, 2] if kind == "skip" else range(book.rules.boostMinutes.size())):
			var units := book.units(kind, i)
			if units == 0: continue
			var row := entry(kind + str(i), book.stock_title(kind, i), tr("V_units") % units)
			row.button(dispatch.bind("stock_use", kind, i), tr("P_use"))
			row.action.accessibility_name = row.action.text + " · " + row.heading.text
			row.action.disabled = not book.can_use_stock(kind, i, game.now)
			if book.capped(cap): row.highlight(tr("V_tomorrow"))
			elif kind != "skip" and book.active_boost(game.now, kind): row.highlight(tr("P_boost_conflict"))
			elif kind != "tap" and game.production.pps.m <= 0: row.highlight(tr("V_need_pps"))
	if tab != "inventory": add_reward_offers()


func _add_legacy() -> void:
	for tier: String in data.CHEST_ASSET:
		if save.inventoryChests[tier] == 0:
			continue
		if odds_labels.is_empty():
			text_line(body, tr("VAULT_legacy"), 17, PanelEntry.MINT)
		var row := vault.stock_row("legacy_" + tier, tr("P_" + tier), data.CHEST_ASSET[tier])
		row.button(dispatch.bind("chest_open", tier), tr("P_open"))
		if game.platform.premium() and game.can_reward("chest_repeat",tier):
			button(body,tr("EX_reroll" if game.platform.premium() else "EX_reroll_ad"),dispatch.bind("chest_repeat",tier))
		var odds := button(body, tr("P_odds"), _toggle_odds.bind(tier))
		odds.add_theme_font_size_override("font_size", 14)
		odds_labels[tier] = text_line(body, "", 14, PanelEntry.MUTED)
		odds_labels[tier].visible = open_odds.get(tier, true)
		# A legacy key can spend purchased currency. Keep the table directly
		# above the offer and hide that offer when the table is collapsed.
		_position_key(tier)


func _position_key(tier: String) -> void:
	var id := str(game.progress.inventory.key_offer(tier))
	if not entries.has(id): return
	var offer := entries[id]
	var odds := odds_labels[tier]
	if offer.get_index()!=odds.get_index()+1:
		body.move_child(offer,odds.get_index() if offer.get_index()<odds.get_index() else odds.get_index()+1)
	offer.visible = odds.visible


func _toggle_odds(tier: String) -> void:
	var label := odds_labels[tier]
	label.visible = not label.visible
	open_odds[tier] = label.visible
	_position_key(tier)
	if label.visible:
		reveal_after_layout(label)


func reward_percent(tier: String, index: int, percent: float) -> String:
	if save.journey.previewTier == tier:
		return "100" if index == save.journey.previewRoll else "0"
	return number(percent)


func reward_text(option: Dictionary, amounts: Variant = null) -> String:
	var reward := ""
	match option.kind:
		"gtp": reward = "%d GTP" % option.gtp
		"pp_minutes", "combo":
			var amount := ChestInventory.production_reward(IncomeModel.reward_rate(game.production), option.ppMinutes)
			var converted := tr("VAULT_saved") % option.ppMinutes
			if amount.m > 0:
				converted = "%d min ≈ %s PP" % [option.ppMinutes, amount.fmt()]
				if amounts != null and converted not in amounts:
					amounts.append(converted)
			reward = ("%d GTP + " % option.gtp if option.gtp else "") + converted
		"idle_boost": reward = tr("P_income_boost") % Progression.RULES.data.chestIdle + " · %d min" % option.idleBoostMinutes
		"golden_shower": reward = tr("P_golden_spawn")
	return reward


func _update_odds(tier: String) -> void:
	var results := PackedStringArray()
	var amounts := PackedStringArray()
	for option: Dictionary in game.progress.chest_odds(tier):
		var reward := reward_text(option, amounts)
		results.append("%s%%   %s" % [reward_percent(tier, results.size(), option.percent), reward])
	odds_labels[tier].text = "\n".join(results)
	if game.production.pps.m == 0:
		entries["legacy_" + tier].highlight(tr("VAULT_defer"), GameStyle.MINT)
	else:
		entries["legacy_" + tier].highlight(" · ".join(amounts), PanelEntry.MUTED)


func _fingerprint() -> int:
	# Avoid repeating the advisor's production comparisons on passive balance ticks.
	match area:
		"auto": return hash([Expansion.auto_level(save),save.journey.queue,save.autoBuyUnlocked, save.autoBuyEnabled, save.autoBuyStrategy, save.autoBuyPreferences])
		"powerups":
			return hash([game.progress.journey.active_boost(game.now),save.journey.get("stock",{}),save.journey.passBoosts,game.production.pps.m>0,save.purchaseLedger if tab == "inventory" else {},save.autoBuyUnlocked,save.autoBuyEnabled,save.removeAds,maxi(save.journey.starterBoost,save.journey.boostUntil)>game.now,save.journey.previewTier, save.journey.previewRoll,save.journey.limits,game.platform.premium(), save.activeBoosts, save.inventoryChests,
				save.inventoryKeys, save.vault.stars, save.vault.owned, save.vault.declined,
				save.vault.bankMinutes, save.vault.bankBoost])
		"premium": return hash([game.platform.products(game.now), save.removeAds,save.journey.season])
		"production", "upgrades", "quick":
			var unlocked := 0
			for gen: Dictionary in data.GENERATORS:
				unlocked += int(eco.unlocked(gen.id))
			return hash([save.generators, save.purchasedRunUpgrades, save.flushCount, save.unlockedWorlds, save.royalFlushLevels, save.activeBoosts, save.buyMultiplierIndex, save.skinPerk, save.equippedCostumeId, save.equippedAccessoryId, unlocked])
	return 0


func _update_badges() -> void:
	if stock.is_empty():
		return
	var count := 1
	if area == "production" and save.buyMultiplierIndex < data.ECONOMY.buyMultipliers.size():
		count = data.ECONOMY.buyMultipliers[save.buyMultiplierIndex]
	badge_map = eco.advice(game.now, count)


func refresh() -> void:
	refresh_stock_ads()
	if quick: flush_shortcut.visible = game.flush_visible()
	if tab == "shop":
		upgrade_tab.visible = true
		auto_button.visible = _auto_visible()
		if area == "auto" and not auto_button.visible:
			_change_area("production")
			return
	var updated := _fingerprint()
	if tab in ["shop","packages"] and billing_ready != game.platform.billing_available():
		clear(true)
		build()
	elif updated != versions:
		if area in ["production", "upgrades", "quick"]:
			if area == "quick": _add_quick_picks()
			if area == "upgrades": _update_summaries()
			versions = updated
			counts.clear()
			_update_badges()
		else:
			clear(true)
			build()
	if area=="premium" and entries.has("starter_pack"):
		var remaining := ContextOffers.starter_end(save)-game.now
		entries.starter_pack.highlight(tr("EX_starter_pack")+" · "+GameStyle.offer_clock(remaining))
	if auto_button:
		auto_button.text = tr("P_auto") + (" · " + tr("P_on" if save.autoBuyEnabled else "P_off") if save.autoBuyUnlocked else "")
	if area == "auto":
		if save.autoBuyUnlocked:
			if entries.has("auto2"): entries.auto2.action.disabled=save.gtp<1500
			entries.speed.describe(tr("P_interval") % number(eco.auto_interval() / 1000.0))
			for node: Dictionary in data.ROYAL_FLUSH_NODES:
				if node.id == auto_id:
					refresh_royal(node)
		else:
			entries.speed.action.disabled = save.gtp < data.ECONOMY.autoBuyGtpCost
			entries.earn.highlight("%s / %d GTP" % [GtpBalance.format_balance(save.gtp), data.ECONOMY.autoBuyGtpCost])
			entries.earn.progress(float(maxi(0,save.gtp)) / data.ECONOMY.autoBuyGtpCost)
	elif area == "quick":
		_quick_goal()
	elif area == "powerups":
		_update_inventory()
	elif area == "upgrades":
		_update_groups()
	if area in ["production", "upgrades"]:
		for index: int in tab_buttons.size():
			var btn := tab_buttons[index]
			var selected: bool = index == (upgrade_index if area == "upgrades" else save.buyMultiplierIndex)
			if not btn.has_meta(&"selected") or btn.get_meta(&"selected") != selected:
				btn.set_meta(&"selected", selected)
				_quantity_style(btn, selected)
	var available_count := 0
	for item: Dictionary in stock:
		_update_item(item)
		if not entries[item.id].action.disabled: available_count += 1
	if availability:
		availability.text = tr("V_available") + " · " + str(available_count)


func _quantity_style(btn: Button, selected: bool) -> void:
	var fill := Color("#163f43") if selected else Color("#0c202f")
	var border := GameStyle.MINT if selected else Color("#29465b")
	for state: String in ["normal", "hover", "pressed"]:
		var ink := GameStyle.MINT if selected or state != "normal" else GameStyle.MUTED
		var base := fill if state == "normal" else fill.lightened(.08)
		btn.add_theme_stylebox_override(state, GameStyle.box(base, 10, 4, border))
		btn.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color",ink)


func _update_inventory() -> void:
	if shelf == "chest_store":
		vault.refresh_chests()
		return
	if shelf == "decor":
		vault.refresh_collection()
		return
	if shelf == "chests":
		vault.refresh_chests()
		for tier: String in odds_labels:
			var row := entries["legacy_" + tier]
			var keys: int = save.inventoryKeys[tier]
			row.describe(tr("P_stock") % [save.inventoryChests[tier], keys])
			row.action.disabled = keys == 0 or save.activeEvent != null
			if previous_pps == null or previous_pps.cmp(game.production.pps) != 0:
				_update_odds(tier)
		previous_pps = game.production.pps
		return
	if maxi(save.journey.starterBoost,save.journey.boostUntil)>game.now:
		entries["active_%d"%save.activeBoosts.size()].highlight(tr("P_ends_in")%_clock(maxi(save.journey.starterBoost,save.journey.boostUntil)-game.now))
	for index: int in save.activeBoosts.size():
		var effect: Dictionary = save.activeBoosts[index]
		var paused := Expansion.stock_paused(save, effect, game.now)
		var remaining := _clock(effect.expiresAt - (save.journey.starterBoost if paused else game.now))
		entries["active_%d" % index].highlight(tr("P_stock_paused" if paused else "P_ends_in") % remaining)
	refresh_reward_offers()


func _update_groups() -> void:
	var prod := game.production
	var build_info := eco.archetypes()
	var lead := "tapper"
	for id: String in ["idler", "hybrid"]:
		if build_info[id] > build_info[lead]:
			lead = id
	entries.archetype.heading.text = tr("P_build") + " · " + tr("P_" + lead)
	entries.archetype.describe(tr("P_scores") % [build_info.tapper, build_info.idler, build_info.hybrid])
	var values := {
		"tap": prod.tapPower.fmt() + " PP", "idle": prod.pps.fmt() + " PP/s",
		"combo": tr("P_max_combo") % prod.comboMax,
		"crit": percent(prod.critChance) + " ×" + number(prod.critMultiplier),
	}
	for id: String in groups:
		groups[id].text = tr("P_group_" + id) + "\n" + values[id]


func _update_item(item: Dictionary) -> void:
	var id: String = item.id
	var row := entries[id]
	var amount := eco.quantity(id) if area == "production" else 1
	if area == "upgrades": amount = eco.upgrade_quantity(id, upgrade_index)
	var level := eco.level(id)
	var cost := eco.cost(id, amount)
	var allowed := eco.unlocked(id)
	var maxed: bool = item.has("maxLevel") and level >= item.maxLevel
	var affordable := Big.of(save.currentPP).gte(cost)
	row.action.disabled = not allowed or not affordable or maxed
	if allowed and not maxed:
		row.action.tooltip_text = "" if affordable else tr("V_missing") % cost.sub(save.currentPP).fmt()
	if counts.get(id) == amount:
		return
	counts[id] = amount
	row.action.text = tr("P_max") if maxed else (cost.fmt() if allowed else tr("P_locked"))
	if area == "upgrades" and allowed and not maxed:
		row.action.text = tr("P_buy") + " ×%d\n%s" % [amount,cost.fmt()]
	row.action.icon = null if maxed else (pp_icon if allowed else lock_icon)
	if allowed and not maxed and area == "production" and save.buyMultiplierIndex < data.ECONOMY.buyMultipliers.size():
		row.action.text = tr("P_buy") + " ×%d\n%s" % [amount,cost.fmt()]
	var tag := eco.badge(id, badge_map)

	var highlights := PackedStringArray()
	var first_generator: bool = save.flushCount == 0 and save.generators.is_empty()
	var advice := tr("P_" + tag) if tag and not (first_generator and area == "quick") else ""
	if item.has("milestones"):
		if id == data.GENERATORS[0].id:
			if first_generator:
				row.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.CARD, 14, 12, GameStyle.HONEY))
				highlights.append(tr("P_first_generator"))
				advice = ""
			else:
				row.remove_theme_stylebox_override("panel")
		if allowed:
			var base := eco.generator_pps(id, level, game.now)
			var delta := eco.generator_pps(id, level + amount, game.now).sub(base)
			row.describe("%s PP/s  ·  +%s PP/s" % [base.fmt(), delta.fmt()])
			if area == "production" and save.buyMultiplierIndex >= data.ECONOMY.buyMultipliers.size():
				row.action.text = tr("P_buy") + " ×%d\n%s" % [amount,cost.fmt()]
		else:
			row.describe(_lock(item))
		var generator := row as GeneratorRow
		generator.display(level, allowed, advice, save.settings.reducedMotion)
		var next := eco.milestone(id)
		if not next.is_empty():
			var hint := tr("P_milestone") % [next.level, next.multiplier, next.level - level]
			if level + amount >= next.level and allowed:
				hint += " · " + tr("P_cross")
			highlights.append(hint)
	else:
		if advice: highlights.append(advice)
		row.heading.text = tr(item.name) + " · " + tr("P_level") % level + "/%d" % item.maxLevel
		row.describe(level_effect(item))
		if not allowed and not maxed:
			highlights.append(_lock(item))
	row.highlight("  ·  ".join(highlights), PanelEntry.MINT if tag and not item.has("milestones") else PanelEntry.HONEY)


func _lock(item: Dictionary) -> String:
	match eco.lock_reason(item.id):
		"first_flush": return tr("P_flush_req") % 1
		"pipe_locked": return tr("EX_pipe_"+Expansion.BRANCHES[int(item.pipeBranch)])
		"flush_locked": return tr("P_flush_req") % item.get("unlockFlushCount", item.get("requiresFlushCount", 0))
		"pp_locked": return tr("P_pp_req") % Big.of(item.unlockPP).fmt()
		"world_locked": return tr("P_need") % find_name(data.WORLDS, item.requiresWorldId)
		"upgrade_locked": return tr("P_need") % find_name(data.UPGRADES, item.requiresUpgradeId)
		"achievement_locked": return tr("P_need") % find_name(data.ACHIEVEMENTS, item.requiresAchievementId)
	return tr("P_locked")
