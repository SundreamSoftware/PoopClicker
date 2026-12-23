class_name GameCatalog
extends Resource
## Unmodified identifiers keep imported saves and live content in the same namespace.

@export_file("*.json") var source: String = "res://data/catalog.json"
static var _data: Dictionary = {}

static func load_data() -> Dictionary:
	if _data.is_empty():
		# Register after import so the first editor launch needs no generated files.
		for section: String in ["ui", "panels", "goals", "platform", "content", "wardrobe"]:
			for locale: String in ["en","pl"]:
				var path := "res://localization/%s.%s.translation" % [section,locale]
				TranslationServer.add_translation(load(path) as Translation)
		var catalog: GameCatalog = load("res://data/game_catalog.tres") as GameCatalog
		var content: JSON = load(catalog.source) as JSON
		_data = content.data.duplicate(true)
		Expansion.configure(_data)
		var packs: JSON = preload("res://data/balance/gtp_packs.json")
		for item: Dictionary in _data.IAP_PRODUCTS:
			if packs.data.has(item.id):
				item.legacyGtp = item.grants.gtp
				item.grants.gtp = packs.data[item.id].gtp
				item.description = "%d GTP" % item.grants.gtp
		LiveEvents.configure(_data)
		_data.CHALLENGE_TEMPLATES.append_array(Progression.RULES.data.dailyPool)
	return _data

static func material(id: String) -> String:
	return load_data().MATERIAL_BY_SKIN.get(id, "basic")

static func texture(path: String) -> Texture2D:
	var file: String = path if path.begins_with("res://") else "res://assets/" + path
	return load(file) as Texture2D
