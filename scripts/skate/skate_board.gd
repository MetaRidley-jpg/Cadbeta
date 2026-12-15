class_name SkateBoard
extends CharacterBody3D
## THE SKATE PHYSICS TEST (T 2026-12-05: "Build a skate game physic test with a capsule character
## for now, ramps jumps, should be slightly exaggerated"). docs/skate-test.md.
##
## Shape of the system:
##   BODY    a SPHERE (RADIUS) rolls the park. A sphere slides cleanly over curved ramps; an
##           upright capsule body would snag on the concave wall of a quarter pipe.
##   BOARD   `board` (Basis): y = deck normal, -z = nose. On the ground it sticks to the ground
##           normal `n`; in the air it spins about world UP and levels to the ground below.
##   GROUND  up_direction = the ground normal, so floor snap follows the ramp up to near-vertical.
##           Gravity acts along the slope. Grip turns the velocity to the nose (or tail = fakie).
##   FLING   over a convex curve (a coping, a deck edge) the board leaves the surface when
##           v² x curvature beats the gravity holding it down. Real physics, and it does not
##           depend on how the sphere's contact steps over the corner.
##   AIR     arcade gravity: a hang near the apex (float), FALL_K on the way down (snap).
##           (arc pass) The hang is set at take-off by the rolling speed: HANG_SLOW at a stand .. HANG_FAST at
##           FLOAT_SPEED. Fast airs float, slow airs snap. Brake held in the air = FAST FALL.
##           Off a steep wall (VERT_NY) = VERT AIR: the speed out of the wall goes, so you fly
##           straight up and come back down onto the same ramp.
##   LAND    clean if the deck matches the ground (LAND_UP_COS) and the nose or tail matches the
##           motion (LAND_YAW_COS). A clean land snaps the nose to the motion. Else BAIL.
##   PUMP    push held on a slope adds speed ONLY on the way down a transition (timing matters;
##           holding it up the wall does nothing).
##   GRACE   COYOTE: release the ollie up to COYOTE s after rolling off a lip = a late pop.
##           BUFFER: release up to BUFFER s before a landing = it pops on the landing.
##   GRADE   a clean land is PERFECT (< PERFECT_DEG), CLEAN, or SKETCHY
##           (> SKETCHY_DEG: speed x SKETCHY_KEEP + a wobble, rank C).
##   LIP     (pass 4, Riders study) release the ollie AT the lip: on the way up a ramp the release
##           waits LIP_EARLY s for the lip; after the lip, COYOTE s. Error 0 = pop x (1 + LIP_POP_K).
##   RANK    (pass 4) every clean air gets a rank C..X from rank points (air, height, spin, lip,
##           PERFECT). The rank SETS a minimum exit speed (RANK_SPEED) and fills FLOW (RANK_FLOW).
##           A minimum, not a fixed value: a fast skater never loses speed to a good rank.
##   PUSH    (pass 4) three tiers: hard push from a stand, a slow creep near PUSH_MAX.
##   FLOW    (pass 4) a 0..FLOW_MAX meter. Ranks and grinds fill it; a bail halves it.
##           in_boost spends BOOST_COST = a BURST: + BOOST_ADD (part at once, the rest over BOOST_TIME s).
##   GRIND   (pass 3) in the air, near a grind line (`rails`, from SkatePark) and moving along it
##           = LOCK on (a generous magnet, GRIND_SNAP). Ride the line: gravity along it, low
##           friction, kinks and curves carry over. BALANCE: an unstable lean (BAL_K) plus a wobble;
##           the turn input pushes it back. Past 1 = bail. Rail end = launch (+ GRIND_EXIT_POP, and a
##           late ollie is allowed). Ollie = pop off. Kind by the board angle: 50-50 / FEEBLE /
##           BOARDSLIDE (harder balance). A LEDGE is a grind line on a box edge.
##   BOOST   pads (SkatePark) push the ground speed up to the pad speed.
##   KICK    (pass 3, more exaggerated) leaving a lip upward: vertical speed x KICK_VY_K. Vert air:
##           vertical speed x VERT_VY_K.
##   VISUAL  the capsule (child "Visual", top level) only shows the board. It is drawn between the
##           last two physics ticks (no judder on 120 Hz screens). Blob shadow straight below.
##
## Input comes in through in_push / in_turn / in_jump (the scene or a test sets them).

signal took_off(vert: bool)
signal landed(clean: bool, info: Dictionary)
signal bailed
signal popped(late: bool)        # late = a coyote pop off a lip
signal grind_started(kind: String, rail_name: String)
signal grind_ended(info: Dictionary)    # kind, name, time, dist, bailed
signal lip_popped(grade: String, q: float)
signal boosted
signal dashed(charge: float)
signal caught                    # a CATCH saved a bad landing
signal drift_charged(tier: int)  # a DRIFT reached charge tier 1 / 2
signal drift_boosted(tier: int)  # a charged DRIFT let go = the DRIFT BOOST
signal launched                  # a pop inside a LAUNCH zone (SkateTrack THE SPLIT): the big arc
signal door_hit                  # a hard hit on a revolving door wing (SkateTrack) = a bail
signal pad_hit                   # an ADD speed pad (THE CIRCUIT): a small burst
signal wall_glanced(into: float)   # a WALL GLANCE off a barricade (into = the speed into the wall, m/s)
signal hoop_passed(chain: int, link: int, done: bool)   # a HOOP of a chain; link = hoops in order so far; done = the whole chain

# --- KNOBS (exaggerated on purpose) ---
const G := 16.0                 # gravity (m/s²)
const PUSH_TIERS := [Vector2(4.0, 16.0), Vector2(8.0, 10.0), Vector2(12.0, 5.0)]  # (below this m/s, push m/s²)
const PUSH_MAX := 12.0          # pushing stops adding speed here (m/s)
const PUMP_ACCEL := 10.0        # push held on the way DOWN a slope = pump (m/s²; pass 3: was 7)
const PUMP_MIN_VY := -0.3       # pump works only while vy is below this (going down)
const PUMP_MAX := 20.0          # pumping stops adding speed here (m/s; was 17 with cruise 15)
const AUTO_NY := 0.8            # AUTO-ACCELERATE (T 2026-12-08): works on the floor and slopes up to ~37 deg (not on a wall)
const AUTO_CRUISE := 18.0       # ... up to this (m/s, x sk: 31 m/s = 112 km/h on the bean; T "increase overall base
								# speed" 2026-12-09: was 15; T "faster" before: was PUSH_MAX 12)
const SCRUB_DEAD := 1.05        # TURN SCRUB (Riders gameplay: "lose less speed"; our own rule): a carve
								# turning faster than this (rad/s) scrubs speed. Every bean curve at cruise is
								# under it (R 31 m+ = 1.0 rad/s at 31 m/s; was 0.9 at cruise 26); THE HAIRPIN (R 24) is over it.
const SCRUB_K := 1.0            # speed share lost per radian turned over the dead zone (~25 % on the hairpin)
const SCRUB_HOLD := 0.2         # a hard carve must be HELD this long before it scrubs: a steering tap (a phone
								# thumb twitch, a line correction) is free
const SCRUB_MIN_V := 12.0       # no scrub under this speed (m/s, x sk): slow riding carves free
const AUTO_ACCEL := 12.0        # ... at this (m/s², flat: a stand to cruise in ~2 s on the bean)
const BRAKE := 14.0             # foot brake (m/s²)
const ROLL_DRAG := 0.25         # constant rolling loss (m/s²)
const AIR_DRAG := 0.003         # quadratic drag (1/m)
const TURN_RATE := 2.6          # carve (rad/s) at low speed
const TURN_FAST_K := 0.6        # carve rate multiplier at PUMP_MAX
const GRIP := 10.0              # how fast the velocity turns to the nose (1/s)
const OLLIE_MIN := 4.5          # tap ollie (m/s)
const OLLIE_MAX := 7.2          # fully charged ollie (m/s)
const CHARGE_TIME := 0.35       # hold time for a full charge (s)
const HANG_BAND := 3.0          # |vy| under this = apex hang (m/s)
const HANG_SLOW := 0.7          # arc pass: apex hang gravity x this at a standstill take-off ...
const HANG_FAST := 0.35         # ... down to this at FLOAT_SPEED and over (fast = floaty, slow = snappy)
const FLOAT_SPEED := 17.0       # take-off speed for the full float (m/s)
const FAST_FALL := 22.0         # brake held in the air = this much extra pull down (m/s²)
const DASH_TIME := 0.8          # pass 6: hard brake held ON THE GROUND charges a DASH this long (s) ...
const DASH_MIN := 0.25          # ... a release under this share of the charge = just a brake
const DASH_LO := 8.0            # release: speed set to at least lerp(LO, HI, charge) (m/s, x sk)
const DASH_HI := 13.0
const CATCH_WIN := 0.12         # CATCH (Riders L-cancel SHAPE, our values): an OLLIE tap this close before a
const CATCH_LOCK := 0.5         # bad landing saves it (SKETCHY). A tap locks the catch out this long (no mashing).
const CATCH_FLOW := 10.0        # a save costs this much FLOW
const DOOR_BAIL := 6.0          # x sk: a revolving-door wing hit harder than this (m/s, into it) = bail           # (one button brakes AND launches: braking costs speed, the dash pays it back)
const FAST_FALL_IN := 0.7       # pass 5: ... only past this much brake (a carve with a little down
                                # on the phone stick must not cut the air short)
# GROUND LOCK (T 2026-12-08: "a ground lock that stops the small humps from creating tricks and
# makes them be wavy as you ride across them"): a take-off with no ollie (a fling over a hump, a
# crest, a roll-off) first samples its arc LOCK_T x sqrt K ahead. If it never clears the ground by
# more than LOCK_H x K, it is a small hop: stay down and ride the hump. Kickers, copings, ledges
# and big crests still fly. Pops (the ollie) never ask.
const LOCK_T := 0.5             # the arc is sampled this far ahead (s, x sqrt K)
const LOCK_SAMPLES := 4
const LOCK_H := 0.35            # a free air lower than this over the ground (m, x K) is ridden
const LOCK_SNAP := 0.5          # a roll-off is held only if the ground is this close below (m, x sqrt K)
# TRAIL (T 2026-12-08: "a trail emitting from behind the board" + "Adjust the emission and flow of it
# to be like decomp riders however the color for us will be tied to built up/charged momentum, it
# will shift in bands to show you storing up drift or trick energy" + "look at gameplay": Riders
# gameplay video read frame by frame). Riders, as seen: ON THE GROUND one streak, board-wide, a bright
# core with a coloured edge, flat on the ground, long (it runs past the camera); it grows out of the
# board when it starts. IN THE AIR the streak is gone; a thin hairline from the board traces the
# spin as loops (about one turn long). Ours: colour = stored ENERGY in 6 stepped bands, kept per
# point (stripes = the charge history). Energy = the drift charge while drifting, else FLOW + the
# turns of the trick in the air.
const TRAIL_N := 42             # RIDE streak: points (physics ticks) = 0.7 s at 60 Hz
const TRAIL_DRAIN := 3          # in the air the streak drains this many points a tick (gone in ~0.25 s)
const TRAIL_W := 0.3            # streak width at the tail, full energy (m): the board's width
const TRAIL_CORE := 0.4         # the light core band: this share of the width
const TRAIL_CORE_WHITE := 0.6   # ... the band colour this far to white (2 stepped bands, no gradient)
const TRAIL_LIFT := 0.03        # the streak sits this far over the ground (m)
const LINE_N := 24              # AIR hairline: points = 0.4 s (about one turn at the top spin rate)
const LINE_W := 0.05            # hairline width (m), turned to face the camera
const LINE_WHITE := 0.65        # hairline: the band colour this far to white (Riders: near white)
const LINE_CARRY := 0.85        # old hairline points move with the board by this share of its travel:
								# 0 = a wake left in the world (a spin stretches flat at speed),
								# 1 = a coil fixed to the board. 0.85 = the spin loops read as loops.
const TRAIL_CAM_NEAR := 2.5     # the hairline stops this close to the camera (m)
const TRAIL_MIN_V := 4.0        # no trail under this speed (m/s, x sqrt K)
const TRAIL_LO := 0.45          # strength at zero energy (x width, x alpha); 1.0 at full
const TRAIL_FADE_IN := 0.2      # emission start: fade in over this (s)
const TRAIL_BANDS := [Color(0.3, 0.36, 0.72), Color(0.05, 0.75, 1.0), Color(0.15, 0.9, 0.3),
		Color(1.0, 0.82, 0.05), Color(1.0, 0.42, 0.05), Color(1.0, 0.1, 0.7)]   # energy bands 0 .. 5 (strong: the bean road is white)
const TRAIL_DRIFT_AT := [0.0, 0.3, 0.6, 0.9, 1.35, 1.8]   # drift charge (s) per band: T1 = band 3, T2 = band 5
const TRAIL_SPIN_E := 0.1      # trick energy per half turn of spin in the air (x FLOW_MAX share)
const TRAIL_FLIP_E := 0.2      # ... per whole flip
const KICK_VY_K := 1.35         # off a kicker lip: vertical speed x this (exaggerated)
const KICK_VY_MIN := 1.5        # ... only when leaving upward faster than this (m/s)
const VERT_VY_K := 1.3          # vert air: vertical speed x this (exaggerated)
# RAIL PASS (T 2026-12-08: "I also want grinding to be easier and faster like riders but with trucks
# that don't make you fall off, jumping keeps you in line with the rail tightly"). Riders shape (TE
# decomp `grindrailspeed.cpp`): each rail has a SET ride speed; you ride AT it, you do not slow down.
const GRIND_SNAP := 0.01        # grind magnet = CONTACT (T 2026-12-14: "The magnet needs to be like 0.01 meters and very
								# weak"): the DECK must touch the line (its own half-width across the line, `_deck_reach`) + this.
								# NOT x wk: the rider + deck are not scaled, so a rail's reach is not (2.7 m on the circuit was)
const DECK_HALF := Vector2(0.13, 0.43)   # the deck's half width, half length (m): the visual deck (0.26 x 0.86)
const GRIND_ABOVE := 1.6        # ... and from this far above it (m, NOT x wk: was 4.8 m on the circuit). A catch from ABOVE
								# a line you are OVER is a landing, not a pull across the road: it stays generous
const GRIND_BELOW := 0.3        # ... to this far below it (falling fast)
const GRIND_ALIGN_COS := 0.26   # motion within 75 deg of the line (was 70)
const GRIND_ASSIST_R := 0.01    # air: a line within the deck reach + this (m, NOT x wk) below you nudges you over it
								# (was 1.5 x wk = 4.5 m on the circuit: a 27 m/s sideways yank that overshot into walls)
const GRIND_ASSIST_K := 2.0     # ... this weak (1/s) (was 6). ONLY in an air you POPPED (an ollie / lip pop):
                                # a roll-off near a rail is never pulled on (T 2026-12-14)
const RAIL_SPEED := 20.0        # RAIL SPEED: a grind rides at least this fast (m/s, x sk; the bean: 125 km/h; was 17
								# with cruise 15: rails stay faster than cruise) ...
const RAIL_ACCEL := 16.0        # ... and gets there at this (m/s², x sk): a slow entry is pulled up to it
const GRIND_DASH_K := 1.4      # a GRIND DASH tops out at this x the rail speed (the rail speed is already fast)
const RIDER_TEX := "res://art/skate/rider_cutout.png"   # T's rider, cut out of T's render
const RIDER_CUTOUT := true       # false = the old capsule + visor (used only when RIDER_MODEL is off)
const RIDER_MODEL := true        # T's rider as a 3D model (tools/forma/rider/), else the flat cut-out
const RIDER_MESH := "res://art/skate/rider3d/rider.obj"
const RIDER_MESH_TEX := "res://art/skate/rider3d/rider_tex.png"
const RIDER_RIG := true          # THE RIG: the model on SkateRig (trick poses); false = the static mesh
const POSE_LAND := 0.2           # RIG: back to RIDE this long (s) before a landing
const POSE_HAND_T := 0.25        # RIG: HANDSTAND after this long in a LAUNCH / set-line air with no input
const POSE_LAY_T := 1.0          # RIG: LAY after this long on a grind (grinds take turns: belly LAY, BACK LAY)
const POSE_LOOK := PI * 0.5      # RIG: LOOK SPIN past this much spin
const POSE_FRONT_T := 1.5        # RIG: FRONT after this long (s) on a calm straight (no turn, no drift, no ollie)
const POSE_FRONT_TURN := 0.15     # RIG: ... "no turn" = the stick under this (any more = back to the sideways RIDE)
const POSE_LAND_T := 0.3         # RIG: the LAND absorb lasts this long (s) after a touchdown (T 2026-12-14)
const POSE_LAND_MIN := 0.25      # RIG: ... after an air of at least this long (s): a crest skim does not dip
var rig: SkateRig                # THE RIG (null = the static mesh / cut-out)
var pose_hold := ""              # --skpose=NAME: hold this pose (frames, the contact sheet)
var rig_pose := "ride"           # the pose the board state asks for (tests)
var _air_pose := ""              # this air's trick pose (latched: no flicker between them)
var _land_eta := INF             # RIG: air time left (s), refreshed every few ticks
var _eta_n := 0
const RIDER_H := 1.75            # drawn rider height (m), deck to the top of the hair
const RAIL_LEAN_K := 0.6        # RAIL LEAN (T: "lean visually when on the rails"): the drawn rider + deck lean
const RAIL_LEAN_MAX := 0.7      # ... into a curved rail: atan(v² x curve / g) x K, capped (rad, 40 deg)
const RAIL_LEAN_RATE := 8.0     # ... eased at this (1/s), in and out. VISUAL ONLY: `board`, the pop and the
                                # landing never see it ("your jump isn't affected")
