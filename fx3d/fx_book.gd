extends RefCounted
## The recipes: which layers make up each effect, where, when and in which colours.
## Times are seconds at speed 1 and follow the 2D sheets, because attacks must turn dangerous exactly
## when the hit zone does (see boss.gd). Lengths are units at scale 1 (36 px).

const RECIPES := {
	# hits and claws
	"claw": "_claw", "uppercut": "_uppercut", "xslash": "_xslash", "boss_claw": "_boss_claw", "spin": "_spin",
	"hit": "_hit", "crit": "_crit", "thud": "_thud", "landing": "_landing", "slam": "_slam", "pow": "_pow",
	# small moments
	"poof": "_poof", "respawn": "_respawn", "heal": "_heal", "levelup": "_levelup", "alert": "_alert", "collect": "_collect",
	# explosions
	"boom": "_boom", "big_boom": "_big_boom", "plasma_boom": "_plasma_boom", "dark_boom": "_dark_boom", "dirt_boom": "_dirt_boom",
	# attacks
	"bolt": "_bolt", "ice_spikes": "_ice_spikes", "earth_spike": "_earth_spike", "thorns": "_thorns",
	"flame_pillar": "_flame_pillar", "meteor": "_meteor", "quake": "_quake", "zap": "_zap", "thunderclap": "_thunderclap",
	"snow_burst": "_snow_burst", "charge": "_charge", "mana_burst": "_mana_burst", "summon": "_summon",
	# celebration
	"firework": "_firework", "confetti": "_confetti", "holy_pillar": "_holy_pillar", "splash": "_splash",
	# loops
	"stunned": "_stunned", "portal": "_portal", "rune": "_rune", "orb": "_orb", "flame_jet": "_flame_jet", "torch": "_torch",
	"fireball": "_fireball", "ice_lance": "_ice_lance", "plasma": "_plasma", "saw": "_saw", "arc": "_arc",
	"ball_lightning": "_ball_lightning", "shadow_flames": "_shadow_flames", "sunburst": "_sunburst",
	"butterfly": "_butterfly", "bird": "_bird", "bat": "_bat", "wisp": "_wisp",
	"star": "_star", "heart": "_heart", "gem": "_gem", "shard": "_shard",
}

## Which meshes each shader is used with (for warming up).
const PAIRS := {
	"puffs": ["swarm"], "bits": ["swarm"], "chunks": ["rocks", "shards", "drops", "papers"], "flare": ["quad"],
	"ring": ["floor", "wall"], "beam": ["tube"], "flame": ["flames", "flame_ring"], "slash": ["claws"],
	"rune": ["floor"], "crack": ["floor"], "spike": ["stone_spikes", "ice_spikes", "thorns", "lance"], "bolt": ["bolts"],
	"orb": ["sphere", "dome"], "solid": ["star", "mark", "burst", "pow_text", "level_text"], "saw": ["saw"],
	"critter": ["butterfly", "bird", "bat"], "wisp": ["sphere"], "splash": ["crown"], "ripple": ["quad"], "trail": ["quad"],
}

# flags of the swarm shaders
const LOOP := 1.0
const AROUND_Z := 2.0
const FLOOR := 4.0
const BOUNCE := 8.0

const FIRE := Color(1.0, 0.56, 0.13, 1.5)
const DUST := Color(0.80, 0.70, 0.57)
const DUST_OLD := Color(0.70, 0.64, 0.57)
const SOOT := Color(0.30, 0.27, 0.27)


## Shorthand for a colour with a strength in its last slot.
static func _c(c: Color, strength: float) -> Color:
	return Color(c.r, c.g, c.b, strength)


static func _share(count: float) -> float:
	return count / 96.0


# ------------------------------------------------------------------ building blocks

## Soft lit smoke. count puffs, sizes are radii.
static func _smoke(n: Node3D, o: Dictionary, count: int, move: Vector4, aim: Vector4, area: Vector4, r0: float, r1: float,
		a: Color, b: Color, more := {}) -> MeshInstance3D:
	var p := {"move": move, "aim": aim, "area": area, "size": Vector4(r0, r1, more.get("uneven", 0.35), _share(count)),
		"extra": Vector4(more.get("spread", 0.03), more.get("swirl", 0.0), more.get("radial", 0.0), more.get("flags", FLOOR)),
		"col_a": a, "col_b": b, "hot": more.get("hot", Color(1, 0.3, 0.05, 0.0)),
		"burn": Vector4(more.get("burn", 0.0), more.get("first", 0.0), more.get("last", 1.0), more.get("swell", 2.2))}
	return n.puffs(o, p)


## Streaking sparks: a = young colour (alpha = brightness), b = old colour.
static func _sparks(n: Node3D, o: Dictionary, count: int, move: Vector4, aim: Vector4, area: Vector4, width: float,
		a: Color, b: Color, more := {}) -> MeshInstance3D:
	var p := {"move": move, "aim": aim, "area": area,
		"size": Vector4(width, width * more.get("end", 0.45), 0.4, _share(count)),
		"extra": Vector4(more.get("spread", 0.02), more.get("swirl", 0.0), more.get("radial", 0.0), more.get("flags", FLOOR)),
		"col_a": a, "col_b": b,
		"look": Vector4(more.get("kind", 0.0), more.get("stretch", 0.075), more.get("flicker", 0.0), more.get("body", 0.75))}
	return n.bits(o, p)


## Four-pointed twinkles.
static func _twinkles(n: Node3D, o: Dictionary, count: int, move: Vector4, aim: Vector4, area: Vector4, r: float,
		a: Color, b: Color, more := {}) -> MeshInstance3D:
	var m := {"kind": 1.0, "flicker": 0.8, "end": 0.7, "flags": 0.0, "spread": 0.1}
	m.merge(more, true)
	return _sparks(n, o, count, move, aim, area, r, a, b, m)


## Tumbling lit pieces that bounce on the floor.
static func _debris(n: Node3D, what: String, o: Dictionary, count: int, move: Vector4, aim: Vector4, area: Vector4, r: float,
		a: Color, b: Color, more := {}) -> MeshInstance3D:
	var p := {"move": move, "aim": aim, "area": area, "size": Vector4(r, r * 0.8, more.get("uneven", 0.55), count / (90.0 if what == "papers" else 28.0)),
		"extra": Vector4(more.get("spread", 0.03), 0.0, more.get("radial", 0.0), more.get("flags", BOUNCE)),
		"col_a": _c(a, more.get("rough", 0.9)), "col_b": _c(b, more.get("glow", 0.0)),
		"look": Vector4(more.get("kind", 0.0), more.get("spin", 9.0), more.get("flutter", 0.0), 0.0)}
	return n.chunks(what, o, p)


## Flash: kind 0 ball, 1 star, 2 halo, 3 god rays, 4 cross glint.
static func _flash(n: Node3D, kind: int, at: Vector3, from: float, time: float, r0: float, r1: float, core: Color, edge: Color,
		more := {}) -> MeshInstance3D:
	return n.flare({"at": at, "from": from, "life": time, "order": more.get("order", 2.0), "reach": r1 + 1.0}, {
		"form": Vector4(kind, r0, r1, more.get("spin", 0.0)),
		"rays": Vector4(more.get("count", 9.0), more.get("thin", 0.55), more.get("uneven", 0.6), more.get("rise", 0.5)),
		"core": core, "edge": edge,
		"beat": Vector4(more.get("fade_in", 0.02), more.get("fade_out", 0.8), more.get("pulse", 0.0), more.get("pull", 0.35))})


## Shock ring, flat on the floor unless flat is false. radius in units.
static func _shock(n: Node3D, at: Vector3, from: float, time: float, radius: float, core: Color, edge: Color, more := {}) -> MeshInstance3D:
	return n.ring({"at": at, "from": from, "life": time, "size": radius, "order": more.get("order", -1.0), "reach": 1.3,
		"turn": more.get("turn", Vector3.ZERO)}, {
		"ring": Vector4(more.get("start", 0.08), 0.95, more.get("wide", 0.42), more.get("thin", 0.07)), "core": core, "edge": edge,
		"look": Vector4(more.get("ease", 3.0), more.get("rag", 0.6), 1.0 if more.get("flat", true) else 0.0, more.get("streaks", 1.0))},
		more.get("flat", true))


static func _cracks(n: Node3D, from: float, time: float, size: Vector3, hot: Color, more := {}) -> MeshInstance3D:
	return n.layer("crack", "floor", {"at": Vector3(0, 0.025, 0), "from": from, "life": time, "size": size, "order": -2.0, "reach": 1.3}, {
		"hot": hot, "dark": more.get("dark", Color(0.10, 0.08, 0.07, 0.8)),
		"look": Vector4(1.0 if more.get("long", false) else 0.0, more.get("spread", 0.12), more.get("glow", 0.5), more.get("fade", 0.4))})


static func _tube(n: Node3D, at: Vector3, from: float, time: float, tube: Vector4, core: Color, edge: Color, more := {}) -> MeshInstance3D:
	return n.layer("beam", "tube", {"at": at, "from": from, "life": time, "order": more.get("order", 0.5), "reach": 14.0}, {
		"tube": tube, "core": core, "edge": edge,
		"flow": Vector4(more.get("streaks", 5.0), more.get("speed", 1.2), more.get("streaky", 0.6), more.get("flare", 1.0)),
		"beat": Vector4(more.get("fade_in", 0.1), more.get("fade_out", 0.4), more.get("soft", 0.5), more.get("middle", 0.5))})


## Three claw marks crossing `at`, `long` units long, swept in direction `angle` (0 = straight down,
## + turns counter-clockwise). bow: radius of the curve.
static func _claws(n: Node3D, at: Vector3, angle: float, long: float, bow: float, wide: float, gap: float, from: float, time: float,
		hot: Color, edge: Color, more := {}) -> MeshInstance3D:
	var half := long / bow * 0.5
	var up: bool = more.get("up", false)
	var base := Basis(Vector3.UP, more.get("yaw", 0.0)) * Basis(Vector3.RIGHT, more.get("pitch", 0.0)) * Basis(Vector3.BACK, angle)
	var m: MeshInstance3D = n.layer("slash", "claws", {"from": from, "life": time, "order": 1.5, "reach": bow + 4.0}, {
		"arc": Vector4(bow, -half if up else half, half if up else -half, wide),
		"fan": Vector4(gap, more.get("stagger", 0.10) / bow * (-1.0 if up else 1.0), more.get("delay", 0.10), more.get("bulge", 0.35)),
		"sweep": Vector4(more.get("swing", 0.28), more.get("hold", 0.38), 0.0, 0.0), "hot": hot, "edge": edge})
	m.basis = base
	m.position = at - base * Vector3(bow, 0, 0)
	return m


# ------------------------------------------------------------------ hits and claws

static func _claw(n: Node3D, _o: Dictionary) -> void:
	_claws(n, Vector3(1.02, 0.72, 0.25), 0.12, 1.75, 1.35, 0.24, 0.30, 0.0, 0.42, Color(1.0, 0.62, 0.10, 2.6), Color(0.82, 0.13, 0.02, 0.92), {"yaw": 0.30})
	_sparks(n, {"at": Vector3(1.0, 0.25, 0.3), "from": 0.09, "life": 0.38, "order": 2.0}, 16, Vector4(2.5, 8.0, 5.0, -7.0),
		Vector4(0.45, -0.55, 0.1, 0.35), Vector4(0.45, 0.1, 0.1, 0), 0.045, Color(1, 0.85, 0.4, 2.4), Color(1, 0.3, 0.04, 1.4))
	_flash(n, 4, Vector3(1.18, 0.02, 0.35), 0.09, 0.16, 0.2, 0.62, Color(1, 0.96, 0.8, 2.4), Color(1, 0.6, 0.15, 0.7))


static func _uppercut(n: Node3D, _o: Dictionary) -> void:
	_claws(n, Vector3(1.02, 1.02, 0.25), 0.42, 2.5, 1.12, 0.26, 0.27, 0.0, 0.44, Color(1.0, 0.74, 0.14, 2.6), Color(0.90, 0.24, 0.02, 0.92),
		{"up": true, "yaw": 0.25, "swing": 0.30})
	var top := Vector3(0.50, 1.95, 0.35)
	_flash(n, 1, top, 0.11, 0.26, 0.25, 0.85, Color(1, 0.97, 0.8, 2.6), Color(1, 0.60, 0.10, 0.85), {"count": 8.0, "uneven": 0.4, "thin": 0.6, "spin": 1.5})
	_flash(n, 2, top, 0.13, 0.28, 0.15, 0.9, Color(1, 0.95, 0.75, 1.6), Color(1, 0.65, 0.15, 0.5), {"rise": 1.0})
	_sparks(n, {"at": top, "from": 0.12, "life": 0.5, "order": 2.0}, 20, Vector4(2.5, 7.0, 4.0, -6.0), Vector4(0.1, 1.0, 0.1, 0.65),
		Vector4(0.1, 0.1, 0.1, 0), 0.045, Color(1, 0.9, 0.5, 2.4), Color(1, 0.4, 0.05, 1.4))
	_smoke(n, {"at": Vector3(0.7, 0.08, 0.1), "life": 0.5, "order": -0.5}, 5, Vector4(0.6, 1.8, 4.0, 0.4), Vector4(0.3, 0.6, 0, 0.6),
		Vector4(0.25, 0.02, 0.15, 0), 0.10, 0.28, _c(DUST, 0.75), _c(DUST_OLD, 0.5))


