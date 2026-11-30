# T's SPARKLING GREEN CARDS (1.0)

T (2026-11-30): "I'm starting to think about sparkling green cards that can change things like make your weapon a burst Gatling or a shotgun slug that explodes with magnetic pellets"
T: "Sparkling green card ideas include, faster charging but shorter boost, short boost on spin, laser being swapped for 3 homing rockets, a more strict spacing but larger and stronger laser that can hit multiple enemies in one blast if they line up or enter laser fire. A flare on spin that makes enemies (not aliens) lose track briefly"
T: "Cards in 1.0 continue work" + "I understand yes portal reward"

## Shape
- **Source:** clear a portal's segment -> pick 1 of 2 cards (a PERFECT clear: 1 of 3). The world waits while you pick.
- **Slots:** GUN / LASER / SPIN / CORE. One card per slot, so two cards on the same input never stack. A new card in a full slot REPLACES the old one (the card says so).
- **Run:** cards last one run (`DfGame.start()` clears them).
- **Cost:** every card trades something. A pure upgrade is not a choice.

| Card | Slot | Does | Costs |
|---|---|---|---|
| BURST GATLING | GUN | 2x fire rate (0.035 s), 4 dmg a round | bursts of 0.7 s, then 0.45 s to cool |
| MAG SLUG | GUN | a slug (14) that bursts into 8 magnet pellets (6 each) that seek enemies within 150 m | one shot each 0.55 s |
| SWARM ROCKETS | LASER | the laser fires 3 homing rockets at up to 3 targets | each does 1/3 of the laser on bosses |
| LANCE | LASER | a straight beam (12 m radius, 1400 m, 0.9 s, follows your nose): every enemy in it takes one hit; bosses 1.5x | charges 50% slower, no homing |
| SLINGSHOT | SPIN | a spin gives 0.55 s of top-speed boost | spin cooldown 1.2 -> 1.6 s |
| FLARES | SPIN | a spin drops flares: enemies within 700 m chase and shoot the flares for 1.5 s ("?" over them) | aliens (hive skin, Queen) ignore flares; spin cooldown 2 s |
| OVERCHARGE | CORE | the laser charges 40% faster | the boost meter holds 65, not 100 |

A ring course's CYAN supercharge still fires the normal cyan chain laser (it overrides the LASER card for that one shot).

## Code
- `scripts/dogfight/df_cards.gd` (`DfCards`): the card list, slots, knobs, `offer()`.
- `DfGame`: `cards`, `card_offer`, `has_card / give_card / offer_cards / pick_card`, `laser_charge_time()`, `boost_cap()`, `_guns_step` (GUN cards), `_fire_rockets / _fire_lance / _lance_step / lance_line`, `_laser_hit(t, km)` (the laser's hit, shared), `_slug_burst`, `_on_spin` (SPIN cards), `flared / is_alien / _decoy` (FLARES: `_enemy_target` returns the decoy).
- `scripts/dogfight/df_card_pick.gd` (`DfCardPick`): the pick screen (baked pixel faces, foil shine, sparkles; tap, 1/2/3, arrows + Enter; 0.35 s input delay so a held tap does not pick) and the held-card chips next to the hex panel.
- `DfRender`: the LANCE beam (`_queue_beam` "lance"), slug / pellets / rockets, the "?" marks.
- Debug: `--dfcards=lance,flare` (hold cards from the start), `--dfpick` / `--dfpick=3` (the pick screen), `--dfdemo=cards` (the pick, then each card in action).

## Found while building
- The gun fired at most once per frame (each shot reset the cooldown). At 30 fps a 0.035 s Gatling was really 0.067 s. The Gatling now keeps the leftover time; the base gun is unchanged (its balance stays).
