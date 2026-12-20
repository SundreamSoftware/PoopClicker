class_name MenuPage extends PanelPage
## Routes only. All controls that change state belong to the owning game page.

func build() -> void:
	headline(tab)
	match tab:
		"rewards":
			_link("daily", "V_tasks", "V_task_detail")
			_link("rooms", "MAP_focus", "P_repairs", "res://assets/P4_misc/regular_chest.png")
			_link("achieve", "P_awards", "V_award_detail")
			_link("flush", "U_flush", "", "res://assets/P1_ui/currency/icon_flush_power.svg")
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
	var open := item.button(switch_to.bind(destination), "›", &"")
	open.add_theme_font_size_override("font_size", 22)
	open.accessibility_name = tr(title)
	open.custom_minimum_size.x = 44
	# Let the Button own press/cancel semantics during a scroll gesture.
	item.mouse_filter = MOUSE_FILTER_IGNORE
	var hit := button(item, "", switch_to.bind(destination))
	hit.flat = true
	hit.accessibility_name = tr(title)
	hit.focus_mode = FOCUS_NONE
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())


func refresh() -> void:
	if tab == "rewards":
		entries.flush.visible = game.flush_visible()
		entries.flush.describe(tr("V_flushes") % [save.flushCount, Big.of(save.flushPower).fmt()])
