class_name RoomVariants
extends RefCounted
## Room-specific choices are permanent across resets. The default has index zero.
const OPTIONS := {
	"office_toilet": ["MAP_royal", "MAP_knight"],
	"space_loo": ["MAP_pink", "MAP_cyan"],
	"chrono_chamber": ["MAP_renovated", "MAP_original"],
	"neon_arcade_stall": ["MAP_silent", "MAP_stream"],
	"volcanic_spa_toilet": ["MAP_turquoise", "MAP_ruby"],
}

static func toggle(save: Dictionary, rooms: RoomCampaign, id: String) -> bool:
	if id != save.currentWorldId or not OPTIONS.has(id) or not rooms.status(id).complete:
		return false
	save.roomVariants[id] = 1 - int(save.roomVariants.get(id, 0))
	return true
