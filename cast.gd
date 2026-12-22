extends RefCounted
## The characters: who they are, the colour of their name, and which 3D model plays them.

const BEAR := preload("res://little-bear-idle.png")
const CHARS := preload("res://kenney_pixel-platformer/Tilemap/tilemap-characters_packed.png")

## bear: played by the bear model (actors3d/bear3d.gd). foe: a model of actors3d/foe3d.gd.
const CAST := {
	"BUNTY": {"bear": true, "color": Color(1.0, 0.75, 0.45)},
	"MISS BEAR": {"bear": true, "color": Color(1.0, 0.6, 0.9)},
	"KING BEAR": {"bear": true, "color": Color(1.0, 0.8, 0.25)},
	"REBOUND KING": {"bear": true, "color": Color(0.85, 0.5, 1.0)},
	"CAPTAIN CLANK": {"foe": "clank", "color": Color(0.4, 0.75, 1.0)},
	"DRILL SERGEANT": {"foe": "drill_boss", "color": Color(1.0, 0.45, 0.3)},
	"BLOCKHEAD": {"foe": "block", "color": Color(0.6, 0.9, 1.0)},
	"BARON VON FLAP": {"foe": "flap", "color": Color(0.8, 0.6, 1.0)},
	"BOT": {"foe": "bot", "color": Color(0.5, 0.8, 1.0)},
	"": {"color": Color(1, 0.96, 0.84)},
}


static func color(who: String) -> Color:
	return CAST.get(who, CAST[""])["color"]


static func char_tex(idx: int) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = CHARS
	a.region = Rect2(idx % 9 * 24, idx / 9 * 24, 24, 24)
	return a


## The unseen 2D stand-in a boss animates (squash, spin, shake); the 3D view copies its moves.
static func actor(who: String, px: float) -> Node2D:
	var bear: bool = CAST.get(who, CAST["BUNTY"]).get("bear", false)
	var root := Node2D.new()
	var spr := Sprite2D.new()
	spr.name = "spr"
	spr.centered = false
	if bear:
		spr.texture = BEAR
	spr.offset = Vector2(-16.5, -32) if bear else Vector2(-12, -24)
	spr.scale = Vector2(px, px)
	root.add_child(spr)
	return root
