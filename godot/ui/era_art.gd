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
	Vector2(260,314), Vector2(254,314), Vector2(254,316), Vector2(265,305), Vector2(256,294),
	Vector2(259,319), Vector2(255,319), Vector2(246,319), Vector2(260,290), Vector2(255,290),
	Vector2(256,302), Vector2(256,305), Vector2(257,305), Vector2(258,251), Vector2(257,282),
	Vector2(262,306), Vector2(253,308), Vector2(257,303), Vector2(274,306), Vector2(257,305),
	Vector2(258,297), Vector2(256,301), Vector2(255,300), Vector2(271,311), Vector2(257,303),
	Vector2(256,301), Vector2(256,301), Vector2(255,301), Vector2(256,301), Vector2(256,301),
	Vector2(267,320), Vector2(145,320), Vector2(254,320), Vector2(267,303), Vector2(256,303),
	Vector2(271,301), Vector2(256,302), Vector2(253,302), Vector2(271,303), Vector2(256,300),
	Vector2(256,286), Vector2(255,285), Vector2(256,286), Vector2(257,267), Vector2(254,267),
	Vector2(256,316), Vector2(256,316), Vector2(255,316), Vector2(257,307), Vector2(256,265),
	Vector2(256,302), Vector2(256,302), Vector2(255,302), Vector2(256,293), Vector2(256,294),
	Vector2(257,285), Vector2(256,285), Vector2(255,285), Vector2(257,287), Vector2(256,285),
	Vector2(244,304), Vector2(254,303), Vector2(254,305), Vector2(258,294), Vector2(254,294),
	Vector2(256,304), Vector2(256,304), Vector2(256,304), Vector2(256,295), Vector2(256,295),
	Vector2(256,300), Vector2(256,282), Vector2(254,295), Vector2(256,294), Vector2(256,293),
	Vector2(256,302), Vector2(256,302), Vector2(256,301), Vector2(256,295), Vector2(256,295),
	Vector2(256,304), Vector2(256,303), Vector2(256,304), Vector2(256,294), Vector2(256,294)
]
const TILE := 512
const INSET := 4
const CHARON := 72
const GENERATOR_SHEETS := {
	"era_piston":6, "era_crew":7, "era_technician":8, "era_rocket":9,
	"era_orbit":10, "era_lunar":11, "era_mars":12, "era_geyser":13, "era_probe":14,
	"era_photon":15, "era_filter":16, "era_tug":17, "era_stellar":18, "era_relay":19,
	"era_radio":20, "era_dynamo":21, "era_tidal":22, "era_rotor":23, "era_collector":24,
}


static func texture(id: int, viewport := Vector2.ZERO) -> AtlasTexture:
	var i := id - 1
	if i < 30:
		return _tile(1 + floori(i / 6.0), i % 6)
	var tile := _tile(6 + floori((i - 30) / 5.0), (i - 30) % 5)
	if id == CHARON:
		tile.region.size.x = _charon_width(viewport)
	return tile


## Charon has two bowls. Keep the left one in frame on phones and both
## bowls visible on wide screens and in the square collection thumbnail.
static func _charon_width(viewport: Vector2) -> float:
	var full := float(TILE - 2 * INSET)
	if viewport.y <= 0: return full
	var left_bowl := SEATS[CHARON - 1].x - INSET
	return clampf(ceilf(full * viewport.x / viewport.y), left_bowl * 2.0, full)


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
	var center := Vector2.ONE * TILE * 0.5
	if id == CHARON: center.x = INSET + _charon_width(viewport) * 0.5
	return viewport * 0.5 + (SEATS[id - 1] - center) * scale
