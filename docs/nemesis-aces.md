# Nemesis Aces (retention)

T (2026-11-29): "Keep working for awhile after you're done and provide demos ... Not marrow we need a new direction for retaining players".

## The loop
1. An enemy jet (fighter or kamikaze) shoots you down -> it becomes a named ACE (`DfAces.new_name`: "RED VULTURE", "IRON SHRIKE" ...). Saved in `Game.df_aces` (max 6).
2. The end screen says who got you: "Shot down by ACE RED VULTURE (rank 1). It will be waiting."
3. Next matches, from wave 2: your aces come back (the first wave 2 of a match: always, if you have one; later waves: 45%). Radio: "ACE RED VULTURE is back. Rank 2: EVASIVE. It remembers you." Gold tint, a gold name tag over its bracket, a gold mark on the minimap.
4. It gets you again -> rank up (max 5) and a new trait: 2 EVASIVE (25% of your rounds slip past), 3 SHARPSHOOTER (fires 40% faster), 4 ARMORED (double hull), 5 COMMANDER (2 wingmen). Hull grows with rank; it flies 5% faster per rank.
5. Shoot it down -> NEMESIS DOWN!, +500 x rank, gone for good, in `Game.df_aces_beaten` (the record).

## Why this (not Marrow)
- Research (see the build log): arcade games hold players for a day and lose them by day 7, because nothing unfinished waits for them. An ace that beat you IS unfinished business, with a name and a grudge.
- It costs nothing to understand (no shop, no currency), it shows up at the worst-feeling moment (your crash) and turns it into a reason to fly again.
- The story is the player's own: two players get different nemeses.

## Knobs
`DfAces.MAX_RANK`, `MAX_ACES`, `TRAITS`, `hp_for`; `DfGame.ACE_CHANCE`; the trait numbers in `DfGame` (25% evasive, x0.6 fire interval).

## Risks (hostile audit)
- A new player who dies often fills the list fast (6 aces). Waves get harder exactly for the players who struggle most. A cap of 1 ace per wave limits it; watch it.
- Aces only come from jets. A turret, the Queen or a crash into rock makes no ace (that would be weird), so some deaths give no hook.
- Names are random words. They carry a lot of the feeling; a hand-made list from T would do more.

## Slice 17c: tenuous rank-ups + allies
T: "Nemesis aces get stronger when they beat you in tennuous combat. When they are beaten they will be attainable allies that join you after completing a vertical section on a run. You can have up to 3 allies ...".
- Rank-up only for a hard-won kill (`TENUOUS_HP` 0.6, `TENUOUS_T` 15 s).
- Beaten aces = your ally roster. One joins per cleared linear segment in a run, max `MAX_ALLIES` (3). Knobs: `ALLY_HP`, `ALLY_SHIELD`, `ALLY_SPEED`, `ALLY_FIRE`, `ALLY_DMG`, `SWAMP_R`, `SWAMP_N`, `HELP_CHANCE`, `ALLY_THINK`.
- Why: the rivalry now has a payoff. Beating a nemesis does not just remove it; it changes sides. That gives a reason to hunt aces AND to clear linear segments.
- Risks: allies only arrive after a linear segment, and only the Sky Isles has one, so most runs see no ally. Three allies with guns may make waves trivial. The ace name list: T will write one later.
