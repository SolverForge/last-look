extends Node2D
## Last Look: Cordelia against a night watch that SolverForge re-plans every beat.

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
const VAULT := 0
const EMERALD := 1
const BRONZE := 2
const RING := [3, 4, 5, 6, 7, 8]
const POST_POS := [Vector2(512, 143), Vector2(189, 275), Vector2(660, 178),
	Vector2(512, 300), Vector2(740, 330), Vector2(740, 505), Vector2(512, 505), Vector2(284, 505), Vector2(284, 330)]
const POST_NAMES := ["Vault door", "Emerald door", "Bronze", "Rotunda N", "Rotunda NE", "Rotunda SE", "Rotunda S", "Rotunda SW", "Rotunda NW"]
const EDGES := [[0, 1], [0, 2], [3, 4], [4, 5], [5, 6], [6, 7], [7, 8], [8, 3]]
const DUTY := [30, 20, 3]
const NOISE := 100
const AGE_CAP := 9
const SEARCH := 2 # boundaries a guard stands at a noise before it is cleared
const WALK_COST := 2
const LETTERS := ["A", "B", "C"]
const GUARD_COLORS := [Color("f2c14e"), Color("7fd6e8"), Color("e58f8f")]
const BEAT := 3.0
const TURN := 0.4
const SIGHT := 130.0
const HALF_ANGLE := 0.55
const EXPOSURE := 0.35
const CONTACT := 18.0
const SPEED := 110.0
const THROW_RANGE := 300.0
const LIFT := 0.8

var watch := NightWatch.new()
var reach := PackedInt32Array()
var status := "title" # title, play, pause, caught, escaped
var p := START
var facing := -PI / 2
var gait := 0.0
var moving := false
var starts := [VAULT, EMERALD, 3]
var ends := [VAULT, EMERALD, 3]
var pending := [] # [a, b, c, soft, moves, micros] solved for the next boundary
var pending_serial := -1
var serial := 0
var in_flight := -1
var age := {}
var noise := {} # post -> boundaries a guard has stood there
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
var aim := -1
var aim_by_key := false
var replan := {} # explanation of the latest coin-driven replan
var before_coin := []
var hesitated := false
var best := 0
var best_time := 0.0
var muted := false
var cfg := ConfigFile.new()
var audio := AudioStreamPlayer.new()


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0b141b"))
	add_child(audio)
	for p_ in POST_POS.size():
		reach.append(1 << p_)
	for e in EDGES:
		reach[e[0]] |= 1 << e[1]
		reach[e[1]] |= 1 << e[0]
	if cfg.load("user://record.cfg") == OK:
		best = int(cfg.get_value("record", "haul", 0))
		best_time = float(cfg.get_value("record", "seconds", 0.0))
		muted = bool(cfg.get_value("sound", "mute", false))
	setup({})


## Reset the gallery. `o` may override: pos, coins, starts, ages, clock, hint.
func setup(o: Dictionary) -> void:
	watch = NightWatch.new()
	p = o.get("pos", START)
	facing = -PI / 2
	starts = o.get("starts", [VAULT, EMERALD, 3]).duplicate()
	ends = starts.duplicate()
	age = o.get("ages", {3: 0, 4: 4, 5: 6, 6: 8, 7: 5, 8: 2}).duplicate()
	noise = {}
	for i in 3:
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
	aim = -1
	replan = {}
	before_coin = []
	hint = o.get("hint", "Take a jewel and leave by the street door.")
	pending = []
	pending_serial = -1
	in_flight = -1
	serial += 1
	request()


func face_of(post: int) -> float:
	if post == VAULT:
		return PI / 2
	if post == EMERALD:
		return 0.0
	if post == BRONZE:
		return PI
	return (Vector2(512, 400) - POST_POS[post]).angle()


