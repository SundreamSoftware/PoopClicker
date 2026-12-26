class_name JourneyPage
extends PanelPage
## Small, stable navigation bar. Progress updates never rebuild the scrolling
## list during a tap streak. Purchases and calendar transitions refresh content.
const Portrait := preload("res://ui/skin_portrait.gd")
const PACK := ["coffee_poop","wizard_poop","alien_poop","construction_poop","cyber_poop","rainbow_poop"]
const BOOK := ["corny","coffee","gamer","chef","cowboy","disco","ghost","alien","viking","wizard","cyber","toilet"]
var area := "jobs"
var confirm := ""
var wallet: Label
var stamp := 0
var book: Journey:
	get: return game.progress.journey
var j: Dictionary:
	get: return save.journey


func build() -> void:
	if tab == "store":
		area = "supply"
		boost_tabs("store")
		_premium_tile()
		_supply()
		stamp = _fingerprint()
		return
	var top := headline("journey")
	wallet = GameStyle.label(top,14,GameStyle.HONEY)
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for group: Array in [["jobs", "album", "crew"], ["season", "pipes"]]:
		var tabs := group.filter(_available)
		if not tabs.is_empty(): segments(tabs, area, _select)
	if not book.reached(5):
		var goals := bar.find_child("Segment_jobs", true, false) as Button
		goals.text = tr("P_goals3")
	match area:
		"jobs": _jobs()
		"album": _album()
		"crew": _team()
		"season": _season()
		"pipes": _pipes()
		"supply": _supply()
	stamp = _fingerprint()


func _available(value: String) -> bool:
	match value:
		"crew": return book.reached(7)
		"album", "season": return book.reached(10)
		"pipes": return book.reached(100)
	return true


func _select(value: String) -> void:
	if not _available(value): return
	area = value
	confirm = ""
	clear()
	build()
	refresh()


func _fingerprint() -> int:
	return hash([save.flushCount,save.gtp,j.block,j.day,j.claimed,j.team,j.helpers,j.fragments,
		j.perks,j.cards.size(),j.shortWon,j.dailyWon,j.longWon,j.short,j.gp,j.tokens,j.eventScore,
		j.xp,j.season,j.event,j.paidTier,j.freeTier,j.paidPass,book.slots(),j.limits,j.get("stock",{}),j.passBoosts,
		confirm,book.active_boost(game.now),game.platform.premium(),game.platform.products(game.now)])


func _heading(title: String, subtitle: String, icon: int) -> PanelEntry:
	var row := PanelEntry.new(title,subtitle,GameStyle.art(icon))
	body.add_child(row)
	row.add_theme_stylebox_override("panel",GameStyle.box(Color("#163f46"),16,13,Color("#397878")))
	row.heading.add_theme_color_override("font_color",GameStyle.MINT)
	return row


func _portrait(row: PanelEntry, id: String) -> void:
	Portrait.preview(row,id)


func _locked(at: int, info: String) -> bool:
	if book.reached(at): return false
	state_card(MenuArt.icon("daily"), tr("P_flush_req") % at, tr(info))
	return true


func _jobs() -> void:
	if book.reached(5):
		_heading(tr("EX_jobs") % book.slots(),tr("EX_jobs_info"),2)
		for i: int in book.slots():
			var k := book.slot(i)
			var row := entry("job"+str(i),tr("EX_job_"+Journey.COUNTERS[k]))
			row.button(dispatch.bind("contract","",i),tr("P_claim"))
			row.highlight(tr("EX_contract_reward" if book.reached(10) else "EX_contract_early"))
	section("goals3")
	for key: String in ["short","daily","long"]:
		var title := tr("EX_goal_"+key)
		if key=="daily" and not book.reached(5): title=tr("EX_early_daily")
		if key == "long" and save.has("era") and book.long_target() > 100: title = tr("ERA_total")
		var row := entry(key,title)
		row.button(dispatch.bind("goal",key),tr("P_claim"))
		row.highlight(tr("EX_reward_"+key))
	section("roadmap")
	if save.has("era"):
		var stage := entry("era", tr(EraRules.epoch_name(save)), tr(EraRules.room_name(save)))
		stage.highlight("R%02d   ·   F%d" % [EraRules.chapter(save), save.flushCount])
		if game.flush_visible():
			stage.button(switch_to.bind("flush"), tr("P_era"), &"Accent")
		if EraRules.chapter(save) > 1:
			var reachable := EraRules.reachable_total(save)
			for total: int in EraRules.LATE_REWARDS:
				if total > reachable: break
				var reward := "ERA_m175" if total == 175 else "EX_m%d" % total
				var row := entry("at%d" % total, tr("ERA_lifetime_at") % total, tr(reward))
				if total in save.era.rewards:
					row.highlight(tr("P_complete"), GameStyle.MINT)
				else:
					row.progress(float(save.era.total) / total)
		return
	for f: int in Journey.CHECKPOINTS:
		var row := entry("at"+str(f),tr("P_flush_n")%f,tr("EX_m%d"%f))
		if book.reached(f): row.highlight(tr("P_complete"),GameStyle.MINT)
		elif f>save.flushCount+10: break


