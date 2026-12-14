class_name SkateRun
extends Node
## THE RUN (T 2026-12-14: "rails magnet pulling, out of bounds and add a ghost function that you could
## tap the data from", then "should show device played on", "not to player to backend").
## One node, four jobs, all fed by tick() after the board steps:
##   OUT OF BOUNDS  off the road past its walls, under it, or under KILL_Y = out: after OOB_GRACE the
##                  scene puts the board back at the last SAFE road point (emits out_of_bounds).
##   LAPS           a progress index along the route (THE CIRCUIT plan); crossing START after covering
##                  LAP_COVER of the lap = a lap. The BEST lap is the GHOST (saved on the device).
##   TELEMETRY      SAMPLE_HZ rows + events, cut into CHUNK_S chunks.
##   BACKEND        each chunk (with the DEVICE info) goes to T's server (tools/run_server/). The player
##                  never sees the device info or the upload. No URL / no network = the chunk waits in
##                  a queue on the device (QUEUE_MAX) and goes with the next good upload.
## Knobs: the constants. Data shape: docs/skate-runs.md.

signal out_of_bounds(pos: Vector3, dir: Vector3)
signal lap_done(time: float, is_best: bool)

const OOB_MARGIN := 10.0        # m past the road edge (the walls stand at the edge) = out
const OOB_DROP := 12.0          # m under the road = out (fell off a bridge / a dome edge)
const OOB_GRACE := 0.5          # s out before the respawn (a wide air can come back)
const KILL_Y := -30.0           # any map: under this = out
const SAFE_EVERY := 0.3         # s between safe-point saves (grounded, on the road, no bail)
const SAFE_IN := 2.0            # m inside the road edge for a safe point
const RESPAWN_BACK := 6         # plan points (m) behind the safe point: the board comes back on a straight bit
const RESPAWN_SPEED_K := 0.6    # x the AUTO cruise after a respawn
const SAMPLE_HZ := 10.0
const CHUNK_S := 60.0
const START_GRACE := 40         # plan points past START: a spawn here starts the lap clock at once
const PERF_AFTER := 2.0         # s: the load frames do not count in the fps numbers
const LAP_COVER := 0.85         # share of the lap to cover before START counts as a lap (no short cuts)
const WIN_BACK := 25            # progress search window (plan points) behind ...
const WIN_FWD := 90             # ... and ahead (stacked roads: never a whole-lap search after the first)
const SAMPLE_W := 10            # row: t x y z yaw speed flags flow boost idx
const GHOST_W := 6              # row: t x y z yaw idx
const COLS := ["t", "x", "y", "z", "yaw", "speed", "flags", "flow", "boost", "idx"]
const FLAG_GROUND := 1
const FLAG_GRIND := 2
const FLAG_DRIFT := 4
const FLAG_BOOST := 8
const FLAG_BAIL := 16
const FLAG_LINE := 32
const RUNS_URL := ""            # T's server, e.g. "https://example.org/runs" (set once T's server is up)
const RUNS_KEY := "cadavire-skate-v1"   # a public tag the server checks (NOT a secret: it ships in the page)
const QUEUE_MAX := 40           # chunks kept on the device while there is no URL / no network
const QUEUE_DIR := "user://skate_runs"
const GHOST_FILE := "user://skate_ghost_%s.json"

