class_name Journey
extends RefCounted

const CHECKPOINTS := [1,2,3,5,7,8,10,15,20,25,30,35,40,45,50,60,75,100,125,150,175,200,225,250]
## UTC calendar with an independent, permanent collection and a resettable run.
signal tracked(event: String, data: Dictionary)
const COUNTERS := ["taps","crit_taps","generator_levels","flush","upgrades","combo","tap_pp","idle_pp"]
const COUNTS := [240,30,75,1,12,25,10000,50000]
# Production keeps the original ad_x2 cooldown and income_boost quota.
const REWARD_ITEMS := {"ad_x2":"production0", "ad_tap":"tap0", "ad_skip":"skip3", "ad_regular":"regular"}
const LIMITS := {
	"income_boost":5, "ad_tap":5, "ad_skip":5, "ad_regular":5,
	"skip":3, "boost":6, "tap_boost":6, "ad_gtp":3, "double_offline":3, "chest_repeat":1,
}
var s: Dictionary
var j: Dictionary:
	get: return s.journey
var eco: Economy
var rules: Dictionary = Expansion.RULES.data

func _init(state: Dictionary, economy: Economy) -> void:
	s = state
	eco = economy
	eco.progress.connect(advance)

func reached(n: int) -> bool:
	if s.has("era") and n > 100: return s.era.total >= n
	return maxi(s.flushCount,j.bestFlush) >= n

func slots() -> int:
	if not reached(5): return 0
	return mini(8,(4 if reached(20) else 2) + int(j.extraSlot) + int(Expansion.premium(s)) + int(s.royalFlushLevels.get("rf_slots",0)))

func team_size() -> int:
	return int(reached(7)) + int(reached(20)) + int(j.third)

func rotate(now: int) -> void:
	GtpBalance.roll(s,now)
	var block := floori(j.lastTime/float(Expansion.BLOCK))+1
	var season := floori(j.lastTime/(Expansion.DAY*rules.seasonDays))+1
	var event := floori(j.lastTime/(Expansion.DAY*rules.eventDays))+1
	if j.block < block or j.tasks.size() != COUNTERS.size():
		j.block = block
		j.tasks = [0,0,0,0,0,0,0,0]
		j.claimed = []
		if slots(): tracked.emit("contract_start",{"slots":slots(),"flush":s.flushCount})
	if j.season < season:
		j.season = season
		j.freeTier = 0
		j.paidTier = 0
		j.xp = 0
	if j.event < event:
		j.event = event
		j.tokens = 0
		j.eventSpent = 0
		j.eventClaims = 0
		j.eventScore = 0
		j.eventSkin = false
	if j.short == 0 or j.lastTime >= j.short+900000:
		j.short = j.lastTime
		j.shortTaps = 0
		j.shortWon = false
	if reached(7) and j.helpers.is_empty():
		j.helpers["finger"] = 1
		j.team.append("finger")
	if reached(10) and j.xp == 0: j.xp = 20

func slot(i: int) -> int:
	return posmod(i + j.block,COUNTERS.size())

func target(k: int) -> int:
	return maxi(1,ceili(COUNTS[k]*(1.0-.05*Expansion.helper(s,"bot"))))

func advance(metric: String, value: float) -> void:
	if metric == "taps": j.shortTaps = mini(180,j.shortTaps+1)
	if metric == "flush":
		if s.flushCount == 5: tracked.emit("contract_start",{"slots":2,"flush":5})
		if reached(10):
			j.xp = mini(3000,j.xp+50)
			j.eventScore += 2
			tokens(4)
	if not reached(5) or j.tasks.size() != COUNTERS.size(): return
	var k := COUNTERS.find(metric)
	if k < 0: return
	if metric == "combo": j.tasks[k] = maxf(j.tasks[k],value)
	else: j.tasks[k] = minf(COUNTS[k],j.tasks[k]+value)

func tokens(n: int) -> void:
	if reached(10):
		j.tokens += roundi(n*(1+.1*s.royalFlushLevels.get("rf_tokens",0)))

func fragments(n: int) -> void:
	j.fragments += roundi(n*(1+.1*s.royalFlushLevels.get("rf_pieces",0)))

