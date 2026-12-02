class_name DfSegment
extends RefCounted
## A LINEAR SEGMENT as its own little level (T, 2026-11-30): "the linear segments should be 40
## second linear levels you get teleported to ... it needs to be new area and a new instance
## basically. We can cheese this by having them load in rectangles/hallways under the map".
## The cheese here: the level is built far OFF the map (ORIGIN_OFF east of the arena), where the
## world is out of fog range. The renderer swaps the floor (a cloud sea) and the sky colours, and
## draws only this level's props. DfGame runs it on its rail (rail_pts / rail_len).
##   path   gentle S-curves, length = speed x SECONDS
##   arches stone frames over the path every ARCH_EVERY m: the HALLWAY. Their opening is wider
##          than your move box, so they frame the lane and never hit you.
##   rocks  floating rocks INSIDE your move box: the obstacles (they cost hull, no crash)
##   isles  islands passing at the sides (scenery; windmills turn)
## THEMES (one per zone; T 2026-12-01: "a city one and a cave one for sure" + "and a space one"):
##   2 CLOUD RIVER  a sunset over a sea of cloud (stone arches, rocks, islands)
##   0 LAVA TUBES   a cave under the volcano: rock ribs, a ceiling, STALACTITES THAT DROP as you
##                  come (a shake = the tell). ENDS IN T's FINALE (see FINALE below)
##   1 DEEP SPACE   the aliens' home: station rings, ASTEROIDS that DRIFT ACROSS the lane, a planet
##   3 SKYLINE      a city: towers both sides, SKY BRIDGES across the lane, high / low (weave)
## Each theme: "floor" mode for the shader (1 cloud, 2 cave, 3 city, 4 space), "alt" (lane height),
## "skin" (enemy looks: space = alien kamikazes, so FLARES do not fool them).
## FINALE (cave, T: "cave ends with a big circle room of a big drill drilling into a sun like
## sphere peering through the rocks, more and more is uncovered as you circle, and eventually the
## rock explodes with a white flash and youre sent back unharmed"): the lane runs into a round
## room; the rail circles the SPHERE once (FINALE_S s); its rock SHELL chunks break off in the
## order you pass them (shell_left()); at the end DfGame bursts it (white flash) and sends you back.