# ---------------------------------------------------------------- planning
## What every post is worth when the next leg starts, given where guards will stand.
func forecast(at: Array) -> PackedInt32Array:
	var v := PackedInt32Array([DUTY[0], DUTY[1], DUTY[2], 0, 0, 0, 0, 0, 0])
	for r in RING:
		v[r] = 0 if at.has(r) else mini(int(age.get(r, 0)) + 1, AGE_CAP)
	for n in noise:
		if int(noise[n]) + (1 if at.has(n) else 0) < SEARCH:
			v[n] += NOISE
	return v


func request() -> void:
	if in_flight >= 0:
		return
	if watch.request(PackedInt32Array(ends), reach, forecast(ends)):
		in_flight = serial


func poll() -> void:
	if in_flight >= 0:
		var r := watch.poll()
		if r.size() == 6:
			if in_flight == serial:
				pending = Array(r)
				pending_serial = serial
				if replan.get("serial", -1) == serial:
					explain_replan()
			in_flight = -1
	if in_flight < 0 and pending_serial != serial:
		request()


func evaluate(posts: Array, values: PackedInt32Array) -> int:
	var r := watch.evaluate(PackedInt32Array(ends), reach, values, PackedInt32Array(posts))
	return r[1] if r.size() == 2 and r[0] == 0 else -9999


func explain_replan() -> void:
	var values := forecast(ends)
	var now := [pending[0], pending[1], pending[2]]
	replan["score"] = pending[3]
	replan["moves"] = pending[4]
	replan["micros"] = pending[5]
	replan["values"] = values
	replan["changed"] = []
	if before_coin.size() != 3:
		return
	replan["ignore"] = evaluate(before_coin, values)
	for g in 3:
		if now[g] != before_coin[g]:
			var alt := now.duplicate()
			alt[g] = before_coin[g]
			replan["changed"].append([g, evaluate(alt, values)])


func boundary() -> void:
	starts = ends.duplicate()
	for r in RING:
		age[r] = 0 if starts.has(r) else mini(int(age.get(r, 0)) + 1, AGE_CAP)
	for n in noise.keys():
		if starts.has(n):
			noise[n] += 1
		if noise[n] >= SEARCH:
			noise.erase(n)
	hesitated = pending_serial != serial or pending.size() != 6
	if not hesitated:
		ends = [pending[0], pending[1], pending[2]]
	t = 0.0
	serial += 1
	pending = []
	poll()


func throw_coin(post: int) -> bool:
	var why := throw_problem(post)
	if why != "":
		hint = why
		return false
	coins -= 1
	before_coin = [pending[0], pending[1], pending[2]] if pending.size() == 6 and pending_serial == serial else []
	noise[post] = 0
	serial += 1
	replan = {"serial": serial, "post": post}
	hint = "The watch heard a coin at the %s." % POST_NAMES[post]
	chirp(1350, 0.12)
	if chapter > 0:
		lesson_after_throw()
	poll()
	return true


func throw_problem(post: int) -> String:
	if post < 0:
		return "Aim at a brass stud."
	if chapter > 0 and (stage != "throw" or (required >= 0 and post != required)):
		return "Not now." if stage != "throw" else "In this step: the %s." % POST_NAMES[required]
	if coins <= 0:
		return "No coins left."
	var d: float = p.distance_to(POST_POS[post])
	if d > THROW_RANGE:
		return "Too far to throw."
	if ray_len(p, p.direction_to(POST_POS[post]), d) + 1.0 < d:
		return "A wall is in the way."
	return ""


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


func move_guards() -> void:
	for i in 3:
		var a: Vector2 = POST_POS[starts[i]]
		var b: Vector2 = POST_POS[ends[i]]
		if a == b:
			guards[i] = a
			angles[i] = lerp_angle(angles[i], face_of(ends[i]), 0.2)
			continue
		var walk := clampf((t - TURN) / (BEAT - TURN - 0.35), 0.0, 1.0)
		guards[i] = a.lerp(b, walk)
		var want := a.direction_to(b).angle() if walk < 1.0 else face_of(ends[i])
		angles[i] = lerp_angle(angles[i], want, 0.25)


