class_name WardrobeCatalog
extends RefCounted
## Cosmetic override with slots for skin, costume, eyes, neck, pin and held item.
## Applying a look never changes purchases or the collection's perk-bearing slots.
const DATA: JSON = preload("res://data/wardrobe.json")
# Profile order for the scanline table. New skins on classic outfits come
# first, then classic skins on new outfits, then classic skins on classic outfits.
const NEW_SKIN_COUNT := 57
const EMPTY := ["", "", "", "", "", ""]
const ACCESSORY_SLOTS := {
	"developer_poop": 4, "404_poop": 4,
	"coffee_poop": 5, "time_traveller_poop": 5,
}
const COSMIC := ["s57", "c44", "a22", "a11"]
const ABYSS := ["s54", "c43", "a42"]
const PRICES := {
	"common": [25, 35, 15], "rare": [75, 100, 40], "epic": [180, 240, 90],
	"legendary": [360, 480, 180], "mythic": [650, 0, 0],
}
static var _items: Dictionary = {}


static func items() -> Dictionary:
	if _items.is_empty():
		_items = DATA.data.items.duplicate()
		var catalog := GameCatalog.load_data()
		for row: Dictionary in catalog.SKINS:
			var id: String = row.id
			var slot: int = 0 if id in catalog.P4_COLLECTION_SKIN_IDS else ACCESSORY_SLOTS.get(id, 1)
			_items[id] = {
				"id": id, "slot": slot, "legacy": true, "rarity": row.rarity,
				"name": SkinPerks.ACCESSORIES.get(id, row.name),
			}
	return _items


static func collection_look(state: Dictionary) -> Array:
	# Start from what the player actually wears before changing a single slot.
	var result := EMPTY.duplicate()
	result[0] = state.equippedSkinId if state.equippedSkinId else "classic_poop"
	result[1] = state.equippedCostumeId
	var extra: String = state.equippedAccessoryId
	if extra in ACCESSORY_SLOTS:
		result[ACCESSORY_SLOTS[extra]] = extra
	return result


static func texture(id: String) -> AtlasTexture:
	# ResourceLoader shares the sheet between visible items. Avoid retaining
	# every sheet after switching pages on a phone.
	var sprite: Array = DATA.data.sprites[id]
	var region := AtlasTexture.new()
	region.atlas = GameCatalog.texture("wardrobe/" + sprite[0])
	region.region = Rect2(sprite[1], sprite[2], sprite[3], sprite[4])
	region.filter_clip = true
	return region


static func select_item(look: Array, id: String) -> Array:
	var result := look.duplicate()
	var item: Dictionary = items()[id]
	var slot := int(item.slot)
	if not result[0]:
		result[0] = "classic_poop" if item.get("legacy", false) else "s01"
	result[slot] = "" if slot > 0 and result[slot] == id else id
	return result


static func valid(look: Array) -> bool:
	if look.size() != EMPTY.size() or not look[0] is String:
		return false
	if look[0] == "":
		return look == EMPTY
	for slot: int in look.size():
		var id: Variant = look[slot]
		if not id is String:
			return false
		if id != "" and (not items().has(id) or items()[id].slot != slot):
			return false
	return true


static func can_equip(look: Array, state: Dictionary) -> bool:
	if not valid(look):
		return false
	if OS.is_debug_build():
		return true
	for id: String in look:
		if id and not owned(state, id):
			return false
	return true


static func revalidate(state: Dictionary) -> void:
	# Save imports and refunds can remove ownership after the initial decode.
	if not can_equip(state.wardrobe, state):
		state.wardrobe = EMPTY.duplicate()


static func equip(state: Dictionary, ids: String) -> bool:
	var selection := EMPTY.duplicate() if ids.is_empty() else Array(ids.split(","))
	if not can_equip(selection, state):
		return false
	state.wardrobe = selection
	return true


static func chest_only(id: String) -> bool:
	return ChestDrops.contains(id)


static func price(id: String) -> int:
	if id == "abyssal_lord":
		return 1000
	if not DATA.data.items.has(id) or id in COSMIC or id in ABYSS or id == "s51" or chest_only(id):
		return 0
	var item: Dictionary = DATA.data.items[id]
	return PRICES[item.rarity][mini(2, item.slot)]


static func owned(state: Dictionary, id: String) -> bool:
	if id in COSMIC:
		return "cosmic_lord" in state.ownedIapProducts
	if id in ABYSS:
		return "abyssal_lord" in state.wardrobePurchases
	if id == "s51":
		return state.dailyStreak >= 7 or state.dailyStreakCycle > 1 or state.lastStreakSaverEarnDate != null
	if DATA.data.items.has(id):
		return id in state.wardrobePurchases
	return id in state.ownedSkins


static func buy(state: Dictionary, id: String) -> bool:
	var cost := price(id)
	if cost <= 0 or state.offlineReward != null or state.gtp < cost or id in state.wardrobePurchases:
		return false
	GtpBalance.spend(state, cost, "skin")
	state.wardrobePurchases.append(id)
	return true
