class_name SwarmScene
extends Control
## BROODRUSH scene root (docs/broodrush.md): builds the low-res SubViewport (the world is
## SwarmSim.W x H px; the viewport is the window / k, k = the largest WHOLE scale that fits the
## world), runs the sim on a fixed step, turns sim events into effects + sounds, and reads input.
## Flags: --swdemo (the bot plays), --swseed=N, --swfast=N (N sim steps per frame), --swplan=NAME,
## --phone. Web: ?swdemo ?swseed=N.
## Input: PC = the mouse (touch events are the mouse's emulation: ignored); phone = touch
## (mouse events are the touch's emulation: ignored). So one press never fires twice.

const BOT_PATH := "res://scripts/swarm/swarm_bot.gd"
const DRAG_PX := 4.0                    # low-res px before a press becomes a box
const SIDE_MIN := 56                    # side margin (px) that holds the button columns
const SOUND_BUDGET := 4                 # sounds per frame
const MAX_STEPS := 3                    # catch-up sim steps per frame (real time)

var sim: SwarmSim
var bot: RefCounted = null
var art: SwarmArt
var view: SwarmView
var hud: Node2D
var vp: SubViewport
var screen: TextureRect
var back: ColorRect
var seed_v := 1
var fast := 0
var demo := false
var plan := ""
var touch := false
var show_keys := true

var lay := {}                           # vw, vh, k, world: Rect2, top: Rect2, msg_y, side
var buttons: Array = []
var sel := {}                           # id -> true
var rally_armed := false
var amove_armed := false
var msg := ""
var msg_t := 0.0
var msg_col := Color.WHITE
var end_shown := false
var _end_clock := 0.0
var _acc := 0.0
var _px_scale := 1.0                    # canvas units -> window px
var _off_px := Vector2.ZERO
var _win_px := Vector2.ZERO
var _press := false
var _press_btn := false
var _press_at := Vector2.ZERO
var _drag_at := Vector2.ZERO
var box_on := false
var _touch_id := -1
var _btn_flash := {}                    # button id -> time left
var _snd_last := {}
var _snd_n := 0
var prof_us := Vector3i.ZERO               # profiling: sim+events us, view.advance us, steps (last frame)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_read_args()
	back = ColorRect.new()
	back.color = Color.html(SwarmArt.C["box"])
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	vp.snap_2d_vertices_to_pixel = true
	vp.size = Vector2i(426, 240)
	add_child(vp)
	var vbg := ColorRect.new()
	vbg.name = "Letterbox"
	vbg.color = Color.html(SwarmArt.C["box"])
	vbg.size = Vector2(4096, 4096)
	vp.add_child(vbg)
	art = SwarmArt.new()
	view = SwarmView.new()
	view.setup(self, art)
	vp.add_child(view)
	var h := SwarmView.HudLayer.new()
	h.view = view
	hud = h
	vp.add_child(hud)
	view.hud = hud
	screen = TextureRect.new()
	screen.texture = vp.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	_new_game(seed_v)
	_layout()

func _read_args() -> void:
	var args := OS.get_cmdline_user_args()
	demo = args.has("--swdemo")
	touch = Game.is_phone() or args.has("--phone")
	for a in args:
		if a.begins_with("--swseed="):
			seed_v = int(a.trim_prefix("--swseed="))
		elif a.begins_with("--swfast="):
			fast = maxi(0, int(a.trim_prefix("--swfast=")))
		elif a.begins_with("--swplan="):
			plan = a.trim_prefix("--swplan=")
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search", true)
		if q is String:
			var qs := String(q)
			demo = demo or qs.contains("swdemo")
			if qs.contains("swseed="):
				seed_v = int(qs.get_slice("swseed=", 1).get_slice("&", 0))
	show_keys = not touch

func _new_game(s: int) -> void:
	seed_v = s
	sim = SwarmSim.new(s)
	bot = null
	if demo and ResourceLoader.exists(BOT_PATH):
		var bs: Script = load(BOT_PATH)
		bot = bs.new(sim, plan) if plan != "" else bs.new(sim)
	sel.clear()
	rally_armed = false
	amove_armed = false
	end_shown = false
	_end_clock = 0.0
	box_on = false
	_press = false
	msg = ""
	msg_t = 0.0
	view.reset(sim, s)
	_say("GROW THE BROOD. THEN FLOOD THEM.", view.c("bb"), 3.0)