const GRIND_BALANCE := false    # TRUCKS LOCK (T): no balance bail on a rail. true = the old pass-3 balance game
const HOP_SIDE_IN := 0.5        # RAIL HOP: a jump off a rail with the stick past this = jump OFF to that side ...
const HOP_SIDE_V := 4.0         # ... at this sideways speed (m/s, x sk). Else the hop stays IN LINE with the rail
const HOP_SIDE_MARGIN := 2.0    # ... a side exit stops drifting this short of a wall (m) (`_side_room`, `_side_left`)
const HOP_SIDE_MIN := 1.5       # ... and under this much room (m) it is no side exit: the hop stays in line
const HOP_SIDE_LOOK := 12.0     # ... walls are looked for this far (m, x wk)
const HOP_RELOCK := 0.6         # ... and locks back on when the feet come down within this of it (m, x wk)
const VERT_ALIGN_RATE := 8.0    # vert air: the deck turns to the wall below this fast (1/s)
const GRIND_FRICTION := 0.8     # (m/s²)
const GRIND_MIN_SPEED := 0.8    # slower than this = drop off
const GRIND_EXIT_POP := 2.0     # rail end: a small upward pop (m/s)
const GRIND_COOLDOWN := 0.3     # no re-lock this soon after leaving a line (s)
const BAL_K := 1.6              # balance: lean grows by itself (1/s²)
const BAL_WOBBLE := 0.6         # balance: a built-in wobble (1/s²)
const BAL_CTRL := 7.0           # balance: the turn input pushes back (1/s²)
const BAL_SLIDE_K := 1.4        # BOARDSLIDE / FEEBLE: balance this much harder
const BOOST_ACCEL := 30.0       # boost pad push (m/s²)
const FALL_K := 1.2             # gravity multiplier on the way down
const SPIN_RATE := 9.0          # air spin TOP rate (rad/s, after the wind-up) = 515 deg/s
# TRICK WIND-UP (T 2026-12-08: "Tricks need to start slower and get faster"). Each rotation
# (spin, flip) starts at WIND_LO of its top rate and eases up (squared) over WIND_T s of held
# input. Every whole turn in the same air adds WIND_REV to the top rate, up to WIND_CAP.
# Let go or reverse = the wind drops (WIND_DROP s) and the next press starts slow again.
const WIND_LO := 0.3            # start rate (x top)
const WIND_T := 0.7             # time to the top rate (s) (T 2026-12-08: "trick ramp up needs to be slower": was 0.35;
                                # from rest a 180 now takes 0.67 s (was 0.51), a 360 1.02 s, a flip 1.11 s)
const WIND_DROP := 0.15         # wind falls to 0 this fast with no input (s)
const WIND_REV := 0.12          # + top rate per whole turn done in this air
const WIND_CAP := 1.5           # top rate cap (x)
# FLIPS (T 2026-12-07: "i cant front or back flip"): in the air, push (W / stick up) = FRONT FLIP,
# brake (S / stick down) on the way UP = BACK FLIP. Brake on the way DOWN is still FAST FALL.
const FLIP_RATE := 8.0          # flip pitch TOP rate (rad/s, x trick_k): one flip from rest = 0.95 s
const FLIP_IN := 0.7            # stick past this = flip input
const FLIP_VY := 1.0            # a brake press starts a back flip only while vy > -this (x sk); later = FAST FALL
const CARRY_K := 1.0            # FLIP CARRY (T 2026-12-09: "held forward and back buttons dont carry into tricks"):
								# push / brake HELD from the ground starts a flip at FLIP_MIN_AIR if the air left is
								# at least this x one whole flip from rest (wind_time). A short air = no flip (the brake
								# stays a FAST FALL on a flat ollie). Decided ONCE an air; a fresh press always flips.
const FLIP_MIN_AIR := 0.12      # no flip in the first ticks of an air (a curb, a 5 cm drop, a fresh spawn)
const FLIP_SNAP := 0.6          # input let go within this of a whole flip (rad): the deck levels out
const RP_FLIP := 1.5            # rank points per whole flip (a 180 is 0.5)
# SOFT TRICK AUTOCORRECT (T 2026-12-08: "need a soft trick autocorrect"). Only with the stick LET GO
# (spin wind run down / no flip input): a soft, capped pull toward the nearest LANDABLE pose. Inside
# the capture range only (a 90 or a half flip is a real mistake: no help). Help over AC_FREE costs
# the PERFECT grade (the most is CLEAN), so a clean hand still pays.
const AC_SPIN_RANGE := 1.13     # spin: nose OR tail within this of the line (rad, 65 deg) is pulled onto it
                                # (80 saved a 110 deg spin: a real mistake. Landing alone allows 55 deg)
const AC_SPIN_K := 6.0          # ... at this share of the error per second (1/s) ...
const AC_SPIN_MAX := 3.0        # ... capped at this (rad/s, 170 deg/s): soft, not a snap
const AC_FLIP_RANGE := 1.4      # flip: within this of a whole flip (rad, 80 deg; FLIP_SNAP 34 deg levels at full rate)
const AC_FLIP_K := 2.5          # ... levels at this rate outside FLIP_SNAP (1/s)
const AC_FREE := 0.26           # help up to this (rad, 15 deg) is free; more = no PERFECT
const AC_LAND_T := 0.25         # LANDING WINDOW (T 2026-12-09: "there is no auto correct yet": players HOLD the spin
                                # into the ground, so a let-go-only rule never ran): this close to touchdown (s), a
                                # held spin / flip whose pose is already in range STOPS and the pull takes over
const AIR_TURN_DEAD := 0.2      # air spin dead zone: a thumb RESTING on the phone stick (no dead zone there) is a let-go
const AIR_LEVEL_RATE := 4.0     # how fast the deck levels to the ground below in the air (1/s)
const VERT_NY := 0.45           # take off from a wall steeper than this (n.y) = vert air
const VERT_DRIFT := 0.4         # vert air: drift out of the wall (m/s), off the coping
const LAND_UP_COS := 0.64       # cos 50 deg: deck vs ground tolerance
const LAND_YAW_COS := 0.57      # cos 55 deg: nose / tail vs motion tolerance
const WALL_FALL_SPEED := 2.5    # slower than this on an overhang = fall off
const RADIUS := 0.3             # the sphere body (m)
const LIP_KEEP := 0.5           # grounded: outward speed above this survives (m/s); snap then lets go
const FLING_K := 1.0            # convex curve: leave it when v² · curvature > FLING_K · g · n.y
const STICK := 0.1             # grounded: press this into the surface (m/s). Motion exactly along a
                                # face read as "moving away" by float noise, the snap let go = hops
## WALL GLANCE (T's phone video 2026-12-09: a free ollie in a drift turn flew straight, landed nose-first
## against a barricade, and AUTO + the dash pushed it INTO the wall for ~5 s): a hit on a wall in group
## "skate_wall" keeps the part of the motion ALONG the wall, turns the board to it, and pushes it off.
const WALL_KEEP := 0.9          # speed kept on a shallow glance ...
const WALL_KEEP_MIN := 0.55     # ... and on a head-on hit (blended by the hit angle)
const WALL_HIT := 2.0           # into the wall faster than this (m/s, x sk) = a HIT (speed lost); slower = a scrape
const WALL_PUSH := 1.5          # off the wall (m/s, x sk): never pinned
const WALL_NOSE_COS := 0.5      # a board whose nose points into a wall more than this is turned along it
var wall_glances := 0
var fwd_hint := Callable()      # (world pos) -> the course's forward (a track sets it): a head-on wall hit goes THAT way
const SEAM_LOSS := 0.93         # grounded: a tick that keeps less than this share of the speed ...
const SEAM_DIR_COS := 0.9       # ... with no real change of direction = a mesh seam catch (undo it)
const SNAP := 0.35              # floor snap length while grounded (m)
const GROUND_MAX_DEG := 40.0    # grounded: a face more than this off the current normal is not floor
                                # (a lip's vertical back face) = launch. Air: 89 (land on walls).
const COYOTE := 0.12            # late ollie window after rolling off a lip (s)
const BUFFER := 0.12            # early release window before a landing (s)
const AIR_CARVE := 0.7          # air: the turn input bends the line this much (rad/s)
var road_follow := true         # AIR ROAD FOLLOW (2026-12-14): a FREE air on a track bends with the road (fwd_hint)
const AIR_FOLLOW_RATE := 1.3    # rad/s: = the drift turn rate (1.0 left a drift-turn ollie 6.8 m off the line; 1.3: 1.9 m)
const AIR_FOLLOW_MAX := 0.8     # rad (46 deg): a line further off the road than this is the player's own: left alone
var air_carve := false          # false (DEFAULT since T 2026-12-14) = the line is SET in every air (Riders rule): a spin
                                # never bends the line, so a pop lined up with a rail lands on it without a strong magnet. T's phone (2026-12-10):
                                # "the tricks always shoots me to left into the wall there": a held spin bent the line
const PERFECT_DEG := 12.0       # landing error under this = PERFECT
## TRICK CAP (T 2026-12-15: "make normal jumps limited to 1 trick 2 if fully charged, ramps stay as is"):
## a FREE air (an ollie off the road, a roll-off) allows TRICKS_NORMAL tricks, TRICKS_FULL after a full-
## charge pop; one trick = TRICK_UNIT of spin + flip together. Ramps (a lip pop, a launch / set line, a
## vert air) have no cap. The cap stops the INPUT only: the autocorrect can still turn the board to land.
const TRICKS_NORMAL := 1
const TRICKS_FULL := 2
const TRICK_UNIT := TAU          # one trick = one full turn (a 360 spin or one flip)
const CHARGE_FULL_AT := 0.95     # a pop at this charge or more = fully charged
## RAMP CRASH (T 2026-12-15: "If you jump into a ramp you should not bounce up again, you should crash"):
## a free air that comes down on a face that rises AHEAD (steeper than RAMP_CRASH_DEG, the motion into
## it) bails. Set lines, launches and vert airs never do (ramps stay as is).
const RAMP_CRASH_DEG := 15.0     # the park kicker face = 18.4 deg; the steepest circuit road = 11.6 deg
const FACE_CRASH_NY := 0.5      # RAMP CRASH: a face this steep (|normal.y| under this) hit in a free air ...
const FACE_CRASH_V := 4.0        # ... faster than this into it (m/s, x sqrt K) = a crash ...
const FACE_CRASH_TOP := 0.8      # ... if a flat top lies within this (m) above the hit (a lip: not a pipe wall)
const RAMP_AIR_DEG := 14.0       # TRICK CAP: a take-off from a face steeper than this = a ramp air (no cap)
const RAMP_CRASH_INTO := 0.5     # the motion must point into the face this much (cos)
const LIP_EARLY := 0.15         # pass 4: a release on the way up a ramp waits this long for the lip (s)
const LIP_BASE := 0.7           # arc pass: a lip pop = pop x (LIP_BASE + LIP_POP_K x q); late / early pops are smaller
const LIP_POP_K := 0.3          # ... so a dead-on lip pop = x1.0, a sloppy one x0.7
const LIP_PERFECT := 0.05       # timing error under this = PERFECT POP (s; 3 ticks at 60 Hz: 2 was luck)
const RANKS := ["C", "B", "A", "A+", "S", "S+", "X"]
const RANK_AT := [0.0, 1.0, 2.0, 2.6, 3.3, 4.0, 4.8]       # (a flat ollie = B: no speed)     # rank points for each rank
const RANK_SPEED := [0.0, 0.0, 10.0, 11.5, 13.0, 14.5, 16.5]   # minimum exit speed (m/s)
const RANK_FLOW := [0.0, 4.0, 8.0, 12.0, 18.0, 26.0, 40.0]   # FLOW gained
const RP_AIR := 0.5             # rank points per second of air
const RP_HEIGHT := 0.25         # ... per metre of height
const RP_SPIN := 0.5            # ... per 180
const RP_LIP := 1.0             # ... x lip timing quality (0..1)
const RP_PERFECT := 0.5         # ... for a PERFECT landing
const RP_GRIND := 0.06          # pass 5: ... per metre of the grind this air came off (rails pay too)
const RP_SLIDE := 0.5           # ... + this if it was a slide (not a 50-50)
const FLOW_MAX := 100.0
const FLOW_BAIL_KEEP := 0.5     # a bail keeps this share of FLOW (FLOW never drains and a boost never spends it)
const GRIND_FLOW := 8.0         # FLOW per second of grind
const BOOST_COST := 35.0
const BOOST_SPEED := 21.0       # a boost from a slow roll still dashes to at least this (m/s, x sk) ...
const BOOST_ADD := 8.0          # ... and ADDS this to the current speed (m/s, x sk): ADDITIVE BURST (T 2026-12-09: "drift boost speed needs to be additive and feel like a good burst, apply the same change to boost and increase overall base speed")
const BURST_KICK := 0.55        # share of an add given AT ONCE (the burst); the rest pushes (BOOST_DASH) over the boost time
const PAD_T := 0.5               # an ADD speed pad pushes (BOOST_DASH) this long after its burst
const HOOP_ADD := 1.0           # each HOOP of a chain, in order, ADDS this (m/s, x sk) ...
const HOOP_CHAIN_ADD := 5.0     # ... and the WHOLE chain adds this on its last hoop (the LINK burst): a chain = ONE boost
								# (2 + 7 = 2 boosts threw the demo off the dome at 54 m/s)
const HOOP_SIDE := 2.4          # a pass counts within this of the ring's centre line (m, sideways) ...
const HOOP_UP := 1.2            # ... and with the board under the ring's top (centre + r - this)
const BOOST_TIME := 0.7
const BOOST_DASH := 40.0        # dash push (m/s²)
# Riders study (T 2026-12-07: "Look at riders thoroughly"), shapes only, our own numbers:
const CHAIN_WIN := 0.5          # BOOST CHAIN: a boost during a dash or this long after it, at boost speed ...
const CHAIN_MAX := 32.0         # ... adds BOOST_ADD again (it counts as a chain); no boost goes past this (m/s, x sk;
								# was 25: the base speed went up). FLOW pays: 100 FLOW = 2 chains.
const GRIND_DASH_COST := 20.0   # GRIND DASH: BOOST on a rail pushes along the rail; cheaper (rails refill FLOW)
# DRIFT (T 2026-12-08: "add drifting" + "With boost after drift"). SHAPES from the Riders TE decomp
# (driftcap.cpp, initgeardata.cpp, specialflagtweaks.cpp, exhaustTrail.cpp), no code, no values:
# brake + a direction = drift (brake alone = the DASH, as before); the drift turns at its own rate (not
# cut by speed: the carve is) and still bleeds speed; it charges, and a drift held past the charge
# OVERCHARGES (tier 2); let go = the DRIFT BOOST: under the cap = speed SET to the cap (a floor), over
# the cap = the cap's share of the excess ADDED (never a loss); the trail changes colour when charged.
const DRIFT_BRAKE_IN := 0.45    # brake past this ...
const DRIFT_IN := 0.5           # ... + turn past this, on the ground, at speed = DRIFT
const DRIFT_HOLD := 0.25        # the drift holds while the brake stays past this (let go = release)
const DRIFT_BTN_IN := 0.3       # DRIFT BUTTON: the stick past this picks the drift side (the button = the intent)
const BRAKE_DRIFT := true       # the old brake + turn drift still works (false = the button only)
const DRIFT_MIN := 7.0          # m/s (x sk): slower = a brake / DASH, not a drift
const DRIFT_NY := 0.9           # floor only (not up a ramp or a wall)
const DRIFT_RATE := 1.3         # drift turn (rad/s) ...
const DRIFT_STEER := 1.0        # ... + this x the stick INTO the turn (against = wider): 0.3 .. 2.3
                                # (0.3 rad/s at 22 m/s = a 70 m arc: the bean's lobe can be held in ONE drift)
const DRIFT_SLIP := 0.45        # the deck points this far INTO the turn (rad): the slide
const DRIFT_DRAG := 1.2         # speed bled while drifting (m/s², x sk)
const DRIFT_T1 := 0.9           # charge (s) = DRIFT BOOST ...
const DRIFT_T2 := 1.8           # ... overcharge = MAX DRIFT BOOST
const DRIFT_ADD := [0.0, 9.0, 15.0]    # DRIFT BOOST per tier: ADDED to the speed at the release (m/s, x sk), a burst
								# (BURST_KICK at once), up to CHAIN_MAX (T 2026-12-09: "drift boost speed needs to be additive and feel like a good burst, apply the same change to boost and increase overall base speed"; was a floor: SET up to 15.5 / 18)
