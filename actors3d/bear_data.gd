extends RefCounted
## What the 3D bears can wear: the shop's fur colours and hats (same ids and numbers as
## skins.gd, which can't be loaded without the game's autoloads) and how each bear of the
## cast differs from Bunty.

## hue: shift round the colour wheel, sat / val: multipliers, rainbow: cycles the hue,
## shine: metallic hairs with a glint that sweeps across. costume: worn over the bear.
const SKINS := {
	"classic": {},
	"honey": {"hue": 0.05, "sat": 1.15, "val": 1.3},
	"mint": {"hue": 0.36, "sat": 0.85, "val": 1.2},
	"berry": {"hue": -0.1, "sat": 1.1, "val": 1.25},
	"ocean": {"hue": 0.55, "sat": 1.0, "val": 1.15},
	"polar": {"sat": 0.12, "val": 1.5},
	"shadow": {"hue": 0.7, "sat": 0.35, "val": 0.55},
	"rainbow": {"sat": 1.5, "val": 1.3, "rainbow": 1.0},
	"golden": {"hue": 0.04, "sat": 1.2, "val": 1.55, "shine": 0.45},
	"doomsday": {"costume": true},
}

## node: its name in models/hats.glb. press: where it flattens the fur, a ball in the head's
## own space (origin at the neck): x, y, z, radius. ears: how far they fold outward (radians).
const HATS := {
	"none": {},
	"party": {"node": "party", "press": Vector4(0.0, 0.52, 0.03, 0.13), "ears": 0.10},
	"flower": {"node": "flower", "press": Vector4(0.17, 0.47, 0.17, 0.06), "ears": 0.0},
	"bow": {"node": "bow", "press": Vector4(0.0, 0.50, 0.08, 0.09), "ears": 0.12},
	"cap": {"node": "cap", "press": Vector4(0.0, 0.42, 0.06, 0.30), "ears": 0.38},
	"shades": {"node": "shades", "press": Vector4(0.0, 0.0, 0.0, 0.0), "ears": 0.0},
	"tophat": {"node": "tophat", "press": Vector4(0.0, 0.50, 0.03, 0.22), "ears": 0.34},
	"halo": {"node": "halo", "press": Vector4(0.0, 0.0, 0.0, 0.0), "ears": 0.0, "bob": 1.0},
	"crown": {"node": "crown", "press": Vector4(0.0, 0.50, 0.03, 0.20), "ears": 0.26},
	# not in the shop
	"miss_bow": {"node": "miss_bow", "press": Vector4(0.17, 0.50, 0.08, 0.10), "ears": 0.0},
	"king_crown": {"node": "king_crown", "press": Vector4(0.0, 0.48, 0.02, 0.25), "ears": 0.42},
}

## tint multiplies the fur's finished colour, like the 2D cast's tints.
const WHO := {
	"BUNTY": {},
	"MISS BEAR": {"hat": "miss_bow", "lashes": true, "tint": Color(1.40, 1.08, 2.05), "sat": 0.84, "iris": Color(0.45, 0.12, 0.35)},
	"KING BEAR": {"hat": "king_crown", "king": true, "tint": Color(0.60, 0.44, 0.50), "sat": 0.92, "iris": Color(0.5, 0.12, 0.04)},
	"REBOUND KING": {"hat": "king_crown", "king": true, "tint": Color(0.46, 0.30, 0.92), "sat": 0.85,
		"glow": Color(0.62, 0.22, 1.0), "iris": Color(0.6, 0.2, 1.0)},
}