# ---------------------------------------------------------------- layout
func _layout() -> void:
	_px_scale = get_viewport().get_final_transform().get_scale().x
	var win := get_viewport().get_visible_rect().size * _px_scale
	_win_px = win
	var k := maxi(1, floori(minf(win.x / SwarmSim.W, win.y / SwarmSim.H)))
	var vw := maxi(int(SwarmSim.W), floori(win.x / k))
	var vh := maxi(int(SwarmSim.H), floori(win.y / k))
	if vp.size != Vector2i(vw, vh):
		vp.size = Vector2i(vw, vh)
	_off_px = ((win - Vector2(vw, vh) * k) * 0.5).floor()
	screen.position = _off_px / _px_scale
	screen.size = Vector2(vw, vh) * k / _px_scale
	var wo := Vector2i((vw - int(SwarmSim.W)) / 2, (vh - int(SwarmSim.H)) / 2)
	var world := Rect2(wo, Vector2(SwarmSim.W, SwarmSim.H))
	var top_h := 11
	var top := Rect2(0, 0, vw, top_h)
	var side := wo.x >= SIDE_MIN or (touch and wo.x >= 44)
	lay = {"vw": vw, "vh": vh, "k": k, "world": world, "top": top, "side": side}
	var bh := 26 if touch else 22
	if side:
		lay["msg_y"] = int(world.end.y) - 12
	else:
		lay["msg_y"] = vh - bh - 12
	lay["bh"] = bh

func _button_rects() -> Array:
	var out: Array = []
	var vw: int = lay["vw"]
	var vh: int = lay["vh"]
	var world: Rect2 = lay["world"]
	if lay["side"]:
		var cw := mini(int(world.position.x) - 4, 76)
		var top_y := 14
		var ch := mini(44, (vh - top_y - 4) / 4 - 3)
		var total := ch * 4 + 3 * 3
		var y0 := top_y + maxi(0, (vh - top_y - 4 - total) / 2)
		for i in 8:
			var col := i / 4
			var row := i % 4
			var x := (int(world.position.x) - 2 - cw) if col == 0 else (int(world.end.x) + 2)
			out.append(Rect2(x, y0 + row * (ch + 3), cw, ch))
	else:
		var bh: int = lay["bh"]
		var bw := mini(56, (vw - 4) / 8)
		var x0 := (vw - bw * 8) / 2
		for i in 8:
			out.append(Rect2(x0 + i * bw, vh - bh - 1, bw - 1, bh))
	return out

func _build_buttons() -> void:
	buttons.clear()
	if end_shown:
		var vw: int = lay["vw"]
		var vh: int = lay["vh"]
		var bw := 72
		var bh: int = lay["bh"]
		buttons.append({"id": "retry", "rect": Rect2(vw / 2 - bw / 2, vh / 2 + 66 - bh - 6, bw, bh), "label": "RETRY", "sub": "" if touch else "ENTER", "sub_col": view.c("bs"), "enabled": true, "hot": _btn_flash.has("retry"), "go": true, "key": ""})
		return
	var rs := _button_rects()
	var defs := [
		["drone", "DRONE", "1"], ["skitter", "SKITTERS", "2"], ["nest", "NEST", "3"], ["pit", "PIT", "4"],
		["army", "ARMY", "Q"], ["rally", "RALLY", "R"], ["work", "WORK", "W"], ["go", "GO!", ""],
	]
	for i in defs.size():
		var id: String = defs[i][0]
		var b := {"id": id, "rect": rs[i], "label": defs[i][1], "key": defs[i][2], "enabled": true, "hot": _btn_flash.has(id), "sub": "", "sub_col": view.c("v3"), "go": false, "reason": false}
		match id:
			"drone", "skitter", "nest":
				var why := sim.morph_block(id)
				b["enabled"] = why == ""
				var cost := int(SwarmSim.KINDS[id]["cost"])
				b["sub"] = (str(cost) + (" x2" if id == "skitter" else "")) if why == "" else why
				if why != "":
					b["sub_col"] = view.c("r4")
					b["reason"] = true
			"pit":
				var ps := sim.pit_state()
				if ps == "building":
					b["enabled"] = false
					b["sub"] = "%d%%" % int(sim.pit().progress() * 100.0)
					b["sub_col"] = view.c("bh")
					b["reason"] = true
				elif ps == "done":
					b["enabled"] = false
					b["sub"] = "READY"
					b["reason"] = true
				else:
					var why2 := sim.pit_block()
					b["enabled"] = why2 == ""
					b["sub"] = str(int(SwarmSim.PIT_COST)) if why2 == "" else why2
					if why2 != "":
						b["sub_col"] = view.c("r4")
						b["reason"] = true
			"army":
				var n := sim.count("skitter")
				b["enabled"] = n > 0
				b["sub"] = "x%d" % n
			"rally":
				b["hot"] = rally_armed or b["hot"]
				b["sub"] = ("TAP MAP" if touch else "CLICK") if rally_armed else "SET"
				b["sub_col"] = view.c("bb") if rally_armed else view.c("v3")
			"work":
				var idle := 0
				for u: SwarmSim.Unit in sim.units:
					if u.team == 0 and u.kind == "drone" and u.order != "harvest":
						idle += 1
				b["sub"] = "%d IDLE" % idle if idle > 0 else "ALL BUSY"
				b["enabled"] = idle > 0
			"go":
				b["go"] = true
				b["enabled"] = sim.count("skitter") > 0
				b["sub"] = ">>>" if touch else "SPACE"
		buttons.append(b)

