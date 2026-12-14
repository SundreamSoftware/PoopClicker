class_name NextGoals
extends RefCounted

var _save: Dictionary
var _catalog: Dictionary
var _economy: Economy
var _rooms: RoomCampaign

func _init(state: Dictionary, catalog: Dictionary, economy: Economy, rooms: RoomCampaign) -> void:
	_save = state
	_catalog = catalog
	_economy = economy
	_rooms = rooms

func _goal(kind: String, title: String, subtitle: String, ratio: float) -> Dictionary:
	return {"kind": kind, "title": tr(title), "subtitle": subtitle, "progress": minf(1, ratio)}

func _nearby(balance: Big) -> Dictionary:
	var near: Dictionary = {}
	for gen: Dictionary in _catalog.GENERATORS:
		var level: int = _save.generators.get(gen.id, 0)
		if level == 0 or gen.get("unlockFlushCount", 0) > _save.flushCount:
			continue
		var milestone := _economy.milestone(gen.id)
		if milestone.is_empty():
			continue
		var left: int = milestone.level - level
		if left > 8:
			continue
		var subtitle := tr("GOAL_GENERATOR") % [tr(gen.name), milestone.level, left, milestone.multiplier]
		near = _goal("milestone", "GOAL_MILESTONE", subtitle, float(level) / milestone.level)
		if left <= 5 or balance.gte(_economy.cost(gen.id)):
			break
	return near

func list(now: int) -> Array[Dictionary]:
	var goals: Array[Dictionary] = []
	var completed := 0
	var ready := 0
	for task: Dictionary in _save.dailyChallenges:
		if task.completed:
			completed += 1
			if not task.claimed:
				ready += 1
	if ready > 0:
		goals.append(_goal("claim", "GOAL_CLAIM", tr("GOAL_READY") % ready, 1))
	elif completed < _save.dailyChallenges.size():
		var total: int = _save.dailyChallenges.size()
		goals.append(_goal("daily", "GOAL_DAILY", "%d / %d" % [completed, total], float(completed) / total))
	var balance := Big.of(_save.currentPP)
	var nearby := _nearby(balance)
	if not nearby.is_empty():
		goals.append(nearby)
	var ratio := Big.of(_save.runPPEarned).div(_economy.flush_requirement()).num()
	if ratio > 0.35:
		var title := "GOAL_FLUSH_READY" if ratio >= 1 else "GOAL_FLUSH"
		var gain := Big.of(_economy.flush_preview(now).flushPowerGain).fmt()
		goals.append(_goal("flush", title, tr("GOAL_POWER") % gain, ratio))
	# A Flush can only open the next destination once local repairs qualify.
	var room := _rooms.status()
	if room.get("repaired", false) and not room.nextUnlocked and room.nextFlush == _save.flushCount + 1:
		var subtitle := tr("GOAL_WORLD_TARGET") % [tr(room.nextName), room.nextFlush]
		goals.append(_goal("world", "GOAL_WORLD", subtitle, ratio))
	if nearby.is_empty():
		for item: Dictionary in _catalog.UPGRADES:
			if _economy.unlocked(item.id) and _economy.level(item.id) < item.maxLevel:
				var progress := balance.div(_economy.cost(item.id)).num()
				goals.append(_goal("upgrade", "GOAL_UPGRADE", tr(item.name), progress))
				break
	if ratio >= 1:
		for row: Dictionary in _catalog.FLUSH_MILESTONES:
			if row.flushCount > _save.flushCount:
				var name := tr("MAP_coronation") if row.flushCount == 100 else tr(row.name)
				goals.append(_goal("flush", "GOAL_FLUSH_MILESTONE", name, float(_save.flushCount) / row.flushCount))
				break
	goals.resize(mini(3, goals.size()))
	return goals