# T 2026-12-10: "drift boost should be a faster top speed with a sharp short decline": a higher peak (was 6 / 10),
# then once its push ends a SHARP fall back to the release speed (or cruise), over DRIFT_FALL_T s whatever the peak
const DRIFT_FALL_T := 0.5      # the fall takes this long, whatever the peak (its rate = the excess / this)
const DRIFT_BOOST_TIME := 0.35  # the boost pushes (BOOST_DASH) this long: a BOOST in it CHAINS
const SKETCHY_DEG := 32.0       # landing error over this = SKETCHY
const SKETCHY_KEEP := 0.7       # SKETCHY landing keeps this share of the speed
const POP_NO_SNAP := 0.15       # no landing / snap for this long after a take-off (s)
const BAIL_TIME := 1.4          # bail lock-out (s)

# --- input ---
var in_push := 0.0              # -1 brake .. 1 push
var auto_accel := false         # AUTO-ACCELERATE (T 2026-12-08 "auto accellerate"): the board pushes itself up to
                                # AUTO_CRUISE x sk at AUTO_ACCEL; W = pump only; S (brake) stops it. The scene turns it on.
var in_turn := 0.0              # -1 left .. 1 right
var scrub_on := true            # TURN SCRUB on (tests can turn it off)
var scrubbing := false          # a carve is scrubbing speed now (AUTO does not push meanwhile)
var _scrub_t := 0.0             # how long the carve has been over the dead zone
var scrub_lost := 0.0           # speed lost to the scrub, summed (m/s; tests)
var in_jump := false            # held = charge, release = ollie
var wk := 1.0                   # pass 6: the park's world scale (SkatePark.build k); speeds x sk
var sk := 1.0                   # sqrt(wk). Set both with set_world_scale().
var in_drift := false           # DRIFT BUTTON held (T 2026-12-14): + a turn at speed = drift; let go = DRIFT BOOST
var in_boost := false           # press = spend FLOW on a dash (pass 4)
var flow := 0.0                 # 0 .. FLOW_MAX: tricks fill it, it raises the cruise (speed_k) for good; a bail halves it; never spent
var trick_cap := TRICKS_NORMAL  # TRICK CAP: tricks this air allows (a full-charge pop = TRICKS_FULL)
var _ramp_air := false           # TRICK CAP: this air left a ramp lip (a lip pop): no cap
var air_popped := false         # this air came from a pop (an ollie / lip pop): only then do rails pull (T 2026-12-14)
var boost_gauge := 0.0          # 0 .. FLOW_MAX: the BOOST gauge. It fills like FLOW; a boost spends only this
                                # (T 2026-12-10: "make it so boosting doesn't drain flow only boost gauge")
var boost_t := -9.0             # > 0 = dashing; < 0 = seconds since the last dash ended
var boost_cap := 0.0            # this dash pushes speed up to this (m/s)
var _dfall_t := 0.0             # DRIFT BOOST fall-off: time left (s; it starts when the push ends)
var _dfall_floor := 0.0         # ... down to the release speed (m/s)
var _dfall_rate := -1.0         # ... at this rate (m/s²; set when the push ends)
var boost_chain := 0            # BOOST CHAIN count (0 = a plain boost)
var grind_dashed := false       # the last boost was a GRIND DASH
var lip_q := 0.0                # this air's lip pop quality (0 = none, 1 = dead on)
var lip_grade := ""             # PERFECT / GOOD / EARLY / LATE (last lip pop)
var last_rank := ""
var _boost_was := false
var _lip_wait := 0.0
var hang_k := HANG_SLOW         # this air's apex gravity multiplier (set at take-off)
var fast_falling := false
var trick_k := 1.0              # spin + ollie charge speed multiplier (RUSH drove it; RUSH is gone, T 2026-12-10)
var speed_k := 1.0              # TRICK SPEED: the AUTO cruise + pump top speeds x this. FLOW sets it (T 2026-12-10:
								# "Flow increase your base speed as you do tricks boost is a additive boost you use
								# with the button"): x1 .. x1 + FLOW_SPEED_K at a full FLOW; a bail empties FLOW.
const FLOW_SPEED_K := 0.2       # a full FLOW = cruise x1.2
var flow_drives_speed := true   # false: speed_k is set by hand (tests)
var dash_charge := 0.0          # pass 6: 0..1 while the hard brake is held on the ground
var drifting := false
var drift_dir := 0.0            # +1 = a right drift, -1 = left
var drift_t := 0.0
var drift_tier := 0             # 0 = not charged, 1 = charged, 2 = overcharged
var _grind_rp := 0.0             # pass 5: rank points carried from the last grind into the next landing
var _roll_speed := 0.0            # speed along the ground / rail on the last grounded tick
var auto_step := true           # false: the owner calls step() itself

# --- state ---
var board := Basis()
var grounded := false
var n := Vector3.UP
var fakie := false              # (always false with FORWARD_LOCK: the board turns round, never rides backwards)
## FORWARD LOCK (T 2026-12-14): "lock the riders position to forward regardless where the board lands, we can
## create beam stream holes on the front and back and determine that in game lore dictates the board lands either
## way and immediately adjusts". The deck has a beam port at BOTH ends: tail first = the board turns round at once
## (board + the drawn board, no visible spin) and rides on forward. Off = the old fakie.
const FORWARD_LOCK := true
const BEAM_COL := Color(0.35, 0.95, 1.0)     # the beam stream ports (look only)
var charge := 0.0
var vert_air := false
var air_time := 0.0
var air_spin := 0.0             # signed, radians
var air_flip := 0.0             # signed, radians: + = front flip, - = back flip
var autocorrect := true         # SOFT TRICK AUTOCORRECT on (`--skac=0` = off)
var assist := 0.0               # autocorrect help this air (rad, spin + flip)
var set_arc := false            # this air is a LAUNCH arc: the line is set (no air carve), the stick only spins
var on_line := false            # SCRIPTED RAMP LINE: this air follows an authored line (a launch zone's "line")
var _ln := {}                   # the line: p0, p1 (landing, world), hb (bump height), T (s), t, spd, dir
var spin_wind := 0.0            # WIND-UP 0..1 (held time / WIND_T) for the spin
var flip_wind := 0.0            # WIND-UP 0..1 for the flip
var _spin_sgn := 0.0            # the spin direction the wind belongs to
var flipping := false           # a flip started in this air (brake then flips, never fast falls)
var _flip_dir := 0.0            # the flip the held stick drives (0 = none)
var _flip_block := false        # push / brake held from the ground (or a spawn): let go first, unless FLIP CARRY takes it
var _carry_done := false        # FLIP CARRY decided for this air
var air_peak := 0.0
var bail_t := 0.0
var squash := 1.0
var _squash_v := 0.0
var _jump_was := false
var _no_snap := 0.0
var _takeoff_y := 0.0
var _visual: Node3D
var _body_pivot: Node3D
var _vis_basis := Basis()
var turned_round := 0           # FORWARD LOCK count (tests)
var _vis_prev_basis := Basis()
var _prev_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _coyote := 0.0
var _buffer := 0.0
var _catch_t := 0.0
var _catch_lock := 0.0
var _wobble := 0.0
var _shadow: MeshInstance3D
var ground_lock := true         # GROUND LOCK on (a knob; tests switch it per case)
var lock_n := 0                 # ticks the lock held the board down (tests, debug)
var trail_on := true
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_pts: Array = []      # RIDE streak: [pos, side, band, strength] newest first
var _line_pts: Array = []       # AIR hairline: [pos, band] newest first
var _line_last := Vector3.ZERO  # board position at the last hairline point (for LINE_CARRY)
var trail_band := 0             # the energy band (0 .. 5) the trail emits now
var _trail_fade := 0.0          # 0 .. 1: emission fade-in
var last_grade := ""
var pumping := false             # this tick added pump speed (HUD)
var rails: Array = []           # grind lines, WORLD coords: {"name", "kind", "pts": PackedVector3Array}
var pads: Array = []            # boost pads, WORLD coords: {"aabb", "dir", "speed"}
var hoops: Array = []           # HOOP chains, WORLD coords: {"pos" (ring centre), "dir" (through), "r", "chain", "i", "n" (hoops in the chain)}
var _pad_on := {}               # pad index -> true while inside (an ADD pad fires once per entry)
var _hoop_prev := Vector3.INF
var _hoop_chain := -1           # the chain in progress, and the hoops passed in order
var _hoop_link := 0
var crests: Array = []          # CREST zones, WORLD coords: {"aabb", "v_min", "vy_k"}: fast over the top = air
var launchers: Array = []       # LAUNCH zones, WORLD coords: {"aabb", "dir", "vy", "h_min", "h_max", opt. "roll_max", "vy_max", "line"}
## SCRIPTED RAMP LINES (T 2026-12-09: "im pretty sure the ramps in riders are scripted lines, please follow
## this for ramps but free jumps still are in place"). A launch zone with a "line" {"pop": [land, h],
## "roll": [land, h], "dir"} puts a take-off from its ramp on an AUTHORED line: from the lip to a SET
## landing point (world), h m over the higher end, in a time from that height (LINE_T_K). Speed does
## not change the line; the speed is kept for the landing. A pop = the high line, a roll-off (no pop)
## = the low line. Tricks spin and flip on it; the stick never steers it. Free ollies + crests = physics.
const LINE_WARP := 0.3          # the apex slows (a hang): u = s + LINE_WARP sin(2 pi s) / (2 pi)
const LINE_T_K := 1.15          # line time = this x a fall from the apex (up at G, down at G x FALL_K)
const LINE_END := 0.25          # the line ends this far (m) over the landing point: physics lands it
var grinding := false
var grind_kind := ""
var grind_name := ""
var balance := 0.0              # -1 .. 1 (past = bail, only with GRIND_BALANCE); else a style lean
var rail_lean := 0.0            # RAIL LEAN now (rad, + = to the rider's right); visual only
var _lean_axis := Vector3.FORWARD
var _hop_seg := 0               # RAIL HOP: the segment the hop is over (tracked tick to tick)
var _hop_dir := Vector3.ZERO     # RAIL HOP: the rail direction last tick (the board turns with it)
var _side_dir := Vector3.ZERO     # a rail SIDE EXIT: its sideways direction ...
var _side_left := 0.0             # ... and the room left (m): the drift stops at 0 (never into a wall)
var _side_rail := PackedVector3Array()   # a side exit skips this rail (magnet + lock) until the board lands
var rail_hop := false           # RAIL HOP: in the air off a rail, held IN LINE with it (T: "tightly")
var _hop_rail: PackedVector3Array
var balance_v := 0.0
var grind_time := 0.0
var grind_dist := 0.0
var _g_rail: PackedVector3Array
var _g_seg := 0
var _g_s := 0.0                 # distance along the segment
var _g_dir := 1                 # +1 = toward the next point
var _g_speed := 0.0
var _g_yaw := 0.0               # board yaw relative to the line (kept through the grind)
var _g_cd := 0.0
var _sparks: CPUParticles3D
var _spark_mat: StandardMaterial3D
var _vert_nh := Vector3.ZERO    # vert air: the wall's horizontal normal at take-off

func _ready() -> void:
	floor_max_angle = deg_to_rad(89.0)
	floor_stop_on_slope = false
	floor_constant_speed = false
	floor_block_on_wall = false
	max_slides = 6
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = RADIUS
	shape.shape = sph
	add_child(shape)
	_build_visual()
	_takeoff_y = global_position.y
	air_peak = _takeoff_y

func _physics_process(dt: float) -> void:
	if auto_step:
		step(dt)

## Face a horizontal direction and stand still (reset / test setup).
func place(pos: Vector3, facing: Vector3, speed := 0.0) -> void:
	global_position = pos
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	board = Basis.looking_at(f, Vector3.UP)
	_vis_basis = board
	velocity = f * speed
	n = Vector3.UP
	grounded = false
	vert_air = false
	bail_t = 0.0
	charge = 0.0
	air_time = 0.0
	air_spin = 0.0
	air_flip = 0.0
	assist = 0.0
	spin_wind = 0.0
	flip_wind = 0.0
	_spin_sgn = 0.0
	set_arc = false
	on_line = false
	flipping = false
	_flip_dir = 0.0
	_flip_block = true                      # a stick held at a spawn never flips ...
	_carry_done = true                      # ... and never CARRIES (the CI spawn-drop front flip)
	_trail_pts.clear()
	_line_pts.clear()
	_no_snap = 0.0
	_takeoff_y = pos.y
	air_peak = pos.y
	_coyote = 0.0
	_buffer = 0.0
	_wobble = 0.0
	_lip_wait = 0.0
	lip_q = 0.0
	boost_t = -9.0
	dash_charge = 0.0
	_drift_cancel()
	_hoop_prev = Vector3.INF
	_hoop_chain = -1
	_hoop_link = 0
	_pad_on.clear()
	_grind_rp = 0.0
	grinding = false
	rail_hop = false
	_side_rail = PackedVector3Array()
	rail_lean = 0.0
	balance = 0.0
	balance_v = 0.0
	_g_cd = 0.0
	_prev_pos = pos
	_cur_pos = pos
	_vis_prev_basis = board
	if _body_pivot:
		_body_pivot.basis = Basis()

## Start ON a ramp wall (a drop-in spot): grounded, deck on the wall, nose down the slope.
func place_on_wall(pos: Vector3, wall_n: Vector3, nose_down: Vector3) -> void:
	place(pos, Vector3.FORWARD)
	board = Basis.looking_at(nose_down, wall_n)
	_vis_basis = board
	_vis_prev_basis = board
	n = wall_n
	grounded = true

## Pass 6: ride a park built at scale k. Speeds (caps, pops, thresholds) x sqrt(k), distances (grind
## snaps) x k, gravity and accelerations unchanged = every arc keeps its shape, k x bigger.
## Human timing (coyote, lip window, charge, spin rate) does NOT scale: you get more spin per air.
func set_world_scale(k: float) -> void:
	wk = k
	sk = sqrt(k)

func speed() -> float:
	return _g_speed if grinding else velocity.length()

## TRICK SPEED from FLOW: x1 empty .. x1 + FLOW_SPEED_K full.
static func flow_speed(f: float) -> float:
	return 1.0 + FLOW_SPEED_K * clampf(f / FLOW_MAX, 0.0, 1.0)

func step(dt: float) -> void:
	if flow_drives_speed:
		speed_k = flow_speed(flow)
	_prev_pos = global_position
	_hoop_check()
	_vis_prev_basis = _vis_basis
	_g_cd -= dt
	boost_t -= dt
	fast_falling = false
	var cost := GRIND_DASH_COST if grinding else BOOST_COST
	if in_boost and not _boost_was and bail_t <= 0.0 and boost_gauge >= cost and (grounded or grinding):
		boost_gauge -= cost
		_dfall_t = 0.0                            # a boost on a drift boost: no fall-off
		var spd := speed()
		boost_chain = boost_chain + 1 if boost_t > -CHAIN_WIN and spd >= BOOST_SPEED * sk * 0.95 else 0   # BOOST CHAIN
		boost_cap = clampf(maxf(spd + BOOST_ADD * sk, BOOST_SPEED * sk), 0.0, CHAIN_MAX * sk)   # ADDITIVE
		var kick := clampf(BOOST_ADD * sk * BURST_KICK, 0.0, maxf(0.0, boost_cap - spd))   # the BURST: part at once
		if grinding:
			_g_speed += kick
		elif grounded:
			var kd := velocity.normalized() if velocity.length() > 0.5 else -board.z
			velocity += kd * kick
		grind_dashed = grinding
		boost_t = BOOST_TIME
		boosted.emit()
	_boost_was = in_boost
	if bail_t > 0.0:
		_bail_step(dt)
	elif grinding:
		_grind(dt)
	else:
		if grounded:
			_ground(dt)
		else:
			_air(dt)
			if on_line and not grounded and not grinding:
				_line_tick(dt)
		if not grinding and not on_line:          # a lock in _air already placed us on the line; a LINE placed us
			_move(dt)
	_spring(dt)
	_cur_pos = global_position
	_tick_visual(dt)

## Where the skater is drawn this frame: between the last two physics ticks.
func render_pos() -> Vector3:
	return _prev_pos.lerp(_cur_pos, Engine.get_physics_interpolation_fraction())

func _process(_dt: float) -> void:
	if _visual == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var p := render_pos()
	_visual.global_transform = Transform3D(_vis_prev_basis.slerp(_vis_basis, f).orthonormalized(), p)
	_place_shadow(p)
	_trail_draw(p)