const SECONDS := 40.0
const ORIGIN_OFF := 14000.0          # m east of the arena centre: far past the fog
const ALT := 150.0
const ARCHES := false                # T (2026-12-01): "im not a fan of the arches". Off in every theme
const ARCH_EVERY := 380.0
const ROCK_EVERY := 260.0
const LEAD_IN := 250.0               # m before the first prop / spawn
const ARCH_PAD := 18.0               # opening = move box + this (so arches only frame the lane)
const ARCH_T := 14.0                 # pillar / lintel thickness (m)
const THEMES := {
	2: {"name": "CLOUD RIVER", "mode": 1, "alt": ALT,
		"floor": [Color("ffd2b0"), Color("f3eaff"), Color("b9a6e8")],     # peach / cloud white / lavender
		"sky_top": Color("3e2f86"), "sky_mid": Color("b47ac2"), "horizon": Color("ffc08e"),
		"fog": Color(1.0, 0.78, 0.62, 0.6), "stone": Color("b8a48c"), "stone_d": Color("7a6656")},
	0: {"name": "LAVA TUBES", "mode": 2, "alt": 100.0, "ceil": 205.0, "ceil_room": 700.0,
		"floor": [Color("2a1712"), Color("4a2a1c"), Color("ff6a1a")],     # basalt / warm rock / lava cracks
		"sky_top": Color("1c0f0c"), "sky_mid": Color("2e1913"), "horizon": Color("5a2a16"),
		"fog": Color(0.22, 0.09, 0.05, 0.75), "stone": Color("5a3a2c"), "stone_d": Color("2a1712")},
	1: {"name": "DEEP SPACE", "mode": 4, "alt": ALT, "skin": {"kamikaze": "akami"},
		"floor": [Color("0b0824"), Color("1b1446"), Color("f4ecff")],     # void / nebula / stars
		"sky_top": Color("0b0824"), "sky_mid": Color("0b0824"), "horizon": Color("1b1446"),
		"fog": Color(0.07, 0.05, 0.2, 0.45), "stone": Color("8a93a6"), "stone_d": Color("3c4256")},
	4: {"name": "WARP TUNNEL", "mode": 5, "alt": ALT, "speed_k": 3.0, "move_k": 1.6, "seconds": 30.0,   # 1.0 item 5 (T: "game speed should be way faster")
		"floor": [Color("160b33"), Color("2fb8ff"), Color("fff0b0")],     # vortex: deepest / the arms' 2nd hue / the core ring
		"sky_top": Color("2a1a7a"), "sky_mid": Color("7a2ab8"), "horizon": Color("ff5ac8"),   # vortex bands, dark -> bright
		"fog": Color(0.55, 0.3, 0.85, 0.35), "stone": Color("2a1450"), "stone_d": Color("ff4fd8")},
	3: {"name": "SKYLINE", "mode": 3, "alt": ALT,
		"floor": [Color("2b2f3a"), Color("3f4554"), Color("ffcf4a")],     # asphalt / blocks / road paint
		"sky_top": Color("1d1a3a"), "sky_mid": Color("5b3a6e"), "horizon": Color("ff8a5c"),
		"fog": Color(0.55, 0.35, 0.5, 0.55), "stone": Color("6b7287"), "stone_d": Color("2f3442")},
}
## THE WARP TUNNEL (1.0 item 5, T 2026-12-01: "hard section is a fast warp tunnel" + "swirling
## effects far off backgrounds that move slowly mixed with blurry things close by"): a straight tube
## (WARP_R) flown at speed_k x the rail speed. The shader draws stepped rainbow bands on its wall and
## a SLOW SWIRL far down the tube; STREAKS (long see-through smears) whip past close by. WARP GATES:
## spinning barrier discs; the only way through is the GAP in the outer ring (r > WARP_GAP_IN): you
## must steer to the edge. Gaps narrow and spin faster further in.
const WARP := 4
const WARP_BEND := [520.0, 230.0, 60.0]   # m: the track's two side bends + its rise / fall
const BLUR_STRANDS := 3                   # the near blurs sit on helix strands round the track...
const BLUR_TWIST := 0.006                 # ...turning this much per m (at 370 m/s: a swirl round you)
const WARP_R := 80.0
const WARP_GATE_EVERY := 1400.0       # fewer: the orbs, snags and the chase share the tube
## THE PRISM CHASE (T 2026-12-01: "look at sonic heroes special stages" + "combine with that"; the
## mechanics studied, our own look): a rainbow PRISM flies ahead down the tube, a little faster than
## you (PRISM_K). WARP ORBS (cyan: fill the warp gauge, gold: score) come in lines / rings / spirals;
## SNAGS (dark spiked mines) slow you. Hold BOOST to DASH (DASH_K x) on the gauge. Catch the prism
## (within CATCH m) before the tunnel ends = the hard section done; it escapes = out, try again.
const PRISM_K := 3.0                  # x RAIL_SPEED (you: 3.0): only DASHES close the gap
const PRISM_START := 750.0            # m ahead at the start
const CATCH := 45.0
const DASH_K := 1.6
const SNAG_K := 0.6                   # your speed while snagged
const SNAG_T := 1.0
const ORB_R := 12.0                   # m: how close you fly to take an orb
const ORB_GAUGE := 0.06               # a cyan orb: 6 % of the gauge (tuned: the demo, near-perfect, catches at ~71 %)
const GAUGE_DRAIN := 0.4              # per s of dash (a full gauge = 2.5 s)
const WARP_GAP_IN := 24.0
const WARP_GAP_W := [1.9, 1.15]       # rad: the gap's width at the start / the end
const WARP_SPIN := [0.35, 1.3]        # rad/s: the gap's spin at the start / the end
# mechanics (knobs)
const DROP_EVERY := 300.0            # cave: m between dropping stalactites
const DROP_TELL := 1.0               # s of shake before it falls
const DROP_WAKE := 320.0             # m ahead of you: it starts to shake
const DROP_G := 140.0                # m/s^2 fall
const DROP_LEN := 26.0               # m long (T: "smaller spikes")
const DROP_R := 6.0                  # m hit radius
const BRIDGE_EVERY := 330.0          # city: m between sky bridges
const BRIDGE_T := 9.0                # m thick (half: 4.5)
const ROID_EVERY := 210.0            # space: m between drifting asteroids
const ROID_DRIFT := 38.0             # m/s across the lane
## T (2026-12-01): "tighter hexagon tunnel smaller spikes, bigger longer driller, thicker metal pipe
## connector ... its slower sequence and enemies hover and attack you in packs" + "sun should be way
## bigger and more obscured, buried in the floor, beacons of light slowly fill the room coming from
## the semisphere in the floor".
const CAVE_LANE_S := 27.0            # cave: s of tunnel
const FINALE_S := 30.0               # cave: s in the drill room (slower: ROOM_SPEED_K)
const ROOM_SPEED_K := 0.7            # the rail slows to this in the room
const ROOM_R := 520.0                # m: the circle you fly (wide: the sun is huge)
const SUN_R := 200.0                 # m: the sun, a DOME half buried in the floor (centre at floor level)
const SHELL_N := 40                  # rock chunks over the dome
const HEX_A := 84.0                  # m: the hex tunnel's apothem (flat top + floor; tight round the move box)
const PACK_AHEAD := 420.0            # m: a pack arrives this far ahead...
const PACK_HOLD := 7.0               # ...hovers and attacks this long (fighters then leave, drones dive)
## The room's packs: [s after you enter the room, kind, count, radio]
const ROOM_PACKS := [
	[2.0, "fighter", 3, "They're guarding it! Packs coming in."],
	[7.5, "drone", 5, ""],
	[12.0, "fighter", 4, "More of them!"],
	[17.0, "drone", 6, "Drones diving!"],
	[21.0, "fighter", 3, "The rock's cracking. Hold on!"],
]
## T: "should be a tall cylindrical room with the drill in it, cave is mostly enclosed" + "going
## through a tunnel". The cave is a STRAIGHT tunnel (the shader draws its walls: two planes, exact
## per pixel, no draw calls) into a tall CYLINDER room (the shader draws its wall too).
const ROOM_WALL := 140.0             # m from your circle to the room's wall