static func _xslash(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(1.05, 0.88, 0.25)
	var hot := Color(1.0, 0.16, 0.46, 2.7)
	var edge := Color(0.50, 0.01, 0.22, 0.94)
	_claws(n, at, 0.80, 2.45, 2.3, 0.28, 0.32, 0.0, 0.40, hot, edge, {"yaw": 0.25, "swing": 0.24})
	_claws(n, at + Vector3(0, 0, 0.12), -0.80, 2.45, 2.3, 0.28, 0.32, 0.10, 0.44, hot, edge, {"up": true, "yaw": 0.25, "swing": 0.24})
	_flash(n, 1, at + Vector3(0, 0, 0.2), 0.12, 0.20, 0.35, 1.35, Color(1, 0.93, 0.96, 3.0), Color(1, 0.18, 0.45, 0.8), {"count": 10.0})
	_flash(n, 4, at + Vector3(0, 0, 0.25), 0.12, 0.24, 0.5, 1.9, Color(1, 0.96, 0.98, 2.4), Color(1, 0.35, 0.6, 0.5))
	_sparks(n, {"at": at, "from": 0.12, "life": 0.55, "order": 2.0}, 30, Vector4(3.0, 11.0, 4.5, -7.0), Vector4(0.6, 0.35, 0.1, 0.75),
		Vector4(0.1, 0.1, 0.1, 0), 0.05, Color(1, 0.8, 0.75, 2.6), Color(1, 0.12, 0.30, 1.6))
	n.ripple(at, 1.7, 0.020, 0.12, 0.30)
	n.light(Color(1, 0.4, 0.6), 3.0, 5.0, at + Vector3(0, 0, 0.8), 0.10, 0.22)


## The king's giant swipe. Dangerous from 0.20 to 0.58 (0.12 to 0.34 s at speed 1.7).
static func _boss_claw(n: Node3D, _o: Dictionary) -> void:
	_flash(n, 4, Vector3(0.55, 2.35, 0.5), 0.0, 0.24, 0.1, 0.8, Color(1, 0.95, 0.8, 2.6), Color(1, 0.45, 0.10, 0.6), {"spin": 3.0})
	_sparks(n, {"at": Vector3(0.55, 2.35, 0.4), "life": 0.20, "order": 1.0}, 12, Vector4(-0.2, 0.2, 1.0, 0.0), Vector4(0, 1, 0, 1),
		Vector4(0.7, 0.7, 0.4, 2), 0.05, Color(1, 0.7, 0.3, 1.8), Color(1, 0.4, 0.1, 1.4), {"kind": 2.0, "radial": -1.0, "flags": 0.0})
	_claws(n, Vector3(1.72, 1.36, 0.35), 0.42, 3.6, 2.0, 0.52, 0.56, 0.16, 0.56, Color(1.0, 0.36, 0.08, 2.8), Color(0.42, 0.01, 0.05, 0.95),
		{"yaw": 0.28, "swing": 0.24, "hold": 0.45, "bulge": 0.7, "stagger": 0.25})
	var low := Vector3(1.75, 0.0, 0.2)
	_shock(n, Vector3(1.75, 0.04, 0), 0.30, 0.45, 1.9, Color(1, 0.8, 0.55, 2.0), Color(0.95, 0.30, 0.08, 0.55))
	_sparks(n, {"at": low + Vector3(0, 0.15, 0.1), "from": 0.27, "life": 0.6, "order": 2.0}, 38, Vector4(4.0, 13.0, 4.0, -9.0), Vector4(0.35, 1.0, 0.1, 0.55),
		Vector4(0.8, 0.05, 0.2, 0), 0.055, Color(1, 0.8, 0.4, 2.8), Color(1, 0.22, 0.04, 1.8))
	_smoke(n, {"at": low + Vector3(0, 0.15, 0), "from": 0.28, "life": 0.95, "order": -0.5}, 12, Vector4(0.8, 3.0, 3.5, 0.5), Vector4(0, 0.5, 0, 0.8),
		Vector4(1.0, 0.05, 0.25, 0), 0.22, 0.62, Color(0.55, 0.46, 0.44, 0.9), Color(0.42, 0.38, 0.40, 0.7), {"burn": 0.18, "hot": Color(1, 0.30, 0.06, 1.2)})
	_debris(n, "rocks", {"at": low + Vector3(0, 0.1, 0), "from": 0.28, "life": 0.9}, 14, Vector4(2.5, 6.0, 0.4, -16.0), Vector4(0.2, 1, 0.1, 0.5),
		Vector4(0.8, 0.02, 0.2, 0), 0.085, Color(0.45, 0.38, 0.36), Color(0.28, 0.22, 0.22))
	n.ripple(Vector3(1.7, 1.1, 0.3), 2.4, 0.022, 0.24, 0.36)
	n.light(Color(1, 0.45, 0.2), 4.0, 7.0, Vector3(1.7, 1.0, 1.2), 0.18, 0.35)


static func _spin(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0.1, 0.72, 0)
	for i in 2:
		var m: MeshInstance3D = n.layer("slash", "claws", {"from": i * 0.05, "life": 0.50, "order": 1.5, "at": at + Vector3(0, i * 0.12 - 0.06, 0), "reach": 3.0,
			"turn": Vector3(-1.32, 0.14, 0)}, {"arc": Vector4(1.42, 3.6 + i * 2.0, -2.6 + i * 2.0, 0.34), "fan": Vector4(0.16, 0.25, 0.10, 0.0),
			"sweep": Vector4(0.42, 0.45, 0, 0), "hot": Color(0.18, 0.72, 1.0, 2.6), "edge": Color(0.02, 0.16, 0.62, 0.92)})
		m.sorting_offset = 1.5
	_twinkles(n, {"at": at, "from": 0.08, "life": 0.6, "order": 2.0}, 14, Vector4(0.5, 2.0, 3.0, 0.0), Vector4(0, 0.2, 0, 0.6), Vector4(1.5, 0.15, 1.5, 1), 0.16,
		Color(0.8, 0.95, 1, 2.0), Color(0.3, 0.7, 1, 1.4), {"radial": 0.7})
	_shock(n, Vector3(0.1, 0.05, 0), 0.05, 0.4, 1.8, Color(0.8, 0.95, 1, 1.4), Color(0.25, 0.65, 1, 0.4))


static func _hit(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.22, 0.3)
	_flash(n, 1, at, 0.0, 0.17, 0.35, 0.92, Color(1, 0.97, 0.82, 3.0), Color(1, 0.55, 0.08, 0.9), {"count": 8.0, "uneven": 0.75, "rise": 0.4})
	_flash(n, 2, at, 0.02, 0.22, 0.15, 0.78, Color(1, 0.97, 0.85, 1.6), Color(1, 0.6, 0.15, 0.5), {"rise": 1.0})
	_sparks(n, {"at": at, "life": 0.42, "order": 2.0}, 18, Vector4(3.0, 11.0, 6.0, -8.0), Vector4(1.0, 0.25, 0.15, 0.55), Vector4(0.05, 0.05, 0.05, 0),
		0.048, Color(1, 0.88, 0.5, 2.6), Color(1, 0.32, 0.04, 1.5))


static func _crit(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.30, 0.35)
	_flash(n, 0, at, 0.0, 0.14, 0.5, 1.15, Color(1, 0.98, 0.9, 2.6), Color(1, 0.65, 0.15, 0.8))
	_flash(n, 1, at, 0.0, 0.30, 0.6, 1.75, Color(1, 0.97, 0.82, 3.2), Color(1, 0.50, 0.06, 0.92), {"count": 11.0, "uneven": 0.7, "rise": 0.3, "spin": 0.6})
	_flash(n, 4, at + Vector3(0, 0, 0.1), 0.05, 0.36, 0.9, 2.3, Color(1, 0.98, 0.9, 2.6), Color(1, 0.7, 0.2, 0.5))
	_shock(n, at, 0.03, 0.42, 1.7, Color(1, 0.95, 0.75, 2.2), Color(1, 0.55, 0.08, 0.7), {"flat": false, "wide": 0.35, "thin": 0.05})
	_sparks(n, {"at": at, "life": 0.75, "order": 2.0}, 42, Vector4(3.0, 14.0, 4.5, -9.0), Vector4(0.6, 0.4, 0.1, 0.85), Vector4(0.1, 0.1, 0.1, 0),
		0.055, Color(1, 0.88, 0.5, 2.8), Color(1, 0.30, 0.04, 1.8))
	_twinkles(n, {"at": at, "from": 0.05, "life": 0.7, "order": 2.2}, 9, Vector4(0.8, 3.5, 3.0, -1.0), Vector4(0, 0.2, 0, 1), Vector4(0.3, 0.3, 0.2, 0), 0.22,
		Color(1, 0.97, 0.8, 2.0), Color(1, 0.8, 0.3, 1.6))
	n.ripple(at, 2.0, 0.026, 0.0, 0.34)
	n.light(Color(1, 0.75, 0.35), 4.0, 6.0, Vector3(0, 0.4, 1.0), 0.0, 0.25)


static func _thud(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.30, 0.2)
	_flash(n, 1, at, 0.0, 0.16, 0.4, 1.0, Color(1, 1, 0.95, 2.2), Color(1, 0.85, 0.6, 0.9), {"count": 7.0, "uneven": 0.3, "thin": 0.7})
	_smoke(n, {"at": Vector3(0, 0.22, 0), "from": 0.02, "life": 0.85, "order": 0.0}, 13, Vector4(1.4, 3.6, 4.5, 0.5), Vector4(0, 0.15, 0, 0.5), Vector4(0.3, 0.08, 0.2, 1),
		0.16, 0.46, _c(DUST, 0.95), _c(DUST_OLD, 0.7), {"radial": 0.85})
	_debris(n, "rocks", {"at": Vector3(0, 0.2, 0), "life": 0.85}, 8, Vector4(2.0, 4.5, 0.3, -15.0), Vector4(0, 1, 0, 0.65), Vector4(0.25, 0.05, 0.15, 0),
		0.07, Color(0.55, 0.45, 0.36), Color(0.36, 0.28, 0.22))


static func _landing(n: Node3D, _o: Dictionary) -> void:
	_shock(n, Vector3(0, 0.04, 0), 0.0, 0.42, 1.75, Color(1, 0.98, 0.92, 1.3), Color(0.92, 0.86, 0.74, 0.55), {"wide": 0.5})
	_smoke(n, {"at": Vector3(0, 0.12, 0), "life": 0.95, "order": 0.0}, 14, Vector4(1.6, 4.2, 4.5, 0.35), Vector4(0, 0.10, 0, 0.35), Vector4(0.35, 0.03, 0.2, 1),
		0.14, 0.42, _c(DUST, 0.95), _c(DUST_OLD, 0.65), {"radial": 0.9})
	_debris(n, "rocks", {"at": Vector3(0, 0.1, 0), "life": 0.8}, 9, Vector4(1.8, 4.2, 0.3, -15.0), Vector4(0, 1, 0, 0.6), Vector4(0.5, 0.02, 0.2, 0), 0.055,
		Color(0.55, 0.45, 0.38), Color(0.36, 0.28, 0.24))
	_cracks(n, 0.0, 1.1, Vector3(0.95, 1, 0.8), Color(1, 0.7, 0.35, 0.5), {"glow": 0.22})


static func _slam(n: Node3D, _o: Dictionary) -> void:
	_flash(n, 0, Vector3(0, 0.25, 0.4), 0.0, 0.16, 0.6, 1.7, Color(1, 0.97, 0.88, 2.4), Color(1, 0.75, 0.35, 0.75))
	_flash(n, 4, Vector3(0, 0.2, 0.5), 0.0, 0.22, 0.8, 2.6, Color(1, 0.98, 0.9, 2.2), Color(1, 0.7, 0.3, 0.4))
	_shock(n, Vector3(0, 0.05, 0), 0.0, 0.62, 3.3, Color(1, 0.95, 0.8, 2.4), Color(1, 0.62, 0.22, 0.65), {"wide": 0.4, "ease": 3.4})
	_tube(n, Vector3.ZERO, 0.02, 0.50, Vector4(0.4, 2.9, 0.75, 0.30), Color(1, 0.93, 0.75, 1.5), Color(1, 0.55, 0.2, 0.4),
		{"middle": 0.35, "streaks": 14.0, "soft": 0.9, "fade_in": 0.05, "fade_out": 0.6, "speed": 4.0})
	_cracks(n, 0.0, 1.7, Vector3(1.9, 1, 1.5), Color(1, 0.45, 0.10, 1.8), {"glow": 0.42})
	_smoke(n, {"at": Vector3(0, 0.18, 0), "life": 1.5, "order": 0.2}, 22, Vector4(3.0, 7.5, 4.2, 0.45), Vector4(0, 0.12, 0, 0.3), Vector4(0.5, 0.04, 0.3, 1),
		0.24, 0.80, _c(DUST, 0.98), _c(DUST_OLD, 0.75), {"radial": 0.9})
	_smoke(n, {"at": Vector3(0, 0.2, -0.1), "from": 0.03, "life": 1.7, "order": -0.4}, 12, Vector4(1.2, 4.6, 3.0, 0.55), Vector4(0, 1, 0, 0.30), Vector4(0.35, 0.1, 0.2, 0),
		0.28, 0.80, Color(0.68, 0.58, 0.47, 0.95), Color(0.62, 0.55, 0.50, 0.7))
	_debris(n, "rocks", {"at": Vector3(0, 0.15, 0), "life": 1.25}, 26, Vector4(3.5, 9.0, 0.35, -17.0), Vector4(0, 1, 0.05, 0.52), Vector4(0.6, 0.03, 0.25, 0), 0.10,
		Color(0.56, 0.46, 0.38), Color(0.34, 0.27, 0.23))
	_sparks(n, {"at": Vector3(0, 0.15, 0.1), "life": 0.6, "order": 2.0}, 26, Vector4(4.0, 11.0, 4.0, -8.0), Vector4(0, 1, 0, 0.6), Vector4(0.4, 0.05, 0.2, 0),
		0.045, Color(1, 0.85, 0.5, 2.2), Color(1, 0.4, 0.08, 1.4))
	n.ripple(Vector3(0, 0.6, 0.3), 3.2, 0.026, 0.0, 0.42)
	n.light(Color(1, 0.8, 0.5), 3.5, 7.0, Vector3(0, 0.5, 1.4), 0.0, 0.25)


## Comic plate with real letters.
static func _pow(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.05, 0.95)
	var plate: MeshInstance3D = n.layer("solid", "burst", {"at": at, "life": 1.0, "reach": 3.0}, {
		"col_a": Color(1, 0.90, 0.16, 0.35), "col_b": Color(1.0, 0.72, 0.05, 0.4), "span": Vector4(0.2, 1.0, 1, 0)})
	var inner: MeshInstance3D = n.layer("solid", "burst", {"at": at + Vector3(0, 0, 0.13), "life": 1.0, "reach": 3.0}, {
		"col_a": Color(0.95, 0.16, 0.03, 0.35), "col_b": Color(1.0, 0.50, 0.05, 0.4), "span": Vector4(0.2, 0.9, 1, 0)})
	var text: MeshInstance3D = n.layer("solid", "pow_text", {"at": at + Vector3(0, 0, 0.36), "life": 1.0, "reach": 3.0}, {
		"col_a": Color(1, 1, 1, 0.45), "col_b": Color(1.0, 0.93, 0.70, 0.3), "span": Vector4(-0.25, 0.2, 2, 0)})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var out := 1.0 - smoothstep(0.80, 0.98, t)
		var k := _pop(t / 0.20) * out
		var k2 := _pop((t - 0.05) / 0.20) * out
		var k3 := _pop((t - 0.09) / 0.22) * out
		var beat := 1.0 + 0.035 * sin(t * 26.0) * out
		plate.scale = Vector3.ONE * maxf(1.30 * k * beat, 0.001)
		plate.rotation = Vector3(0, sin(t * 9.0) * 0.10, -0.10 + 0.06 * sin(t * 7.0))
		inner.scale = Vector3.ONE * maxf(0.90 * k2, 0.001)
		inner.rotation = Vector3(0, sin(t * 9.0) * 0.10, 0.22)
		text.scale = Vector3.ONE * maxf(1.0 * k3 * beat, 0.001)
		text.rotation = Vector3(0, sin(t * 9.0) * 0.14, 0.09))
	_shock(n, at + Vector3(0, 0, -0.1), 0.02, 0.40, 2.3, Color(1, 0.97, 0.8, 1.6), Color(1, 0.75, 0.15, 0.5), {"flat": false, "wide": 0.25, "thin": 0.04})
	_sparks(n, {"at": at, "life": 0.6, "order": 2.0}, 24, Vector4(5.0, 11.0, 4.0, -4.0), Vector4(0, 0, 0, 1), Vector4(0.9, 0.7, 0.1, 2), 0.06,
		Color(1, 0.9, 0.4, 2.2), Color(1, 0.45, 0.05, 1.6), {"radial": 0.8, "flags": 0.0})
	_twinkles(n, {"at": at + Vector3(0, 0, 0.3), "from": 0.7, "life": 0.55, "order": 2.0}, 9, Vector4(0.6, 1.8, 2.0, 0.0), Vector4(0, 0, 0, 1), Vector4(1.0, 0.8, 0.1, 2), 0.2,
		Color(1, 1, 0.85, 1.8), Color(1, 0.8, 0.2, 1.4), {"radial": 0.8})


static func _pop(x: float) -> float:
	x = clampf(x, 0.0, 1.0) - 1.0
	return maxf(1.0 + 2.9 * x * x * x + 1.9 * x * x, 0.0)


# ------------------------------------------------------------------ small moments

static func _poof(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.55, 0.1)
	_flash(n, 0, at, 0.0, 0.14, 0.4, 1.0, Color(1, 1, 1, 1.8), Color(0.75, 0.75, 1.0, 0.35))
	_smoke(n, {"at": at, "life": 1.05, "order": 0.5}, 17, Vector4(1.0, 3.6, 5.0, 0.55), Vector4(0, 0.2, 0, 0.95), Vector4(0.20, 0.20, 0.15, 0),
		0.26, 0.52, Color(0.97, 0.95, 1.0, 1.0), Color(0.84, 0.82, 0.95, 0.9), {"last": 0.92, "swell": 3.0})
	_twinkles(n, {"at": at + Vector3(0, 0.1, 0.4), "from": 0.05, "life": 0.95, "order": 2.0}, 10, Vector4(1.2, 3.4, 3.0, 0.4), Vector4(0, 0.5, 0, 0.9),
		Vector4(0.3, 0.3, 0.2, 0), 0.20, Color(1, 0.95, 0.6, 2.0), Color(1, 0.75, 0.25, 1.6))


static func _respawn(n: Node3D, _o: Dictionary) -> void:
	var mint := Color(0.25, 0.95, 0.72)
	_tube(n, Vector3.ZERO, 0.0, 1.75, Vector4(0.12, 0.62, 7.5, 7.5), _c(Color(0.92, 1, 0.97), 1.5), _c(mint, 0.45),
		{"middle": 0.25, "streaks": 6.0, "fade_in": 0.06, "fade_out": 0.45, "soft": 0.8, "speed": -2.0})
	_tube(n, Vector3.ZERO, 0.02, 0.75, Vector4(0.10, 0.40, 7.5, 7.5), _c(Color(1, 1, 1), 2.4), _c(mint, 0.8),
		{"middle": 1.0, "streaks": 3.0, "streaky": 0.3, "fade_in": 0.08, "fade_out": 0.7, "soft": 0.8, "speed": -3.0, "order": 0.8})
	for i in 3:
		_shock(n, Vector3(0, 0.04, 0), 0.10 + i * 0.28, 0.60, 1.55, Color(0.9, 1, 0.97, 1.8), _c(mint, 0.45), {"wide": 0.22, "thin": 0.05, "ease": 2.0})
	_twinkles(n, {"at": Vector3(0, 0.05, 0.1), "from": 0.12, "life": 1.7, "order": 1.5}, 24, Vector4(0.4, 1.8, 0.6, 0.8), Vector4(0, 1, 0, 0.15), Vector4(0.65, 0.1, 0.5, 1), 0.15,
		Color(0.9, 1, 0.95, 2.0), _c(mint, 1.6), {"spread": 0.6, "swirl": 1.6})
	_flash(n, 0, Vector3(0, 0.5, 0.3), 0.05, 0.5, 0.6, 1.6, Color(0.95, 1, 0.98, 1.6), _c(mint, 0.4))
	n.light(Color(0.5, 1, 0.85), 3.0, 6.0, Vector3(0, 0.9, 1.0), 0.0, 0.8)


static func _heal(n: Node3D, _o: Dictionary) -> void:
	var gold := Color(1.0, 0.74, 0.28)
	n.layer("flame", "flame_ring", {"at": Vector3(0, 0.0, 0), "from": 0.0, "life": 1.35, "order": 0.6, "reach": 3.0}, {
		"fire": Vector4(0.26, 0.66, 0.02, 0.10), "form": Vector4(0, 0.52, 0, 1), "hot": Color(1.0, 0.80, 0.36, 0.95), "edge": Color(1.0, 0.55, 0.10, 0.8), "grow": Vector4(0.30, 0.45, 0, 0)})
	for i in 2:
		var halo: MeshInstance3D = _shock(n, Vector3(0, 0.1, 0), 0.20 + i * 0.28, 0.75, 0.80, Color(1, 0.98, 0.85, 1.7), _c(gold, 0.55), {"start": 0.9, "wide": 0.20, "thin": 0.10})
		n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
			halo.position.y = 0.1 + 1.55 * smoothstep(0.0, 1.0, (t - 0.20 - i * 0.28) / 0.70))
	_shock(n, Vector3(0, 0.04, 0), 0.0, 0.7, 1.35, Color(1, 0.98, 0.85, 1.6), _c(gold, 0.5), {"wide": 0.3})
	_tube(n, Vector3.ZERO, 0.05, 1.3, Vector4(0.35, 0.58, 1.6, 2.1), Color(1, 0.97, 0.82, 0.9), _c(gold, 0.22), {"middle": 0.4, "streaks": 7.0, "streaky": 0.9, "soft": 1.0})
	_twinkles(n, {"at": Vector3(0, 0.1, 0.1), "from": 0.05, "life": 1.65, "order": 1.5}, 22, Vector4(0.7, 1.7, 0.5, 0.2), Vector4(0, 1, 0, 0.12), Vector4(0.55, 0.05, 0.45, 1), 0.17,
		Color(1, 1, 0.88, 2.0), _c(gold, 1.8), {"spread": 0.75, "swirl": 2.6})


