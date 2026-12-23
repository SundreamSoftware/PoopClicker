class_name RoomCampaign
extends RefCounted
## Flush milestones unlock rooms. Optional objectives grant parts, chests and trophies.

signal repaired(id: String, stars: int)
signal unlocked(id: String)

const RULES: JSON = preload("res://data/rooms.json")
const EMPTY := [0, 0, 0]
const BASIC := 2
const PERFECT := 3

var pending := false
var route: Array[Dictionary] = []
var _next: Dictionary[String, Dictionary] = {}
var _save: Dictionary
var _economy: Economy
var _worlds: Array
var _index: Dictionary[String, int] = {}
var _stars: Dictionary[String, int] = {}
var _progress: Dictionary
var _combo_limit := 0.0
var _first_sync := true


static func fresh() -> Dictionary:
	return {"progress": {}, "events": {}}


static func legacy(save: Dictionary) -> Dictionary:
	# Old clients granted worlds from Flush count alone. Restore any missing
	# entitlements before switching to the campaign and credit the route only
	# up to the furthest unlocked room. Optional trophies are still playable.
	var result := fresh()
	var worlds: Array = GameCatalog.load_data().WORLDS
	var last := 0
	for i: int in worlds.size():
		if worlds[i].id in save.unlockedWorlds:
			last = i
	for i: int in range(last + 1):
		var id: String = worlds[i].id
		if id not in save.unlockedWorlds:
			save.unlockedWorlds.append(id)
		if i < last:
			var goals: Array = RULES.data[id]
			result.progress[id] = [goals[0].target, goals[1].target, 0]
	return result


static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("progress") is Dictionary or not data.get("events") is Dictionary:
		return false
	for id: Variant in data.progress:
		var row: Variant = data.progress[id]
		if not RULES.data.has(id) or not row is Array or row.size() != PERFECT:
			return false
		for i: int in PERFECT:
			var value: Variant = row[i]
			var goal: Dictionary = RULES.data[id][i]
			if not (value is int or value is float) or not is_finite(value) or value < 0 or value > goal.target:
				return false
			if goal.metric not in ["idle_pp", "pps"] and floorf(value) != value:
				return false
			if goal.metric == "event_types" and value > 0 and not data.events.has(id):
				return false
	for id: Variant in data.events:
		var won: Variant = data.events[id]
		if not data.progress.has(id) or not won is Array:
			return false
		var goal_index := -1
		for i: int in PERFECT:
			if RULES.data[id][i].metric == "event_types":
				goal_index = i
		if goal_index < 0 or won.size() != data.progress[id][goal_index]:
			return false
		var seen := {}
		for event: Variant in won:
			if event not in ["golden_poop", "golden_rain", "mega_clog", "plumber_inspection"] or seen.has(event):
				return false
			seen[event] = true
	return true


func _init(state: Dictionary, catalog: Dictionary, economy: Economy) -> void:
	_save = state
	_economy = economy
	_worlds = catalog.WORLDS
	# Sort a separate route. The save and room objectives use the original catalog indices.
	route.assign(_worlds)
	route.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.unlockFlushCount < b.unlockFlushCount)
	for i: int in range(1, route.size()):
		_next[route[i - 1].id] = route[i]
	_progress = state.campaign.progress
	for i: int in _worlds.size():
		var id: String = _worlds[i].id
		_index[id] = i
		_stars[id] = _count(id)
	economy.progress.connect(_on_progress)


func _count(id: String) -> int:
	var row: Array = _progress.get(id, EMPTY)
	var count := 0
	for i: int in PERFECT:
		if row[i] >= RULES.data[id][i].target:
			count += 1
	return count


func objective_count(id: String) -> int:
	return _stars.get(id, 0)


func title_key(id: String) -> String:
	if not _index.has(id):
		return ""
	if id == "home_bathroom":
		if _stars[id] == PERFECT: return "U_HOME_EMERALD"
		if _stars[id] == BASIC: return "U_HOME_CLEAN"
	return _worlds[_index[id]].name


func parts() -> int:
	var total := 0
	for i: int in 11:
		if _stars[_worlds[i].id] >= BASIC:
			total += 1
	return total


func completed() -> int:
	return _earlier_trophies(_worlds.size())


