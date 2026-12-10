extends Node2D
## Last Look: Cordelia against a night watch that SolverForge re-plans every beat.
## The watch is scored on staling rooms and heard coins; every guard shows his
## plan as footprints, and every coin re-plans all three guards at once.

# ---------------------------------------------------------------- floor plan
const STRIP_Y := 584.0
const FLOOR := Rect2(20, 16, 984, 554)
const WALLS := [ # block movement and sight
	Rect2(404, 16, 14, 134), Rect2(606, 16, 14, 134), Rect2(404, 136, 86, 14), Rect2(534, 136, 86, 14),
	Rect2(20, 150, 176, 14), Rect2(20, 406, 176, 14), Rect2(182, 150, 14, 103), Rect2(182, 297, 14, 123),
	Rect2(290, 250, 90, 12), Rect2(644, 250, 90, 12),
	Rect2(462, 352, 100, 64),
]
const CASES := [Rect2(340, 440, 60, 26), Rect2(624, 440, 60, 26)] # glass: block movement only
const START := Vector2(512, 548)
const STREET := Vector2(512, 562)
const JEWELS := [Vector2(92, 282), Vector2(512, 70)]
const JEWEL_NAMES := ["Emerald", "Last Look diamond"]
const JEWEL_VALUES := [2, 5]
const JEWEL_COLORS := [Color("4fd18b"), Color("cfe9ff")]

# ---------------------------------------------------------------- the watch
# Checkpoints. 0..8 belong to rooms; 9..11 are noise slots SolverForge may be sent to.
const VAULT_DOOR := 0
const VAULT_IN := 1
const EMERALD_DOOR := 2
const EMERALD_IN := 3
const HALL_S := 4
const HALL_E := 5
const HALL_W := 6
const ROT_W := 7
const ROT_E := 8
const POSTS := 9
const NOISES := 3
const TARGETS := POSTS + NOISES
const FORBIDDEN := 1000000000
const POST_POS := [Vector2(512, 143), Vector2(512, 70), Vector2(189, 275), Vector2(92, 282),
	Vector2(512, 500), Vector2(862, 214), Vector2(300, 214), Vector2(352, 384), Vector2(672, 384)]
const POST_NAMES := ["Vault door", "Vault", "Emerald door", "Emerald", "Hall south", "Hall east", "Hall west", "Rotunda west", "Rotunda east"]
const ROOM_OF := [0, 0, 1, 1, 2, 2, 2, 3, 3]
const ROOM_NAMES := ["the Vault", "the Emerald room", "the main hall", "the rotunda"]
const WEIGHT := [14, 11, 2, 2]
const STALE_CAP := 5
const HOP_PX := 240.0
const WALK_CAP := 2
const EARSHOT := 520.0
const COIN_PAYS := [60, 40, 20]
const NOISE_LIFE := 3 # beats a coin stays audible
const LETTERS := ["A", "B", "C"]
const GUARD_COLORS := [Color("f2c14e"), Color("7fd6e8"), Color("e58f8f")]
const GUARD_STARTS := [VAULT_DOOR, EMERALD_DOOR, ROT_E]
const BEAT := 3.0
const TURN := 0.4
const SIGHT := 130.0
const HALF_ANGLE := 0.55
const EXPOSURE := 0.35
const CONTACT := 18.0
const SPEED := 170.0 # a two-hop walk fits in one beat
const THROW_RANGE := 300.0
const LIFT := 0.8

var watch := NightWatch.new()
var status := "title" # title, play, pause, caught, escaped
var p := START
var facing := -PI / 2
var gait := 0.0
var moving := false
var starts := [0, 0, 0] # checkpoint each guard was last seen standing at
var ends := [0, 0, 0] # the checkpoint or noise slot each guard walks to
var pending := [] # [a now, b now, c now, a then, b then, c then, soft, moves, micros]
var pending_serial := -1
var serial := 0
var in_flight := false
var flight_serial := -1
var stale := [0, 0, 0, 0] # beats since each room was checked
var noises := [] # [{pos, age, room, walk: [cost per guard]}]
var faded := [] # previous plan, drawn while it fades
var fade_t := 1.0
var guards := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var angles := [0.0, 0.0, 0.0]
var exposed := [0.0, 0.0, 0.0]
var t := 0.0
var clock_running := true
var taken := [false, false]
var coins := 3
var lift := 0.0
var lifting := -1
var elapsed := 0.0
var hint := ""
var coin_anim := {} # {from, to, t} while a thrown coin is in the air
var replan_note := "" # one line on what the last coin changed
var best := 0
var best_time := 0.0
var muted := false
var cfg := ConfigFile.new()
var audio := AudioStreamPlayer.new()
var hop := [] # hop[target][target], 0..2 or FORBIDDEN

# ---------------------------------------------------------------- nav matrix
const CELL := 8.0


func bfs_from(src: Vector2) -> Dictionary:
	var w := int(FLOOR.size.x / CELL)
	var h := int(FLOOR.size.y / CELL)
	var org := FLOOR.position
	var dist := {}
	var start := Vector2i(int((src.x - org.x) / CELL), int((src.y - org.y) / CELL))
	var queue := [start]
	dist[start] = 0.0
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var d: float = dist[c]
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + step
			if dist.has(n) or n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
				continue
			var v := Vector2(org.x + (n.x + 0.5) * CELL, org.y + (n.y + 0.5) * CELL)
			if not legal(v):
				continue
			dist[n] = d + CELL
			queue.append(n)
	return dist