## SPAWN LISTS (T, 2026-11-30: "Create a spawn list"). One timed script per theme, Star Fox style:
## [t (s into the segment), formation, kind, count, radio line ("" = none)]. A group appears
## AHEAD m up the lane (about 2.5 s before it reaches you), or behind you for "tail".
##   line    abreast across the lane, coming at you
##   v       a V, lead in the middle (fighters shoot)
##   pincer  two groups from both sides, angled in
##   swarm   a loose cluster (offset to one side)
##   wall    a HELD fence that fills the lane, one gap (fly the gap or shoot a hole)
##   tail    from BEHIND you: they overtake (kamikazes ram)
const AHEAD := 650.0
const SCRIPTS := {
	0: [                                                    # LAVA TUBES: the lane is 27 s, then the finale (no enemies)
		[2.0, "line", "drone", 4, ""],
		[5.0, "v", "fighter", 3, "Fighters in the tube!"],
		[8.5, "swarm", "drone", 8, "Watch the ceiling. Rock's coming down."],
		[12.0, "pincer", "kamikaze", 4, "Rammers from the side tunnels!"],
		[15.5, "wall", "drone", 20, "Mine fence. Find the gap."],
		[19.5, "v", "fighter", 5, ""],
		[22.5, "tail", "kamikaze", 2, "On your six!"],
		[24.0, "swarm", "drone", 6, ""],
	],
	1: [                                                    # DEEP SPACE: alien rammers, flares do not work here
		[2.5, "swarm", "drone", 8, "Rocks drifting across the lane. Time your gaps."],
		[6.0, "v", "fighter", 3, ""],
		[9.5, "pincer", "kamikaze", 4, "Alien rammers. Flares won't fool them."],
		[13.0, "line", "drone", 5, ""],
		[16.0, "tail", "kamikaze", 3, "Behind you!"],
		[19.5, "wall", "drone", 20, "A mine fence in the void."],
		[24.0, "v", "fighter", 5, ""],
		[28.0, "pincer", "kamikaze", 6, "Both sides!"],
		[32.0, "swarm", "drone", 10, ""],
		[35.0, "v", "fighter", 3, "Last wave. Push through."],
	],
	4: [                                                    # WARP TUNNEL: hard, fast, no breathers
		[1.5, "line", "drone", 6, "Warp tunnel! Hit the gaps at the edge!"],
		[3.5, "v", "fighter", 5, ""],
		[6.0, "tail", "kamikaze", 3, "Rammers behind!"],
		[8.0, "swarm", "drone", 10, ""],
		[10.5, "pincer", "fighter", 6, "They're everywhere!"],
		[13.0, "wall", "drone", 20, "Mine fence in the tube!"],
		[16.0, "v", "fighter", 5, ""],
		[18.5, "tail", "kamikaze", 4, ""],
		[20.5, "swarm", "drone", 12, "Almost through, pilot!"],
		[23.0, "pincer", "kamikaze", 6, ""],
		[25.5, "v", "fighter", 5, "LAST STRETCH!"],
	],
	3: [                                                    # SKYLINE: fighters between the towers
		[2.0, "v", "fighter", 3, "Bridges ahead: over or under, pilot."],
		[5.5, "line", "drone", 5, ""],
		[9.0, "pincer", "fighter", 4, "From the side streets!"],
		[12.5, "swarm", "drone", 9, ""],
		[16.0, "wall", "drone", 20, "Fence across the avenue."],
		[21.0, "tail", "kamikaze", 2, "On your six!"],
		[24.0, "v", "fighter", 5, ""],
		[27.5, "pincer", "kamikaze", 6, ""],
		[31.0, "swarm", "drone", 10, ""],
		[35.0, "v", "fighter", 3, "Almost out of the city!"],
	],
	2: [
		[2.5, "line", "drone", 5, ""],
		[6.0, "v", "fighter", 3, "Fighters, dead ahead."],
		[9.5, "swarm", "drone", 8, ""],
		[12.5, "pincer", "fighter", 4, "Both sides!"],
		[16.0, "wall", "drone", 20, "Mine fence. Find the gap or make one."],
		[22.0, "tail", "kamikaze", 2, "Two on your six! Roll!"],
		[25.0, "v", "fighter", 5, ""],
		[28.5, "swarm", "drone", 10, ""],
		[31.5, "pincer", "kamikaze", 6, "Rammers, both sides."],
		[35.0, "wall", "drone", 20, ""],
		[35.5, "v", "fighter", 3, "Last push. Give it everything."],
	],
}
const PERFECT_MARROW := 10           # every enemy in the script down

