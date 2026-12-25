class_name Expansion
extends RefCounted
## Versioned overlay. data/catalog.json remains reproducible from the archived client.
const RULES: JSON = preload("res://data/balance/expansion.json")
const MAX_JOURNEY_COUNTER := 9_000_000_000_000_000
const DAY := 86_400_000
const BLOCK := 28_800_000
const HELPERS := ["finger","magnet","collector","engineer","bot","luck"]
const BRANCHES := ["pressure","discount","harvest","start"]
const STOCK_SLOTS := [
	"skip0","skip1","skip2","skip3","skip4","timed0","timed1","timed2",
	"tap0","tap1","tap2","production0","production1","production2"
]
const DOUBLE_TAP := "double_tap"
const DOUBLE_PRODUCTION := "double_production"
const STOCK_LABELS := {"tap": DOUBLE_TAP, "production": DOUBLE_PRODUCTION}

static func configure(c: Dictionary) -> void:
	var r: Dictionary = RULES.data
	c.QUALITY.merge({"critChainChanceCap":0.35,"critChainCap":2,"additive":true},true)
	c.ECONOMY.autoBuyGtpCost = r.autoCosts[0]
	c.ECONOMY.flushPowerSoftCapFactor = r.postCap / c.ECONOMY.flushPowerProductionBonus
	c.FLUSH_MILESTONES[0].name = "EX_warm"
	c.FLUSH_MILESTONES[0].description = "EX_warm_info"
	c.FLUSH_MILESTONES[0].erase("unlockRoyalFlush")
	c.FLUSH_MILESTONES[3].unlockRoyalFlush = true
	for f: int in [125,150,175,200,225,250]:
		c.FLUSH_MILESTONES.append({"id":"late_%d"%f,"flushCount":f,"name":"EX_m%d"%f,"description":"EX_m%d"%f})
	for w: Dictionary in r.worlds:
		c.WORLDS.append(w.duplicate())
		c.BACKDROPS[w.id] = c.BACKDROPS[w.backdrop]
	# Keep catalog positions stable for vault stars, translations and album pages.
	for world: Dictionary in c.WORLDS:
		world.unlockFlushCount = int(r.roomFlushes[world.id])
	for g: Dictionary in r.generators:
		var row := g.duplicate()
		row.milestones = c.GENERATORS[0].milestones.duplicate(true)
		c.GENERATORS.append(row)
	for g: Dictionary in c.GENERATORS:
		g.milestones.append_array([{"level":2000,"productionMultiplier":10},{"level":5000,"productionMultiplier":25}])
	c.UPGRADES.append_array(r.upgrades)
	for u: Dictionary in c.UPGRADES:
		if u.effectType == "tap_from_pps":
			u.baseCost = 18000
			u.effectValue = 0.01
			u.maxLevel = 5
		if u.baseCost >= 1e22: u.baseCost *= 0.25
	c.ROYAL_FLUSH_NODES.append_array(r.nodes.duplicate(true))
	for n: Dictionary in c.ROYAL_FLUSH_NODES:
		n.costGrowth = 1.35
		n.baseCost = r.royalPrices[n.id]
		n.unlockFlushCount = maxi(10,n.unlockFlushCount)
	c.IAP_PRODUCTS.append_array(r.offers)
	for metric: String in r.badges:
		for i: int in 5:
			var id := "ex_%s_%d" % [metric,i]
			c.ACHIEVEMENTS.append({"id":id,"name":id,"description":id+"_info","category":"progression",
				"hidden":false,"metric":metric,"target":r.badges[metric][i],"tier":i+1,"rewardGtp":25,"icon":"tap"})

