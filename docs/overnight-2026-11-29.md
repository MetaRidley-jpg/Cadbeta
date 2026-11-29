# Overnight work, 2026-11-29 (what changed, and why)

T: "Keep working for awhile after you're done and provide demos. I want to be surprised when I see the push and check the game in the morning. Note your changes after separately. Make sure to say why. Not marrow we need a new direction for retaining players".

Demos (run with `--dogfight --dfgod --phone --dfdemo=NAME`): `ace`, `rail`, `sky`, `queen_attack`, `pilot`.

| Change | Why |
|---|---|
| **Diamond world** (4 diamond quadrants; zone 0 top, hive right, sky isles left, zone 4 bottom) | T asked. Zone 0 keeps every old island: a 2300 m diamond quadrant holds the old 1150 m circle exactly. |
| **Diamond minimap** (phone: bottom middle; PC: top right) | T asked. On a 4.6 km map you got lost (it was in the risks list). |
| **Bosses on the bases** (gunship: top tip; Queen's mound: right tip) | T asked. It also gives each zone a "destination" you fly toward. The radio points you to the gunship. |
| **Far enemies respawn near you** (1.8 km for 8 s) | T asked. Enemies left behind made waves impossible to finish. |
| **Zone turrets only fire while you are IN their zone** | In the diamond, the start (zone 0) sat ~500 m from the hive and sky isles borders: snipers (1.6 km) and cannons (1.15 km) shot across the border and the test pilot died in 20 s. It also makes borders mean something: you choose when to enter a zone. |
| **NEMESIS ACES** (the jet that kills you comes back, named, ranks up; kill it for good) | T: "Not marrow, a new direction for retaining players". Research: arcade games lose players by day 7 when nothing unfinished waits. A named rival that beat you is unfinished business. Detail: `docs/nemesis-aces.md`. |
| Test pilot (autopilot): defends zone 0 and ignores the zones' turrets | It flew into the hive and the sky isles and died; it is only a test bot. |

## Risks (hostile audit)
- Enemy fighters are very lethal to the simple test pilot (~30 s, also before tonight). Since the +30% speed slice their fire may be too strong for new players. Phone-test wave 1-2 and tell me.
- The map texture is now 1700 px (diamond bounding box): ~11 MB GPU + ~11 MB CPU. Watch for memory on older iPhones.
- Aces make the game harder for the players who die most.