var zone := 2
var theme: Dictionary = THEMES[2]
var origin := Vector3.ZERO
var pts := PackedVector3Array()
var lens := PackedFloat32Array()
var arches: Array = []               # {pos, t (tangent), r (right), w (half width), h (half height)}
var rocks: Array = []                # {pos, r}
var isles: Array = []                # {pos, r, depth, kind, yaw}
var drops: Array = []                # cave: {pos (tip, hanging), s, top, state hang/tell/fall/gone, t, dy, v}
var hangs: Array = []                # cave: static stalactites above the lane (decor) {pos (tip), top, r}
var bridges: Array = []              # city: {pos, t, r, w (half width), y (lane height)}
var towers: Array = []               # city: {pos (foot), t, r, hx, hz, h, lit}
var roids: Array = []                # space: {s, x (where it crosses), y, dir, r, spin}
var wgates: Array = []               # warp: {s, pos, a0, spin, gap}
var streaks: Array = []              # warp: {s, ang, rad, len}
var blurs: Array = []                # warp: near soft blurs {s, ang, rad, size, col, len}
var orbs: Array = []                 # warp: {s, x, y, gold, got}
var snags: Array = []                # warp: {s, x, y, hit}
var finale := false                  # cave: the lane ends in T's drill room
var room_c := Vector3.ZERO           # the sphere centre
var lane_len := 0.0                  # m of lane before the finale circle
var shell_rank: Array = []           # finale: chunk k breaks as number shell_rank[k]
var t := 0.0                         # s into the segment (DfGame: tick)
var tunnel_c := Vector2.ZERO         # cave: the hex tunnel's axis (world x, y)
var tunnel_z := Vector2.ZERO         # cave: the tunnel from z (start) to z (the room's centre line)
var ceil_y := 0.0                    # cave: the tunnel's flat roof
var room_wall := 0.0                 # cave: the cylinder's radius

static func center_of(arena_center: Vector3) -> Vector3:
	return Vector3(arena_center.x + ORIGIN_OFF, 0.0, arena_center.z)

## box = DfGame.RAIL_BOX (half width, half height of where the stick can put you).
var _speed := 120.0
func build(z: int, arena_center: Vector3, speed: float, box: Vector2, seed_v: int) -> void:
	zone = z
	_speed = speed
	theme = THEMES.get(z, THEMES[2])
	origin = center_of(arena_center)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	finale = z == 0
	shell_rank = []
	ceil_y = float(theme.get("alt", ALT)) + HEX_A
	var total := speed * (CAVE_LANE_S if finale else float(theme.get("seconds", SECONDS))) * float(theme.get("speed_k", 1.0))
	var alt: float = theme.get("alt", ALT)
	var wob := 0.0 if finale else 45.0      # the hex tunnel is straight and level
	var sway := 0.0 if (finale or z == WARP) else 220.0    # the tunnels are straight (their walls are shader surfaces)
	if z == WARP:
		wob = 0.0
	pts = PackedVector3Array()
	lens = PackedFloat32Array()
	var tot := 0.0
	var s := 0.0
	var ph := rng.randf() * TAU
	while s <= total + 8.0:
		var q := origin + Vector3(sway * sin(s / 700.0 + ph), alt + wob * sin(s / 520.0 + ph * 0.7), -s)
		if z == WARP:                       # the warp TRACK bends (Sonic Heroes: a pipe through the sky); min radius ~500 m
			q = origin + Vector3(WARP_BEND[0] * sin(s / 950.0 + ph) + WARP_BEND[1] * sin(s / 410.0 + ph * 1.7), alt + WARP_BEND[2] * sin(s / 640.0 + ph * 0.7), -s)
		if not pts.is_empty():
			tot += q.distance_to(pts[pts.size() - 1])
		pts.append(q)
		lens.append(tot)
		s += 8.0
	lane_len = tot
	if finale:                              # T's drill room: one lap round the sphere, to the right
		var e := pts[pts.size() - 1]
		var et := (e - pts[pts.size() - 2]).normalized()
		var er := et.cross(Vector3.UP).normalized()
		room_c = e + er * ROOM_R
		var a0 := atan2((e - room_c).z, (e - room_c).x)
		var lap := speed * ROOM_SPEED_K * FINALE_S
		var steps := int(lap / 8.0)
		for k in range(1, steps + 1):
			var ang := a0 + (float(k) * 8.0 / ROOM_R)          # keeps turning right (the sun stays on your right)
			var q2 := room_c + Vector3(cos(ang) * ROOM_R, 0.0, sin(ang) * ROOM_R)
			q2.y = e.y
			tot += q2.distance_to(pts[pts.size() - 1])
			pts.append(q2)
			lens.append(tot)
		room_c.y = 0.0                                  # the dome: half buried, its centre at floor level
		tunnel_c = Vector2(origin.x, alt)
		tunnel_z = Vector2(origin.z + 200.0, room_c.z)
		room_wall = ROOM_R + ROOM_WALL
		var ang0 := a0
		for k in SHELL_N:                                # the shell breaks in the order you pass it
			var dk := shell_dir(k)
			var az := wrapf(atan2(dk.z, dk.x) - ang0, 0.0, TAU)
			shell_rank.append([az, k])
		shell_rank.sort_custom(func(x, y): return x[0] < y[0])
		var rank := []
		rank.resize(SHELL_N)
		for i in SHELL_N:
			rank[shell_rank[i][1]] = i
		shell_rank = rank
	arches.clear()
	rocks.clear()
	isles.clear()
	drops.clear()
	hangs.clear()
	bridges.clear()
	towers.clear()
	roids.clear()
	wgates.clear()
	streaks.clear()
	blurs.clear()
	orbs.clear()
	snags.clear()
	t = 0.0
	if finale:                              # stalactites over the drill room
		for k in 40:
			var a3 := rng.randf() * TAU
			var rr := rng.randf_range(SUN_R + 20.0, ROOM_R + ROOM_WALL - 15.0)
			var tip3 := room_c + Vector3(cos(a3) * rr, 0.0, sin(a3) * rr)
			var roof := float(theme.ceil_room)
			tip3.y = roof - rng.randf_range(40.0, 140.0)                 # the tall room: spikes far above you
			hangs.append({"pos": tip3, "top": roof, "r": rng.randf_range(8.0, 16.0)})
	if z == WARP:
		tunnel_c = Vector2(origin.x, alt)
		tunnel_z = Vector2(origin.z + 200.0, origin.z - tot - 3000.0)
	if z != 2:
		_build_theme(z, rng, box, alt)
		return
	var a := LEAD_IN
	while a < tot - 120.0:                  # arches run up to the EXIT gate
		var fr := frame_at(a)
		if ARCHES:
			arches.append({"pos": fr[0], "t": fr[1], "r": fr[2], "w": box.x + ARCH_PAD, "h": box.y + ARCH_PAD})
		a += ARCH_EVERY
	var k := LEAD_IN + ROCK_EVERY * 0.5
	while k < tot - 200.0:
		var fr2 := frame_at(k)
		var off := Vector2(rng.randf_range(-box.x, box.x) * 0.85, rng.randf_range(-box.y, box.y) * 0.85)
		rocks.append({"pos": fr2[0] + fr2[2] * off.x + Vector3.UP * off.y, "r": rng.randf_range(10.0, 15.0)})
		k += ROCK_EVERY * rng.randf_range(0.8, 1.2)
	var i := 120.0
	var side := 1.0
	while i < tot + 300.0:
		var fr3 := frame_at(minf(i, tot))
		var r := rng.randf_range(45.0, 95.0)
		var kinds := ["plain", "windmill", "plain", "sniper"]
		var p: Vector3 = fr3[0] + fr3[2] * side * rng.randf_range(box.x + r + 90.0, box.x + r + 320.0) + Vector3.UP * rng.randf_range(-90.0, 40.0)
		isles.append({"pos": p, "r": r, "depth": r * 1.1, "kind": kinds[rng.randi() % kinds.size()], "yaw": rng.randf() * TAU})
		side = -side
		i += rng.randf_range(160.0, 260.0)

