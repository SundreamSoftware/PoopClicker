class_name CollectionPage extends PanelPage

const SkinPortrait := preload("res://ui/skin_portrait.gd")
const WardrobePanel := preload("res://ui/panels/wardrobe_panel.gd")
const FILTERS := ["all", "tapping", "pp", "cps", "flush", "generators", "golden", "clogs", "events", "collection", "hidden"]
const COUNTS := ["skins", "outfits", "accessories", "worlds"]
var category := "all"
var area := "overview"
var skin_filter := ""
var skin_inventory := -1
var perk_badge: Label
var skin_notes: Dictionary[String, Label] = {}
var visible_defs: Array[Dictionary] = []
var status_version := -1
var ready_only := false
var ready_button: Button
var pending: Array[String] = []
var secret_numbers: Dictionary[String, int] = {}
var wardrobe: WardrobePanel


func build() -> void:
	wardrobe = null
	visible_defs.clear()
	skin_notes.clear()
	status_version = -1
	if tab == "achieve":
		var header := headline("awards")
		ready_button = button(header, "", _show_ready, &"Accent" if ready_only else &"")
		ready_button.add_theme_font_size_override("font_size", 14)
		pending = _claimable()
		var selector := OptionButton.new()
		selector.custom_minimum_size.y = 44
		selector.get_popup().add_theme_constant_override("v_separation", 20)
		for option: String in FILTERS:
			selector.add_item(tr("P_cat_" + option))
		selector.select(FILTERS.find(category))
		selector.visible = not ready_only
		selector.item_selected.connect(_filter)
		bar.add_child(selector)
		secret_numbers.clear()
		for award: Dictionary in data.ACHIEVEMENTS:
			if award.hidden:
				secret_numbers[award.id] = secret_numbers.size() + 1
			if ready_only and award.id not in pending:
				continue
			if category != "all" and award.category != category:
				continue
			visible_defs.append(award)
			var row := entry(award.id, "")
			row.button(dispatch.bind("achievement", award.id))
		if ready_only and visible_defs.is_empty():
			text_line(body, tr("P_no_pending"), 16, PanelEntry.MUTED)
		return
	if area == "wardrobe":
		wardrobe = WardrobePanel.new(self)
		wardrobe.build()
		return
	var room_title := "repairs" if save.has("era") else "worlds"
	var top := headline(room_title if area == "worlds" else "collection")
	if area == "overview":
		var open := button(top, tr("P_wardrobe"), _select.bind("wardrobe"), &"Accent")
		open.name = "OpenWardrobe"
		open.add_theme_font_size_override("font_size", 14)
	elif area != "worlds":
		segments(["skins", "outfits", "accessories"], area, _select)
		segments(["overview", "worlds"], area, _collection_tab)
	perk_badge = text_line(bar, "", 13, PanelEntry.MINT)
	match area:
		"overview":
			var plan := entry("plan", tr("MAP_focus"))
			plan.button(switch_to.bind("repairs" if save.has("era") else "rooms"), tr("P_repairs"), &"Accent")
			var id: String = save.equippedSkinId
			var skin := entry("skin", find_name(data.SKINS, id), tr("P_equipped"))
			var equipped: PackedStringArray = []
			if save.equippedCostumeId: equipped.append(find_name(data.SKINS, save.equippedCostumeId))
			if save.equippedAccessoryId: equipped.append(tr(SkinPerks.ACCESSORIES[save.equippedAccessoryId]))
			if save.wardrobe[0]:
				equipped.insert(0, skin.heading.text)
				var items := WardrobeCatalog.items()
				skin.heading.text = tr(items[save.wardrobe[0]].name)
				var appearance := PackedStringArray()
				for part: String in save.wardrobe.slice(1):
					if part: appearance.append(tr(items[part].name))
				var gear := tr("W_collection_set") % " · ".join(equipped)
				skin.describe(gear if appearance.is_empty() else " · ".join(appearance) + "\n" + gear)
			elif equipped.size():
				skin.describe(" · ".join(equipped))
			SkinPortrait.preview(skin, id, save.equippedCostumeId, save.equippedAccessoryId, save.wardrobe)
			for title: String in COUNTS:
				var counter := PanelEntry.new(tr("P_" + title), "", MenuArt.icon(title))
				body.add_child(counter)
				entries[title] = counter
				if title == "worlds" and save.has("era"):
					link_row(counter, switch_to.bind("rooms"))
				else:
					link_row(counter, _select.bind(title))
		"skins", "outfits", "accessories":
			if save.wardrobe[0]:
				text_line(body, tr("W_override"), 14, PanelEntry.HONEY)
			_skin_list()
		"worlds":
			for world: Dictionary in game.progress.rooms.route:
				world_card(world)
			if save.has("era"): return
			var soon := PanelEntry.new(tr("MAP_coming_soon"), "", MenuArt.icon("worlds"))
			soon.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.RAIL, 14, 12, GameStyle.LINE))
			soon.heading.add_theme_color_override("font_color", PanelEntry.MUTED)
			body.add_child(soon)
			entries["coming_soon"] = soon


