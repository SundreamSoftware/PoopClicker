class_name EraRules
extends RefCounted
## A Flood advances the era within a single Flush transaction.
## IDs are permanent workbook numbers. The old chest ledger keeps its own indices.

const ROUTE: JSON = preload("res://data/balance/eras.json")
const GATES := [20, 45, 70, 91]
const END := [100, 100, 100, 100, 100]
const LATE_REWARDS := [125, 150, 175, 200, 225, 250]


static func chapter(s: Dictionary) -> int:
	return s.era.chapter


static func has_next_chapter(s: Dictionary) -> bool:
	return chapter(s) < END.size()


static func at_chapter_end(s: Dictionary) -> bool:
	return s.flushCount == END[chapter(s) - 1]


static func reachable_total(s: Dictionary) -> int:
	# Imports can have more lifetime Flushes than the current route implies.
	var total: int = s.era.total - s.flushCount
	for index: int in range(chapter(s) - 1, END.size()):
		total += END[index]
	return total


static func gates(s: Dictionary) -> Array:
	var limit: int = END[chapter(s) - 1]
	return GATES.filter(func(gate: int) -> bool: return gate <= limit)


static func floods(s: Dictionary) -> int:
	var count := 0
	for gate: int in GATES:
		if s.flushCount < gate: break
		count += 1
	return count


static func next_flood(s: Dictionary) -> int:
	for gate: int in gates(s):
		if s.flushCount < gate: return gate
	return END[chapter(s) - 1]


static func epoch_key(chapter_id: int, index: int) -> String:
	return "ERA_AGE_%d" % ((chapter_id - 1) * 5 + index + 1)


static func epoch_name(s: Dictionary) -> String:
	return epoch_key(chapter(s), floods(s))


static func room_name(s: Dictionary) -> String:
	return "ERA_ROOM_%02d" % int(s.era.current)


static func can_advance(s: Dictionary) -> bool:
	return s.flushCount < END[chapter(s) - 1] and s.offlineReward == null and s.dailyDumpState.activeRuntime == null


static func is_flood(s: Dictionary) -> bool:
	return s.flushCount + 1 in GATES and s.flushCount < END[chapter(s) - 1]


static func can_prestige(s: Dictionary) -> bool:
	return has_next_chapter(s) and at_chapter_end(s) and s.offlineReward == null and s.dailyDumpState.activeRuntime == null


static func available(s: Dictionary) -> Array:
	var result := []
	for room: Dictionary in ROUTE.data:
		if room.chapter == chapter(s) and room.flush <= s.flushCount:
			result.append(int(room.id))
	return result


static func _unlock(s: Dictionary) -> void:
	var e: Dictionary = s.era
	var unlocked := available(s)
	if unlocked != e.rooms:
		e.rooms = unlocked
		e.current = unlocked.back()
		for id: int in unlocked:
			if id not in e.discovered:
				e.discovered.append(id)


static func enable(s: Dictionary) -> void:
	if s.has("era"): return
	# Existing accounts may have completed several unrestricted v5 runs.
	# All pre-campaign cycles still migrate to R02. Only a second campaign
	# Prestige unlocks R03, regardless of an account's historic cycle count.
	var r := 2 if s.journey.cycles > 0 else 1
	var old_f := int(s.flushCount)
	var best := maxi(old_f, s.journey.bestFlush)
	var total := maxi(best, mini(9_000_000_000_000_000, int(s.journey.cycles) * 100 + old_f))
	s.journey.bestFlush = best
	s.flushCount = mini(END[r - 1], old_f)
	s.legacyFlushCount = 0
	s.schemaVersion = SaveSchema.ERA_VERSION
	s.era = {
		"chapter":r, "current":1, "rooms":[], "discovered":[], "generators":[],
		"total":total, "scientific":false, "rewards":[]
	}
	for id: String in s.generators:
		if s.generators[id] > 0: s.era.generators.append(id)
	for n: int in LATE_REWARDS:
		if n <= total: s.era.rewards.append(n)
	for room: Dictionary in ROUTE.data:
		if room.chapter < r or (room.get("legacy","") in s.unlockedWorlds and room.legacy != "home_bathroom"):
			s.era.discovered.append(int(room.id))
	_unlock(s)


static func _integer(x: Variant, low: int, high: int) -> bool:
	return (x is int or x is float) and x >= low and x <= high and x == floorf(x)