func grid_dist(src: Vector2, dst: Vector2, cells: Dictionary) -> float:
	var org := FLOOR.position
	var key := Vector2i(int((dst.x - org.x) / CELL), int((dst.y - org.y) / CELL))
	var best_d := INF
	for off in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if cells.has(key + off):
			best_d = minf(best_d, cells[key + off])
	return best_d if best_d < INF else INF


func hops(cells: Dictionary, src: Vector2, dst: Vector2) -> int:
	var d := grid_dist(src, dst, cells)
	if d == INF:
		return FORBIDDEN
	if d <= HOP_PX / 2:
		return 0
	var n := int(ceil(d / HOP_PX))
	return n if n <= WALK_CAP else FORBIDDEN


func build_hop_matrix() -> void:
	hop = []
	var rows := []
	for i in POSTS:
		rows.append(bfs_from(POST_POS[i]))
	for a: int in TARGETS:
		var row := []
		for b: int in TARGETS:
			if a == b:
				row.append(0)
			elif a < POSTS and b < POSTS:
				row.append(hops(rows[a], POST_POS[a], POST_POS[b]))
			else:
				row.append(FORBIDDEN) # noise rows are filled when a coin lands
		hop.append(row)


func land_noise(at: Vector2, slot: int) -> void:
	var cells := bfs_from(at)
	var room: int = 2
	for r in 4:
		if in_room(at, r):
			room = r
	var walk := []
	for i in 3:
		walk.append(hops(cells, at, guards[i]))
	noises[slot] = {"pos": at, "age": 0, "room": room, "walk": walk}
	hop[POSTS + slot] = []
	for b in TARGETS:
		if b == POSTS + slot:
			hop[POSTS + slot].append(0)
		elif b < POSTS:
			hop[POSTS + slot].append(hops(cells, at, POST_POS[b]))
		else:
			hop[POSTS + slot].append(FORBIDDEN)


func room_of(t: int) -> int:
	return ROOM_OF[t] if t < POSTS else (noises[t - POSTS]["room"] if t - POSTS < noises.size() and noises[t - POSTS] != null else 2)


func in_room(v: Vector2, room: int) -> bool:
	match room:
		0:
			return Rect2(418, 16, 188, 150).has_point(v)
		1:
			return Rect2(20, 150, 176, 256).has_point(v)
		3:
			return Vector2(512, 384).distance_to(v) < 170.0
		_:
			return false


func nearest_open_slot() -> int:
	for k in NOISES:
		if k >= noises.size() or noises[k] == null:
			return k
	var oldest := 0
	for k in NOISES:
		if noises[k]["age"] > noises[oldest]["age"]:
			oldest = k
	return oldest


# ---------------------------------------------------------------- lifecycle
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0b141b"))
	add_child(audio)
	build_hop_matrix()
	if cfg.load("user://record.cfg") == OK:
		best = int(cfg.get_value("record", "haul", 0))
		best_time = float(cfg.get_value("record", "seconds", 0.0))
		muted = bool(cfg.get_value("sound", "mute", false))
	setup({})


## Reset the gallery. `o` may override: pos, coins, stale, clock, hint.
func setup(o: Dictionary) -> void:
	watch = NightWatch.new()
	p = o.get("pos", START)
	facing = -PI / 2
	stale = o.get("stale", [0, 0, 5, 4]).duplicate()
	noises = []
	starts = o.get("starts", GUARD_STARTS).duplicate()
	ends = []
	for i in 3:
		ends.append(starts[i])
		guards[i] = POST_POS[starts[i]]
		angles[i] = face_of(starts[i])
	exposed = [0.0, 0.0, 0.0]
	taken = [false, false]
	coins = o.get("coins", 3)
	lift = 0.0
	lifting = -1
	elapsed = 0.0
	t = 0.0
	clock_running = o.get("clock", true)
	coin_anim = {}
	replan_note = ""
	faded = []
	fade_t = 1.0
	hint = o.get("hint", "Take a jewel and leave by the street door.")
	pending = []
	pending_serial = -1
	in_flight = false
	serial += 1
	request()


func face_of(t: int) -> float:
	if t >= POSTS:
		return (Vector2(512, 384) - target_pos(t)).angle()
	match t:
		VAULT_DOOR, VAULT_IN:
			return PI / 2
		EMERALD_DOOR:
			return PI
		EMERALD_IN:
			return 0.0
		_:
			return (Vector2(512, 400) - POST_POS[t]).angle()


func target_pos(t: int) -> Vector2:
	return POST_POS[t] if t < POSTS else noises[t - POSTS]["pos"]


# ---------------------------------------------------------------- planning
## The watch's whole view of the world, as flat arrays for the Rust bridge.
func situation_arrays() -> Array:
	var walk1 := PackedInt32Array()
	var noise_pay := PackedInt32Array()
	var rooms := PackedInt32Array()
	for r in ROOM_OF:
		rooms.append(r)
	for k in NOISES:
		rooms.append(noises[k]["room"] if k < noises.size() else 2)
	for g in 3:
		for tt in TARGETS:
			if tt < POSTS:
				walk1.append(hop[starts[g]][tt])
				noise_pay.append(0)
			elif tt - POSTS < noises.size() and noises[tt - POSTS] != null and noises[tt - POSTS]["age"] < NOISE_LIFE:
				var cost: int = noises[tt - POSTS]["walk"][g]
				walk1.append(cost)
				noise_pay.append(0 if cost >= FORBIDDEN else COIN_PAYS[noises[tt - POSTS]["age"]])
			else:
				walk1.append(FORBIDDEN)
				noise_pay.append(0)
	var check1 := PackedInt32Array()
	for r in 4:
		check1.append(WEIGHT[r] * (1 + stale[r]))
	return [PackedInt32Array(starts), walk1, noise_pay, check1, rooms]