## The props of the new themes (cave / space / city). Arches stay (cave: rock ribs, space:
## station rings); the rest is per theme.
func _build_theme(z: int, rng: RandomNumberGenerator, box: Vector2, alt: float) -> void:
	var end := lane_len
	var a := LEAD_IN
	while a < end - 120.0:
		var fr := frame_at(a)
		if ARCHES:
			arches.append({"pos": fr[0], "t": fr[1], "r": fr[2], "w": box.x + ARCH_PAD, "h": box.y + ARCH_PAD})
		a += ARCH_EVERY * (1.0 if z != 3 else 1.6)
	match z:
		WARP:                                               # THE WARP TUNNEL
			arches.clear()
			var g := LEAD_IN + 320.0
			var sp := 1.0
			while g < end - 300.0:
				var u := g / end
				var frg := frame_at(g)
				wgates.append({"s": g, "pos": frg[0], "a0": rng.randf() * TAU, "spin": lerpf(WARP_SPIN[0], WARP_SPIN[1], u) * sp,
					"gap": lerpf(WARP_GAP_W[0], WARP_GAP_W[1], u)})
				sp = -sp
				g += WARP_GATE_EVERY * rng.randf_range(0.9, 1.1)
			var o := LEAD_IN
			var pat := 0
			while o < end - 400.0:                            # orb patterns, one every ~230 m
				var ang0 := rng.randf() * TAU
				match pat % 3:
					0:                                            # a line along the lane
						var lx0 := clampf(cos(ang0) * 40.0, -box.x * 0.9, box.x * 0.9)
						var ly0 := clampf(sin(ang0) * 30.0, -box.y * 0.9, box.y * 0.9)
						for q in 6:
							orbs.append({"s": o + q * 40.0, "x": lx0, "y": ly0, "gold": q == 5, "got": false})
					1:                                            # a ring round the lane
						for q in 8:
							var aq := TAU * q / 8.0
							orbs.append({"s": o, "x": cos(aq) * 38.0, "y": sin(aq) * 30.0, "gold": q % 4 == 0, "got": false})
					2:                                            # a spiral
						for q in 10:
							var aq2 := ang0 + q * 0.7
							orbs.append({"s": o + q * 30.0, "x": cos(aq2) * 42.0, "y": sin(aq2) * 32.0, "gold": false, "got": false})
				pat += 1
				o += rng.randf_range(200.0, 260.0)
			var sn := LEAD_IN + 400.0
			while sn < end - 300.0:                           # snags: slow you down
				var as2 := rng.randf() * TAU
				snags.append({"s": sn, "x": cos(as2) * rng.randf_range(0.0, 45.0), "y": sin(as2) * rng.randf_range(0.0, 32.0), "hit": false})
				sn += rng.randf_range(450.0, 700.0)
			var k5 := 0.0
			while k5 < end + 600.0:
				streaks.append({"s": k5, "ang": rng.randf() * TAU, "rad": rng.randf_range(0.5, 0.93) * WARP_R, "len": rng.randf_range(50.0, 120.0)})
				k5 += rng.randf_range(14.0, 30.0)
			var k6 := 0.0                                     # T: "blurry things close by": soft blurs on 3 helix strands
			while k6 < end + 600.0:                           # outside the pipe (seen through its open top) + by its rims
				var strand := rng.randi() % BLUR_STRANDS
				var ab := TAU * strand / BLUR_STRANDS + k6 * BLUR_TWIST + rng.randf_range(-0.25, 0.25)
				var rb := rng.randf_range(WARP_R * 1.15, WARP_R * 2.1)
				if sin(ab) < -0.15:                           # under the floor: you can not see it
					rb = WARP_R * rng.randf_range(0.6, 0.95)
					ab = PI * 0.5 + (ab - PI * 1.5) * 0.4     # fold it up beside the rims instead
				blurs.append({"s": k6, "ang": ab, "rad": rb, "size": rng.randf_range(3.0, 9.0), "col": rng.randi() % 6, "len": rng.randf_range(25.0, 60.0)})
				k6 += rng.randf_range(9.0, 18.0)
		0:                                                  # LAVA TUBES
			var k := LEAD_IN + 150.0
			while k < end - 200.0:                           # the droppers: in the lane, they fall when you come
				var fr2 := frame_at(k)
				var x := rng.randf_range(-box.x, box.x) * 0.8
				var tip: Vector3 = fr2[0] + fr2[2] * x
				tip.y = ceil_y - DROP_LEN
				drops.append({"pos": tip, "s": k, "top": ceil_y, "state": "hang", "t": 0.0, "dy": 0.0, "v": 0.0})
				k += DROP_EVERY * rng.randf_range(0.8, 1.2)
			var h2 := 60.0
			while h2 < end + 300.0:                           # decor: stalactites over the lane edges
				var fr3 := frame_at(minf(h2, end))
				for sd in [-1.0, 1.0]:
					var tip2: Vector3 = fr3[0] + fr3[2] * sd * rng.randf_range(4.0, HEX_A * 0.577 - 6.0)   # on the flat roof
					var ln := rng.randf_range(8.0, 18.0)
					tip2.y = ceil_y - ln
					hangs.append({"pos": tip2, "top": ceil_y, "r": rng.randf_range(3.0, 6.0)})
				h2 += rng.randf_range(45.0, 80.0)
			var b := LEAD_IN + 130.0
			while b < end - 200.0:                           # boulders in the lane (cost hull)
				var fr4 := frame_at(b)
				var off := Vector2(rng.randf_range(-box.x, box.x) * 0.85, rng.randf_range(-box.y, box.y) * 0.6)
				rocks.append({"pos": fr4[0] + fr4[2] * off.x + Vector3.UP * off.y, "r": rng.randf_range(9.0, 13.0)})
				b += ROCK_EVERY * rng.randf_range(1.0, 1.4)
		1:                                                  # DEEP SPACE
			var k2 := LEAD_IN + 100.0
			var dir := 1.0
			while k2 < end - 150.0:
				roids.append({"s": k2, "x": rng.randf_range(-box.x, box.x) * 0.8, "y": rng.randf_range(-box.y, box.y) * 0.8,
					"dir": dir, "r": rng.randf_range(10.0, 16.0), "spin": rng.randf() * TAU})
				dir = -dir
				k2 += ROID_EVERY * rng.randf_range(0.8, 1.2)
			var i := 150.0
			while i < end + 300.0:                           # big rocks far off the lane (scenery)
				var fr5 := frame_at(minf(i, end))
				var sd2 := 1.0 if rng.randf() < 0.5 else -1.0
				rocks.append({"pos": fr5[0] + fr5[2] * sd2 * rng.randf_range(box.x + 160.0, box.x + 420.0) + Vector3.UP * rng.randf_range(-150.0, 150.0),
					"r": rng.randf_range(25.0, 60.0), "decor": true})
				i += rng.randf_range(120.0, 220.0)
		3:                                                  # SKYLINE
			var k3 := LEAD_IN + 120.0
			var hi := true
			while k3 < end - 200.0:                           # sky bridges: high, low, high... (weave)
				var fr6 := frame_at(k3)
				var y := box.y * (0.45 if hi else -0.45) + rng.randf_range(-6.0, 6.0)
				bridges.append({"pos": fr6[0] + Vector3.UP * y, "t": fr6[1], "r": fr6[2], "w": box.x + 70.0, "y": y})
				hi = not hi
				k3 += BRIDGE_EVERY * rng.randf_range(0.85, 1.15)
			var j := 20.0
			while j < end + 400.0:                            # towers both sides of the avenue
				var fr7 := frame_at(minf(j, end))
				for sd3 in [-1.0, 1.0]:
					var hx := rng.randf_range(28.0, 55.0)
					var hz := rng.randf_range(28.0, 60.0)
					var foot: Vector3 = fr7[0] + fr7[2] * sd3 * (box.x + 75.0 + hx + rng.randf_range(0.0, 60.0))
					foot.y = 0.0
					towers.append({"pos": foot, "t": fr7[1], "r": fr7[2], "hx": hx, "hz": hz,
						"h": rng.randf_range(alt + 40.0, alt + 220.0), "lit": rng.randi() % 3})
				j += rng.randf_range(110.0, 150.0)