func go_back() -> void:
	if area in ["wardrobe", "worlds"]:
		_select("overview")
	else:
		super.go_back()


func _collection_tab(value: String) -> void:
	if value == "worlds" and save.has("era"):
		switch_to("rooms")
	else:
		_select(value)


func _select(value: String) -> void:
	if area != value: skin_filter = ""
	area = value
	clear()
	build()
	refresh()


func _claimable() -> Array[String]:
	var ids: Array[String] = []
	for id: String in save.achievements:
		var record: Dictionary = save.achievements[id]
		if record.completed and not record.claimed:
			ids.append(id)
	return ids


func _show_ready() -> void:
	ready_only = not ready_only
	category = "all"
	_select(area)


func _filter(index: int) -> void:
	ready_only = false
	category = FILTERS[index]
	_select(area)


func _category(id: String) -> String:
	if id in data.P4_COLLECTION_SKIN_IDS: return "skins"
	return "accessories" if id in SkinPerks.ACCESSORIES else "outfits"


func _inventory_hash() -> int:
	return hash([save.ownedSkins, save.skinMaterialPurchases, save.flushCount, save.gtp,
		save.wardrobePurchases, save.ownedIapProducts, save.dailyStreak, save.wardrobe, store_offers(), save.offlineReward != null])


func _skin_list() -> void:
	skin_inventory = _inventory_hash()
	var line := HBoxContainer.new()
	bar.add_child(line)
	var selector := OptionButton.new()
	selector.name = "SkinFilter"
	selector.accessibility_name = tr("P_" + area)
	selector.size_flags_horizontal = SIZE_EXPAND_FILL
	selector.custom_minimum_size.y = 44
	selector.fit_to_longest_item = false
	selector.add_theme_font_size_override("font_size", 14)
	selector.get_popup().add_theme_constant_override("v_separation", 20)
	selector.add_item(tr("P_cat_all"))
	selector.add_item(tr("P_skin_owned"))
	for profile: String in SkinPerks.PROFILES:
		selector.add_item(tr("P_perk_" + profile))
	if skin_filter == "owned":
		selector.select(1)
	elif not skin_filter.is_empty():
		selector.select(2 + SkinPerks.PROFILES.find(skin_filter))
	selector.item_selected.connect(_filter_skins)
	line.add_child(selector)
	var available: Array[Dictionary] = []
	var owned: Array[Dictionary] = []
	var locked: Array[Dictionary] = []
	for item: Dictionary in data.SKINS:
		var section_id := _category(item.id)
		if section_id != area or not _matches_filter(item.id): continue
		if item.id in save.ownedSkins:
			owned.append(item)
		elif item.unlock.type == "gtp" and item.unlock.amount <= save.gtp:
			available.append(item)
		else:
			locked.append(item)
	if skin_filter in ["", "owned"]:
		for item: Dictionary in WardrobeCatalog.DATA.data.items.values():
			if COUNTS[mini(2, item.slot)] != area: continue
			if WardrobeCatalog.owned(save, item.id):
				owned.append(item)
			elif skin_filter == "":
				var cost := WardrobeCatalog.price("abyssal_lord" if item.id in WardrobeCatalog.ABYSS else item.id)
				if cost > 0 and save.gtp >= cost:
					available.append(item)
				else:
					locked.append(item)
	for group: Array in [available, owned, locked]:
		if group.is_empty(): continue
		section("available_now" if group == available else ("skin_owned" if group == owned else "later"))
		for item: Dictionary in group: _skin(item)
	if visible_defs.is_empty():
		state_card(MenuArt.icon(area), tr("P_skin_empty"), tr("V_filter_hint"))


