class_name DfWorld
extends RefCounted
## SEGA super-scaler world. The ground is FLAT (sea level 0) and drawn by a Mode-7
## shader from one painted map texture. Height comes from sprite obstacles:
## rock spires (cylinders), palm trees (small, no collision), and the volcano cone.
## Islands: sand, grass, rock, palms. NO houses.
##
## Map texture (RGBA8, 1 px = MAP_M m): R = ground band (0 sea, 1 wet sand, 2 sand,
## 3-5 grass, 6 rock, 7 volcanic rock), G = 1 scorched / 2 crater lava,
## B = sea depth near islands (0 = open sea; 1..255 = shore..deep) for the emerald shallows,
## A unused.

## T (2026-12-06): "Make the map bigger and speed up if necessary" -> the WORLD is WORLD_K (1.5x)
## across. Every place, distance between places and the map scale by it; the things themselves
## (an island's land radius x LAND_K, the volcano, a palm) keep near their size: more sea between.
const WORLD_K := 1.5
const LAND_K := 1.2                   # island land radii grow less than the world (more to fly over)
const AREA_RADIUS := 1150.0 * WORLD_K # the ORIGINAL arena (now the tropical quadrant, zone 0)
## Slice 16t, T: "4x the map and make this just one quadrant". The arena is a square of 4
## quadrants, QUAD m each. Zone 0 (the old islands) keeps its coordinates: it is the NW
## quadrant. Zone 1 = NE (alien hive, slice 16v), zone 2 = SW, zone 3 = SE (T: decide later).
const QUAD := AREA_RADIUS * 2.0        # 3450 m (was 2300)
const ARENA_MIN := Vector2(-AREA_RADIUS, -AREA_RADIUS)
const ARENA_MAX := Vector2(-AREA_RADIUS + QUAD * 2.0, -AREA_RADIUS + QUAD * 2.0)
const ZONE_NAMES := ["ISLANDS", "ALIEN HIVE", "SKY ISLES", "ZONE 4"]
## Slice 16z, zone 2 (SW) = SKY ISLES. T: "Start flying islands. Windmills. Brown bridges. Paths
## on the underside of the cliffs to show mines connecting in them. A purple swirling pool is in
## the middle of one island with cottages and lanterns near it. Stone paths on island. Sniper
## towers. The portal takes us to our first linear segment."
const SKY_ZONE := 2
var sky_islands: Array = []            # {pos (centre of the TOP surface), r, depth, kind, yaw}
var bridges: Array = []                # [a, b] top points (planks sag between them)
var lanterns: Array = []               # Vector3
var portal_isle := {}                  # the island with the purple pool (the portal)
## 1.0 item 2: THE MILLSTONE's fortress island (the Sky Isles boss) on zone 2's base.
const FORTRESS_R := 170.0
const FORTRESS_TOP := 160.0
var fortress := {}
## T (2026-11-29): "the map is a big square. Make it diamond shaped and in four quadrants". The
## arena rules work in a LOCAL frame (the old square, ARENA_MIN..MAX) turned 45 deg about the
## origin: to_local / to_world. A diamond quadrant 2300 m on a side holds a 1150 m circle,
## so zone 0 keeps every old island. In the world: zone 0 = N (top), 1 = E, 2 = W, 3 = S.
const ROT := PI * 0.25
const MAP_M := 5.0                     # m per map texel (was 4 at 1x: the 1.5x world keeps a 2048 map)
const MAP_PX := 2048                   # 10240 m square: the diamond's bounding box (9758 m) + sea
const CELL := 500.0                    # scenery grid (culling + fast ground_y)
const HOOP_RADIUS := 16.0

