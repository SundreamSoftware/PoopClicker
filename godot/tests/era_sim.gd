extends SceneTree
## Seeded campaign replay. Usage from godot/
## godot --headless --script tests/era_sim.gd -- free 4 600 42
## Each ten-second turn includes six seconds of tapping, four spent shopping.
const START := 1797249600000
const UPGRADES := [
	"night_light_loo","auto_flush_firmware","reinforced_toilet_seat",
	"run_pump","advanced_bathroom_physics","run_tiles","eternal_combo",
	"more_fiber","premium_fiber","lucky_seat","crit_plunger"
]
var state := SaveSchema.fresh(START)
var data := EraEconomy.catalog()
var economy: Economy
var clock := START
var active := 0
var session := 600
var cps := 4
var first := {}
var round_start := 0
var first_buy := -1
var slowest_buy := 0
var session_end := 0
var mode := "free"
var seed_value := 42
var estimate := false
var half_target: Big
var recovered := -1
var purchases := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: mode = args[0]
	if args.size() > 1: cps = int(args[1])
	if args.size() > 2: session = int(args[2])
	if args.size() > 3: seed_value = int(args[3])
	estimate = "estimate" in args
	if mode not in ["free","tap","production","both"] or cps not in [1,4,10] or session < 10 or session % 10 or session > 28800:
		quit(1)
		return
	EraRules.enable(state)
	if "baseline" in args:
		# Follow the full route with the price book from R02 F90.
		# Remove only the new chapter generators, retaining all other effects.
		data = data.duplicate(true)
		data.GENERATORS = data.GENERATORS.filter(func(g: Dictionary) -> bool:
			return g.get("chapter", 1) == 1 or (g.chapter == 2 and g.unlockFlushCount < 91))
	if "milestone25" in args:
		data = data.duplicate(true)
		for generator: Dictionary in data.GENERATORS:
			generator.milestones = []
			for level: int in range(25, 5001, 25):
				generator.milestones.append({"level":level, "productionMultiplier":2})
	_bonus()
	economy = Economy.new(state,data)
	economy.rng.seed = seed_value
	session_end = session
	print("chapter,flush,active_s,elapsed_s,attempt_s,first_buy_s,request,pps,recovered_s")
	while active < 300000:
		if state.era.chapter == EraRules.END.size() and state.flushCount == EraRules.END.back():
			print("PURCHASES ", JSON.stringify(purchases))
			print("DONE ", mode, " ", cps, " ", session, " ", seed_value, " max_first_buy_s=",slowest_buy, " ", JSON.stringify(first))
			quit()
			return
		var goal := economy.flush_requirement()
		if Big.of(state.runPPEarned).gte(goal):
			var pps: Big = economy.production(clock).pps
			if not economy.flush(clock):
				quit(1)
				return
			print("%d,%d,%d,%d,%d,%d,%s,%s,%d" % [state.era.chapter, state.flushCount, active, (clock-START)/1000, active-round_start, first_buy, goal.fmt(), pps.fmt(), recovered])
			half_target = pps.mul(.5) if int(state.flushCount) in EraRules.GATES else null
			recovered = -1
			if EraRules.can_prestige(state):
				if not EraRules.prestige(state):
					quit(1)
					return
			_bonus()
			round_start = active
			first_buy = -1
			continue
		if active >= session_end:
			clock += (28800-session)*1000
			session_end += session
			economy.combo = 0.0
			OfflineRewards.stage(state,clock,economy.production(clock))
			if state.offlineReward != null:
				OfflineRewards.claim(state)
			continue
		_shop()
		if half_target and recovered < 0 and economy.production(clock).pps.gte(half_target):
			recovered = active-round_start
			half_target = null
		if estimate:
			_step_estimate()
			continue
		for _tap: int in 6*cps:
			var dt := int(1000.0/cps)
			clock += dt
			economy.tick(clock,dt)
			economy.tap(clock)
		clock += 4000
		economy.tick(clock,4000)
		active += 10
	push_error("Campaign did not finish in 300000 active seconds")
	quit(1)


## Counterfactual boost on the original channel only. Do not write to the
## player's save or grant an entitlement. Reset expires temporary boosts.
func _bonus() -> void:
	if mode == "free": return
	state.activeBoosts.append({
		"label":"scenario", "expiresAt":clock + 365 * 86400000,
		"tapMultiplier":1.5 if mode in ["tap","both"] else 1.0,
		"idleMultiplier":1.5 if mode in ["production","both"] else 1.0
	})


## Fast screening of candidate price books only. Use exact tick+tap for the
## published replay. This estimate omits Frenzy and the forced first crit.
func _step_estimate() -> void:
	var prod := economy.production(clock)
	var peak := clampf(economy.combo + (cps - prod.comboDecay)*6, 0, prod.comboMax)
	var end := maxf(0, peak - prod.comboDecay*4)
	economy.combo = (economy.combo + peak)*0.5
	prod = economy.production(clock)
	var chance: float = prod.critChance
	var crit := 1.0
	for _i: int in int(data.QUALITY.critChainCap)+1:
		crit += chance * (prod.critMultiplier - 1)
		chance *= prod.critChainChance
	var direct: Big = prod.tapPower.sub(prod.dividend).mul(crit * (1.0 + prod.splashMultiplier/data.QUALITY.splashEveryN))
	economy.credit(direct.add(prod.dividend).mul(cps * 6))
	economy.credit(prod.tapPower.mul(prod.autoTaps * 10).add(prod.pps.mul(10)))
	economy.combo = end
	clock += 10000
	state.lastActiveTimestamp = clock
	active += 10


func _shop() -> void:
	# Two upgrade purchases at most, always reserve a generator budget.
	var budget := Big.of(state.currentPP)
	var used := 0
	for id: String in UPGRADES:
		if used >= 2: break
		if not economy.unlocked(id) or economy.cost(id).gt(budget.mul(.18)): continue
		var levels: int = int(economy.income.upgrades[id].maxLevel) - economy.level(id)
		if economy.cost(id,levels).gt(budget.mul(.35)):
			levels = 1
		if economy.buy(id,levels):
			used += 1
	# Buy MAX of the highest affordable tier, up to three purchases per visit.
	for i: int in range(data.GENERATORS.size()-1,-1,-1):
		var id: String = data.GENERATORS[i].id
		if not economy.unlocked(id) or economy.cost(id).gt(state.currentPP): continue
		var before := economy.production(clock) if id.begins_with("era_") and not first.has(id) else {}
		var funds := Big.of(state.currentPP)
		if economy.buy(id,10000):
			if first_buy < 0:
				first_buy = active - round_start
				slowest_buy = maxi(slowest_buy, first_buy)
			if not first.has(id):
				first[id] = [state.era.chapter,state.flushCount,active-round_start]
				if not before.is_empty():
					var after := economy.production(clock)
					var gain: Big = after.pps.sub(before.pps)
					var price := funds.sub(state.currentPP)
					purchases[id] = {
						"chapter":state.era.chapter, "flush":state.flushCount, "active_s":active,
						"elapsed_s":int((clock-START)/1000), "quantity":economy.level(id),
						"cost":price.num(), "pps_gain":gain.num(), "payback_s":price.div(gain).num()
					}
			used += 1
			if used == 3: return
