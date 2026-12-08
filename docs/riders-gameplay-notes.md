# Riders GAMEPLAY notes (footage, frame by frame)

T (2026-12-08): "We're getting there look at gameplay" + "No you need to find a video of good gameplay and watch it frame by frame" + "If you can't download it just view it"
T (2026-12-08, after the first notes): "Everything except blur take more notes and deliberate with a sub agent first and make a todo list as well as show me the notes discussions and demos"

Rule (T): "do not copy code only study and apply I want it to be my own game". These notes are SHAPES and TIMINGS read off the screen. No art, names or code are taken.

## Sources
- An SGDQ 2016 run (PC, 720p60, 17 min). Game view crop 900x640. Read at 5 fps around 4 trick sequences, at 4 fps around 3 sign / start sequences, and every 30 s as an overview.
- A PS2 replay video (172 s, replay cameras).
- Frame sheets: scratchpad `ref/fr/` (first pass) and `ref/fr2/` (this pass). Not in the repo (not our art).

## 1. Trick read-out (4 tricks seen)
- **Words:** one word per trick input, added AS the input happens (not at the landing). Lower case, slanted, green with a dark outline. The list is a STAIRCASE: each new word sits one line lower and further right. A new word slides in from the right with 3 to 4 speed lines behind it (about 0.2 s). Past 3 to 4 words, the oldest drops off the top and the list moves up.
- **Counters per axis:** small lines over the speed gauge, bottom right: `B-S: 105°` (spin), `RF: 53°` (flip), `CS: 59°` (a third axis), `F-S`. Each counts up live while that axis turns. When the axis stops, its line FREEZES and stays. A second axis opens a new line under it. Seen: B-S 105 -> 900, then RF 53 -> 360 after the spin ended.
- **Rank at LANDING (correction):** the first pass said "rank at the lip". That was wrong. The big chrome / pink rank letter (`SS`, `X`, `A`, `B`) appears ON LANDING, at the left, with the word "RANK" over it. It stays about 1 s, then fades. The previous trick's rank can still show at the next lip, which caused the misread.
- **AIR payout after landing:** `AIR +000 -> +034 -> +069 -> +095` counts up over about 0.5 s AFTER the landing. The trick pays its reward as a count-up, not as one number.
- **Words stay through the landing** and clear about 1 s after it, with the rank.
- **Speed in the air:** the speed number keeps showing on most tricks (250 -> 192 on a long drop). On one trick it hid. Not a rule.

## 2. Trick camera (2 long airs seen)
- **Close-up burst:** in a long drop, the camera cuts for about 0.2 s to a very close shot (the rider fills a third of the screen). Then it cuts to HIGH ABOVE, looking down the drop, the rider small. It holds there until just before the landing, then goes back to the chase.
- **Side-low view on a ramp trick:** the camera sits low, to the side, looking up at the rider against the sky. The rider is small. The sun flares.
- **The air camera never hides the landing** in these shots: the high shot looks DOWN onto the landing zone.

## 3. Course reading
- **Turn sign:** a square sign with a U-turn arrow (orange on blue) shows at the top centre, under the timer, about 0.7 s before a hard turn. It stays about 0.5 s. Wall chevrons point the same way. Seen twice.
- **"FINAL LAP"** in big slanted letters, centre, about 1.2 s.
- **Rings in arcs:** rings are placed in short curved rows across the road. Taking the whole arc = the fast line. A "10 rings" box icon pops bottom-left when picked up.
- **Fly hoops:** big octagon hoops (striped frame) hang in the air on a fly route. Each one passed counts `LINK 1`, `LINK 2` at the left. The rank letter shows with the link count after the chain.

## 4. Speed shape
- On the main line the speed sits at 245 - 250 for long stretches. A hard turn drops it to about 180, then it climbs back in about 2 s. The race is "lose less speed", not "build speed".
- BOOST shows as a word next to the ring count.

## 5. Race start (seen once)
- A countdown with decimals (`4.38`, `3.93` ... `0.93`), big in the centre.
- RUNNING START: the rider is already moving before 0 (speed 20 -> 88). A distance sign at the left (`50m`, `30m`, `15m`) shows how far the start line is. Cross before 0 = a penalty (known from the game, not seen here).

