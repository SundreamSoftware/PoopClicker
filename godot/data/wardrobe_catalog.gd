class_name WardrobeCatalog
extends RefCounted
## Purely cosmetic override. The six slots are skin, costume, eyes, neck, pin and treat.
## Legacy ownership and the perks in SkinPerks stay independent of the fitting room.
const DATA: JSON = preload("res://data/wardrobe.json")
const EMPTY := ["", "", "", "", "", ""]

static func items() -> Dictionary:
	return DATA.data.items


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
	var slot := int(items()[id].slot)
	if not result[0]:
		result[0] = "s01"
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


static func can_equip(look: Array) -> bool:
	return look == EMPTY or (OS.is_debug_build() and valid(look))


static func equip(state: Dictionary, ids: String) -> bool:
	var selection := EMPTY.duplicate() if ids.is_empty() else Array(ids.split(","))
	if not can_equip(selection):
		return false
	state.wardrobe = selection
	return true