# ------------------------------------------------------------------ ground
func _ground(dt: float) -> void:
	var v := velocity
	var g := Vector3.DOWN * G
	v += (g - n * g.dot(n)) * dt                 # gravity along the slope
	var vn := v.dot(n)                            # stay on the surface, but a clear outward
	if vn < LIP_KEEP * sk:                             # part (rounding a lip: the sphere's contact
		v -= n * (vn + STICK)                     # normal tilts flat) is kept = the launch
	var spd := v.length()
	var want_drift := (in_drift and absf(in_turn) >= DRIFT_BTN_IN) \
			or (BRAKE_DRIFT and in_push <= -DRIFT_BRAKE_IN and absf(in_turn) >= DRIFT_IN)
	if not drifting and want_drift and spd >= DRIFT_MIN * sk \
			and n.y > DRIFT_NY and not fakie and bail_t <= 0.0:
		drifting = true
		drift_dir = signf(in_turn)
		drift_t = 0.0
		drift_tier = 0
		dash_charge = 0.0
	var roll_dir: Vector3
	if drifting:
		v = _drift(v, dt)
		roll_dir = v.normalized() if v.length() > 0.5 else -board.z
	else:
		scrubbing = false
		if in_turn == 0.0:
			_scrub_t = 0.0
		if in_turn != 0.0:
			var k := TURN_RATE * lerpf(1.0, TURN_FAST_K, clampf(spd / (PUMP_MAX * sk), 0.0, 1.0))
			board = board.rotated(n, -in_turn * k * dt).orthonormalized()
			var lose := scrub(absf(in_turn) * k, spd, sk) * dt if scrub_on else 0.0
			_scrub_t = _scrub_t + dt if lose > 0.0 else 0.0
			if _scrub_t < SCRUB_HOLD:
				lose = 0.0
			if lose > 0.0:                            # TURN SCRUB: a hard carve at speed costs speed
				v *= 1.0 - lose / spd
				scrub_lost += lose
				spd -= lose
				scrubbing = true
		board = _align(board, n, 1.0)
		var nose := -board.z
		if FORWARD_LOCK and spd > 0.05 and v.dot(nose) < 0.0:
			_turn_round(n)                            # FORWARD LOCK: the tail is leading = turn round at once
			nose = -board.z
		if spd > 0.05:                                # grip: motion follows the nose (or tail)
			fakie = v.dot(nose) < 0.0
			var dir := -nose if fakie else nose
			v = v.lerp(dir * spd, minf(1.0, GRIP * dt))
			if v.length() > 0.001:
				v = v.normalized() * spd
		roll_dir = v.normalized() if spd > 0.5 else (-nose if fakie else nose)
		pumping = false
		if auto_accel and in_push > -0.1 and bail_t <= 0.0 and n.y > AUTO_NY and not scrubbing:   # AUTO: the push tiers, on any floor
			var cruise := AUTO_CRUISE * sk * speed_k
			if spd < cruise:
				v += roll_dir * minf(AUTO_ACCEL * dt, cruise - spd)
		if in_push > 0.0:
			if n.y > 0.995 and not auto_accel:        # flat: push (not while rolling up into a ramp)
				var pa := push_accel(spd, sk)
				if pa > 0.0 and absf(v.y) < 0.3:
					v += roll_dir * pa * in_push * dt
			elif spd < PUMP_MAX * sk * speed_k and v.y < PUMP_MIN_VY * sk:   # slope, on the way down: pump
				v += roll_dir * PUMP_ACCEL * in_push * dt
				pumping = true
		var hard_brake := in_push <= -FAST_FALL_IN
		if hard_brake:                                # pass 6: charge the DASH while braking
			dash_charge = minf(1.0, dash_charge + dt / DASH_TIME)
		elif dash_charge > 0.0:
			if dash_charge >= DASH_MIN:
				var dd := -nose if fakie else nose
				var want := lerpf(DASH_LO, DASH_HI, dash_charge) * sk
				if v.dot(dd) < want:
					v = dd * want
				squash = 1.25
				dashed.emit(dash_charge)
			dash_charge = 0.0
		if in_push < 0.0:
			spd = v.length()
			v = v.normalized() * maxf(0.0, spd - BRAKE * -in_push * dt) if spd > 0.0 else v
	spd = v.length()
	if spd > 0.0:
		v = v.normalized() * maxf(0.0, spd - (ROLL_DRAG + AIR_DRAG / wk * spd * spd) * dt)
	if boost_t > 0.0:
		if v.dot(roll_dir) < boost_cap:           # FLOW dash (a chain raises the cap)
			v += roll_dir * BOOST_DASH * dt
	elif _dfall_t > 0.0:                          # the DRIFT BOOST's sharp short fall-off (after its push)
		var fs := v.length()
		if _dfall_rate < 0.0:
			_dfall_rate = maxf(0.0, fs - _dfall_floor) / DRIFT_FALL_T
		_dfall_t -= dt
		if fs > _dfall_floor:
			v = v / fs * maxf(_dfall_floor, fs - _dfall_rate * dt)
	for pi in pads.size():                        # boost pads
		var pad: Dictionary = pads[pi]
		if (pad.aabb as AABB).has_point(global_position):
			if pad.get("add", 0.0) > 0.0:             # an ADD pad (THE CIRCUIT): one burst per entry
				if not _pad_on.has(pi):
					_pad_on[pi] = true
					var pspd := v.length()
					var pk := _burst(pspd, pad.add, PAD_T)
					v += (v / pspd if pspd > 0.5 else -board.z) * pk
					pad_hit.emit()
				continue
			var pd: Vector3 = pad.dir
			if v.dot(pd) < pad.speed:
				v += pd * BOOST_ACCEL * dt
		else:
			_pad_on.erase(pi)
	velocity = v
	_roll_speed = v.length()
	if in_jump:
		charge = minf(1.0, charge + dt * trick_k / CHARGE_TIME)
	if _lip_wait > 0.0:                           # an early lip release: no lip came in time
		_lip_wait -= dt
		if _lip_wait <= 0.0 or velocity.y <= 0.0:
			_lip_wait = 0.0
			_ollie()
	elif _jump_was and not in_jump:
		if n.y < 0.995 and n.y > VERT_NY and velocity.y > 0.5:
			_lip_wait = LIP_EARLY                 # rolling up a ramp: wait for the lip
		else:
			_ollie()
	elif n.y < 0.0 and velocity.length() < WALL_FALL_SPEED * sk:
		_take_off()                               # stalled on an overhang: fall off
	_jump_was = in_jump

## DRIFT tick (ground): turn the motion at the drift rate, the deck slid INTO the turn, bleed speed,
## charge. The brake let go = the end (a charged drift = the DRIFT BOOST).
func _drift(v: Vector3, dt: float) -> Vector3:
	var spd := v.length()
	var held := in_drift or (BRAKE_DRIFT and in_push <= -DRIFT_HOLD)
	if not held or spd < DRIFT_MIN * sk * 0.6 or n.y < DRIFT_NY:
		var dkick := _drift_end(spd, not held)
		if dkick > 0.0 and spd > 0.05:
			v = v.normalized() * (spd + dkick)      # the DRIFT BOOST burst
		board = _facing(v.normalized() if spd > 0.05 else -board.z, n)
		return v
	drift_t += dt
	var tier := 2 if drift_t >= DRIFT_T2 else (1 if drift_t >= DRIFT_T1 else 0)
	if tier > drift_tier:
		drift_tier = tier
		drift_charged.emit(tier)
	var rate := DRIFT_RATE + DRIFT_STEER * clampf(in_turn * drift_dir, -1.0, 1.0)
	v = v.rotated(n, -drift_dir * rate * dt)
	v = v.normalized() * maxf(0.0, spd - DRIFT_DRAG * sk * dt)
	board = _facing(v.normalized().rotated(n, -drift_dir * DRIFT_SLIP), n)
	return v

## The drift ends. `released` + charged = the DRIFT BOOST: ADDS the tier's speed (a burst now + a push).
## Returns the burst (m/s) the caller adds at once.
func _drift_end(spd: float, released: bool) -> float:
	var tier := drift_tier
	drifting = false
	drift_tier = 0
	if not released or tier == 0:
		return 0.0
	var add: float = DRIFT_ADD[tier] * sk
	boost_cap = minf(spd + add, CHAIN_MAX * sk)
	var kick := clampf(add * BURST_KICK, 0.0, maxf(0.0, boost_cap - spd))
	boost_t = DRIFT_BOOST_TIME
	_dfall_t = DRIFT_FALL_T
	_dfall_rate = -1.0
	_dfall_floor = maxf(spd, AUTO_CRUISE * sk * speed_k if auto_accel else 0.0)   # back to cruise, never under it
	boost_chain = 0
	grind_dashed = false
	drift_boosted.emit(tier)
	return kick

## An ADDITIVE burst from the kit (speed pad, hoop): raises the boost cap by `add` (m/s, absolute) over
## `spd`, never past CHAIN_MAX, and pushes `t` s. Returns the part given AT ONCE (the caller adds it).
func _burst(spd: float, add: float, t: float) -> float:
	var cap := minf(spd + add, CHAIN_MAX * sk)
	boost_cap = maxf(cap, boost_cap) if boost_t > 0.0 else cap
	boost_t = maxf(boost_t, t)
	return clampf(add * BURST_KICK, 0.0, maxf(0.0, boost_cap - spd))

## HOOPS: a pass = the board crossed the ring's plane (forward) inside the ring. In order = a LINK;
## the last hoop of a chain in order = the LINK burst. Out of order or a miss restarts the chain.
func _hoop_check() -> void:
	var p := global_position
	if _hoop_prev == Vector3.INF or hoops.is_empty():
		_hoop_prev = p
		return
	for h in hoops:
		var hd: Vector3 = h.dir
		var hp: Vector3 = h.pos
		var a := (_hoop_prev - hp).dot(hd)
		var b := (p - hp).dot(hd)
		if a < 0.0 and b >= 0.0:
			var x := _hoop_prev.lerp(p, a / (a - b)) - hp
			var side := absf(x.dot(hd.cross(Vector3.UP).normalized()))
			if side < HOOP_SIDE and x.y < float(h.r) - HOOP_UP and x.y > -float(h.r) - 1.0:
				if int(h.i) == 0 or int(h.chain) != _hoop_chain or int(h.i) != _hoop_link:
					_hoop_chain = int(h.chain)
					_hoop_link = 0
				if int(h.i) == _hoop_link:
					_hoop_link += 1
				var done: bool = _hoop_link == int(h.n)
				var add := (HOOP_ADD + (HOOP_CHAIN_ADD if done else 0.0)) * sk
				var spd := velocity.length()
				var k := _burst(spd, add, PAD_T if not done else BOOST_TIME)
				if grinding:
					_g_speed += k
				else:
					velocity += (velocity / spd if spd > 0.5 else -board.z) * k
				hoop_passed.emit(_hoop_chain, _hoop_link, done)
				if done:
					_hoop_chain = -1
					_hoop_link = 0
	_hoop_prev = p

## A drift stops with no boost (take-off, rail, bail, spawn).
func _drift_cancel() -> void:
	drifting = false
	drift_tier = 0
	drift_t = 0.0

## A basis whose nose (-z) points along `fwd`, up = `up`.
static func _facing(fwd: Vector3, up: Vector3) -> Basis:
	var x := up.cross(-fwd).normalized()
	if x.length_squared() < 0.5:
		return Basis.IDENTITY
	return Basis(x, up, x.cross(up)).orthonormalized()

func _ollie(late := false) -> void:
	var pop := lerpf(OLLIE_MIN, OLLIE_MAX, charge) * sk
	if late:
		velocity.y = maxf(velocity.y, 0.0)        # a late pop starts from level, not from the drop
	velocity += (n + Vector3.UP).normalized() * pop   # pop off the deck, a little toward the sky
	var full := charge >= CHARGE_FULL_AT
	charge = 0.0
	squash = 1.35
	_coyote = 0.0
	_buffer = 0.0
	_lip_wait = 0.0
	_take_off()
	trick_cap = TRICKS_FULL if full else TRICKS_NORMAL
	_launch()
	air_popped = true
	popped.emit(late)

## Pass 4: a pop AT the lip, already in the air. err = seconds off the lip moment, window = the
## size of that side's window. Straight up (the lip already set the line), x (1 + LIP_POP_K x q).
func _lip_pop(err: float, window: float, late: bool) -> void:
	var q := clampf(1.0 - maxf(0.0, err - LIP_PERFECT) / (window - LIP_PERFECT), 0.0, 1.0)
	var pop := lerpf(OLLIE_MIN, OLLIE_MAX, charge) * sk
	velocity.y = maxf(velocity.y, 0.0) + pop * (LIP_BASE + LIP_POP_K * q)
	lip_q = q
	if err < LIP_PERFECT:
		lip_grade = "PERFECT"
	elif q >= 0.5:
		lip_grade = "GOOD"
	else:
		lip_grade = "LATE" if late else "EARLY"
	charge = 0.0
	squash = 1.35
	_coyote = 0.0
	_buffer = 0.0
	_lip_wait = 0.0
	_no_snap = POP_NO_SNAP
	air_popped = true
	_ramp_air = true                              # a ramp air: no trick cap
	popped.emit(late)
	lip_popped.emit(lip_grade, q)
	_launch()                                     # after the grade popup: LAUNCH! shows over it

## A pop inside a LAUNCH zone (T 2026-12-07: "Higher and wider more exaggerated", "a big gap"):
## the zone sets the arc. Up = at least vy, along = the zone's dir at h_min..h_max. The SAME big
## arc at any speed: a designed gap (an arcade launcher), not a speed-dependent hop. Apex hang =
## HANG_SLOW: a 4.5 s float (the fast-take-off hang) felt like a wait; this arc is ~3 s.
func _launch() -> void:
	for ln in launchers:
		if (ln.aabb as AABB).has_point(global_position) and in_lane(ln, global_position):
			if ln.has("line"):
				if not (ln.line as Dictionary).has("pop"):
					continue                          # a ROLL-only line (a crest gate): a pop there is a free jump
				_start_line(ln, true)
				launched.emit()
				return
			var d: Vector3 = ln.dir
			var hs := clampf(Vector2(velocity.x, velocity.z).length(), ln.h_min, ln.h_max)
			velocity = d * hs + Vector3.UP * clampf(velocity.y, ln.vy, ln.get("vy_max", INF))   # vy_max: a FIXED arc
			hang_k = HANG_SLOW                    # a launch ARCS (a big snappy arc), it does not float
			set_arc = true                        # Riders shape: a ramp trick's line is set; tricks do not steer it
			launched.emit()
			return

## A FREE air that flies INTO a lined zone (an early pop before THE LEDGE, a pop up a crest's climb) is
## caught onto the zone's POP line: ramps + set changes are scripted, never free (T 2026-12-10). The zone
## counts as a column (an early pop is already metres over its box), only going the zone's way.
func _capture_line() -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	for ln in launchers:
		if not ln.has("line") or not (ln.line as Dictionary).has("pop"):
			continue
		var bx: AABB = ln.aabb
		var p := global_position
		if p.x < bx.position.x or p.x > bx.end.x or p.z < bx.position.z or p.z > bx.end.z:
			continue
		if p.y < bx.position.y - 1.0 or p.y > bx.end.y + 30.0 or hv.dot(ln.line.dir) < hv.length() * 0.7:
			continue
		if not in_lane(ln, p):
			continue
		_start_line(ln, true)
		launched.emit()
		return

## A zone with a "lane" [a, b, half width] (a RAIL ENTRY) counts only inside that strip (its AABB is
## loose on a bend: a pop in the road's middle must never ride onto a rail 5 m away).
static func in_lane(ln: Dictionary, p: Vector3) -> bool:
	if not ln.has("lane"):
		return true
	var a: Vector3 = ln.lane[0]
	var b: Vector3 = ln.lane[1]
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (ap - ab * t).length() <= float(ln.lane[2])

## SCRIPTED LINE start: from here to the zone's landing point (pop = the high line, roll = the low one).
func _start_line(ln: Dictionary, pop: bool) -> void:
	var L: Dictionary = ln.line
	var spec: Array = L.pop if pop else L.roll
	var d: Vector3 = L.dir
	var right := d.cross(Vector3.UP).normalized()
	var p0 := global_position
	var side := clampf((p0 - (L.centre as Vector3)).dot(right), -L.get("side_max", 3.0), L.get("side_max", 3.0))
	var p1: Vector3 = (spec[0] as Vector3) + right * side + Vector3.UP * (RADIUS + LINE_END)
	var h: float = spec[1] * (1.0 + 0.15 * lip_q if pop else 1.0)
	var lt := line_shape(p0, p1, h, sk)
	var spd_out := maxf(speed(), Vector2(p1.x - p0.x, p1.z - p0.z).length() / lt.y)
	if L.get("keep_speed", false):              # a CREST line keeps the entry speed (a set 2 s float slowed 48 m/s to 35)
		lt.y = minf(lt.y, Vector2(p1.x - p0.x, p1.z - p0.z).length() / maxf(speed(), 1.0))
		spd_out = sqrt(speed() * speed() + 2.0 * G * maxf(p0.y - p1.y, 0.0))   # + the drop it flew over (the hill's speed)
	_ln = {"p0": p0, "p1": p1, "hb": lt.x, "T": lt.y, "t": 0.0, "spd": spd_out, "dir": d,
			"warp": 0.0 if L.get("keep_speed", false) else LINE_WARP}   # a crest hop: no apex hang (it dipped 48 m/s to 34 at the top)
	on_line = true
	set_arc = true
	hang_k = HANG_SLOW