func card() -> void:
	if not reached(10): return
	# Guaranteed new cards in page order. Duplicate cards become fragments.
	if j.cards.size() >= 36:
		fragments(10)
		return
	for i: int in 36:
		if str(i) not in j.cards:
			j.cards.append(str(i))
			if j.cards.size()%3 == 0:
				var skin: String = ["corny","coffee","gamer","chef","cowboy","disco","ghost","alien","viking","wizard","cyber","toilet"][j.cards.size()/3-1]
				unlock_skin("toilet_tycoon" if skin == "toilet" else skin+"_poop")
			return

func unlock_skin(id: String) -> void:
	if id not in s.ownedSkins: s.ownedSkins.append(id)
	SkinPerks.purchased(s,id)

static func stats(j: Dictionary) -> Dictionary:
	var result := {"cycles":j.cycles,"gpTotal":j.gpTotal,"contracts":j.contracts,
			"cards":j.cards.size(),"pages":Expansion.pages(j),"bosses":j.bosses,"crew":0,"pipeRanks":0}
	for level: Variant in j.helpers.values(): result.crew += int(level)
	for level: Variant in j.pipes.values(): result.pipeRanks += int(level)
	return result

func gp_gain() -> int:
	if s.has("era") and not EraRules.can_prestige(s): return 0
	if s.flushCount < 100: return 0
	return floori(5*pow(s.flushCount/100.0,1.5)*(1+.1*j.pipes.get("harvest",0)))

func breakthrough() -> bool:
	var earned := gp_gain()
	if s.has("era"):
		if not EraRules.prestige(s): return false
		eco.combo = 0
		eco.frenzy_until = 0
		tracked.emit("breakthrough",{"gp":earned,"cycle":j.cycles})
		return true
	if not earned or s.activeEvent != null or s.offlineReward != null or s.dailyDumpState.activeRuntime != null: return false
	j.gp += earned
	j.gpTotal += earned
	j.bestFlush = maxi(s.flushCount,j.bestFlush)
	j.cycles += 1
	j.respec = false
	j.bossDue = false
	j.oldGoal = false
	j.runStart = s.totalPlayTimeMs
	s.flushCount = 0
	s.legacyFlushCount = 0
	s.flushPower = float(j.pipes.get("start",0)*30)
	s.currentPP = Big.new().data()
	s.runPPEarned = Big.new().data()
	s.generators = {"plunger_intern":1,"fiber_farmer":1}
	s.purchasedRunUpgrades = {}
	if s.buyMultiplierIndex==4: s.buyMultiplierIndex=0
	s.claimedGeneratorMilestones = {}
	Expansion.reset_run_boosts(s)
	s.sessionTapCount = 0
	eco.combo = 0
	eco.frenzy_until = 0
	tracked.emit("breakthrough",{"gp":earned,"cycle":j.cycles})
	return true

func respec_amount() -> int:
	var total := 0
	for key: String in s.royalFlushLevels:
		var n: Dictionary = eco.income.royal[key]
		for level: int in mini(s.royalFlushLevels[key],n.maxLevel):
			total += floori(n.baseCost*pow(n.costGrowth,level))
	return total

func long_target() -> int:
	return [5,10,25,50,100][mini(4,j.longWon)] if j.longWon < 5 else 100+25*(j.longWon-4)

func pipe_cap(id: String) -> int:
	# Only the generator unlock is useful before the next chapter is available.
	return 1 if s.has("era") and id in ["start","harvest"] else 5

static func reward_key(placement: String) -> String:
	return "income_boost" if placement == "ad_x2" else placement


func capped(key: String) -> bool:
	return j.limits.get(key,0) >= LIMITS.get(key,1)

func use(key: String) -> void:
	j.limits[key] = j.limits.get(key,0)+1

## Combined legacy boosters occupy both channels. A stock booster occupies
## only its own channel, for all durations of that kind.
static func boost_in_use(state: Dictionary, now: int, kind := "timed") -> bool:
	if maxi(state.journey.boostUntil, state.journey.starterBoost) > now: return true
	for item: Dictionary in state.activeBoosts:
		if item.expiresAt <= now: continue
		var label: String = item.get("label", "")
		if label == "income_boost": return true
		if label == Expansion.DOUBLE_TAP and kind != "production": return true
		if label == Expansion.DOUBLE_PRODUCTION and kind != "tap": return true
	return false

func active_boost(now: int, kind := "timed") -> bool:
	return boost_in_use(s, now, kind)

func _stock_count(kind: String, n: int) -> int:
	return int(j.get("stock", {}).get(kind + str(n), 0))


