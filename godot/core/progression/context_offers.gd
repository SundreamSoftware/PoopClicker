class_name ContextOffers
extends RefCounted
## Local exposure history, independent of analytics consent and season rewards.
const DAY := Expansion.DAY
const QUIET_MS := 60_000
const PRODUCTS := ["starter_pack","remove_ads","plumber_premium","auto_buy_1","plumber_pass"]

static func fresh() -> Dictionary:
	return {
		"manual":0, "capped":0, "adDay":0, "ads":0, "quietUntil":0,
		"latest":0, "previous":0, "oldest":0, "passSeason":0,
		"starter_pack":false, "remove_ads":false, "plumber_premium":false, "auto_buy_1":false,
	}

static func valid(raw: Variant) -> bool:
	var schema := fresh()
	if not raw is Dictionary or not raw.has_all(schema.keys()): return false
	for key: String in schema:
		var v: Variant = raw[key]
		if schema[key] is bool:
			if not v is bool: return false
		elif not (v is float or v is int) or not is_finite(v) or v<0 or v>9e15 or floorf(v)!=v:
			return false
	return raw.manual<=100 and raw.capped<=3 and raw.ads<=3 and raw.oldest<=raw.previous and raw.previous<=raw.latest

static func watched(o: Dictionary, now: int) -> void:
	var day := floori(now / float(DAY))
	if day < o.adDay: return
	if day > o.adDay:
		o.adDay = day
		o.ads = 0
	o.ads = mini(3,o.ads+1)

static func starter_end(s: Dictionary) -> int:
	return s.journey.starter + int(Expansion.RULES.data.starterHours)*3600000

static func season_end(season: int) -> int:
	return season * int(Expansion.RULES.data.seasonDays) * DAY

static func end_date(season: int) -> String:
	return Time.get_date_string_from_unix_time(season_end(season)/1000) + " 00:00 UTC"

static func eligible(s: Dictionary, id: String, now: int) -> bool:
	var o: Dictionary = s.offers
	match id:
		"starter_pack":
			return s.journey.starter>0 and now>=s.journey.starter and now<starter_end(s)
		"remove_ads":
			return o.ads>=3 and o.adDay==floori(now/float(DAY)) and now>=s.journey.noAdsUntil and not s.removeAds
		"plumber_premium":
			return o.capped>=3 and s.paidOfflineCapHours==0
		"auto_buy_1":
			return o.manual>=100 and not s.autoBuyUnlocked
		"plumber_pass":
			var end := season_end(s.journey.season)
			return end > now and now >= season_end(s.journey.season-1)
	return false

static func select(s: Dictionary, now: int, available: Dictionary) -> String:
	var o: Dictionary = s.offers
	# Three timestamps suffice for both rolling limits. Clock rollback cannot
	# produce a second slot before the previous exposure.
	if (o.latest and now-o.latest<DAY) or (o.oldest and now-o.oldest<7*DAY): return ""
	for id: String in PRODUCTS:
		if not available.has(id) or not eligible(s,id,now): continue
		if id=="starter_pack" and maxi(s.flushCount,s.journey.bestFlush)<3: continue
		if id=="plumber_pass":
			if o.passSeason>=s.journey.season: continue
		elif o[id]: continue
		return id
	return ""

static func shown(s: Dictionary, id: String, now: int) -> void:
	var o: Dictionary = s.offers
	o.oldest = o.previous
	o.previous = o.latest
	o.latest = now
	if id=="plumber_pass": o.passSeason = s.journey.season
	else: o[id] = true
