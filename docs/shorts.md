# Shorts pipeline (fully Claude-run vertical videos)

T: "I want to break down what he's using to make generated videos cause a lot of short stories are very viral right now" / "no it needs to be fully claude run" / visuals: "Claude pixel art" / location: "Folder in Cadbeta" / voice: "george".

## What it does
One story JSON in, one finished 1080x1920 / 30 fps / -14 LUFS MP4 out. No human step and no paid API.

| Stage | Tool | File |
|---|---|---|
| Script | Claude writes `stories/<name>.json` (formula below) | `tools/shorts/stories/` |
| Voice | Kokoro 82M (ONNX, local), voice `bm_george`, speed 1.05 | `make_short.py tts()` |
| Word timing | faster-whisper `small.en` word timestamps; fallback = spread by letters | `align()` |
| Pictures | Pixel art drawn by code at 180x320, scaled 6x nearest | `scenes.py` |
| Captions | One word at a time, own 5x7 bold pixel font, colour per keyword, pop on entry | `pixfont.py` |
| Music | Generated pad + sub (tense Dm-Bb-Gm-A, then warm Bb-F-C-Dm from `warm_line`), 50 bpm heart pulse in the tense part, ducked under the voice | `audio.py` |
| SFX | Generated: whoosh, thud, boom, ding, riser, tick, mg; prop-engine drone under flight shots | `audio.py` |
| Mix / export | Two-pass ffmpeg loudnorm (-14 LUFS, TP -1.5), x264 CRF 16, AAC 192k, + `.srt` | `main()` |

Run: `bash tools/shorts/setup.sh` once, then `python3 tools/shorts/make_short.py tools/shorts/stories/higher_call.json`. Output in `build/shorts/` (ignored). `--still=1,3.5` writes PNG stills only (fast art check). The voice clips and timeline are cached, so art-only changes re-render in about 1 min.

## Story JSON knobs
- Top: `voice`, `speed`, `warm_line` (music turns warm here), `music_vol` (0.16), `engine_vol`, `sfx_vol` per name, `lead`, `tail`.
- Line: `text` (captions), `say` (what the voice reads, e.g. "B seventeen" for "B-17"), `hl` {word: red|yellow|cyan|green|white}, `pause` (extra seconds after).
- Shot: `at` (caption word index where the cut lands), `scene`, `cam` [cx, cy, z0, z1] or 6 values (from/to), `ease`, `punch` (zoom kick on the cut, default on), `flash` (default on), `fx` (`ring:x:y:r`, `shake`, `lines`, `vignette`), `sfx` (`name` or `name:offset`), `pal` (day | dusk | memory | dark), `card`, `title`.
- Scenes: `sky bomber fighter_in escort peel gunsight parachute duo portrait pair paper medal`. Portrait `who`: stigler, brown, commander, old_brown, old_stigler; `expr`: neutral stern sad wide smile; `salute` (start point 0..1); `bg: cockpit`; `talk`; `gaze`.

## The viral formula (from T's reference video, 2026-11-29)
1. Paradox hook in the first 4 s.
2. Lines of 1-8 words, ~3 words/s, 0.3 s gaps.
3. A callback (an image or phrase that comes back changed).
4. A pattern break near 70% ("So he does the strangest thing...").
5. **Loop ending:** the last line runs straight into the first line, and the last shot matches the first, so a replay feels seamless.
6. A cut every ~1.1-2 s, a whoosh on cuts, a ring on the detail the voice names.

## First short: `higher_call.json` (67.8 s, 36 shots)
Franz Stigler escorts Charlie Brown's B-17 "Ye Olde Pub" out of Germany, 20 Dec 1943. Loop: "...neither man ever forgot the moment" -> "He had the bomber dead in his sights."
Checked: the final mix transcribes word for word; -14.2 LUFS, true peak -1.3 dB; frames looked at every 2.5 s.
Fact risk: "one more kill and he wins the Knight's Cross" is the popular telling. Some sources give a different count. Check before you post.

## Limits
- Posting is NOT automatic: TikTok / Instagram need an approved developer app for API upload. YouTube Shorts can be automated with a Google OAuth app (not built).
- Art is code: each new story needs new scenes or reuse of these. The faces share one base, so young Brown and Stigler differ only by headset / goggles / collar.
- Render: ~1 min for 68 s on this container (2 cores).

## Second short: `booth_waiting.json` (64.6 s, 28 shots)
T: "do a short about nvidia ceo getting his job back and dennys honoring him".
Jensen Huang: Denny's dishwasher at 15 -> Nvidia planned in a San Jose Denny's booth (1993) -> plaque (2023) -> resigns and the plaque comes down (Nov 12 2026) -> reinstated after the President weighs in (Nov 23) -> plaque back up, Denny's posts "Jensen, your booth is waiting" and gets roasted. Loop: "He's still the kid who..." -> "He started out washing dishes at Denny's."
- Scene kit `scenes_diner.py` (registers into `scenes.EXTRA`; every `scenes_*.py` loads by itself): `diner_ext booth plaque sink cups chart phone news board`. Kits get shot-local time in `a["_t"]`.
- New people: `jensen` (leather jacket, glasses), `teen_jensen` (apron), `friend1`, `friend2`. `person()` now has `hair`, `apron`, `leather`.
- Sources are listed in the story JSON (`sources`). The allegations are said only as "reports about his personal life". No details, no names.
- Checked: transcript word for word, -14.2 LUFS, peak -1.5 dB, frames every 2.5 s.

