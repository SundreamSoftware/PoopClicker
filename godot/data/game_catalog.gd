class_name GameCatalog
extends Resource
## Unmodified identifiers keep imported saves and live content in the same namespace.

@export_file("*.json") var source: String = "res://data/catalog.json"
static var _data: Dictionary = {}

static func load_data() -> Dictionary:
	if _data.is_empty():
		# Register after import so the first editor launch needs no generated files.
		for section: String in ["ui", "panels", "goals", "platform", "content"]:
			for locale: String in ["en","pl"]:
				var path := "res://localization/%s.%s.translation" % [section,locale]
				TranslationServer.add_translation(load(path) as Translation)
		var catalog: GameCatalog = load("res://data/game_catalog.tres") as GameCatalog
		var content: JSON = load(catalog.source) as JSON
		_data = content.data.duplicate(true)
		Expansion.configure(_data)
		LiveEvents.configure(_data)
	return _data

static func material(id: String) -> String:
	return load_data().MATERIAL_BY_SKIN.get(id, "basic")

static func texture(path: String) -> Texture2D:
	var file: String = path if path.begins_with("res://") else "res://assets/" + path
	return load(file) as Texture2D