func request() -> void:
	if in_flight:
		return
	var s := situation_arrays()
	if watch.request(s[0], s[1], s[2], s[3], s[4]):
		in_flight = true
		flight_serial = serial


func poll() -> void:
	if in_flight:
		var r := watch.poll()
		if r.size() == 0:
			return # still solving; keep in_flight
		in_flight = false
		if flight_serial == serial:
			if replan_note == "":
				note_replan(r)
			faded = ends.duplicate()
			fade_t = 0.0
			pending = Array(r)
			pending_serial = serial
			for gi in 3:
				ends[gi] = r[gi]
	if not in_flight and pending_serial != serial:
		request()


func note_replan(r: Array) -> void:
	var moved := []
	for g in 3:
		if r[g] != ends[g]:
			var where: String = ("the coin" if r[g] >= POSTS else POST_NAMES[r[g]])
			moved.append("%s walks to %s" % [LETTERS[g], where])
	replan_note = "The watch re-planned: %s." % ", ".join(moved) if not moved.is_empty() else ""


func boundary() -> void:
	for i in 3:
		if guards[i].distance_to(target_pos(ends[i])) < 14.0:
			starts[i] = ends[i]
	# Rooms nobody stood in go staler; a room with a guard in it turns fresh.
	for r in 4:
		var seen := false
		for i in 3:
			if room_of(ends[i]) == r:
				seen = true
		stale[r] = 0 if seen else mini(stale[r] + 1, STALE_CAP)
	for k in noises.size():
		noises[k]["age"] += 1
	# A slot that expired under a guard's feet sends him to his nearest checkpoint.
	for i in 3:
		if ends[i] >= POSTS and (ends[i] - POSTS >= noises.size() or noises[ends[i] - POSTS]["age"] >= NOISE_LIFE):
			var near := VAULT_DOOR
			for q in POSTS:
				if guards[i].distance_squared_to(POST_POS[q]) < guards[i].distance_squared_to(POST_POS[near]):
					near = q
			starts[i] = near
			ends[i] = near
	t = 0.0
	serial += 1
	pending = []
	pending_serial = -1
	poll()


# ---------------------------------------------------------------- coins
func throw_problem(at: Vector2) -> String:
	if chapter > 0 and stage != "throw":
		return "Not now."
	if chapter > 0 and thrown < required_regions.size():
		var ok := false
		for reg in required_regions:
			if at.distance_to(reg.position) <= reg.size.x:
				ok = true
		if not ok:
			return "In this step: %s." % required_hint
	if coins <= 0:
		return "No coins left."
	var d: float = p.distance_to(at)
	if d > THROW_RANGE:
		return "Too far to throw."
	if ray_len(p, p.direction_to(at), d) + 1.0 < d:
		return "A wall is in the way."
	return ""


func throw_coin(at: Vector2) -> bool:
	var why := throw_problem(at)
	if why != "":
		hint = why
		return false
	coins -= 1
	var flight := clampf(p.distance_to(at) / 900.0, 0.15, 0.35)
	coin_anim = {"from": p, "dir": p.direction_to(at), "dist": p.distance_to(at), "t": 0.0, "land": flight}
	hint = ""
	chirp(1350, 0.12)
	if chapter > 0:
		lesson_after_throw()
	return true


## Called from step() as the coin flies; the noise lands after `land` seconds.
func fly_coin(dt: float) -> void:
	if coin_anim.is_empty():
		return
	coin_anim["t"] += dt
	if coin_anim["t"] < coin_anim["land"]:
		return
	var dir: Vector2 = coin_anim["dir"]
	var d: float = ray_len(coin_anim["from"], dir, coin_anim["dist"])
	var at: Vector2 = coin_anim["from"] + dir * d
	var back := 0
	while not legal(at) and back < 30:
		at = at.move_toward(coin_anim["from"], 8.0)
		back += 1
	var slot := nearest_open_slot()
	if slot >= noises.size():
		noises.resize(slot + 1)
	for k in noises.size():
		if noises[k] == null:
			noises[k] = {"pos": Vector2(-100, -100), "age": NOISE_LIFE, "room": 2, "walk": [FORBIDDEN, FORBIDDEN, FORBIDDEN]}
	land_noise(at, slot)
	replan_note = ""
	serial += 1
	pending = []
	pending_serial = -1
	poll()
	hint = "The watch heard a coin%s." % (" in %s" % ROOM_NAMES[noises[slot]["room"]])
	coin_anim = {}


# ---------------------------------------------------------------- simulation
func legal(v: Vector2) -> bool:
	if not FLOOR.grow(-9).has_point(v):
		return false
	for r in WALLS + CASES:
		if r.grow(9).has_point(v):
			return false
	return true