## A line's shape: x = the bump height hb (y(u) = lerp(y0, y1, u) + 4 hb u (1 - u)) that peaks h m over the
## higher end; y = its time (s). Static: tests + the course builder check lines with it.
static func line_shape(p0: Vector3, p1: Vector3, h: float, s := 1.0) -> Vector2:
	var a := p1.y - p0.y
	var h0 := maxf(a, 0.0) + h                    # the apex over p0
	var hb := ((16.0 * h0 - 8.0 * a) + sqrt(maxf(0.0, pow(8.0 * a - 16.0 * h0, 2.0) - 64.0 * a * a))) / 32.0
	var t_up := sqrt(2.0 * h0 / G)
	var t_dn := sqrt(2.0 * maxf(h0 - a, 0.1) / (G * FALL_K))
	return Vector2(hb, (t_up + t_dn) * LINE_T_K)

## A point on the line at time fraction sf (0..1), with the apex WARP.
static func line_at(p0: Vector3, p1: Vector3, hb: float, sf: float, warp := LINE_WARP) -> Vector3:
	var u := clampf(sf + warp * sin(TAU * sf) / TAU, 0.0, 1.0)
	var q := p0.lerp(p1, u)
	q.y += 4.0 * hb * u * (1.0 - u)
	return q

## The time left on the line (s), or -1 off a line (the camera + autocorrect read it).
func line_left() -> float:
	return maxf(0.0, _ln.T - _ln.t) if on_line else -1.0

## One tick on the line: aim the velocity at the next line point (move_and_slide moves there). At the
## end: off the line, falling at the landing with the KEPT speed along the landing road.
func _line_tick(dt: float) -> void:
	_ln.t += dt
	var sf: float = _ln.t / _ln.T
	if sf >= 1.0:
		on_line = false
		_no_snap = 0.0                            # the line's end = landing allowed now (the pop's no-land window ticks
		                                          # only in _move(): it outlived the line and a downslope landing skimmed)
		var e0: Vector3 = line_at(_ln.p0, _ln.p1, _ln.hb, 0.98, _ln.warp)
		var vy: float = (_ln.p1.y - e0.y) / (0.02 * _ln.T)
		var dh: Vector3 = _ln.dir
		velocity = dh * _ln.spd + Vector3.UP * minf(vy, -2.0)
		return
	var q: Vector3 = line_at(_ln.p0, _ln.p1, _ln.hb, sf, _ln.warp)
	velocity = (q - global_position) / dt         # (the camera, the trail and the tricks read it)
	global_position = q                           # SCRIPTED: placed on the line, never pushed off it

## Arc pass: the apex hang for a take-off speed (our own curve: a straight blend).
static func hang_for(spd: float, s := 1.0) -> float:
	return lerpf(HANG_SLOW, HANG_FAST, clampf(spd / (FLOAT_SPEED * s), 0.0, 1.0))

## Pass 4: the push curve (three tiers). 0 = at or past PUSH_MAX.
static func push_accel(spd: float, s := 1.0) -> float:
	for t in PUSH_TIERS:
		if spd < (t as Vector2).x * s:
			return (t as Vector2).y
	return 0.0

## Pass 4: rank index (0 = C .. 6 = X) from the landing info.
static func rank_of(info: Dictionary, kk := 1.0) -> int:
	if info.grade == "SKETCHY":
		return 0
	var pts: float = info.air * RP_AIR / sqrt(kk) + maxf(info.height, 0.0) * RP_HEIGHT / kk + int(info.spin / 180) * RP_SPIN \
		+ info.get("lip", 0.0) * RP_LIP + (RP_PERFECT if info.grade == "PERFECT" else 0.0) \
		+ info.get("grind", 0.0) + absi(info.get("flip", 0)) * RP_FLIP
	var r := 0
	for i in RANKS.size():
		if pts >= RANK_AT[i]:
			r = i
	return r

func _take_off() -> void:
	grounded = false
	_side_left = 0.0                              # (a rail side exit sets it right after this)
	air_popped = false                            # a pop sets it again right after this
	dash_charge = 0.0
	_drift_cancel()
	_no_snap = POP_NO_SNAP
	air_time = 0.0
	air_spin = 0.0
	air_flip = 0.0
	trick_cap = TRICKS_NORMAL
	_ramp_air = grounded_n_y() < cos(deg_to_rad(RAMP_AIR_DEG))   # left a ramp face: no cap
	spin_wind = 0.0
	flip_wind = 0.0
	_spin_sgn = 0.0
	set_arc = false
	on_line = false
	flipping = false
	_flip_dir = 0.0
	_flip_block = absf(in_push) >= FLIP_IN
	_carry_done = false
	lip_q = 0.0
	_takeoff_y = global_position.y
	air_peak = _takeoff_y
	vert_air = n.y < VERT_NY and velocity.y > 0.0
	hang_k = hang_for(_roll_speed, sk)              # the ROLLING speed before take-off (not the pop,
                                              # not only the horizontal part: steep kickers count)
	if vert_air:                                  # straight up, so you come back down the wall
		var nh := Vector3(n.x, 0.0, n.z).normalized()
		velocity -= nh * velocity.dot(nh)
		velocity += nh * VERT_DRIFT * sk
		velocity.y *= VERT_VY_K
		_vert_nh = nh
	took_off.emit(vert_air)

## Off a lip without an ollie (a kicker, a fling): the exaggerated launch.
func _kick() -> void:
	if not vert_air and velocity.y > KICK_VY_MIN * sk:
		velocity.y *= KICK_VY_K
	for ln in launchers:                          # SCRIPTED LINE: a roll-off a lined ramp = its LOW line
		if ln.has("line") and (ln.line as Dictionary).has("roll") and (ln.aabb as AABB).has_point(global_position):
			_start_line(ln, false)
			return
	for ln in launchers:                          # ROLL CAP: a NO-POP roll-off a launch zone's kicker keeps the
		if ln.has("roll_max") and (ln.aabb as AABB).has_point(global_position) and velocity.length() > ln.roll_max:
			velocity *= ln.roll_max / velocity.length()   # arc it was tuned for at any cruise (a pop sets the launch arc)

# ------------------------------------------------------------------ air
## WIND-UP: held input fills the wind over WIND_T; no input drains it over WIND_DROP.
## TURN SCRUB: speed lost per second (m/s²) for a carve rate w (rad/s) at speed spd. 0 inside the
## dead zone or under SCRUB_MIN_V x sk.
static func scrub(w: float, spd: float, s: float) -> float:
	if w <= SCRUB_DEAD or spd < SCRUB_MIN_V * s:
		return 0.0
	return spd * SCRUB_K * (w - SCRUB_DEAD)

static func wind_step(w: float, held: bool, dt: float) -> float:
	if held:
		return minf(1.0, w + dt / WIND_T)
	return maxf(0.0, w - dt / WIND_DROP)

## WIND-UP rate (x top): slow start, squared ease, + WIND_REV per whole turn already done.
static func wind_rate(w: float, done: float) -> float:
	var top := minf(WIND_CAP, 1.0 + WIND_REV * floorf(absf(done) / TAU))
	return (WIND_LO + (1.0 - WIND_LO) * w * w) * top

## Time (s) to turn `angle` rad from rest at full input with the wind-up (tests, demos).
static func wind_time(angle: float, rate: float) -> float:
	var w := 0.0
	var done := 0.0
	var t := 0.0
	var h := 1.0 / 240.0
	while done < absf(angle) and t < 10.0:
		w = wind_step(w, true, h)
		done += rate * wind_rate(w, done) * h
		t += h
	return t

## SOFT AUTOCORRECT, spin: turn the nose (or the tail: fakie) toward the line of motion, if it is
## within AC_SPIN_RANGE; a share of the error a second, capped. The turn counts as spin.
func _ac_spin(dt: float) -> void:
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	var nose := -board.z
	nose.y = 0.0
	if vh.length() < 1.5 or nose.length() < 0.1:
		return
	var e := ac_spin_err(nose, vh)
	if absf(e) < 0.001 or absf(e) > AC_SPIN_RANGE:
		return
	var step := signf(e) * minf(absf(e) * minf(1.0, AC_SPIN_K * dt), AC_SPIN_MAX * dt)
	board = board.rotated(Vector3.UP, step).orthonormalized()
	air_spin += step
	assist += absf(step)

## Signed yaw (rad, about UP) from the nose to the nearest of nose / tail on the line `vh`: -PI/2 .. PI/2.
static func ac_spin_err(nose: Vector3, vh: Vector3) -> float:
	var e := Vector3(nose.x, 0.0, nose.z).signed_angle_to(Vector3(vh.x, 0.0, vh.z), Vector3.UP)
	if absf(e) > PI * 0.5:
		e -= signf(e) * PI                        # the tail is nearer: land fakie
	return e

## AIR ROAD FOLLOW: turn the free air's line (and the deck with it, so the spin count holds) toward the
## course way, at most AIR_FOLLOW_RATE. T's phone: a drift-turn ollie flew straight, off the bend, into a wall.
func _road_follow(dt: float) -> void:
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 1.0:
		return
	var f: Vector3 = fwd_hint.call(global_position)
	f.y = 0.0
	if f.length() < 0.1:
		return
	var ang := h.signed_angle_to(f, Vector3.UP)
	if absf(ang) > AIR_FOLLOW_MAX:
		return
	var c := clampf(ang, -AIR_FOLLOW_RATE * dt, AIR_FOLLOW_RATE * dt)
	h = h.rotated(Vector3.UP, c)
	velocity = Vector3(h.x, velocity.y, h.z)
	board = board.rotated(Vector3.UP, c).orthonormalized()

func _air(dt: float) -> void:
	air_time += dt
	if _side_left > 0.0:                          # a rail SIDE EXIT: drift sideways only as far as the room
		_side_left -= maxf(velocity.dot(_side_dir), 0.0) * dt
		if _side_left <= 0.0:
			velocity -= _side_dir * maxf(velocity.dot(_side_dir), 0.0)
	var vy := velocity.y
	var k := 1.0
	if absf(vy) < HANG_BAND * sk:
		k = hang_k
	elif vy < 0.0:
		k = FALL_K
	if not on_line:
		velocity.y -= G * k * dt
		if not set_arc and not vert_air and not rail_hop and air_time > 0.05:
			_capture_line()
	var raw := 0.0
	if in_push >= FLIP_IN:
		raw = 1.0
	elif in_push <= -FLIP_IN:
		raw = -1.0
	if raw == 0.0:
		_flip_dir = 0.0
		_flip_block = false
	elif _flip_block and not _carry_done and air_time >= FLIP_MIN_AIR:   # FLIP CARRY: a held input, once
		_carry_done = true
		if (raw > 0.0 or velocity.y > -FLIP_VY * sk) and (line_left() if on_line else air_left(_ground_h(), velocity.y, hang_k, sk)) >= wind_time(TAU, FLIP_RATE * trick_k) * CARRY_K:
			_flip_dir = raw
			_flip_block = false
	elif _flip_dir == 0.0 and not _flip_block and air_time >= FLIP_MIN_AIR and (raw > 0.0 or flipping or velocity.y > -FLIP_VY * sk):
		_flip_dir = raw                           # a FRESH press in the air starts (or goes on with) a flip
	var flip_in := _flip_dir if raw == _flip_dir else 0.0
	var trick_air := absf(air_spin) > 0.05 or flipping
	var land_soon := false                        # AUTOCORRECT landing window
	if autocorrect and trick_air and not vert_air:
		land_soon = (line_left() if on_line else time_to_ground(_ground_h(), velocity.y)) < AC_LAND_T
	var f_err0 := absf(air_flip - roundf(air_flip / TAU) * TAU)
	if land_soon and flip_in != 0.0 and f_err0 < AC_FLIP_RANGE:
		flip_in = 0.0                             # a held flip that can land: stop it, the deck levels below
	var st := 0.0 if absf(in_turn) < AIR_TURN_DEAD else in_turn
	if land_soon and st != 0.0 and board.y.y > 0.3:
		var lnose := -board.z
		var lvh := Vector3(velocity.x, 0.0, velocity.z)
		if lvh.length() > 1.5 and absf(ac_spin_err(lnose, lvh)) < AC_SPIN_RANGE:
			st = 0.0                              # a held spin that can land: stop it, the pull lands it
	if capped():
		flip_in = 0.0                             # TRICK CAP: no new flip / spin input past the cap
		st = 0.0
	flip_wind = wind_step(flip_wind, flip_in != 0.0, dt)
	if flip_in != 0.0:
		flipping = true
		var fa := flip_in * FLIP_RATE * trick_k * wind_rate(flip_wind, air_flip) * dt
		board = board.rotated(board.x.normalized(), -fa).orthonormalized()   # -x turn = nose down
		air_flip += fa
	fast_falling = in_push <= -FAST_FALL_IN and not vert_air and not flipping and not (_flip_block and not _carry_done)   # hard brake on the way down (not while FLIP CARRY decides)
	if on_line:
		fast_falling = false                      # a scripted line: no fast fall, no drag
	if fast_falling:
		velocity.y -= FAST_FALL * dt
	if not on_line:
		velocity -= velocity * velocity.length() * AIR_DRAG / wk * dt
	var sgn := signf(st)
	if sgn != 0.0 and sgn != _spin_sgn:           # a fresh press, or a reverse: start slow again
		spin_wind = 0.0
		_spin_sgn = sgn
	spin_wind = wind_step(spin_wind, sgn != 0.0, dt)
	if spin_wind == 0.0 and sgn == 0.0:
		_spin_sgn = 0.0
	if st != 0.0:
		var a := -st * SPIN_RATE * trick_k * wind_rate(spin_wind, air_spin) * dt
		board = board.rotated(Vector3.UP, a).orthonormalized()
		air_spin += a
		if air_carve and not vert_air and not set_arc and not rail_hop:   # a little line control (exaggerated). The board
			var c := -st * AIR_CARVE * dt         # turns with the line, so only the SPIN counts
			var h := Vector3(velocity.x, 0.0, velocity.z).rotated(Vector3.UP, c)   # against the landing
			velocity = Vector3(h.x, velocity.y, h.z)
			board = board.rotated(Vector3.UP, c).orthonormalized()
	if road_follow and fwd_hint.is_valid() and not vert_air and not set_arc and not on_line and not rail_hop and _side_left <= 0.0:
		_road_follow(dt)                          # AIR ROAD FOLLOW: the free line bends with the road
	if autocorrect and st == 0.0 and (spin_wind == 0.0 or land_soon) and flip_in == 0.0 and not vert_air and board.y.y > 0.3 and absf(air_spin) > 0.05:   # a TRICK air only
		_ac_spin(dt)                              # SOFT AUTOCORRECT: the spin
	var f_whole := roundf(air_flip / TAU) * TAU
	var f_err := absf(air_flip - f_whole)
	var level := flip_in == 0.0 and f_err < FLIP_SNAP   # mid-flip: no levelling
	var ac_level := autocorrect and flip_in == 0.0 and not level and f_err < AC_FLIP_RANGE and not vert_air
	if not vert_air:
		if level or ac_level:                     # SOFT AUTOCORRECT: a near-whole flip levels out (slower)
			var was_up := board.y
			board = _align(board, _ground_below(), minf(1.0, (AIR_LEVEL_RATE if level else AC_FLIP_K) * dt))
			var turned := was_up.angle_to(board.y)
			air_flip = move_toward(air_flip, f_whole, turned)   # the counter follows the deck
			if ac_level:
				assist += turned
		if rail_hop:
			_hop_hold()
		else:
			_grind_assist(dt)
	elif level:                                   # match the wall you will land on (lower = less steep)
		board = _align(board, _wall_beside(), minf(1.0, VERT_ALIGN_RATE * dt))
	air_peak = maxf(air_peak, global_position.y)
	_coyote -= dt
	_buffer -= dt
	_catch_t -= dt
	_catch_lock -= dt
	if in_jump and not _jump_was and _catch_lock <= 0.0:   # CATCH: arm on the tap
		_catch_t = CATCH_WIN
		_catch_lock = CATCH_LOCK
	if in_jump:
		charge = minf(1.0, charge + dt * trick_k / CHARGE_TIME)   # crouch in the air for the next pop
	elif _jump_was:
		if _coyote > 0.0:
			_lip_pop(COYOTE - _coyote, COYOTE, true)   # late pop off a lip (pass 4: timed)
		else:
			_buffer = BUFFER                      # early release: pop on the landing
	_jump_was = in_jump
	if not vert_air and (_g_cd <= 0.0 or rail_hop) and not grinding:
		_try_lock()

# ------------------------------------------------------------------ grind
## How far the DECK reaches sideways across a line of direction dh (m): a 50-50 = half the deck's width,
## a boardslide (deck across the line) = half its length. The grind magnet is this + GRIND_SNAP: contact.
func _deck_reach(dh: Vector3) -> float:
	var nose := Vector3(-board.z.x, 0.0, -board.z.z)
	if nose.length() < 0.01:
		return DECK_HALF.x
	var c := absf(nose.normalized().dot(dh))
	return DECK_HALF.x * c + DECK_HALF.y * sqrt(maxf(0.0, 1.0 - c * c))