func step(dt: float, d: Vector2, interact: bool) -> void:
	poll()
	if chapter > 0:
		lesson_tick()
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
		var x := p + Vector2(d.x, 0) * SPEED * dt
		if legal(x):
			p = x
		var y := p + Vector2(0, d.y) * SPEED * dt
		if legal(y):
			p = y
	move_guards()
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
func nearest_post(v: Vector2, radius: float) -> int:
	var best_post := -1
	for i in POST_POS.size():
		var d: float = POST_POS[i].distance_to(v)
		if d <= radius and (best_post < 0 or d < POST_POS[best_post].distance_to(v)):
			best_post = i
	return best_post


func cycle_aim() -> void:
	var options := []
	for i in POST_POS.size():
		if throw_problem(i) == "":
			options.append(i)
	options.sort_custom(func(a, b): return p.distance_to(POST_POS[a]) < p.distance_to(POST_POS[b]))
	if options.is_empty():
		aim = -1
		hint = "No stud within throwing range."
		return
	var k := options.find(aim)
	aim = options[(k + 1) % options.size()]
	aim_by_key = true


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var at: Vector2 = make_input_local(e).position
		var hover := nearest_post(at, 40.0)
		if e is InputEventMouseMotion and (hover >= 0 or not aim_by_key):
			aim = hover
			aim_by_key = false
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and status == "play":
			throw_coin(hover)
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	key(e.keycode)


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
		KEY_TAB, KEY_Q:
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
			show_card = not show_card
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
var show_card := true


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
	draw_orders()
	draw_posts()
	for i in WALLS.size():
		draw_wall(WALLS[i], i == WALLS.size() - 1)
	draw_guards()
	draw_cordelia()
	draw_aim()
	if show_card:
		draw_card()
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


func draw_orders() -> void:
	for i in 3:
		var col: Color = GUARD_COLORS[i]
		if starts[i] != ends[i]:
			arrow(guards[i], POST_POS[ends[i]], col, false, 3)
		if pending.size() == 6 and pending[i] != ends[i]:
			arrow(POST_POS[ends[i]], POST_POS[pending[i]], Color(col, 0.85), true, 2.5)


func draw_posts() -> void:
	var values := forecast(ends)
	for i in POST_POS.size():
		var c: Vector2 = POST_POS[i]
		var duty := i < 3
		var loud := noise.has(i)
		if loud:
			var pulse := 18 + 6 * sin(elapsed * 7)
			draw_arc(c, pulse, 0, TAU, 32, Color("ff9a3c"), 3, true)
			draw_arc(c, pulse + 9, 0, TAU, 32, Color("ff9a3c", 0.4), 2, true)
		draw_circle(c, 13, Color(0.05, 0.08, 0.1, 0.85))
		draw_arc(c, 13, 0, TAU, 28, GOLD if duty else MUTED, 2, true)
		centered(c + Vector2(0, 5), str(values[i]), 13, Color("ffb35c") if values[i] >= NOISE else PAPER)
		if duty:
			var at: Vector2 = [Vector2(468, 112), Vector2(204, 243), Vector2(680, 183)][i]
			text(at, "%s  %d" % [POST_NAMES[i].to_upper(), values[i]], 11, Color("ffb35c") if loud else GOLD)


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
	if status != "play" or aim < 0 or (chapter > 0 and stage != "throw"):
		return
	var c: Vector2 = POST_POS[aim]
	var why := throw_problem(aim)
	var col := OK_GREEN if why == "" else DANGER
	draw_dashed_line(p, c, Color(col, 0.7), 1.5, 5, true)
	draw_arc(c, 20, 0, TAU, 32, col, 2.5, true)
	for k in 4:
		var d := Vector2.from_angle(k * PI / 2)
		draw_line(c + d * 16, c + d * 26, col, 2.5, true)
	var label := (("SPACE" if aim_by_key else "CLICK") + "  throw coin") if why == "" else why
	text(c + Vector2(24, -14), label, 12, col)