func ray_len(o: Vector2, dir: Vector2, dist: float) -> float:
	for wall in WALLS:
		var a: Vector2 = wall.position
		var b: Vector2 = wall.end
		var c := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
		for i in 4:
			var hit = Geometry2D.segment_intersects_segment(o, o + dir * dist, c[i], c[(i + 1) % 4])
			if hit != null:
				dist = o.distance_to(hit)
	return dist


func sees(i: int, target: Vector2) -> bool:
	var g: Vector2 = guards[i]
	var d := g.distance_to(target)
	return watch.in_cone(g, Vector2.from_angle(angles[i]), target, SIGHT, cos(HALF_ANGLE)) \
		and ray_len(g, g.direction_to(target), d) + 0.01 >= d


func move_guards(dt: float) -> void:
	if clock_running:
		for i in 3:
			var goal := target_pos(ends[i])
			if guards[i] != goal:
				guards[i] = guards[i].move_toward(goal, SPEED * dt)
				angles[i] = lerp_angle(angles[i], guards[i].direction_to(goal).angle() if guards[i] != goal else face_of(ends[i]), 0.25)
			else:
				angles[i] = lerp_angle(angles[i], face_of(ends[i]), 0.2)


func step(dt: float, d: Vector2, interact: bool) -> void:
	poll()
	fly_coin(dt)
	if chapter > 0:
		lesson_tick()
	fade_t = minf(1.0, fade_t + dt / 0.6)
	if status != "play" or stage in ["predict", "debrief"]:
		return
	elapsed += dt
	if clock_running:
		t += dt
		if t >= BEAT:
			boundary()
	moving = d.length_squared() > 0.0
	if moving:
		d = d.normalized()
		facing = d.angle()
		gait += dt * 12.0
		var x := p + Vector2(d.x, 0) * SPEED * dt * 0.8
		if legal(x):
			p = x
		var y := p + Vector2(0, d.y) * SPEED * dt * 0.8
		if legal(y):
			p = y
	move_guards(dt)
	for i in 3:
		exposed[i] = exposed[i] + dt if sees(i, p) else 0.0
		if exposed[i] >= EXPOSURE or guards[i].distance_to(p) < CONTACT:
			hint = "Guard %s caught you." % LETTERS[i]
			finish(false)
			return
	if interact and p.distance_to(STREET) < 30.0 and haul() > 0:
		finish(true)
		return
	var near := -1
	for j in 2:
		if not taken[j] and p.distance_to(JEWELS[j]) < 34.0:
			near = j
	if near != lifting or moving or not interact:
		lift = 0.0
	lifting = near
	if near >= 0 and interact and not moving:
		lift += dt
		if lift >= LIFT:
			taken[near] = true
			lift = 0.0
			hint = "%s in the bag. Leave by the street door, or try for more." % JEWEL_NAMES[near]
			chirp(850, 0.13)


func haul() -> int:
	var n := 0
	for j in 2:
		if taken[j]:
			n += JEWEL_VALUES[j]
	return n


func finish(win: bool) -> void:
	status = "escaped" if win else "caught"
	if win and (haul() > best or (haul() == best and elapsed < best_time)):
		best = haul()
		best_time = elapsed
		save_settings()
	chirp(720.0 if win else 120.0, 0.25)


func save_settings() -> void:
	cfg.set_value("sound", "mute", muted)
	cfg.set_value("record", "haul", best)
	cfg.set_value("record", "seconds", best_time)
	cfg.save("user://record.cfg")


func chirp(hz: float, seconds: float) -> void:
	if muted:
		return
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 16000
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	var bytes := PackedByteArray()
	bytes.resize(int(seconds * 16000))
	for i in bytes.size():
		bytes[i] = int(36 * sin(TAU * hz * i / 16000) * pow(1.0 - float(i) / bytes.size(), 2)) & 255
	wav.data = bytes
	audio.stream = wav
	audio.play()


# ---------------------------------------------------------------- input
## Suggested throw spots for keyboard players: the checkpoints in reach.
func cycle_aim() -> void:
	var options := []
	for i in POSTS:
		if throw_problem(POST_POS[i]) == "":
			options.append(POST_POS[i])
	if (aim as Vector2) == Vector2.ZERO:
		aim = options[0] if not options.is_empty() else Vector2.ZERO
		return
	options.sort_custom(func(a, b): return p.distance_to(a) < p.distance_to(b))
	var best_i := 0
	for k in options.size():
		if options[k].distance_to(aim) < options[best_i].distance_to(aim):
			best_i = k
	aim = options[(best_i + 1) % options.size()] if not options.is_empty() else Vector2.ZERO


const PLAY_AREA := Rect2(0, 0, 1024, STRIP_Y)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var at: Vector2 = make_input_local(e).position
		aim = at
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and status == "play" and coin_anim.is_empty():
			if not PLAY_AREA.has_point(at):
				hint = "Throw onto the museum floor."
			else:
				throw_coin(at)
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	key(e.keycode)


var aim := Vector2.ZERO

func key(k: int) -> void:
	if lesson_key(k):
		return
	match k:
		KEY_ENTER, KEY_KP_ENTER:
			if status == "title":
				start_chapter(1)
			elif status in ["caught", "escaped"]:
				setup({})
				status = "play"
		KEY_F:
			if status == "title":
				chapter = 0
				setup({})
				status = "play"
		KEY_TAB:
			if status == "play":
				cycle_aim()
		KEY_SPACE:
			if status == "play":
				throw_coin(aim)
		KEY_R:
			if chapter > 0:
				start_chapter(chapter)
			else:
				setup({})
				status = "play"
		KEY_H:
			numbers = not numbers
		KEY_M:
			muted = not muted
			save_settings()
		KEY_ESCAPE:
			if status == "play":
				status = "pause"
			elif status == "pause":
				status = "play"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and status == "play":
		status = "pause"