var map := "park"
var pts := PackedVector3Array()   # the route (THE CIRCUIT plan); empty = no laps, no road test (KILL_Y only)
var half_w := Callable()          # (i) -> road half width at plan index i
var start_i := 0
var idx := -1                     # progress index on pts
var covered := 0                  # plan points ridden forward this lap
var lap_n := 0                    # laps done
var lap_on := false
var lap_t := 0.0
var best := INF
var ghost := PackedFloat32Array() # the best lap: GHOST_W rows
var _ghost_at := PackedFloat32Array()   # the best lap's time at each plan index (the live delta)
var _lap_rows := PackedFloat32Array()
var t := 0.0                      # the run clock (sim seconds)
var _out_t := 0.0
var _safe_i := -1
var _safe_t := 0.0
var _sample_t := 0.0
var samples := PackedFloat32Array()
var events: Array = []
var laps: Array = []              # laps finished in this chunk
var _chunk_t0 := 0.0
var seq := 0
var session := ""
var started := 0
var url := RUNS_URL
var dump_dir := ""                # --skrundump=DIR (desktop): each chunk is also written here
var save_ghost := true            # tests turn it off (no user:// writes)
var device := {}
var sent := 0                     # chunks the server took
var queued := 0                   # chunks waiting on the device
var _fps_sum := 0.0
var _fps_n := 0
var _fps_min := INF
var _http: HTTPRequest
var _busy := false
var _b: SkateBoard

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_sent)

## Hook a board (+ its score) and a route. pts empty = a map with no laps (the park / the bean).
func attach(b: SkateBoard, score: SkateScore, map_name: String, route := PackedVector3Array(), start := 0, hw := Callable()) -> void:
	_b = b
	map = map_name
	pts = route
	start_i = start
	half_w = hw
	session = "%x%x" % [Time.get_unix_time_from_system(), randi()]
	started = int(Time.get_unix_time_from_system())
	device = device_info()
	_load_ghost()
	b.landed.connect(func(clean, info): _event(["land", clean, info.get("grade", ""), info.get("rank", ""), snappedf(info.get("air", 0.0), 0.01)]))
	b.bailed.connect(func(): _event(["bail"]))
	b.boosted.connect(func(): _event(["boost"]))
	b.drift_boosted.connect(func(tier): _event(["drift", tier]))
	b.grind_ended.connect(func(info): _event(["grind", info.get("kind", ""), info.get("name", ""), snappedf(info.get("dist", 0.0), 0.1)]))
	b.wall_glanced.connect(func(into): _event(["wall", snappedf(into, 0.1)]))
	b.hoop_passed.connect(func(_c, link, done): _event(["hoop", link, done]))
	score.banked.connect(func(pts_, names, mult): _event(["bank", pts_, mult, names]))
	score.lost.connect(func(names): _event(["lost", names]))

func _event(e: Array) -> void:
	e.insert(0, snappedf(t, 0.01))
	events.append(e)

## Call once per physics tick, after board.step().
func tick(dt: float, b: SkateBoard) -> void:
	feed(dt, b, b.global_position)

## tick() with the position given (tests drive it with made-up positions).
func feed(dt: float, b: SkateBoard, p: Vector3) -> void:
	t += dt
	lap_t += dt
	var old := idx
	var out := _is_out(b, p, old)                 # judged on the road you were on (a fall must not jump ahead)
	if not out:
		_track(p)
	if old < 0 and idx >= 0 and posmod(idx - start_i, pts.size()) < START_GRACE:
		lap_on = true                             # spawned on the start straight: the clock runs from the spawn
		lap_t = 0.0
		covered = posmod(idx - start_i, pts.size())
		_event(["lap_start"])
	if old >= 0 and idx >= 0 and not pts.is_empty():
		var n := pts.size()
		var di := posmod(idx - old + n / 2, n) - n / 2   # wrapped step (the ledge drop: last -> 0)
		if di > 0:
			covered += di
			if posmod(start_i - old, n) <= di and posmod(start_i - old, n) > 0:
				_cross_start()
	_oob(dt, b, p, out)
	_sample_t -= dt
	if _sample_t <= 0.0:
		_sample_t += 1.0 / SAMPLE_HZ
		_sample(b, p)
	var fps := Engine.get_frames_per_second()
	if fps > 0.0 and t > PERF_AFTER:
		_fps_sum += fps
		_fps_n += 1
		_fps_min = minf(_fps_min, fps)
	if t - _chunk_t0 >= CHUNK_S:
		flush("chunk")

