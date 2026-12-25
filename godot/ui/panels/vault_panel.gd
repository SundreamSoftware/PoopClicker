extends RefCounted
## Shop and inventory show the same live drop table. ChestInventory resolves all draws.

var _page: ShopPage
var _items: ChestInventory
var _vault: Dictionary


func _init(page: ShopPage) -> void:
	_page = page
	_items = page.game.progress.inventory
	_vault = page.save.vault


func stock_row(id: String, title: String, icon: String) -> PanelEntry:
	var row := _page.entry(id, title, "", icon)
	var art := row.line.get_child(0) as TextureRect
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(49, 49)
	return row


func build_store() -> void:
	for tier: String in ChestInventory.TIERS:
		var pair := PanelContainer.new()
		pair.add_theme_stylebox_override("panel", GameStyle.box(Color("#142d41"), 16, 10, Color("#294357")))
		_page.body.add_child(pair)
		var stack := VBoxContainer.new()
		pair.add_child(stack)
		stack.add_theme_constant_override("separation", 6)
		var chest: PanelEntry
		for index: int in _page.data.CHEST_SHOP_OFFERS.size():
			var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[index]
			if offer.tier != tier: continue
			var key: bool = offer.kind == "key"
			var row := stock_row(str(index), tr(offer.name) if key else tr("P_" + tier), offer.asset)
			row.reparent(stack, false)
			row.add_theme_stylebox_override("panel", GameStyle.box(Color.TRANSPARENT, 0, 2))
			var units: int = _page.save.inventoryKeys[tier] if key else _items.total(tier)
			row.describe(tr("V_units") % units)
			row.button(_page.dispatch.bind("chest_buy", str(index)), "%d GTP" % offer.gtpCost)
			row.action.accessibility_name = row.heading.text + " · " + row.action.text
			if not key:
				chest = row
				if tier == "regular": _page.ad_item(stack, "ad_regular")
				var divider := ColorRect.new()
				divider.color = Color("#2c4657")
				divider.custom_minimum_size.y = 1
				stack.add_child(divider)
		add_odds(stack, tier, chest)


func _reward(option: Dictionary) -> String:
	match option.kind:
		"gtp":
			return "%d GTP" % option.gtp + (" · " + tr("VAULT_jackpot") if option.jackpot else "")
		"key":
			var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[_items.key_offer(option.keyTier)]
			return "%d × %s" % [option.count, tr(offer.name)]
		"boost":
			var title := _page.game.progress.journey.stock_title(option.boost, option.index)
			if option.boost == "skip":
				title = tr("U_DROP_SKIP") + " (%d min)" % option.minutes
			if option.fallback:
				return title + " · " + tr("VAULT_full") % tr("VAULT_" + option.rarity)
			return "%d × %s" % [option.count, title]
	return ""


func add_odds(parent: Control, tier: String, chest: PanelEntry) -> void:
	var rows := _page.game.progress.chest_odds(tier)
	var preview: bool = _page.save.journey.previewTier == tier
	var results := PackedStringArray()
	var pools := {}
	for index: int in rows.size():
		var option := rows[index]
		if option.weight <= 0 or (preview and index != _page.save.journey.previewRoll):
			continue
		var chance := "100" if preview else _page.number(option.percent)
		var reward := _reward(option)
		if option.kind == "cosmetic":
			var missing := ChestDrops.missing(option.rarity, _page.save)
			pools[option.rarity] = missing
			reward = tr("VAULT_" + option.rarity) + " · " + tr("VAULT_pool") % missing.size()
		results.append("%s%%\t%s" % [chance, reward])
		if preview:
			chest.highlight(tr("VAULT_next") % reward, GameStyle.MINT)
		elif option.jackpot:
			chest.highlight(reward)
	var panel := VBoxContainer.new()
	var toggle := _page.button(parent, tr("P_odds"), _toggle_odds.bind(tier, panel))
	toggle.name = "Odds_" + tier
	toggle.accessibility_name = tr("P_odds") + " · " + chest.heading.text
	toggle.add_theme_font_size_override("font_size", 14)
	parent.add_child(panel)
	var missing_key := _page.shelf == "chests" and _items.needs_key(tier)
	panel.visible = _page.open_odds.get(_page.shelf + tier, missing_key)
	var odds := _page.text_line(panel, "\n".join(results), 14, GameStyle.MUTED)
	odds.tab_stops = PackedFloat32Array([48])
	_page.odds_labels[tier] = odds
	if pools:
		_page.text_line(panel, tr("VAULT_duplicates"), 13, GameStyle.MINT)
		_pool_details(panel, tier, pools)
	if missing_key:
		# Keep the matching key shortcut with this tier when the odds are folded.
		_page.entries[str(_items.key_offer(tier))].reparent(panel, false)