func _physics_process(dt: float) -> void:
	queue_redraw()
	if status != "play":
		poll()
		return
	if chapter > 0 and stage in ["predict", "debrief"]:
		poll()
		lesson_tick()
		return
	var d := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	step(dt, d, Input.is_key_pressed(KEY_E))

# ---------------------------------------------------------------- drawing
const THIEF := preload("res://assets/cordelia/overhead.svg")
const GUARD := preload("res://assets/kenney/hitman1_stand.png")
const FLOOR_ART := preload("res://assets/glass-wing.svg")
const INK := Color("0b141b")
const PAPER := Color("eee8da")
const GOLD := Color("e0b96a")
const MUTED := Color("9fb0ab")
const DANGER := Color("e0563f")
const OK_GREEN := Color("8fe0a0")
var numbers := false


func font() -> Font:
	return ThemeDB.fallback_font


func text(at: Vector2, s: String, size: int, col: Color = PAPER, outline := true) -> void:
	if outline:
		draw_string_outline(font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.04, 0.07, 0.09, 0.9))
	draw_string(font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func centered(at: Vector2, s: String, size: int, col: Color = PAPER) -> void:
	var w := font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(at - Vector2(w / 2, 0), s, size, col)


func arrow(a: Vector2, b: Vector2, col: Color, dashed: bool, width := 2.5) -> void:
	if a.distance_to(b) < 4:
		return
	var dir := a.direction_to(b)
	var tip := b - dir * 15
	var tail := a + dir * 14
	if dashed:
		draw_dashed_line(tail, tip, col, width, 7, true)
	else:
		draw_line(tail, tip, col, width, true)
	var n := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + dir * 9, tip - dir * 3 + n * 6, tip - dir * 3 - n * 6]), col)


func _draw() -> void:
	draw_texture_rect(FLOOR_ART, Rect2(0, 0, 1024, STRIP_Y), false)
	draw_street()
	for c in CASES:
		draw_rect(c.grow(3), Color(0, 0, 0, 0.25))
		draw_rect(c, Color(0.75, 0.92, 0.95, 0.28))
		draw_rect(c, Color(0.85, 0.96, 1.0, 0.7), false, 1.5)
	draw_jewels()
	draw_cones()
	draw_noises()
	draw_footprints()
	draw_checkpoints()
	for i in WALLS.size():
		draw_wall(WALLS[i], i == WALLS.size() - 1)
	draw_guards()
	draw_cordelia()
	draw_coin()
	draw_aim()
	if numbers:
		draw_numbers()
	draw_lesson()
	draw_strip()
	draw_overlay()


func draw_street() -> void:
	draw_rect(Rect2(470, 566, 84, 18), Color("19303a"))
	draw_rect(Rect2(470, 566, 84, 3), Color("7fd0b8"))
	centered(Vector2(512, 581), "STREET", 11, Color("7fd0b8"))


func draw_wall(r: Rect2, sculpture: bool) -> void:
	if sculpture:
		var c := r.get_center()
		draw_rect(r.grow(4), Color(0, 0, 0, 0.3))
		draw_rect(r, Color("39463f"))
		draw_rect(r, GOLD.darkened(0.3), false, 2)
		draw_circle(c, 22, Color("6b5434"))
		draw_circle(c + Vector2(-4, -4), 15, Color("9a7a48"))
		draw_circle(c + Vector2(-7, -8), 6, Color("c9a467"))
		return
	draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r, Color("26343a"))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color("4d6168"))
	draw_rect(r, Color("13201f"), false, 1)


func draw_jewels() -> void:
	for j in 2:
		var c: Vector2 = JEWELS[j]
		draw_circle(c, 22, Color(0, 0, 0, 0.25))
		draw_circle(c, 18, Color("2c3b3d"))
		draw_arc(c, 18, 0, TAU, 32, GOLD.darkened(0.2), 2, true)
		if taken[j]:
			continue
		var glow := 0.55 + 0.25 * sin(elapsed * 3 + j)
		draw_circle(c, 30, Color(JEWEL_COLORS[j], 0.12 * glow))
		var gem := PackedVector2Array([c + Vector2(-9, -2), c + Vector2(-4, -9), c + Vector2(4, -9), c + Vector2(9, -2), c + Vector2(0, 10)])
		draw_colored_polygon(gem, JEWEL_COLORS[j])
		draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[4], gem[0]]), Color(1, 1, 1, 0.8), 1, true)
		draw_line(gem[1], gem[4], Color(1, 1, 1, 0.6), 1, true)


func cone(i: int) -> PackedVector2Array:
	var g: Vector2 = guards[i]
	var poly := PackedVector2Array([g])
	for k in 25:
		var dir := Vector2.from_angle(angles[i] - HALF_ANGLE + k * 2 * HALF_ANGLE / 24)
		poly.append(g + dir * ray_len(g, dir, SIGHT))
	return poly


func draw_cones() -> void:
	for i in 3:
		var poly := cone(i)
		var hot: bool = exposed[i] > 0.0
		draw_colored_polygon(poly, Color(DANGER if hot else GUARD_COLORS[i], 0.30 if hot else 0.16))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color(GUARD_COLORS[i], 0.55), 1, true)