var map_img: Image
var map_tex: ImageTexture
var map_origin := Vector2(center().x, center().z) - Vector2(MAP_PX * MAP_M * 0.5, MAP_PX * MAP_M * 0.5)
var cells := {}                        # Vector2i -> {"palms": [i], "spires": [i]}
## Slice 16v, zone 1 = ALIEN HIVE (T: "StarCraft style aliens with Gatling guns in cliffs, and
## cannons in valleys ... 3 headed hydra plant aliens"). Map: alien land has B = 255 (B is
## only sea depth elsewhere); the shader paints it as creep. Spires there are tall alien
## cliffs ("alien": true). ground_units: {kind: gatling|cannon|hydra, pos} for DfGame.
const ALIEN_ZONE := 1
var ground_units: Array = []
## Slice 16w: the HATCH MOUND (the hive's volcano). The Queen hatches out of it.
## T: "Bosses should be placed where baseball bases would be on the diamond": each zone's boss
## sits at its quadrant's OUTER corner (a tip of the diamond), BASE_INSET m in from the tip.
## Zone 0 (top tip) = the gunship; zone 1 (right) = the Queen's mound; 2 (left), 3 (home plate) later.
const BASE_INSET := 700.0 * WORLD_K
static func base_point(z: int) -> Vector3:
	var corners := [ARENA_MIN, Vector2(ARENA_MAX.x, ARENA_MIN.y), Vector2(ARENA_MIN.x, ARENA_MAX.y), ARENA_MAX]
	var c: Vector2 = corners[z]
	var mid := (ARENA_MIN + ARENA_MAX) * 0.5
	var l := c + (mid - c).sign() * BASE_INSET
	return to_world(Vector3(l.x, 0.0, l.y))

const MOUND_LOCAL := Vector3(ARENA_MAX.x - BASE_INSET, 0.0, ARENA_MIN.y + BASE_INSET)   # zone 1's base
var mound := {"pos": to_world(MOUND_LOCAL), "radius": 130.0, "height": 70.0}
var islands: Array = []                # {pos: Vector3, radius}
var spires: Array = []                 # {pos: Vector3, radius, height, alive}
var palms: Array = []                  # {pos: Vector3, alive, yaw (leans out to sea)}
var volcano := {"pos": wk(Vector3(-560, 0, -520)), "radius": 170.0, "height": 190.0}
var hoops: Array = []                  # {pos, normal, yaw, cooldown}
var rng := RandomNumberGenerator.new()

## A 1x-world position (x, z) in the WORLD_K world; y stays (heights do not scale).
static func wk(p: Vector3) -> Vector3:
	return Vector3(p.x * WORLD_K, p.y, p.z * WORLD_K)

## MAP CACHE (2026-12-06, the arcade montage): the ground map loop costs ~340 ms (desktop), and
## the title cuts to a new demo world every 2.5 s, always the same seed. With cache = true the
## finished map bytes (+ its texture) are kept for that seed: a rebuild copies them (~ms). ONE
## entry only (iPhone memory). A world built without cache (a real run) frees the cached texture;
## the bytes stay (16 MB), so the title rebuilds its texture once. An asteroid carve marks it dirty.
static var _map_cache := {}             # {"seed", "data": PackedByteArray, "tex": ImageTexture or null, "dirty"}
var _cached := false
func build(seed_value := 7, cache := false) -> void:
	rng.seed = seed_value
	islands = [
		{"pos": wk(Vector3(0, 0, -150)), "radius": 420.0 * LAND_K},
		{"pos": wk(Vector3(560, 0, -620)), "radius": 190.0 * LAND_K},
		{"pos": wk(Vector3(-620, 0, 330)), "radius": 220.0 * LAND_K},
		{"pos": wk(Vector3(640, 0, 480)), "radius": 150.0 * LAND_K},
		{"pos": wk(Vector3(-140, 0, -900)), "radius": 140.0 * LAND_K},
		{"pos": volcano.pos, "radius": volcano.radius + 40.0},
	]
	islands.append({"pos": mound.pos, "radius": 300.0 * LAND_K, "zone": ALIEN_ZONE})   # the mound's island
	for z in range(1, 4):              # placeholder islands in the 3 new quadrants
		if z == SKY_ZONE:
			continue                   # the sky isles float (below), the sea under them stays open
		var q0 := zone_origin(z)
		var placed: Array = [islands[islands.size() - 1]] if z == ALIEN_ZONE else []
		for tries in 40:
			if placed.size() >= 5:
				break
			var r := rng.randf_range(130.0, 330.0) * LAND_K
			var p := to_world(Vector3(q0.x + rng.randf_range(r + 120.0, QUAD - r - 120.0), 0.0, q0.y + rng.randf_range(r + 120.0, QUAD - r - 120.0)))
			var ok := true
			for o in placed:
				if Vector2(p.x - o.pos.x, p.z - o.pos.z).length() < r + float(o.radius) + 160.0 * WORLD_K:
					ok = false
			if ok:
				placed.append({"pos": p, "radius": r, "zone": z})
		islands.append_array(placed)
	var hit: bool = cache and not _map_cache.is_empty() and int(_map_cache.seed) == seed_value
	if not cache and not _map_cache.is_empty():
		_map_cache.tex = null                      # a real run: free the title's texture (GPU memory)
	if hit:
		map_img = Image.create_from_data(MAP_PX, MAP_PX, false, Image.FORMAT_RGBA8, _map_cache.data)
		if _map_cache.tex == null:
			_map_cache.tex = ImageTexture.create_from_image(map_img)
		elif _map_cache.dirty:
			(_map_cache.tex as ImageTexture).update(map_img)
		_map_cache.dirty = false
		map_tex = _map_cache.tex
		_cached = true
	else:
		_build_map(seed_value)
		if cache:
			_map_cache = {"seed": seed_value, "data": map_img.get_data(), "tex": map_tex, "dirty": false}
			_cached = true
	_build_obstacles()