func _toggle_odds(tier: String, panel: VBoxContainer) -> void:
	panel.visible = not panel.visible
	_page.open_odds[_page.shelf + tier] = panel.visible
	if panel.visible:
		_page.reveal_after_layout(_page.odds_labels[tier])


func _pool_details(panel: VBoxContainer, tier: String, pools: Dictionary) -> void:
	var details := VBoxContainer.new()
	var toggle := _page.button(panel, tr("VAULT_items"), func() -> void: details.visible = not details.visible)
	toggle.name = "Pool_" + tier
	toggle.add_theme_font_size_override("font_size", 14)
	panel.add_child(details)
	details.hide()
	for rarity: String in pools:
		var names := PackedStringArray()
		for id: String in pools[rarity]:
			names.append(tr(WardrobeCatalog.DATA.data.items[id].name))
		_page.text_line(details, tr("VAULT_" + rarity), 14, GameStyle.HONEY)
		_page.text_line(details, ", ".join(names), 14)


func build_chests() -> void:
	if _vault.bankMinutes > 0 or _vault.bankBoost > 0:
		_page.entry("bank", tr("VAULT_bank")).button(_page.dispatch.bind("vault_claim"), tr("VAULT_claim"))
	for tier: String in ChestInventory.TIERS:
		var count := _items.total(tier)
		if count > 0:
			var row := stock_row("chest_" + tier, tr("P_" + tier), _page.data.CHEST_ASSET[tier])
			row.describe(tr("P_stock") % [count, _page.save.inventoryKeys[tier]])
			row.button(_page.dispatch.bind("chest_open", tier), tr("P_open"), &"Accent")
			row.action.accessibility_name = tr("P_open") + " · " + row.heading.text
		if _items.surplus(tier) > 0:
			_key(tier)
		elif _items.needs_key(tier):
			var index := _items.key_offer(tier)
			var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[index]
			stock_row(str(index), tr(offer.name), offer.asset).button(_page.switch_to.bind("chest_store"), tr("P_shop"))

		if count > 0:
			if _page.game.platform.premium() and _page.game.can_reward("chest_repeat", tier):
				_page.button(_page.body, tr("EX_reroll"), _page.dispatch.bind("chest_repeat", tier))
			add_odds(_page.body, tier, _page.entries["chest_" + tier])

	if _page.entries.is_empty():
		_page.state_card(GameCatalog.texture(_page.data.CHEST_ASSET.regular),tr("V_chests"),tr("V_no_chests"))


func _key(tier: String) -> void:
	var index := _items.key_offer(tier)
	var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[index]
	var cost := "%d GTP" % int(offer.gtpCost)
	var row := stock_row("exchange_" + tier, tr(offer.name), offer.asset)
	row.describe(tr("V_units") % _page.save.inventoryKeys[tier])
	row.highlight(tr("VAULT_refund"))
	row.button(_page.dispatch.bind("vault_exchange", tier), "+" + cost, &"Accent")


func refresh_chests() -> void:
	var prod := _page.game.production
	for tier: String in ChestInventory.TIERS:
		if _page.entries.has("chest_" + tier):
			var row: PanelEntry = _page.entries["chest_" + tier]
			row.action.disabled = not _items.can_open(tier)
	if _page.shelf == "chest_store":
		for index: int in _page.data.CHEST_SHOP_OFFERS.size():
			var row: PanelEntry = _page.entries[str(index)]
			row.action.disabled = not _items.can_buy(index)
	if _page.entries.has("bank"):
		var row: PanelEntry = _page.entries.bank
		var info := PackedStringArray()
		if _vault.bankMinutes > 0:
			info.append(tr("VAULT_minutes") % _vault.bankMinutes)
		if _vault.bankBoost > 0:
			info.append(tr("VAULT_boost") % _vault.bankBoost)
		row.describe(" · ".join(info))
		row.action.disabled = prod.pps.m == 0
		row.highlight(tr("VAULT_start") if row.action.disabled else tr("VAULT_redeem"))
