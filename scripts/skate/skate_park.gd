class_name SkatePark
## The test park for the skate physics test (docs/skate-test.md). Built from CSG shapes with
## collision. Every ramp is a 2D side profile (u = along the run, y = up) pushed out sideways.
## Start: (0, 0, 0), facing -Z (north). Layout, seen from above:
##
##            [ NORTH QUARTER PIPE  z -110 ]
##   [BANK x-35]        [kicker x12 z-60]       [ HALF PIPE x 30, runs along X ]
##   [GAP: launch x-14 z-30, gap 4 m, landing]  [kicker x0 z-20]
##                         START (0,0,0)
##            [ SOUTH QUARTER PIPE  z +20 ]

const START := Vector3(0, 0.35, 0)
const KICKER := Vector3(0, 0, -20)              # foot of the kicker; it rises to -Z
const KICKER_L := 3.0
const KICKER_H := 1.0
const GAP_X := -14.0
const GAP_LAUNCH_Z := -30.0                     # foot of the launch ramp
const GAP_L := 5.0
const GAP_H := 1.6
const GAP := 4.0                                # open gap between the lip and the landing deck
const NORTH_QP_Z := -110.0                      # foot of the north quarter pipe
const SOUTH_QP_Z := 20.0
const QP_R := 3.4                               # quarter pipe transition radius
const QP_DEG := 86.0                            # quarter pipe: the top of the curve is this steep
const HP_X := 30.0                              # half pipe centre (x)
const HP_Z := -40.0
const HP_FLAT := 6.0

static func build(parent: Node3D) -> void:
	var floor_box := CSGBoxWithCollision.make(Vector3(150, 1, 150), Vector3(0, -0.5, -45))
	floor_box.material = _checker(Color(0.42, 0.42, 0.46), Color(0.36, 0.36, 0.4), 0.25)
	parent.add_child(floor_box)
	var orange := _checker(Color(0.93, 0.55, 0.2), Color(0.85, 0.47, 0.16), 0.5)
	var teal := _checker(Color(0.2, 0.62, 0.62), Color(0.16, 0.54, 0.55), 0.5)
	var plum := _checker(Color(0.55, 0.3, 0.6), Color(0.48, 0.25, 0.53), 0.5)
	# kicker in front of the start
	_ramp(parent, _kicker(KICKER_L, KICKER_H), 4.0, KICKER, Vector3.FORWARD, orange)
	# a second kicker
	_ramp(parent, _kicker(2.4, 0.7), 3.0, Vector3(12, 0, -60), Vector3.FORWARD, orange)
	# the gap: launch ramp, open gap, landing deck + down ramp
	_ramp(parent, _kicker(GAP_L, GAP_H), 5.0, Vector3(GAP_X, 0, GAP_LAUNCH_Z), Vector3.FORWARD, teal)
	var land := PackedVector2Array([Vector2(0, 0), Vector2(0, GAP_H), Vector2(2.0, GAP_H), Vector2(9.0, 0)])
	_ramp(parent, land, 5.0, Vector3(GAP_X, 0, GAP_LAUNCH_Z - GAP_L - GAP), Vector3.FORWARD, teal)
	# quarter pipes at both ends
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 40.0, Vector3(0, 0, NORTH_QP_Z), Vector3.FORWARD, plum)
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 40.0, Vector3(0, 0, SOUTH_QP_Z), Vector3.BACK, plum)
	# half pipe: two quarter pipes face each other across X
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 14.0, Vector3(HP_X + HP_FLAT * 0.5, 0, HP_Z), Vector3.RIGHT, teal)
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 14.0, Vector3(HP_X - HP_FLAT * 0.5, 0, HP_Z), Vector3.LEFT, teal)
	# bank / funbox: up, deck, down
	var bank := PackedVector2Array([Vector2(0, 0), Vector2(4, 1.2), Vector2(8, 1.2), Vector2(12, 0)])
	_ramp(parent, bank, 8.0, Vector3(-35, 0, -64), Vector3.FORWARD, orange)

## A curved kicker: y = h (u / l)², launch angle atan(2h / l).
static func _kicker(l: float, h: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 9:
		var u := l * i / 8.0
		p.append(Vector2(u, h * pow(u / l, 2.0)))
	p.append(Vector2(l, 0))
	return p

## A quarter pipe: a circle of radius r from flat to `deg`, then a deck `deck` m long.
static func _quarter(r: float, deg: float, deck: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var steps := 14
	var top := Vector2.ZERO
	for i in steps + 1:
		var a := deg_to_rad(deg) * i / steps
		top = Vector2(r * sin(a), r * (1.0 - cos(a)))
		p.append(top)
	p.append(Vector2(top.x + deck, top.y))
	p.append(Vector2(top.x + deck, 0))
	return p

## Place a profile: its foot (u = 0) at `foot`, rising along horizontal `dir`, `width` wide.
static func _ramp(parent: Node3D, profile: PackedVector2Array, width: float, foot: Vector3, dir: Vector3, mat: Material) -> CSGPolygon3D:
	var c := CSGPolygon3D.new()
	c.polygon = profile
	c.depth = width
	c.use_collision = true
	c.material = mat
	var yaw := atan2(-dir.z, dir.x)                # local +X -> dir
	var b := Basis(Vector3.UP, yaw)
	c.transform = Transform3D(b, foot + b * Vector3(0, 0, width * 0.5))   # extrusion runs to -Z: centre it
	parent.add_child(c)
	return c

## Flat 2-tone checker, world-space triplanar, 1 texel = 1 / (4 * scale) m. Nearest filter = chunky.
static func _checker(a: Color, b: Color, scale: float) -> StandardMaterial3D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		for x in 4:
			img.set_pixel(x, y, a if (x / 2 + y / 2) % 2 == 0 else b)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 1.0
	return m

class CSGBoxWithCollision:
	static func make(size: Vector3, pos: Vector3) -> CSGBox3D:
		var b := CSGBox3D.new()
		b.size = size
		b.position = pos
		b.use_collision = true
		return b
