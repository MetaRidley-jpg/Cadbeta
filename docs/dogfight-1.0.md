# Dogfight 1.0: the finish line

T (2026-11-29): "We're focusing on dogfight primarily. It's clearly where my interests lie and I want to finish a project even if it's vibecoded."
T's ending: "All bosses all zones and a new rainbow gate with a scripted hard section and a final boss". Freeze: "Soft freeze".

## Done means
A stranger opens the link, learns the controls, plays a run with a beginning, middle and END, and has a reason to come back (Nemesis Aces).

## The run (target)
1. Free flight in the diamond. Waves follow you; aces and allies.
2. T: "a full run to be all bosses all portals" (per run, nothing carries over). Beat the boss on each base: gunship (top) ✅, Queen (right) ✅, Sky Isles boss (left) ✅ THE MILLSTONE, zone 4 boss (bottom) ✅ T's SNAKE DRAGON. AND clear each zone's portal (linear segment): Sky Isles ✅, islands ✅ LAVA TUBES, hive ✅ DEEP SPACE, zone 4 ✅ SKYLINE.
3. All 4 bases + all 4 portals -> the RAINBOW GATE opens (in the middle of the diamond).
4. Through the gate: a SCRIPTED HARD linear section (fixed layout, hand-placed enemies, built on the rail system).
5. FINAL BOSS -> victory, credits, a medal on your record.

## 1.0 list (build order)
| # | Item | State |
|---|---|---|
| 1 | Run progress: bases + portals per run, minimap base marks, T's HEX PANEL shows it (4 zones, gate, hard section, final boss, allies, aces) | ✅ |
| 1b | A portal + linear segment in every zone: LAVA TUBES (islands, ends in T's drill room), DEEP SPACE (hive), CLOUD RIVER (sky isles), SKYLINE (zone 4) (`docs/linear-segments.md`) | ✅ built, T tunes |
| 1c | T's SPARKLING GREEN CARDS: the portal reward (pick 1 of 2, PERFECT 1 of 3), 4 slots, 7 cards, per run (`docs/green-cards.md`) | ✅ built, T tunes |
| 2 | Sky Isles boss (left base): THE MILLSTONE | ✅ |
| 3 | Zone 4 boss: T's SNAKE DRAGON (`docs/snake-dragon.md`). Zone 4 terrain theme still open | 🟡 boss done |
| 4 | Rainbow gate: sealed in the middle with 8 progress lamps, opens at 8/8 (`docs/rainbow-gate.md`) | ✅ (leads to item 5) |
| 5 | Scripted hard linear section: the WARP TUNNEL + THE PRISM CHASE (`docs/warp-tunnel.md`) | ✅ built, T tunes |
| 6 | Final boss | ❌ |
| 7 | Victory: credits + medal (`docs/shell.md`; for now the prism catch = the win, `VICTORY_AT_HARD`) | ✅ built, moves to the final boss |
| 8 | First-run tutorial (~30 s: steer, climb, boost, drift, spin, laser, LOCK-ON, goal) (`docs/shell.md`) | ✅ built; 2026-12-05 fixed (safe, no stuck step, lock-on taught), T tests |
| 9 | Difficulty pass (fighter lethality, ally balance) on T's phone | ❌ |
| 10 | Title / pause / settings (sound, controls) + attract demos, high score board, records, checkpoint (`docs/shell.md`) | ✅ built, T tests |
| 11 | T's art: player jet, fighters, pilot frames (+ his ace name list) | placeholders |
| 12 | Music | ❌ |
| 13 | Phone performance check (`?prof`) + bug sweep (incl. the flaky hold'em check) | ongoing |

## Soft freeze (T)
Small ideas (under about an hour) can still go in. Big ones go to the parking lot below until 1.0, unless they replace a 1.0 item.

## Parking lot (after 1.0)
~~**T's SNAKE DRAGON boss for the islands**~~ BUILT as the zone 4 boss (T's choice) (2026-11-30 sketch: a long serpent body in rainbow bands red / orange / yellow / lime, a green spiky mane, a grey armoured head with a yellow eye, one arm with 3 claws, a BIG GREEN LASER from the mouth). It is drawn for the islands, where THE MILLSTONE is built: T decides replace / phase 2 / zone 4. ~~**T's GREEN CARDS**~~ MOVED INTO 1.0 (item 1c, T: "Cards in 1.0") (2026-11-30): "sparkling green cards that can change things like make your weapon a burst Gatling or a shotgun slug that explodes with magnetic pellets". Run modifiers (weapon mods). Parked: a new system (pickup, choice UI, 2+ new weapons, balance). Audit questions before it is built: where cards come from (drops, segment rewards, bosses?), whether a pick is per run (roguelite) or permanent (breaks run balance), and what the default gun loses so a card is a choice, not only an upgrade. T's card list (2026-11-30): "faster charging but shorter boost, short boost on spin, laser being swapped for 3 homing rockets, a more strict spacing but larger and stronger laser that can hit multiple enemies in one blast if they line up or enter laser fire. A flare on spin that makes enemies (not aliens) lose track briefly". Claude's proposed shape: one card per SLOT (LASER: rockets / piercing laser; SPIN: boost / flare; GUN: Gatling / slug; CORE: charge-vs-boost), so cards on the same trigger can not stack. Water hands (zone 3), the landing saucer with the flat stairway, seeds + portals in other zones, the hex hangar / Marrow sink, Cadavire + tycoon + cards + pool, Pinball.

## Risks (hostile audit)
- Widescreen first (2026-11-30): a phone held upright now shows a cover, not the game. If a player never turns the phone, the run never starts. The cover must stay obvious.
- This ending is the biggest option: 3 new bosses + a new zone + a scripted section. Each boss so far took 1-2 slices. Expect 8-12 slices before the ending exists, then tuning.
- A run that must clear 4 bases + 4 portals + a gauntlet in ONE run (T's choice) is LONG for a phone (mobile sessions median 5-6 min): a real risk to finishing runs. A mid-run save is built (2026-12-04, progress only). Shorter zones are still an option.
- "Soft freeze" leaks: small ideas add up. The parking lot only works if it is used.