static func _levelup(n: Node3D, _o: Dictionary) -> void:
	var gold := Color(1.0, 0.70, 0.12)
	_tube(n, Vector3.ZERO, 0.0, 1.5, Vector4(0.2, 0.62, 4.2, 4.2), Color(1, 0.97, 0.8, 1.5), _c(gold, 0.42),
		{"middle": 0.35, "streaks": 8.0, "streaky": 0.95, "speed": 3.0, "fade_in": 0.08, "fade_out": 0.5, "soft": 0.9})
	_shock(n, Vector3(0, 0.04, 0), 0.0, 0.7, 1.9, Color(1, 0.97, 0.8, 2.0), _c(gold, 0.55), {"wide": 0.3})
	for i in 2:
		var hoop := _shock(n, Vector3(0, 0.1, 0), 0.10 + i * 0.35, 0.9, 0.95, Color(1, 0.97, 0.8, 2.0), _c(gold, 0.55), {"wide": 0.12, "thin": 0.10, "start": 0.72, "rag": 0.1, "order": 0.9})
		hoop.set_instance_shader_parameter("look", Vector4(2.0, 0.1, 0.0, 1.0))
		n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
			hoop.position.y = 0.05 + 2.3 * smoothstep(0.0, 0.9, t - 0.10 - i * 0.35))
	_twinkles(n, {"at": Vector3(0, 0.05, 0.1), "from": 0.05, "life": 2.3, "order": 1.5}, 34, Vector4(1.0, 3.6, 0.9, 0.1), Vector4(0, 1, 0, 0.10), Vector4(0.6, 0.1, 0.45, 1), 0.17,
		Color(1, 1, 0.85, 2.0), _c(gold, 1.8), {"spread": 1.2, "swirl": 1.2})
	var word: MeshInstance3D = n.layer("solid", "level_text", {"at": Vector3(0, 2.75, 0.5), "from": 0.30, "life": 2.35, "reach": 4.0}, {
		"col_a": Color(1, 0.95, 0.45, 0.45), "col_b": Color(1.0, 0.50, 0.04, 0.22), "span": Vector4(-0.28, 0.25, 2, 0.35)})
	_flash(n, 3, Vector3(0, 2.75, 0.1), 0.35, 2.2, 0.8, 2.6, Color(1, 0.97, 0.8, 1.3), _c(gold, 0.35), {"order": -0.5, "rise": 0.15, "fade_out": 0.3, "fade_in": 0.1})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var a := t - 0.30
		var k := _pop(a / 0.32) * (1.0 - smoothstep(2.05, 2.32, a))
		word.scale = Vector3(1, 1, 1) * maxf(0.92 * k, 0.001)
		word.rotation = Vector3(-0.05, sin(a * 2.6) * 0.22, 0.0)
		word.position.y = 2.75 + 0.06 * sin(a * 4.0))
	n.light(Color(1, 0.8, 0.35), 3.0, 6.0, Vector3(0, 1.0, 1.0), 0.0, 0.6)


## "!" over somebody's head.
static func _alert(n: Node3D, _o: Dictionary) -> void:
	var y := 0.98
	var mark: MeshInstance3D = n.layer("solid", "mark", {"at": Vector3(0, y, 0.3), "life": 1.15, "reach": 2.0}, {
		"col_a": Color(1, 0.88, 0.20, 0.30), "col_b": Color(1.0, 0.50, 0.03, 0.18), "span": Vector4(-0.35, 0.55, 0, 0.0)})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var out := 1.0 - smoothstep(0.98, 1.13, t)
		var k := _pop(t / 0.17)
		var stretch := 1.0 + 0.45 * exp(-t * 14.0)
		mark.scale = Vector3(k / sqrt(stretch), k * stretch, k) * maxf(out, 0.001)
		mark.position.y = y + 0.22 * exp(-t * 6.0) * absf(sin(t * 17.0)) - (1.0 - out) * 0.2
		mark.rotation = Vector3(0, sin(t * 6.0) * 0.45, sin(t * 34.0) * 0.16 * exp(-t * 5.0)))
	_flash(n, 1, Vector3(0, y + 0.15, 0.0), 0.02, 0.30, 0.4, 1.0, Color(1, 0.97, 0.75, 1.4), Color(1, 0.65, 0.08, 0.65), {"count": 9.0, "uneven": 0.2, "thin": 0.35, "order": -0.5})
	_twinkles(n, {"at": Vector3(0, y, 0.4), "from": 0.95, "life": 0.4, "order": 1.0}, 7, Vector4(0.6, 1.8, 2.0, 0.0), Vector4(0, 0.2, 0, 1), Vector4(0.15, 0.4, 0.1, 0), 0.16,
		Color(1, 1, 0.8, 1.8), Color(1, 0.8, 0.2, 1.4))


static func _collect(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.62, 0.3)
	var pink := Color(1.0, 0.40, 0.88)
	_flash(n, 0, at, 0.0, 0.20, 0.3, 0.85, Color(1, 0.97, 1, 2.4), _c(pink, 0.6))
	_flash(n, 4, at, 0.0, 0.26, 0.5, 1.25, Color(1, 0.98, 1, 2.2), _c(pink, 0.4))
	_flash(n, 2, at, 0.03, 0.42, 0.2, 1.10, Color(1, 0.97, 1, 1.7), _c(pink, 0.4), {"rise": 1.0})
	_flash(n, 2, at, 0.10, 0.42, 0.1, 0.62, _c(pink.lerp(Color.WHITE, 0.4), 1.7), _c(pink, 0.4), {"rise": 1.0})
	_twinkles(n, {"at": at, "from": 0.02, "life": 0.95, "order": 2.2}, 18, Vector4(2.0, 4.6, 4.0, -0.5), Vector4(0, 0.15, 0, 1), Vector4(0.1, 0.1, 0.1, 2), 0.19,
		Color(1, 0.98, 1, 2.2), _c(pink, 1.8), {"radial": 0.6, "spread": 0.05})


# ------------------------------------------------------------------ explosions

static func _boom(n: Node3D, _o: Dictionary) -> void:
	_blast(n, 0.0, 1.0)


## The fire ball every hot explosion shares: flash, burning billows, soot, dust skirt, sparks, stones, shock.
static func _blast(n: Node3D, from: float, k: float) -> void:
	var at := Vector3(0, 0.42, 0) * k
	_flash(n, 0, at + Vector3(0, 0, 0.5), from, 0.16, 0.9 * k, 2.2 * k, Color(1, 0.93, 0.70, 2.6), Color(1, 0.52, 0.10, 0.9))
	_flash(n, 1, at + Vector3(0, 0, 0.55), from, 0.22, 0.9 * k, 2.7 * k, Color(1, 0.90, 0.60, 2.0), Color(1, 0.42, 0.06, 0.5), {"count": 13.0, "thin": 0.35, "uneven": 0.9})
	_smoke(n, {"at": at, "from": from + 0.06, "life": 2.1, "order": -0.6}, 13, Vector4(1.0, 4.2, 2.6, 0.65) * k, Vector4(0, 1, 0, 0.42), Vector4(0.35, 0.2, 0.25, 0) * k,
		0.38 * k, 0.98 * k, _c(SOOT, 0.98), Color(0.44, 0.41, 0.43, 0.80), {"burn": 0.30, "hot": FIRE, "spread": 0.12})
	_smoke(n, {"at": at, "from": from, "life": 1.15, "order": 0.6}, 20, Vector4(2.6, 6.2, 5.2, 0.9) * Vector4(k, k, 1, k), Vector4(0, 0.35, 0, 0.92), Vector4(0.28, 0.2, 0.2, 0) * k,
		0.34 * k, 0.80 * k, _c(SOOT, 1.0), Color(0.38, 0.35, 0.36, 0.85), {"burn": 0.80, "hot": _c(FIRE, 1.6)})
	_smoke(n, {"at": Vector3(0, 0.12, 0), "from": from + 0.02, "life": 1.35, "order": 0.3}, 15, Vector4(2.6, 5.6, 3.8, 0.35) * Vector4(k, k, 1, k), Vector4(0, 0.08, 0, 0.25),
		Vector4(0.4, 0.03, 0.25, 1) * k, 0.20 * k, 0.60 * k, Color(0.62, 0.56, 0.52, 0.9), Color(0.55, 0.52, 0.52, 0.65), {"radial": 0.9, "burn": 0.12, "hot": FIRE})
	_sparks(n, {"at": at, "from": from, "life": 1.0, "order": 2.0}, 46, Vector4(4.0, 14.0, 3.0, -9.0) * Vector4(k, k, 1, 1), Vector4(0, 0.7, 0.1, 0.8), Vector4(0.2, 0.1, 0.1, 0),
		0.05, Color(1, 0.85, 0.45, 2.8), Color(1, 0.26, 0.03, 1.8))
	_debris(n, "rocks", {"at": at, "from": from, "life": 1.3}, 14, Vector4(3.0, 8.0, 0.3, -16.0) * Vector4(k, k, 1, 1), Vector4(0, 1, 0.1, 0.6), Vector4(0.3, 0.1, 0.2, 0), 0.085 * k,
		Color(0.34, 0.28, 0.27), Color(0.20, 0.17, 0.17))
	_shock(n, Vector3(0, 0.05, 0), from, 0.55, 2.7 * k, Color(1, 0.93, 0.75, 2.4), Color(1, 0.5, 0.12, 0.6))
	_cracks(n, from, 2.2, Vector3(1.35, 1, 1.05) * k, Color(1, 0.36, 0.06, 2.0), {"glow": 0.45, "dark": Color(0.05, 0.04, 0.04, 0.85)})
	n.ripple(at + Vector3(0, 0, 0.3), 3.0 * k, 0.030, from, 0.42)
	n.light(Color(1, 0.62, 0.28), 6.0, 8.0 * k, at + Vector3(0, 0.3, 1.3), from, 0.5)


## The great finale: a fire ball that climbs into a mushroom cloud.
static func _big_boom(n: Node3D, _o: Dictionary) -> void:
	_blast(n, 0.0, 1.45)
	var cap: MeshInstance3D = _smoke(n, {"at": Vector3(0, 1.0, 0), "from": 0.18, "life": 3.3, "order": 1.0, "reach": 6.0}, 26, Vector4(0.7, 1.9, 1.9, 0.0), Vector4(0, 0.1, 0, 0.9),
		Vector4(0.6, 0.30, 0.5, 1), 0.55, 1.02, Color(0.42, 0.37, 0.36, 1.0), Color(0.80, 0.76, 0.76, 0.95),
		{"radial": 0.75, "burn": 0.62, "hot": Color(1, 0.55, 0.12, 1.9), "flags": 0.0, "last": 0.72, "spread": 0.35, "swell": 1.6})
	_smoke(n, {"at": Vector3(0, 0.1, -0.1), "from": 0.30, "life": 3.1, "order": -0.2, "reach": 7.0}, 26, Vector4(1.2, 2.5, 0.35, 0.0), Vector4(0, 1, 0, 0.05),
		Vector4(0.20, 0.2, 0.15, 0), 0.34, 0.62, Color(0.40, 0.35, 0.34, 1.0), Color(0.72, 0.68, 0.68, 0.9),
		{"burn": 0.34, "hot": FIRE, "spread": 1.5, "last": 0.75})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var a := maxf(t - 0.18, 0.0)
		cap.position.y = 0.9 + 3.3 * (1.0 - exp(-a * 0.85))
		cap.scale = Vector3.ONE * (0.75 + 0.42 * (1.0 - exp(-a * 1.2))))
	n.layer("flame", "flame_ring", {"at": Vector3(0, 0, 0), "from": 0.25, "life": 1.7, "order": 0.8, "reach": 4.0}, {
		"fire": Vector4(0.42, 0.62, 0.75, 1.6), "form": Vector4(0, 0.95, 0, 1), "hot": Color(1, 0.42, 0.07, 1.4), "edge": Color(0.6, 0.07, 0.01, 0.85), "grow": Vector4(0.25, 1.1, 0, 0)})
	_sparks(n, {"at": Vector3(0, 0.6, 0.2), "from": 0.25, "life": 3.0, "order": 2.0, "reach": 7.0}, 30, Vector4(0.6, 2.6, 0.6, 0.35), Vector4(0, 1, 0, 0.45), Vector4(1.2, 0.5, 0.4, 0), 0.055,
		Color(1, 0.7, 0.3, 2.4), Color(1, 0.25, 0.03, 1.6), {"kind": 2.0, "spread": 1.6, "flicker": 0.7})


static func _plasma_boom(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.25, 0.62, 1.0)
	var violet := Color(0.50, 0.16, 1.0)
	_flash(n, 0, Vector3(0, 0, 0.5), 0.0, 0.20, 0.6, 1.8, Color(1, 1, 1, 2.8), _c(blue, 0.8))
	n.layer("orb", "sphere", {"life": 0.75, "order": 0.5, "reach": 2.0}, {"ball": Vector4(0.25, 1.02, 0.22, 0), "core": Color(0.86, 0.95, 1, 2.6), "edge": _c(violet, 0.95),
		"look": Vector4(0, 3.0, 0, 1.0), "beat": Vector4(0.03, 0.5, 0, 0)})
	n.layer("orb", "dome", {"from": 0.03, "life": 0.55, "order": 1.0, "reach": 3.0}, {"ball": Vector4(0.4, 1.95, 0.02, 0), "core": Color(0.9, 0.96, 1, 1.7), "edge": _c(blue, 0.5),
		"look": Vector4(2, 2.0, 0, 0), "beat": Vector4(0.03, 0.5, 0, 0)})
	n.layer("bolt", "bolts", {"life": 0.55, "order": 1.5, "reach": 3.0}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.35, 1.75, 0, 0.22), "core": Color(0.95, 0.98, 1, 3.4),
		"edge": _c(blue, 0.5), "look": Vector4(0.13, 18.0, 0.9, 0.5), "grow": Vector4(0.05, 0.5, 0, 0)})
	for i in 2:
		_shock(n, Vector3.ZERO, 0.03 + i * 0.06, 0.55, 2.5 - i * 0.3, Color(0.9, 0.95, 1, 2.0), _c(violet if i == 0 else blue, 0.55),
			{"flat": false, "wide": 0.22, "thin": 0.05, "turn": Vector3(-1.25, 0.35, 0) if i == 0 else Vector3(-1.1, -0.5, 0.3), "order": 0.2})
	_sparks(n, {"life": 0.8, "order": 2.0}, 40, Vector4(3.0, 11.0, 4.0, -2.0), Vector4(0, 0.1, 0, 1), Vector4(0.3, 0.3, 0.2, 2), 0.05,
		Color(0.75, 0.9, 1, 2.8), _c(violet, 2.0), {"radial": 0.7, "flags": 0.0})
	_smoke(n, {"from": 0.10, "life": 0.95, "order": -0.5}, 10, Vector4(0.8, 2.4, 3.5, 0.3), Vector4(0, 0.1, 0, 1), Vector4(0.4, 0.4, 0.2, 0), 0.3, 0.68,
		Color(0.40, 0.36, 0.62, 0.75), Color(0.40, 0.40, 0.58, 0.5), {"burn": 0.4, "hot": _c(violet, 1.4), "flags": 0.0})
	n.ripple(Vector3(0, 0, 0.3), 2.8, 0.030, 0.0, 0.4)
	n.light(Color(0.55, 0.65, 1), 5.0, 7.0, Vector3(0, 0.2, 1.3), 0.0, 0.4)