func _filter_skins(index: int) -> void:
	skin_filter = SkinPerks.PROFILES[index - 2] if index > 1 else ("owned" if index == 1 else "")
	_select(area)


func _benefit(profile: String) -> String:
	var parts := PackedStringArray()
	for source: String in ["tap", "idle", "offline", "event"]:
		var gain := SkinPerks.factor(save,profile,source) - 1.0
		if gain > 0.0:
			parts.append(tr("P_gain_" + source) % percent(gain))
	return " · ".join(parts)


func _matches_filter(id: String) -> bool:
	if skin_filter == "owned":
		return id in save.ownedSkins
	return skin_filter.is_empty() or skin_filter == _skin_profile(id)


func _modern(item: Dictionary) -> void:
	var id: String = item.id
	var row := PanelEntry.new(tr(item.name), tr("P_rarity_" + item.rarity), WardrobeCatalog.texture(item.get("icon", id)))
	body.add_child(row)
	entries[id] = row
	if WardrobeCatalog.owned(save, id):
		var look: Array = save.wardrobe if save.wardrobe[0] else WardrobeCatalog.collection_look(save)
		var worn: bool = id in look
		var next := WardrobeCatalog.select_item(look, id)
		var caption := "P_take_off" if worn else "P_wear"
		if worn and item.slot == 0:
			caption = "P_equipped"
		row.button(dispatch.bind("wardrobe", ",".join(next)), tr(caption)).disabled = worn and item.slot == 0
	elif WardrobeCatalog.chest_only(id):
		row.highlight(tr("W_chest_only"))
	elif id == "s51":
		row.highlight(tr("W_streak"))
	elif id in WardrobeCatalog.COSMIC:
		row.highlight(tr("W_cosmic"))
		for offer: Dictionary in store_offers():
			if offer.id == "cosmic_lord":
				row.button(dispatch.bind("purchase", offer.id), offer.price)
				return
		row.describe(tr("W_store_unavailable"))
	else:
		var purchase := id
		if id in WardrobeCatalog.ABYSS:
			purchase = "abyssal_lord"
			row.highlight(tr("W_abyss"))
		var cost := WardrobeCatalog.price(purchase)
		row.button(dispatch.bind("buy_skin", purchase), "%d GTP" % cost).disabled = save.gtp < cost or save.offlineReward != null


func _skin(skin: Dictionary) -> void:
	if WardrobeCatalog.DATA.data.items.has(skin.id):
		_modern(skin)
		return
	visible_defs.append(skin)
	var title := tr(SkinPerks.ACCESSORIES[skin.id]) if area == "accessories" else tr(skin.name)
	var row := entry(skin.id, title, "" if area == "accessories" else tr(skin.description))
	SkinPortrait.preview(row, skin.id if area == "skins" else save.equippedSkinId,
		skin.id if area == "outfits" else save.equippedCostumeId,
		skin.id if area == "accessories" else save.equippedAccessoryId)
	row.button(_choose_skin.bind(skin.id)).name = "Skin_" + skin.id
	# Use the full card width for the perk, especially on narrow phones.
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	row.add_child(stack)
	row.line.reparent(stack)
	skin_notes[skin.id] = text_line(stack, "", 14, PanelEntry.MINT)
	if area == "skins" and skin.id in save.ownedSkins and skin.unlock.type == "gtp" and not SkinPerks.grants(save, skin.id):
		var unlock := button(stack, tr("P_unlock_material") % skin.unlock.amount, dispatch.bind("buy_skin", skin.id))
		unlock.disabled = save.gtp < skin.unlock.amount