## Advance the moving props. now = s into the segment, s_here = your distance on the rail.
func tick(now: float, s_here: float, dt: float) -> Array:
	t = now
	var ev: Array = []
	for d in drops:
		match d.state:
			"hang":
				if float(d.s) - s_here < DROP_WAKE and float(d.s) > s_here:
					d.state = "tell"
					d.t = 0.0
					ev.append(["tell", d.pos])
			"tell":
				d.t = float(d.t) + dt
				if float(d.t) >= DROP_TELL:
					d.state = "fall"
					ev.append(["fall", d.pos])
			"fall":
				d.v = float(d.v) + DROP_G * dt
				d.dy = float(d.dy) + float(d.v) * dt
				if float(d.dy) > float(d.top) + 10.0:
					d.state = "gone"
	return ev

## A dropping stalactite's tip now.
func drop_tip(d: Dictionary) -> Vector3:
	return (d.pos as Vector3) + Vector3.DOWN * float(d.dy)

## WARP: the gap's angle on gate g now (0 = the lane's right, PI/2 = up).
func gate_gap_angle(g: Dictionary) -> float:
	return float(g.a0) + float(g.spin) * t

## WARP: is lane offset (lx, ly) through gate g's gap?
func in_gap(g: Dictionary, lx: float, ly: float) -> bool:
	var rr := Vector2(lx, ly).length()
	if rr < WARP_GAP_IN:
		return false
	var da := absf(wrapf(atan2(ly, lx) - gate_gap_angle(g), -PI, PI))
	return da < float(g.gap) * 0.5

