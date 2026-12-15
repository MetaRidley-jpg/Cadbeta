class_name SkateRig
extends Node3D
## THE RIG (T 2026-12-14: "add a basic rig we can use as a temporary universal skeleton, create 4-6
## trick poses including hugging the board, jumping and looking at the camera and spinning 360, a one
## handed hand stand, and laying cutely on the board"). docs/skate-test.md "The rig".
##
## A Skeleton3D for the ONE merged rider OBJ. SKIN (rigid, weight 1, built ONCE per mesh in a static
## cache, never per frame): rider_rig.json's own `vertex_joint` (matched by position to the imported
## vertices, when the OBJ text can be read and the counts match), else our rule (skin_bones: each
## connected solid = one part, nearest bone segment inside it; agrees 99.8 % with vertex_joint, a test).
## JOINTS: rider_rig.json (load_joints; any vertex order, any model), else the JOINTS defaults.
## MODEL SPACE: the deck top = y 0, her front = +Z, up = +Y, HER LEFT = +X ("_l" bones are on +X).
## Poses = per-bone rotations relative to the rest (euler deg, model axes), + AIMS (a bone points along
## a global direction: arms reach) + PINS (contact points moved onto the deck by a root shift) + FLAT
## bones (a sole stays level), blended in BLEND_T s. REST = the model as it is; RIDE = the sideways stance.

const RIG_JSON := "res://art/skate/rider3d/rider_rig.json"
const BLEND_T := 0.12           # pose cross-fade (s)
const LOOK_RATE := 12.0         # LOOK: the head + torso follow the camera at this rate (1/s)
const DECK_Y := 0.0             # the deck top in model space (the rider stands on it)

## [bone, parent] in order (parents first). Index = bone index in the Skeleton3D.
const BONES := [
	["hips", ""], ["spine", "hips"], ["chest", "spine"], ["neck", "chest"], ["head", "neck"],
	["shoulder_l", "chest"], ["upper_arm_l", "shoulder_l"], ["forearm_l", "upper_arm_l"], ["hand_l", "forearm_l"],
	["shoulder_r", "chest"], ["upper_arm_r", "shoulder_r"], ["forearm_r", "upper_arm_r"], ["hand_r", "forearm_r"],
	["thigh_l", "hips"], ["shin_l", "thigh_l"], ["foot_l", "shin_l"],
	["thigh_r", "hips"], ["shin_r", "thigh_r"], ["foot_r", "shin_r"],
]
## Joint (pivot) positions, model space (m). hand_tip_* = the end of each hand (skinning + pins), not a bone.
const JOINTS := {
	"hips": Vector3(0.04, 0.66, 0.03), "spine": Vector3(0.04, 0.80, 0.03), "chest": Vector3(0.04, 0.95, 0.03),
	"neck": Vector3(0.03, 1.10, 0.05), "head": Vector3(0.03, 1.19, 0.04),
	"shoulder_l": Vector3(0.07, 1.07, 0.0), "upper_arm_l": Vector3(0.12, 1.07, 0.0),
	"forearm_l": Vector3(0.17, 0.94, 0.01), "hand_l": Vector3(0.23, 0.81, 0.02), "hand_tip_l": Vector3(0.35, 0.62, 0.07),
	"shoulder_r": Vector3(0.0, 1.07, -0.04), "upper_arm_r": Vector3(-0.06, 1.07, -0.05),
	"forearm_r": Vector3(-0.10, 0.95, -0.05), "hand_r": Vector3(-0.18, 0.81, -0.04), "hand_tip_r": Vector3(-0.27, 0.62, -0.03),
	"thigh_l": Vector3(0.13, 0.64, 0.03), "shin_l": Vector3(0.12, 0.36, 0.04), "foot_l": Vector3(0.13, 0.10, 0.04),
	"thigh_r": Vector3(-0.03, 0.64, 0.01), "shin_r": Vector3(-0.05, 0.36, 0.01), "foot_r": Vector3(-0.08, 0.10, 0.01),
}

