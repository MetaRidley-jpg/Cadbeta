class_name DfCards
extends RefCounted
## T's SPARKLING GREEN CARDS (2026-11-30, IN 1.0): run modifiers, the PORTAL REWARD.
## T: "sparkling green cards that can change things like make your weapon a burst Gatling or a
## shotgun slug that explodes with magnetic pellets" + "faster charging but shorter boost, short
## boost on spin, laser being swapped for 3 homing rockets, a more strict spacing but larger and
## stronger laser that can hit multiple enemies in one blast if they line up or enter laser fire.
## A flare on spin that makes enemies (not aliens) lose track briefly" + "Cards in 1.0" + "yes
## portal reward".
##   SOURCE  clear a portal's segment: pick 1 of 2 (a PERFECT clear: 1 of 3).
##   SLOTS   one card per slot (GUN / LASER / SPIN / CORE): two cards on the same input never
##           stack. A new card in a full slot REPLACES the old one.
##   RUN     cards last for this run only (DfGame.start() clears them).
##   COST    every card trades something (a pure upgrade is not a choice).
## Effects live in DfGame (has_card); numbers are the knobs below.

const SLOTS := ["GUN", "LASER", "SPIN", "CORE"]
const CARDS := {
	"gatling": {"slot": "GUN", "name": "BURST GATLING",
		"fx": "Guns fire twice as fast, in bursts", "cost": "They stop to cool between bursts"},
	"slug": {"slot": "GUN", "name": "MAG SLUG",
		"fx": "A heavy slug bursts into magnet pellets that seek enemies", "cost": "Slow fire: a lone jet is hard to hit"},
	"rockets": {"slot": "LASER", "name": "SWARM ROCKETS",
		"fx": "The laser fires 3 homing rockets at up to 3 targets", "cost": "Each rocket does a third on bosses"},
	"lance": {"slot": "LASER", "name": "LANCE",
		"fx": "A huge straight beam hits every enemy in its line", "cost": "Charges 50% slower. No homing"},
	"sling": {"slot": "SPIN", "name": "SLINGSHOT",
		"fx": "A spin gives a short boost", "cost": "Spin cooldown 1.2 s -> 1.6 s"},
	"flare": {"slot": "SPIN", "name": "FLARES",
		"fx": "A spin drops flares: enemies lose you briefly", "cost": "Aliens ignore flares. Spin cooldown 2 s"},
	"overcharge": {"slot": "CORE", "name": "OVERCHARGE",
		"fx": "The laser charges 40% faster", "cost": "The boost meter holds 65, not 100"},
}

# knobs
const GAT_INTERVAL := 0.035          # s between rounds (normal gun: 0.07)
const GAT_DMG := 4.0                 # per round (normal: 5)
const GAT_ON := 0.7                  # s of fire...
const GAT_OFF := 0.45                # ...then s to cool
const SLUG_EVERY := 0.55             # s between slugs
const SLUG_SPEED := 620.0
const SLUG_LIFE := 0.6
const SLUG_DMG := 14.0               # the slug itself
const MAG_N := 8                     # pellets per burst
const MAG_SPEED := 260.0
const MAG_LIFE := 1.2
const MAG_DMG := 6.0
const MAG_SEEK := 150.0              # m: a pellet seeks the nearest enemy this close
const ROCKETS := 3
const ROCKET_SPEED := 300.0
const ROCKET_TURN := 5.0             # how hard a rocket bends (per s)
const ROCKET_LIFE := 3.5
const ROCKET_BOSS_K := 1.0 / 3.0     # of the laser's boss damage, per rocket
const LANCE_CHARGE_K := 1.5
const LANCE_T := 0.9                 # s the beam stays on (it follows your nose)
const LANCE_RANGE := 1400.0
const LANCE_R := 12.0                # m: hit radius round the beam line
const LANCE_BOSS_K := 1.5            # of the laser's boss damage, once per target per shot
const SLING_T := 0.55                # s of boost on a spin
const SLING_CD := 1.6
const FLARE_T := 1.5                 # s enemies lose you
const FLARE_R := 700.0               # m: enemies this close are fooled
const FLARE_CD := 2.0
const OVER_CHARGE_K := 0.6
const OVER_BOOST_CAP := 65.0

static func slot_of(id: String) -> String:
	return String(CARDS[id].slot)

## n different cards to offer, none already held. Different slots first.
static func offer(held: Dictionary, n: int, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	for id in CARDS:
		if not held.values().has(id):
			pool.append(id)
	for i in range(pool.size() - 1, 0, -1):            # shuffle with the game's rng (seeded tests)
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out: Array = []
	for id in pool:                                     # one per slot first
		if out.size() >= n:
			break
		var used := false
		for o in out:
			if slot_of(o) == slot_of(id):
				used = true
		if not used:
			out.append(id)
	for id in pool:
		if out.size() >= n:
			break
		if not out.has(id):
			out.append(id)
	return out
