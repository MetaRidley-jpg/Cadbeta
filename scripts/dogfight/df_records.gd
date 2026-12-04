class_name DfRecords
## The dogfight SHELL's records (docs/shell.md): the local HIGH SCORE BOARD, MEDALS and the
## MID-RUN CHECKPOINT. Pure logic on Game's saved fields (no UI), so tests can check it.
##
## T (2026-12-04): "high score board with 3 initials, top 3 are stylized bronze silver gold".
## The board is LOCAL (this device): there is no server. Top BOARD_N rows; a run that beats the
## last row (or fills an empty row) asks for 3 initials, arcade style.

const BOARD_N := 10
## MEDALS: a finished run (victory) is graded by its run time (s of game time; pauses do not count).
## Knobs: nobody has played a full run on the phone yet (T tunes these).
const GOLD_T := 20.0 * 60.0
const SILVER_T := 35.0 * 60.0
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-."

static func qualifies(score: int) -> bool:
	if score <= 0:
		return false
	return Game.df_board.size() < BOARD_N or score > int(Game.df_board[Game.df_board.size() - 1].get("s", 0))

## Puts a row in the board (sorted, best first, cut to BOARD_N). Returns its index (-1 = not on it).
static func insert(row: Dictionary) -> int:
	var b: Array = Game.df_board
	var at := b.size()
	for i in b.size():
		if int(row.get("s", 0)) > int(b[i].get("s", 0)):
			at = i
			break
	if at >= BOARD_N:
		return -1
	b.insert(at, row)
	while b.size() > BOARD_N:
		b.pop_back()
	Game.df_board = b
	return at

static func medal_for(t: float) -> String:
	if t <= GOLD_T:
		return "gold"
	if t <= SILVER_T:
		return "silver"
	return "bronze"

## The GRADE on the score ranking (a letter in the pill): a clear grades by its medal time,
## a run that did not clear grades by how far it got (bases + portals, 0..8).
static func grade(row: Dictionary) -> String:
	if bool(row.get("win", false)):
		return {"gold": "S", "silver": "A", "bronze": "B"}[medal_for(float(row.get("t", 0.0)))]
	var p := int(row.get("p", 0))
	return "C" if p >= 6 else ("D" if p >= 3 else "E")

static func clean_ini(s: String) -> String:
	var out := ""
	for ch in s.to_upper():
		if LETTERS.contains(ch) and out.length() < 3:
			out += ch
	while out.length() < 3:
		out += "A"
	return out

static func fmt_time(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]

# ---------------------------------------------------------------- the mid-run CHECKPOINT
## A checkpoint, not a full snapshot: the run's PROGRESS (world seed, bases, portals, bosses down,
## cards, allies, score, time, hull) comes back on CONTINUE. The open sky's live enemies do not:
## the next wave starts fresh. Taken at each wave start, base, portal, card pick, pause and when
## the app loses focus (a call, a lock, a tab switch: Safari can kill the tab).
const SNAP_V := 1

static func snapshot(g: Node) -> Dictionary:
	var pos: Vector3 = g.last_open_pos if g.rail_on else g.player.position
	var ally_names: Array = []
	for a in g.allies:
		if a.alive and a.ace is Dictionary:
			ally_names.append(String(a.ace.get("name", "")))
	return {
		"v": SNAP_V, "seed": g.world_seed, "run": g.run_no, "bases": g.bases_down.duplicate(), "portals": g.portals_done.duplicate(),
		"cards": g.cards.duplicate(), "mill": g.mill_done, "queen": g.queen_done, "dragon": g.dragon_done,
		"score": g.score, "kills": g.kills, "takedowns": g.takedowns, "waves": g.waves_cleared, "time": g.sim_time,
		"hp": g.player.hp, "shield": g.player.shield, "allies": ally_names, "aces": g.run_aces.duplicate(),
		"pos": [pos.x, pos.y, pos.z], "yaw": g.player.yaw, "d": Time.get_unix_time_from_system(),
	}

static func valid(snap: Dictionary) -> bool:
	return int(snap.get("v", 0)) == SNAP_V and snap.has("seed")

## Puts a checkpoint back on a match that start(seed) just built. Returns false if unusable.
static func apply(g: Node, snap: Dictionary) -> bool:
	if not valid(snap):
		return false
	g.run_no = int(snap.get("run", g.run_no))
	for z in snap.get("bases", []):
		if not g.bases_down.has(int(z)):
			g.bases_down.append(int(z))
	for z in snap.get("portals", []):
		if not g.portals_done.has(int(z)):
			g.portals_done.append(int(z))
	var cd: Variant = snap.get("cards", {})
	if cd is Dictionary:
		for slot in cd:
			if DfCards.CARDS.has(String(cd[slot])):
				g.give_card(String(cd[slot]))
	g.mill_done = bool(snap.get("mill", false))
	g.queen_done = bool(snap.get("queen", false))
	g.dragon_done = bool(snap.get("dragon", false))
	g.score = float(snap.get("score", 0.0))
	g.kills = int(snap.get("kills", 0))
	g.takedowns = int(snap.get("takedowns", 0))
	g.waves_cleared = int(snap.get("waves", 0))
	g.wave = g.waves_cleared                    # the next wave = the one after the last cleared
	g.sim_time = float(snap.get("time", 0.0))
	g.player.hp = clampf(float(snap.get("hp", g.player.max_hp)), 1.0, g.player.max_hp)
	g.player.shield = float(snap.get("shield", g.player.shield))
	g._hull_ghost = g.player.hp
	g._ghost_hp_seen = g.player.hp
	g.run_aces = (snap.get("aces", []) as Array).duplicate()
	var p: Variant = snap.get("pos", [])
	if p is Array and (p as Array).size() == 3:
		g.player.position = DfWorld.clamp_inside(Vector3(float(p[0]), maxf(60.0, float(p[1])), float(p[2])))
		g.player.yaw = float(snap.get("yaw", 0.0))
		g.player.pitch = 0.0
		g.player.vel = g.player.forward() * g.player.speed
	for n in snap.get("allies", []):
		g._add_ally(String(n))
	g._check_gate()
	g._update_camera(0.0)
	return true