func _meter(row: PanelEntry, value: int, target: int, claimed: bool) -> void:
	row.progress(float(value)/target)
	row.describe("%d / %d" % [mini(value,target),target])
	row.action.disabled = claimed or value<target
	row.action.text = tr("P_claimed" if claimed else "P_claim")


func _refresh_jobs() -> void:
	for i: int in book.slots():
		var k := book.slot(i)
		_meter(entries["job"+str(i)],j.tasks[k],book.target(k),str(k) in j.claimed)
	_meter(entries.short,j.shortTaps,180,j.shortWon)
	var early: int = save.dailyChallenges.filter(func(d: Dictionary)->bool: return d.claimed).size()
	_meter(entries.daily,j.dailyContracts if book.reached(5) else early,3 if book.reached(5) else 1,j.dailyWon)
	var target := book.long_target()
	if save.has("era") and target > 100:
		if target > EraRules.reachable_total(save):
			entries.long.action.hide()
			entries.long.describe(tr("ERA_soon"))
			entries.long.highlight(tr("P_complete"), GameStyle.MINT)
			return
		_meter(entries.long,save.era.total,target,false)
	else:
		_meter(entries.long,maxi(j.bestFlush,save.flushCount),target,false)


func _album() -> void:
	if _locked(10,"EX_album_info"): return
	_heading(tr("P_album")+"   %d / 36"%j.cards.size(),tr("EX_album_info"),4).progress(j.cards.size()/36.0)
	for i: int in 12:
		var row := entry("page"+str(i),"%02d   %s"%[i+1,tr(data.WORLDS[i].name)])
		var count := 0
		var tiles := HBoxContainer.new()
		row.column.add_child(tiles)
		for n: int in 3:
			var have: bool = str(i*3+n) in j.cards
			count += int(have)
			var tile := PanelContainer.new()
			tile.size_flags_horizontal = SIZE_EXPAND_FILL
			tile.add_theme_stylebox_override("panel",GameStyle.box(Color("#1b5b59") if have else GameStyle.RAIL,7,3))
			tiles.add_child(tile)
			var art := GameStyle.picture(tile)
			art.custom_minimum_size = Vector2(18,30)
			art.texture = GameStyle.art((n+i)%9)
			art.modulate = Color.WHITE if have else Color("#7290aa70")
		_portrait(row,"toilet_tycoon" if i==11 else BOOK[i]+"_poop")
		row.highlight("%d / 3   ·   +2%% PP"%count,GameStyle.MINT if count==3 else GameStyle.MUTED)


func _team() -> void:
	if _locked(7,"EX_team_info"): return
	_heading(tr("P_crew")+"   %d / %d"%[j.team.size(),book.team_size()],tr("EX_team_info"),3)
	for i: int in Expansion.HELPERS.size():
		var id: String = Expansion.HELPERS[i]
		var level := int(j.helpers.get(id,0))
		var row := entry(id,tr("EX_h_"+id)+"   %d/5"%level,tr("EX_a_"+id))
		_portrait(row,PACK[i])
		var cost := (level+1)*10
		row.button(dispatch.bind("helper",id),("%d ◆"%cost) if level<5 else tr("P_max"))
		row.action.disabled = level>=5 or j.fragments<cost
		if level:
			var active: bool = id in j.team
			var btn := button(row.column,tr("EX_rest" if active else "EX_join"),dispatch.bind("join",id),&"Accent" if active else &"")
			btn.disabled = not active and j.team.size()>=book.team_size()
	section("perk_levels")
	for id: String in SkinPerks.PROFILES:
		var level := int(j.perks.get(id,0))
		var row := entry("perk"+id,tr("P_perk_"+id)+"   %d/5"%level,tr("EX_perk_info"))
		var cost := (level+1)*10
		row.button(dispatch.bind("perk",id),("%d ◆"%cost) if level<5 else tr("P_max"))
		row.action.disabled = not SkinPerks.can_use(save,id) or level>=5 or j.fragments<cost


