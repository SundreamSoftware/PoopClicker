class_name MenuPage extends PanelPage
## Routes only. All controls that change state belong to the owning game page.

func build() -> void:
	headline(tab)
	match tab:
		"rewards":
			_link("daily", "V_tasks", "V_task_detail")
			_link("rooms", "P_worlds" if save.has("era") else "MAP_focus", "" if save.has("era") else "P_repairs", "res://assets/P4_misc/regular_chest.png")
			_link("achieve", "P_awards", "V_award_detail")
			_link("flush", "P_era" if save.has("era") else "U_flush", "", "res://assets/P1_ui/currency/icon_flush_power.svg")
		"more":
			_link("settings", "P_settings", "V_settings_detail")
			_link("stats", "P_stats", "V_stats_detail")
		"preferences":
			for key: String in ["display","audio","privacy","save","about"]:
				_link(key, "V_" + key, "V_" + key + "_detail")


func _link(route: String, title: String, hint: String, art: String = "") -> void:
	var image := GameCatalog.texture(art) if art else MenuArt.icon(route)
	var item := PanelEntry.new(tr(title), tr(hint) if hint else "", image)
	body.add_child(item)
	entries[route] = item
	var destination := "preferences" if route == "settings" else route
	link_row(item, switch_to.bind(destination))


func refresh() -> void:
	if tab == "rewards":
		entries.flush.visible = game.flush_visible()
		entries.flush.describe(tr("V_flushes") % [save.flushCount, Big.of(save.flushPower).fmt()])
		if save.has("era"):
			entries.rooms.describe(tr(EraRules.room_name(save)))
			entries.flush.describe("R%02d   ·   F%d   ·   %s FP" % [EraRules.chapter(save), save.flushCount, Big.of(save.flushPower).fmt()])