## 6. Effects (not blur)
- **Landing on water:** a big white spray fan, then rings of foam.
- **Landing puff:** a short white puff at the board on every landing.
- **Trail:** see `docs/skate-test.md` "TRAIL from GAMEPLAY".

## 7. Replays (PS2)
- Fixed trackside cameras. The rider passes the lens. The shot cuts to the next camera on the track. Low angles. A "REPLAY" tag top-left, a "SKIP" box bottom.

## 8. Blur (NOT to build, T)
- Frame blending at top speed; radial speed lines in tunnels. T: "Everything except blur".

## Deliberation (sub-agent hostile review + my calls, 2026-12-08)
A read-only sub-agent audited the 12 items against our code. Its five base facts:
- The HUD has ONE popup label (`_pop`). LAUNCH!, CAUGHT!, DRIFT BOOST! and the rank overwrite each other.
- A carve keeps ALL speed (the grip turns the velocity and keeps its length). Only brake, drift drag, SKETCHY, bail and doors cost speed. So no line is faster than another.
- No race layer exists: no lap, timer, checkpoint, water, ring or replay.
- Controls are board-relative, so a camera cut does not remap the steering.
- The rank already shows at landing (in the shared popup). Landing dust exists, but only on hard landings.

| # | Item | Sub-agent | My call | Why |
|---|------|-----------|---------|-----|
| 0 | HUD LANES (new) | ADOPT first | AGREE | 5 items need their own slot; one label cannot hold them. |
| 1 | Trick words | ADAPT: one word per EVENT, spin grows in place, max 4, top-left, stepped pixel speed bars, our own words | AGREE | A word per 180 floods the list. |
| 2 | Axis counters | ADOPT | AGREE | Cheapest clear read. SPIN + FLIP lines, freeze when the axis stops. |
| 3 | Rank + count-up | ADAPT: rank lane 1 s, count-up on the combo BANK | AGREE | Our payout is the combo bank, not each air. |
| 4 | Trick camera | ADAPT: no cut, no 0.2 s close-up; PULL-OUT on free airs; HIGH SHOT only on SET ARC airs; back to chase 0.4 s before touchdown; side-low DEFER | AGREE | A free air can carve, so the camera must stay behind. A SET ARC landing is known at take-off. |
| 5 | Turn sign | ADAPT: from the path ahead; only THE HAIRPIN needs it now | AGREE | Chevrons only where walls exist (THE PIPE). |
| 6 | Banners | ADAPT: SECTION banners (no laps), cooldown | AGREE | |
| 7 | Ring arcs | ADAPT: rings = a little FLOW, a whole arc = a bonus, big pickup radius, no currency, icon not bottom-left | AGREE | |
| 9 | Speed shape | PICK "lose less": a turn SCRUB on hard carves at speed, recover in ~2 s | AGREE, with a dead zone and a knob | Without it, items 5 and 7 are decoration. It moves the most tests: do it early. |
| 11 | Landing puff | ADOPT every clean landing; water spray DEFER (no water) | AGREE | |
| 8 | Fly hoops | MISTAKE | AGREE, ASK T | A SET ARC air passes the hoops by itself (fake skill). A free air cannot thread them at 40 m/s. It is also the most Riders-looking piece (copy risk). |
| 10 | Countdown + running start | MISTAKE | AGREE, ASK T | No race, rival or timer. A 4 s wait on every R reset. Only fits a TIME ATTACK mode. |
| 12 | Fixed-camera replay | MISTAKE (L) | AGREE, ASK T | No trigger moment in a continuous ride. It must also record trail bands and door phase. |

**Where I overrule T's "everything":** items 8, 10 and 12 are NOT built this pass. They wait for T's call, with the reasons above. They are not cut.
**Agent risk I accept:** this list is outside the dogfight 1.0 list (soft freeze). T asked for it directly.
**Agent risk I act on:** HUD overload on the phone. Every lane has a hold time and a priority, and the trick column replaces the live combo line in the air.