func _skin_profile(id: String) -> String:
	# Materials that came free with costumes only grant the appearance.
	if id in save.ownedSkins and not SkinPerks.grants(save, id):
		return ""
	return SkinPerks.for_skin(id)


func _choose_skin(id: String) -> void:
	if game.progress.skin_status(id) == "purchasable":
		dispatch("buy_skin", id)
	elif save.wardrobe[0] and ((game.progress.skin_status(id) == "equipped") != (id in save.wardrobe)):
		dispatch("wardrobe", ",".join(WardrobeCatalog.select_item(save.wardrobe, id)))
	elif game.act("equip", id):
		clear(true)
		build()
		refresh()


func _requirement(rule: Dictionary) -> String:
	match rule.type:
		"default": return tr("P_starter")
		"gtp": return "%d GTP" % rule.amount
		"flush": return tr("P_flush_req") % rule.count
		"daily": return tr("P_daily_req") % [save.dailyChallengesCompletedTotal, rule.count]
		"streak": return tr("P_streak_need") % rule.day
		"achievement":
			for award: Dictionary in data.ACHIEVEMENTS:
				if award.id == rule.achievementId:
					return tr(award.description)
		"milestone": return tr("P_flush_req") % rule.flushCount
		"world": return tr("P_visit_need") % find_name(data.WORLDS, rule.worldId)
		"collection": return tr("P_collection") + " %d%%" % rule.percent
		"event": return tr("P_win_need") % [find_name(data.EVENTS, rule.eventId), rule.count]
	return tr("P_locked")


func refresh() -> void:
	if wardrobe:
		wardrobe.refresh()
		return
	if tab == "achieve":
		var version := hash(save.achievements)
		if version != status_version:
			var current := _claimable()
			if ready_only and current != pending:
				clear(true)
				build()
			pending = current
			ready_button.text = tr("P_ready") % pending.size() + ("  ×" if ready_only else "")
			status_version = version
			var first := 0
			for item: Dictionary in visible_defs:
				_update_achievement(item)
				if item.id in pending:
					body.move_child(entries[item.id], first)
					first += 1
			for item: Dictionary in visible_defs:
				if item.id not in pending:
					body.move_child(entries[item.id], first)
					first += 1
		return
	if area == "worlds":
		var rooms := game.progress.rooms
		var version := hash([save.currentWorldId, save.unlockedWorlds, rooms.title_key("home_bathroom"), rooms.flush_count()])
		if status_version == version: return
		status_version = version
		var best := eco.income.world_bonus(save.unlockedWorlds)
		perk_badge.visible = best > 0 and not save.has("era")
		perk_badge.text = tr("MAP_room_bonus") % percent(best)
		for world: Dictionary in rooms.route:
			refresh_world(world)
		return
	var bonuses: PackedStringArray = []
	for source: String in ["tap", "idle", "offline", "event"]:
		var gain := SkinPerks.combined(save, source) - 1.0
		if gain > 0: bonuses.append(tr("P_gain_" + source) % percent(gain))
	perk_badge.text = " · ".join(bonuses)
	perk_badge.visible = not bonuses.is_empty()
	match area:
		"overview":
			var rooms := game.progress.rooms
			entries.plan.describe(tr(rooms.status().intro))
			entries.plan.highlight(tr("MAP_progress") % [rooms.parts(), rooms.completed()])
			var unlocked := [0, 0, 0, save.unlockedWorlds.size()]
			for id: String in save.ownedSkins:
				if data.MATERIAL_BY_SKIN.has(id): unlocked[COUNTS.find(_category(id))] += 1
			var totals := [data.COLLECTION_SKINS.size(), data.SKINS.size() - data.COLLECTION_SKINS.size() - SkinPerks.ACCESSORIES.size(),
				SkinPerks.ACCESSORIES.size(), data.WORLDS.size()]
			if save.has("era"):
				unlocked[3] = save.era.discovered.size()
				totals[3] = EraRules.ROUTE.data.size()
			for item: Dictionary in WardrobeCatalog.DATA.data.items.values():
				var slot := mini(2, item.slot)
				totals[slot] += 1
				if WardrobeCatalog.owned(save, item.id): unlocked[slot] += 1
			entries.skin.highlight(tr("P_collection") + " %d%%" % game.progress.collection_percent())
			for index: int in COUNTS.size():
				var row := entries[String(COUNTS[index])]
				row.highlight("%d / %d" % [unlocked[index], totals[index]])
				row.progress(float(unlocked[index]) / totals[index])
		"skins", "outfits", "accessories":
			var inventory := _inventory_hash()
			var version := hash([inventory, save.skinPerk, save.gtp, save.equippedSkinId, save.equippedCostumeId, save.equippedAccessoryId,
				save.dailyChallengesCompletedTotal, save.offlineReward != null])
			if status_version == version:
				return
			if skin_inventory != inventory:
				clear(true)
				build()
			status_version = version
			for skin: Dictionary in visible_defs:
				_update_skin(skin)