## Third short: `tetris_zero.json` (73.4 s, 28 shots, genre: gaming)
T: "Yes do Tetris creator and follow his shares and his story and mention how the movie falsifies some thing".
Pajitnov builds Tetris (1984) -> the state owns it -> rights war (Atari, Nintendo, Maxwell) -> Rogers wins the handheld deal -> Pajitnov's share: zero -> USSR falls, he moves to the US -> rights return mid-90s, he and Rogers own The Tetris Company -> the 2023 film: the airport car chase never happened, the KGB villain was invented, the screenwriter calls some of it "a fabrication" -> moral card "OWN WHAT YOU MAKE."
- Scene kit `scenes_gaming.py`: `crt` (text-mode blocks), `lab`, `moscow`, `stamp` (slam stamp), `tug`, `handheld` (generic, no logo; `n` = many), `card` (big text / moral card), `flag`, `plane`, `cinema` (chase / villain + stamp), `duo_people`. People: alexey, alexey_old, henk, coworker1-3. `person()` has `beard`, `mustache`. Font: `[ ] < >`.
- Story JSON now carries `genre`, `sources` and `claims` (each claim with its sources).
- Not claimed: Pajitnov's exact share percentage (not public). Release years given as "mid-nineties" (sources say 1995 or 1996).
- Checked: transcript, -14.2 LUFS, peak -1.4 dB, frames every 2.5 s. Note: the voice says "Henk" so that whisper hears "Hank"; T to judge by ear.
- **Tightened (T: "Tighten it"):** 73.4 s -> 48.4 s, 11 lines. The movie hook moved to the first line ("The Tetris movie made things up. The real story is worse."). Cut: the screenwriter line, the "Soviet Academy" detail, the Game Boy bundle line. "Pajitnov" now transcribes right; "Henk" (spoken as "Henck") still transcribes as "Hank".
- Trade-off: 48 s is under TikTok's 1-minute payout rule. Fine for YouTube Shorts and Reels.

## Channel icon (2026-11-30)
T: "Also make a detective character icon In the style with a mask and a magnifying glass".
`tools/shorts/brand/make_icon.py` -> `icon_800.png` (YouTube profile size, 8x nearest from 100x100), `icon_100.png`, `icon_circle_preview.png`. Fedora with a red band, blank full-face mask (no eyes, no mouth; T: "Full face mask no eyes"), trench coat, brass magnifying glass, dusk bands + noir skyline. Reads at 48 px.

## Fourth short: `nms_comeback.json` (47.2 s, 18 shots, genre: gaming)
T: "Video about no man sky".
2016 "a lie" -> 18 quintillion planets promised -> empty worlds, no multiplayer -> death threats, bomb warnings -> UK ASA: ads not misleading -> Murray admits mistakes, team keeps working -> 2018 free multiplayer -> 40 major updates, all free -> 10th birthday (Cosmos, Sept 2026): own a space station -> recent Steam reviews overwhelmingly positive -> moral "DELIVER, DON'T DEFEND."
- Scene kit `scenes_space.py`: `space` (ships = squad), `planets` (multiplying), `surface` (astronaut, tumbleweed), `station` (owned), `counter` (count-up of update tiles), `reviews` (bars, no fake data labels), `studio`. Person: `sean`.
- Not used (unverified): "Murray went silent", the 2013 office flood. The review bar chart is illustrative, unlabeled.
- Fixes: stamps now default to scale 2 (auto-fit); phone avatar letter = first letter of `handle`.
- Trap: the check pipeline filtered lines with `grep -v -i warn`, which also deleted the transcript ("bomb warnings"). Filter `userwarning` instead.

## Fifth short: `petrov.json` (48.4 s, 22 shots, genre: political history)
T: "Stanislov petrov is another easy one" / "Yes do Petrov".
Hook "5 NUKES ON|HIS SCREEN" -> "But he called it a false alarm." -> Sept 1983, Soviet bunker -> alarm: one missile, then five -> he must report it; that could start a war -> but a real first strike = hundreds, and ground radar sees nothing -> he reports a malfunction -> minutes pass, nothing hits -> cause: sunlight on clouds -> but his reward: a reprimand for logbook errors -> 1998: the world learns his name -> "no hero, just the right man on shift" -> moral "DOUBT THE MACHINE."
- Scene kit `scenes_cold.py`: `bunker` (wall map, LAUNCH banner, officer from behind, red alarm wash), `warmap` (close map, missile arcs, `steps` = [[time, count], ...], count box under the caption row), `scope` (ground radar sweep, "NO TARGETS"), `sat` (sun -> cloud glint -> satellite "LAUNCH?"), `duty` (portrait in the bunker, `alarm`, `phone`), `clock` (fast digital timer, `from`, `rate`). People: `petrov`, `petrov_old`.
- New SFX `alarm` (two-tone klaxon, low-passed) in `audio.py`.
- Cut for length: the KAL 007 airliner context (kept in `claims`). Wording kept safe: "could start a war" (he could not launch; his report went up the chain), the 50-50 quote not used (wording differs between outlets).
- Fixes from the stills: "100S" read as "1005" -> "HUNDREDS / NOT FIVE"; the "1998" title covered the eyes -> top card; "His orders: report it up" transcribed as "reported up" -> "He must report it."