func _build_map(seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var data := PackedByteArray()
	data.resize(MAP_PX * MAP_PX * 4)
	var best := PackedFloat32Array()
	best.resize(MAP_PX * MAP_PX)
	best.fill(-9.0)
	var touched := {}
	for isl in islands:   # only visit each island's bounding box
		var cx: float = (isl.pos.x - map_origin.x) / MAP_M
		var cz: float = (isl.pos.z - map_origin.y) / MAP_M
		var rp: float = isl.radius * 1.25 / MAP_M
		for z in range(maxi(0, int(cz - rp)), mini(MAP_PX, int(cz + rp) + 1)):
			for x in range(maxi(0, int(cx - rp)), mini(MAP_PX, int(cx + rp) + 1)):
				var d: float = Vector2(x + 0.5 - cx, z + 0.5 - cz).length() * MAP_M / isl.radius
				var v := 1.0 - d * d
				var i := z * MAP_PX + x
				if v > best[i]:
					best[i] = v
					touched[i] = true
	for i in touched:
		var x: int = i % MAP_PX
		var z: int = i / MAP_PX
		var w := map_origin + Vector2(x + 0.5, z + 0.5) * MAP_M
		var hval: float = best[i] * 6.5 + noise.get_noise_2d(x, z) * 2.6
		if hval <= 0.4:
			# sea next to an island: how far below the shoreline (0.4) = depth. The same field
			# that draws the coast, so the shallows follow every bay and point.
			data[i * 4 + 2] = 1 + int(clampf((0.4 - hval) / 4.0, 0.0, 1.0) * 254.0)
		if best[i] <= -0.5:
			continue
		var band := 0
		if hval > 0.4: band = 1
		if hval > 1.0: band = 2
		if hval > 1.9: band = 3
		if hval > 3.2: band = 4
		if hval > 4.4: band = 5
		if hval > 5.6: band = 6
		if band > 0 and Vector2(w.x - volcano.pos.x, w.y - volcano.pos.z).length() < volcano.radius:
			band = 7   # volcanic rock
		data[i * 4] = band
		if band > 0 and zone_of(Vector3(w.x, 0.0, w.y)) == ALIEN_ZONE:
			data[i * 4 + 2] = 255                  # alien creep
	map_img = Image.create_from_data(MAP_PX, MAP_PX, false, Image.FORMAT_RGBA8, data)
	map_tex = ImageTexture.create_from_image(map_img)

func _build_obstacles() -> void:
	# obstacles
	for isl in islands:
		if isl.pos == volcano.pos:
			continue
		var alien := zone_of(isl.pos) == ALIEN_ZONE
		var n_spires := int(isl.radius / (45.0 if alien else 70.0))
		for k in n_spires:
			var p := _random_on_island(isl, 0.55)
			if band_at(p) >= 4:
				if alien:   # cliffs: taller, wider
					spires.append({"pos": p, "radius": rng.randf_range(22.0, 32.0), "height": rng.randf_range(90.0, 150.0), "alive": true, "alien": true})
				else:
					spires.append({"pos": p, "radius": rng.randf_range(14.0, 24.0), "height": rng.randf_range(55.0, 110.0), "alive": true})
		# sea stacks: mossy pillars standing in the shallows along the beach (T's references)
		var n_sea := int(isl.radius / 55.0)
		for k in n_sea * 3:
			if n_sea <= 0:
				break
			var a := rng.randf() * TAU
			var p: Vector3 = isl.pos + Vector3(cos(a), 0.0, sin(a)) * isl.radius * rng.randf_range(0.95, 1.16)
			if band_at(p) <= 1:
				spires.append({"pos": p, "radius": rng.randf_range(10.0, 16.0), "height": rng.randf_range(45.0, 95.0), "alive": true, "alien": alien})
				n_sea -= 1
		if alien:
			continue                               # no palms in the hive
		var n_palms := int(isl.radius * 0.45)
		for k in n_palms:
			# half of them on the beach ring, leaning out over the water
			var p: Vector3 = _random_on_island(isl, 0.85) if k % 2 else isl.pos + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * isl.radius * rng.randf_range(0.72, 0.95)
			var b := band_at(p)
			if b >= 2 and b <= 5:
				var out := Vector2(p.x - isl.pos.x, p.z - isl.pos.z)
				# the art leans to +x; yaw turns +x to (cos a, 0, sin a) with yaw = -a
				palms.append({"pos": p, "alive": true, "yaw": -atan2(out.y, out.x) + rng.randf_range(-0.5, 0.5)})
	# the old static hoops are replaced by moving ring courses (DfRings, slice 16n);
	# the hoop helpers stay for tests / tools

	_build_sky_isles()
	_build_cells()
	_place_ground_units()

## Floating islands spread over the SW quadrant: kinds portal (1), windmill (2), sniper (2), plain.
func _build_sky_isles() -> void:
	sky_islands.clear(); bridges.clear(); lanterns.clear()
	var q0 := zone_origin(SKY_ZONE)
	var fb := base_point(SKY_ZONE)
	fortress = {"pos": Vector3(fb.x, FORTRESS_TOP, fb.z), "r": FORTRESS_R, "depth": FORTRESS_R * 1.1, "kind": "fortress", "yaw": 0.0}
	sky_islands.append(fortress)                       # first, so the other islands keep clear of it
	var kinds := ["portal", "windmill", "windmill", "sniper", "sniper", "plain", "plain", "plain"]
	for k in kinds.size():
		for tries in 60:
			var r := rng.randf_range(70.0, 100.0) * LAND_K
			var p := to_world(Vector3(q0.x + rng.randf_range(260.0, QUAD - 260.0), rng.randf_range(120.0, 190.0), q0.y + rng.randf_range(260.0, QUAD - 260.0)))
			var ok := true
			for o in sky_islands:
				if Vector2(p.x - o.pos.x, p.z - o.pos.z).length() < r + float(o.r) + 150.0 * WORLD_K:
					ok = false
			if ok:
				sky_islands.append({"pos": p, "r": r, "depth": r * 1.1, "kind": kinds[k], "yaw": rng.randf() * TAU})
				break
	for a in sky_islands.size():                       # bridges between near neighbours
		for b in range(a + 1, sky_islands.size()):
			var A: Dictionary = sky_islands[a]; var B: Dictionary = sky_islands[b]
			var d := Vector2(B.pos.x - A.pos.x, B.pos.z - A.pos.z)
			if d.length() < float(A.r) + float(B.r) + 330.0 * WORLD_K:
				var dn := Vector3(d.x, 0.0, d.y).normalized()
				bridges.append([A.pos + dn * float(A.r) * 0.85, B.pos - dn * float(B.r) * 0.85])
	for isl in sky_islands:
		if isl.kind == "portal":
			portal_isle = isl
			for k in 6:                                    # lanterns round the pool, among the cottages
				var a2 := TAU * k / 6.0 + 0.3
				lanterns.append(isl.pos + Vector3(cos(a2), 0.0, sin(a2)) * 34.0 + Vector3.UP * 6.0)

## True if p is inside the rock of a floating island (the top is flat; the underside tapers to
## a point). Flying UNDER an island is fine.
func sky_hit(p: Vector3, margin := 0.0) -> bool:
	for isl in sky_islands:
		var top: float = isl.pos.y
		var below := top - p.y
		if below < -margin or below > float(isl.depth):
			continue
		var rr: float = float(isl.r) * pow(clampf(1.0 - below / float(isl.depth), 0.0, 1.0), 0.6) + margin
		if Vector2(p.x - isl.pos.x, p.z - isl.pos.z).length() < rr:
			return true
	return false

## Gatlings on cliff tops, cannons on low ground (valleys), hydras between.
func _place_ground_units() -> void:
	ground_units.clear()
	if not fortress.is_empty():                        # 2 snipers on the Millstone's rim
		for k in 2:
			var a := PI * k + 0.8
			ground_units.append({"kind": "sniper", "pos": fortress.pos + Vector3(cos(a), 0.0, sin(a)) * FORTRESS_R * 0.75})
	for isl in sky_islands:                            # sniper towers on the sky isles
		if isl.kind == "sniper":
			ground_units.append({"kind": "sniper", "pos": isl.pos + Vector3(isl.r * 0.3, 0.0, 0.0)})
	for sp in spires:
		if sp.get("alien", false) and rng.randf() < 0.6:
			ground_units.append({"kind": "gatling", "pos": sp.pos + Vector3.UP * float(sp.height)})
	for isl in islands:
		if zone_of(isl.pos) != ALIEN_ZONE:
			continue
		for k in int(isl.radius / 90.0) + 1:
			for tries in 12:
				var p := _random_on_island(isl, 0.9)
				var b := band_at(p)
				if b >= 2 and b <= 3 and ground_y(p) < 1.0:
					ground_units.append({"kind": "cannon", "pos": p})
					break
			for tries in 12:
				var p2 := _random_on_island(isl, 0.8)
				var b2 := band_at(p2)
				if b2 >= 3 and b2 <= 5 and ground_y(p2) < 1.0:
					ground_units.append({"kind": "hydra", "pos": p2})
					break

# ------------------------------------------------------------------ arena + zones
static func to_local(p: Vector3) -> Vector3:
	var v := Vector2(p.x, p.z).rotated(-ROT)
	return Vector3(v.x, p.y, v.y)

static func to_world(p: Vector3) -> Vector3:
	var v := Vector2(p.x, p.z).rotated(ROT)
	return Vector3(v.x, p.y, v.y)

## A direction (no translation) from the local frame to the world.
static func dir_to_world(d: Vector3) -> Vector3:
	return to_world(d)

## Zone z's corner in the LOCAL frame (place things with to_world(Vector3(corner + offset))).
static func zone_origin(z: int) -> Vector2:
	return ARENA_MIN + Vector2(QUAD * (z % 2), QUAD * (z / 2))

static func zone_center(z: int) -> Vector3:
	var c := zone_origin(z) + Vector2(QUAD, QUAD) * 0.5
	return to_world(Vector3(c.x, 0.0, c.y))

static func zone_of(p: Vector3) -> int:
	var l := to_local(p)
	var zx := 1 if l.x >= ARENA_MIN.x + QUAD else 0
	var zz := 1 if l.z >= ARENA_MIN.y + QUAD else 0
	return zx + zz * 2

static func center() -> Vector3:
	var c := (ARENA_MIN + ARENA_MAX) * 0.5
	return to_world(Vector3(c.x, 0.0, c.y))

## p moved (flat) to lie at least `margin` m inside the diamond's walls.
static func clamp_inside(p: Vector3, margin := 0.0) -> Vector3:
	var l := to_local(p)
	return to_world(Vector3(clampf(l.x, ARENA_MIN.x + margin, ARENA_MAX.x - margin), p.y, clampf(l.z, ARENA_MIN.y + margin, ARENA_MAX.y - margin)))

static func inside(p: Vector3, margin := 0.0) -> bool:
	var l := to_local(p)
	return l.x >= ARENA_MIN.x + margin - 0.001 and l.x <= ARENA_MAX.x - margin + 0.001 and l.z >= ARENA_MIN.y + margin - 0.001 and l.z <= ARENA_MAX.y - margin + 0.001

static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _build_cells() -> void:
	cells.clear()
	for i in palms.size():
		var k := cell_of(palms[i].pos)
		if not cells.has(k):
			cells[k] = {"palms": [], "spires": []}
		cells[k].palms.append(i)
	for i in spires.size():
		var k := cell_of(spires[i].pos)
		if not cells.has(k):
			cells[k] = {"palms": [], "spires": []}
		cells[k].spires.append(i)

func _random_on_island(isl: Dictionary, frac: float) -> Vector3:
	var a := rng.randf() * TAU
	var r: float = sqrt(rng.randf()) * isl.radius * frac
	return isl.pos + Vector3(cos(a) * r, 0.0, sin(a) * r)

func band_at(p: Vector3) -> int:
	var px := int((p.x - map_origin.x) / MAP_M)
	var pz := int((p.z - map_origin.y) / MAP_M)
	if px < 0 or pz < 0 or px >= MAP_PX or pz >= MAP_PX:
		return 0
	return map_img.get_pixel(px, pz).r8

func is_sea(p: Vector3) -> bool:
	return band_at(p) == 0 and Vector2(p.x - volcano.pos.x, p.z - volcano.pos.z).length() > volcano.radius + 30.0

## Height of whatever solid is under pos: sea/flat ground = 0, spires, the volcano cone.
func ground_y(pos: Vector3) -> float:
	var g := 0.0
	var dv := Vector2(pos.x - volcano.pos.x, pos.z - volcano.pos.z).length()
	if dv < volcano.radius:
		g = volcano.height * (1.0 - dv / volcano.radius)
		if dv < volcano.radius * 0.16:
			g = volcano.height * 0.84 * 0.82   # crater bowl
	var dm := Vector2(pos.x - mound.pos.x, pos.z - mound.pos.z).length()
	if dm < mound.radius:
		g = maxf(g, float(mound.height) * (1.0 - dm / float(mound.radius)))
	var c := cell_of(pos)             # spires (radius <= 24 m) sit in their own cell: 3x3 cells cover them
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cl: Variant = cells.get(Vector2i(c.x + dx, c.y + dz))
			if cl == null:
				continue
			for i in cl.spires:
				var s: Dictionary = spires[i]
				if s.alive and Vector2(pos.x - s.pos.x, pos.z - s.pos.z).length() < s.radius:
					g = maxf(g, s.height)
	return g

## Asteroid crater: paint scorch + a lava bowl into the map, flatten spires and palms.
func carve(center: Vector3, radius: float, _depth_m := 0.0) -> int:
	var changed := 0
	var c := Vector2((center.x - map_origin.x) / MAP_M, (center.z - map_origin.y) / MAP_M)
	var r := radius / MAP_M
	for z in range(maxi(0, int(c.y - r * 1.25)), mini(MAP_PX, int(c.y + r * 1.25) + 1)):
		for x in range(maxi(0, int(c.x - r * 1.25)), mini(MAP_PX, int(c.x + r * 1.25) + 1)):
			var d := Vector2(x + 0.5, z + 0.5).distance_to(c) / r
			if d > 1.22:
				continue
			var px := map_img.get_pixel(x, z)
			var g := 2 if d < 0.55 else 1
			if d >= 1.0 and px.r8 == 0:
				continue
			map_img.set_pixel(x, z, Color8(1 if d < 0.55 else maxi(px.r8, 2), g, 0, 0))
			changed += 1
	map_tex.update(map_img)
	if _cached:
		_map_cache.dirty = true                    # the shared title texture now has a crater
	for s in spires:
		if s.alive and Vector2(s.pos.x - center.x, s.pos.z - center.z).length() < radius:
			s.alive = false
	for p in palms:
		if p.alive and Vector2(p.pos.x - center.x, p.pos.z - center.z).length() < radius * 1.1:
			p.alive = false
	return changed

func palms_alive() -> int:
	var n := 0
	for p in palms:
		if p.alive:
			n += 1
	return n

# ------------------------------------------------------------------ hoops
func _place_hoop(h: Dictionary) -> void:
	var ang := rng.randf() * TAU
	var r := rng.randf_range(150.0, AREA_RADIUS * 0.8)
	var p := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
	p.y = ground_y(p) + rng.randf_range(25.0, 120.0)
	var yaw := rng.randf() * TAU
	h.pos = p
	h.yaw = yaw
	h.normal = Vector3(-sin(yaw), 0, -cos(yaw))
	h.cooldown = 0.0

func hoop_crossed(a: Vector3, b: Vector3) -> int:
	for i in hoops.size():
		var h: Dictionary = hoops[i]
		if h.cooldown > 0.0:
			continue
		var da: float = (a - h.pos).dot(h.normal)
		var db: float = (b - h.pos).dot(h.normal)
		if da * db > 0.0:
			continue
		var t := da / (da - db) if absf(da - db) > 0.0001 else 0.0
		if a.lerp(b, t).distance_to(h.pos) < HOOP_RADIUS:
			return i
	return -1

func use_hoop(i: int) -> void:
	hoops[i].cooldown = 6.0

func tick(dt: float) -> void:
	for h in hoops:
		if h.cooldown > 0.0:
			h.cooldown -= dt
			if h.cooldown <= 0.0:
				_place_hoop(h)