## A drifting asteroid's centre now (it crosses its lane spot when you get there).
func roid_pos(rd: Dictionary, speed: float) -> Vector3:
	var fr := frame_at(float(rd.s))
	var t_at := float(rd.s) / speed
	var lx := float(rd.x) + float(rd.dir) * ROID_DRIFT * (t - t_at)
	return (fr[0] as Vector3) + (fr[2] as Vector3) * lx + Vector3.UP * float(rd.y)

## FINALE: how much of the sphere's shell is still on (1 -> 0 over the circle).
func shell_left(s_here: float) -> float:
	if not finale or s_here <= lane_len:
		return 1.0
	return clampf(1.0 - (s_here - lane_len) / maxf(1.0, total() - lane_len) * 1.08, 0.0, 1.0)

## The direction of shell chunk k from the sphere centre (fixed, spread over the sphere).
static func shell_dir(k: int) -> Vector3:
	var y := 1.0 - (k + 0.5) / SHELL_N                      # the upper half: the dome above the floor
	var rr := sqrt(maxf(0.0, 1.0 - y * y))
	var a := k * 2.399963                                  # golden angle: an even spread
	return Vector3(cos(a) * rr, y, sin(a) * rr)

## How far ahead a group appears: further in a fast level (the warp), so you still see it coming.
func ahead() -> float:
	return AHEAD * maxf(1.0, float(theme.get("speed_k", 1.0)) * 0.6)

func script() -> Array:
	return SCRIPTS.get(zone, SCRIPTS[2])

## Enemy count of the whole script (for the "n / total DOWN" tally).
func script_total() -> int:
	var n := 0
	for ev in script():
		n += int(ev[3]) - (4 if ev[1] == "wall" else 0)
	return n

