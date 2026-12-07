# Shorts method v2 (research-based, 2026-11-30)

T: "No refine our methods and do more research" / "Improve".

## What the research says (sources: YouTube Studio docs via creator blogs, Jenny Hoyos talks; most are secondary, treat numbers as rough)
| Finding | Change in the pipeline |
|---|---|
| The swipe decision happens in under a second; the first frame must make sense **on mute**. | `hook` headline (story JSON): 2 rows, max 12 characters each, yellow on a dark band, on screen 0-2.6 s, pops in on frame 0 (motion). |
| Hook under ~3-4 s, and it must foreshadow the payoff. | The hook is its own short line. Checker warns if line 0 runs over 4.5 s. |
| Story engine = "but / so" (conflict, then result). | Checker warns on a stretch over 12 s with no turn word (but, so, then, until, yet, instead, now). |
| Pacing: fast hook, medium middle, a peak, fast end; payoff short, do not over-deliver. | Length target 35-50 s (checker). The moral card sits on the last spoken words, never after them. |
| On-mute viewers read phrases, not single words. | **Phrase captions**: 1-3 word chunks; spoken words white, current word coloured + pop, next words grey. |
| A flat AI voice tires listeners (weak data). | Per-line `speed` in the story JSON (hooks faster, reveals slower). |
| Title must add context, not repeat the screen; short description; 3 hashtags; sources build trust. | `yt` block in the story JSON -> `build/shorts/<name>.yt.json` (title, description + sources, 3 hashtags, category). Ready for the upload Action. |
| Two different numbers: **viewed vs swiped** (hook problem) and **average % viewed** (story problem). | Read them separately in YouTube Studio. Low viewed-rate = rewrite the hook only. Good viewed-rate + low % viewed = fix the middle. |

## Checker output now (`[lint]` line on every run)
| Story | Before | After |
|---|---|---|
| tetris_zero | hook 5.5 s, 20 s no turn | ok, 49.3 s |
| nms_comeback | hook 6.4 s, 28 s no turn | 48.0 s, one 13 s stretch |
| booth_waiting | 64.6 s, hook 7.2 s, 26 s no turn | 52.7 s, one 12 s stretch |
| higher_call | 67.8 s, 22 s no turn | not rewritten yet (needs a full cut) |
| petrov (new) | - | ok, 48.4 s |

## Story queue (T)
- ✅ **Stanislav Petrov** (1983 false missile alarm): `petrov.json`, 48.4 s, lint ok. Kit `scenes_cold.py`.
- **Cuban Missile Crisis / failed attempts on Castro.** Political history. Fact trap: the "638 attempts" figure comes from Cuba's own former intelligence chief; the US Senate (Church Committee, 1975) documented far fewer, about eight plots. Say which source says what.