func _try_lock() -> void:
	var feet := global_position - Vector3.UP * RADIUS
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	if vh.length() < 1.5 or velocity.y > 1.0:
		return                                    # too slow, or still rising fast
	var best := INF
	var pick := {}
	for r in rails:
		var pts: PackedVector3Array = r.pts
		if not _side_rail.is_empty() and pts == _side_rail:
			continue
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var ab := b - a
			var t := clampf((feet - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var c := a + ab * t
			var d := feet - c
			var side := Vector3(d.x, 0.0, d.z).length()
			var dh := Vector3(ab.x, 0.0, ab.z).normalized()
			var above := HOP_RELOCK * wk if rail_hop else GRIND_ABOVE
			if side > _deck_reach(dh) + GRIND_SNAP or d.y > above or d.y < -GRIND_BELOW * wk:
				continue
			if absf(vh.normalized().dot(dh)) < GRIND_ALIGN_COS:
				continue
			if side < best:
				best = side
				pick = {"r": r, "i": i, "t": t}
	if pick.is_empty():
		return
	_lock(pick.r, pick.i, pick.t)


func _lock(r: Dictionary, i: int, t: float) -> void:
	_g_rail = r.pts
	_g_seg = i
	var ab := _g_rail[i + 1] - _g_rail[i]
	var d := ab.normalized()
	_g_s = ab.length() * t
	_g_dir = 1 if velocity.dot(d) >= 0.0 else -1
	var travel := d * _g_dir
	_g_speed = maxf(absf(velocity.dot(d)), velocity.length() * 0.8)   # exaggerated: keep most speed
	var nose := -board.z
	nose.y = 0.0
	var th := Vector3(travel.x, 0.0, travel.z).normalized()
	_g_yaw = th.signed_angle_to(nose.normalized(), Vector3.UP) if nose.length() > 0.01 else 0.0
	var a := rad_to_deg(acos(absf(cos(_g_yaw))))  # 0 = along the line, 90 = across
	grind_kind = "50-50" if a < 30.0 else ("BOARDSLIDE" if a > 55.0 else "FEEBLE")
	if r.kind == "ledge":
		grind_kind = {"50-50": "50-50", "FEEBLE": "SMITH", "BOARDSLIDE": "LIPSLIDE"}[grind_kind]
	grind_name = r.name
	grinding = true
	rail_hop = false
	_drift_cancel()
	grind_time = 0.0
	grind_dist = 0.0
	balance = 0.0
	balance_v = 0.0
	vert_air = false
	charge = 0.0
	_place_on_line()
	grind_started.emit(grind_kind, grind_name)

func _line_point() -> Vector3:
	var a := _g_rail[_g_seg]
	var b := _g_rail[_g_seg + 1]
	return a + (b - a).normalized() * _g_s

func _line_travel() -> Vector3:
	return (_g_rail[_g_seg + 1] - _g_rail[_g_seg]).normalized() * _g_dir

func _place_on_line() -> void:
	var travel := _line_travel()
	var up := (Vector3.UP - travel * travel.y).normalized()
	global_position = _line_point() + up * (RADIUS + 0.03)
	velocity = travel * _g_speed
	var th := Vector3(travel.x, 0.0, travel.z).normalized()
	if th.length() < 0.01:
		th = Vector3.FORWARD
	var nose := th.rotated(Vector3.UP, _g_yaw)
	board = _align(Basis.looking_at(nose, Vector3.UP), up, 1.0)

func _grind(dt: float) -> void:
	grind_time += dt
	_roll_speed = _g_speed
	flow = minf(FLOW_MAX, flow + GRIND_FLOW * dt)
	boost_gauge = minf(FLOW_MAX, boost_gauge + GRIND_FLOW * dt)
	var travel := _line_travel()
	_g_speed = rail_speed_step(_g_speed, travel.y, dt, sk)
	var dash_cap := maxf(boost_cap, RAIL_SPEED * sk * GRIND_DASH_K)
	if boost_t > 0.0 and _g_speed < dash_cap:        # GRIND DASH: along the line only, past the rail speed
		_g_speed += BOOST_DASH * dt
	if GRIND_BALANCE:
		var hard := 1.0 if grind_kind == "50-50" else BAL_SLIDE_K
		var wob := sin(grind_time * 3.1) + 0.6 * sin(grind_time * 7.3 + 1.0)
		balance_v += (balance * BAL_K * hard + wob * BAL_WOBBLE * hard - in_turn * BAL_CTRL) * dt
		balance += balance_v * dt
		if absf(balance) > 1.0:
			_end_grind(true)
			var side := board.x * signf(balance)
			_bail(velocity * 0.6 + side * 2.0)
			return
	else:                                         # TRUCKS LOCK: the stick only leans the rider (style)
		balance = lerpf(balance, -in_turn * 0.5, minf(1.0, 8.0 * dt))
		balance_v = 0.0
	if _jump_was and not in_jump:                 # a jump on the line
		var side_in := in_turn
		var hop_pts := _g_rail
		var hop_seg := _g_seg
		_end_grind(false)
		n = Vector3.UP
		_ollie()
		var side_dir := board.x * signf(side_in)
		var room := _side_room(side_dir) if absf(side_in) >= HOP_SIDE_IN else 0.0
		if room >= HOP_SIDE_MIN:                  # stick held: jump OFF that side, at most `room` m sideways (LANDS ON THE ROAD)
			velocity += side_dir * HOP_SIDE_V * sk
			_side_dir = Vector3(side_dir.x, 0.0, side_dir.z).normalized()
			_side_left = room
			_side_rail = hop_pts                  # ... and the magnet must not pull it back on
		else:                                     # RAIL HOP: stay in line, lock back on
			rail_hop = true
			_hop_rail = hop_pts
			_hop_dir = Vector3.ZERO
			_hop_seg = hop_seg
		return
	if in_jump:
		charge = minf(1.0, charge + dt * trick_k / CHARGE_TIME)
	_jump_was = in_jump
	if _g_speed < GRIND_MIN_SPEED * sk:
		_end_grind(false)
		_take_off()
		return
	var step_len := _g_speed * dt
	grind_dist += step_len
	_g_s += step_len * _g_dir
	while true:                                   # carry over kinks / curve points
		var seg_len := _g_rail[_g_seg].distance_to(_g_rail[_g_seg + 1])
		if _g_s > seg_len:
			if _g_dir > 0 and _g_seg + 2 < _g_rail.size():
				_g_s -= seg_len
				_g_seg += 1
				continue
			_exit_end(clampf(_g_s, 0.0, seg_len))
			return
		elif _g_s < 0.0:
			if _g_dir < 0 and _g_seg > 0:
				_g_seg -= 1
				_g_s += _g_rail[_g_seg].distance_to(_g_rail[_g_seg + 1])
				continue
			_exit_end(0.0)
			return
		break
	_place_on_line()
	var lt := _line_travel()                      # RAIL LEAN: into the curve of the line (visual)
	_lean_axis = Vector3(lt.x, 0.0, lt.z).normalized() if Vector2(lt.x, lt.z).length() > 0.01 else _lean_axis
	var lean_to := -clampf(atan(_g_speed * _g_speed * rail_curve(_g_rail, _g_seg, _g_dir) / G) * RAIL_LEAN_K, -RAIL_LEAN_MAX, RAIL_LEAN_MAX)
	rail_lean = lerpf(rail_lean, lean_to, minf(1.0, RAIL_LEAN_RATE * dt))

## Signed horizontal curvature (1/m, + = the line turns LEFT) of a grind line at segment `seg`,
## travelled in direction `dir` (+1 / -1): the heading change to the next segment over the mean length.
static func rail_curve(pts: PackedVector3Array, seg: int, dir: int) -> float:
	if pts.size() < 3:
		return 0.0
	var i := seg
	var j := seg + dir
	if j < 0 or j > pts.size() - 2:               # the last segment: use the turn just behind it
		j = seg
		i = seg - dir
		if i < 0 or i > pts.size() - 2:
			return 0.0
	var a := (pts[i + 1] - pts[i]) * dir
	var b := (pts[j + 1] - pts[j]) * dir
	var ah := Vector3(a.x, 0.0, a.z)
	var bh := Vector3(b.x, 0.0, b.z)
	if ah.length() < 0.001 or bh.length() < 0.001:
		return 0.0
	var turn := ah.signed_angle_to(bh, Vector3.UP)   # + = counter-clockwise from above = LEFT
	return turn / ((ah.length() + bh.length()) * 0.5)

## RAIL SPEED step (Riders shape: a rail has a set speed): under RAIL_SPEED x sk the grind is pulled
## up to it at RAIL_ACCEL; over it, gravity along the line + light friction, never below it.
static func rail_speed_step(v: float, travel_y: float, dt: float, s: float) -> float:
	var floor_v := RAIL_SPEED * s
	if v < floor_v:
		return minf(floor_v, v + RAIL_ACCEL * s * dt)
	return maxf(floor_v, v - G * travel_y * dt - GRIND_FRICTION * dt)

## RAIL HOP: hold the board in line with the rail it hopped from (position + velocity sideways
## parts removed, horizontally). Past either end of the rail = a normal air again.
func _hop_hold() -> void:
	var feet := global_position - Vector3.UP * RADIUS
	var best := INF
	var bc := Vector3.ZERO
	var bd := Vector3.ZERO
	var end := false
	var bi := _hop_seg
	for i in range(maxi(0, _hop_seg - 2), mini(_hop_rail.size() - 1, _hop_seg + 4)):   # near the LAST segment only:
		var a := _hop_rail[i]                     # a spring stacks turns over each other (a whole-rail search grabbed the run-out 2 turns up)
		var ab := _hop_rail[i + 1] - a
		var t := (feet - a).dot(ab) / ab.length_squared()
		var tc := clampf(t, 0.0, 1.0)
		var c := a + ab * tc
		var dd := Vector2(feet.x - c.x, feet.z - c.z).length()
		if dd < best:
			best = dd
			bi = i
			bc = c
			bd = Vector3(ab.x, 0.0, ab.z).normalized()
			end = (t < 0.0 and i == 0) or (t > 1.0 and i == _hop_rail.size() - 2)
	if end or best == INF:
		rail_hop = false
		return
	_hop_seg = bi
	if _hop_dir.length() > 0.5:                   # the rail turns under the hop: the board turns WITH it
		var yaw := _hop_dir.signed_angle_to(bd, Vector3.UP)   # (the nose keeps its angle to the line,
		board = board.rotated(Vector3.UP, yaw).orthonormalized()   # so a 50-50 lands as a 50-50)
	_hop_dir = bd
	var off := Vector3(feet.x - bc.x, 0.0, feet.z - bc.z)
	off -= bd * off.dot(bd)                       # sideways offset only
	global_position -= off
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	vh = bd * vh.dot(bd)                          # along the rail only
	velocity = Vector3(vh.x, velocity.y, vh.z)

## A rail SIDE EXIT must land on the road, never in a wall (T 2026-12-14: "throw you into a wall"). On THE
## CIRCUIT a full HOP_SIDE_V hop drifts ~14 m sideways (20 m+ over a crest): from DOME RAIL (2.5 m from its
## barricade, 13.5 m from the far one) EITHER way hit a wall. The room = the distance to the nearest
## "skate_wall" that side (less HOP_SIDE_MARGIN); the air then stops the sideways drift when it is used up
## (`_side_left`, in `_air`). Under HOP_SIDE_MIN m of room the hop stays in line.
func _side_room(side: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + side.normalized() * HOP_SIDE_LOOK * wk)
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider as Node).is_in_group("skate_wall"):
		return INF
	return global_position.distance_to(hit.position) - HOP_SIDE_MARGIN

func _exit_end(s_clamped: float) -> void:
	_g_s = s_clamped
	_place_on_line()
	_end_grind(false)
	velocity += Vector3.UP * GRIND_EXIT_POP * sk
	n = Vector3.UP
	_take_off()
	_coyote = COYOTE                               # a late ollie off the end is allowed

func _end_grind(fell: bool) -> void:
	grinding = false
	_grind_rp = 0.0 if fell else grind_dist * RP_GRIND / wk + (0.0 if grind_kind == "50-50" else RP_SLIDE)
	_g_cd = GRIND_COOLDOWN
	grind_ended.emit({"kind": grind_kind, "name": grind_name, "time": grind_time, "dist": grind_dist, "bailed": fell})

## Vert air: the ramp surface level with us (a ray back into the wall).
func _wall_beside() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position - _vert_nh * 4.0 + Vector3.DOWN * 0.5)
	q.collision_mask = collision_mask              # test lanes put scaled parks on their own layers
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.normal if hit and (hit.normal as Vector3).length_squared() > 0.25 else board.y

## Air: a grind line close below and along our motion pulls us sideways over it (arcade magnet).
func _grind_assist(dt: float) -> void:
	if _g_cd > 0.0 or rails.is_empty() or not air_popped:
		return
	var feet := global_position - Vector3.UP * RADIUS
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	if vh.length() < 1.5:
		return
	var best := INF
	var pull := Vector3.ZERO
	for r in rails:
		var pts: PackedVector3Array = r.pts
		if not _side_rail.is_empty() and pts == _side_rail:
			continue
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var t := clampf((feet - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var d := feet - (a + ab * t)
			var side := Vector3(d.x, 0.0, d.z)
			var dh := Vector3(ab.x, 0.0, ab.z).normalized()
			if side.length() > _deck_reach(dh) + GRIND_ASSIST_R or d.y < -GRIND_BELOW * wk or d.y > 3.0 * wk:
				continue
			if absf(vh.normalized().dot(dh)) < GRIND_ALIGN_COS:
				continue
			var perp := side - dh * side.dot(dh)     # sideways offset only
			if perp.length() < best:
				best = perp.length()
				pull = -perp
	if best < INF:
		velocity += pull * GRIND_ASSIST_K * dt

## Height (m) of the board over what is under it (a ray down), INF = nothing.
func _ground_h() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 60.0 * wk)
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return global_position.y - (hit.position as Vector3).y - RADIUS if hit else INF

## Seconds until a fall of h metres at vertical speed vy (+ = up) lands (falling gravity).
## The air time left (s) from height h over the ground at up speed vy, with THIS board's air rules
## (apex hang in |vy| < HANG_BAND x sk, FALL_K on the way down). time_to_ground (one gravity) was 40 %
## short off a kicker: it ignores the hang.
static func air_left(h: float, vy: float, hk: float, s := 1.0) -> float:
	if h == INF:
		return INF
	var y := 0.0
	var t := 0.0
	var dt := 1.0 / 120.0
	while y > -h and t < 10.0:
		var k := 1.0
		if absf(vy) < HANG_BAND * s:
			k = hk
		elif vy < 0.0:
			k = FALL_K
		vy -= G * k * dt
		y += vy * dt
		t += dt
	return t

static func time_to_ground(h: float, vy: float) -> float:
	if h == INF:
		return INF
	var g := G * FALL_K
	return (vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * maxf(h, 0.0)))) / g

func _ground_below() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 40.0 * wk)
	q.collision_mask = collision_mask              # test lanes put scaled parks on their own layers
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.normal if hit and (hit.normal as Vector3).length_squared() > 0.25 else Vector3.UP

# ------------------------------------------------------------------ move + land
## The floor normal, never zero: far from the origin the physics engine can report a zero
## normal on some CPUs (CI, 2026-12-07: 32 checks failed 1.6 km out). Keep the last good one.
func _floor_n() -> Vector3:
	var fn := get_floor_normal()
	if fn.length_squared() < 0.25:
		return n if n.length_squared() > 0.25 else Vector3.UP
	return fn

func _move(dt: float) -> void:
	_no_snap -= dt
	if grounded and _no_snap <= 0.0:
		up_direction = n
		floor_snap_length = SNAP
		floor_max_angle = deg_to_rad(GROUND_MAX_DEG)
	else:
		up_direction = Vector3.UP
		floor_snap_length = 0.0
		floor_max_angle = deg_to_rad(89.0)
	var pre_v := velocity
	move_and_slide()
	for i in get_slide_collision_count():         # track: a revolving door slams you
		var col := get_slide_collision(i)
		var o := col.get_collider()
		if o is Node and (o as Node).is_in_group("skate_door") and -pre_v.dot(col.get_normal()) > DOOR_BAIL * sk:
			door_hit.emit()
			_bail(pre_v - col.get_normal() * pre_v.dot(col.get_normal()))
			return
		if o is Node and (o as Node).is_in_group("skate_wall") and absf(col.get_normal().y) < 0.5:
			_wall_glance(pre_v, col.get_normal())
			break
		if face_crash(pre_v, col.get_normal(), col.get_position()):    # RAMP CRASH: a free air into a lip / step face = a crash, no bounce
			_bail(pre_v - col.get_normal() * pre_v.dot(col.get_normal()))
			return
	if grounded:
		if is_on_floor():
			var fn := _floor_n()
			_seam_guard(pre_v, fn)
			if (_flung(fn, pre_v, dt) or _crest(pre_v)) and not _lock_hold(fn):
				_take_off()                       # keep the old normal: a coping fling = vert air
				if not vert_air:
					_coyote = COYOTE
					_kick()
				_lip_release()
			else:
				n = fn
		elif _lock_snap():
			pass                                  # GROUND LOCK: a small drop under a hump crest
		else:
			_take_off()                           # rolled off a lip: a late pop is still allowed
			if not vert_air:
				_coyote = COYOTE
				_kick()
			_lip_release()
	elif is_on_floor() and _no_snap <= 0.0:
		var fn := _floor_n()
		if pre_v.dot(fn) < 0.0:
			_land(pre_v, fn)

