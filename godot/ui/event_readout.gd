extends Label
## Active objective and the corresponding result use one source of thresholds.

var _band: Dictionary = Progression.RULES.data.plumber
var _speed := -1.0
func _set_band(run: Dictionary) -> void:
	var rules: Dictionary = Progression.RULES.data.plumber
	var low: int = run.get("inspectionMin", rules.minCps)
	_band = {"minCps": low, "maxCps": low + rules.maxCps - rules.minCps, "ratio": rules.ratio}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 17)
	add_theme_color_override("font_color", GameStyle.MINT)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func update_event(run: Dictionary, now: int, cps: float) -> void:
	var show_meter: bool = run.get("type") == "plumber_inspection"
	var new_speed := cps if show_meter else -1.0
	if show_meter and run.inspectionMin != _band.minCps:
		_set_band(run)
		queue_redraw()
	if new_speed != _speed:
		_speed = new_speed
		queue_redraw()
	if run.is_empty():
		text = ""
		return
	var seconds := maxi(0, ceili((run.endsAt - run.get("fieldCoveredAt", now)) / 1000.0))
	match run.type:
		"golden_rain":
			var time := tr("GEV_TIME") % seconds if seconds > 0 else tr("GEV_TAIL")
			text = tr("GEV_RAIN") % [run.caughtCount, run.tapTarget, time]
		"golden_poop":
			text = tr("U_GOLD") % seconds
		"mega_clog":
			text = tr("U_CLOG") % [run.phase, run.taps, run.tapTarget, seconds]
		"plumber_inspection":
			text = tr("U_INSPECTION_SCORE") % [_band.minCps, _band.maxCps,
				floori(run.bandScore * 100), roundi(_band.ratio * 100), seconds]

func result(id: String, run: Dictionary, success: bool, gtp: int, pp: Big) -> String:
	var description := ""
	match id:
		"golden_poop":
			description = tr("U_GOLD_CAUGHT" if success else "U_GOLD_MISSED")
		"golden_rain":
			description = tr("U_RAIN_MISSED")
			if success:
				description = tr("U_RAIN_CAUGHT") % [run.caught, run.target]
			pp = pp.add(run.caughtPP)
		"mega_clog":
			description = tr("U_CLOG_CLEARED" if success else "U_CLOG_TIMEOUT") % [run.taps,run.target]
		"plumber_inspection":
			_set_band(run)
			description = tr("U_INSPECTION_PASSED" if success else "U_INSPECTION_FAILED") % [
				_band.minCps, _band.maxCps, floori(run.bandScore * 100), roundi(_band.ratio * 100)]
	if success and pp.gt(0):
		description += "  ·  +%s PP" % pp.fmt()
	if success and gtp > 0:
		description += "  ·  +%d GTP" % gtp
	match run.get("prize", ""):
		"key": description += "  ·  +" + tr("GEV_KEY")
		"regular": description += "  ·  +" + tr("P_regular")
		"timed0": description += "  ·  +" + tr("EX_timed") % 15
	return description

func _draw() -> void:
	if _speed < 0:
		return
	# Draw the inspection's live CPS marker just below the text. Keep the
	# numeric range and goal in the text so reading color is optional.
	var width := minf(224.0, size.x * 0.72)
	var origin := Vector2((size.x - width) * 0.5, size.y - 9.0)
	var step: float = width / (_band.maxCps * 2.0)
	var x := clampf(_speed * step, 0, width)
	draw_line(origin, origin + Vector2(width, 0), GameStyle.DARK, 8)
	draw_line(origin + Vector2(_band.minCps * step, 0), origin + Vector2(_band.maxCps * step, 0), GameStyle.MINT, 7)
	draw_circle(origin + Vector2(x, 0), 6.0, GameStyle.DARK)
	draw_circle(origin + Vector2(x, 0), 4.0, GameStyle.HONEY)