# ------------------------------------------------------------------ progress + laps
func _track(p: Vector3) -> void:
	if pts.is_empty():
		return
	var n := pts.size()
	var best_d := INF
	var pick := idx
	var lo := 0
	var hi := n - 1
	if idx >= 0:
		lo = idx - WIN_BACK
		hi = idx + WIN_FWD
	for k in range(lo, hi + 1):
		var i := posmod(k, n)
		var q := pts[i]
		var d := Vector3(q.x - p.x, (q.y - p.y) * 2.0, q.z - p.z).length_squared()
		if d < best_d:
			best_d = d
			pick = i
	idx = pick

func _cross_start() -> void:
	if not lap_on:
		lap_on = true
		lap_t = 0.0
		covered = 0
		_lap_rows = PackedFloat32Array()
		_event(["lap_start"])
		return
	if covered < int(LAP_COVER * pts.size()):
		return                                    # came back over START (a respawn, a wrong way): not a lap
	var time := lap_t
	lap_n += 1
	var is_best := time < best
	laps.append({"n": lap_n, "time": snappedf(time, 0.001), "best": is_best})
	_event(["lap", lap_n, snappedf(time, 0.001), is_best])
	if is_best:
		best = time
		ghost = _lap_rows
		_index_ghost()
		_save_ghost()
	lap_done.emit(time, is_best)
	lap_t = 0.0
	covered = 0
	_lap_rows = PackedFloat32Array()

## The live delta to the ghost at this point of the lap (s, + = slower). NAN = no ghost.
func delta() -> float:
	if not lap_on or idx < 0 or _ghost_at.is_empty() or _ghost_at[idx] < 0.0:
		return NAN
	return lap_t - _ghost_at[idx]

func _index_ghost() -> void:
	_ghost_at = PackedFloat32Array()
	_ghost_at.resize(pts.size())
	_ghost_at.fill(-1.0)
	for r in ghost.size() / GHOST_W:
		var gi := int(ghost[r * GHOST_W + 5])
		if gi >= 0 and gi < pts.size() and _ghost_at[gi] < 0.0:
			_ghost_at[gi] = ghost[r * GHOST_W]
	var last := -1.0
	for i in pts.size():                          # fill gaps (a fast air skips plan points)
		var k := posmod(start_i + i, pts.size())
		if _ghost_at[k] < 0.0:
			_ghost_at[k] = last
		else:
			last = _ghost_at[k]

## The ghost's pose at lap time lt: {ok, pos, yaw}.
func ghost_pose(lt: float) -> Dictionary:
	var rows := ghost.size() / GHOST_W
	if rows < 2 or lt > ghost[(rows - 1) * GHOST_W]:
		return {"ok": false}
	var lo := 0
	var hi := rows - 1
	while hi - lo > 1:                            # binary search on time
		var mid := (lo + hi) / 2
		if ghost[mid * GHOST_W] <= lt:
			lo = mid
		else:
			hi = mid
	var a := lo * GHOST_W
	var b := hi * GHOST_W
	var span := maxf(ghost[b] - ghost[a], 0.0001)
	var k := clampf((lt - ghost[a]) / span, 0.0, 1.0)
	var pa := Vector3(ghost[a + 1], ghost[a + 2], ghost[a + 3])
	var pb := Vector3(ghost[b + 1], ghost[b + 2], ghost[b + 3])
	return {"ok": true, "pos": pa.lerp(pb, k), "yaw": lerp_angle(ghost[a + 4], ghost[b + 4], k)}

# ------------------------------------------------------------------ out of bounds
const NEAR_WIN := 15            # plan points around the last progress index for the road-under-you test
var _near := -1                 # that road point (horizontal nearest)
var _on_road := false

## Out = under KILL_Y, or (not on a set line / a rail) past the road's walls or far under the road
## you were on. Uses the HORIZONTAL nearest point around the last index: a fall keeps its road.
func _is_out(b: SkateBoard, p: Vector3, around: int) -> bool:
	_on_road = false
	if p.y < KILL_Y:
		return true
	if pts.is_empty() or around < 0:
		return false
	var n := pts.size()
	var bd := INF
	for k in range(around - NEAR_WIN, around + NEAR_WIN + 1):
		var i := posmod(k, n)
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			_near = i
	var c := pts[_near]
	var hw: float = half_w.call(_near) if half_w.is_valid() else 8.0
	var off := sqrt(bd)
	_on_road = off < hw - SAFE_IN and absf(p.y - c.y) < 3.0
	if b.on_line or b.grinding:
		return false
	return off > hw + OOB_MARGIN or p.y < c.y - OOB_DROP

