# Shorts channel plan (draft, 2026-11-30)

T: "After you're done research for a shorts plan. I want to have a channel where I share these stories I find fascinating about many topics"

## 1. The numbers that set the plan (web research, 2026-11-30; most sources are third-party blogs, so check official pages before money decisions)
| Fact | Effect on the plan |
|---|---|
| YouTube Shorts pay about **$0.03-0.07 per 1,000 views** (creator keeps 45% of the pool). | 1M views = about $30-70. Shorts are a growth tool, not an income. |
| YouTube Partner Program: 1,000 subs + **10M Shorts views in 90 days**. Reported: **20M from 1 Feb 2027** for new applicants. | You will not reach 10M before February. Plan on the 20M bar, or on the long-form route (4,000 / 8,000 watch hours). |
| TikTok Creator Rewards pays only for videos **longer than 1 minute** (10k followers, 100k views in 30 days). | Keep every short at **61-70 s**. Both current shorts fit (65 s, 68 s). |
| YouTube "inauthentic content" (renamed July 2025): **mass-produced, templated** videos cannot monetize; checked per channel. AI tools are allowed. | Our pipeline is a template. Each video must have its own research, its own scenes, and a varied structure, or the channel gets flagged. |
| TikTok AI labels apply to **realistic** AI people and scenes. | Pixel art is not realistic, so no label is required. Still say "AI voice" in the bio. |
| An 18,000-channel study: channels where Shorts are 25-40% of uploads grow best; Shorts bring views but little watch time. | The money and the loyal audience are in long-form. Shorts feed it. |

## 1b. T's decision (2026-11-30): YouTube Shorts only
T: "Only shorts". One platform: YouTube Shorts. No TikTok, no Reels.
- **Length target: 35-50 s.** The TikTok 1-minute rule no longer applies, so cut for retention, not for payout. The 48 s Tetris cut is the model.
- **Posting can be automated now.** With one platform, the YouTube Data API upload (one Google OAuth app, approved once by T) makes the pipeline fully Claude-run, end to end. This moves to the top of the build list.
- Watch in YouTube Studio: "viewed vs swiped away" and average % viewed. A loop that works shows over 100%.

## 2. Recommended model
**One format, many topics.** "Many topics" alone is a weak signal for the algorithm and for viewers. The format is the brand: *true stories that sound fake, in pixel art, about 65 s, ending on a loop*. The topic can change (war, business, science, crime, sport) as long as the format stays the same.

**Flywheel:**
1. T finds a story and drops a link or a sentence in chat.
2. Claude checks the facts (at least 2 sources, listed in the story JSON), writes the script, builds or reuses a scene kit, renders, and checks the result (transcript, loudness, frames).
3. T reviews it on his phone. Claude uploads it to YouTube Shorts (after the upload app exists; until then T posts it).
4. Every 10th short becomes a 6-10 min long-form "deep cut" made from the same kits. This is the real monetization route.

**Cadence:** 3 shorts a week (Mon / Wed / Fri). This is about 1-2 hours of session time a week, plus T's review. Daily posting is possible, but quality and fact-checking get worse, and quality is what keeps the channel out of the "templated" bucket.

## 2b. T's decision (2026-11-30): a general channel, four set genres
T: "I do want a general channel but I will do a set genre of stories. Financial, political history, gaming, fables"

**The thread that ties them together: every story is told as a fable.** Fables are one genre and also the frame for the other three. Each short ends on a 1-second **moral card** ("THE MORAL: ..."), then loops. A banker, a president, a game dev and a fox then feel like one channel, not four.

