class_name BoostIcon
extends RefCounted
## Shared medallions from the chest mockup for stock, active effects and drops.
const PATHS := {
	"tap": "icons/boost_tap.png",
	"production": "icons/boost_production.png",
	"skip": "icons/boost_skip.png",
}


static func texture(kind: String) -> Texture2D:
	return GameCatalog.texture(PATHS[kind])