## WALL GLANCE: slide along the wall (see WALL_*), the nose turned along it, a small push off.
func _wall_glance(pre_v: Vector3, wn_in: Vector3) -> void:
	var wn := Vector3(wn_in.x, 0, wn_in.z).normalized()
	var hv := Vector3(pre_v.x, 0, pre_v.z)
	var into := maxf(0.0, -hv.dot(wn))
	var nose := Vector3(-board.z.x, 0, -board.z.z).normalized()
	var tang := hv - wn * hv.dot(wn)
	var t_dir := tang.normalized() if tang.length() > 0.5 else Vector3.ZERO
	if t_dir == Vector3.ZERO:                    # head-on or at rest: along the wall the way the nose leans ...
		t_dir = wn.cross(Vector3.UP).normalized()
		if t_dir.dot(nose) < 0.0:
			t_dir = -t_dir
		if fwd_hint.is_valid() and absf(t_dir.dot(nose)) < 0.5:   # ... unless it is near head-on: the course way
			var fw: Vector3 = fwd_hint.call(global_position)       # (a test board went head-on, chose the back way and
			if fw != Vector3.ZERO and t_dir.dot(fw) < 0.0:          # rode up THE DROP to the dome)
				t_dir = -t_dir
	if into < 0.5 and nose.dot(-wn) < WALL_NOSE_COS:
		return                                    # a light brush with the nose along the road: nothing to fix
	var spd := hv.length()
	var keep := tang.length()                    # a SCRAPE keeps its speed along the wall (a 10 % loss per tick of
	if into > WALL_HIT * sk:                      # contact cost a hands-off wall ride 30 % of cruise); a HIT costs speed
		keep = spd * lerpf(WALL_KEEP, WALL_KEEP_MIN, clampf(into / maxf(spd, 0.1), 0.0, 1.0))
	velocity = t_dir * keep + wn * WALL_PUSH * sk + Vector3.UP * velocity.y
	if grounded and not grinding:
		var face := t_dir if nose.dot(t_dir) >= 0.0 else -t_dir   # keep riding regular / fakie
		board = Basis.looking_at(face, n)
	wall_glances += 1
	if into > WALL_HIT * sk:
		wall_glanced.emit(into)

## Pass 4: the lip came while an early release waited for it = a timed lip pop.
func _lip_release() -> void:
	if _lip_wait > 0.0:
		_lip_pop(LIP_EARLY - _lip_wait, LIP_EARLY, false)

## A sphere on a mesh ramp can catch a seam between faces: the speed collapses with no change
## of direction (seen: 5.6 -> 0.27 m/s in one tick, mid-curve; the same run 400 m away did not).
## A wheel rolls over a seam, so keep the speed along the new floor. A real wall turns the motion.
var seam_saves := 0
func _seam_guard(pre_v: Vector3, fn: Vector3) -> void:
	var pre_t := pre_v - fn * pre_v.dot(fn)
	var sp := velocity.length()
	if pre_t.length() < 1.0 or sp >= pre_t.length() * SEAM_LOSS:
		return
	if sp > 0.01 and velocity.normalized().dot(pre_t.normalized()) < SEAM_DIR_COS:
		return
	velocity = pre_t
	seam_saves += 1

## GROUND LOCK: would this free air be a small hop? Project the arc LOCK_AIR x sqrt K ahead (the
## kick included); ground under that point (within LOCK_GAP) = yes. Never on a wall (vert air).
func _small_hop(fn: Vector3) -> bool:
	if not ground_lock or bail_t > 0.0 or fn.y < VERT_NY or n.y < VERT_NY:
		return false
	var vy := velocity.y
	if vy > KICK_VY_MIN * sk:
		vy *= KICK_VY_K
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	var hmax := LOCK_H * wk
	var space := get_world_3d().direct_space_state
	for k in range(1, LOCK_SAMPLES + 1):
		var t := LOCK_T * sk * k / LOCK_SAMPLES
		var p := global_position + vh * t + Vector3.UP * (vy * t - 0.5 * G * t * t)
		var top := Vector3(p.x, maxf(global_position.y, p.y) + 0.5, p.z)
		var q := PhysicsRayQueryParameters3D.create(top, p - Vector3.UP * (RADIUS + hmax))
		q.collision_mask = collision_mask
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false                          # over the line: it clears the ground by more than LOCK_H
		if (hit.position as Vector3).y > p.y - RADIUS:
			return true                           # the ground meets the arc: a hop
	return true                                   # a low glide all the way: ride it

## GROUND LOCK on a fling / crest: stay down, keep the speed along the floor (it rides the hump).
func _lock_hold(fn: Vector3) -> bool:
	if not _small_hop(fn):
		return false
	velocity -= fn * velocity.dot(fn)
	lock_n += 1
	return true

## GROUND LOCK on a roll-off: the snap missed, but the ground is just below = put the board on it.
func _lock_snap() -> bool:
	if not _small_hop(n):
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position - Vector3.UP * (RADIUS + LOCK_SNAP * sk))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < VERT_NY:
		return false
	var hn: Vector3 = hit.normal
	global_position = (hit.position as Vector3) + hn * RADIUS
	velocity -= hn * velocity.dot(hn)
	n = hn
	lock_n += 1
	return true

## The surface turns away under us (convex) faster than gravity can hold us on it.
## THE CRESTS: over a crest zone faster than its v_min = an air (speed = air: vy grows with the
## speed past the gate). Only while not climbing hard (the top, not the face).
func _crest(v: Vector3) -> bool:
	if crests.is_empty() or v.y > 2.0:
		return false
	var spd := v.length()
	for c in crests:
		if spd > c.v_min and (c.aabb as AABB).has_point(global_position):
			velocity.y = maxf(velocity.y, minf((spd - c.v_min) * c.vy_k, c.get("vy_max", INF)))   # vy_max: a boost chain stays a small air
			return true
	return false

func _flung(fn: Vector3, v: Vector3, dt: float) -> bool:
	var spd := v.length()
	if spd < 1.0:
		return false
	var turn := n.angle_to(fn)
	if turn < 0.02 or (fn - n).dot(v / spd) <= 0.0:
		return false                              # flat, or concave
	var curvature := turn / (spd * dt)
	return spd * spd * curvature > FLING_K * G * maxf(n.y, 0.05)

## FORWARD LOCK: turn the board (and the drawn board, so no spin shows) half round about `axis`.
## Lore: the beam stream ports at both ends: the board rides either way.
func _turn_round(axis: Vector3) -> void:
	var r := Basis(axis.normalized(), PI)
	board = (r * board).orthonormalized()
	_vis_basis = (r * _vis_basis).orthonormalized()
	_vis_prev_basis = (r * _vis_prev_basis).orthonormalized()
	turned_round += 1

## The ground normal's y at take-off (the last ground the board stood on).
func grounded_n_y() -> float:
	return n.y

## TRICK CAP: true when this free air has used its tricks (ramps, lines, vert airs: never).
func capped() -> bool:
	if _ramp_air or set_arc or on_line or vert_air or rail_hop:
		return false
	return absf(air_spin) + absf(air_flip) >= float(trick_cap) * TRICK_UNIT - 0.05

## RAMP CRASH on a FACE (T 2026-12-15: "you should not bounce up again"): a free air that hits a steep
## face head on (a gap's far lip, a step, a ledge side) bails instead of bouncing back up onto the top.
func face_crash(pre_v: Vector3, cn: Vector3, at := Vector3.INF) -> bool:
	if grounded or grinding or bail_t > 0.0 or _ramp_air or set_arc or on_line or vert_air or rail_hop:
		return false
	if absf(cn.y) > FACE_CRASH_NY or -pre_v.dot(cn) <= FACE_CRASH_V * sk:
		return false
	if at == Vector3.INF:
		return true
	# only a short face with a TOP just above the hit (a lip, a step, a ledge side): a pipe wall or a
	# bank goes on up, so the ray (from inside it, back faces off) finds no top: ride it as before
	var top := at + Vector3.UP * FACE_CRASH_TOP - Vector3(cn.x, 0.0, cn.z).normalized() * 0.4
	var q := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * (FACE_CRASH_TOP + 0.05))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	q.hit_back_faces = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.normal as Vector3).y > 0.8

## RAMP CRASH: does a free air that lands on face fn, moving pre_v, hit a ramp head on?
func into_ramp(pre_v: Vector3, fn: Vector3) -> bool:
	if _ramp_air or set_arc or on_line or vert_air or rail_hop or grinding:
		return false
	if fn.y > cos(deg_to_rad(RAMP_CRASH_DEG)):
		return false
	var nh := Vector3(fn.x, 0.0, fn.z)
	var vh := Vector3(pre_v.x, 0.0, pre_v.z)
	if nh.length() < 0.01 or vh.length() < 1.0:
		return false
	return nh.normalized().dot(vh.normalized()) < -RAMP_CRASH_INTO

func _land(pre_v: Vector3, fn: Vector3) -> void:
	var crash := into_ramp(pre_v, fn)             # RAMP CRASH (before the line state clears)
	_side_left = 0.0
	on_line = false
	rail_hop = false
	_side_rail = PackedVector3Array()
	var vt := pre_v - fn * pre_v.dot(fn)
	var nose := -board.z
	nose = nose - fn * nose.dot(fn)
	var up_ok := board.y.dot(fn) > LAND_UP_COS
	var yaw_cos := 1.0
	if vt.length() > 1.5 and nose.length() > 0.01:
		yaw_cos = absf(nose.normalized().dot(vt.normalized()))
	var clean := up_ok and yaw_cos > LAND_YAW_COS and not crash
	var saved := false
	if not clean and not crash and _catch_t > 0.0 and board.y.dot(fn) > 0.0:   # CATCH: a bad landing becomes SKETCHY
		clean = true
		saved = true
		_catch_t = 0.0
		_buffer = 0.0                              # the catch tap is not a buffered pop
		flow = maxf(0.0, flow - CATCH_FLOW)
		boost_gauge = maxf(0.0, boost_gauge - CATCH_FLOW)
	var err := maxf(rad_to_deg(acos(clampf(board.y.dot(fn), -1.0, 1.0))), rad_to_deg(acos(clampf(yaw_cos, -1.0, 1.0))))
	var grade := "BAIL"
	if clean:
		grade = "PERFECT" if err < PERFECT_DEG else ("SKETCHY" if err > SKETCHY_DEG or saved else "CLEAN")
		if grade == "PERFECT" and assist > AC_FREE:
			grade = "CLEAN"                        # AUTOCORRECT helped: no PERFECT
	var info := {
		"air": air_time,
		"height": air_peak - _takeoff_y,
		"spin": int(roundf(absf(rad_to_deg(air_spin)) / 180.0)) * 180,
		"flip": int(roundf(air_flip / TAU)),
		"vert": vert_air,
		"impact": -pre_v.dot(fn),
		"grade": grade,
		"err": err,
		"lip": lip_q,
		"grind": _grind_rp,
		"caught": saved,
		"assist": rad_to_deg(assist),
		"ramp_crash": crash,
	}
	_grind_rp = 0.0
	var rk := rank_of(info, wk) if clean else 0
	info["rank"] = RANKS[rk]
	last_grade = grade
	if clean:
		grounded = true
		n = fn
		velocity = vt
		board = _align(board, fn, 1.0)
		if vt.length() > 0.5:                      # arcade: snap the nose to the motion
			var face := vt.normalized()
			if (-board.z).dot(face) < 0.0:
				face = -face
			board = Basis.looking_at(face, fn)
		if info.air > 0.3:                         # grades + ranks only count on a real air
			last_rank = info.rank
			var sp := velocity.length()           # the rank sets a MINIMUM exit speed
			if sp > 0.5 and sp < RANK_SPEED[rk] * sk:
				velocity = velocity / sp * RANK_SPEED[rk] * sk
			flow = minf(FLOW_MAX, flow + RANK_FLOW[rk])
			boost_gauge = minf(FLOW_MAX, boost_gauge + RANK_FLOW[rk])
			if grade == "SKETCHY":
				velocity *= SKETCHY_KEEP
				_wobble = 1.0
		squash = clampf(1.0 - info.impact * 0.04, 0.55, 0.9)
		_no_snap = 0.0
	else:
		_bail(vt)
	vert_air = false
	if saved:
		caught.emit()
	landed.emit(clean, info)
	if clean and _buffer > 0.0:
		_ollie()                                   # buffered pop: released just before the land

## OUT OF BOUNDS (SkateRun, T 2026-12-14): the costs of a bail, no fall (the scene puts the board back).
func out_of_bounds_cost() -> void:
	flow *= FLOW_BAIL_KEEP
	boost_gauge *= 0.5
	_dfall_t = 0.0
	bailed.emit()

# ------------------------------------------------------------------ bail
func _bail(vt: Vector3) -> void:
	on_line = false
	rail_hop = false
	_side_rail = PackedVector3Array()
	bail_t = BAIL_TIME
	_grind_rp = 0.0
	flow *= FLOW_BAIL_KEEP                        # FLOW is lasting (T: "a permanent boost for good performance"): a bail costs a share
	boost_gauge *= 0.5
	_dfall_t = 0.0
	boost_t = -9.0
	dash_charge = 0.0
	_drift_cancel()
	_hoop_prev = Vector3.INF
	_hoop_chain = -1
	_hoop_link = 0
	_pad_on.clear()
	velocity = vt * 0.4
	grounded = false
	charge = 0.0
	bailed.emit()

func _bail_step(dt: float) -> void:
	bail_t -= dt
	velocity.y -= G * dt
	var h := Vector3(velocity.x, 0.0, velocity.z)
	velocity -= h * minf(1.0, 3.0 * dt)
	up_direction = Vector3.UP
	floor_snap_length = 0.0
	move_and_slide()
	if _body_pivot:                                # the capsule falls over, the way it was going
		var lv := _vis_basis.inverse() * velocity
		lv.y = 0.0
		var axis := Vector3.RIGHT if lv.length() < 0.3 else Vector3.UP.cross(lv.normalized()).normalized()
		var ang := 1.45 if lv.length() >= 0.3 else -1.45
		var target := Basis(axis, ang)
		_body_pivot.basis = _body_pivot.basis.orthonormalized().slerp(target, minf(1.0, 10.0 * dt)).orthonormalized()
	if bail_t <= 0.0:
		var f := -board.z
		f.y = 0.0
		if fwd_hint.is_valid():                     # a track: get up facing the COURSE way (T's phone, 2026-12-10:
			var fw: Vector3 = fwd_hint.call(global_position)   # a crash into the trench bank left the nose
			fw.y = 0.0                              # pointing back up the course; AUTO then drove her backwards)
			if fw.length() > 0.01:
				f = fw
		if f.length() < 0.01:
			f = Vector3.FORWARD
		place(global_position + Vector3.UP * 0.05, f)

# ------------------------------------------------------------------ helpers
static func _align(b: Basis, up: Vector3, t: float) -> Basis:
	var cur := b.y.normalized()
	var axis := cur.cross(up)
	if axis.length() < 1e-5:
		return b
	return b.rotated(axis.normalized(), cur.angle_to(up) * t).orthonormalized()

func _spring(dt: float) -> void:
	var target := 1.0 - 0.3 * charge if grounded else 1.0
	_squash_v += ((target - squash) * 220.0 - _squash_v * 16.0) * dt
	squash += _squash_v * dt