func _update_skin(skin: Dictionary) -> void:
	var status := game.progress.skin_status(skin.id)
	if save.wardrobe[0] and status in ["owned", "equipped"]:
		status = "equipped" if skin.id in save.wardrobe else "owned"
	var row := entries[String(skin.id)]
	var owned: bool = skin.id in save.ownedSkins
	var rarity := tr("P_rarity_" + skin.rarity)
	var profile := _skin_profile(skin.id)
	var appearance_only := owned and not SkinPerks.for_skin(skin.id).is_empty() and profile.is_empty()
	row.highlight(rarity if appearance_only else rarity + " · " + _requirement(skin.unlock))
	var note := skin_notes[String(skin.id)]
	note.text = _benefit(profile) if profile else tr("P_perk_cosmetic")
	note.add_theme_color_override("font_color", PanelEntry.MINT if profile else PanelEntry.MUTED)
	if appearance_only:
		note.text += " · " + _benefit(SkinPerks.for_skin(skin.id)) + " · " + _requirement(skin.unlock)
	if status == "equipped" and profile: note.text += " · " + tr("P_perk_equipped")
	if status == "purchasable" and save.gtp < skin.unlock.amount:
		row.highlight(tr("P_missing_gtp") % [skin.unlock.amount, skin.unlock.amount - save.gtp])
	if skin.id == "toilet_tycoon" and not owned: row.highlight(tr("P_tycoon_unlock"))
	if skin.id == "void_poop" and save.has("era"):
		row.highlight(rarity + " · " + tr("ERA_void_unlock") % skin.unlock.percent)
	row.action.disabled = true
	match status:
		"equipped":
			row.action.text = tr("P_take_off" if area != "skins" else "P_equipped")
			row.action.disabled = area == "skins" or save.offlineReward != null
		"owned":
			row.action.text = tr("P_wear" if area != "skins" else "P_equip")
			row.action.disabled = save.offlineReward != null
		"purchasable":
			row.action.text = tr("P_buy" if save.gtp >= skin.unlock.amount else "P_locked")
			row.action.disabled = save.gtp < skin.unlock.get("amount", 0)
		_: row.action.text = tr("P_locked")


func _update_achievement(item: Dictionary) -> void:
	var row := entries[String(item.id)]
	var state: Dictionary = save.achievements.get(item.id, {})
	var completed: bool = state.get("completed", false)
	var claimed: bool = state.get("claimed", false)
	var secret: bool = item.hidden and not completed and not state.get("discovered", false)
	row.heading.text = "???" if secret else tr(item.name)
	row.action.text = tr("P_claimed" if claimed else ("P_claim" if completed else "P_locked"))
	row.action.disabled = claimed or not completed
	if secret:
		row.describe(tr("P_secret") + " · %02d" % secret_numbers[item.id])
		return
	row.describe(tr(item.description) if item.hidden else tr("P_metric_" + item.metric))
	var amount := minf(state.get("progress", 0), item.target)
	row.progress(amount / item.target)
	row.highlight(tr("P_tier") % item.tier + " · %s / %s · +%d GTP" % [Big.of(amount).fmt(), Big.of(item.target).fmt(), GtpBalance.quote(save,item.rewardGtp)])