## Everything is sucked into a black hole, which then bursts.
static func _dark_boom(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 1.10, 0)
	var violet := Color(0.55, 0.12, 1.0)
	_sparks(n, {"at": at, "life": 0.60, "order": 1.0}, 40, Vector4(3.2, 5.0, 0.0, 0.0), Vector4(0, 0, 0, 1), Vector4(2.3, 2.1, 0.8, 2), 0.05,
		Color(0.8, 0.5, 1, 1.6), Color(1, 0.85, 1, 2.6), {"radial": -1.0, "flags": AROUND_Z, "spread": 0.18, "swirl": 1.6})
	_flash(n, 2, at, 0.0, 0.55, 2.3, 0.5, Color(0.95, 0.85, 1, 1.4), _c(violet, 0.4), {"rise": 1.0, "fade_in": 0.3, "fade_out": 0.2})
	var hole: MeshInstance3D = n.layer("orb", "dome", {"at": at + Vector3(0, 0, 0.75), "from": 0.32, "life": 1.62, "order": 3.0, "reach": 2.0}, {
		"ball": Vector4(0.40, 0.40, 0.03, 0), "core": Color(1, 0.88, 1, 2.6), "edge": _c(violet, 1.0), "look": Vector4(1, 2.5, 0, 0), "beat": Vector4(0.03, 0.02, 0, 0)})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var k := _pop((t - 0.32) / 0.35) * (1.0 + 0.05 * sin(t * 24.0))
		k *= 1.0 + 0.35 * smoothstep(1.35, 1.70, t)
		k *= 1.0 - smoothstep(1.74, 1.90, t)
		hole.scale = Vector3.ONE * maxf(k, 0.001))
	_flash(n, 3, at + Vector3(0, 0, 0.6), 0.32, 1.60, 0.5, 1.75, Color(0.95, 0.75, 1, 1.9), _c(violet, 0.55), {"count": 14.0, "uneven": 0.9, "rise": 0.2, "fade_out": 0.12, "fade_in": 0.04, "order": 2.5, "spin": 0.9})
	_smoke(n, {"at": at, "from": 0.36, "life": 2.5, "order": 0.5}, 22, Vector4(2.0, 4.6, 4.2, 0.18), Vector4(0, 0.1, 0, 1), Vector4(0.35, 0.35, 0.25, 2), 0.38, 0.88,
		Color(0.24, 0.13, 0.36, 1.0), Color(0.25, 0.20, 0.34, 0.85), {"radial": 0.8, "burn": 0.66, "hot": Color(0.62, 0.16, 1.0, 1.7), "last": 0.95})
	n.layer("orb", "dome", {"at": at, "from": 0.36, "life": 0.75, "order": 1.5, "reach": 4.0}, {"ball": Vector4(0.4, 2.7, 0.01, 0), "core": Color(1, 0.9, 1, 1.9), "edge": _c(violet, 0.55),
		"look": Vector4(2, 1.5, 0, 0), "beat": Vector4(0.02, 0.5, 0, 0)})
	_smoke(n, {"at": Vector3(0, 0.12, 0), "from": 0.40, "life": 1.9, "order": 0.2}, 14, Vector4(2.6, 5.4, 3.0, 0.2), Vector4(0, 0.08, 0, 0.3), Vector4(0.5, 0.03, 0.3, 1), 0.22, 0.60,
		Color(0.26, 0.17, 0.38, 0.9), Color(0.26, 0.22, 0.34, 0.6), {"radial": 0.9, "burn": 0.4, "hot": _c(violet, 1.4)})
	_shock(n, Vector3(0, 0.05, 0), 0.36, 0.7, 3.2, Color(0.97, 0.82, 1, 2.2), _c(violet, 0.6))
	_flash(n, 0, at + Vector3(0, 0, 0.9), 1.78, 0.28, 0.4, 2.1, Color(1, 0.92, 1, 2.6), _c(violet, 0.6), {"order": 4.0})
	_sparks(n, {"at": at, "from": 1.78, "life": 1.0, "order": 3.0}, 44, Vector4(3.0, 11.0, 3.2, -3.0), Vector4(0, 0.2, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.05,
		Color(0.95, 0.75, 1, 2.6), _c(violet, 2.0), {"radial": 0.8})
	n.ripple(at + Vector3(0, 0, 0.8), 3.2, 0.036, 0.36, 0.55)
	n.light(Color(0.7, 0.35, 1), 6.0, 9.0, at + Vector3(0, 0, 1.6), 0.34, 1.0)


static func _dirt_boom(n: Node3D, _o: Dictionary) -> void:
	var soil := Color(0.58, 0.43, 0.29)
	var pale := Color(0.72, 0.60, 0.47)
	_flash(n, 0, Vector3(0, 0.2, 0.4), 0.0, 0.13, 0.4, 1.1, Color(1, 0.95, 0.8, 1.8), Color(1, 0.72, 0.35, 0.7))
	_smoke(n, {"at": Vector3(0, 0.2, 0), "life": 1.75, "order": 0.3}, 18, Vector4(1.6, 6.4, 3.0, 0.35), Vector4(0, 1, 0.05, 0.44), Vector4(0.3, 0.08, 0.2, 0), 0.28, 0.84,
		_c(soil, 1.0), _c(pale, 0.75), {"spread": 0.08})
	_smoke(n, {"at": Vector3(0, 0.12, 0), "from": 0.01, "life": 1.35, "order": 0.6}, 16, Vector4(2.6, 5.4, 3.8, 0.3), Vector4(0, 0.08, 0, 0.3), Vector4(0.35, 0.02, 0.25, 1), 0.20, 0.60,
		_c(pale, 0.95), _c(pale.lerp(Color(0.8, 0.76, 0.7), 0.5), 0.6), {"radial": 0.9})
	_debris(n, "rocks", {"at": Vector3(0, 0.15, 0.05), "life": 1.35}, 28, Vector4(3.5, 9.5, 0.25, -17.0), Vector4(0, 1, 0.08, 0.46), Vector4(0.35, 0.05, 0.2, 0), 0.105,
		Color(0.45, 0.31, 0.19), Color(0.30, 0.20, 0.13))
	_sparks(n, {"at": Vector3(0, 0.15, 0.1), "life": 0.7, "order": 1.0}, 26, Vector4(3.0, 10.0, 1.5, -14.0), Vector4(0, 1, 0, 0.5), Vector4(0.3, 0.05, 0.2, 0), 0.04,
		Color(0.55, 0.38, 0.22, 0.8), Color(0.42, 0.28, 0.16, 0.7), {"body": 1.0, "stretch": 0.03})
	_shock(n, Vector3(0, 0.05, 0), 0.0, 0.5, 2.3, Color(1, 0.95, 0.82, 1.2), Color(0.85, 0.70, 0.48, 0.55))
	_cracks(n, 0.0, 1.9, Vector3(1.25, 1, 1.0), Color(1, 0.5, 0.15, 0.5), {"glow": 0.2, "dark": Color(0.12, 0.08, 0.05, 0.85)})


# ------------------------------------------------------------------ attacks

## Lightning from the sky. Warns on the floor, strikes at 0.76, gone by 1.25.
static func _bolt(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.30, 0.60, 1.0)
	# warning: a crackling circle that tightens, and a thin feeler of light
	for i in 3:
		n.ring({"at": Vector3(0, 0.05, 0), "from": i * 0.22, "life": 0.30, "size": 1.0, "order": -1.0, "reach": 1.3}, {
			"ring": Vector4(0.92, 0.22, 0.10, 0.16), "core": Color(0.92, 0.97, 1, 2.0), "edge": _c(blue, 0.7), "look": Vector4(1.4, 0.35, 1, 1)})
	n.layer("bolt", "bolts", {"at": Vector3(0, 0.06, 0), "from": 0.05, "life": 0.72, "order": 1.0, "reach": 2.0, "size": Vector3(1, 0.5, 1)}, {
		"from": Vector4(0, 0, 0, 2), "to": Vector4(0.05, 0.75, 0, 0.16), "core": Color(0.95, 0.98, 1, 2.0), "edge": _c(blue, 0.4),
		"look": Vector4(0.06, 16.0, 0.7, 0.5), "grow": Vector4(0, 0.95, 0, 0)})
	_tube(n, Vector3.ZERO, 0.10, 0.68, Vector4(0.42, 0.10, 11.0, 11.0), _c(Color(0.8, 0.92, 1), 0.7), _c(blue, 0.18), {"middle": 1.0, "fade_in": 0.6, "fade_out": 0.04, "soft": 0.3, "streaky": 0.5, "speed": -4.0})
	# strike
	var s := 0.735
	n.layer("bolt", "bolts", {"from": s, "life": 0.50, "order": 1.6, "reach": 14.0, "seed": 0.31}, {
		"from": Vector4(0.5, 11.0, 0, 0), "to": Vector4(0, 0, 0, 0.55), "core": Color(0.96, 0.98, 1, 5.0), "edge": _c(blue, 0.75),
		"look": Vector4(0.36, 13.0, 1.0, 0.16), "grow": Vector4(0.025, 0.55, 0.5, 0)})
	n.layer("bolt", "bolts", {"from": s, "life": 0.36, "order": 1.5, "reach": 14.0, "seed": 0.74}, {
		"from": Vector4(-0.3, 11.0, 0, 0), "to": Vector4(0.05, 0, 0, 0.75), "core": Color(0.8, 0.9, 1, 2.6), "edge": _c(Color(0.35, 0.30, 1), 0.4),
		"look": Vector4(0.20, 17.0, 0.6, 0.12), "grow": Vector4(0.025, 0.4, 0.5, 0)})
	_flash(n, 0, Vector3(0, 0.35, 0.5), s + 0.01, 0.30, 0.8, 2.0, Color(1, 1, 1, 3.0), _c(blue, 0.75))
	_flash(n, 1, Vector3(0, 0.15, 0.5), s + 0.01, 0.34, 0.7, 2.0, Color(0.95, 0.98, 1, 2.6), _c(blue, 0.6), {"count": 12.0, "thin": 0.35, "uneven": 0.9})
	_shock(n, Vector3(0, 0.05, 0), s + 0.01, 0.42, 2.2, Color(0.92, 0.97, 1, 2.6), _c(blue, 0.6))
	_sparks(n, {"at": Vector3(0, 0.1, 0.1), "from": s + 0.01, "life": 0.55, "order": 2.0}, 40, Vector4(4.0, 13.0, 3.5, -10.0), Vector4(0, 1, 0.1, 0.6), Vector4(0.1, 0.03, 0.1, 0), 0.05,
		Color(0.85, 0.95, 1, 3.0), Color(0.25, 0.45, 1, 1.8))
	_smoke(n, {"at": Vector3(0, 0.12, 0), "from": s + 0.02, "life": 0.70, "order": -0.4}, 10, Vector4(1.4, 3.8, 4.0, 0.6), Vector4(0, 0.3, 0, 0.5), Vector4(0.25, 0.03, 0.2, 1), 0.18, 0.46,
		Color(0.56, 0.58, 0.68, 0.8), Color(0.50, 0.52, 0.60, 0.5), {"radial": 0.8, "burn": 0.25, "hot": _c(blue, 1.4)})
	_cracks(n, s + 0.01, 1.1, Vector3(1.0, 1, 0.8), Color(0.45, 0.75, 1, 2.2), {"glow": 0.5, "dark": Color(0.05, 0.05, 0.07, 0.8)})
	n.ripple(Vector3(0, 0.4, 0.3), 2.4, 0.026, s, 0.36)
	n.light(Color(0.65, 0.82, 1), 8.0, 10.0, Vector3(0, 1.2, 1.6), s, 0.45)


## Ice that runs outward along the floor. At speed 1.3: up at 0.22 s, gone at 0.85 s.
static func _ice_spikes(n: Node3D, _o: Dictionary) -> void:
	var ice := Color(0.55, 0.88, 1.0)
	n.layer("spike", "ice_spikes", {"at": Vector3.ZERO, "life": 1.26, "shadow": true, "reach": 8.0}, {
		"col_a": Color(0.42, 0.78, 1.0, 0.1), "col_b": Color(0.03, 0.26, 0.74, 0.7), "rise": Vector4(0.02, 0.18, 0.085, 0.17), "look": Vector4(1, 0, 0, 0)})
	_sparks(n, {"at": Vector3(0, 0.06, 0.1), "life": 0.55, "order": 1.0, "reach": 8.0}, 40, Vector4(1.5, 5.0, 3.0, -7.0), Vector4(0.5, 1, 0.1, 0.4), Vector4(6.5, 0.02, 0.25, 3), 0.045,
		Color(0.9, 0.98, 1, 2.0), _c(ice, 1.4), {"spread": 0.24})
	_smoke(n, {"at": Vector3(0, 0.10, 0.15), "life": 1.35, "order": 0.5, "reach": 8.0}, 26, Vector4(0.4, 1.4, 2.5, 0.12), Vector4(0.6, 0.3, 0.3, 0.6), Vector4(6.4, 0.03, 0.3, 3), 0.16, 0.44,
		Color(0.88, 0.96, 1, 0.75), Color(0.85, 0.94, 1, 0.45), {"spread": 0.24})
	_twinkles(n, {"at": Vector3(0, 0.55, 0.5), "from": 0.2, "life": 0.95, "order": 1.5, "reach": 8.0}, 13, Vector4(0.0, 0.3, 1.0, 0.0), Vector4(0, 1, 0, 1), Vector4(6.4, 0.6, 0.1, 3), 0.20,
		Color(1, 1, 1, 1.8), _c(ice, 1.6), {"spread": 0.5})
	# and it all shatters
	_debris(n, "shards", {"at": Vector3(0, 0.45, 0.05), "from": 1.09, "life": 0.75, "reach": 8.0}, 28, Vector4(1.5, 4.8, 0.3, -14.0), Vector4(0.2, 1, 0.2, 0.7), Vector4(6.5, 0.4, 0.25, 3), 0.13,
		Color(0.70, 0.93, 1), Color(0.30, 0.68, 1), {"kind": 1.0, "rough": 0.1, "glow": 0.5, "spread": 0.10})
	_smoke(n, {"at": Vector3(0, 0.35, 0), "from": 1.07, "life": 0.80, "order": 0.6, "reach": 8.0}, 26, Vector4(0.4, 1.6, 3.0, 0.2), Vector4(0, 0.5, 0, 0.9), Vector4(6.4, 0.3, 0.2, 3), 0.20, 0.50,
		Color(0.92, 0.98, 1, 0.7), Color(0.88, 0.95, 1, 0.4), {"spread": 0.10})


## Stone bursts from the floor. At speed 1.2: up at 0.48 s until 0.9 s. When it is played fast
## (speed 1.8) the warning has already happened, so it starts just before it breaks through.
static func _earth_spike(n: Node3D, o: Dictionary) -> void:
	if float(o.get("speed", 1.0)) > 1.5:
		n.t = 0.45
	var up := 0.525
	_cracks(n, 0.0, 1.75, Vector3(1.15, 1, 0.95), Color(1, 0.46, 0.10, 1.9), {"spread": 0.26, "glow": 0.62, "dark": Color(0.13, 0.08, 0.05, 0.85)})
	_smoke(n, {"at": Vector3(0, 0.05, 0.05), "life": 0.62, "order": 0.2}, 9, Vector4(0.3, 1.0, 2.0, 0.5), Vector4(0, 1, 0, 0.6), Vector4(0.55, 0.02, 0.25, 0), 0.08, 0.24,
		Color(0.74, 0.62, 0.48, 0.75), Color(0.72, 0.64, 0.54, 0.4), {"spread": 0.30})
	_debris(n, "rocks", {"at": Vector3(0, 0.04, 0.1), "life": 0.62}, 9, Vector4(0.8, 2.0, 0.2, -13.0), Vector4(0, 1, 0, 0.3), Vector4(0.55, 0.01, 0.25, 0), 0.05,
		Color(0.50, 0.35, 0.22), Color(0.34, 0.24, 0.15), {"spread": 0.32})
	n.layer("spike", "stone_spikes", {"life": 1.27, "shadow": true, "reach": 3.5}, {
		"col_a": Color(0.78, 0.60, 0.40, 0.85), "col_b": Color(0.36, 0.23, 0.14, 0.0), "rise": Vector4(up, 0.05, 0.09, 0.22), "look": Vector4(0, 0.06, 0, 0)})
	_debris(n, "rocks", {"at": Vector3(0, 0.15, 0.05), "from": up, "life": 1.1}, 24, Vector4(3.0, 8.0, 0.3, -17.0), Vector4(0, 1, 0.1, 0.5), Vector4(0.5, 0.05, 0.25, 0), 0.085,
		Color(0.56, 0.40, 0.25), Color(0.36, 0.25, 0.16))
	_smoke(n, {"at": Vector3(0, 0.14, 0), "from": up, "life": 1.15, "order": 0.5}, 17, Vector4(1.8, 4.4, 4.0, 0.4), Vector4(0, 0.3, 0, 0.5), Vector4(0.5, 0.03, 0.3, 1), 0.20, 0.54,
		Color(0.76, 0.63, 0.48, 0.9), Color(0.74, 0.66, 0.56, 0.55), {"radial": 0.8})
	_sparks(n, {"at": Vector3(0, 0.2, 0.2), "from": up, "life": 0.45, "order": 1.0}, 20, Vector4(3.0, 9.0, 3.0, -9.0), Vector4(0, 1, 0, 0.6), Vector4(0.4, 0.05, 0.2, 0), 0.04,
		Color(1, 0.8, 0.45, 2.0), Color(1, 0.4, 0.08, 1.2))
	_shock(n, Vector3(0, 0.05, 0), up, 0.42, 1.8, Color(1, 0.94, 0.8, 1.2), Color(0.9, 0.7, 0.45, 0.5))
	_debris(n, "rocks", {"at": Vector3(0, 0.5, 0.05), "from": 1.06, "life": 0.75}, 16, Vector4(0.6, 2.4, 0.3, -14.0), Vector4(0, 0.6, 0.1, 0.9), Vector4(0.45, 0.5, 0.25, 0), 0.10,
		Color(0.60, 0.44, 0.28), Color(0.38, 0.27, 0.17), {"spread": 0.12})
	_smoke(n, {"at": Vector3(0, 0.25, 0), "from": 1.04, "life": 0.95, "order": 0.5}, 10, Vector4(0.5, 1.6, 3.0, 0.2), Vector4(0, 0.4, 0, 0.9), Vector4(0.5, 0.2, 0.25, 0), 0.22, 0.50,
		Color(0.76, 0.64, 0.50, 0.7), Color(0.74, 0.66, 0.56, 0.4))


static func _thorns(n: Node3D, _o: Dictionary) -> void:
	n.layer("spike", "thorns", {"life": 2.0, "shadow": true, "reach": 5.0}, {
		"col_a": Color(0.55, 0.30, 0.20, 0.7), "col_b": Color(0.20, 0.42, 0.12, 0.0), "rise": Vector4(0.12, 0.42, 0.14, 0.30), "look": Vector4(2, 0, 0, 0)})
	_debris(n, "rocks", {"at": Vector3(0, 0.05, 0.1), "from": 0.1, "life": 0.95, "reach": 5.0}, 24, Vector4(1.5, 4.0, 0.3, -14.0), Vector4(0.2, 1, 0, 0.4), Vector4(3.6, 0.02, 0.25, 3), 0.06,
		Color(0.45, 0.31, 0.19), Color(0.24, 0.42, 0.14), {"spread": 0.42})
	_smoke(n, {"at": Vector3(0, 0.08, 0), "from": 0.1, "life": 1.0, "order": 0.4, "reach": 5.0}, 18, Vector4(0.5, 1.6, 3.0, 0.3), Vector4(0.2, 0.6, 0, 0.7), Vector4(3.6, 0.02, 0.25, 3), 0.14, 0.38,
		Color(0.70, 0.60, 0.46, 0.8), Color(0.70, 0.64, 0.52, 0.45), {"spread": 0.42})
	_twinkles(n, {"at": Vector3(0, 0.8, 0.4), "from": 0.45, "life": 0.9, "order": 1.0, "reach": 5.0}, 8, Vector4(0.0, 0.3, 1.0, 0.0), Vector4(0, 1, 0, 1), Vector4(3.6, 0.5, 0.1, 3), 0.16,
		Color(1, 1, 0.7, 1.8), Color(0.75, 1, 0.3, 1.4), {"spread": 0.4})


## At speed 1.3: fire from 0.62 to 1.7 s, 1.2 wide and 5.8 tall at scale 1, after a glowing warning.
static func _flame_pillar(n: Node3D, _o: Dictionary) -> void:
	var s := 0.785
	_cracks(n, 0.0, 2.95, Vector3(1.25, 1, 1.0), Color(1, 0.40, 0.06, 2.6), {"spread": 0.22, "glow": 0.98, "fade": 0.18})
	_flash(n, 0, Vector3(0, 0.1, 0.35), 0.0, s + 0.05, 0.25, 1.05, Color(1, 0.85, 0.5, 1.5), Color(1, 0.28, 0.04, 0.4), {"rise": 1.0, "fade_in": 0.7, "fade_out": 0.03})
	_tube(n, Vector3.ZERO, 0.08, s - 0.06, Vector4(0.58, 0.58, 2.2, 5.6), Color(1, 0.62, 0.25, 1.0), Color(1, 0.20, 0.02, 0.45),
		{"middle": 0.25, "fade_in": 0.6, "fade_out": 0.05, "soft": 0.95, "streaky": 0.8, "speed": 3.0, "streaks": 8.0})
	_sparks(n, {"at": Vector3(0, 0.05, 0.1), "from": 0.1, "life": 0.95, "order": 1.0}, 24, Vector4(1.0, 3.6, 1.0, 1.2), Vector4(0, 1, 0, 0.15), Vector4(0.55, 0.02, 0.3, 1), 0.045,
		Color(1, 0.75, 0.3, 2.2), Color(1, 0.25, 0.03, 1.6), {"spread": 0.5, "kind": 2.0})
	# the fire
	var time := 1.62
	n.layer("flame", "flames", {"at": Vector3(0, -0.05, 0.1), "from": s, "life": time, "order": 1.0, "reach": 8.0}, {
		"fire": Vector4(0.86, 6.3, 0.42, 3.4), "form": Vector4(2, 0, 0, 1), "hot": Color(1, 0.46, 0.08, 1.7), "edge": Color(0.62, 0.07, 0.01, 0.92), "grow": Vector4(0.10, 0.34, 0, 0)})
	_tube(n, Vector3.ZERO, s, time - 0.10, Vector4(0.10, 0.24, 5.2, 5.4), Color(1, 0.92, 0.62, 1.3), Color(1, 0.55, 0.12, 0.40),
		{"middle": 1.0, "fade_in": 0.02, "fade_out": 0.22, "soft": 0.55, "speed": 7.0, "streaks": 4.0, "order": 1.4, "streaky": 0.45})
	_smoke(n, {"at": Vector3(0, 0.3, 0.0), "from": s, "life": time, "order": 0.4, "reach": 9.0}, 30, Vector4(3.6, 6.6, 0.5, 0.8), Vector4(0, 1, 0, 0.05), Vector4(0.34, 0.2, 0.2, 0), 0.34, 0.66,
		_c(SOOT, 0.95), Color(0.36, 0.32, 0.32, 0.7), {"burn": 0.75, "hot": _c(FIRE, 1.8), "spread": 1.05, "last": 0.8})
	_smoke(n, {"at": Vector3(0, 0.16, 0.05), "from": s, "life": 1.3, "order": 1.2}, 18, Vector4(1.8, 4.2, 4.0, 0.8), Vector4(0, 0.25, 0, 0.4), Vector4(0.45, 0.03, 0.3, 1), 0.24, 0.56,
		Color(0.42, 0.36, 0.34, 0.95), Color(0.50, 0.46, 0.45, 0.6), {"radial": 0.85, "burn": 0.5, "hot": _c(FIRE, 1.7)})
	_sparks(n, {"at": Vector3(0, 0.3, 0.2), "from": s, "life": 1.75, "order": 2.0, "reach": 9.0}, 46, Vector4(4.0, 10.0, 1.2, 0.5), Vector4(0, 1, 0, 0.16), Vector4(0.45, 0.2, 0.2, 0), 0.05,
		Color(1, 0.8, 0.4, 2.6), Color(1, 0.26, 0.03, 1.8), {"spread": 1.1})
	_shock(n, Vector3(0, 0.05, 0), s, 0.55, 2.4, Color(1, 0.92, 0.7, 2.2), Color(1, 0.42, 0.08, 0.6))
	_smoke(n, {"at": Vector3(0, 3.8, -0.1), "from": s + 0.5, "life": 1.65, "order": -0.6, "reach": 6.0}, 14, Vector4(0.6, 1.8, 1.0, 0.7), Vector4(0, 1, 0, 0.4), Vector4(0.3, 1.8, 0.2, 0), 0.30, 0.75,
		_c(SOOT, 0.7), Color(0.42, 0.40, 0.42, 0.5), {"burn": 0.12, "hot": FIRE, "spread": 0.7, "flags": 0.0})
	n.ripple(Vector3(0, 0.8, 0.4), 2.4, 0.022, s, 0.36)
	n.light(Color(1, 0.55, 0.2), 6.0, 9.0, Vector3(0, 1.6, 1.8), s, 1.9)


## Falls from the upper right, hits at 0.86. A growing glow marks the spot.
static func _meteor(n: Node3D, _o: Dictionary) -> void:
	var hit := 0.86
	n.ring({"at": Vector3(0, 0.05, 0), "from": 0.0, "life": hit + 0.04, "size": 1.45, "order": -1.0, "reach": 1.3}, {
		"ring": Vector4(0.95, 0.30, 0.10, 0.45), "core": Color(1, 0.88, 0.6, 2.0), "edge": Color(1, 0.22, 0.03, 0.75), "look": Vector4(1.0, 0.3, 1, 1)})
	_flash(n, 0, Vector3(0, 0.12, 0.35), 0.0, hit + 0.02, 0.3, 1.45, Color(1, 0.72, 0.35, 1.1), Color(1, 0.20, 0.02, 0.45), {"rise": 1.0, "fade_in": 0.85, "fade_out": 0.02, "order": -0.5})
	var way := Vector3(5.2, 9.6, 0.0)
	var back := way.normalized()
	var rock: MeshInstance3D = n.layer("orb", "sphere", {"life": hit, "order": 1.2, "reach": 3.0, "turn": Vector3(0, 0, atan2(-way.y, -way.x))}, {
		"ball": Vector4(0.46, 0.46, 0.20, 0.55), "core": Color(1, 0.93, 0.62, 3.0), "edge": Color(1, 0.30, 0.03, 1.0), "look": Vector4(0, 5.0, 0, 0), "beat": Vector4(0.01, 0.01, 0, 0)})
	var glow := _flash(n, 0, Vector3.ZERO, 0.0, hit, 1.35, 1.35, Color(1, 0.85, 0.5, 1.4), Color(1, 0.38, 0.06, 0.35), {"fade_in": 0.05, "fade_out": 0.02, "pulse": 0.10, "order": 1.0})
	var tail := _haze(n, {"order": 0.6, "reach": 9.0}, 44, 0.62, Vector4(5.0, 9.0, 0.0, 0.0), Vector4(back.x, back.y, 0, 0.05), Vector4(0.14, 0.14, 0.14, 0), 0.44, 0.62,
		_c(SOOT, 0.95), Color(0.36, 0.33, 0.34, 0.6), {"hot": _c(FIRE, 2.0), "burn": 0.85, "last": 0.9, "swell": 2.0})
	var embers := _drift(n, {"order": 1.5, "reach": 9.0}, 0.0, 30, 0.5, Vector4(4.0, 11.0, 0.0, 0.0), Vector4(back.x, back.y, 0, 0.12), Vector4(0.3, 0.3, 0.2, 0), 0.05,
		Color(1, 0.8, 0.4, 2.6), Color(1, 0.25, 0.03, 1.8), {"stretch": 0.05})
	n.ticks.append(func(me: Node3D, t: float, _d: float) -> void:
		var k := clampf(t / hit, 0.0, 1.0)
		var at := Vector3(0, 0.25, 0) + way * (1.0 - k * (0.82 + 0.18 * k))
		rock.position = at
		glow.position = at + Vector3(0, 0, 0.3)
		tail.position = at
		embers.position = at
		if t >= hit:
			me.gain = clampf(1.0 - (t - hit) / 0.25, 0.0, 1.0)   # only the two looping layers listen to this
			me._want_gain = me.gain)
	_blast(n, hit, 1.0)


static func _quake(n: Node3D, _o: Dictionary) -> void:
	_cracks(n, 0.05, 2.25, Vector3(3.6, 1, 1.25), Color(1, 0.40, 0.07, 3.0), {"long": true, "spread": 0.30, "glow": 0.85, "fade": 0.25})
	_smoke(n, {"at": Vector3(0, 0.08, 0), "from": 0.05, "life": 1.7, "order": 0.3}, 30, Vector4(1.0, 3.6, 2.6, 0.35), Vector4(0, 1, 0, 0.45), Vector4(2.8, 0.02, 0.3, 0), 0.20, 0.66,
		_c(DUST, 0.9), _c(DUST_OLD, 0.6), {"spread": 0.7})
	_debris(n, "rocks", {"at": Vector3(0, 0.04, 0.1), "from": 0.05, "life": 1.6}, 28, Vector4(2.0, 6.0, 0.2, -14.0), Vector4(0, 1, 0, 0.25), Vector4(2.9, 0.01, 0.3, 0), 0.12,
		Color(0.52, 0.42, 0.34), Color(0.33, 0.26, 0.22), {"spread": 0.9})
	_sparks(n, {"at": Vector3(0, 0.05, 0.1), "from": 0.12, "life": 1.5, "order": 1.0}, 34, Vector4(1.2, 5.0, 1.2, 0.3), Vector4(0, 1, 0, 0.25), Vector4(2.9, 0.01, 0.2, 0), 0.06,
		Color(1, 0.75, 0.3, 2.2), Color(1, 0.28, 0.03, 1.6), {"spread": 0.8, "kind": 2.0})


static func _zap(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.28, 0.60, 1.0)
	n.layer("bolt", "bolts", {"at": Vector3(0, 0, 0.2), "life": 0.42, "order": 1.5, "reach": 4.0}, {"from": Vector4(-1.95, 0.45, 0, 0), "to": Vector4(0, 0, 0, 0.22),
		"core": Color(0.95, 0.98, 1, 4.0), "edge": _c(blue, 0.6), "look": Vector4(0.17, 16.0, 0.5, 0.25), "grow": Vector4(0.06, 0.4, 0, 0)})
	n.layer("bolt", "bolts", {"at": Vector3(0, 0, 0.2), "from": 0.05, "life": 0.72, "order": 1.4, "reach": 3.0}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.05, 1.25, 0, 0.2),
		"core": Color(0.92, 0.97, 1, 3.4), "edge": _c(Color(0.30, 0.38, 1), 0.55), "look": Vector4(0.12, 14.0, 1.0, 0.5), "grow": Vector4(0.05, 0.3, 0, 0)})
	_flash(n, 1, Vector3(0, 0, 0.4), 0.05, 0.24, 0.4, 1.2, Color(1, 1, 1, 2.8), _c(blue, 0.7), {"count": 9.0})
	_sparks(n, {"from": 0.05, "life": 0.55, "order": 2.0}, 22, Vector4(2.0, 8.0, 4.0, -5.0), Vector4(0.3, 0.2, 0, 1), Vector4(0.1, 0.1, 0.1, 0), 0.045, Color(0.85, 0.95, 1, 2.8), _c(blue, 1.8), {"flags": 0.0})
	n.light(Color(0.6, 0.8, 1), 4.0, 5.0, Vector3(0, 0.2, 1.0), 0.04, 0.3)