# ---------------------------------------------------------------- the loop
func _process(delta: float) -> void:
	var px_now := get_viewport().get_visible_rect().size * get_viewport().get_final_transform().get_scale().x
	if px_now != _win_px:
		_layout()
	_snd_n = 0
	var steps := 0
	if fast > 0:
		steps = fast
	else:
		_acc = minf(_acc + delta, 0.25)
		while _acc >= SwarmSim.TICK and steps < MAX_STEPS:
			_acc -= SwarmSim.TICK
			steps += 1
		if steps >= MAX_STEPS:
			_acc = 0.0                  # a slow device: the game runs slow, it never spirals
	var hatches := 0
	var t_a := Time.get_ticks_usec()
	for i in steps:
		if bot != null and sim.state == "play":
			bot.call("tick")
		sim.step(SwarmSim.TICK)
		for e: Dictionary in sim.take_events():
			view.on_event(e)
			if e["type"] == "hatch":
				hatches += int(e.get("n", 1))
			else:
				_event_sound(e)
	if hatches > 0:
		_sound("crunch", -6.0 + minf(6.0, float(hatches)), 0.0, 0.25)
		_sound("tap", -2.0, 0.0, 0.1)
	var dt := float(steps) * SwarmSim.TICK
	var t_b := Time.get_ticks_usec()
	view.advance(dt)
	prof_us = Vector3i(t_b - t_a, Time.get_ticks_usec() - t_b, 0)
	msg_t = maxf(0.0, msg_t - delta)
	for id in _btn_flash.keys():
		_btn_flash[id] -= delta
		if _btn_flash[id] <= 0.0:
			_btn_flash.erase(id)
	# prune dead from the selection
	if not sel.is_empty():
		var alive := {}
		for u: SwarmSim.Unit in sim.units:
			if sel.has(u.id):
				alive[u.id] = true
		sel = alive
	if sim.state != "play":
		_end_clock += dt if dt > 0.0 else delta
		if not end_shown and _end_clock >= 1.4:
			end_shown = true
			rally_armed = false
			box_on = false
			_press = false
		if demo and end_shown and _end_clock > 9.0:
			_new_game(seed_v + 1)
	_build_buttons()
	var wo: Vector2 = lay["world"].position
	var sh := Vector2.ZERO
	if view.shake > 0.0:
		var a := int(view.shake + 0.5)
		sh = Vector2(randi_range(-a, a), randi_range(-a, a))
	view.position = wo + sh
	view.queue_redraw()
	hud.queue_redraw()
	prof_us.z = Time.get_ticks_usec() - t_a

# ---------------------------------------------------------------- sound
func _sound(name: String, db: float, pv := 0.06, cool := 0.06) -> void:
	if _snd_n >= SOUND_BUDGET:
		return
	var now := Time.get_ticks_msec() * 0.001
	if now - float(_snd_last.get(name, -10.0)) < cool:
		return
	_snd_last[name] = now
	_snd_n += 1
	Sfx.play(name, db, pv)