static func valid(s: Dictionary) -> bool:
	if not s.get("era") is Dictionary: return false
	var e: Dictionary = s.era
	if not _integer(e.get("chapter"), 1, END.size()): return false
	e.chapter = int(e.chapter)
	if (e.chapter == 1) != (s.journey.cycles == 0): return false
	if e.chapter > s.journey.cycles + 1: return false
	if not _integer(s.flushCount, 0, END[e.chapter - 1]): return false
	if not _integer(e.get("total"), (e.chapter - 1) * 100 + s.flushCount, 9_000_000_000_000_000): return false
	if not _integer(e.get("current"), 1, ROUTE.data.size()): return false
	e.total = int(e.total)
	e.current = int(e.current)
	if not e.get("scientific") is bool: return false
	for key: String in ["rooms","discovered","rewards","generators"]:
		if not e.get(key) is Array: return false
		var seen := {}
		for i: int in e[key].size():
			var v: Variant = e[key][i]
			if key == "generators":
				if not v is String or not _known_generator(v): return false
			else:
				if not _integer(v, 1, 250 if key == "rewards" else ROUTE.data.size()): return false
				v = int(v)
				if key == "rewards" and (v not in LATE_REWARDS or v > e.total): return false
				e[key][i] = v
			if seen.has(v): return false
			seen[v] = true
	if e.rooms != available(s) or e.current not in e.rooms: return false
	if e.chapter >= 3:
		for room: Dictionary in ROUTE.data:
			if room.chapter < e.chapter and int(room.id) not in e.discovered: return false
	for id: int in e.rooms:
		if id not in e.discovered: return false
	for id: String in s.generators:
		if s.generators[id] > 0 and id not in e.generators: return false
	return true


static func _known_generator(id: String) -> bool:
	for item: Dictionary in EraEconomy.catalog().GENERATORS:
		if item.id == id: return true
	return false


static func _clear(s: Dictionary, upgrades: bool) -> void:
	s.currentPP = Big.new().data()
	s.runPPEarned = Big.new().data()
	s.generators = {}
	s.claimedGeneratorMilestones = {}
	if upgrades:
		s.purchasedRunUpgrades = {}
		if s.buyMultiplierIndex == 4: s.buyMultiplierIndex = 0
	Expansion.reset_run_boosts(s)
	s.sessionTapCount = 0
	s.journey.runStart = s.totalPlayTimeMs
	s.journey.oldGoal = false


static func flush(s: Dictionary) -> bool:
	if not can_advance(s) or not Big.of(s.runPPEarned).gte(EraEconomy.requirement(s)): return false
	var flood := is_flood(s)
	s.flushCount += 1
	s.era.total += 1
	s.flushPower += 1.0
	s.journey.bestFlush = maxi(s.flushCount,s.journey.bestFlush)
	s.tutorialFlags.flush = true
	if s.flushCount >= 15 and int(s.flushCount) % 10 == 5: s.journey.bossDue = true
	_clear(s, flood)
	_unlock(s)
	for reward: Dictionary in EraEconomy.catalog().FLUSH_MILESTONES:
		if reward.flushCount != s.era.total: continue
		var skin: String = reward.get("unlockSkinId","")
		if skin != "" and skin not in s.ownedSkins: s.ownedSkins.append(skin)
		s.permanentProductionBonus = maxf(s.permanentProductionBonus, reward.get("permanentProductionBonus",0))
		if reward.get("unlockAutoBuy", false):
			s.autoBuyEarned = true
			s.autoBuyUnlocked = true
	_lifetime_reward(s)
	return true


static func _lifetime_reward(s: Dictionary) -> void:
	var n: int = s.era.total
	if n not in LATE_REWARDS or n in s.era.rewards: return
	s.era.rewards.append(n)
	var j: Dictionary = s.journey
	j.titles += 1
	match n:
		125:
			j.third = true
			j.offlineRanks = mini(2, j.offlineRanks + 1)
		150:
			j.extraSlot = true
			GtpBalance.add(s,100,"milestone",false)
		175:
			j.tapStyle = true
			j.fpRanks = mini(2, j.fpRanks + 1)
		200:
			GtpBalance.add(s,150,"milestone",false)
			if "void_poop" not in s.ownedSkins: s.ownedSkins.append("void_poop")
		250:
			j.frame = true
			GtpBalance.add(s,250,"milestone",false)


static func prestige(s: Dictionary) -> bool:
	if not can_prestige(s) or s.activeEvent != null: return false
	var j: Dictionary = s.journey
	var gp := floori(5.0 * (1.0 + .1 * j.pipes.get("harvest",0)))
	j.gp += gp
	j.gpTotal += gp
	j.cycles += 1
	j.respec = false
	j.bossDue = false
	j.bestFlush = maxi(j.bestFlush,s.flushCount)
	s.era.chapter += 1
	s.flushCount = 0
	s.flushPower = 0.0
	s.legacyFlushCount = 0
	_clear(s, true)
	_unlock(s)
	return true