static func _thunderclap(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.28, 0.62, 1.0)
	_flash(n, 0, Vector3(0, 0.3, 0.4), 0.05, 0.24, 0.6, 1.8, Color(1, 1, 1, 2.6), _c(blue, 0.7))
	n.layer("orb", "dome", {"from": 0.06, "life": 0.6, "order": 1.0, "reach": 3.5}, {"ball": Vector4(0.4, 2.1, 0.02, 0), "core": Color(0.92, 0.97, 1, 1.7), "edge": _c(blue, 0.5),
		"look": Vector4(2, 2.0, 0, 0), "beat": Vector4(0.03, 0.5, 0, 0)})
	n.layer("bolt", "bolts", {"at": Vector3(0, 0.15, 0.1), "from": 0.05, "life": 0.55, "order": 1.5, "reach": 3.5}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.1, 1.9, 0, 0.3),
		"core": Color(0.95, 0.98, 1, 4.0), "edge": _c(blue, 0.6), "look": Vector4(0.16, 15.0, 1.0, 0.5), "grow": Vector4(0.05, 0.5, 0, 0)})
	_shock(n, Vector3(0, 0.05, 0), 0.05, 0.55, 3.0, Color(0.92, 0.97, 1, 2.4), _c(blue, 0.6))
	_smoke(n, {"at": Vector3(0, 0.12, 0), "from": 0.1, "life": 1.3, "order": -0.3}, 16, Vector4(2.4, 5.2, 3.6, 0.3), Vector4(0, 0.1, 0, 0.35), Vector4(0.4, 0.02, 0.3, 1), 0.2, 0.55,
		Color(0.66, 0.66, 0.74, 0.85), Color(0.6, 0.6, 0.68, 0.5), {"radial": 0.9})
	_sparks(n, {"at": Vector3(0, 0.15, 0.1), "from": 0.05, "life": 0.7, "order": 2.0}, 36, Vector4(3.0, 11.0, 3.5, -8.0), Vector4(0, 1, 0, 0.8), Vector4(0.2, 0.05, 0.2, 0), 0.05,
		Color(0.85, 0.95, 1, 2.8), _c(blue, 1.8))
	n.ripple(Vector3(0, 0.6, 0.3), 2.8, 0.03, 0.05, 0.4)
	n.light(Color(0.6, 0.8, 1), 5.0, 7.0, Vector3(0, 0.8, 1.3), 0.05, 0.4)