func _oob(dt: float, b: SkateBoard, p: Vector3, out: bool) -> void:
	var on_road := _on_road
	_safe_t -= dt
	if on_road and b.grounded and b.bail_t <= 0.0 and _safe_t <= 0.0:
		_safe_t = SAFE_EVERY
		_safe_i = _near
	_out_t = _out_t + dt if out else 0.0
	if _out_t >= OOB_GRACE:
		_out_t = 0.0
		var ri := posmod(_safe_i - RESPAWN_BACK, pts.size()) if _safe_i >= 0 and not pts.is_empty() else -1
		_event(["oob", snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)])
		if ri >= 0:
			idx = ri
			var d := (pts[posmod(ri + 2, pts.size())] - pts[posmod(ri - 2, pts.size())])
			out_of_bounds.emit(pts[ri], Vector3(d.x, 0.0, d.z).normalized())
		else:
			out_of_bounds.emit(Vector3.INF, Vector3.ZERO)   # no route: the scene resets to its spot

# ------------------------------------------------------------------ telemetry
func _sample(b: SkateBoard, p: Vector3) -> void:
	var nose := -b.board.z
	var yaw := Vector2(nose.x, nose.z).angle()
	var f := 0
	if b.grounded:
		f |= FLAG_GROUND
	if b.grinding:
		f |= FLAG_GRIND
	if b.drifting:
		f |= FLAG_DRIFT
	if b.boost_t > 0.0:
		f |= FLAG_BOOST
	if b.bail_t > 0.0:
		f |= FLAG_BAIL
	if b.on_line:
		f |= FLAG_LINE
	samples.append_array(PackedFloat32Array([t, p.x, p.y, p.z, yaw, b.speed(), f, b.flow, b.boost_gauge, idx]))
	if lap_on:
		_lap_rows.append_array(PackedFloat32Array([lap_t, p.x, p.y, p.z, yaw, idx]))

## The chunk as a Dictionary (what goes to the server).
func chunk(kind: String) -> Dictionary:
	var rows := []
	for r in samples.size() / SAMPLE_W:
		var row := []
		for c in SAMPLE_W:
			var v := samples[r * SAMPLE_W + c]
			row.append(int(v) if c == 6 or c == 9 else snappedf(v, 0.01))
		rows.append(row)
	return {
		"key": RUNS_KEY, "v": 1, "kind": kind, "session": session, "seq": seq, "map": map,
		"started": started, "sent_at": int(Time.get_unix_time_from_system()),
		"t0": snappedf(_chunk_t0, 0.01), "t1": snappedf(t, 0.01),
		"device": device,
		"perf": {"fps_avg": snappedf(_fps_sum / maxf(_fps_n, 1), 0.1), "fps_min": snappedf(_fps_min if _fps_min < INF else 0.0, 0.1)},
		"best": snappedf(best, 0.001) if best < INF else null,
		"laps": laps, "cols": COLS, "rows": rows, "events": events,
	}

## Cut a chunk and send it (or queue it). kind: "chunk" (every CHUNK_S) / "end" (the scene closes).
func flush(kind := "chunk") -> void:
	if samples.is_empty() and events.is_empty():
		return
	var body := JSON.stringify(chunk(kind))
	seq += 1
	_chunk_t0 = t
	samples = PackedFloat32Array()
	events = []
	laps = []
	_fps_sum = 0.0
	_fps_n = 0
	_fps_min = INF
	if dump_dir != "":
		var f := FileAccess.open(dump_dir.path_join("%s_%03d.json" % [session, seq - 1]), FileAccess.WRITE)
		if f:
			f.store_string(body)
	_enqueue(body)
	_pump()