func plan_line(g: int) -> String:
	var from: String = POST_NAMES[ends[g]]
	if pending.size() != 6:
		return "%s  %s  …" % [LETTERS[g], from]
	if pending[g] == ends[g]:
		return "%s  holds %s" % [LETTERS[g], from]
	return "%s  %s → %s" % [LETTERS[g], from, POST_NAMES[pending[g]]]


func draw_card() -> void:
	var r := Rect2(718, 22, 280, 132)
	draw_rect(r, Color(0.03, 0.06, 0.08, 0.88))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), GOLD)
	text(r.position + Vector2(12, 20), "NEXT WATCH PLAN · SOLVERFORGE", 11, GOLD, false)
	var values := forecast(ends)
	for g in 3:
		var y := 42 + g * 18
		text(r.position + Vector2(12, y), plan_line(g), 12, GUARD_COLORS[g], false)
		if pending.size() == 6:
			var pts: int = values[pending[g]] - (WALK_COST if pending[g] != ends[g] else 0)
			text(r.position + Vector2(240, y), "%+d" % pts, 12, PAPER, false)
	if pending.size() == 6:
		text(r.position + Vector2(12, 100), "score %d   ·   %d moves tried in %.1f ms" % [pending[3], pending[4], pending[5] / 1000.0], 11, MUTED, false)
	if replan.has("score") and replan.get("serial", -1) == pending_serial:
		text(r.position + Vector2(12, 120), replan_reason(), 11, Color("ffb35c"), false)
	else:
		text(r.position + Vector2(12, 120), "Numbers on the floor = points per post.", 11, MUTED, false)


## The changed guard whose old order is still legal and scores best: the
## runner-up SolverForge rejected.
func best_alternative() -> Array:
	var found := []
	for c in replan.get("changed", []):
		if c[1] > -9999 and (found.is_empty() or c[1] > found[1]):
			found = c
	return found


func replan_reason() -> String:
	var post: int = replan["post"]
	var alt := best_alternative()
	if not alt.is_empty():
		return "If %s kept its old order: %d (%+d)." % [LETTERS[alt[0]], alt[1], alt[1] - replan["score"]]
	if ends.has(post):
		return "%s already stands there: holding earns %d now." % [LETTERS[ends.find(post)], replan["values"][post]]
	return "Coin out of reach this beat; the plan holds."


func draw_strip() -> void:
	draw_rect(Rect2(0, STRIP_Y, 1024, 640 - STRIP_Y), INK)
	draw_line(Vector2(0, STRIP_Y), Vector2(1024, STRIP_Y), Color("39484a"), 1)
	text(Vector2(20, STRIP_Y + 22), hint, 15, PAPER, false)
	text(Vector2(20, STRIP_Y + 44), "WASD move · E lift / leave · click stud or TAB + SPACE throw · H plan card · ESC pause", 11, GOLD, false)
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
		"title": ["Every 3 seconds SolverForge re-plans the night watch.", "Each guard takes one post next to its own; no two share one;", "the plan that collects the most points wins. A coin adds 100 points to a post.", "", "ENTER  lesson (three short steps)     F  skip to the full heist"],
		"caught": [hint, "", "ENTER  try again"],
		"escaped": ["Banked %d / 7 in %.1f seconds." % [haul(), elapsed], "", "ENTER  " + (["go again", "next step", "next step", "full heist: both jewels, three coins"][chapter])],
		"pause": ["ESC  resume   ·   R  restart   ·   M  sound"],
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
## The lesson runs on the real watch. Each chapter is a fresh setup; only the
## stud you may throw at and when the beat clock runs are scripted.
var chapter := 0 # 0 free heist, 1..3 lesson
var stage := "" # throw, debrief, predict, run
var required := -1
var guess := -1


