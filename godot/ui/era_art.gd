class_name EraArt
extends RefCounted
## The first five sheets contain six paintings each. Subsequent sheets pair the
## five paintings of one era with its generator icon, in reading order.
## Seat locations are in the original tile's
## coordinate system, independent of screen size and equipped wardrobe.
const SEATS := [
	Vector2(257,370), Vector2(253,369), Vector2(255,331),
	Vector2(264,291), Vector2(250,289), Vector2(242,287),
	Vector2(261,357), Vector2(250,338), Vector2(257,338),
	Vector2(261,338), Vector2(250,330), Vector2(259,334),
	Vector2(282,355), Vector2(254,354), Vector2(257,355),
	Vector2(277,322), Vector2(256,313), Vector2(251,305),
	Vector2(263,329), Vector2(258,332), Vector2(250,322),
	Vector2(269,306), Vector2(255,307), Vector2(257,303),
	Vector2(285,334), Vector2(255,362), Vector2(245,333),
	Vector2(285,309), Vector2(255,310), Vector2(241,308),
	Vector2(258,329), Vector2(256,327), Vector2(249,329), Vector2(260,313), Vector2(256,313),
	Vector2(273,319), Vector2(264,319), Vector2(250,320), Vector2(278,319), Vector2(259,310),
	Vector2(260,314), Vector2(254,314), Vector2(254,316), Vector2(265,305), Vector2(256,294)
]
const TILE := 512
const INSET := 4
const GENERATOR_SHEETS := {"era_piston":6, "era_crew":7, "era_technician":8}


static func texture(id: int) -> AtlasTexture:
	var i := id - 1
	if i < 30:
		return _tile(1 + floori(i / 6.0), i % 6)
	return _tile(6 + floori((i - 30) / 5.0), (i - 30) % 5)


static func generator_icon(id: String) -> AtlasTexture:
	if not GENERATOR_SHEETS.has(id): return null
	return _tile(GENERATOR_SHEETS[id], 5)


static func _tile(sheet: int, slot: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = GameCatalog.texture("eras/rooms_%d.png" % sheet)
	var origin := Vector2(slot % 3, 0 if slot < 3 else 1) * TILE
	tile.region = Rect2(origin + Vector2.ONE * INSET, Vector2.ONE * (TILE - 2 * INSET))
	tile.filter_clip = true
	return tile


static func seat(id: int, viewport: Vector2) -> Vector2:
	var scale := maxf(viewport.x, viewport.y) / (TILE - 2 * INSET)
	return viewport * 0.5 + (SEATS[id - 1] - Vector2.ONE * TILE * 0.5) * scale