func _earlier_trophies(until: int) -> int:
	var count := 0
	for i: int in until:
		if _stars[_worlds[i].id] == PERFECT:
			count += 1
	return count


func _built(id: String) -> bool:
	return id == "omni_throne" and _progress.get(id, EMPTY)[0] >= 11


func _repaired(id: String) -> bool:
	return _stars[id] >= BASIC and (id != "omni_throne" or _built(id))


func flush_count() -> int:
	# A breakthrough resets the run but never takes away an earned destination.
	return maxi(_save.flushCount, _save.journey.bestFlush)


func next_locked() -> Dictionary:
	for world: Dictionary in route:
		if world.id not in _save.unlockedWorlds:
			return world
	return {}


func crowned() -> bool:
	return flush_count() >= 100 and _repaired("omni_throne")


func _record(id: String, index: int, value: float) -> void:
	var target: float = RULES.data[id][index].target
	if minf(value, target) <= _progress.get(id, EMPTY)[index]:
		return
	if not _progress.has(id):
		_progress[id] = EMPTY.duplicate()
	_progress[id][index] = minf(value, target)
	if value >= target:
		pending = true


func _increment(metric: String, amount: float = 1.0) -> void:
	var id: String = _save.currentWorldId
	if id not in _save.unlockedWorlds:
		return
	for i: int in PERFECT:
		if RULES.data[id][i].metric == metric:
			_record(id, i, _progress.get(id, EMPTY)[i] + amount)
			return


func _on_progress(metric: String, amount: float) -> void:
	match metric:
		"generator_levels", "upgrades":
			pending = true
		"flush":
			_increment("flush")
			pending = true
		"idle_pp":
			if _save.currentWorldId == "quantum_bathroom":
				_increment("idle_pp", amount)
		"combo":
			if _save.currentWorldId == "space_loo" and _combo_limit > 0 and amount >= _combo_limit:
				_increment("full_combo")


func offline(amount: Big) -> void:
	_increment("idle_pp", amount.num())


func caught() -> void:
	if _save.activeEvent != null and _save.activeEvent.type == "golden_rain":
		_increment("rain_catch")


func resolved(event_id: String, success: bool) -> void:
	if not success:
		return
	_increment(event_id)
	var id: String = _save.currentWorldId
	for i: int in PERFECT:
		var goal: Dictionary = RULES.data[id][i]
		if goal.metric != "event_types":
			continue
		var won: Array = _save.campaign.events.get(id, [])
		if event_id not in won and won.size() < goal.target:
			won.append(event_id)
			_save.campaign.events[id] = won
			_record(id, i, won.size())


func _generators(level: int, limit: int) -> int:
	var count := 0
	var seen := 0
	for gen: String in _economy.income.generators:
		if _save.generators.get(gen, 0) >= level:
			count += 1
		seen += 1
		if seen >= limit:
			break
	return count


func _upgrades(idle: bool) -> int:
	var count := 0
	for id: String in _economy.income.upgrades:
		if not idle or _economy.income.upgrades[id].category == "idle":
			count += _save.purchasedRunUpgrades.get(id, 0)
	return count


func _sample(id: String, now: int) -> void:
	for i: int in PERFECT:
		var goal: Dictionary = RULES.data[id][i]
		if _progress.get(id, EMPTY)[i] >= goal.target:
			continue
		match goal.metric:
			"level":
				_record(id, i, _economy.level(goal.id))
			"generators":
				_record(id, i, _generators(goal.get("level", 1), _economy.income.generators.size()))
			"lineup":
				_record(id, i, _generators(1, goal.target))
			"upgrades", "idle_upgrades":
				_record(id, i, _upgrades(goal.metric == "idle_upgrades"))
			"pps":
				_record(id, i, _economy.production(now).pps.num())
			"full_combo":
				_combo_limit = _economy.production(now).comboMax


func _can_place(id: String, index: int) -> bool:
	var goal: Dictionary = RULES.data[id][index]
	var have: int = _progress.get(id, EMPTY)[index]
	return id == _save.currentWorldId and id in _save.unlockedWorlds and have < goal.target and (
			not goal.get("parts", false) or parts() > have)


func place(id: String) -> bool:
	if not _index.has(id):
		return false
	for i: int in PERFECT:
		if RULES.data[id][i].metric == "placement" and _can_place(id, i):
			_increment("placement")
			return true
	return false


