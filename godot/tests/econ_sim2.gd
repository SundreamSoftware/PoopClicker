extends SceneTree
## Deterministic reference player. Production and purchases run on the game
## classes. Expected crit and splash replace RNG, with no paid or event drops.
const START := 1797249600000
var s := SaveSchema.fresh(START)
var c := GameCatalog.load_data()
var eco := Economy.new(s, c)
var clock := START
var active := 0
var steps := 10
var mode := "active"
var goal := 100
var tap_pp := 0.0
var idle_pp := 0.0
var off_pp := 0.0
var start := 0
var peak := 1.0
var next_leave := 360
var first_gen := -1

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size(): mode = args[0]
	if args.size() > 1: goal = int(args[1])
	if args.size() > 2: steps = int(args[2])
	var session := int(args[3]) if args.size()>3 else 360
	var horizon := int(args[4]) if args.size()>4 else 2000
	next_leave = session
	if steps<=0 or session<steps or goal<1 or mode not in ["active","checkin","zero","cycle2","cycle3","premium","campaign"]:
		quit(1)
		return
	if mode in ["cycle2","cycle3"]:
		var j: Dictionary = s.journey
		j.cycles = 1 if mode == "cycle2" else 2
		j.gpTotal = 5*j.cycles
		j.bestFlush = 100
		j.pipes.pressure = 2 if mode == "cycle2" else 3
		j.pipes.discount = 1 if mode == "cycle2" else 2
		j.gp = 1
		s.permanentProductionBonus = .50
		s.generators = {"plunger_intern":1,"fiber_farmer":1}
		s.unlockedWorlds.append("copper")
	if mode == "premium":
		s.paidProductionMultiplier = 1.25
		s.ownedIapProducts.append("plumber_premium")
	print("run,active_s,wall_s,run_active_s,tap_pct,offline_pct,crit_factor,fp,first_gen_s")
	while s.flushCount < goal and clock - START < horizon * 3600000:
		if mode=="campaign":
			for world: Dictionary in c.WORLDS:
				if not world.has("sewer") and s.flushCount>=world.unlockFlushCount and world.id not in s.unlockedWorlds:
					s.unlockedWorlds.append(world.id)
		if Big.of(s.runPPEarned).gte(eco.flush_requirement()):
			if not eco.flush(clock):
				quit(1)
				return
			var total := tap_pp + idle_pp + off_pp
			print("%d,%d,%d,%d,%.3f,%.3f,%.3f,%d,%d" % [s.flushCount,active,(clock-START)/1000,active-start,100*tap_pp/total,100*off_pp/total,peak,s.flushPower,first_gen])
			start = active
			tap_pp = 0.0
			idle_pp = 0.0
			off_pp = 0.0
			peak = 1.0
			continue
		if mode == "checkin" and active >= next_leave or mode == "zero" and s.flushCount > 0:
			clock += (28800 if mode == "zero" else 28800-session) * 1000
			next_leave += session
			OfflineRewards.stage(s,clock,eco.production(clock))
			if s.offlineReward != null:
				off_pp += Big.of(s.offlineReward.earned).num()
				OfflineRewards.claim(s)
			if mode == "zero": continue
		_shop()
		eco.combo = eco.production(clock).comboMax
		var p := eco.production(clock)
		var crit := 1.0
		var chance: float = p.critChance
		var bonus: float = p.critMultiplier - 1
		for i: int in int(c.QUALITY.critChainCap)+1:
			crit += chance * bonus
			chance *= p.critChainChance
			if not c.QUALITY.get("additive",false): bonus *= p.critMultiplier
		peak = maxf(peak,crit)
		var auto_rate: float = p.get("autoTaps",0)
		var tap: float = Big.of(p.tapPower).num() * crit * (1.0 + p.splashMultiplier / float(c.QUALITY.splashEveryN))
		if p.has("dividend"):
			tap = (p.tapPower.num()-p.dividend.num())*crit*(1.0+p.splashMultiplier/float(c.QUALITY.splashEveryN))+p.dividend.num()
		var delta: float = (tap*4+p.tapPower.num()*auto_rate) * steps
		tap_pp += delta
		idle_pp += Big.of(p.pps).num() * steps
		eco.credit(Big.of(delta + Big.of(p.pps).num()*steps))
		clock += steps * 1000
		active += steps
		s.tapCount += 4*steps
		s.totalPlayTimeMs += steps * 1000
		s.lastActiveTimestamp = clock
	quit()

func _shop() -> void:
	# Reserve a fraction of each shopping round for upgrades. Spend the rest
	# on generators in reverse catalog order, avoiding low-level overbuying.
	var funds := Big.of(s.currentPP).num()
	for u: Dictionary in c.UPGRADES:
		if u.baseCost > funds * 0.18: continue
		var n := eco.level(u.id)
		while n < u.maxLevel and u.baseCost * pow(u.costGrowth,n) <= funds*0.18 and eco.buy(u.id):
			n += 1
	for i: int in range(c.GENERATORS.size()-1,-1,-1):
		var g: Dictionary = c.GENERATORS[i]
		if g.baseCost > funds: continue
		var unit: float = eco.cost(g.id).num()
		if unit > funds: continue
		var budget := Big.of(s.currentPP).num()
		var qty := floori(log(1+budget*(g.costGrowth-1)/unit)/log(g.costGrowth))
		if qty > 0 and eco.buy(g.id,qty) and first_gen < 0: first_gen = active