func draw_noises() -> void:
	for n in noises:
		if n == null or n["age"] >= NOISE_LIFE:
			continue
		var c: Vector2 = n["pos"]
		var pulse := 16 + 5 * sin(elapsed * 7)
		draw_arc(c, pulse, 0, TAU, 32, Color("ff9a3c", 1.0 - float(n["age"]) / NOISE_LIFE), 3, true)
		draw_arc(c, pulse + 8, 0, TAU, 32, Color("ff9a3c", 0.4), 2, true)


## Footprints: each guard's committed stop, solid, with his ETA; then the stop
## after that, dashed. The previous plan fades out over half a second, so a
## coin is visible in the redraw.
func draw_footprints() -> void:
	if faded.size() == 3 and fade_t < 1.0:
		var ghost := Color(PAPER, 0.5 * (1.0 - fade_t))
		for i in 3:
			if faded[i] != ends[i]:
				arrow(guards[i], target_pos(faded[i]), ghost, true, 2)
	for i in 3:
		var col: Color = GUARD_COLORS[i]
		var goal := target_pos(ends[i])
		arrow(guards[i], goal, col, false, 3)
		var eta: float = guards[i].distance_to(goal) / SPEED
		centered((guards[i] + goal) / 2 + Vector2(0, -8), "%.1f" % eta, 11, col)


func draw_checkpoints() -> void:
	for i in POSTS:
		var c: Vector2 = POST_POS[i]
		var room: int = ROOM_OF[i]
		var pay: int = WEIGHT[room] * (1 + stale[room])
		var loud := false
		for n in noises:
			if n != null and n["age"] < NOISE_LIFE and n["walk"].min() < FORBIDDEN and n["pos"].distance_to(c) < 30.0:
				loud = true
		draw_circle(c, 12, Color(0.05, 0.08, 0.1, 0.8))
		draw_arc(c, 12, 0, TAU, 28, GOLD if room < 2 else MUTED, 2, true)
		if stale[room] > 0:
			draw_arc(c, 15, -PI / 2, -PI / 2 + TAU * float(stale[room]) / STALE_CAP, 24, DANGER, 2, true)
		centered(c + Vector2(0, 5), str(pay), 12, Color("ffb35c") if stale[room] >= 4 else PAPER)


func draw_coin() -> void:
	if coin_anim.is_empty():
		return
	var k: float = coin_anim["t"] / coin_anim["land"]
	var at: Vector2 = coin_anim["from"].lerp(coin_anim["to"], minf(1.0, k * 1.15))
	draw_circle(at, 5, GOLD)
	draw_circle(at + Vector2(1, 1), 2, Color("8a6d33"))


func draw_guards() -> void:
	for i in 3:
		var g: Vector2 = guards[i]
		draw_set_transform(g, angles[i], Vector2(1.15, 1.15))
		draw_texture_rect(GUARD, Rect2(-16, -20, 32, 40), false)
		draw_set_transform(Vector2.ZERO)
		var badge := g + Vector2(15, -17)
		draw_circle(badge, 9, GUARD_COLORS[i])
		centered(badge + Vector2(0, 5), LETTERS[i], 12, INK)


func draw_cordelia() -> void:
	if status == "title":
		return
	draw_set_transform(p, facing, Vector2.ONE)
	var stride := sin(gait) * 4.0 if moving else 0.0
	draw_line(Vector2(-9 + stride, -5), Vector2(1 + stride, -5), INK, 5, true)
	draw_line(Vector2(-9 - stride, 5), Vector2(1 - stride, 5), INK, 5, true)
	draw_texture_rect(THIEF, Rect2(-22, -22, 44, 44), false)
	draw_set_transform(Vector2.ZERO)
	var worst: float = exposed.max()
	if worst > 0:
		draw_arc(p, 24, -PI / 2, -PI / 2 + TAU * minf(1.0, worst / EXPOSURE), 32, DANGER, 4, true)
	if lifting >= 0:
		centered(p + Vector2(0, -28), "HOLD E", 12, GOLD)
	if lift > 0:
		draw_rect(Rect2(p.x - 18, p.y + 24, 36 * lift / LIFT, 3), GOLD)
	if haul() > 0 and p.distance_to(STREET) < 30:
		centered(p + Vector2(0, -28), "E  LEAVE", 12, Color("7fd0b8"))


func draw_aim() -> void:
	if status != "play" or chapter > 0:
		return
	draw_arc(p, THROW_RANGE, 0, TAU, 64, Color(PAPER, 0.10), 1.5, true)
	var why := throw_problem(aim)
	if why == "Too far to throw.":
		return
	var col := OK_GREEN if why == "" else DANGER
	draw_arc(aim, 16, 0, TAU, 32, col, 2, true)
	if why != "":
		text(aim + Vector2(20, -12), why, 12, col)