func start_chapter(n: int) -> void:
	chapter = n
	guess = -1
	match n:
		1:
			setup({"pos": Vector2(445, 195), "coins": 1, "clock": false, "hint": "Click the stud at the Emerald door."})
			required = EMERALD
		2:
			setup({"pos": Vector2(445, 195), "coins": 1, "clock": false, "hint": "Click the Bronze stud beside the Vault."})
			required = BRONZE
		3:
			setup({"pos": Vector2(440, 170), "coins": 2, "clock": false, "hint": "Throw at the Emerald door and at the Bronze, both before the next re-plan."})
			required = -1
	stage = "throw"
	status = "play"


func lesson_after_throw() -> void:
	if chapter == 3:
		clock_running = true
		if coins == 0:
			stage = "run"
			hint = "When A leaves the doorway, go. B's dashed arrow shows him coming for the Vault."
		return
	stage = "wait_plan"


func lesson_tick() -> void:
	if stage != "wait_plan" or pending_serial != serial or pending.size() != 6:
		return
	if chapter == 1:
		stage = "debrief"
		hint = "ENTER  next: the handoff"
	elif chapter == 2:
		stage = "predict"
		hint = "Who will stand in the Vault doorway next?   1  A    2  B    3  C    4  nobody"


func lesson_key(k: int) -> bool:
	if chapter == 0:
		return false
	if stage == "debrief" and k in [KEY_ENTER, KEY_KP_ENTER]:
		start_chapter(2)
		return true
	if stage == "predict" and k >= KEY_1 and k <= KEY_4:
		guess = k - KEY_1
		stage = "run"
		clock_running = true
		hint = "Hide south of the partition until B has passed."
		return true
	if status == "caught" and k in [KEY_ENTER, KEY_KP_ENTER]:
		start_chapter(chapter)
		return true
	if status == "escaped" and k in [KEY_ENTER, KEY_KP_ENTER]:
		if chapter < 3:
			start_chapter(chapter + 1)
		else:
			chapter = 0
			setup({})
			status = "play"
		return true
	return stage in ["predict", "debrief"]


func lesson_lines() -> Array:
	match [chapter, stage]:
		[1, "throw"], [1, "wait_plan"]:
			return ["1 / 3   THE WATCH IS AN OPTIMIZER",
				"Every 3 s SolverForge re-plans the guards. Each one",
				"stays or steps to a linked post; no two share a post.",
				"The plan with the most points wins: the numbers on",
				"the floor. Doors pay 30 and 20, so A and B never leave.",
				"Try the obvious: throw a coin at B's door."]
		[1, "debrief"]:
			return ["1 / 3   THE COIN PINNED HIM",
				"The coin added 100 to the post B already holds.",
				"Holding now earns him 120: the door stays shut.",
				"A coin on a guard pins him there.",
				"",
				"ENTER  next"]
		[2, "throw"], [2, "wait_plan"]:
			return ["2 / 3   THE HANDOFF",
				"Throw the coin next to the other door instead:",
				"the Bronze, beside A at the Vault."]
		[2, "predict"]:
			return ["2 / 3   PREDICT",
				"A will walk to the coin: +103.",
				"The Vault would stand empty. Who covers it?",
				"",
				"1  A     2  B     3  C     4  nobody"]
		[2, "run"]:
			var right := guess == 1
			return ["2 / 3   " + ("RIGHT: B COVERS THE VAULT" if right else "B COVERS THE VAULT"),
				"The Vault pays 30, B's door only 20. Moving B scores",
				"%d; keeping him home scores %d. SolverForge takes" % [replan.get("score", 0), best_alternative()[1] if not best_alternative().is_empty() else 0],
				"the higher plan, so the Emerald door opens.",
				"Hide south of the partition, let B pass, take",
				"the emerald, leave by the street."]
		[3, "throw"], [3, "run"]:
			return ["3 / 3   PIN AND PULL",
				"The Vault holds the Last Look diamond. Pull A",
				"with the Bronze and B covers it, unless he is",
				"pinned: a coin on his door pays him 120 > 30.",
				"Throw both before the next re-plan, wait for A",
				"to leave, take the diamond, leave by the street."]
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