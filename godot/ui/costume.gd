extends Node2D
## Collection art uses the same 400-unit authoring frame as the fitting room.
## Sheet, cell pairs never change the inventory IDs in existing saves.
const TILES := {
	"corny_poop": Vector2i(0, 0),
	"burrito_poop": Vector2i(0, 1),
	"taco_poop": Vector2i(0, 2),
	"office_poop": Vector2i(0, 3),
	"gamer_poop": Vector2i(0, 4),
	"cactus_poop": Vector2i(0, 5),
	"rainbow_poop": Vector2i(0, 6),
	"disco_poop": Vector2i(0, 7),
	"ghost_poop": Vector2i(0, 8),
	"zombie_poop": Vector2i(1, 0),
	"pumpkin_poop": Vector2i(1, 1),
	"santa_poop": Vector2i(1, 2),
	"unicorn_poop": Vector2i(1, 3),
	"alien_poop": Vector2i(1, 4),
	"devil_poop": Vector2i(1, 5),
	"pixel_poop": Vector2i(1, 6),
	"glitch_poop": Vector2i(1, 7),
	"nuclear_poop": Vector2i(1, 8),
	"construction_poop": Vector2i(2, 0),
	"chef_poop": Vector2i(2, 1),
	"doctor_poop": Vector2i(2, 2),
	"cowboy_poop": Vector2i(2, 3),
	"pirate_poop": Vector2i(2, 4),
	"astronaut_poop": Vector2i(2, 5),
	"viking_poop": Vector2i(2, 6),
	"samurai_poop": Vector2i(2, 7),
	"knight_poop": Vector2i(2, 8),
	"wizard_poop": Vector2i(3, 0),
	"angel_poop": Vector2i(3, 1),
	"cyber_poop": Vector2i(3, 2),
	"king_poop": Vector2i(3, 3),
	"black_hole_poop": Vector2i(3, 4),
	"holographic_poop": Vector2i(3, 5),
	"multiverse_poop": Vector2i(5, 0),
	"void_poop": Vector2i(3, 7),
	"ceo_poop": Vector2i(3, 8),
	"schrodingers_poop": Vector2i(4, 0),
	"the_final_poop": Vector2i(4, 1),
	"toilet_tycoon": Vector2i(5, 1),
	"vampire_poop": Vector2i(4, 3),
	"coffee_poop": Vector2i(4, 4),
	"time_traveller_poop": Vector2i(4, 5),
	"developer_poop": Vector2i(4, 6),
	"404_poop": Vector2i(4, 7),
}
const ACCESSORY_BOUNDS := {
	"coffee_poop": Rect2(274,262,132,132),
	"time_traveller_poop": Rect2(279,271,102,102),
	"developer_poop": Rect2(49,275,93,93),
	"404_poop": Rect2(49,275,93,93),
}
const FRAME := Rect2(0,0,400,400)
const FACTOR := 1.17
const ORIGIN := Vector2(256,475) - Vector2(200,389) * FACTOR
var id := ""
var sprite: AtlasTexture

func _init() -> void:
	position = ORIGIN
	scale = Vector2.ONE * FACTOR
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func dress(item: String) -> void:
	id = item
	if item in TILES:
		var tile: Vector2i = TILES[item]
		var region := AtlasTexture.new()
		region.atlas = GameCatalog.texture("collection/outfits_%d.webp" % tile.x)
		# Three columns per full sheet. The two replacement frames use just
		# the first two slots of a short sheet, with the same 8 px gutter.
		var cell := Vector2(tile.y % 3, floori(tile.y / 3.0))
		region.region = Rect2(cell * 416 + Vector2(8,8), FRAME.size)
		region.filter_clip = true
		sprite = region
	else:
		sprite = null
	queue_redraw()


func _draw() -> void:
	if sprite:
		draw_texture_rect(sprite, ACCESSORY_BOUNDS.get(id,FRAME), false)