## H: the solver's own numbers, for the curious.
func draw_numbers() -> void:
	var r := Rect2(700, 20, 300, 210)
	draw_rect(r, Color(0.03, 0.06, 0.08, 0.9))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color("7fd0b8"))
	text(r.position + Vector2(12, 20), "WHAT SOLVERFORGE SEES  ·  H hides", 11, Color("7fd0b8"), false)
	var rows := []
	for room in 4:
		rows.append("%s  pays %d  ·  stale %d" % [ROOM_NAMES[room].capitalize(), WEIGHT[room] * (1 + stale[room]), stale[room]])
	for n in noises:
		if n == null or n["age"] >= NOISE_LIFE or n["walk"].min() >= FORBIDDEN:
			continue
		var who := []
		for g in 3:
			if n["walk"][g] <= WALK_CAP:
				who.append("%s %d hop%s" % [LETTERS[g], n["walk"][g], "" if n["walk"][g] == 1 else "s"])
		rows.append("coin in %s pays %d  ·  %s" % [ROOM_NAMES[n["room"]], COIN_PAYS[n["age"]], "  ".join(who) if not who.is_empty() else "nobody close"])
	for g in 3:
		var hop_cost: int = hop[starts[g]][ends[g]] if ends[g] < POSTS else FORBIDDEN
		rows.append("%s walks %d · %s" % [LETTERS[g], hop_cost, "holds" if hop_cost == 0 else "en route"])
	var y := 40
	for row in rows:
		text(r.position + Vector2(12, y), row, 11, PAPER, false)
		y += 16
	if pending.size() == 6:
		text(r.position + Vector2(12, y + 2), "plan %d  ·  %d moves in %d ms" % [pending[3], pending[4], pending[5] / 1000], 11, MUTED, false)


func draw_strip() -> void:
	draw_rect(Rect2(0, STRIP_Y, 1024, 640 - STRIP_Y), INK)
	draw_line(Vector2(0, STRIP_Y), Vector2(1024, STRIP_Y), Color("39484a"), 1)
	text(Vector2(20, STRIP_Y + 22), hint, 15, PAPER, false)
	if replan_note != "":
		text(Vector2(20, STRIP_Y + 44), replan_note, 12, Color("ffb35c"), false)
	text(Vector2(20, STRIP_Y + (58 if replan_note != "" else 44)), "WASD move · E lift / leave · CLICK throw a coin · H what SolverForge sees · ESC pause", 11, GOLD, false)
	text(Vector2(744, STRIP_Y + 22), "BAG %d/7   COINS %d   BEST %d" % [haul(), coins, best], 13, PAPER, false)
	var c := Vector2(990, STRIP_Y + 28)
	draw_arc(c, 13, 0, TAU, 32, Color("39484a"), 4, true)
	draw_arc(c, 13, -PI / 2, -PI / 2 + TAU * t / BEAT, 32, GOLD, 4, true)
	text(Vector2(744, STRIP_Y + 44), "next re-plan in %.1f s" % maxf(0.0, BEAT - t), 11, MUTED, false)


func draw_overlay() -> void:
	if status == "play":
		return
	var titles := {"title": "LAST LOOK", "caught": "Caught.", "escaped": "Clean getaway.", "pause": "Paused."}
	var lines := {
		"title": ["Three guards, planned together by SolverForge every 3 seconds.",
			"Rooms they don't check go stale and pull them away. A heard coin",
			"sends whoever reaches it cheapest - and the others re-cover for him.",
			"Read the footprints. Find the gap. Throw the coin that makes one.",
			"", "ENTER  lesson (three short steps)     F  skip to the full heist"],
		"caught": [hint, "", "ENTER  try again"],
		"escaped": ["Banked %d / 7 in %.1f seconds." % [haul(), elapsed], "", "ENTER  " + ["go again", "next step", "next step", "the full heist: three coins"][chapter]],
		"pause": ["ESC  resume   ·   R  restart   ·   H  the watch's numbers   ·   M  sound"],
	}
	var r := Rect2(212, 196, 600, 188)
	draw_rect(Rect2(0, 0, 1024, STRIP_Y), Color(0.02, 0.04, 0.05, 0.55))
	draw_rect(r, Color(0.04, 0.07, 0.09, 0.94))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), GOLD)
	text(r.position + Vector2(28, 48), titles[status], 34, PAPER, false)
	var y := 82
	for l in lines[status]:
		text(r.position + Vector2(30, y), l, 15, GOLD if l.begins_with("ENTER") or l.begins_with("ESC") else PAPER, false)
		y += 22

# ---------------------------------------------------------------- lesson
## The lesson runs on the real watch. Each chapter scripts one coin: where it
## must land, what the guards do about it, and what Cordelia should steal.
var chapter := 0 # 0 free heist, 1..3 lesson
var stage := "throw" # throw, debrief, run
var required_regions := [] # {centre, radius} circles the coins must land in
var required_hint := ""
var thrown := 0
var guess := -1


func start_chapter(n: int) -> void:
	chapter = n
	guess = -1
	required_regions = []
	required_hint = ""
	thrown = 0
	match n:
		1:
			setup({"pos": Vector2(300, 430), "coins": 1, "clock": false,
				"hint": "Click just beside B, at his own door."})
			required_regions = [Rect2(Vector2(189, 275), Vector2(40, 0))]
			required_hint = "the Emerald doorway"
		2:
			setup({"pos": Vector2(300, 430), "coins": 2, "clock": false,
				"hint": "Pin B at his door, then walk east and pin A at the Vault door."})
			required_regions = [Rect2(Vector2(189, 275), Vector2(30, 0)),
				Rect2(Vector2(512, 143), Vector2(30, 0))]
			required_hint = "B's door, then the Vault door"
		3:
			setup({"pos": Vector2(430, 220), "coins": 2, "stale": [0, 0, 6, 1],
				"clock": false, "hint": "Click the hall north of the partition, a step from A."})
			required_regions = [Rect2(Vector2(330, 180), Vector2(30, 0))]
			required_hint = "the hall north of the partition"
	stage = "throw"
	status = "play"


