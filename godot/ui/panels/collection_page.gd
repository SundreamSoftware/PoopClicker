class_name CollectionPage extends PanelPage

const SkinPortrait := preload("res://ui/skin_portrait.gd")
const FILTERS := ["all", "tapping", "pp", "cps", "flush", "generators", "golden", "clogs", "events", "collection", "hidden"]
const COUNTS := ["skins", "worlds", "events", "generators", "awards"]
var category := "all"
var area := "overview"
var legacy := false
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


func build() -> void:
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
	var collection_header := headline("collection")
	perk_badge = text_line(collection_header, "", 14, PanelEntry.MINT)
	perk_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	perk_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	segments(["overview", "skins", "perks", "worlds"], area, _select)
	match area:
		"overview":
			var plan := entry("plan", tr("MAP_focus"))
			plan.button(switch_to.bind("rooms"), tr("P_repairs"), &"Accent")
			button(body, tr("VAULT_collection"), switch_to.bind("decor"))
			var id: String = save.equippedSkinId
			var skin := entry("skin", find_name(data.SKINS, id), tr("P_equipped"))
			SkinPortrait.preview(skin, id)
			for title: String in COUNTS:
				entry(title, tr("P_" + title))
		"skins":
			_skin_list()
		"perks":
			text_line(body, tr("P_perk_hint"), 14, PanelEntry.MUTED)
			for profile: String in SkinPerks.PROFILES:
				var row := entry(profile, tr("P_perk_" + profile), _benefit(profile))
				row.detail.add_theme_color_override("font_color", PanelEntry.MINT)
				row.button(_choose_perk.bind(profile)).name = "Perk_" + profile
		"worlds":
			button(body, tr("MAP_focus"), switch_to.bind("rooms"), &"Accent")
			text_line(body, tr("MAP_chapter_info"), 14, PanelEntry.MUTED)
			for index: int in data.WORLDS.size():
				if index % 3 == 0:
					text_line(body, "", 16, PanelEntry.MINT).name = "Chapter%d" % (index / 3)
				world_card(data.WORLDS[index])


func _select(value: String) -> void:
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


func _skin_list() -> void:
	skin_inventory = hash([save.ownedSkins, save.skinMaterialPurchases, save.flushCount])
	var costumes: Array[Dictionary] = []
	for skin: Dictionary in data.SKINS:
		if skin.id not in data.P4_COLLECTION_SKIN_IDS and _matches_filter(skin.id):
			costumes.append(skin)
	var line := HBoxContainer.new()
	bar.add_child(line)
	var selector := OptionButton.new()
	selector.name = "SkinFilter"
	selector.accessibility_name = tr("P_skin_filter")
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
	if not costumes.is_empty():
		var caption := tr("P_less") if legacy else tr("P_costumes") % costumes.size()
		var toggle_costumes := button(line, caption, _toggle_legacy, &"Accent" if legacy else &"")
		toggle_costumes.name = "SkinCostumes"
		toggle_costumes.add_theme_font_size_override("font_size", 14)
	if legacy:
		for skin: Dictionary in costumes:
			_skin(skin)
	for skin: Dictionary in data.COLLECTION_SKINS:
		if _matches_filter(skin.id):
			_skin(skin)
	if visible_defs.is_empty():
		text_line(body, tr("P_skin_empty"), 15, PanelEntry.MUTED)


func _filter_skins(index: int) -> void:
	skin_filter = SkinPerks.PROFILES[index - 2] if index > 1 else ("owned" if index == 1 else "")
	if index > 0:
		legacy = true
	_select("skins")


func _toggle_legacy() -> void:
	legacy = not legacy
	_select("skins")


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


func _skin(skin: Dictionary) -> void:
	visible_defs.append(skin)
	var row := entry(skin.id, tr(skin.name), tr(skin.description))
	SkinPortrait.preview(row, skin.id)
	row.button(_choose_skin.bind(skin.id)).name = "Skin_" + skin.id
	# Use the full card width for the perk, especially on narrow phones.
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	row.add_child(stack)
	row.line.reparent(stack)
	skin_notes[skin.id] = text_line(stack, "", 14, PanelEntry.MINT)


func _skin_profile(id: String) -> String:
	# Materials that came free with costumes only grant the appearance.
	if id in save.ownedSkins and not SkinPerks.grants(save, id):
		return ""
	return SkinPerks.for_skin(id)


func _choose_perk(profile: String) -> void:
	if not SkinPerks.can_use(save, profile):
		skin_filter = profile
		legacy = true
		_select("skins")
		return
	dispatch("skin_perk", "" if save.skinPerk == profile else profile)


func _update_perk(profile: String) -> void:
	var row := entries[profile]
	var unlocked := SkinPerks.can_use(save, profile)
	var active: bool = save.skinPerk == profile
	row.action.disabled = unlocked and save.offlineReward != null
	row.action.text = tr("P_perk_off" if active else ("P_perk_on" if unlocked else "P_skins"))
	row.action.theme_type_variation = &"Accent" if active else (&"Primary" if unlocked else &"")
	if active:
		row.add_theme_stylebox_override("panel", GameStyle.box(Color("#163c42"), 14, 12, PanelEntry.MINT))
	else:
		row.remove_theme_stylebox_override("panel")
	for skin: Dictionary in data.SKINS:
		if SkinPerks.for_skin(skin.id) != profile:
			continue
		if unlocked and SkinPerks.grants(save, skin.id):
			row.highlight(tr("P_perk_source") % tr(skin.name), PanelEntry.HONEY)
			break
		if not unlocked and skin.unlock.type != "gtp":
			row.highlight(tr("P_perk_free") % tr(skin.name) + " · " + _requirement(skin.unlock), PanelEntry.MUTED)
			break