func sync(now: int) -> bool:
	var current: String = _save.currentWorldId
	if current in _save.unlockedWorlds:
		_sample(current, now)
	var changed := false
	var flushes := flush_count()
	for world: Dictionary in route:
		if world.unlockFlushCount > flushes:
			break
		if world.id not in _save.unlockedWorlds:
			_save.unlockedWorlds.append(world.id)
			unlocked.emit(world.id)
			changed = true
	# Existing saves keep their destinations and reward history even below the new gates.
	for index: int in _worlds.size():
		var id: String = _worlds[index].id
		if id not in _save.unlockedWorlds:
			continue
		if id == current or _progress.has(id):
			for i: int in PERFECT:
				var goal: Dictionary = RULES.data[id][i]
				match goal.metric:
					"prior_trophies":
						_record(id, i, _earlier_trophies(index))
					"specified_tasks":
						_record(id, i, _stars[goal.id])
		var stars := _count(id)
		var improved := stars > _stars[id]
		_stars[id] = stars
		if _repaired(id) and (improved or _first_sync):
			ChestInventory.grant(_save, index, stars)
			if improved:
				repaired.emit(id, stars)
				changed = true
	_first_sync = false
	pending = false
	return changed


func _missing_trophy(until: int) -> String:
	for i: int in until:
		var id: String = _worlds[i].id
		if _stars[id] < PERFECT:
			return id
	return ""


## Return a useful shop anchor without transacting. Prefer a level the player
## can afford now, then the shortest remaining climb, then the cheaper item.
func suggest_item(index: int) -> String:
	var id: String = _save.currentWorldId
	if index < 0 or index >= PERFECT or id not in _save.unlockedWorlds:
		return ""
	var goal: Dictionary = RULES.data[id][index]
	if _progress.get(id, EMPTY)[index] >= goal.target:
		return ""
	if goal.metric == "level":
		return goal.id if _economy.unlocked(goal.id) else ""
	if goal.metric not in ["lineup", "generators"]:
		return ""
	var balance := Big.of(_save.currentPP)
	var best := ""
	var best_level := -1
	var cheapest := Big.new()
	var affordable := false
	var seen := 0
	for gen: String in _economy.income.generators:
		seen += 1
		if goal.metric == "lineup" and seen > goal.target:
			break
		var level := _economy.level(gen)
		if level >= goal.get("level", 1) or not _economy.unlocked(gen):
			continue
		var price := _economy.cost(gen)
		var enough := balance.gte(price)
		if affordable and not enough:
			continue
		if affordable == enough and (level < best_level or (level == best_level and price.gte(cheapest))):
			continue
		best = gen
		best_level = level
		cheapest = price
		affordable = enough
	return best


func status(world_id: String = "") -> Dictionary:
	var id: String = _save.currentWorldId if world_id.is_empty() else world_id
	if not _index.has(id):
		return {}
	var index: int = _index[id]
	var prefix := "ROOM_%02d_" % (index + 1)
	var next: Dictionary = _next.get(id, {})
	var can_place := false
	var goals: Array[Dictionary] = []
	for i: int in PERFECT:
		var goal: Dictionary = RULES.data[id][i]
		var value: float = _progress.get(id, EMPTY)[i]
		var dest: String = goal.get("id", "")
		if goal.action == "room_place":
			dest = id
			can_place = _can_place(id, i)
		elif goal.metric == "prior_trophies":
			dest = _missing_trophy(index)
		goals.append({
			"label": prefix + str(i + 1), "current": floori(value), "target": int(goal.target),
			"done": value >= goal.target, "action": goal.action, "id": dest,
		})
	return {
		"id": id, "title": title_key(id), "intro": prefix + "INTRO",
		"part": prefix + "PART", "trophy": prefix + "TROPHY",
		"goals": goals, "count": _stars[id], "repaired": _repaired(id), "built": _built(id),
		"complete": _stars[id] == PERFECT, "canPlace": can_place,
		"unlocked": id in _save.unlockedWorlds, "hasPart": index < 11,
		"nextId": next.get("id", ""), "nextName": next.get("name", ""),
		"nextFlush": int(next.get("unlockFlushCount", 0)),
		"nextUnlocked": next.get("id", "") in _save.unlockedWorlds,
	}