| Genre | Story type | Scene kit to build | Rules |
|---|---|---|---|
| Financial | Fortunes made or lost by one decision (the Denny's booth, the $1 Bitcoin pizza) | office, trading floor, money stack, bank vault (reuse chart, phone, diner) | Story, never advice. No "you should buy". YouTube does not monetize AI personas that pose as financial experts. |
| Political history | Turning points from 25+ years ago (one person, one choice) | map with a moving route, podium / chamber, crowd, telegram (reuse news, paper) | No current elections, no living politicians as the main character. Advertisers avoid "controversial issues". |
| Gaming | How games and studios were made, saved or killed | arcade, dev desk + CRT, cartridge, studio office | Draw original look-alikes, never copy a game's characters or art. Best fit for the pixel style and for Cadavire. |
| Fables | Aesop and other public-domain fables, retold in 65 s | forest, animals (fox, crow, tortoise, hare, ant, grasshopper) | Aesop is public domain; modern studio versions are not. The animals need T's art. |

**Rotation:** 4 shorts a week, one per genre (Mon financial, Tue gaming, Thu political history, Sat fable). If that is too much, drop to 3 and let fables run every other week.
**Order to build kits:** gaming (best art fit, lowest risk) -> fables (needs T's animals) -> financial (mostly reuse) -> political history (map kit is the big one).

## 3. What to build next (pipeline)
| Item | Why | Size |
|---|---|---|
| Generic scene kits: city street, office, courtroom, lab, sea / ship, space, map with a moving route | Most stories reuse these. A new story then needs 1-2 custom props, not a full kit. | 1 kit per session |
| T's face set (Illustrator / Photoshop, 5-8 heads + expressions, imported as pixel sprites) | The faces are the weakest art. Real hand-drawn style is also the best defense against "AI slop" and "inauthentic" flags. | T's art + 1 session to wire |
| A `story` checklist in the JSON: sources, living-person flag, claims list | Living people = defamation risk (the Jensen short). | Small |
| YouTube upload via the Data API (needs a Google Cloud OAuth app; T approves it once) | Removes the manual step for one platform. | 1 session |
| Thumbnail / first-frame card generator | The first frame works as a thumbnail on Shorts and TikTok. | Small |
| Long-form mode (16:9, chapters, slower pace) | The money route. | 2 sessions |

## 4. Metrics and the kill rule
- Watch per short: **viewed vs swiped away** (YouTube Studio) above 70%; **average % viewed** above 90% (with a loop, it can be over 100%).
- Subscribers per 1,000 views. This tells you whether the format builds an audience or only collects views.
- **Kill rule:** after 30 shorts (about 10 weeks), compare the best 5 with the worst 5. Keep the topic types of the best 5 and drop the rest. If no short beats 10k views by then, change the format (hook style, length or art), not the topics.

## 5. Risks (hostile audit)
1. **"Many topics" vs. scene cost.** Every new topic needs new art. Without the generic kits, each short takes a full session. Build kits before you increase the cadence.
2. **Templated = demonetized.** The loop ending, the word captions and the music bed are the same in every video. YouTube reviews the whole channel. Vary the structure (cold open, countdown, "two versions" format) and keep the research visible.
3. **Living people.** News stories about real people with allegations (Jensen) give fast views and the highest legal risk. Rule: report only what at least two outlets confirm, call allegations "reports", and never invent dialogue for a living person.
4. **The money does not add up from Shorts alone.** 3 shorts a week at a strong 200k views each = about 2.6M views a quarter = about $100-180 a quarter. Only long-form or the funnel to your game makes this worth it.
6. **Four genres split the audience.** A viewer who subscribed for gaming may skip the political history. YouTube reads that as a weak channel. Watch subscribers per 1,000 views per genre. After 30 shorts, drop the genre that brings the fewest subscribers, even if its view counts are high.
7. **Political history has the lowest pay and the highest heat.** Advertisers avoid it, and the comments turn into fights. Keep it to old, settled stories.
5. **Contrary model (T chose the general channel; kept for the record):** do not make a general channel. Make **"the history of games and the people who made them"** in your pixel style. It is one niche, the art fits it better, the audience overlaps with Cadavire, and the channel then markets your game for free.