static func _snow_burst(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 1.4, 0)
	var ice := Color(0.55, 0.85, 1.0)
	_flash(n, 0, at + Vector3(0, 0, 0.4), 0.05, 0.26, 0.4, 1.4, Color(1, 1, 1, 1.8), _c(ice, 0.7))
	_flash(n, 2, at + Vector3(0, 0, 0.3), 0.08, 0.5, 0.3, 1.6, Color(1, 1, 1, 1.5), _c(ice, 0.45), {"rise": 1.0})
	_smoke(n, {"at": at, "from": 0.05, "life": 1.3, "order": -0.4}, 12, Vector4(0.8, 2.6, 4.0, 0.0), Vector4(0, 0.1, 0, 1), Vector4(0.2, 0.2, 0.2, 0), 0.25, 0.60, Color(0.95, 0.98, 1, 0.8), Color(0.9, 0.96, 1, 0.45), {"flags": 0.0})
	_sparks(n, {"at": at + Vector3(0, 0, 0.3), "from": 0.05, "life": 2.3, "order": 1.0}, 13, Vector4(2.4, 5.4, 4.2, -0.28), Vector4(0, 0.1, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.36,
		Color(0.62, 0.88, 1, 1.5), Color(0.40, 0.74, 1, 1.3), {"kind": 3.0, "end": 0.85, "radial": 0.8, "flags": 0.0, "body": 0.9})
	_sparks(n, {"at": at + Vector3(0, 0, 0.3), "from": 0.05, "life": 2.1, "order": 1.2}, 30, Vector4(1.5, 7.0, 3.6, -0.55), Vector4(0, 0.15, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.13,
		Color(0.62, 0.88, 1, 1.6), Color(0.40, 0.74, 1, 1.3), {"kind": 3.0, "end": 0.8, "radial": 0.5, "flags": 0.0, "body": 0.9})


## Power is drawn in for 1.9 s, then lets go in a ring.
static func _charge(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.45, 0.2)
	var blue := Color(0.22, 0.72, 1.0)
	_sparks(n, {"at": at, "life": 1.95, "order": 1.0}, 80, Vector4(2.2, 4.2, 0.0, 0.0), Vector4(0, 0, 0, 1), Vector4(1.9, 1.7, 0.9, 2), 0.045,
		_c(blue, 1.4), Color(0.9, 0.98, 1, 2.6), {"radial": -1.0, "flags": AROUND_Z, "spread": 1.35, "swirl": 2.6, "stretch": 0.09})
	n.layer("orb", "sphere", {"at": at, "life": 1.98, "order": 1.5, "reach": 2.0}, {"ball": Vector4(0.03, 0.36, 0.25, 0), "core": Color(0.95, 1, 1, 2.8), "edge": _c(blue, 0.95),
		"look": Vector4(0, 5.0, 0, 0), "beat": Vector4(0.1, 0.01, 0, 0)})
	_flash(n, 0, at + Vector3(0, 0, 0.2), 0.0, 1.98, 0.3, 1.25, Color(0.9, 0.98, 1, 1.2), _c(blue, 0.35), {"rise": 1.0, "fade_in": 0.8, "fade_out": 0.01, "pulse": 0.08})
	for i in 4:
		_flash(n, 2, at, 0.25 + i * 0.42, 0.48, 1.75, 0.25, Color(0.92, 0.99, 1, 1.5), _c(blue, 0.4), {"rise": 1.0, "fade_in": 0.35, "fade_out": 0.15})
	n.layer("bolt", "bolts", {"at": at, "from": 0.7, "life": 1.28, "order": 1.6, "reach": 2.5}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.12, 0.85, 0, 0.16), "core": Color(0.95, 1, 1, 3.0),
		"edge": _c(blue, 0.45), "look": Vector4(0.08, 13.0, 0.75, 0.5), "grow": Vector4(0, 0.98, 0, 0)})
	var go := 1.95
	_flash(n, 0, at + Vector3(0, 0, 0.3), go, 0.24, 0.5, 2.0, Color(1, 1, 1, 2.8), _c(blue, 0.7))
	_shock(n, at, go, 0.55, 2.5, Color(0.92, 0.99, 1, 2.2), _c(blue, 0.55), {"flat": false, "wide": 0.25, "thin": 0.05})
	_sparks(n, {"at": at, "from": go, "life": 0.75, "order": 2.0}, 40, Vector4(3.0, 10.0, 3.6, -2.0), Vector4(0, 0.1, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.05, Color(0.9, 0.98, 1, 2.6), _c(blue, 1.8),
		{"radial": 0.8, "flags": 0.0})
	n.ripple(at, 2.6, 0.028, go, 0.42)
	n.light(Color(0.6, 0.85, 1), 4.5, 7.0, at + Vector3(0, 0, 1.2), go, 0.4)


static func _mana_burst(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.62, 0.1)
	var violet := Color(0.66, 0.22, 1.0)
	_flash(n, 0, at + Vector3(0, 0, 0.4), 0.0, 0.42, 0.25, 1.55, Color(1, 0.96, 1, 2.6), _c(violet, 0.65), {"rise": 0.6, "fade_in": 0.1, "fade_out": 0.5})
	_flash(n, 4, at + Vector3(0, 0, 0.5), 0.08, 0.34, 0.6, 2.2, Color(1, 0.96, 1, 2.2), _c(violet, 0.4))
	n.layer("orb", "dome", {"at": at, "from": 0.14, "life": 0.85, "order": 1.0, "reach": 3.5}, {"ball": Vector4(0.3, 2.05, 0.01, 0), "core": Color(1, 0.92, 1, 1.8), "edge": _c(violet, 0.5),
		"look": Vector4(2, 1.4, 0, 0), "beat": Vector4(0.03, 0.5, 0, 0)})
	_shock(n, at, 0.16, 0.65, 2.2, Color(1, 0.92, 1, 2.0), _c(violet, 0.55), {"flat": false, "wide": 0.18, "thin": 0.045})
	_shock(n, Vector3(0, 0.05, 0), 0.16, 0.65, 2.5, Color(1, 0.90, 1, 1.8), _c(violet, 0.5))
	_smoke(n, {"at": at, "from": 0.12, "life": 1.3, "order": -0.5}, 12, Vector4(1.6, 3.8, 3.8, 0.2), Vector4(0, 0.1, 0, 1), Vector4(0.3, 0.3, 0.2, 2), 0.25, 0.62,
		Color(0.52, 0.34, 0.72, 0.8), Color(0.55, 0.44, 0.72, 0.45), {"radial": 0.8, "burn": 0.45, "hot": _c(violet, 1.5)})
	_twinkles(n, {"at": at + Vector3(0, 0, 0.3), "from": 0.12, "life": 1.65, "order": 2.0}, 26, Vector4(1.8, 4.8, 3.0, 0.1), Vector4(0, 0.15, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.24,
		Color(1, 0.95, 1, 2.2), _c(violet.lerp(Color.WHITE, 0.25), 1.8), {"radial": 0.8, "swirl": 0.9, "flags": AROUND_Z})
	_sparks(n, {"at": at, "from": 0.14, "life": 0.7, "order": 2.0}, 30, Vector4(4.0, 11.0, 4.0, -2.0), Vector4(0, 0.1, 0, 1), Vector4(0.2, 0.2, 0.2, 2), 0.05, Color(1, 0.85, 1, 2.6), _c(violet, 1.8), {"radial": 0.8})
	n.ripple(at + Vector3(0, 0, 0.3), 2.8, 0.030, 0.14, 0.45)
	n.light(Color(0.8, 0.5, 1), 5.0, 8.0, at + Vector3(0, 0, 1.4), 0.05, 0.6)


## The minion steps out at 1.44 (0.9 s at speed 1.6).
static func _summon(n: Node3D, _o: Dictionary) -> void:
	var violet := Color(0.60, 0.18, 1.0)
	n.layer("rune", "floor", {"at": Vector3(0, 0.05, 0), "life": 2.5, "size": 1.45, "order": -1.0, "reach": 1.3}, {"core": Color(1, 0.85, 1, 2.6), "edge": _c(violet, 0.75),
		"look": Vector4(1.3, 0.20, 0.25, 0)})
	_tube(n, Vector3.ZERO, 0.15, 2.0, Vector4(0.95, 1.12, 0.3, 0.75), Color(1, 0.88, 1, 1.0), _c(violet, 0.28), {"middle": 0.2, "streaks": 10.0, "streaky": 0.9, "soft": 1.0, "fade_in": 0.3, "speed": 1.6})
	_tube(n, Vector3.ZERO, 0.78, 0.95, Vector4(0.95, 0.42, 1.0, 4.6), Color(1, 0.95, 1, 2.4), _c(violet, 0.7), {"middle": 1.0, "streaks": 5.0, "streaky": 0.6, "flare": 0.12, "fade_in": 0.25, "fade_out": 0.35, "speed": 5.0, "soft": 0.8})
	_sparks(n, {"at": Vector3(0, 0.05, 0), "from": 0.2, "life": 1.3, "order": 1.0}, 44, Vector4(0.6, 3.4, 0.5, 1.4), Vector4(0, 1, 0, 0.08), Vector4(1.05, 0.02, 1.0, 1), 0.045,
		_c(violet.lerp(Color.WHITE, 0.4), 2.2), _c(violet, 1.8), {"spread": 0.8, "swirl": 1.8})
	var s := 1.40
	_flash(n, 0, Vector3(0, 0.6, 0.4), s, 0.30, 0.5, 1.7, Color(1, 0.95, 1, 2.4), _c(violet, 0.65))
	_shock(n, Vector3(0, 0.05, 0), s, 0.55, 2.3, Color(1, 0.88, 1, 2.0), _c(violet, 0.55))
	_smoke(n, {"at": Vector3(0, 0.35, 0), "from": s - 0.05, "life": 1.35, "order": -0.3}, 16, Vector4(1.2, 3.4, 3.4, 0.45), Vector4(0, 0.5, 0, 0.9), Vector4(0.35, 0.3, 0.25, 0), 0.26, 0.64,
		Color(0.34, 0.22, 0.48, 0.95), Color(0.40, 0.33, 0.52, 0.6), {"burn": 0.42, "hot": _c(violet, 1.5)})
	_twinkles(n, {"at": Vector3(0, 0.6, 0.4), "from": s, "life": 1.0, "order": 1.5}, 14, Vector4(1.0, 3.6, 2.5, -0.6), Vector4(0, 0.5, 0, 0.9), Vector4(0.3, 0.3, 0.2, 0), 0.2,
		Color(1, 0.95, 1, 2.0), _c(violet.lerp(Color.WHITE, 0.3), 1.6))
	n.light(Color(0.75, 0.45, 1), 4.0, 6.0, Vector3(0, 1.0, 1.2), s - 0.3, 0.7)


# ------------------------------------------------------------------ celebration

static func _firework(n: Node3D, _o: Dictionary) -> void:
	var sets := [[Color(1, 0.25, 0.70), Color(1, 0.80, 0.25)], [Color(0.30, 0.75, 1), Color(0.85, 0.95, 1)], [Color(1, 0.62, 0.12), Color(1, 0.25, 0.10)], [Color(0.45, 1, 0.40), Color(1, 0.95, 0.4)]]
	var c: Array = sets[randi() % sets.size()]
	var rocket: MeshInstance3D = _flash(n, 0, Vector3.ZERO, 0.0, 0.42, 0.28, 0.28, Color(1, 0.97, 0.85, 2.4), Color(1, 0.7, 0.3, 0.5), {"fade_in": 0.02, "fade_out": 0.05})
	var trail: MeshInstance3D = _sparks(n, {"life": 0.80, "order": 1.0, "reach": 4.0}, 40, Vector4(0.1, 0.6, 1.0, -1.2), Vector4(0, -1, 0, 0.6), Vector4(0.02, 0.02, 0.02, 0), 0.045,
		Color(1, 0.85, 0.5, 2.0), Color(1, 0.4, 0.1, 1.2), {"kind": 2.0, "spread": 0.02, "flags": 0.0})
	# the rocket's trail hangs along its path: births are spread along a line pointing down
	trail.rotation.z = PI / 2.0
	trail.position = Vector3(0, -2.1, 0)
	trail.set_instance_shader_parameter("area", Vector4(2.1, 0.02, 0.02, 3))
	trail.set_instance_shader_parameter("extra", Vector4(0.42, 0, 0, 0))
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		rocket.position.y = -2.1 * pow(1.0 - clampf(t / 0.42, 0.0, 1.0), 1.6))
	var s := 0.42
	_flash(n, 0, Vector3(0, 0, 0.2), s, 0.26, 0.5, 2.1, Color(1, 1, 1, 2.8), _c(c[0], 0.6))
	_sparks(n, {"from": s, "life": 1.9, "order": 1.5, "reach": 5.0}, 96, Vector4(5.2, 7.4, 2.3, -1.1), Vector4(0, 0, 0, 1), Vector4(0.1, 0.1, 0.1, 2), 0.065, _c(c[0].lerp(Color.WHITE, 0.25), 3.0), _c(c[0], 2.2),
		{"radial": 0.6, "flags": 0.0, "stretch": 0.13, "spread": 0.01, "end": 0.7})
	_sparks(n, {"from": s, "life": 1.5, "order": 1.4, "reach": 5.0}, 60, Vector4(2.4, 4.4, 2.3, -1.0), Vector4(0, 0, 0, 1), Vector4(0.1, 0.1, 0.1, 2), 0.055, Color(1, 1, 0.92, 2.8), _c(c[1], 2.2),
		{"radial": 0.6, "flags": 0.0, "stretch": 0.13, "spread": 0.01, "end": 0.7})
	_twinkles(n, {"from": s + 0.55, "life": 1.9, "order": 1.6, "reach": 5.0}, 46, Vector4(0.0, 0.3, 0.5, -0.45), Vector4(0, -1, 0, 0.8), Vector4(2.6, 2.5, 2.0, 0), 0.17, Color(1, 1, 1, 2.2), _c(c[1], 1.8),
		{"spread": 0.9, "flicker": 1.0})
	_smoke(n, {"from": s, "life": 2.0, "order": -0.6}, 8, Vector4(0.8, 1.8, 2.5, 0.1), Vector4(0, 0, 0, 1), Vector4(0.3, 0.3, 0.2, 0), 0.4, 0.9, Color(0.75, 0.72, 0.78, 0.4), Color(0.7, 0.7, 0.75, 0.25), {"flags": 0.0})
	n.light(c[0].lerp(Color.WHITE, 0.3), 4.0, 9.0, Vector3(0, 0, 1.5), s, 0.6)


static func _confetti(n: Node3D, _o: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 1.75, 0.15, 0)
		_debris(n, "papers", {"at": at, "life": 3.3, "reach": 5.0}, 80, Vector4(3.0, 7.0, 1.9, -1.9), Vector4(-side * 0.42, 1, 0.05, 0.24), Vector4(0.06, 0.05, 0.06, 0), 0.062,
			Color.WHITE, Color.WHITE, {"kind": 2.0, "rough": 0.45, "glow": 0.35, "spin": 7.0, "flutter": 0.30, "uneven": 0.3, "flags": FLOOR, "spread": 0.15})
		_flash(n, 1, at + Vector3(0, 0.1, 0.3), 0.0, 0.2, 0.3, 0.9, Color(1, 0.97, 0.85, 2.2), Color(1, 0.7, 0.2, 0.6))
		_smoke(n, {"at": at, "life": 0.9, "order": -0.4}, 7, Vector4(0.8, 2.8, 4.0, 0.3), Vector4(-side * 0.4, 1, 0, 0.35), Vector4(0.05, 0.05, 0.05, 0), 0.10, 0.36, Color(0.95, 0.94, 0.95, 0.75), Color(0.9, 0.9, 0.92, 0.4))
		_sparks(n, {"at": at, "life": 0.5, "order": 1.0}, 16, Vector4(4.0, 10.0, 4.0, -6.0), Vector4(-side * 0.42, 1, 0, 0.3), Vector4(0.05, 0.05, 0.05, 0), 0.045, Color(1, 0.95, 0.7, 2.4), Color(1, 0.6, 0.15, 1.6))


static func _holy_pillar(n: Node3D, _o: Dictionary) -> void:
	var gold := Color(1.0, 0.74, 0.26)
	var top := Vector3(0, 4.7, 0)
	_tube(n, Vector3.ZERO, 0.0, 2.9, Vector4(0.10, 0.55, 9.0, 9.0), Color(1, 0.98, 0.88, 1.5), _c(gold, 0.38), {"middle": 0.7, "streaks": 5.0, "streaky": 0.55, "fade_in": 0.10, "fade_out": 0.3, "soft": 0.5, "speed": -1.2})
	_tube(n, Vector3.ZERO, 0.15, 2.7, Vector4(0.45, 0.70, 9.0, 9.0), Color(1, 0.97, 0.85, 1.0), _c(gold, 0.16), {"middle": 0.55, "streaks": 9.0, "streaky": 1.0, "flare": 4.2, "fade_in": 0.2, "fade_out": 0.35, "soft": 0.8, "speed": -0.5, "order": 0.2})
	_flash(n, 3, top + Vector3(0, 0, -0.2), 0.05, 2.8, 0.6, 2.7, Color(1, 0.98, 0.88, 1.7), _c(gold, 0.4), {"count": 16.0, "uneven": 0.8, "rise": 0.2, "fade_in": 0.12, "fade_out": 0.35, "spin": 0.12})
	_flash(n, 0, top, 0.05, 2.75, 0.2, 0.85, Color(1, 1, 0.95, 2.2), _c(gold, 0.6), {"rise": 0.15, "fade_in": 0.1, "fade_out": 0.3, "pulse": 0.04})
	n.layer("rune", "floor", {"at": Vector3(0, 0.05, 0), "from": 0.2, "life": 2.7, "size": 1.05, "order": -1.0, "reach": 1.3}, {"core": Color(1, 0.96, 0.8, 2.2), "edge": _c(gold, 0.55), "look": Vector4(0.6, 0.2, 0.3, 0)})
	_shock(n, Vector3(0, 0.05, 0), 0.15, 0.8, 2.4, Color(1, 0.97, 0.85, 1.8), _c(gold, 0.5))
	_twinkles(n, {"at": top, "from": 0.3, "life": 2.6, "order": 1.5, "reach": 6.0}, 30, Vector4(0.3, 1.2, 0.3, -0.28), Vector4(0, -1, 0, 0.35), Vector4(1.0, 0.4, 0.5, 0), 0.19, Color(1, 1, 0.92, 2.0), _c(gold, 1.6),
		{"spread": 1.3, "swirl": 0.7})
	n.light(Color(1, 0.88, 0.6), 3.0, 8.0, Vector3(0, 1.5, 1.5), 0.05, 2.4)


static func _splash(n: Node3D, _o: Dictionary) -> void:
	var water := Color(0.22, 0.62, 0.95)
	var foam := Color(0.90, 0.98, 1.0)
	n.layer("splash", "crown", {"life": 0.95, "order": 0.5, "reach": 3.0}, {"crown": Vector4(0.24, 0.72, 1.15, 0.55), "col_a": _c(water, 0.72)})
	n.layer("splash", "crown", {"from": 0.05, "life": 0.80, "order": 0.3, "reach": 3.0}, {"crown": Vector4(0.10, 0.34, 1.75, 0.25), "col_a": _c(water.lerp(foam, 0.25), 0.72)})
	_debris(n, "drops", {"at": Vector3(0, 0.1, 0), "life": 1.15}, 28, Vector4(2.6, 6.6, 0.3, -13.0), Vector4(0, 1, 0.05, 0.38), Vector4(0.30, 0.05, 0.25, 1), 0.066,
		water.lerp(foam, 0.35), water.lerp(foam, 0.7), {"kind": 1.0, "rough": 0.05, "glow": 0.22, "flags": 0.0, "spin": 2.0, "spread": 0.12})
	for i in 3:
		_shock(n, Vector3(0, 0.05, 0), 0.08 + i * 0.22, 0.95, 1.95, _c(foam, 1.1), _c(water, 0.6), {"wide": 0.14, "thin": 0.05, "ease": 1.8, "rag": 0.35})
	_smoke(n, {"at": Vector3(0, 0.2, 0), "life": 0.85, "order": 0.0}, 12, Vector4(1.0, 3.2, 3.5, -0.6), Vector4(0, 1, 0, 0.6), Vector4(0.35, 0.05, 0.25, 1), 0.16, 0.46, _c(foam, 0.65), _c(foam, 0.3))
	_twinkles(n, {"at": Vector3(0, 0.5, 0.3), "from": 0.1, "life": 0.8, "order": 1.5}, 10, Vector4(1.0, 3.0, 1.5, -4.0), Vector4(0, 1, 0, 0.6), Vector4(0.4, 0.2, 0.2, 0), 0.15, Color(1, 1, 1, 2.0), _c(foam, 1.6))


# ------------------------------------------------------------------ loops

## Loop version of a sparkle cloud: `cycle` seconds per piece.
static func _drift(n: Node3D, o: Dictionary, kind: float, count: int, cycle: float, move: Vector4, aim: Vector4, area: Vector4, r: float, a: Color, b: Color, more := {}) -> MeshInstance3D:
	var flags: float = LOOP + more.get("flags", 0.0)
	var m: MeshInstance3D = n.bits(o, {"move": move, "aim": aim, "area": area, "size": Vector4(r, r * more.get("end", 0.5), 0.4, _share(count)),
		"extra": Vector4(0, more.get("swirl", 0.0), more.get("radial", 0.0), flags), "col_a": a, "col_b": b,
		"look": Vector4(kind, more.get("stretch", 0.075), more.get("flicker", 0.6), more.get("body", 0.75))})
	return _cycle(n, m, cycle)


static func _haze(n: Node3D, o: Dictionary, count: int, cycle: float, move: Vector4, aim: Vector4, area: Vector4, r0: float, r1: float, a: Color, b: Color, more := {}) -> MeshInstance3D:
	var flags: float = LOOP + more.get("flags", 0.0)
	var m: MeshInstance3D = n.puffs(o, {"move": move, "aim": aim, "area": area, "size": Vector4(r0, r1, 0.35, _share(count)),
		"extra": Vector4(0, more.get("swirl", 0.0), more.get("radial", 0.0), flags), "col_a": a, "col_b": b, "hot": more.get("hot", Color(1, 0.3, 0.05, 0)),
		"burn": Vector4(more.get("burn", 0.0), more.get("first", 0.08), more.get("last", 1.0), more.get("swell", 1.6))})
	return _cycle(n, m, cycle)


## Looping swarms need to know how long one piece lives; that goes where one-shots keep their life.
static func _cycle(n: Node3D, m: MeshInstance3D, cycle: float) -> MeshInstance3D:
	n.cycles[m] = cycle
	return m


static func _stunned(n: Node3D, _o: Dictionary) -> void:
	var stars: Array = []
	for i in 4:
		stars.append(n.layer("solid", "star", {"reach": 2.0}, {"col_a": Color(1, 0.92, 0.35, 0.5), "col_b": Color(1.0, 0.55, 0.04, 0.2), "span": Vector4(-0.8, 0.8, 0, 0.25)}))
	n.ticks.append(func(me: Node3D, t: float, _d: float) -> void:
		for i in 4:
			var a := t * 3.6 + TAU * i / 4.0
			var s: MeshInstance3D = stars[i]
			s.position = Vector3(cos(a) * 0.60, 0.42 + sin(a) * 0.07 + sin(t * 5.0 + i) * 0.03, sin(a) * 0.42)
			s.rotation = Vector3(0.15, t * 4.0 + i, 0.2 * sin(t * 3.0 + i * 2.0))
			s.scale = Vector3.ONE * maxf(0.155 * (1.0 + 0.10 * sin(t * 8.0 + i * 1.7)) * me.gain * minf(me.alpha * me._fade, 1.0), 0.001))
	_drift(n, {"at": Vector3(0, 0.42, 0.1), "order": 1.0}, 1.0, 10, 0.9, Vector4(0.0, 0.25, 0.5, 0.2), Vector4(0, 1, 0, 0.6), Vector4(0.62, 0.05, 0.42, 1), 0.13, Color(1, 1, 0.8, 1.8), Color(1, 0.8, 0.2, 1.5), {"swirl": -3.6})


static func _portal(n: Node3D, _o: Dictionary) -> void:
	var violet := Color(0.62, 0.20, 1.0)
	var at := Vector3(0, 1.38, 0.12)
	_flash(n, 0, at + Vector3(0, 0, -0.35), 0.0, 0.0, 1.9, 1.9, _c(violet.lerp(Color.WHITE, 0.4), 0.45), _c(violet, 0.18), {"pulse": 0.05, "order": -1.0})
	_drift(n, {"at": at, "order": 1.0}, 0.0, 46, 1.5, Vector4(0.45, 0.95, 0.0, 0.0), Vector4(0, 0, 0, 1), Vector4(1.15, 1.55, 0.12, 2), 0.036, _c(violet, 1.6), Color(1, 0.88, 1, 2.4),
		{"radial": -1.0, "swirl": -1.9, "flags": AROUND_Z, "stretch": 0.16, "end": 0.9})
	_drift(n, {"at": at + Vector3(0, 0, 0.1), "order": 1.2}, 1.0, 14, 1.6, Vector4(0.1, 0.5, 0.0, 0.1), Vector4(0, 0, 0.4, 1), Vector4(0.85, 1.35, 0.1, 2), 0.15, Color(1, 0.95, 1, 1.9), _c(violet, 1.6), {"swirl": -0.7, "flags": AROUND_Z})
	_haze(n, {"at": Vector3(0, 0.10, 0.05), "order": 0.5}, 10, 2.4, Vector4(0.2, 0.7, 0.6, 0.05), Vector4(0, 0.15, 0.2, 0.7), Vector4(0.8, 0.04, 0.25, 0), 0.18, 0.42, Color(0.42, 0.26, 0.62, 0.5), Color(0.40, 0.30, 0.60, 0.2),
		{"burn": 0.8, "hot": _c(violet, 0.8), "radial": 0.6})


static func _rune(n: Node3D, o: Dictionary) -> void:
	var violet := Color(0.55, 0.18, 1.0)
	var once: bool = o.has("loop") and not o["loop"]
	var time := 4.0 if once else 0.0
	n.layer("rune", "floor", {"at": Vector3(0, 0.05, 0), "life": time, "size": 1.35, "order": -1.0, "reach": 1.3}, {"core": Color(1, 0.88, 1, 2.4), "edge": _c(violet, 0.7),
		"look": Vector4(0.45 if not once else 0.9, 0.25, 0.08, 1.0 if once else 0.0)})
	_tube(n, Vector3.ZERO, 0.0, time, Vector4(1.24, 1.24, 0.42, 0.55 if not once else 0.95), Color(1, 0.90, 1, 0.8), _c(violet, 0.22),
		{"middle": 0.3, "streaks": 12.0, "streaky": 0.9, "soft": 1.0, "fade_in": 0.2, "fade_out": 0.08, "speed": 0.8, "order": 0.3})
	if once:
		_sparks(n, {"at": Vector3(0, 0.05, 0), "life": time, "order": 1.0}, 40, Vector4(0.15, 0.7, 0.2, 0.12), Vector4(0, 1, 0, 0.05), Vector4(1.15, 0.01, 1.1, 1), 0.05,
			_c(violet.lerp(Color.WHITE, 0.5), 2.2), _c(violet, 1.8), {"kind": 2.0, "spread": 2.8})
	else:
		_drift(n, {"at": Vector3(0, 0.05, 0), "order": 1.0}, 1.0, 26, 2.6, Vector4(0.15, 0.65, 0.2, 0.0), Vector4(0, 1, 0, 0.06), Vector4(1.15, 0.01, 1.1, 1), 0.13, Color(1, 0.92, 1, 2.0), _c(violet.lerp(Color.WHITE, 0.2), 1.6), {"swirl": 0.3})


## A comet circling something (power-up bubbles).
static func _orb(n: Node3D, _o: Dictionary) -> void:
	var lime := Color(0.62, 1.0, 0.22)
	var ball: MeshInstance3D = n.layer("orb", "sphere", {"order": 1.0, "reach": 2.0}, {"ball": Vector4(0.125, 0.125, 0.10, 0.62), "core": Color(1, 1, 0.92, 2.4), "edge": _c(lime, 0.9), "look": Vector4(0, 3.0, 0, 0)})
	var glow := _flash(n, 0, Vector3.ZERO, 0.0, 0.0, 0.42, 0.42, _c(lime.lerp(Color.WHITE, 0.5), 0.9), _c(lime, 0.25), {"pulse": 0.08, "order": 0.8})
	_drift(n, {"at": Vector3(0, 0.58, 0), "order": 1.2}, 1.0, 9, 1.1, Vector4(0.05, 0.3, 0.5, 0.1), Vector4(0, 1, 0, 0.8), Vector4(0.45, 0.42, 0.3, 2), 0.10, Color(1, 1, 0.9, 1.7), _c(lime, 1.4))
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var a := -t * 3.5
		var at := Vector3(cos(a) * 0.50, 0.58 + sin(a) * 0.40, sin(a + 0.8) * 0.28)
		ball.position = at
		ball.rotation.z = atan2(-cos(a) * 0.40, sin(a) * 0.50)
		glow.position = at)


