class_name MenuArt extends RefCounted

const SHEET := preload("res://ui/menu.webp")
const KEYS := ["play","shop","boosts","rewards","collection","more",
	"daily","skins","outfits","accessories","worlds","decor",
	"settings","stats","display","audio","privacy","save",
	"about","licenses","notifications","music","achieve"]


static func icon(key: String) -> Texture2D:
	var slot := KEYS.find(key)
	assert(slot >= 0, key)
	var image := AtlasTexture.new()
	image.atlas = SHEET
	image.region = Rect2(slot % 6 * 96, floori(slot / 6.0) * 96, 96, 96)
	image.filter_clip = true
	return image


static func decorate(target: Button, key: String, width: int = 32) -> void:
	target.icon = icon(key)
	target.expand_icon = true
	target.add_theme_constant_override("icon_max_width", width)
	target.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


# Negative slots refer to the original generator atlas.
const UPGRADE := {
	"more_fiber": 0,
	"premium_fiber": 0,
	"questionable_burrito": 2,
	"emergency_espresso": 1,
	"double_espresso": 1,
	"chili_accelerator": -6,
	"triple_chili_disaster": -6,
	"reinforced_toilet_seat": 4,
	"titanium_toilet_seat": 4,
	"industrial_plunger": -1,
	"hydraulic_plunger": -1,
	"diamond_plunger": -1,
	"turbo_digestion": 7,
	"military_grade_fiber": 0,
	"advanced_bathroom_physics": 5,
	"experimental_digestion": 6,
	"nasa_flush_technology": -9,
	"nuclear_fiber": 5,
	"quantum_pooping": -10,
	"dark_matter_digestion": -13,
	"antimatter_burrito": 2,
	"relativistic_taco": 3,
	"temporal_digestion": 8,
	"interdimensional_fiber": 0,
	"multiverse_metabolism": -14,
	"reality_bending_burrito": 2,
	"infinite_digestion": 9,
	"forbidden_taco": 3,
	"the_brown_equation": -18,
	"ultimate_poop_theory": -20,
	"sticky_combo": -5,
	"combo_ceiling": 11,
	"frenzy_warmup": -6,
	"frenzy_encore": 7,
	"overdrive_gloves": 12,
	"rhythm_plumbing": 14,
	"combo_insurance": 13,
	"frenzy_festival": 10,
	"maximum_poopacity_prep": 15,
	"eternal_combo": 9,
	"lucky_seat": 4,
	"crit_plunger": -1,
	"precision_wipe": 15,
	"golden_flush_instinct": 10,
	"critical_mass": 5,
	"chain_reaction_seat": 4,
	"supernova_splat": -12,
	"probability_plunger": -1,
	"destiny_dump": -20,
	"final_crit_form": -22,
	"night_light_loo": -4,
	"auto_flush_firmware": 20,
	"long_meeting_bladder": 8,
	"run_pump": 17,
	"run_bulk": 16,
	"run_tiles": 20,
}

static func upgrade(id: String) -> Texture2D:
	var slot: int = UPGRADE.get(id,-23)
	if slot < 0:
		return preload("res://ui/panels/generator_row.gd").glyph(-1-slot)
	var image := AtlasTexture.new()
	image.atlas = preload("res://ui/upgrades.svg")
	image.region = Rect2(slot % 8 * 96, floori(slot / 8.0) * 96, 96, 96)
	image.filter_clip = true
	return image