## A stored pair (including a 15-minute pass ticket) contains one of each
## boost. Merely viewing or reloading it must never grant additional items.
func units(kind: String, n: int) -> int:
	var total := _stock_count(kind, n)
	if kind in Expansion.STOCK_LABELS:
		total += _stock_count("timed", n)
		if n == 0: total += int(j.passBoosts)
	return total


func _other_boost(kind: String) -> String:
	return "production" if kind == "tap" else "tap"


func _consume_stock(kind: String, n: int) -> bool:
	var slot := kind + str(n)
	if _stock_count(kind, n) == 0:
		# Only split a pair when needed. Reserve its unused half before
		# removing the pair so a full counter cannot destroy a paid item.
		if not grant_item(s, _other_boost(kind) + str(n)): return false
		if _stock_count("timed", n) == 0:
			j.passBoosts -= 1
			return true
		slot = "timed" + str(n)
	j.stock[slot] -= 1
	if j.stock[slot] == 0: j.stock.erase(slot)
	return true


static func grant_item(state: Dictionary, slot: String, amount := 1) -> bool:
	var regular := slot == "regular"
	if not regular and slot not in Expansion.STOCK_SLOTS: return false
	var counts: Dictionary = state.inventoryChests if regular else state.journey.stock
	var current := int(counts.get(slot, 0))
	if amount < 1 or current > ChestInventory.MAX_COUNTER - amount: return false
	counts[slot] = current + amount
	return true


func can_stock(kind: String, n: int) -> bool:
	if kind == "timed": return false
	if kind + str(n) not in Expansion.STOCK_SLOTS or s.offlineReward != null: return false
	var prices: Array = rules.skipPrices if kind == "skip" else rules.boostPrices
	return units(kind,n) < ChestInventory.MAX_COUNTER and s.gtp >= prices[n]


static func stock_limit(kind: String) -> String:
	# Production retains the saved "boost" usage.
	if kind == "tap": return "tap_boost"
	return "skip" if kind == "skip" else "boost"


func _can_activate(kind: String, n: int, now: int) -> bool:
	if kind + str(n) not in Expansion.STOCK_SLOTS or s.offlineReward != null: return false
	if capped(stock_limit(kind)): return false
	if kind != "skip" and active_boost(now, kind): return false
	return kind == "tap" or eco.production(now).pps.m > 0


func can_use_stock(kind: String, n: int, now: int) -> bool:
	if kind == "timed" or units(kind, n) == 0 or not _can_activate(kind, n, now): return false
	return _stock_count(kind, n) > 0 or _stock_count(_other_boost(kind), n) < ChestInventory.MAX_COUNTER


func stock_title(kind: String, n: int) -> String:
	match kind:
		"tap": return tr("EX_tap") % rules.boostMinutes[n]
		"production": return tr("EX_production") % rules.boostMinutes[n]
	var hours: float = rules.skipHours[n]
	return tr("EX_skip_minutes") % roundi(hours * 60) if hours < 1 else tr("EX_skip") % int(hours)


func _activate(kind: String, n: int, now: int) -> void:
	if kind == "skip":
		eco.credit(IncomeModel.reward_rate(eco.production(now)).mul(3600 * rules.skipHours[n]))
		use("skip")
		return
	var end := now + int(rules.boostMinutes[n] * 60_000)
	var label: String = Expansion.STOCK_LABELS[kind]
	# Activation can happen at exact expiry before the next economy tick.
	s.activeBoosts = s.activeBoosts.filter(func(item: Dictionary) -> bool:
		return item.get("label") != label)
	s.activeBoosts.append({
		"id": "%s_%d" % [label, now], "label": label, "expiresAt": end,
		"tapMultiplier": 2 if kind == "tap" else 1,
		"idleMultiplier": 2 if kind == "production" else 1,
	})
	use(stock_limit(kind))