## Blows toward +x; the caller turns it (rot = -PI / 2 points it up).
static func _flame_jet(n: Node3D, _o: Dictionary) -> void:
	var out := Vector3(0, 0, -PI / 2.0)
	n.layer("flame", "flames", {"turn": out, "order": 1.0, "reach": 5.0}, {"fire": Vector4(0.44, 3.05, 0.42, 2.6), "form": Vector4(1, 0, 0, 1), "hot": Color(1, 0.44, 0.07, 1.6), "edge": Color(0.65, 0.07, 0.01, 0.92)})
	n.layer("flame", "flames", {"turn": out, "order": 1.3, "reach": 5.0}, {"fire": Vector4(0.20, 2.2, 0.30, 3.6), "form": Vector4(1, 0, 0, 1), "hot": Color(1, 0.72, 0.30, 1.7), "edge": Color(1, 0.35, 0.04, 0.5)})
	_haze(n, {"at": Vector3(0.7, 0, -0.05), "order": 0.5, "reach": 6.0}, 24, 0.62, Vector4(3.0, 5.2, 1.2, 1.2), Vector4(1, 0, 0, 0.10), Vector4(0.12, 0.12, 0.10, 0), 0.20, 0.52, _c(SOOT, 0.9), Color(0.34, 0.30, 0.30, 0.55),
		{"burn": 0.75, "hot": _c(FIRE, 1.7), "last": 0.9})
	_drift(n, {"at": Vector3(0.2, 0, 0.1), "order": 1.5, "reach": 6.0}, 0.0, 20, 0.55, Vector4(4.0, 9.0, 1.0, 1.0), Vector4(1, 0, 0, 0.14), Vector4(0.12, 0.12, 0.08, 0), 0.036, Color(1, 0.85, 0.5, 2.4), Color(1, 0.30, 0.04, 1.6))
	_flash(n, 0, Vector3(0.15, 0, 0.1), 0.0, 0.0, 0.55, 0.55, Color(1, 0.85, 0.55, 1.2), Color(1, 0.4, 0.08, 0.3), {"pulse": 0.15, "order": 1.4})


static func _torch(n: Node3D, _o: Dictionary) -> void:
	var at := Vector3(0, 0.52, 0.05)
	n.layer("flame", "flames", {"at": at, "order": 0.5, "reach": 2.0}, {"fire": Vector4(0.30, 0.98, 0.55, 1.25), "form": Vector4(0, 0, 0, 1), "hot": Color(1, 0.44, 0.08, 1.5), "edge": Color(0.72, 0.08, 0.01, 0.85)})
	_flash(n, 0, at + Vector3(0, 0.30, -0.1), 0.0, 0.0, 0.95, 0.95, Color(1, 0.62, 0.25, 0.35), Color(1, 0.42, 0.10, 0.08), {"pulse": 0.06, "order": -0.5})
	_drift(n, {"at": at + Vector3(0, 0.3, 0), "order": 1.0, "reach": 3.0}, 2.0, 9, 1.5, Vector4(0.5, 1.3, 0.5, 0.3), Vector4(0, 1, 0, 0.28), Vector4(0.10, 0.1, 0.08, 0), 0.036, Color(1, 0.75, 0.35, 2.2), Color(1, 0.28, 0.04, 1.6), {"flicker": 0.9})


static func _fireball(n: Node3D, _o: Dictionary) -> void:
	n.layer("orb", "sphere", {"order": 1.0, "reach": 3.0}, {"ball": Vector4(0.29, 0.29, 0.22, 0.85), "core": Color(1, 0.93, 0.62, 2.8), "edge": Color(1, 0.30, 0.03, 1.0), "look": Vector4(0, 5.0, 0, 0)})
	_haze(n, {"at": Vector3(-0.12, 0, -0.05), "order": 0.5, "reach": 4.0}, 26, 0.62, Vector4(2.2, 4.2, 0.6, 0.6), Vector4(-1, 0.0, 0, 0.07), Vector4(0.10, 0.10, 0.10, 0), 0.27, 0.40, _c(SOOT, 0.95), Color(0.36, 0.32, 0.32, 0.55),
		{"burn": 0.80, "hot": _c(FIRE, 1.8), "last": 0.95})
	_drift(n, {"order": 1.4, "reach": 4.0}, 0.0, 18, 0.55, Vector4(2.0, 6.5, 0.8, -1.0), Vector4(-1, 0.05, 0, 0.18), Vector4(0.2, 0.2, 0.15, 0), 0.036, Color(1, 0.85, 0.5, 2.4), Color(1, 0.28, 0.03, 1.6))
	_flash(n, 0, Vector3(0, 0, 0.2), 0.0, 0.0, 0.85, 0.85, Color(1, 0.8, 0.45, 0.9), Color(1, 0.38, 0.06, 0.25), {"pulse": 0.10, "order": 0.8})


## The origin is the tip; it points along +x.
static func _ice_lance(n: Node3D, _o: Dictionary) -> void:
	var ice := Color(0.45, 0.82, 1.0)
	var lance: MeshInstance3D = n.layer("spike", "lance", {"reach": 3.0}, {"col_a": Color(0.40, 0.76, 1.0, 0.1), "col_b": Color(0.03, 0.25, 0.74, 0.8), "rise": Vector4(0, 0, 0.01, 0.1), "look": Vector4(1, 0, 0, 0)})
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		lance.rotation = Vector3(t * 5.0, 0, 0))
	_haze(n, {"at": Vector3(-1.1, 0, 0), "order": -0.5, "reach": 4.0}, 14, 0.55, Vector4(1.6, 3.2, 1.0, 0.0), Vector4(-1, 0, 0, 0.08), Vector4(0.25, 0.08, 0.08, 0), 0.14, 0.32, Color(0.90, 0.97, 1, 0.55), Color(0.86, 0.95, 1, 0.2))
	_drift(n, {"at": Vector3(-0.8, 0, 0.1), "order": 1.0, "reach": 4.0}, 0.0, 9, 0.45, Vector4(2.0, 5.5, 0.8, 0.0), Vector4(-1, 0, 0, 0.16), Vector4(0.3, 0.22, 0.15, 0), 0.022, Color(0.75, 0.93, 1, 2.0), _c(ice, 1.6))
	_flash(n, 0, Vector3(-0.55, 0, -0.1), 0.0, 0.0, 0.8, 0.8, _c(ice.lerp(Color.WHITE, 0.4), 0.6), _c(ice, 0.18), {"pulse": 0.05, "order": -1.0})
	_flash(n, 4, Vector3(-0.08, 0, 0.2), 0.0, 0.0, 0.42, 0.42, Color(1, 1, 1, 1.4), _c(ice, 0.3), {"pulse": 0.25, "order": 1.5})


static func _plasma(n: Node3D, _o: Dictionary) -> void:
	var green := Color(0.10, 0.95, 0.45)
	n.layer("orb", "sphere", {"order": 1.0, "reach": 3.0}, {"ball": Vector4(0.27, 0.27, 0.25, 0.95), "core": Color(0.95, 1, 0.95, 2.6), "edge": _c(green, 0.95), "look": Vector4(0, 6.0, 0, 0)})
	n.layer("bolt", "bolts", {"order": 1.3, "reach": 2.0}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.20, 0.52, 0, 0.12), "core": Color(0.9, 1, 0.93, 2.6), "edge": _c(green, 0.4), "look": Vector4(0.055, 14.0, 0.62, 0.5)})
	_drift(n, {"at": Vector3(-0.2, 0, 0), "order": 0.8, "reach": 4.0}, 2.0, 26, 0.6, Vector4(2.0, 4.0, 0.8, 0.0), Vector4(-1, 0, 0, 0.09), Vector4(0.12, 0.13, 0.10, 0), 0.115, _c(green.lerp(Color.WHITE, 0.35), 1.8), _c(green, 1.3), {"flicker": 0.2, "end": 0.3})
	_flash(n, 0, Vector3(0, 0, 0.15), 0.0, 0.0, 0.85, 0.85, _c(green.lerp(Color.WHITE, 0.4), 0.8), _c(green, 0.22), {"pulse": 0.10, "order": 0.6})


static func _saw(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.10, 0.40, 1.0)
	n.layer("saw", "saw", {"order": 1.0, "reach": 1.5, "shadow": true}, {"core": Color(0.92, 0.98, 1, 2.1), "edge": _c(blue, 0.97), "look": Vector4(21.0, 0.345, 0, 0)})
	_flash(n, 0, Vector3(0, 0, -0.1), 0.0, 0.0, 0.62, 0.62, Color(0.55, 0.80, 1, 0.8), _c(blue, 0.28), {"pulse": 0.06, "order": 0.5})
	_drift(n, {"order": 1.4, "reach": 2.0}, 0.0, 12, 0.32, Vector4(1.4, 3.4, 2.0, 0.0), Vector4(0, 0, 0, 1), Vector4(0.30, 0.30, 0.05, 2), 0.026, Color(0.9, 0.97, 1, 2.4), _c(blue.lerp(Color.WHITE, 0.2), 1.8), {"radial": 0.5, "swirl": -7.0, "flags": AROUND_Z, "stretch": 0.05})