## Where each plane of one event starts: [[kind, pos, yaw, hold], ...]. s_here = your distance.
func formation(ev: Array, s_here: float, box: Vector2, rng: RandomNumberGenerator) -> Array:
	var form: String = ev[1]
	var kind: String = ev[2]
	var n: int = ev[3]
	var tail := form == "tail"
	var fr := frame_at(clampf(s_here + (-260.0 if tail else (PACK_AHEAD if form == "pack" else ahead())), 0.0, total()))
	var c: Vector3 = fr[0]
	var t: Vector3 = fr[1]
	var r: Vector3 = fr[2]
	var face := -t if not tail else t                        # come at you / overtake you
	var yaw := atan2(-face.x, -face.z)
	var out: Array = []
	match form:
		"line":
			for k in n:
				var x := lerpf(-box.x, box.x, (k + 0.5) / n)
				out.append([kind, c + r * x, yaw, false])
		"v":
			for k in n:
				var row := (k + 1) / 2
				var side := 0.0 if k == 0 else (1.0 if k % 2 == 1 else -1.0)
				out.append([kind, c + r * side * row * 26.0 + t * row * 30.0 + Vector3.UP * row * 4.0, yaw, false])
		"pincer":
			for k in n:
				var sd := 1.0 if k % 2 == 0 else -1.0
				var p := c + r * sd * (box.x + 140.0 + (k / 2) * 30.0) + Vector3.UP * rng.randf_range(-15.0, 15.0)
				var to := (c - t * 200.0) - p
				out.append([kind, p, atan2(-to.x, -to.z), false])
		"swarm":
			var off := r * (box.x * 0.5 if rng.randf() < 0.5 else -box.x * 0.5) + Vector3.UP * rng.randf_range(-box.y, box.y) * 0.5
			for k in n:
				out.append([kind, c + off + Vector3(rng.randf_range(-25, 25), rng.randf_range(-15, 15), rng.randf_range(-25, 25)), yaw, false])
		"wall":                                                 # 5 x 4 fence, a 2 x 2 gap
			var gx := rng.randi_range(0, 3)
			var gy := rng.randi_range(0, 2)
			for ix in 5:
				for iy in 4:
					if (ix == gx or ix == gx + 1) and (iy == gy or iy == gy + 1):
						continue
					var x2 := lerpf(-box.x, box.x, ix / 4.0)
					var y2 := lerpf(-box.y, box.y, iy / 3.0)
					out.append([kind, c + r * x2 + Vector3.UP * y2, yaw, true])
		"tail":
			for k in n:
				out.append([kind, c + r * (k * 2 - 1) * 20.0, yaw, false])
		"pack":                                             # the drill room: a tight cluster, inner side
			for k in n:
				out.append([kind, c + r * rng.randf_range(0.0, box.x * 0.8) + Vector3.UP * rng.randf_range(-box.y, box.y) * 0.6 + t * rng.randf_range(-40.0, 40.0), yaw, false])
	return out

## The finish line: an EXIT hex gate on the lane at the very end. [centre, tangent]
func exit_gate() -> Array:
	var fr := frame_at(maxf(0.0, total() - 2.0))
	return [fr[0], fr[1]]

func total() -> float:
	return lens[lens.size() - 1] if not lens.is_empty() else 0.0

func point(s: float) -> Vector3:
	var i := clampi(lens.bsearch(s), 1, pts.size() - 1)
	return pts[i - 1].lerp(pts[i], clampf((s - lens[i - 1]) / maxf(0.01, lens[i] - lens[i - 1]), 0.0, 1.0))

## [point, tangent, right] at distance s along the path.
func frame_at(s: float) -> Array:
	var p := point(s)
	var t := point(minf(s + 6.0, total())) - p
	t = t.normalized() if t.length() > 0.01 else Vector3.FORWARD
	return [p, t, t.cross(Vector3.UP).normalized()]

## Rock in the lane? (arches are wider than the move box; isles are outside it)
func hit(p: Vector3, margin := 0.0) -> bool:
	for r in rocks:
		if not r.get("decor", false) and p.distance_to(r.pos) < float(r.r) + margin:
			return true
	for d in drops:                                         # a falling (or hanging) stalactite: a vertical spike
		if d.state == "gone":
			continue
		var tip := drop_tip(d)
		if Vector2(p.x - tip.x, p.z - tip.z).length() < DROP_R + margin and p.y > tip.y - margin and p.y < tip.y + DROP_LEN:
			return true
	for b in bridges:                                       # a sky bridge: a slab across the lane
		var db: Vector3 = p - b.pos
		if absf(db.dot(b.t)) < 6.0 + margin and absf(db.y) < BRIDGE_T * 0.5 + margin and absf(db.dot(b.r)) < float(b.w):
			return true
	for rd in roids:
		if p.distance_to(roid_pos(rd, _speed)) < float(rd.r) + margin:
			return true
	for g in wgates:                                        # a warp gate: solid but for its gap
		var fr := frame_at(float(g.s))
		var dg: Vector3 = p - (fr[0] as Vector3)
		if absf(dg.dot(fr[1])) < 5.0 + margin and Vector2(dg.dot(fr[2]), dg.y).length() < WARP_R:
			if not in_gap(g, dg.dot(fr[2]), dg.y):
				return true
	for a in arches:
		var d: Vector3 = p - a.pos
		if absf(d.dot(a.t)) < ARCH_T * 0.5:
			var x := absf(d.dot(a.r))
			var y := d.y
			var in_pillar := x > float(a.w) and x < float(a.w) + ARCH_T and y > -float(a.h) - 80.0 and y < float(a.h) + ARCH_T
			var in_top := y > float(a.h) and y < float(a.h) + ARCH_T and x < float(a.w) + ARCH_T
			if in_pillar or in_top:
				return true
	return false