func _event_sound(e: Dictionary) -> void:
	match String(e["type"]):
		"morph", "build":
			_sound("buy", -6.0)
		"rally":
			_sound("ui_move", -6.0)
		"egg":
			_sound("ui_move", -16.0, 0.02, 0.5)
		"pit_done":
			_sound("power_up", -2.0)
			_say("SPAWN PIT READY: SKITTERS!", view.c("bk"), 2.5)
		"death":
			var k := String(e.get("kind", ""))
			match k:
				"hive", "core":
					_sound("explosion_big", 0.0, 0.0, 0.0)
				"turret", "pit":
					_sound("explosion", -2.0, 0.08, 0.1)
				"guard", "worker", "nest":
					_sound("explosion", -10.0, 0.15, 0.12)
				_:
					_sound("hit", -8.0, 0.2, 0.07)
		"shot":
			if String(e.get("kind", "")) == "turret":
				_sound("zap", -12.0, 0.1, 0.1)
			else:
				_sound("enemy_gun", -14.0, 0.1, 0.1)
		"bite":
			_sound("crunch", -16.0, 0.25, 0.09)
		"ai_spawn":
			if String(e.get("kind", "")) == "turret":
				_sound("warning", -10.0, 0.0, 1.0)
				_say("THE OUTPOST BUILT A TURRET", view.c("r4"), 2.0)
		"win":
			_sound("win", 0.0, 0.0, 0.0)
		"lose":
			_sound("lose", 0.0, 0.0, 0.0)

func _say(s: String, col: Color, t := 1.6) -> void:
	msg = s
	msg_col = col
	msg_t = t

# ---------------------------------------------------------------- coordinates
func to_low(canvas_pos: Vector2) -> Vector2:
	var k: int = lay.get("k", 1)
	return (canvas_pos * _px_scale - _off_px) / float(k)

func low_to_world(p: Vector2) -> Vector2:
	return p - (lay["world"] as Rect2).position

func box_world() -> Rect2:
	var a := low_to_world(_press_at)
	var b := low_to_world(_drag_at)
	return Rect2(a, b - a).abs()

func _button_at(p: Vector2) -> Dictionary:
	for b: Dictionary in buttons:
		if (b["rect"] as Rect2).has_point(p):
			return b
	return {}

func _in_bars(p: Vector2) -> bool:
	if (lay["top"] as Rect2).has_point(p):
		return true
	if not lay["side"] and p.y >= float(lay["vh"]) - float(lay["bh"]) - 2:
		return true
	return false

# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		if e.pressed and not e.echo:
			_key(e as InputEventKey)
		return
	if touch:
		if e is InputEventScreenTouch:
			var st := e as InputEventScreenTouch
			if st.pressed and _touch_id < 0:
				_touch_id = st.index
				_down(to_low(st.position), MOUSE_BUTTON_LEFT)
			elif not st.pressed and st.index == _touch_id:
				_touch_id = -1
				_up(to_low(st.position))
			get_viewport().set_input_as_handled()
		elif e is InputEventScreenDrag:
			var sd := e as InputEventScreenDrag
			if sd.index == _touch_id:
				_move(to_low(sd.position))
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed: _down(to_low(mb.position), MOUSE_BUTTON_LEFT)
			else: _up(to_low(mb.position))
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_right(to_low(mb.position))
	elif e is InputEventMouseMotion:
		_move(to_low((e as InputEventMouseMotion).position))

func _down(p: Vector2, _btn: int) -> void:
	var b := _button_at(p)
	if not b.is_empty():
		_press_btn = true
		_fire(String(b["id"]))
		return
	_press_btn = false
	if end_shown or _in_bars(p):
		return
	_press = true
	_press_at = p
	_drag_at = p
	box_on = false

func _move(p: Vector2) -> void:
	if not _press:
		return
	_drag_at = p
	if not box_on and p.distance_to(_press_at) > DRAG_PX and not rally_armed:
		box_on = true

func _up(p: Vector2) -> void:
	if _press_btn:
		_press_btn = false
		return
	if not _press:
		return
	_press = false
	_drag_at = p
	if box_on:
		box_on = false
		var ids := sim.select_rect(box_world())
		sel.clear()
		for id in ids:
			sel[id] = true
		if not ids.is_empty():
			Sfx.play("ui_move", -10.0)
		return
	var w := low_to_world(p)
	if not Rect2(Vector2.ZERO, Vector2(SwarmSim.W, SwarmSim.H)).has_point(w):
		return
	if rally_armed:
		_set_rally(w)
		return
	if amove_armed and not touch:
		amove_armed = false
		_command(w, true)
		return
	var own := sim.unit_at(w, 4.0, 0)
	if own != null and _movable(own):
		sel.clear()
		sel[own.id] = true
		Sfx.play("ui_move", -10.0)
		return
	if touch:
		if not sel.is_empty():
			_command(w, true)
	else:
		sel.clear()