func _season() -> void:
	if _locked(10,"EX_pass_info"): return
	var tier := mini(30,floori(j.xp/100.0))
	var intro := _heading("Plumber Pass   %02d / 30"%tier,tr("EX_pass_info"),8)
	intro.progress(j.xp/3000.0)
	intro.highlight("%d XP   ·   "%j.xp+tr("P_pass_until")%ContextOffers.end_date(j.season))
	for key: String in ["free","paid"]:
		var number_claimed: int = j.freeTier if key=="free" else j.paidTier
		var row := entry(key,tr("EX_"+key),tr("EX_pass_"+key))
		row.progress(number_claimed/30.0)
		row.highlight("%d / 30"%number_claimed)
		if key=="paid" and j.paidPass!=j.season:
			row.highlight(tr("P_locked"))
			for product: Dictionary in game.platform.products():
				if product.id=="plumber_pass": row.button(dispatch.bind("purchase",product.id),product.price)
		else:
			row.button(dispatch.bind("pass",key),tr("P_claim")).disabled=number_claimed>=tier
	var day := floori(game.now/float(Expansion.DAY))
	var event := _heading(tr("EX_fest%d"%(j.event%4)),tr("EX_fest_info"),5)
	event.highlight(tr("EX_left")%(j.event*14-day)+"    ·    %d ◉"%j.tokens)
	event.progress(j.eventScore/35.0)
	var goal := entry("festival",tr("EX_festival"),"%d / %d"%[j.eventScore,mini(35,(1+j.eventClaims)*5)])
	goal.button(dispatch.bind("festival"),"+15 ◉").disabled=j.eventClaims>=7 or j.eventScore<(1+j.eventClaims)*5
	for id: String in ["skin","fragments","gtp"]:
		var row := entry(id,tr("EX_trade_"+id))
		if id=="skin": _portrait(row,book.event_skin())
		var cost: int = 80 if id=="skin" else 15+5*j.eventSpent
		row.button(dispatch.bind("event_trade",id),"%d ◉"%cost)
		row.action.disabled = j.tokens<cost or (id=="gtp" and j.freeGtp+12>book.rules.dailyLimit) or (id=="skin" and (j.eventSkin or book.event_skin() in save.ownedSkins))


func _ask(action: String) -> void:
	confirm = action if confirm!=action else ""
	refresh()


func _pipes() -> void:
	var gain := book.gp_gain()
	var pilot := save.has("era")
	var caption := tr("EX_exit_info")
	if pilot:
		caption = tr("ERA_pipes") % (EraRules.chapter(save) + 1) if EraRules.can_prestige(save) else tr("ERA_gp")
	var intro := _heading(tr("ERA_prestige" if pilot else "EX_exit"),caption,9)
	intro.highlight(tr("EX_cycle")%[1+j.cycles,j.gp,2*j.gpTotal])
	intro.progress(save.flushCount/100.0 if not pilot else save.flushCount/float(EraRules.END[EraRules.chapter(save) - 1]))
	if pilot:
		intro.highlight("R%02d   ·   %d GP   ·   +%d%% PP" % [EraRules.chapter(save), j.gp, 2*j.gpTotal])
		if EraRules.can_prestige(save):
			button(body, tr("ERA_prestige"), switch_to.bind("flush"), &"Accent")
	elif gain>0:
		if confirm=="breakthrough":
			text_line(body,tr("EX_reset_info"),15,GameStyle.HONEY)
			button(body,tr("EX_reset")%gain,dispatch.bind("breakthrough"),&"Danger")
			button(body,tr("P_cancel"),_ask.bind("breakthrough"))
		else: button(body,tr("EX_reset")%gain,_ask.bind("breakthrough"),&"Accent")
	else: text_line(body,tr("P_flush_n")%save.flushCount+" / 100",15,GameStyle.MUTED)
	for k: String in Expansion.BRANCHES:
		var level := int(j.pipes.get(k,0))
		var cap := book.pipe_cap(k)
		var info := tr("EX_pipe_"+k+"_info") if cap > 1 else tr("ERA_pipe_unlock")
		var row := entry(k, tr("EX_pipe_"+k) + "  %d/%d" % [level,maxi(level, cap)], info)
		row.progress(level / float(maxi(level, cap)))
		var price := int(book.rules.pipes[k][level]) if level < cap else 0
		row.button(dispatch.bind("pipe", k), "%d GP" % price if level < cap else tr("P_max"))
		row.action.disabled = level >= cap or j.gp < price or not j.cycles
		var generator: Dictionary = book.rules.generators[Expansion.BRANCHES.find(k)]
		if pilot:
			var gate := int(eco.income.generators[generator.id].unlockFlushCount)
			row.highlight("%s   ·   R%02d   ·   F%d" % [tr(generator.name), maxi(2, EraRules.chapter(save)), gate], GameStyle.MUTED)
		else:
			row.highlight(tr("EX_gen_unlock") % tr(generator.name), GameStyle.MUTED)
	if j.titles: text_line(body,tr("EX_title")%[j.cycles+1,j.titles],17,GameStyle.HONEY)
	if book.respec_amount():
		var fee := 50 if j.respec else 0
		var row := entry("respec",tr("EX_respec"),tr("EX_respec_info")%[book.respec_amount(),fee])
		if confirm=="respec": row.button(dispatch.bind("respec"),tr("EX_accept"),&"Danger")
		else: row.button(_ask.bind("respec"),tr("EX_change"))