func _enqueue(body: String) -> void:
	if not save_ghost:                            # tests: memory only
		_mem_queue.append(body)
		queued = _mem_queue.size()
		return
	DirAccess.make_dir_recursive_absolute(QUEUE_DIR)
	var f := FileAccess.open(QUEUE_DIR.path_join("%d_%s_%03d.json" % [Time.get_unix_time_from_system(), session, seq - 1]), FileAccess.WRITE)
	if f:
		f.store_string(body)
	var files := _queue_files()
	while files.size() > QUEUE_MAX:               # oldest go first
		DirAccess.remove_absolute(QUEUE_DIR.path_join(files[0]))
		files.remove_at(0)
	queued = files.size()

var _mem_queue: Array[String] = []
var _sending := ""

func _queue_files() -> PackedStringArray:
	var files := DirAccess.get_files_at(QUEUE_DIR) if DirAccess.dir_exists_absolute(QUEUE_DIR) else PackedStringArray()
	files.sort()
	return files

## Send the oldest waiting chunk (one at a time).
func _pump() -> void:
	if _busy or url == "" or not is_inside_tree():   # leaving the tree: it waits in the queue for the next run
		return
	var body := ""
	if not save_ghost:
		if _mem_queue.is_empty():
			return
		body = _mem_queue[0]
		_sending = "mem"
	else:
		var files := _queue_files()
		if files.is_empty():
			return
		_sending = files[0]
		body = FileAccess.get_file_as_string(QUEUE_DIR.path_join(_sending))
	_busy = true
	# text/plain = a "simple" request: no CORS pre-flight from the web build (the key rides in the body)
	var err := _http.request(url, PackedStringArray(["Content-Type: text/plain"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_busy = false

func _on_sent(result: int, code: int, _h: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		return                                    # keep it queued; the next flush tries again
	sent += 1
	if _sending == "mem":
		_mem_queue.remove_at(0)
		queued = _mem_queue.size()
	else:
		DirAccess.remove_absolute(QUEUE_DIR.path_join(_sending))
		queued = _queue_files().size()
	_pump()

# ------------------------------------------------------------------ ghost file
func _save_ghost() -> void:
	if not save_ghost:
		return
	var f := FileAccess.open(GHOST_FILE % map, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "map": map, "best": best, "n": pts.size(), "rows": Array(ghost)}))

func _load_ghost() -> void:
	if not save_ghost or pts.is_empty() or not FileAccess.file_exists(GHOST_FILE % map):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(GHOST_FILE % map))
	if not (d is Dictionary) or int(d.get("n", -1)) != pts.size():
		return                                    # the map changed: an old ghost would ride off the road
	best = float(d.best)
	ghost = PackedFloat32Array(d.rows)
	_index_ghost()

# ------------------------------------------------------------------ device (backend only)
## What device the run was played on. Goes to the server only; never drawn on screen.
static func device_info() -> Dictionary:
	var ss := DisplayServer.screen_get_size()
	var ws := DisplayServer.window_get_size()
	var d := {
		"os": OS.get_name(), "model": OS.get_model_name(),
		"screen": [ss.x, ss.y], "window": [ws.x, ws.y], "scale": DisplayServer.screen_get_scale(),
		"touch": DisplayServer.is_touchscreen_available(),
		"gpu": RenderingServer.get_video_adapter_name(), "gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"engine": Engine.get_version_info().string,
	}
	if OS.has_feature("web"):
		var js := "JSON.stringify({ua: navigator.userAgent, platform: navigator.platform || '', dpr: window.devicePixelRatio, sw: screen.width, sh: screen.height, touch: navigator.maxTouchPoints || 0, cores: navigator.hardwareConcurrency || 0, mem: navigator.deviceMemory || 0})"
		var w: Variant = JavaScriptBridge.eval(js, true)
		d["web"] = JSON.parse_string(w) if w is String else {}
	else:
		d["cpu"] = OS.get_processor_name()
		d["cores"] = OS.get_processor_count()
	return d
