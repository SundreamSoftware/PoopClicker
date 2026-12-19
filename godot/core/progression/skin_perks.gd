class_name SkinPerks
extends RefCounted
## Each equipped layer contributes its own earned bonus.
const ACCESSORIES := {
	"coffee_poop": "P_mug", "time_traveller_poop": "P_pocket_watch",
	"developer_poop": "P_code_pin", "404_poop": "P_error_pin",
}

const RULES: JSON = preload("res://data/balance/skin_perks.json")
const PROFILES: Array[String] = ["tap", "idle", "offline", "event", "hybrid", "shift"]
static var _material_rules: Dictionary = {}


static func for_skin(id: String) -> String:
	return RULES.data.skins.get(id, "")


static func multiplier(profile: String, source: String) -> float:
	if profile not in PROFILES:
		return 1.0
	return RULES.data.profiles[profile].get(source, 1.0)


static func factor(state: Dictionary, profile: String, source: String) -> float:
	var base := multiplier(profile,source)
	if base <= 1.0: return base
	return lerpf(base,1.10,state.journey.perks.get(profile,0)/5.0)


static func valid_costume(state: Dictionary, id: String) -> bool:
	return id not in ACCESSORIES and id in state.ownedSkins and RULES.data.skins.has(id) and _material_rule(id).is_empty()


static func sync_material(state: Dictionary) -> void:
	var id: String = state.equippedSkinId
	state.skinPerk = for_skin(id) if grants(state, id) else ""


static func combined(state: Dictionary, source: String) -> float:
	return stacked(state, source, state.get("skinPerk", ""), state.get("equippedCostumeId", ""), state.get("equippedAccessoryId", ""))


static func stacked(state: Dictionary, source: String, profile: String, costume: String, accessory: String) -> float:
	var result := factor(state, profile, source)
	if costume: result += factor(state, for_skin(costume), source) - 1.0
	if accessory: result += factor(state, for_skin(accessory), source) - 1.0
	return result


static func _material_rule(id: String) -> Dictionary:
	if _material_rules.is_empty():
		for skin: Dictionary in GameCatalog.load_data().COLLECTION_SKINS:
			_material_rules[skin.id] = skin.unlock
	return _material_rules.get(id, {})


static func grants(state: Dictionary, id: String) -> bool:
	if id not in state.ownedSkins or for_skin(id).is_empty():
		return false
	var rule := _material_rule(id)
	match rule.get("type"):
		"gtp": return id in state.skinMaterialPurchases
		"flush": return maxi(state.journey.bestFlush,state.flushCount) >= rule.count
	return true


static func can_use(state: Dictionary, profile: String) -> bool:
	if profile.is_empty():
		return true
	if profile not in PROFILES:
		return false
	for id: String in state.ownedSkins:
		if for_skin(id) == profile and grants(state, id):
			return true
	return false


static func purchased(state: Dictionary, id: String) -> void:
	if _material_rule(id).get("type") != "gtp" or id not in state.ownedSkins:
		return
	if id not in state.skinMaterialPurchases:
		state.skinMaterialPurchases.append(id)


static func restore(state: Dictionary, legacy_materials: bool) -> bool:
	var purchases: Array = state.skinMaterialPurchases
	state.skinMaterialPurchases = []
	if legacy_materials:
		# Both historical clients appended aliases after the granting costume.
		# Only a material preceding all costumes of its kind was bought directly.
		var seen := {}
		for id: String in state.ownedSkins:
			var material := GameCatalog.material(id)
			if not seen.has(material):
				purchased(state, id)
				seen[material] = true
	else:
		for id: Variant in purchases:
			if not id is String:
				return false
			purchased(state, id)
	sync_material(state)
	return true