func act(action: String, id: String, n: int, now: int) -> bool:
	rotate(now)
	match action:
		"goal":
			match id:
				"short":
					if j.shortWon or j.shortTaps < 180: return false
					j.shortWon = true
					GtpBalance.add(s,3,"short")
				"daily":
					if j.dailyWon or (j.dailyContracts < 3 if reached(5) else s.dailyChallenges.filter(func(d: Dictionary)->bool: return d.claimed).size()<1): return false
					j.dailyWon = true
					GtpBalance.add(s,10,"daily_goal")
					fragments(5)
				"long":
					if not reached(long_target()): return false
					j.longWon += 1
					fragments(20)
				_: return false
		"contract":
			if n < 0 or n >= slots(): return false
			var k := slot(n)
			if str(k) in j.claimed or j.tasks[k] < target(k): return false
			j.claimed.append(str(k))
			j.contracts += 1
			j.dailyContracts += 1
			GtpBalance.add(s,6,"contract")
			fragments(8)
			tokens(6)
			card()
			if reached(10):
				j.xp = mini(3000,j.xp+30)
				j.eventScore += 1
			tracked.emit("contract_finish",{"metric":COUNTERS[k],"flush":s.flushCount})
		"join":
			if id not in Expansion.HELPERS or not reached(7) or not j.helpers.has(id): return false
			if id in j.team: j.team.erase(id)
			elif j.team.size()<team_size(): j.team.append(id)
			else: return false
		"helper","perk":
			if action == "helper":
				if not reached(7) or id not in Expansion.HELPERS: return false
			elif not SkinPerks.can_use(s,id) or id.is_empty(): return false
			var levels: Dictionary = j.helpers if action=="helper" else j.perks
			var level := int(levels.get(id,0))
			var cost := 10*(level+1)
			if level >= 5 or j.fragments<cost: return false
			levels[id] = level+1
			j.fragments -= cost
		"pipe":
			if not j.cycles or id not in Expansion.BRANCHES: return false
			var level := int(j.pipes.get(id,0))
			if level >= pipe_cap(id) or j.gp < rules.pipes[id][level]: return false
			j.gp -= int(rules.pipes[id][level])
			j.pipes[id] = level+1
		"breakthrough": return breakthrough()
		"respec":
			var fee := 50 if j.respec else 0
			var refund := respec_amount()
			if not refund or s.gtp<fee: return false
			GtpBalance.spend(s,fee,"respec")
			GtpBalance.add(s,refund,"royal_refund",false)
			j.respec = true
			s.royalFlushLevels.clear()
			s.autoBuySpeedLevel = 0
			j.queue = j.queue.slice(0,2)
		"queue":
			if Expansion.auto_level(s)<2 or not (eco.income.generators.has(id) or eco.income.upgrades.has(id)): return false
			if id in j.queue: j.queue.erase(id)
			elif eco.unlocked(id) and j.queue.size()<2+s.royalFlushLevels.get("rf_queue",0): j.queue.append(id)
			else: return false
		"pass":
			if not reached(10) or id not in ["free","paid"]: return false
			var paid := id=="paid"
			if paid and j.paidPass!=j.season: return false
			var key := "paidTier" if paid else "freeTier"
			if j[key] >= 30 or j.xp < (j[key]+1)*100: return false
			j[key] += 1
			GtpBalance.add(s,9 if paid else 6,"pass_"+id,false)
			fragments(8 if paid else 4)
			tokens(8 if paid else 4)
			if paid and j[key]%5==0: j.passBoosts += 1
			if j[key]==30: unlock_skin("holographic_poop" if paid else "pixel_poop")
		"event_trade":
			if not reached(10): return false
			var price: int = 80 if id=="skin" else 15+5*j.eventSpent
			if j.tokens<price or (id=="gtp" and j.freeGtp+12 > rules.dailyLimit): return false
			match id:
				"skin":
					if j.eventSkin or event_skin() in s.ownedSkins: return false
					unlock_skin(event_skin())
					j.eventSkin = true
				"fragments": fragments(20)
				"gtp": GtpBalance.add(s,12,"event_shop")
				_: return false
			j.tokens -= price
			j.eventSpent += 1
		"festival":
			if not reached(10) or j.eventClaims>=7 or j.eventScore < (1+j.eventClaims)*5: return false
			j.eventClaims += 1
			tokens(15)
		"stock_buy":
			if not can_stock(id, n): return false
			if not grant_item(s, id + str(n)): return false
			var price := int(rules.skipPrices[n] if id == "skip" else rules.boostPrices[n])
			GtpBalance.spend(s, price, "skip" if id == "skip" else "boost")
		"stock_use":
			if not can_use_stock(id, n, now) or not _consume_stock(id, n): return false
			_activate(id, n, now)
		"skip":
			if not _can_activate(action, n, now): return false
			var price := int(rules.skipPrices[n])
			if s.gtp < price: return false
			GtpBalance.spend(s, price, "skip")
			_activate(action, n, now)
		_: return false
	return true

func event_skin() -> String:
	return ["santa_poop","pumpkin_poop","unicorn_poop","rainbow_poop"][j.event%4]
