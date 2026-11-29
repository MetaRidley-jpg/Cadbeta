class_name DfAces
## NEMESIS ACES (2026-11-29). T: "Not marrow we need a new direction for retaining players".
## The enemy jet that shoots you down becomes a named ACE, saved (Game.df_aces). It comes back
## in later matches, hunting you, and every time it gets you again it ranks up (1..MAX_RANK)
## and learns a trait. Shoot it down and it is gone for good (Game.df_aces_beaten).
## Why: arcade games lose players by day 7 when nothing unfinished waits for them. An ace that
## beat you IS the unfinished thing, and the story is the player's own, not a currency.
const MAX_RANK := 5
const MAX_ACES := 6
const ADJ := ["RED", "IRON", "GHOST", "BONE", "ASH", "STORM", "GRIN", "HOLLOW", "COPPER", "NIGHT", "SALT", "WIDOW"]
const NOUN := ["VULTURE", "SHRIKE", "JACKAL", "HORNET", "MANTIS", "RAVEN", "VIPER", "WASP", "HOUND", "KITE", "MOTH", "PIKE"]
## rank -> trait (cumulative): 2 evasive (dodges 25% of your rounds), 3 sharpshooter (fires 40%
## faster), 4 armored (more hull), 5 commander (2 wingmen).
const TRAITS := {2: "EVASIVE", 3: "SHARPSHOOTER", 4: "ARMORED", 5: "COMMANDER"}

static func new_name(rng: RandomNumberGenerator, taken: Array) -> String:
	for k in 40:
		var n := "%s %s" % [ADJ[rng.randi() % ADJ.size()], NOUN[rng.randi() % NOUN.size()]]
		if not taken.has(n):
			return n
	return "ACE %d" % rng.randi_range(100, 999)

static func traits(rank: int) -> Array:
	var t: Array = []
	for r in range(2, rank + 1):
		t.append(TRAITS[r])
	return t

static func hp_for(base: float, rank: int) -> float:
	return base * (1.0 + 0.8 * rank) * (2.0 if rank >= 4 else 1.0)