## THE POSES. "rot": bone -> euler deg (X: + tips the bone's top toward her front; Y: + turns her face
## to her left; Z: + swings a hanging limb toward her left). "flat": these bones keep a level global
## rotation (soles on the deck). "pin": [bone, point (rest, model space), target, axis mask]: the root
## shifts so the points (averaged) reach their targets; target null = the point's rest position.
## "aim": bone -> [the joint it points at, a global direction (model space), opt. twist deg] (after "rot").
## "root": an extra root shift (m). "look": [spine, chest, neck, head] yaw caps (deg): the torso + head
## turn toward the camera (LOOK SPIN). Names are the API: SkateBoard + tests use them.
const STANCE_YAW := -100.0      # SIDEWAYS STANCE (T 2026-12-14): the hips turn this far (deg; - = her left foot to
const POSES := {               # the NOSE = regular, and 10 deg open to the chase camera); the head looks up the board
	"rest": {},                 # REST = the model as it is (no bone moves): checks + the skin debug
	"ride": {                   # RIDE: sideways on the deck, a soft crouch, feet wide, arms loose, eyes to the nose
		"rot": {"hips": Vector3(10, STANCE_YAW, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(0, 18, 0), "neck": Vector3(0, 20, 0), "head": Vector3(-6, 46, 0),
			"thigh_l": Vector3(-34, 0, 16), "shin_l": Vector3(56, 0, 0), "thigh_r": Vector3(-30, 0, -16), "shin_r": Vector3(52, 0, 0),
			"upper_arm_l": Vector3(-10, 0, 26), "forearm_l": Vector3(-24, 0, 0), "upper_arm_r": Vector3(-6, 0, -24), "forearm_r": Vector3(-20, 0, 0)},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", Vector3(0, 0.10, 0), Vector3(0, 1, 0)], ["foot_r", "foot_r", Vector3(0, 0.10, 0), Vector3(0, 1, 0)]]},
	"front": {                  # FRONT (T 2026-12-15): she turns to face the chase camera (the TAIL) on a calm straight:
		"rot": {"hips": Vector3(-6, 180, 0), "spine": Vector3(4, 0, 0), "chest": Vector3(2, 0, 0), "head": Vector3(8, 0, 12),   # a soft crouch,
			"thigh_l": Vector3(-26, 0, -4), "shin_l": Vector3(44, 0, 0), "thigh_r": Vector3(-20, 0, 4), "shin_r": Vector3(38, 0, 0),   # head tilted
			"upper_arm_l": Vector3(-14, 0, 22), "forearm_l": Vector3(-70, 0, -30), "upper_arm_r": Vector3(-14, 0, -22), "forearm_r": Vector3(-70, 0, 30)},   # fists on her hips
		"flat": ["foot_l", "foot_r"],
		"root": Vector3(-0.085, 0, 0),           # turned round, her stance sits off centre: back over the deck
		"pin": [["foot_l", "foot_l", Vector3(0, 0.10, 0), Vector3(0, 1, 0)], ["foot_r", "foot_r", Vector3(0, 0.10, 0), Vector3(0, 1, 0)]]},
	"pop": {                    # CROUCH / POP: the sideways stance, sunk low to load the ollie, arms out
		"rot": {"hips": Vector3(22, STANCE_YAW, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(4, 18, 0), "neck": Vector3(0, 20, 0), "head": Vector3(-18, 46, 0),
			"thigh_l": Vector3(-70, 0, 16), "shin_l": Vector3(112, 0, 0), "thigh_r": Vector3(-66, 0, -16), "shin_r": Vector3(108, 0, 0),
			"upper_arm_l": Vector3(-25, 0, 44), "forearm_l": Vector3(-30, 0, 0), "upper_arm_r": Vector3(-25, 0, -44), "forearm_r": Vector3(-30, 0, 0)},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", Vector3(0, 0.10, 0), Vector3(0, 1, 0)], ["foot_r", "foot_r", Vector3(0, 0.10, 0), Vector3(0, 1, 0)]]},
	"jump": {                   # JUMP: a plain ollie air: sideways, knees pulled up to the deck, arms up and out
		"rot": {"hips": Vector3(14, STANCE_YAW, 0), "spine": Vector3(6, 0, 0), "chest": Vector3(0, 18, 0), "neck": Vector3(0, 20, 0), "head": Vector3(-12, 46, 0),
			"thigh_l": Vector3(-84, 0, 14), "shin_l": Vector3(118, 0, 0), "thigh_r": Vector3(-76, 0, -14), "shin_r": Vector3(112, 0, 0),
			"upper_arm_l": Vector3(-30, 0, 70), "forearm_l": Vector3(-40, 0, 0), "upper_arm_r": Vector3(-20, 0, -64), "forearm_r": Vector3(-36, 0, 0)},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", Vector3(0, 0.10, 0), Vector3(0, 1, 0)], ["foot_r", "foot_r", Vector3(0, 0.10, 0), Vector3(0, 1, 0)]]},
	"land": {                   # LAND: the touchdown absorb: sunk deepest, chest over the knees, arms swing forward-down
		"rot": {"hips": Vector3(30, STANCE_YAW, 0), "spine": Vector3(12, 0, 0), "chest": Vector3(8, 18, 0), "neck": Vector3(0, 20, 0), "head": Vector3(-26, 46, 0),
			"thigh_l": Vector3(-88, 0, 18), "shin_l": Vector3(130, 0, 0), "thigh_r": Vector3(-84, 0, -18), "shin_r": Vector3(126, 0, 0),
			"upper_arm_l": Vector3(-50, 0, 34), "forearm_l": Vector3(-36, 0, 0), "upper_arm_r": Vector3(-46, 0, -34), "forearm_r": Vector3(-34, 0, 0)},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", Vector3(0, 0.10, 0), Vector3(0, 1, 0)], ["foot_r", "foot_r", Vector3(0, 0.10, 0), Vector3(0, 1, 0)]]},
	"hug": {                    # BOARD HUG (a flip grab): a tight tuck, arms wrapped down round the shins to the deck edges
		"rot": {"hips": Vector3(30, 0, 0), "spine": Vector3(16, 0, 0), "chest": Vector3(12, 0, 0), "neck": Vector3(-10, 0, 0), "head": Vector3(-24, 0, 10),
			"thigh_l": Vector3(-128, 0, 4), "shin_l": Vector3(146, 0, 0), "thigh_r": Vector3(-128, 0, -4), "shin_r": Vector3(146, 0, 0)},
		"aim": {"upper_arm_l": ["forearm_l", Vector3(0.45, -0.7, 0.3)], "forearm_l": ["hand_l", Vector3(0.1, -0.9, 0.2)], "hand_l": ["hand_tip_l", Vector3(-0.35, -0.9, 0.1)],
			"upper_arm_r": ["forearm_r", Vector3(-0.45, -0.7, 0.3)], "forearm_r": ["hand_r", Vector3(-0.1, -0.9, 0.2)], "hand_r": ["hand_tip_r", Vector3(0.35, -0.9, 0.1)]},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", null, Vector3.ONE], ["foot_r", "foot_r", null, Vector3.ONE]]},
	"look": {                   # LOOK SPIN: a jump pose (knees tucked, one arm out, one hand up = a wave);
		"rot": {"hips": Vector3(6, 0, 0), "head": Vector3(0, 0, 10),   # the torso + head turn to the CAMERA
			"thigh_l": Vector3(-48, 0, 6), "shin_l": Vector3(84, 0, 0), "thigh_r": Vector3(-30, 0, -6), "shin_r": Vector3(62, 0, 0)},
		"aim": {"upper_arm_l": ["forearm_l", Vector3(0.95, 0.35, 0.1)], "forearm_l": ["hand_l", Vector3(0.45, 0.9, 0.1)], "hand_l": ["hand_tip_l", Vector3(0.3, 1, 0.15)],
			"upper_arm_r": ["forearm_r", Vector3(-0.85, -0.4, 0.2)], "forearm_r": ["hand_r", Vector3(-0.9, -0.1, 0.3)], "hand_r": ["hand_tip_r", Vector3(-0.9, 0.0, 0.3)]},
		"flat": ["foot_l", "foot_r"],
		"pin": [["foot_l", "foot_l", null, Vector3(0, 1, 0)], ["foot_r", "foot_r", null, Vector3(0, 1, 0)]],
		"look": [25.0, 35.0, 35.0, 70.0]},
	"handstand": {              # ONE-HANDED HANDSTAND: upside down at 45 deg, her head over the TAIL (her face to
		"rot": {"hips": Vector3(-135, 0, 0), "head": Vector3(-10, 0, 0),   # the chase camera), her LEFT hand flat on the deck,
			"thigh_l": Vector3(-50, 0, 8), "shin_l": Vector3(95, 0, 0), "thigh_r": Vector3(10, 0, -12), "shin_r": Vector3(10, 0, 0)},   # one leg bent (a stag)
		"aim": {"upper_arm_l": ["forearm_l", Vector3(-0.12, -1, 0)], "forearm_l": ["hand_l", Vector3(-0.1, -1, 0)], "hand_l": ["hand_tip_l", Vector3(0, -1, 0.15)],
			"upper_arm_r": ["forearm_r", Vector3(-0.9, 0.35, 0)], "forearm_r": ["hand_r", Vector3(-0.85, 0.5, 0)], "hand_r": ["hand_tip_r", Vector3(-0.8, 0.6, 0)]},
		"pin": [["hand_l", "hand_tip_l", Vector3(0, DECK_Y + 0.035, -0.3), Vector3(1, 1, 1)]]},
	"lay": {                    # LAY: on her belly along the deck, chin on her hands, feet kicked up
		"rot": {"hips": Vector3(90, 0, 0), "spine": Vector3(-4, 0, 0), "chest": Vector3(-10, 0, 0), "neck": Vector3(-30, 0, 0), "head": Vector3(-36, 0, 10),
			"thigh_l": Vector3(4, 0, 3), "shin_l": Vector3(100, 0, -14), "foot_l": Vector3(30, 0, 0),
			"thigh_r": Vector3(4, 0, -3), "shin_r": Vector3(128, 0, 14), "foot_r": Vector3(30, 0, 0)},
		"aim": {"upper_arm_l": ["forearm_l", Vector3(0.15, -1, 0.35)], "forearm_l": ["hand_l", Vector3(-0.35, 0.6, 0.7)], "hand_l": ["hand_tip_l", Vector3(-0.5, 0.6, 0.6)],
			"upper_arm_r": ["forearm_r", Vector3(-0.15, -1, 0.35)], "forearm_r": ["hand_r", Vector3(0.35, 0.6, 0.7)], "hand_r": ["hand_tip_r", Vector3(0.5, 0.6, 0.6)]},
		"pin": [["chest", "chest", Vector3(0, DECK_Y + 0.2, 0), Vector3(0, 1, 0)], ["hips", "hips", Vector3(0, DECK_Y + 0.2, -0.22), Vector3(0, 1, 1)]]},
	"backlay": {                # BACK LAY (T 2026-12-14): on her back along the deck, head to the NOSE (her face to
		"rot": {"hips": Vector3(-90, 180, 0), "neck": Vector3(14, 0, 0), "head": Vector3(16, 0, -12),   # the chase camera),
			"thigh_l": Vector3(-72, 0, 6), "shin_l": Vector3(118, 0, 0),             # her RIGHT hand behind her head,
			"thigh_r": Vector3(-6, 0, -4), "shin_r": Vector3(10, 0, 0), "foot_r": Vector3(-20, 0, 0)},   # her left knee up
		"aim": {"upper_arm_r": ["forearm_r", Vector3(0.6, 0.15, 0.75)], "forearm_r": ["hand_r", Vector3(-0.75, 0.25, 0.5)], "hand_r": ["hand_tip_r", Vector3(-0.9, 0.1, 0.2)],
			"upper_arm_l": ["forearm_l", Vector3(-0.35, 0.05, -0.9)], "forearm_l": ["hand_l", Vector3(0.8, 0.35, -0.3)], "hand_l": ["hand_tip_l", Vector3(0.9, 0.2, -0.2)]},
		"flat": ["foot_l"],
		"pin": [["chest", "chest", Vector3(0, DECK_Y + 0.16, 0), Vector3(0, 1, 0)], ["hips", "hips", Vector3(0, DECK_Y + 0.16, 0.26), Vector3(0, 1, 1)]]},
}
const ORDER := ["ride", "front", "pop", "jump", "land", "hug", "look", "handstand", "lay", "backlay"]   # the --skdemo=poses / contact-sheet order

static var _cache := {}         # mesh path -> {"mesh": skinned ArrayMesh, "bone_of": PackedInt32Array}
static var debug_colors := false   # --skrigdbg: paint each vertex by its bone (check the auto-skin)

var skeleton: Skeleton3D
var mesh_inst: MeshInstance3D
var joints := {}                # name -> Vector3 (model space)
var bone_of := PackedInt32Array()   # vertex -> bone (the auto-skin; tests)
var rest_verts := PackedVector3Array()   # the mesh at rest (model space; tests)
var json_hits := 0                  # vertices skinned by rider_rig.json's vertex_joint (0 = our region rules)
var pose := "ride"              # the target pose
var look_cam := Vector3.INF     # LOOK: the camera (world); INF = straight ahead
var _rest_off: Array[Vector3] = []   # bone -> offset from its parent's joint (rest)
var _parent := PackedInt32Array()
var _cur_q: Array[Quaternion] = []
var _cur_root := Vector3.ZERO
var _from_q: Array[Quaternion] = []
var _from_root := Vector3.ZERO
var _blend := 1.0
var _look := Vector2.ZERO       # the smoothed look yaw / pitch (rad)

## The rig for this mesh (null if the mesh has no surface). mat = surface 0's material.
static func create(mesh: Mesh, mat: Material) -> SkateRig:
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var r := SkateRig.new()
	r.name = "RiderRig"
	r._build(mesh, mat)
	return r

static func bone_index(nm: String) -> int:
	for i in BONES.size():
		if BONES[i][0] == nm:
			return i
	return -1

## rider_rig.json joint name (tools/forma/rider: anatomical, _l = her left) -> our bone.
const JSON_BONE := {"hips": "hips", "spine": "spine", "chest": "chest", "neck": "neck", "head": "head",
	"shoulder_l": "upper_arm_l", "elbow_l": "forearm_l", "wrist_l": "hand_l", "hip_l": "thigh_l", "knee_l": "shin_l", "ankle_l": "foot_l",
	"shoulder_r": "upper_arm_r", "elbow_r": "forearm_r", "wrist_r": "hand_r", "hip_r": "thigh_r", "knee_r": "shin_r", "ankle_r": "foot_r"}
const RIDER_OBJ := "res://art/skate/rider3d/rider.obj"

static func _rig_json() -> Dictionary:
	if not FileAccess.file_exists(RIG_JSON):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RIG_JSON))
	return d if d is Dictionary else {}

static func _v3(v: Variant) -> Variant:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v is Array and (v as Array).size() >= 3 else null

## The joints: the defaults, overridden by rider_rig.json (if it exists). Two shapes: the model
## worker's {"joints": {name: {"pos", "tail", ...}}} (JSON_BONE names; a wrist's tail = the hand tip;
## our clavicle = halfway from the chest to the shoulder) or a plain {"joints": {bone: [x, y, z]}}.
static func load_joints() -> Dictionary:
	var j := JOINTS.duplicate()
	var d := _rig_json()
	var src: Dictionary = d.get("joints", {})
	for k in src:
		var v: Variant = src[k]
		if v is Dictionary:                           # the model worker's rig
			var pos: Variant = _v3(v.get("pos"))
			if pos == null or not JSON_BONE.has(k):
				continue
			j[JSON_BONE[k]] = pos
			if String(k).begins_with("wrist_") and _v3(v.get("tail")) != null:
				j["hand_tip_" + String(k).right(1)] = _v3(v.tail)
		elif j.has(k) and _v3(v) != null:
			j[k] = _v3(v)
	if src.has("shoulder_l") and src.shoulder_l is Dictionary:
		for sd in ["l", "r"]:
			var ua: Vector3 = j["upper_arm_" + sd]
			var ch: Vector3 = j.chest
			j["shoulder_" + sd] = Vector3(lerpf(ch.x, ua.x, 0.5), ua.y, lerpf(ch.z, ua.z, 0.5))
	return j

## rider_rig.json's own rigid skin (vertex_joint, one joint per OBJ `v` line) as position -> bone, when
## the OBJ text can be read and the counts match ({} otherwise: our region rules skin it).
static func json_skin() -> Dictionary:
	var d := _rig_json()
	if not d.has("vertex_joint") or not d.has("joint_order") or not FileAccess.file_exists(RIDER_OBJ):
		return {}
	var order: Array = d.joint_order
	var vj: Array = d.vertex_joint
	var f := FileAccess.open(RIDER_OBJ, FileAccess.READ)
	if f == null:
		return {}
	var out := {}
	var i := 0
	while not f.eof_reached():
		var ln := f.get_line()
		if not ln.begins_with("v "):
			continue
		var pp := ln.split(" ", false)
		if i < vj.size() and pp.size() >= 4:
			var jn: String = order[int(vj[i])] if int(vj[i]) < order.size() else ""
			if JSON_BONE.has(jn):
				out[_pkey(Vector3(float(pp[1]), float(pp[2]), float(pp[3])))] = bone_index(JSON_BONE[jn])
		i += 1
	return out if i == vj.size() else {}

static func _pkey(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 100000.0), roundi(p.y * 100000.0), roundi(p.z * 100000.0))

func _build(mesh: Mesh, mat: Material) -> void:
	joints = load_joints()
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	_parent.resize(BONES.size())
	for i in BONES.size():
		var nm: String = BONES[i][0]
		skeleton.add_bone(nm)
		var pi := bone_index(BONES[i][1])
		_parent[i] = pi
		if pi >= 0:
			skeleton.set_bone_parent(i, pi)
		var off: Vector3 = joints[nm] - (joints[BONES[pi][0]] if pi >= 0 else Vector3.ZERO)
		_rest_off.append(off)
		skeleton.set_bone_rest(i, Transform3D(Basis(), off))
		_cur_q.append(Quaternion.IDENTITY)
	skeleton.reset_bone_poses()
	var key := "%s|%s|%s" % [mesh.resource_path if mesh.resource_path != "" else str(mesh.get_instance_id()), str(joints), debug_colors]
	if not _cache.has(key):
		_cache[key] = skin_mesh(mesh, joints)
	var c: Dictionary = _cache[key]
	bone_of = c.bone_of
	rest_verts = c.verts
	json_hits = c.json_hits
	mesh_inst = MeshInstance3D.new()
	mesh_inst.name = "RiderModel"
	mesh_inst.mesh = c.mesh
	if debug_colors:
		var dm := StandardMaterial3D.new()
		dm.vertex_color_use_as_albedo = true
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh_inst.set_surface_override_material(0, dm)
	elif mat:
		mesh_inst.set_surface_override_material(0, mat)
	skeleton.add_child(mesh_inst)
	mesh_inst.skeleton = NodePath("..")
	mesh_inst.skin = skeleton.create_skin_from_rest_transforms()
	_from_q = _cur_q.duplicate()

## AUTO-SKIN: surface 0 of `mesh` + one bone per vertex (rigid). -> {"mesh", "bone_of"}.
static func skin_mesh(mesh: Mesh, j: Dictionary) -> Dictionary:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var bo := skin_bones(verts, idx, j)
	var js := json_skin()                          # the model's own skin wins where a position matches
	var hit := 0
	for v in verts.size():
		var k := _pkey(verts[v])
		if js.has(k):
			bo[v] = js[k]
			hit += 1
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(verts.size() * 4)
	weights.resize(verts.size() * 4)
	for v in verts.size():
		bones[v * 4] = bo[v]
		weights[v * 4] = 1.0
	if debug_colors:
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for v in verts.size():
			cols[v] = Color.from_hsv(fmod(bo[v] * 0.381966, 1.0), 0.85, 0.95)
		arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return {"mesh": am, "bone_of": bo, "verts": verts, "json_hits": hit}

## The bone of each vertex (the model worker's rule, rider_rig.json "skin"): each connected SOLID
## (triangles + equal positions) is one part: head, body, an arm or a leg = the chain its vertices lie
## nearest on the whole. Inside an arm / leg: the nearest bone segment (a leg vertex under the ankle =
## the foot); body = by height (hips / spine / chest); head part = neck under the head joint near the
## middle, else head (hair = head).
static func skin_bones(verts: PackedVector3Array, idx: PackedInt32Array, j: Dictionary) -> PackedInt32Array:
	var n := verts.size()
	var toe := Vector3(0, -0.06, 0.16)
	var segs := [                                 # class -> [[bone, from, to], ...], skin radius
		[[["spine", j.hips, j.neck]], 0.12],
		[[["head", (j.head as Vector3) + Vector3(0, 0.1, 0), (j.head as Vector3) + Vector3(0, 0.35, 0)]], 0.2],
		[[["upper_arm_l", j.upper_arm_l, j.forearm_l], ["forearm_l", j.forearm_l, j.hand_l], ["hand_l", j.hand_l, j.hand_tip_l]], 0.06],
		[[["upper_arm_r", j.upper_arm_r, j.forearm_r], ["forearm_r", j.forearm_r, j.hand_r], ["hand_r", j.hand_r, j.hand_tip_r]], 0.06],
		[[["thigh_l", j.thigh_l, j.shin_l], ["shin_l", j.shin_l, j.foot_l], ["foot_l", j.foot_l, (j.foot_l as Vector3) + toe]], 0.07],
		[[["thigh_r", j.thigh_r, j.shin_r], ["shin_r", j.shin_r, j.foot_r], ["foot_r", j.foot_r, (j.foot_r as Vector3) + toe]], 0.07]]
	var dist := []                                # vertex -> class distances (minus the radius)
	for v in n:
		var row := PackedFloat32Array()
		for c in segs.size():
			var d := INF
			for sg in segs[c][0]:
				d = minf(d, verts[v].distance_to(Geometry3D.get_closest_point_to_segment(verts[v], sg[1], sg[2])))
			row.append(d - float(segs[c][1]))
		dist.append(row)
	var par := PackedInt32Array()                 # SOLIDS: union-find over triangles + equal positions
	par.resize(n)                                 # (the importer splits UV seams)
	for v in n:
		par[v] = v
	var seen := {}
	for v in n:
		var k := _pkey(verts[v])
		if seen.has(k):
			_union(par, v, seen[k])
		else:
			seen[k] = v
	if idx.is_empty():
		for t in range(0, n - 2, 3):
			_union(par, t, t + 1)
			_union(par, t, t + 2)
	else:
		for t in range(0, idx.size() - 2, 3):
			_union(par, idx[t], idx[t + 1])
			_union(par, idx[t], idx[t + 2])
	var sums := {}                                # solid -> summed class distance
	for v in n:
		var r := _find(par, v)
		if not sums.has(r):
			sums[r] = PackedFloat32Array([0, 0, 0, 0, 0, 0])
		var a: PackedFloat32Array = sums[r]
		for c in 6:
			a[c] += maxf(dist[v][c], 0.0)
		sums[r] = a
	var one := sums.size() <= 1                   # one merged blob: class per vertex
	var out := PackedInt32Array()
	out.resize(n)
	for v in n:
		var p := verts[v]
		var row: PackedFloat32Array = dist[v] if one else sums[_find(par, v)]
		var c := 0
		for k in 6:
			if row[k] < row[c]:
				c = k
		var b := "chest"
		match c:
			0:
				b = "hips" if p.y < j.spine.y else ("spine" if p.y < j.chest.y else "chest")
			1:
				b = "neck" if p.y < j.head.y and absf(p.x - j.neck.x) < 0.09 and absf(p.z - j.neck.z) < 0.09 else "head"
			_:
				var bd := INF
				for sg in segs[c][0]:
					var d := p.distance_to(Geometry3D.get_closest_point_to_segment(p, sg[1], sg[2]))
					if d < bd:
						bd = d
						b = sg[0]
				if c >= 4 and p.y < (j["foot_" + ("l" if c == 4 else "r")] as Vector3).y:
					b = "foot_" + ("l" if c == 4 else "r")
		out[v] = bone_index(b)
	return out

static func _find(par: PackedInt32Array, v: int) -> int:
	while par[v] != v:
		par[v] = par[par[v]]
		v = par[v]
	return v

static func _union(par: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(par, a)
	var rb := _find(par, b)
	if ra != rb:
		par[ra] = rb

# ------------------------------------------------------------------ poses
func set_pose(nm: String) -> void:
	if nm == pose or not POSES.has(nm):
		return
	pose = nm
	_from_q = _cur_q.duplicate()
	_from_root = _cur_root
	_blend = 0.0

## Per frame (visual only): blend toward the pose, write the skeleton.
func update(dt: float) -> void:
	var p: Dictionary = POSES[pose]
	if p.has("look"):
		var want := _look_angles()
		var k := 1.0 - exp(-LOOK_RATE * dt)
		_look = _look.lerp(want, k)                 # linear: past the cap the head sweeps back through ahead
	else:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-LOOK_RATE * dt))
	var tg := solve(pose, _look)
	_blend = minf(1.0, _blend + dt / BLEND_T)
	var e := smoothstep(0.0, 1.0, _blend)
	for i in BONES.size():
		_cur_q[i] = _from_q[i].slerp(tg.q[i], e) if _blend < 1.0 else tg.q[i]
		skeleton.set_bone_pose_rotation(i, _cur_q[i])
	_cur_root = _from_root.lerp(tg.root, e) if _blend < 1.0 else tg.root
	skeleton.set_bone_pose_position(0, _rest_off[0] + _cur_root)

## The current bone rotations + root shift (tests).
func current() -> Dictionary:
	return {"q": _cur_q.duplicate(), "root": _cur_root}

## LOOK: yaw / pitch from her chest to the camera, in model space (0, 0 = straight ahead).
func _look_angles() -> Vector2:
	if look_cam == Vector3.INF or not is_inside_tree():
		return Vector2.ZERO
	var c := skeleton.global_transform.affine_inverse() * look_cam
	var d: Vector3 = c - (joints.neck as Vector3)
	var hp := Vector2(d.x, d.z).length()
	return Vector2(atan2(d.x, d.z), clampf(atan2(d.y, maxf(hp, 0.01)), -0.6, 0.6))

## A pose's target: bone rotations (parent-relative) + the root shift. look = (yaw, pitch) rad.
func solve(nm: String, look := Vector2.ZERO) -> Dictionary:
	var p: Dictionary = POSES.get(nm, {})
	var rot: Dictionary = p.get("rot", {})
	var q: Array[Quaternion] = []
	for i in BONES.size():
		var e: Vector3 = rot.get(BONES[i][0], Vector3.ZERO)
		q.append(Quaternion.from_euler(e * (PI / 180.0)))
	if p.has("look"):                             # spread the yaw over spine, chest, neck, head (each capped)
		var caps: Array = p.look
		var left := look.x
		var names := ["head", "neck", "chest", "spine"]
		var cap_i := [3, 2, 1, 0]
		for k in names.size():
			var cap := deg_to_rad(caps[cap_i[k]])
			var share := clampf(left, -cap, cap)
			left -= share
			var bi := bone_index(names[k])
			q[bi] = Quaternion(Vector3.UP, share) * q[bi]
		var hb := bone_index("head")
		q[hb] = q[hb] * Quaternion(Vector3.RIGHT, -look.y)
	var aims: Dictionary = p.get("aim", {})
	var flats: Array = p.get("flat", [])
	if not aims.is_empty() or not flats.is_empty():   # one pass down the tree: AIM + FLAT need the parent's
		var g: Array[Quaternion] = []                  # global rotation
		for i in BONES.size():
			var pg: Quaternion = g[_parent[i]] if _parent[i] >= 0 else Quaternion.IDENTITY
			var bn: String = BONES[i][0]
			if aims.has(bn):                           # AIM: the bone points at a global direction
				var am: Array = aims[bn]
				var rest_d: Vector3 = ((joints[am[0]] as Vector3) - (joints[bn] as Vector3)).normalized()
				var want: Vector3 = (am[1] as Vector3).normalized()
				var tw := deg_to_rad(float(am[2])) if am.size() > 2 else 0.0   # + a twist round the aim
				q[i] = pg.inverse() * Quaternion(want, tw) * Quaternion(rest_d, want)
			elif flats.has(bn):                        # FLAT: level (a sole on the deck)
				q[i] = pg.inverse()
			g.append(pg * q[i])
	var root: Vector3 = p.get("root", Vector3.ZERO)
	var pins: Array = p.get("pin", [])
	if not pins.is_empty():
		var fk := _fk(q, Vector3.ZERO)
		var sum := Vector3.ZERO
		var cnt := Vector3.ZERO
		for pn in pins:
			var bi := bone_index(pn[0])
			var rest_p: Vector3 = joints[pn[1]]
			var now := point(fk, bi, rest_p)
			var tgt: Vector3 = rest_p if pn[2] == null else pn[2]
			var m: Vector3 = pn[3]
			sum += (tgt - now) * m
			cnt += m
		root += Vector3(sum.x / maxf(cnt.x, 1.0), sum.y / maxf(cnt.y, 1.0), sum.z / maxf(cnt.z, 1.0))
	return {"q": q, "root": root}

## Forward kinematics (model space): global rotation + joint position per bone.
func _fk(q: Array, root: Vector3) -> Dictionary:
	var g: Array[Quaternion] = []
	var pos: Array[Vector3] = []
	for i in BONES.size():
		var pi := _parent[i]
		if pi < 0:
			g.append(q[i])
			pos.append(_rest_off[i] + root)
		else:
			g.append(g[pi] * q[i])
			pos.append(pos[pi] + g[pi] * _rest_off[i])
	return {"g": g, "pos": pos}

## Where a rest point carried by bone bi is in a solved pose (model space).
func point(fk: Dictionary, bi: int, rest_p: Vector3) -> Vector3:
	var bj: Vector3 = joints[BONES[bi][0]]
	return (fk.pos[bi] as Vector3) + (fk.g[bi] as Quaternion) * (rest_p - bj)

## A named point (a joint or hand_tip_*) in pose nm, model space (tests: contacts, clearance).
func pose_point(nm: String, bone: String, rest_name: String) -> Vector3:
	var s := solve(nm)
	var fk := _fk(s.q, s.root)
	return point(fk, bone_index(bone), joints[rest_name])

## The mesh in pose nm (model space, rigid skin; tests: deck clearance).
func pose_verts(nm: String) -> PackedVector3Array:
	var s := solve(nm)
	var fk := _fk(s.q, s.root)
	var out := PackedVector3Array()
	out.resize(rest_verts.size())
	for v in rest_verts.size():
		out[v] = point(fk, bone_of[v], rest_verts[v])
	return out

## Vertices of pose nm inside the deck (or under the ground), not counting the feet (they stand on it).
## The deck box: DECK_HALF wide / long, from the deck top down to the ground (model space).
const DECK_HALF := Vector3(0.13, 0.0, 0.43)
const GROUND_Y := -0.12
func deck_clips(nm: String) -> Dictionary:
	var vs := pose_verts(nm)
	var out := {}
	for v in vs.size():
		var bn: String = BONES[bone_of[v]][0]
		var p := vs[v]
		var in_deck := absf(p.x) < DECK_HALF.x and absf(p.z) < DECK_HALF.z and p.y < DECK_Y - 0.03 and p.y > GROUND_Y
		if (in_deck and not bn.begins_with("foot")) or p.y < GROUND_Y:
			out[bn] = out.get(bn, 0) + 1
	return out
