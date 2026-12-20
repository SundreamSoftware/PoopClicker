extends RefCounted
## Handles the chest and decor sections of ShopPage. Spending, unlocking and
## available choices all go through ChestInventory, including legacy stock.
const Decor := preload("res://ui/room_decor.gd")

var _page: PanelPage
var _items: ChestInventory
var _vault: Dictionary
var _buttons: Dictionary[String, Button] = {}
var _choices: Array[String] = []
var _confirm := ""


func _init(page: PanelPage) -> void:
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
		for index: int in _page.data.CHEST_SHOP_OFFERS.size():
			var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[index]
			if offer.tier != tier: continue
			var key: bool = offer.kind == "key"
			var row := stock_row(str(index), tr(offer.name) if key else tr("P_" + tier), offer.asset)
			row.reparent(stack, false)
			row.add_theme_stylebox_override("panel", GameStyle.box(Color.TRANSPARENT, 0, 2))
			var units: int = _page.save.inventoryKeys[tier] if key else _page.save.inventoryChests[tier]
			row.describe(tr("V_units") % units)
			row.button(_page.dispatch.bind("chest_buy", str(index)), "%d GTP" % offer.gtpCost)
			row.action.accessibility_name = row.heading.text + " · " + row.action.text
			if not key:
				if tier == "regular": _page.ad_item(stack, "ad_regular")
				var divider := ColorRect.new()
				divider.color = Color("#2c4657")
				divider.custom_minimum_size.y = 1
				stack.add_child(divider)
		var odds := _page.text_line(stack, "", 13, GameStyle.MUTED)
		var results := PackedStringArray()
		for reward: Dictionary in _page.game.progress.chest_odds(tier):
			results.append(_page.reward_percent(tier, results.size(), reward.percent) + "% " + _page.reward_text(reward))
		odds.text = "\n".join(results)
		odds.hide()
		var toggle := _page.button(stack, tr("P_odds"), func() -> void: odds.visible = not odds.visible)
		toggle.add_theme_font_size_override("font_size", 13)


func build_chests() -> void:
	if _vault.bankMinutes > 0 or _vault.bankBoost > 0:
		_page.entry("bank", tr("VAULT_bank")).button(_page.dispatch.bind("vault_claim"), tr("VAULT_claim"))
	for tier: String in ChestInventory.TIERS:
		var count := _items.stock(tier)
		if not count and not _page.save.inventoryChests[tier] and not _page.save.inventoryKeys[tier]:
			continue
		if count > 0:
			var row := stock_row(tier, tr("P_" + tier), _page.data.CHEST_ASSET[tier])
			row.describe(tr("P_stock") % [count, _page.save.inventoryKeys[tier]])
			_choices.append(tier)
			_preview(tier)
		if _items.surplus(tier) > 0:
			_key(tier)
		elif _items.needs_key(tier):
			var index := _items.key_offer(tier)
			var offer: Dictionary = _page.data.CHEST_SHOP_OFFERS[index]
			stock_row(str(index), tr(offer.name), offer.asset).button(_page.switch_to.bind("chest_store"), tr("P_shop"))


	if _page.entries.is_empty() and not _page.save.inventoryChests.values().any(func(n: Variant) -> bool: return n > 0):
		_page.state_card(GameCatalog.texture(_page.data.CHEST_ASSET.regular),tr("V_chests"),tr("V_no_chests"))


func _preview(tier: String) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_page.body.add_child(line)
	for id: String in _items.preview(tier):
		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.RAIL, 12, 5, GameStyle.SKY))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(tile)
		var column := VBoxContainer.new()
		tile.add_child(column)
		column.add_child(Decor.preview(id, 54))
		var caption := _page.text_line(column, tr("VAULT_" + id), 13)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var btn := _page.button(column, tr("VAULT_choose"), _page.dispatch.bind("vault_choose", id), &"Accent")
		btn.name = "Choose_" + id
		btn.accessibility_name = tr("VAULT_choose") + " · " + caption.text
		btn.add_theme_font_size_override("font_size", 13)
		btn.disabled = _page.save.inventoryKeys[tier] == 0
		_buttons[id] = btn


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
	var busy: bool = _page.save.activeEvent != null
	for tier: String in _choices:
		var row: PanelEntry = _page.entries[tier]
		var hint := "VAULT_hint_" + tier
		if _items.needs_key(tier):
			hint = "VAULT_missing_golden" if tier == "golden" else "VAULT_missing"
		if busy:
			hint = "VAULT_busy"
		row.highlight(tr(hint), GameStyle.HONEY if busy else GameStyle.MINT)
	for id: String in _buttons:
		_buttons[id].disabled = busy or _page.save.inventoryKeys[ChestInventory.tier_of(id)] == 0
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


func _item(id: String) -> PanelEntry:
	var tier := ChestInventory.tier_of(id)
	var row := _page.entry("decor_" + id, tr("VAULT_" + id), tr("VAULT_type_" + tier))
	var art := Decor.preview(id, 46)
	row.line.add_child(art)
	row.line.move_child(art, 0)
	return row


func build_collection() -> void:
	if _vault.owned.is_empty():
		_page.state_card(MenuArt.icon("decor"),tr("VAULT_tab_decor"),tr("VAULT_empty"))
		_page.button(_page.body, tr("VAULT_tab_chests"), _page.switch_to.bind("chests"), &"Accent")
		return
	_page.text_line(_page.body, tr("VAULT_slots"), 14, GameStyle.MUTED)
	for id: String in _vault.owned:
		_item(id).button(_page.dispatch.bind("vault_equip", id))
	if _vault.declined.is_empty():
		return
	_page.text_line(_page.body, tr("VAULT_declined"), 17, GameStyle.MINT)
	_page.text_line(_page.body, tr("VAULT_market"), 14, GameStyle.MUTED)
	for id: String in _vault.declined:
		_item(id).button(_buy.bind(id))


func _buy(id: String) -> void:
	if _confirm == id:
		_confirm = ""
		_page.dispatch("vault_buy", id)
	else:
		_confirm = id
		refresh_collection()


func refresh_collection() -> void:
	for id: String in _vault.owned:
		var button := _page.entries["decor_" + id].action
		var active: bool = _vault.equipped[ChestInventory.tier_of(id)] == id
		button.text = tr("VAULT_hide" if active else "VAULT_show")
		button.theme_type_variation = &"Accent" if active else &""
	for id: String in _vault.declined:
		var button := _page.entries["decor_" + id].action
		var cost := ChestInventory.price(id)
		button.disabled = _page.save.gtp < cost
		if button.disabled and _confirm == id:
			_confirm = ""
		button.text = tr("VAULT_confirm") if _confirm == id else "%d GTP" % cost