func _choose_skin(id: String) -> void:
	dispatch("buy_skin" if game.progress.skin_status(id) == "purchasable" else "equip", id)


func _requirement(rule: Dictionary) -> String:
	match rule.type:
		"default": return tr("P_starter")
		"gtp": return "%d GTP" % rule.amount
		"flush": return tr("P_flush_req") % rule.count
		"daily": return tr("P_daily_req") % [save.dailyChallengesCompletedTotal, rule.count]
		"streak": return tr("P_day") % rule.day
		"achievement":
			for award: Dictionary in data.ACHIEVEMENTS:
				if award.id == rule.achievementId:
					return tr(award.description)
		"milestone": return tr("P_flush_req") % rule.flushCount
		"world": return find_name(data.WORLDS, rule.worldId)
		"collection": return tr("P_collection") + " %d%%" % rule.percent
		"event": return find_name(data.EVENTS, rule.eventId) + " ×%d" % rule.count
	return tr("P_locked")


func refresh() -> void:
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
			for item: Dictionary in visible_defs:
				_update_achievement(item)
		return
	var active: String = save.skinPerk
	perk_badge.text = tr("P_perk_active") % tr("P_perk_" + active) if active else tr("P_perk_none")
	match area:
		"overview":
			var rooms := game.progress.rooms
			entries.plan.describe(tr(rooms.status().intro))
			entries.plan.highlight(tr("MAP_progress") % [rooms.parts(), rooms.completed()])
			var unlocked := [save.ownedSkins.size(), save.unlockedWorlds.size(), 0, 0, 0]
			for event: Dictionary in data.EVENTS:
				unlocked[2] += int(save.eventCompletions.get(event.id, 0) > 0)
			for value: int in save.generators.values():
				unlocked[3] += int(value > 0)
			for state: Dictionary in save.achievements.values():
				unlocked[4] += int(state.completed)
			var totals := [data.SKINS.size(), data.WORLDS.size(), data.EVENTS.size(), data.GENERATORS.size(), data.ACHIEVEMENTS.size()]
			entries.skin.highlight(tr("P_collection") + " %d%%" % game.progress.collection_percent())
			for index: int in COUNTS.size():
				var row := entries[String(COUNTS[index])]
				row.highlight("%d / %d" % [unlocked[index], totals[index]])
				row.progress(float(unlocked[index]) / totals[index])
		"worlds":
			var version := hash([save.currentWorldId, save.unlockedWorlds, save.campaign.progress, save.flushCount])
			if status_version == version: return
			status_version = version
			var trophies := 0
			for i: int in data.WORLDS.size():
				var world: Dictionary = data.WORLDS[i]
				var info := game.progress.rooms.status(world.id)
				trophies += int(info.complete)
				if i % 3 == 2:
					var title := body.get_node("Chapter%d" % (i / 3)) as Label
					title.text = tr("MAP_chapter") % [1 + i / 3, trophies]
					trophies = 0
				refresh_world(world, info)
		"skins", "perks":
			var inventory := hash([save.ownedSkins, save.skinMaterialPurchases, save.flushCount])
			var version := hash([inventory, save.skinPerk, save.gtp, save.equippedSkinId,
				save.dailyChallengesCompletedTotal, save.offlineReward != null])
			if status_version == version:
				return
			if area == "skins" and not skin_filter.is_empty() and skin_inventory != inventory:
				clear(true)
				build()
			status_version = version
			if area == "perks":
				for profile: String in SkinPerks.PROFILES:
					_update_perk(profile)
			else:
				for skin: Dictionary in visible_defs:
					_update_skin(skin)


func _update_skin(skin: Dictionary) -> void:
	var status := game.progress.skin_status(skin.id)
	var row := entries[String(skin.id)]
	var owned: bool = skin.id in save.ownedSkins
	var rarity := tr("P_rarity_" + skin.rarity)
	var profile := _skin_profile(skin.id)
	var appearance_only := owned and not SkinPerks.for_skin(skin.id).is_empty() and profile.is_empty()
	row.highlight(rarity if appearance_only else rarity + " · " + _requirement(skin.unlock))
	var note := skin_notes[String(skin.id)]
	note.text = _benefit(profile) if profile else tr("P_perk_cosmetic")
	note.add_theme_color_override("font_color", PanelEntry.MINT if profile else PanelEntry.MUTED)
	if profile and SkinPerks.can_use(save, profile):
		if not owned:
			note.text += " · " + tr("P_perk_duplicate")
		else:
			note.text += " · " + tr("P_perk_equipped" if profile == save.skinPerk else "P_perk_unlocked")
	row.action.disabled = true
	match status:
		"equipped": row.action.text = tr("P_equipped")
		"owned":
			row.action.text = tr("P_equip")
			row.action.disabled = false
		"purchasable":
			row.action.text = tr("P_buy")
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