# ------------------------------------------------------------------ visual
func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.top_level = true
	add_child(_visual)
	_shadow = MeshInstance3D.new()                # blob shadow straight down: reads the height
	var sm := CylinderMesh.new()
	sm.top_radius = 0.42
	sm.bottom_radius = 0.42
	sm.height = 0.01
	sm.radial_segments = 8
	sm.rings = 1
	_shadow.mesh = sm
	var shm := StandardMaterial3D.new()
	shm.albedo_color = Color(0.08, 0.05, 0.12, 0.55)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.no_depth_test = false
	_shadow.material_override = shm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)
	_sparks = CPUParticles3D.new()                 # grind sparks: chunky orange cubes
	_sparks.top_level = true
	_sparks.emitting = false
	_sparks.amount = 24
	_sparks.lifetime = 0.35
	var spm := BoxMesh.new()
	spm.size = Vector3.ONE * 0.06
	_sparks.mesh = spm
	var spmat := StandardMaterial3D.new()
	spmat.albedo_color = Color(1, 0.75, 0.25)
	spmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sparks.material_override = spmat
	_spark_mat = spmat
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 4.0
	_sparks.gravity = Vector3.DOWN * 12.0
	add_child(_sparks)
	_trail_mesh = ImmediateMesh.new()              # TRAIL: rebuilt each frame (27 points)
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	add_child(_trail)
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.26, 0.05, 0.86)
	deck.mesh = dm
	deck.material_override = _mat(Color(0.55, 0.12, 0.14))
	deck.position = Vector3(0, -RADIUS + 0.1, 0)
	_visual.add_child(deck)
	for e in [-1.0, 1.0]:                          # BEAM STREAM PORTS (FORWARD LOCK lore): a glowing port at both ends
		var port := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 0.035, 0.03)
		port.mesh = pm
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = BEAM_COL
		port.material_override = bmat
		port.position = Vector3(0, -RADIUS + 0.1, e * (0.43 + 0.012))
		_visual.add_child(port)
		var ring := MeshInstance3D.new()           # a dark rim round the port (chunky, no gradient)
		var rm := BoxMesh.new()
		rm.size = Vector3(0.18, 0.052, 0.022)
		ring.mesh = rm
		ring.material_override = _mat(Color(0.12, 0.1, 0.16))
		ring.position = Vector3(0, -RADIUS + 0.1, e * (0.43 + 0.004))
		_visual.add_child(ring)
	for i in 4:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.06, 0.07, 0.07)
		w.mesh = wm
		w.material_override = _mat(Color(0.95, 0.85, 0.4))
		w.position = Vector3(-0.1 if i % 2 == 0 else 0.1, -RADIUS + 0.04, -0.28 if i < 2 else 0.28)
		_visual.add_child(w)
	_body_pivot = Node3D.new()                     # pivot at the deck: squash + bail tip from here
	_body_pivot.position = Vector3(0, -RADIUS + 0.12, 0)
	_visual.add_child(_body_pivot)
	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.26
	cm.height = 1.55
	cm.radial_segments = 8
	cm.rings = 3
	cap.mesh = cm
	cap.material_override = _mat(Color(0.92, 0.9, 0.82))   # bone white
	cap.position = Vector3(0, 0.775, 0)
	cap.name = "Capsule"
	_body_pivot.add_child(cap)
	var visor := MeshInstance3D.new()              # shows which way the nose is
	var vm := BoxMesh.new()
	vm.size = Vector3(0.34, 0.12, 0.12)
	visor.mesh = vm
	visor.material_override = _mat(Color(0.1, 0.8, 0.85))
	visor.position = Vector3(0, 1.3, -0.22)
	_body_pivot.add_child(visor)
	# RIDER CUT-OUT (T 2026-12-09: "can you just cut out the image"): T's character,
	# cut from T's render (art/skate/rider_cutout.png), as an upright billboard that
	# stands on the deck. It replaces the capsule + visor; they stay built (tests,
	# fallback if the texture is missing). Stand-in until T's own art pass.
	# RIDER MODEL (T 2026-12-09: "Use forma 3d to try to replicate my image as closely as
	# possible even using it as a texture"): a low-poly Forma model fitted to T's picture;
	# faces toward the front show T's picture (unshaded, nearest: the picture carries the
	# light), side / back faces take lit part colours. It turns with the board (spins show).
	var mesh := load(RIDER_MESH) as Mesh if (RIDER_MODEL and ResourceLoader.exists(RIDER_MESH)) else null
	if mesh != null:
		var rtm := StandardMaterial3D.new()
		rtm.albedo_texture = load(RIDER_MESH_TEX)
		rtm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rtm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# THE RIG (T 2026-12-14): the model on a temporary universal skeleton (SkateRig: auto-skin,
		# 6 trick POSES). RIDE = the rest pose = the model as it was. Visual only.
		rig = SkateRig.create(mesh, rtm) if RIDER_RIG else null
		var rm: Node3D = rig
		if rig == null:
			var mi := MeshInstance3D.new()
			mi.name = "RiderModel"
			mi.mesh = mesh
			mi.set_surface_override_material(0, rtm)      # surface 0 = rider_tex (obj_project.py)
			rm = mi
		rm.rotation_degrees.y = 180.0                    # model front = +Z; the nose is -Z: she faces forward
		_body_pivot.add_child(rm)
		cap.visible = false
		visor.visible = false
	var tex := load(RIDER_TEX) as Texture2D if ResourceLoader.exists(RIDER_TEX) else null
	if tex != null and RIDER_CUTOUT and mesh == null:
		var spr := Sprite3D.new()
		spr.name = "RiderCutout"
		spr.texture = tex
		spr.pixel_size = RIDER_H / float(tex.get_height())
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.shaded = false
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.position = Vector3(0, RIDER_H * 0.5, 0)
		_body_pivot.add_child(spr)
		cap.visible = false
		visor.visible = false

func _tick_visual(dt: float) -> void:
	if _visual == null:
		return
	if not grinding:
		rail_lean = lerpf(rail_lean, 0.0, minf(1.0, RAIL_LEAN_RATE * dt))
	var vis_to := board
	if absf(rail_lean) > 0.001:                   # RAIL LEAN: the drawn board + rider only
		vis_to = Basis(_lean_axis, rail_lean) * board
	_vis_basis = _vis_basis.slerp(vis_to, minf(1.0, 20.0 * dt)).orthonormalized()
	_wobble = maxf(0.0, _wobble - dt * 1.4)
	var s := clampf(squash, 0.5, 1.5)
	var tilt := sin(_wobble * 40.0) * 0.35 * _wobble   # SKETCHY: arms-out wobble
	if grinding:
		tilt += balance * 0.6                     # lean with the balance
	if drifting:
		tilt += drift_dir * 0.3                   # lean INTO the drift
	if _sparks:
		var drift_fx := drifting and drift_t > 0.15
		_sparks.emitting = grinding or drift_fx
		if _spark_mat:
			_spark_mat.albedo_color = Color(1, 0.75, 0.25) if grinding else ([Color(0.9, 0.92, 1), Color(0.3, 0.95, 1), Color(1, 0.35, 0.9)][drift_tier])
		_sparks.global_position = global_position - Vector3.UP * RADIUS
	_trail_sample()
	if bail_t <= 0.0:
		_body_pivot.basis = Basis(Vector3.FORWARD, tilt).scaled(Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)))
	else:
		_body_pivot.basis = _body_pivot.basis.orthonormalized()
	_tick_pose(dt)

## THE RIG's pose from the board state (visual only; never touches the physics). Crouch while the
## ollie charges; in an air: a FLIP = BOARD HUG, a spin past POSE_LOOK = LOOK SPIN (the head finds the
## camera), a LAUNCH / set-line air with no input after POSE_HAND_T = HANDSTAND (one air, one pose:
## latched); LAY after POSE_LAY_T on a grind; RIDE in the last POSE_LAND s of an air and otherwise.
func _tick_pose(dt: float) -> void:
	rig_pose = pose_for_state(dt)
	if rig == null:
		return
	rig.set_pose(rig_pose)
	var vp := get_viewport()
	var c := vp.get_camera_3d() if vp else null
	rig.look_cam = c.global_position if c else Vector3.INF
	rig.update(dt)

var _pose_air := false           # RIG: in the air last tick (finds the touchdown)
var _pose_air_t := 0.0           # RIG: how long that air lasted
var _land_pose_t := 0.0
var _calm_t := 0.0                # RIG: time on a calm straight (FRONT)          # RIG: the LAND absorb time left
var _pose_grind := false         # RIG: on a grind last tick (counts grinds for the lay choice)
var _lay_n := 0                   # RIG: grinds so far: odd = belly LAY, even = BACK LAY

func pose_for_state(dt := 1.0 / 60.0) -> String:
	if pose_hold != "":
		return pose_hold
	var air := not grounded and not grinding and bail_t <= 0.0
	if air:
		_pose_air = true
		_pose_air_t = air_time
	elif _pose_air:                               # the touchdown: the LAND absorb (a real air only)
		_pose_air = false
		if grounded and bail_t <= 0.0 and _pose_air_t >= POSE_LAND_MIN:
			_land_pose_t = POSE_LAND_T
	_land_pose_t = maxf(0.0, _land_pose_t - dt)
	if not air:
		_air_pose = ""
		_land_eta = INF
		_eta_n = 0
	if bail_t > 0.0:
		return "ride"
	if grinding:
		if not _pose_grind:
			_pose_grind = true
			_lay_n += 1                           # each grind takes the other lay: belly, back, belly...
		if grind_time <= POSE_LAY_T:
			return "ride"
		return "backlay" if _lay_n % 2 == 0 else "lay"
	_pose_grind = false
	if grounded:
		if in_jump and charge > 0.05:
			return "pop"
		if _land_pose_t > 0.0:
			_calm_t = 0.0
			return "land"
		var calm := absf(in_turn) < POSE_FRONT_TURN and not drifting and not in_drift and boost_t <= 0.0
		_calm_t = _calm_t + dt if calm else 0.0
		return "front" if _calm_t > POSE_FRONT_T else "ride"
	_eta_n -= 1                                   # the landing estimate: a ray + a sim, every 4th tick
	if _eta_n <= 0:
		_eta_n = 4
		_land_eta = line_left() if on_line else air_left(_ground_h(), velocity.y, hang_k, sk)
	else:
		_land_eta -= dt
	if _air_pose == "":
		if flipping or absf(air_flip) > 0.3:
			_air_pose = "hug"
		elif absf(air_spin) > POSE_LOOK:
			_air_pose = "look"
		elif (set_arc or on_line) and air_time > POSE_HAND_T and absf(in_turn) < 0.1 and absf(in_push) < 0.1 and absf(air_spin) < 0.2:
			_air_pose = "handstand"
	elif _air_pose == "handstand" and (flipping or absf(air_spin) > POSE_LOOK):
		_air_pose = "hug" if flipping else "look"   # a trick after the handstand takes over
	if _land_eta < POSE_LAND:
		return "ride"
	return _air_pose if _air_pose != "" else "jump"

## TRAIL: one point per tick at the tail of the deck (flat to the deck), newest first. A jump in
## position (reset, spawn) or a bail clears it. Colour = state.
func _trail_tail(pos: Vector3, b: Basis) -> Vector3:
	return pos + b.y * (-RADIUS + TRAIL_LIFT) + b.z * 0.43

func _line_tip(pos: Vector3, b: Basis) -> Vector3:
	return pos + b.y * (-RADIUS + 0.1) - b.z * 0.43    # the nose: it draws the loops of a spin

## Stored energy 0..1 and its band. Drifting: the drift charge (band edges TRAIL_DRIFT_AT, so DRIFT
## BOOST = band 3, MAX = band 5). Else FLOW + the trick in the air (half spins, whole flips).
func trail_energy() -> float:
	if drifting:
		return clampf(drift_t / DRIFT_T2, 0.0, 1.0)
	var e := flow / FLOW_MAX
	if not grounded:
		e += floorf(absf(air_spin) / PI) * TRAIL_SPIN_E + floorf(absf(air_flip) / TAU) * TRAIL_FLIP_E
	return clampf(e, 0.0, 1.0)

func trail_band_now() -> int:
	if drifting:
		var bd := 0
		for i in TRAIL_DRIFT_AT.size():
			if drift_t >= TRAIL_DRIFT_AT[i]:
				bd = i
		return bd
	return energy_band(trail_energy())

## Energy 0..1 -> band 0..5 (full = 5 only when full).
static func energy_band(e: float) -> int:
	return mini(5, int(floorf(clampf(e, 0.0, 1.0) * 5.0 + 0.0001)))

## Riders shape: strength is a straight line in energy, capped (our floor TRAIL_LO).
static func trail_strength(e: float) -> float:
	return lerpf(TRAIL_LO, 1.0, clampf(e, 0.0, 1.0))

func _trail_sample() -> void:
	if _trail == null:
		return
	if not trail_on or bail_t > 0.0 or velocity.length() < TRAIL_MIN_V * sk:
		_trail_pts.clear()
		_line_pts.clear()
		_trail_fade = 0.0
		return
	var tp := _trail_tail(global_position, _vis_basis)
	if not _trail_pts.is_empty() and (tp - (_trail_pts[0][0] as Vector3)).length() > 4.0 * wk:
		_trail_pts.clear()                        # a teleport: no ribbon across the map
		_line_pts.clear()
		_trail_fade = 0.0
	trail_band = trail_band_now()
	if grounded or grinding:                      # RIDE: the streak grows out of the board again
		_line_pts.clear()
		_trail_fade = minf(1.0, _trail_fade + get_physics_process_delta_time() / TRAIL_FADE_IN)
		var st := trail_strength(trail_energy()) * _trail_fade
		var sd := _vis_basis.x - n * _vis_basis.x.dot(n)
		_trail_pts.push_front([tp, sd.normalized() if sd.length_squared() > 0.0001 else _vis_basis.x, trail_band, st])
		while _trail_pts.size() > TRAIL_N:
			_trail_pts.pop_back()
	else:                                         # AIR: the streak drains; the hairline traces the trick
		_trail_fade = 0.0
		for _k in TRAIL_DRAIN:
			if not _trail_pts.is_empty():
				_trail_pts.pop_back()
		if not _line_pts.is_empty():
			var mv := (global_position - _line_last) * LINE_CARRY
			for q in _line_pts:
				q[0] = (q[0] as Vector3) + mv
		_line_last = global_position
		_line_pts.push_front([_line_tip(global_position, _vis_basis), trail_band])
		while _line_pts.size() > LINE_N:
			_line_pts.pop_back()

## RIDE streak: flat on the ground, 2 stepped bands across (light core, band-colour edge), 3 stepped
## age bands along (width + alpha). Each point keeps its energy band = colour stripes.
func _trail_draw(p: Vector3) -> void:
	if _trail_mesh == null:
		return
	_trail_mesh.clear_surfaces()
	var vb := _visual.global_transform.basis
	var cam := get_viewport().get_camera_3d()
	var m := _trail_pts.size()
	var lm := _line_pts.size()
	if m < 3 and lm < 3:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if m >= 3:
		var head := _trail_tail(p, vb) if grounded or grinding else (_trail_pts[0][0] as Vector3)
		for layer in 2:                           # 0 = the edge band, 1 = the light core over it
			for i in m - 1:
				var age := mini(2, i * 3 / (TRAIL_N - 1))
				var st: float = _trail_pts[i][3]
				var w: float = TRAIL_W * st * (1.0 - age / 3.0) * 0.5 * (TRAIL_CORE if layer == 1 else 1.0)
				var bc: Color = TRAIL_BANDS[_trail_pts[i][2]]
				if layer == 1:
					bc = bc.lerp(Color.WHITE, TRAIL_CORE_WHITE)
				var c := Color(bc.r, bc.g, bc.b, (0.9 - age * 0.28) * st)
				var a: Vector3 = head if i == 0 else _trail_pts[i][0]
				var b: Vector3 = _trail_pts[i + 1][0]
				var sa: Vector3 = _trail_pts[i][1]
				var sb: Vector3 = _trail_pts[i + 1][1]
				_quad(a, b, sa * w, sb * w, c)
	if lm >= 3:                                   # AIR hairline: faces the camera, stops by the lens
		var head2 := _line_tip(p, vb)
		for i in lm - 1:
			var a2: Vector3 = head2 if i == 0 else _line_pts[i][0]
			var b2: Vector3 = _line_pts[i + 1][0]
			if cam != null and (b2 - cam.global_position).length() < TRAIL_CAM_NEAR:
				break
			var face := Vector3.UP
			if cam != null:
				face = (b2 - a2).cross(cam.global_position - a2)
			if face.length_squared() < 0.000001:
				continue
			var lc: Color = (TRAIL_BANDS[_line_pts[i][1]] as Color).lerp(Color.WHITE, LINE_WHITE)
			lc.a = 0.9 if i < lm / 2 else 0.5         # 2 stepped age bands
			var lw := face.normalized() * LINE_W * 0.5
			_quad(a2, b2, lw, lw, lc)
	_trail_mesh.surface_end()

func _quad(a: Vector3, b: Vector3, wa: Vector3, wb: Vector3, c: Color) -> void:
	_trail_mesh.surface_set_color(c)
	_trail_mesh.surface_add_vertex(a - wa)
	_trail_mesh.surface_add_vertex(a + wa)
	_trail_mesh.surface_add_vertex(b + wb)
	_trail_mesh.surface_add_vertex(a - wa)
	_trail_mesh.surface_add_vertex(b + wb)
	_trail_mesh.surface_add_vertex(b - wb)

func _place_shadow(p: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 30.0)
	q.collision_mask = collision_mask              # test lanes put scaled parks on their own layers
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	_shadow.visible = not hit.is_empty() and bail_t <= 0.0
	if _shadow.visible:
		var h: float = p.y - hit.position.y
		var k := clampf(1.0 - h / 8.0, 0.35, 1.0)
		var nrm: Vector3 = hit.normal
		var b := SkateBoard._align(Basis(), nrm, 1.0).scaled(Vector3(k, 1.0, k))
		_shadow.global_transform = Transform3D(b, hit.position + nrm * 0.03)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m
