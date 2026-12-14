# Skate runs: out of bounds, laps, the ghost, the run data

T (2026-12-14): "rails magnet pulling, out of bounds and add a ghost function that you could tap the data from", then "should show device played on", then "not to player to backend". T picked "Less pull (it is a bug)" for the rails and "Your Ubuntu server" for the backend.

Code: `scripts/skate/skate_run.gd` (`SkateRun`, one node in the skate scene). Server: `tools/run_server/` (its README has the install command).

## The system

```
board.step() -> SkateRun.tick()
                 |- progress index on THE CIRCUIT plan (windowed nearest, y x2: stacked roads)
                 |- OUT OF BOUNDS ---- out_of_bounds(pos, dir) -> scene: place + bail costs + "OUT OF BOUNDS"
                 |- LAPS ------------- lap_done(time, best) -> "NEW BEST" / "LAP"; best lap = GHOST (user://)
                 |- 10 Hz rows + events
                 '- every 60 s: chunk -> queue (user://skate_runs) -> POST to RUNS_URL (T's server)
```

## Knobs (`SkateRun`)

| Knob | Value | What it does |
|---|---|---|
| `OOB_MARGIN` | 10 m | Out = this far past the road edge. The walls stand at the edge. |
| `OOB_DROP` | 12 m | Out = this far under the road you were on. |
| `OOB_GRACE` | 0.5 s | Time out before the respawn: a wide air can come back. |
| `KILL_Y` | -30 m | Any map: under this = out. The park and the bean use only this. |
| `RESPAWN_BACK` | 6 m | The board comes back this far behind the last safe point. |
| `RESPAWN_SPEED_K` | 0.6 | x the AUTO cruise after a respawn. |
| `LAP_COVER` | 0.85 | Share of the lap to ride before START counts again (no short cuts). |
| `START_GRACE` | 40 m | A spawn this close past START starts the lap clock at once. |
| `SAMPLE_HZ` / `CHUNK_S` | 10 / 60 s | Row rate; one upload a minute (and one at an app switch). |
| `RUNS_URL` | "" | T's server. Empty = chunks wait in the device queue (`QUEUE_MAX` 40). |

- Out of bounds is judged on the road you WERE on (horizontal nearest within 15 m of the last index). A fall must not let the progress index jump to a lower road ahead.
- Never out on a SCRIPTED LINE or on a rail.
- The cost is a bail's cost: FLOW keeps half, BOOST halves, and the combo is lost (`SkateBoard.out_of_bounds_cost()`).

## Laps and the ghost

- Laps exist only on THE CIRCUIT: it is the only map with one route. START is the lap line.
- The HUD shows `LAP n  m:ss.cc` and `BEST m:ss.cc  -0.42` at the top right. The delta is your lap time minus the best lap's time at this point of the lap.
- The GHOST is the best lap, drawn as T's rider in flat see-through cyan. It never collides. The file is `user://skate_ghost_circuit.json`. A ghost from an older map is ignored (the plan length changed).
- Lap 1 starts from a standstill, so it is slow, and laps 2+ are flying laps. The best lap is almost always a flying lap.

## The chunk (what the server stores)

```
{ "v": 1, "kind": "chunk" | "end", "session": "<hex>", "seq": 0, "map": "circuit",
  "started": <unix>, "sent_at": <unix>, "t0": 0.0, "t1": 60.0,
  "device": { "os", "model", "screen", "window", "scale", "touch", "gpu", "gpu_vendor", "renderer", "engine",
              web only: "web": {"ua", "platform", "dpr", "sw", "sh", "touch", "cores", "mem"},
              desktop only: "cpu", "cores" },
  "perf": { "fps_avg", "fps_min" },            (the first 2 s of load do not count)
  "best": 55.75 | null,
  "laps": [ {"n", "time", "best"} ],
  "cols": ["t","x","y","z","yaw","speed","flags","flow","boost","idx"],
  "rows": [[...], ...],                         (10 a second)
  "events": [[t, "land", clean, grade, rank, air], [t, "bail"], [t, "oob", x, y, z], [t, "boost"],
             [t, "drift", tier], [t, "grind", kind, rail, dist], [t, "wall", into], [t, "hoop", link, done],
             [t, "bank", points, mult, names], [t, "lost", names], [t, "lap_start"], [t, "lap", n, time, best]] }
```

`flags` bits: 1 ground, 2 grind, 4 drift, 8 boost, 16 bail, 32 scripted line. The server drops `key` and adds `received_at`. No IP address is stored.

## Privacy

- The device info goes to the server only. Nothing on screen shows it.
- No account, name or email is in a chunk. The session id is random for each play.

## Flags

- `--skruns=URL` (desktop) or `?runs=URL` (web): send to this URL (overrides `RUNS_URL`).
- `--skrundump=DIR`: also write each chunk to DIR (local analysis).
- `--skoobtest`: the demo throws the board off the road once (a frame check).
- Demos never write the player's ghost or queue, and send only with `--skruns`.

## Tests (`tests/skate_test.gd` `_checks_run`)

One timed lap = one lap and a NEW BEST. The centre line never trips out of bounds (the ledge drop included). The ghost replays on its line, and the live delta at the same pace is ~0. A scripted line is never out; 30 m off the road is out once; the respawn is a few metres back, facing the course; 20 m under the road is out. A back-up over START is not a lap. A map with no route uses KILL_Y only. The chunk has its rows, its events (lap, oob) and the device; it is plain JSON; with no URL it waits in the queue. Also checked by hand: a local `run_server.py` took 2 chunks from a headless demo; a read without the token got 401; a wrong key got 400; CORS names only the GitHub Pages origin.
