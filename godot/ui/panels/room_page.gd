class_name RoomPage
extends PanelPage
## Fixed objective slots keep the focused task under the pointer on refresh.

const Decor := preload("res://ui/room_decor.gd")
var room_id := ""
var seen: Array = []
var tally: Label
var switcher: Button
var art: Decor.Ornament
var position_label: Label


func build() -> void:
	room_id = save.currentWorldId
	seen.clear()
	var current := game.progress.rooms.status()
	var heading := headline("repairs")
	button(heading, tr("MAP_focus" if save.has("era") else "MAP_map"), switch_to.bind("worlds"))
	position_label = text_line(bar, "", 14, PanelEntry.HONEY)
	var intro := entry("intro", tr(current.title), tr(current.intro))
	art = Decor.preview(room_id, 64)
	intro.line.add_child(art)
	intro.line.move_child(art, 0)
	tally = text_line(body, tr("MAP_guide"), 14, PanelEntry.MUTED)
	for i: int in 3:
		var task: Dictionary = current.goals[i]
		var row := entry("task%d" % i, tr(task.label))
		row.button(_follow.bind(i))
	entry("next", "").button(_continue)
	var item := entry("trophy", tr(current.trophy))
	if RoomVariants.OPTIONS.has(room_id):
		switcher = item.button(dispatch.bind("room_variant", room_id))
	else:
		switcher = null
	button(body, tr("VAULT_collection"), switch_to.bind("chests"), &"Accent")
	button(body, tr("U_play"), switch_to.bind("play"))


func _follow(i: int) -> void:
	var task: Dictionary = game.progress.rooms.status().goals[i]
	if task.done:
		return
	match task.action:
		"room_place": dispatch("room_place", room_id)
		"world":
			if task.id.is_empty(): switch_to("worlds")
			else: dispatch("world", task.id)
		"buy": switch_to("item/" + str(task.id))
		"shop":
			var next_item := game.progress.rooms.suggest_item(i)
			switch_to("shop" if next_item.is_empty() else "item/" + next_item)
		_: switch_to(task.action)


func _continue() -> void:
	var here := game.progress.rooms.status()
	if here.nextUnlocked and not here.nextId.is_empty():
		dispatch("world", here.nextId)
	else:
		switch_to("flush")


func refresh() -> void:
	if room_id != save.currentWorldId:
		clear()
		build()
	var rooms := game.progress.rooms
	var here := rooms.status()
	var stamp := [game.flush_visible(), here, rooms.flush_count(), save.roomVariants.get(room_id, 0), rooms.parts(), rooms.completed(), rooms.crowned()]
	if seen == stamp: return
	seen = stamp.duplicate(true)
	position_label.text = tr("MAP_progress") % [rooms.parts(), rooms.completed()]
	entries.intro.heading.text = tr(here.title)
	entries.intro.highlight(tr("MAP_repairs") % here.count, PanelEntry.MINT)
	entries.intro.progress(here.count / 3.0)
	var last: bool = here.nextId.is_empty()
	tally.text = tr("MAP_final_guide" if last else ("MAP_guide" if here.hasPart else "MAP_bonus_guide"))
	for i: int in 3:
		var task: Dictionary = here.goals[i]
		var row := entries["task%d" % i]
		var color := PanelEntry.MINT if task.done else PanelEntry.HONEY
		row.highlight("%s / %s" % [Big.of(task.current).fmt(), Big.of(task.target).fmt()], color)
		row.progress(float(task.current) / maxf(1.0, task.target))
		row.action.visible = (task.action != "flush" or game.flush_visible()) and (task.action != "upgrades" or game.progress.journey.reached(1))
		row.action.disabled = task.done or (task.action == "room_place" and not here.canPlace)
		var label: String = {
			"buy": "U_shop", "shop": "U_shop", "world": "MAP_focus" if save.has("era") else "MAP_map", "flush": "U_flush",
			"play": "U_play", "room_place": "MAP_place", "upgrades": "P_upgrades",
		}.get(task.action, "U_play")
		if task.action == "room_place" and room_id in ["chrono_chamber", "cloud_restroom"]:
			label = "MAP_light"
		row.action.text = tr("P_complete" if task.done else label)
		row.action.theme_type_variation = &"" if row.action.disabled else &"Primary"
	var onward := entries.next
	onward.heading.text = tr("MAP_coronation") if last else tr(here.nextName)
	var needed: int = 100 if last else here.nextFlush
	var ready: bool = rooms.crowned() if last else here.nextUnlocked
	if ready:
		onward.describe(tr("MAP_ready"))
	elif last and rooms.flush_count() >= needed:
		onward.describe(tr("MAP_need"))
	else:
		onward.describe(tr("MAP_after") % [rooms.flush_count(), needed])
	var reward := tr("MAP_part" if here.repaired else "MAP_earn") % tr(here.part)
	onward.highlight(reward if here.hasPart or last else tr("MAP_bonus_chest"), PanelEntry.MINT if here.repaired else PanelEntry.HONEY)
	onward.action.visible = (not last and ready) or (not ready and rooms.flush_count() < needed and game.flush_visible())
	onward.action.text = tr("P_enter" if ready else "U_flush")
	entries.trophy.describe(tr("MAP_kept" if here.complete else "MAP_master"))
	if switcher:
		var selected := int(save.roomVariants.get(room_id, 0)) if here.complete else 0
		art.preview_item(room_id, selected)
		if here.complete:
			entries.trophy.describe(tr(RoomVariants.OPTIONS[room_id][selected]))
		switcher.visible = here.complete
		switcher.text = tr(RoomVariants.OPTIONS[room_id][1 - selected])
		switcher.tooltip_text = tr("MAP_change")