func _premium_tile() -> void:
	var offers := store_offers()
	if offers.is_empty(): return
	var featured: Dictionary = offers[0]
	var tile := PanelContainer.new()
	tile.name = "PremiumTile"
	tile.custom_minimum_size.y = 90
	tile.add_theme_stylebox_override("panel", GameStyle.box(Color("#42236c"), 18, 1, Color("#8952b0")))
	tile.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	body.add_child(tile)
	var fill := TextureRect.new()
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("#40236b"), Color("#6935a2")])
	fill.texture = gradient
	tile.add_child(fill)
	var padding := MarginContainer.new()
	for side: String in ["left","right"]: padding.add_theme_constant_override("margin_" + side, 15)
	tile.add_child(padding)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	padding.add_child(line)
	var chest := GameStyle.picture(line)
	chest.texture = GameCatalog.texture(data.CHEST_ASSET.golden)
	chest.custom_minimum_size.x = 60
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	labels.size_flags_vertical = SIZE_SHRINK_CENTER
	labels.add_theme_constant_override("separation", 1)
	line.add_child(labels)
	var has_bonus: bool = featured.get("gtp_total", 0) > featured.get("gtp_base", 0)
	var badge := GameStyle.label(labels, 11, Color("#ffde99"))
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.text = tr("EX_first_buy" if has_bonus else "V_featured")
	var title := GameStyle.label(labels, 18, Color.WHITE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = tr("EX_gtp_total") % featured.gtp_total if featured.has("gtp_total") else featured.title
	GameStyle.label(labels, 13, Color.WHITE).text = featured.price
	GameStyle.label(line, 19, Color.WHITE).text = "›"
	var hit := button(tile, "", switch_to.bind("premium"))
	hit.name = "ShowPremium"
	hit.accessibility_name = badge.text + " · " + title.text + " · " + featured.price
	for state: String in ["normal", "hover", "pressed"]:
		hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _stock_offer(kind: String, index: int, price: int) -> void:
	var row := entry(kind + str(index), book.stock_title(kind, index), "", BoostIcon.PATHS[kind])
	row.describe(tr("V_units") % book.units(kind, index))
	row.button(dispatch.bind("stock_buy", kind, index), "%d GTP" % price, &"Primary")
	row.action.disabled = not book.can_stock(kind, index)
	row.action.accessibility_name = row.heading.text + " · " + row.action.text
	if index == 0 and kind in Expansion.STOCK_LABELS:
		# Keep both ways to get this 15-minute item inside its card.
		var stack := VBoxContainer.new()
		row.add_child(stack)
		row.line.reparent(stack, false)
		var reward := ad_item(stack, "ad_tap" if kind == "tap" else "ad_x2")
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _supply() -> void:
	var r := book.rules
	if tab == "store":
		text_line(body, tr("V_pay_gtp"), 12, GameStyle.MUTED)
	else:
		_heading(tr("EX_supplies"),tr("EX_supplies_info"),7)
	for kind: String in ["tap", "production"]:
		stock_section(kind)
		for i: int in r.boostMinutes.size():
			_stock_offer(kind, i, r.boostPrices[i])
	stock_section("skip")
	for i: int in [3, 4, 0, 1, 2]:
		_stock_offer("skip", i, r.skipPrices[i])
		if i == 3:
			ad_item(body, "ad_skip")
	text_line(body, tr("EX_budget") % [j.freeGtp,r.dailyLimit], 14, GameStyle.HONEY)
	if game.platform.premium():
		for key: String in ["ad_gtp","double_chest"]:
			if key=="ad_gtp" and Expansion.premium(save):
				entry(key,tr("EX_auto_reward"),tr("EX_used")%[j.limits.get(key,0),Journey.LIMITS[key]])
				continue
			var row := entry(key,tr("EX_"+key))
			row.button(dispatch.bind(key),tr("P_use" if game.platform.premium() else "P_watch"))
			row.action.disabled = not game.can_reward(key)
	if tab == "store": add_reward_offers()
	if tab != "store" and game.platform.billing_available(): button(body,tr("P_premium"),switch_to.bind("premium"),&"Accent")


func refresh() -> void:
	refresh_stock_ads()
	if stamp != _fingerprint():
		if confirm and not book.gp_gain() and confirm=="breakthrough": confirm=""
		clear(true)
		build()
	if tab == "store": refresh_reward_offers()
	if wallet: wallet.text = "%d ◆   %d ◉"%[j.fragments,j.tokens]
	if area=="jobs": _refresh_jobs()