func _right(p: Vector2) -> void:
	if end_shown:
		return
	if rally_armed:
		rally_armed = false
		return
	var w := low_to_world(p)
	if _in_bars(p) or not Rect2(Vector2.ZERO, Vector2(SwarmSim.W, SwarmSim.H)).has_point(w):
		return
	_command(w, amove_armed or Input.is_key_pressed(KEY_A))
	amove_armed = false

## Order the selection at a world point: an enemy there = attack it, a bio patch with drones =
## work it, else move / attack-move.
func _command(w: Vector2, attack: bool) -> void:
	if sel.is_empty():
		return
	var ids := sel.keys()
	var foe := sim.unit_at(w, 4.0, 1)
	if foe != null:
		sim.order_target(ids, foe)
		_sound("tap", -8.0)
		return
	for pa: Dictionary in sim.patches:
		if pa["team"] == 0 and (pa["pos"] as Vector2).distance_to(w) < 7.0:
			var dr: Array = []
			for id in ids:
				var u := sim.unit_by_id(id)
				if u != null and u.kind == "drone":
					dr.append(id)
			if not dr.is_empty():
				sim.order_harvest(dr)
				pings_add(w, false)
				_sound("tap", -8.0)
				return
	sim.order(ids, w, attack)
	_sound("tap", -8.0)

func pings_add(w: Vector2, attack: bool) -> void:
	view.pings.append({"p": w, "age": 0.0, "attack": attack})

func _set_rally(w: Vector2) -> void:
	rally_armed = false
	sim.set_rally(w, true)
	_say("RALLY SET: NEW SKITTERS ATTACK-MOVE THERE", view.c("bb"))

func _movable(u: SwarmSim.Unit) -> bool:
	return not u.is_building() and u.kind != "nest"

func _key(k: InputEventKey) -> void:
	if end_shown:
		if k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_fire("retry")
		return
	match k.keycode:
		KEY_1: _fire("drone")
		KEY_2: _fire("skitter")
		KEY_3: _fire("nest")
		KEY_4: _fire("pit")
		KEY_Q: _fire("army")
		KEY_R: _fire("rally")
		KEY_W: _fire("work")
		KEY_SPACE: _fire("go")
		KEY_A:
			if not sel.is_empty():
				amove_armed = true
				_say("ATTACK-MOVE: CLICK THE MAP", view.c("e03a3a"))
		KEY_ESCAPE:
			if rally_armed or amove_armed:
				rally_armed = false
				amove_armed = false
			else:
				sel.clear()

func _fire(id: String) -> void:
	_btn_flash[id] = 0.15
	match id:
		"retry":
			Sfx.play("ui_ok")
			_new_game(seed_v + 1)
		"drone", "skitter", "nest":
			var why := sim.morph_block(id)
			if why != "":
				_blocked(why)
			else:
				sim.morph(id)
		"pit":
			var why2 := sim.pit_block()
			if why2 != "":
				_blocked(why2)
			else:
				sim.build_pit()
				_say("A DRONE BECOMES THE SPAWN PIT", view.c("bh"))
		"army":
			var ids := sim.army_ids()
			if ids.is_empty():
				_blocked("NO SKITTERS")
				return
			sel.clear()
			for i in ids:
				sel[i] = true
			Sfx.play("ui_ok", -6.0)
		"rally":
			rally_armed = not rally_armed
			amove_armed = false
			Sfx.play("ui_move", -6.0)
			if rally_armed:
				_say("TAP THE MAP: RALLY POINT" if touch else "CLICK THE MAP: RALLY POINT", view.c("bb"), 3.0)
		"work":
			var dr: Array = []
			for i2 in sel.keys():
				var u := sim.unit_by_id(i2)
				if u != null and u.kind == "drone":
					dr.append(i2)
			sim.order_harvest(dr)
			Sfx.play("ui_ok", -6.0)
			_say("DRONES BACK TO WORK", view.c("v3"))
		"go":
			var army := sim.army_ids()
			if army.is_empty():
				_blocked("NO SKITTERS")
				return
			sim.order(army, sim.core.pos, true)
			sel.clear()
			for i3 in army:
				sel[i3] = true
			Sfx.play("power_up", -4.0)
			_say("GO GO GO!", view.c("bk"), 1.5)

func _blocked(why: String) -> void:
	Sfx.play("ui_back", -4.0)
	_say(why, view.c("r4"))