static func fresh(now: int) -> Dictionary:
	return {
		"created":now,"oldGoal":false,"auto":0,"queue":[],"starter":0,"noAdsUntil":0,"starterBoost":0,
		"first":{},"extras":{},"paidPass":0,"runStart":0,"bossDue":false,"bosses":0,
		"cycles":0,"gp":0,"gpTotal":0,"pipes":{},"offlineRanks":0,"fpRanks":0,
		"respec":false,"fragments":0,"helpers":{},"team":[],"perks":{},"cards":[],"contracts":0,
		"block":0,"tasks":[],"claimed":[],"season":0,"xp":0,"freeTier":0,"paidTier":0,
		"event":0,"tokens":0,"eventSpent":0,"eventClaims":0,"eventSkin":false,
		"day":0,"limits":{},"short":0,"shortTaps":0,"shortWon":false,"dailyWon":false,
		"longWon":0,"adAt":0,"boostUntil":0,"dailyChest":0,
		"tapStyle":false,"frame":false,"titles":0,"extraSlot":false,"third":false,
		"flows":{},"freeGtp":0,"lastAd":0,"dailyContracts":0,"previewTier":"","previewRoll":0,
		"previewVersion":ChestDrops.VERSION,
		"stock":{},"bestFlush":0,"passBoosts":0,"eventScore":0,"lastTime":0
	}

static func valid(value: Variant) -> bool:
	var schema := fresh(0)
	schema.erase("stock") # Optional for pre-inventory v5 saves.
	schema.erase("previewVersion") # Existing v5 previews used the archived catalog.
	if not value is Dictionary or not value.has_all(schema.keys()): return false
	var j: Dictionary = value
	var version: Variant = j.get("previewVersion", ChestDrops.VERSION)
	if not (version is int or version is float) or version != ChestDrops.VERSION: return false
	var stock: Variant = j.get("stock", {})
	if not stock is Dictionary: return false
	for slot: Variant in stock:
		if slot not in STOCK_SLOTS: return false
		var units: Variant = stock[slot]
		if not (units is int or units is float) or not is_finite(units) or units < 0 or units > 9007199254740991 or floorf(units) != units: return false
	for key: String in schema:
		if schema[key] is int:
			var number: Variant = j[key]
			if not (number is int or number is float) or not is_finite(number) or number < 0 or number > MAX_JOURNEY_COUNTER or floorf(number) != number: return false
	for key: String in ["queue","team","cards","tasks","claimed"]:
		if not j[key] is Array: return false
	for key: String in ["extras","first","helpers","perks","limits","flows","pipes"]:
		if not j[key] is Dictionary: return false
		for id: Variant in j[key]:
			if not id is String: return false
			var x: Variant = j[key][id]
			if key == "first":
				if not x is bool: return false
				continue
			if not (x is int or x is float) or not is_finite(x) or x < 0 or x > MAX_JOURNEY_COUNTER or floorf(x) != x: return false
			if key in ["helpers","pipes","perks"] and x > 5: return false
			if key == "helpers" and id not in HELPERS: return false
			if key == "pipes" and id not in BRANCHES: return false
			if key == "perks" and id not in SkinPerks.PROFILES: return false
	for key: String in ["team","queue","cards","claimed"]:
		var seen := {}
		for id: Variant in j[key]:
			if not id is String or seen.has(id): return false
			if key == "team" and (id not in HELPERS or not j.helpers.has(id)): return false
			if key == "cards" and (not id.is_valid_int() or str(int(id)) != id or int(id) < 0 or int(id)>=36): return false
			seen[id] = true
	if j.team.size()>3 or j.queue.size()>5 or j.tasks.size()>8: return false
	for x: Variant in j.tasks:
		if not (x is int or x is float) or not is_finite(x) or x < 0: return false
	for key: String in ["auto","gp","gpTotal","offlineRanks","fpRanks","paidTier","freeTier","cycles","tokens"]:
		if not (j[key] is float or j[key] is int): return false
	return j.auto <= 2 and j.gp <= j.gpTotal and j.offlineRanks <= 2 and j.fpRanks <= 2 and j.freeTier <= 30 and j.paidTier <= 30