## Electricity climbing between two posts, 0.95 apart and 2.55 tall.
static func _arc(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.25, 0.60, 1.0)
	n.layer("bolt", "bolts", {"at": Vector3(0, 0.05, 0.05), "order": 1.0, "reach": 4.0}, {"from": Vector4(-0.475, 2.35, 0, 1), "to": Vector4(0.475, 0, 0, 0.13), "core": Color(0.95, 0.98, 1, 3.6), "edge": _c(blue, 0.6),
		"look": Vector4(0.15, 17.0, 0.75, 0), "grow": Vector4(0, 1, 0.3, 0.55)})
	_flash(n, 0, Vector3(0, 1.25, -0.1), 0.0, 0.0, 1.35, 1.35, _c(blue.lerp(Color.WHITE, 0.4), 0.35), _c(blue, 0.10), {"pulse": 0.10, "order": -0.5})
	_drift(n, {"at": Vector3(0, 1.3, 0.1), "order": 1.3, "reach": 4.0}, 0.0, 14, 0.5, Vector4(0.8, 3.0, 1.0, -6.0), Vector4(0, 0.6, 0.1, 0.9), Vector4(0.45, 1.2, 0.05, 0), 0.030, Color(0.9, 0.97, 1, 2.6), _c(blue, 1.8), {"flags": FLOOR})


static func _ball_lightning(n: Node3D, _o: Dictionary) -> void:
	var blue := Color(0.20, 0.50, 1.0)
	var parts: Array = [
		n.layer("orb", "sphere", {"order": 1.0, "reach": 2.0}, {"ball": Vector4(0.24, 0.24, 0.22, 0), "core": Color(0.95, 0.98, 1, 2.8), "edge": _c(blue, 0.95), "look": Vector4(0, 6.0, 0, 0)}),
		n.layer("bolt", "bolts", {"order": 1.4, "reach": 2.0}, {"from": Vector4(0, 0, 0, 2), "to": Vector4(0.16, 0.72, 0, 0.17), "core": Color(0.95, 0.98, 1, 3.2), "edge": _c(blue, 0.5), "look": Vector4(0.085, 13.0, 0.75, 0.5)}),
		_flash(n, 0, Vector3.ZERO, 0.0, 0.0, 0.95, 0.95, Color(0.6, 0.82, 1, 0.9), _c(blue, 0.25), {"pulse": 0.12, "order": 0.6}),
		_drift(n, {"order": 0.8, "reach": 3.0}, 2.0, 16, 0.7, Vector4(0.2, 0.9, 1.0, -0.4), Vector4(0, 0.3, 0, 1), Vector4(0.2, 0.2, 0.2, 0), 0.06, Color(0.8, 0.93, 1, 2.0), _c(blue, 1.5))]
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var at := Vector3(sin(t * 1.6) * 0.55, 1.15 + sin(t * 2.3) * 0.28, cos(t * 1.1) * 0.25)
		for p: Node3D in parts:
			p.position = at)


## Dark fire licking around King Bear's feet.
static func _shadow_flames(n: Node3D, _o: Dictionary) -> void:
	var violet := Color(0.58, 0.14, 1.0)
	n.layer("flame", "flame_ring", {"at": Vector3(0, -0.02, 0), "order": -0.8, "reach": 3.0}, {"fire": Vector4(0.24, 1.25, 0.60, 1.3), "form": Vector4(0, 0.66, 0.9, 1), "hot": _c(violet, 1.7), "edge": Color(0.16, 0.01, 0.34, 0.92)})
	n.layer("flame", "flame_ring", {"at": Vector3(0, -0.02, 0), "order": 0.8, "reach": 3.0, "turn": Vector3(0, 0.24, 0)}, {"fire": Vector4(0.17, 0.62, 0.55, 1.6), "form": Vector4(0, 0.74, 0.6, 1), "hot": _c(violet.lerp(Color(1, 0.4, 1), 0.3), 1.6), "edge": Color(0.20, 0.02, 0.40, 0.85)})
	_haze(n, {"at": Vector3(0, 0.45, -0.25), "order": -1.2, "reach": 4.0}, 16, 1.9, Vector4(0.5, 1.2, 0.3, 0.12), Vector4(0, 1, 0, 0.15), Vector4(0.65, 0.2, 0.3, 0), 0.26, 0.60, Color(0.17, 0.09, 0.26, 0.85), Color(0.14, 0.11, 0.20, 0.45),
		{"burn": 0.42, "hot": _c(violet, 1.1)})
	_drift(n, {"at": Vector3(0, 0.1, 0.1), "order": 1.0, "reach": 4.0}, 2.0, 22, 1.7, Vector4(0.5, 1.7, 0.3, 0.2), Vector4(0, 1, 0, 0.10), Vector4(0.80, 0.1, 0.5, 1), 0.050, Color(0.95, 0.65, 1, 2.2), _c(violet, 1.8), {"swirl": 0.8})


static func _sunburst(n: Node3D, _o: Dictionary) -> void:
	var gold := Color(1.0, 0.76, 0.30)
	_flash(n, 3, Vector3(0, 0, -0.3), 0.0, 0.0, 1.95, 1.95, Color(1, 0.98, 0.88, 1.5), _c(gold, 0.45), {"count": 16.0, "uneven": 1.0, "spin": 0.22, "order": -1.0, "pull": 0.0})
	_flash(n, 3, Vector3(0, 0, -0.35), 0.0, 0.0, 1.45, 1.45, Color(1, 0.95, 0.8, 1.2), _c(gold.lerp(Color(1, 0.5, 0.7), 0.35), 0.3), {"count": 10.0, "uneven": 0.8, "spin": -0.35, "order": -1.2, "pull": 0.0})
	_drift(n, {"at": Vector3(0, 0, 0.1), "order": 1.0}, 1.0, 14, 1.8, Vector4(0.1, 0.45, 0.4, 0.0), Vector4(0, 0, 0, 1), Vector4(0.9, 0.9, 0.2, 2), 0.17, Color(1, 1, 0.94, 2.0), _c(gold, 1.6), {"radial": 0.6})


# ------------------------------------------------------------------ critters

## Common flight: `path` gives the place at a time; the critter looks where it is going.
static func _fly(n: Node3D, m: MeshInstance3D, size: float, pitch: float, path: Callable) -> void:
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var here: Vector3 = path.call(t)
		var ahead: Vector3 = path.call(t + 0.06)
		var dir := (ahead - here)
		var flat := Vector2(dir.x, dir.z)
		var yaw := atan2(flat.x, flat.y) if flat.length() > 0.0005 else 0.0
		var bank := clampf((ahead - here).x * 2.0, -0.4, 0.4)
		m.position = here
		m.basis = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -clampf(dir.y * 5.0, -0.5, 0.5)) * Basis(Vector3.BACK, -bank * 0.4)
		m.scale = Vector3.ONE * size)


static func _butterfly(n: Node3D, o: Dictionary) -> void:
	var sets := [[Color(0.10, 0.55, 1.0), Color(1.0, 0.70, 0.15)], [Color(1.0, 0.50, 0.06), Color(1.0, 0.9, 0.3)], [Color(0.98, 0.35, 0.62), Color(1.0, 0.85, 0.3)], [Color(0.98, 0.88, 0.25), Color(1.0, 0.45, 0.1)]]
	var c: Array = sets[randi() % sets.size()] if not o.has("tint") else sets[0]
	var off := randf() * 20.0
	var m: MeshInstance3D = n.layer("critter", "butterfly", {"reach": 2.0, "shadow": true}, {"col_a": _c(c[0], 0.22), "col_b": Color(0.03, 0.04, 0.12, 0.0), "col_c": c[1], "flap": Vector4(13.0, 0.95, 0.35, 0)})
	_critter_life(n, o, 3.2)
	_fly(n, m, 0.92, 0.85, func(t: float) -> Vector3:
		t = t * 0.75 + off
		return Vector3(sin(t * 0.9) * 0.85 + sin(t * 2.3) * 0.15, sin(t * 1.7) * 0.35 + sin(t * 5.1) * 0.07, cos(t * 0.7) * 0.35))


static func _bird(n: Node3D, o: Dictionary) -> void:
	var off := randf() * 20.0
	var m: MeshInstance3D = n.layer("critter", "bird", {"reach": 4.0, "shadow": true}, {"col_a": Color(0.16, 0.42, 0.90, 0.06), "col_b": Color(0.05, 0.12, 0.36, 1.0), "col_c": Color(1.0, 0.42, 0.10, 0), "flap": Vector4(15.0, 0.85, 0.18, 0)})
	_critter_life(n, o, 4.0)
	_fly(n, m, 1.05, 0.12, func(t: float) -> Vector3:
		t = t * 0.62 + off
		return Vector3(sin(t) * 2.1, sin(t * 1.9) * 0.40, cos(t) * 0.75))
	# flap, flap, flap, glide
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var g := smoothstep(0.55, 0.65, fposmod(t * 0.45 + off, 1.0)) * (1.0 - smoothstep(0.90, 1.0, fposmod(t * 0.45 + off, 1.0)))
		m.set_instance_shader_parameter(&"flap", Vector4(15.0, 0.85, 0.18, g)))


static func _bat(n: Node3D, o: Dictionary) -> void:
	var off := randf() * 20.0
	var m: MeshInstance3D = n.layer("critter", "bat", {"reach": 3.0, "shadow": true}, {"col_a": Color(0.55, 0.12, 0.26, 0.12), "col_b": Color(0.16, 0.05, 0.14, 2.0), "col_c": Color(0.95, 0.30, 0.35, 0), "flap": Vector4(14.0, 0.95, 0.10, 0)})
	_critter_life(n, o, 3.2)
	_fly(n, m, 1.05, 0.35, func(t: float) -> Vector3:
		t = t * 0.95 + off
		return Vector3(sin(t * 1.1) * 1.0 + sin(t * 3.1) * 0.12, sin(t * 2.2) * 0.32 + absf(sin(t * 4.7)) * 0.10, cos(t * 0.8) * 0.45))


## Played once (the menu does that), a critter flies in, stays a moment and leaves.
static func _critter_life(n: Node3D, o: Dictionary, time: float) -> void:
	if o.has("loop") and not o["loop"]:
		n.life = time
		n.ticks.append(func(me: Node3D, t: float, _d: float) -> void:
			me._fade = minf(smoothstep(0.0, 0.3, t), 1.0 - smoothstep(time - 0.4, time, t))
			me._dirty = true)


static func _wisp(n: Node3D, _o: Dictionary) -> void:
	var off := randf() * 20.0
	var teal := Color(0.10, 0.85, 0.92)
	var body: MeshInstance3D = n.layer("wisp", "sphere", {"order": 1.0, "reach": 2.0}, {"core": Color(0.88, 1, 1, 1.9), "edge": _c(teal, 0.85)})
	var glow := _flash(n, 0, Vector3.ZERO, 0.0, 0.0, 0.85, 0.85, _c(teal.lerp(Color.WHITE, 0.3), 0.55), _c(teal, 0.15), {"pulse": 0.10, "order": 0.5})
	var dots := _drift(n, {"order": 0.8, "reach": 3.0}, 2.0, 11, 1.5, Vector4(0.1, 0.5, 0.4, 0.25), Vector4(0, 1, 0, 0.7), Vector4(0.12, 0.12, 0.12, 0), 0.045, _c(teal.lerp(Color.WHITE, 0.4), 2.0), _c(teal, 1.5))
	n.ticks.append(func(_n: Node3D, t: float, _d: float) -> void:
		var a := t * 0.9 + off
		var at := Vector3(sin(a) * 0.45, 1.15 + sin(a * 2.0) * 0.22, cos(a * 0.7) * 0.2)
		var vx := cos(a) * 0.45
		body.position = at
		glow.position = at + Vector3(0, 0.05, -0.1)
		dots.position = at + Vector3(0, 0.1, 0)
		body.set_instance_shader_parameter(&"lean", Vector4(-vx * 0.75, 0, vx * 1.6, 0)))


# ------------------------------------------------------------------ gentle accents on pick-ups (the models are separate)

static func _shine(n: Node3D, y: float, r: float, c: Color, twinkles: int) -> void:
	_flash(n, 0, Vector3(0, y, -0.25), 0.0, 0.0, r, r, _c(c.lerp(Color.WHITE, 0.3), 0.50), _c(c, 0.14), {"pulse": 0.07, "order": -1.0, "pull": 0.0})
	_drift(n, {"at": Vector3(0, y, 0.15), "order": 1.0}, 1.0, twinkles, 1.7, Vector4(0.02, 0.18, 0.5, 0.05), Vector4(0, 1, 0, 0.8), Vector4(r * 0.62, r * 0.62, 0.15, 2), 0.13, Color(1, 1, 1, 1.8), _c(c.lerp(Color.WHITE, 0.3), 1.5))


static func _star(n: Node3D, _o: Dictionary) -> void:
	_flash(n, 3, Vector3(0, 0.74, -0.3), 0.0, 0.0, 1.15, 1.15, Color(1, 0.95, 0.7, 0.8), Color(1, 0.72, 0.15, 0.25), {"count": 5.0, "uneven": 1.0, "spin": 0.5, "order": -1.1, "pull": 0.0})
	_shine(n, 0.74, 0.85, Color(1, 0.75, 0.18), 9)


static func _heart(n: Node3D, _o: Dictionary) -> void:
	_shine(n, 0.55, 0.65, Color(1, 0.22, 0.32), 6)


static func _gem(n: Node3D, _o: Dictionary) -> void:
	_shine(n, 0.50, 0.55, Color(1, 0.12, 0.25), 5)


static func _shard(n: Node3D, _o: Dictionary) -> void:
	_shine(n, 0.78, 0.75, Color(0.65, 0.28, 1.0), 8)


# ------------------------------------------------------------------ bursts and shock waves

static func burst(n: Node3D, amount: int, color: Color, speed: float, dir: Vector3, spread_deg: float, gravity: float, size: float, life: float) -> void:
	var aim := Vector4(dir.x, dir.y, dir.z, clampf(spread_deg / 150.0, 0.02, 1.0))
	if spread_deg > 150.0:
		aim.w = 1.0
	var sat := color.s
	var solid := _c(color, 1.0)
	var fall := -gravity
	var spot := Vector4(size * 0.6, size * 0.6, size * 0.6, 0)
	var earthy := sat >= 0.33 and sat < 0.75 and color.v < 0.92 and color.h > 0.02 and color.h < 0.17
	if earthy:
		# crumbs of earth, wood or fur-brown fluff, with a breath of dust
		var pieces := clampi(amount, 1, 28)
		_debris(n, "rocks", {"life": life * 1.5}, pieces, Vector4(speed * 0.45, speed * 1.05, 0.6, minf(fall * 1.1, -4.0)), aim, spot, size * 0.62,
			solid, solid.darkened(0.35), {"uneven": 0.5})
		_smoke(n, {"life": life * 1.7, "order": 0.2}, clampi(ceili(amount * 0.5), 2, 14), Vector4(speed * 0.2, speed * 0.6, 4.0, 0.3), aim, spot, size * 0.9, size * 2.6,
			_c(solid.lerp(DUST, 0.55), 0.75 * color.a), _c(solid.lerp(DUST, 0.7), 0.35 * color.a))
	elif sat < 0.29 or color.a < 0.97:
		# soft dust, snow or cloud
		_smoke(n, {"life": life * 1.8}, clampi(amount, 1, 40), Vector4(speed * 0.35, speed, 4.2, clampf(fall * 0.08, -1.0, 0.5)), aim, spot, size * 0.95, size * 2.9,
			_c(solid, 0.92 * color.a), _c(solid.lerp(Color(0.9, 0.9, 0.92), 0.3), 0.45 * color.a), {"uneven": 0.45, "swell": 2.6})
	elif gravity <= 0.0 or size < 0.09 and speed < 1.5:
		_twinkles(n, {"life": life * 1.4, "order": 1.0}, clampi(amount, 1, 60), Vector4(speed * 0.3, speed, 1.0, fall), aim, spot, size * 1.7,
			_c(solid.lerp(Color.WHITE, 0.4), 2.0), _c(solid, 1.7), {"spread": 0.05})
	else:
		_sparks(n, {"life": life * 1.25, "order": 1.0}, clampi(amount * 2, 1, 80), Vector4(speed * 0.5, speed * 1.5, 2.6, fall), aim, spot, clampf(size * 0.36, 0.03, 0.07),
			_c(solid.lerp(Color.WHITE, 0.25), 2.6), _c(solid, 1.8))
		_twinkles(n, {"life": life * 1.4, "order": 1.2}, clampi(ceili(amount * 0.5), 1, 20), Vector4(speed * 0.3, speed * 0.7, 2.4, fall * 0.4), aim, spot, size * 1.5,
			_c(solid.lerp(Color.WHITE, 0.5), 2.0), _c(solid, 1.7), {"spread": 0.04})


static func shockwave(n: Node3D, radius: float, color: Color, time: float) -> void:
	_shock(n, Vector3(0, 0.05, 0), 0.0, time, radius, _c(color.lerp(Color.WHITE, 0.6), 2.2), _c(color, 0.6))
	_tube(n, Vector3.ZERO, 0.0, time * 0.8, Vector4(radius * 0.1, radius * 0.86, radius * 0.22, radius * 0.08), _c(color.lerp(Color.WHITE, 0.6), 1.2), _c(color, 0.3),
		{"middle": 0.35, "streaks": 14.0, "soft": 0.9, "fade_in": 0.05, "fade_out": 0.6, "speed": 4.0})
	n.ripple(Vector3(0, radius * 0.12, 0.3), radius, 0.028, 0.0, time)