func lesson_after_throw() -> void:
	thrown += 1
	if thrown < required_regions.size():
		hint = "Now the next coin: %s." % required_hint
		return
	stage = "wait_plan"
	clock_running = false


func lesson_tick() -> void:
	if stage != "wait_plan" or pending_serial != serial or pending.size() != 6:
		return
	if chapter < 3:
		stage = "debrief"
		hint = "ENTER  continue"
	else:
		stage = "predict"
		hint = "Who ends up covering the Vault?   1  A    2  B    3  C    4  nobody"


func lesson_key(k: int) -> bool:
	if chapter == 0:
		return false
	if stage == "debrief" and k in [KEY_ENTER, KEY_KP_ENTER]:
		if chapter == 1:
			start_chapter(2)
		else:
			stage = "run"
			clock_running = true
			hint = lesson_run_hint()
		return true
	if stage == "predict" and k >= KEY_1 and k <= KEY_4:
		guess = k - KEY_1
		stage = "run"
		clock_running = true
		hint = lesson_run_hint()
		return true
	if status in ["caught", "escaped"] and k in [KEY_ENTER, KEY_KP_ENTER]:
		if status == "caught":
			start_chapter(chapter)
		elif chapter < 3:
			start_chapter(chapter + 1)
		else:
			chapter = 0
			setup({})
			status = "play"
		return true
	return stage in ["predict", "debrief"]


func lesson_run_hint() -> String:
	match chapter:
		2:
			return "B left his room and nobody can cover it in time. Take the emerald and leave by the street."
		_:
			return "A walks for the coin and B turns for the Vault. The dashed timer on B's footprints is your deadline. Take the diamond, leave by the street."


func lesson_lines() -> Array:
	match [chapter, stage]:
		[1, "throw"], [1, "wait_plan"]:
			return ["1 / 3   A COIN ON A GUARD PINS HIM",
				"The obvious throw: a coin right where B stands.",
				"Investigating it pays him more than his room does,",
				"so he stays exactly where he is.",
				"Throw it in the marked circle."]
		[1, "debrief"]:
			return ["1 / 3   PINNED",
				"B did not move. His door is worth less than the coin,",
				"and the coin is where he already stands.",
				"Pinning a guard is half of every trick.",
				"", "ENTER  next: pull him away instead"]
		[2, "throw"], [2, "wait_plan"]:
			return ["2 / 3   TWO COINS OPEN A ROOM",
				"One coin is never enough: whoever stays free covers",
				"the room for him. Pin B at his door, then walk east",
				"and pin A at the Vault door."]
		[2, "predict"]:
			return ["2 / 3   PREDICT",
				"Both door guards are pinned. Who covers",
				"the Emerald room?",
				"", "1  A     2  B     3  C     4  nobody"]
		[2, "run"]:
			var right: bool = guess == 3
			return ["2 / 3   " + ("RIGHT: NOBODY - C IS THREE HOPS AWAY" if right else "NOBODY: C TAKES THREE HOPS TO GET THERE"),
				"The solver will not send C that far for a room worth",
				"less than his rotunda, and the pins hold the others.",
				"The footprints show it: nobody walks for the emerald.",
				"GO.", "Take the emerald, leave by the street."]
		[3, "predict"]:
			return ["3 / 3   PREDICT",
				"Three coins down. A is walking for the third.",
				"Who ends up covering the Vault?",
				"", "1  A     2  B     3  C     4  nobody"]
		[3, "throw"], [3, "wait_plan"], [3, "run"]:
			return ["3 / 3   PIN AND PULL, TOGETHER",
				"The diamond's room pays the most, so it is never left",
				"lightly - one coin is never enough. Pin B and C where",
				"they stand, then pull A with the third: the Vault goes",
				"stale and nobody is left to cover it. Watch the",
				"footprints thin out. GO."]
	return []


func draw_lesson() -> void:
	var lines := lesson_lines()
	if lines.is_empty():
		return
	var r := Rect2(26, 22, 372, 22 + 16 * lines.size())
	draw_rect(r, Color(0.03, 0.06, 0.08, 0.92))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color("7fd0b8"))
	for i in lines.size():
		var col := Color("7fd0b8") if i == 0 else (GOLD if lines[i].begins_with("ENTER") or lines[i].begins_with("1  A") else PAPER)
		text(r.position + Vector2(12, 18 + 16 * i), lines[i], 12 if i > 0 else 11, col, false)
	if chapter > 0 and stage == "throw":
		for k in required_regions.size():
			if k < thrown:
				continue
			var reg: Rect2 = required_regions[k]
			var c: Vector2 = reg.position
			var rr: float = reg.size.x
			var fresh_reg: bool = k == thrown
			draw_arc(c, rr, 0, TAU, 40, Color("7fd0b8", 0.9 if fresh_reg else 0.4), 2.5, true)
			draw_arc(c, rr + 6 + 3 * sin(elapsed * 5), 0, TAU, 40, Color("7fd0b8", 0.35), 2, true)
			if fresh_reg:
				centered(c + Vector2(0, -rr - 8), "THROW HERE", 11, Color("7fd0b8"))