## Inventory boosts, like the existing timed stock, run across resets.
## Other effects (daily tasks, chests, etc.) still expire with the run.
static func reset_run_boosts(s: Dictionary) -> void:
	s.activeBoosts = s.activeBoosts.filter(func(boost: Dictionary) -> bool:
		return boost.get("label") in [DOUBLE_TAP, DOUBLE_PRODUCTION])

## A Starter Pack can arrive asynchronously while one or both independent
## boosts are running. Preserve their remaining durations, including on refund
## and when applying the local Play entitlement to an imported save.
static func set_starter_boost(s: Dictionary, now: int, deadline: int) -> void:
	var previous := maxi(now, s.journey.starterBoost)
	s.journey.starterBoost = deadline
	var delta := maxi(now, deadline) - previous
	if delta == 0: return
	for boost: Dictionary in s.activeBoosts:
		if boost.expiresAt > previous and boost.get("label") in [DOUBLE_TAP, DOUBLE_PRODUCTION]:
			boost.expiresAt += delta

static func stock_paused(s: Dictionary, boost: Dictionary, now: int) -> bool:
	return now < s.journey.starterBoost and boost.get("label") in [DOUBLE_TAP, DOUBLE_PRODUCTION]

static func helper(s: Dictionary, id: String) -> int:
	return s.journey.helpers.get(id,0) if id in s.journey.team else 0

static func premium(s: Dictionary) -> bool:
	return "plumber_premium" in s.ownedIapProducts or "mega_bundle" in s.ownedIapProducts

static func paid_auto(s: Dictionary) -> int:
	for id: String in ["convenience_pack","mega_bundle","auto_buy_2"]:
		if id in s.ownedIapProducts: return 2
	return int("auto_buy_1" in s.ownedIapProducts)

static func auto_level(s: Dictionary) -> int:
	return maxi(s.journey.auto,paid_auto(s))

static func pages(j: Dictionary) -> int:
	var total := 0
	for i: int in 12:
		if j.cards.has(str(i*3)) and j.cards.has(str(i*3+1)) and j.cards.has(str(i*3+2)): total += 1
	return total

static func pace(run: int) -> float:
	var points: Array = RULES.data.pace
	for i: int in range(1,points.size()):
		var a: Array = points[i-1]
		var b: Array = points[i]
		if run <= b[0]:
			return lerpf(a[1],b[1],clampf(float(run-a[0])/(b[0]-a[0]),0,1))
	return points.back()[1]

static func rate(s: Dictionary, now: int) -> float:
	var j: Dictionary = s.journey
	# Campaign FP, Flood and Prestige replace the old hidden F-dependent pace.
	var pace_factor := 1.0 if s.has("era") else pace(s.flushCount+1)
	var factor: float = pace_factor * (1.0+0.02*j.gpTotal) * (1.0+0.10*j.pipes.get("pressure",0))
	if j.cards.size() >= 3: factor *= 1.0 + 0.02*pages(j)
	if not s.has("era") and s.flushCount == 0: factor *= RULES.data.firstRun
	if now < maxi(j.starterBoost,j.boostUntil): factor *= 2
	if s.generators.has("siphon"): factor *= 1 + .01*s.generators.size()
	if s.generators.has("turbine"): factor *= 1 + .02*EraEconomy.room_count(s)
	if s.generators.has("conduit"): factor *= 1 + .01*s.purchasedRunUpgrades.size()
	if s.generators.has("aqueduct"): factor *= 1 + .05*j.cycles
	return factor

static func discount(s: Dictionary) -> float:
	return 1.0 - 0.03 * s.journey.pipes.get("discount",0) - 0.02*helper(s,"engineer")

static func efficiency(s: Dictionary, now: int) -> float:
	if premium(s) or s.journey.paidPass == floori(now / (DAY * RULES.data.seasonDays)) + 1: return 1.0
	return minf(1.0,minf(RULES.data.offlineCeiling,RULES.data.offlineBase + .05*s.royalFlushLevels.get("rf_yield",0))
			+ .1*s.journey.offlineRanks + .01*helper(s,"collector"))
