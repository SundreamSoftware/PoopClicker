class_name EraArt
extends RefCounted
## Six full-bleed paintings per sheet. Seat locations are in the original tile's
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
	Vector2(285,309), Vector2(255,310), Vector2(241,308)
]
const TILE := 512
const INSET := 4


static func texture(id: int) -> AtlasTexture:
	var i := id - 1
	var tile := AtlasTexture.new()
	tile.atlas = GameCatalog.texture("eras/rooms_%d.png" % (1 + floori(i / 6.0)))
	var origin := Vector2(i % 3, 0 if i % 6 < 3 else 1) * TILE
	tile.region = Rect2(origin + Vector2.ONE * INSET, Vector2.ONE * (TILE - 2 * INSET))
	tile.filter_clip = true
	return tile


static func seat(id: int, viewport: Vector2) -> Vector2:
	var scale := maxf(viewport.x, viewport.y) / (TILE - 2 * INSET)
	return viewport * 0.5 + (SEATS[id - 1] - Vector2.ONE * TILE * 0.5) * scale
