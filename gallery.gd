extends Node2D
## Last Look: Cordelia against a night watch that SolverForge re-plans every beat.
## Heard coins and unattended rooms affect all three assignments.

# ---------------------------------------------------------------- floor plan
const STRIP_Y := 584.0
const FLOOR := Rect2(20, 16, 984, 554)
const Floors = preload("res://levels.gd")
const CampaignUI = preload("res://campaign_ui.gd")
var book := preload("res://book.gd").new()
var profile_path := "user://campaign.cfg"
var job := 0
var loaded_job := -1
var screen_age := 0.0
var cause := ""
var report := {}
var ranked := false
var ticks := 0
var calls := 0
var unseen := 0.0
var warned := false
var bird_exposure := 0.0
var notice := ""
var notice_time := 0.0
var WALLS: Array
var CASES: Array
var START: Vector2
var STREET: Vector2
var JEWELS: Array
var JEWEL_NAMES: Array
var JEWEL_COLORS: Array

const JEWEL_VALUES := [2, 5]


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
var POST_POS: Array
var POST_NAMES: Array

const ROOM_OF := [0, 0, 1, 1, 2, 2, 2, 3, 3]
var ROOM_NAMES: Array

const WEIGHT := [14, 11, 2, 2]
const ALERT_WEIGHT := 8 # a room with bagged evidence holds the watch
const STALE_CAP := 5
const HOP_PX := 240.0
const WALK_CAP := 2
const EARSHOT := 520.0
const COIN_PAYS := [60, 40, 20]
const NOISE_LIFE := 3 # beats a coin stays audible
const GUARD_COLORS := [Color("f2c14e"), Color("7fd6e8"), Color("e58f8f")]
var GUARD_STARTS: Array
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
var p := Vector2.ZERO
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
var suspicion := false # a found coin taught the watch the thief throws
var alerted := [false, false, false, false] # rooms with bagged evidence
var noises := [] # [{pos, age, room, walk: [cost per guard]}]
var guards := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var angles := [0.0, 0.0, 0.0]
var exposed := [0.0, 0.0, 0.0]
var t := 0.0
var clock_running := true
var taken := [false, false]
const PERIPHERAL := 100.0
const DIFFICULTIES := [
	{"name": "Venture Funded", "coins": 10, "face": "humor",
	"lines": ["Ten coins. Burn rate is a rumor.", "Every guard gets an answer."]},
	{"name": "Seed Round", "coins": 7, "face": "scrutiny",
	"lines": ["Seven coins. Runway is real now.", "Every throw has to show traction."]},
	{"name": "Bootstrapped", "coins": 5, "face": "resolve",
	"lines": ["Five coins. Profitable by midnight.", "The watch is fully staffed; your margins are not."]},
]
var level := 1 # Seed Round, unless you pick otherwise on the title
var purse := 7
var coins := purse
var stealth := false
var stride_left := 0.0
var foot_count := 0
var veil_flash := 0.0
var glance := [0.0,0.0,0.0]
var heard_at := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var step_player := AudioStreamPlayer.new()
var soles := []
const PORTRAITS := {
	relief = preload("res://assets/cordelia/cordelia-relief.png"),
	scrutiny = preload("res://assets/cordelia/cordelia-scrutiny.png"),
	resolve = preload("res://assets/cordelia/cordelia-resolve.png"),
	humor = preload("res://assets/cordelia/cordelia-humor.png"),
	awe = preload("res://assets/cordelia/cordelia-awe.png"),
}

var lift := 0.0
var lifting := -1
var elapsed := 0.0
var coin_anim := {} # {from, to, t} while a thrown coin is in the air
var best := 0
var best_time := 0.0
var cfg := ConfigFile.new()
var audio := AudioStreamPlayer.new()
var hop := [] # hop[target][target], 0..2 or FORBIDDEN

# ---------------------------------------------------------------- nav matrix
const CELL := 8.0
const BODY_RADIUS := 9.0
var walk_graph := AStar2D.new()
var route_goals := [Vector2.INF,Vector2.INF,Vector2.INF]
var routes := [PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
var route_index := [0,0,0]

# Segment versus the interior of a body-expanded solid (slab intersection).
func walk_clear(a: Vector2,b: Vector2) -> bool:
	if not legal(a) or not legal(b): return false
	for solid: Rect2 in WALLS + CASES:
		var box := solid.grow(BODY_RADIUS)
		var enter := 0.0
		var leave := 1.0
		for k in 2:
			var d := b[k]-a[k]
			if is_zero_approx(d):
				if a[k]<box.position[k] or a[k]>=box.end[k]:
					enter = 2.0
					break
			else:
				var x := (box.position[k]-a[k])/d
				var y := (box.end[k]-a[k])/d
				enter = maxf(enter,minf(x,y))
				leave = minf(leave,maxf(x,y))
		if enter <= leave: return false
	return true

func build_walk_graph() -> void:
	for solid: Rect2 in WALLS + CASES:
		var box := solid.grow(BODY_RADIUS+1.0)
		for corner: Vector2 in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
			if legal(corner): connect_walk_point(corner)

func connect_walk_point(pnt: Vector2) -> int:
	var ids := walk_graph.get_point_ids()
	var id := walk_graph.get_available_point_id()
	walk_graph.add_point(id,pnt)
	for other in ids:
		if walk_clear(pnt,walk_graph.get_point_position(other)): walk_graph.connect_points(id,other)
	return id

func walk_route(a: Vector2,b: Vector2) -> PackedVector2Array:
	if walk_clear(a,b): return PackedVector2Array([b])
	var src := connect_walk_point(a)
	var dst := connect_walk_point(b)
	var path := walk_graph.get_point_path(src,dst)
	walk_graph.remove_point(src)
	walk_graph.remove_point(dst)
	return path.slice(1) if not path.is_empty() else path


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
	noises[slot] = {"pos": at, "age": 0, "room": room, "walk": walk, "stamp": serial}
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
	return Floors.in_room(job, v, room)

func nearest_open_slot() -> int:
	for k in NOISES:
		if k >= noises.size() or noises[k] == null:
			return k
	var oldest := 0
	for k in NOISES:
		if noises[k].get("stamp",-1) < noises[oldest].get("stamp",-1):
			oldest = k
	return oldest


# ---------------------------------------------------------------- lifecycle
var music: Array[AudioStreamPlayer] = []
var track_gain := [1.0, 1.0]

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0b141b"))
	add_child(audio)
	add_child(step_player)
	for quiet in [false,true]:
		for left in [false,true]: soles.append(make_sole(quiet,left))
	for t in watch.song_tracks():
		var player := AudioStreamPlayer.new()
		var pcm: PackedByteArray = watch.song_pcm(t)
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.stereo = true
		wav.mix_rate = watch.song_rate()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = pcm.size() / 4 # frames of 2 channels x 2 bytes
		wav.data = pcm
		player.stream = wav
		player.volume_db = -60.0
		add_child(player)
		music.append(player)
	music[0].play()
	book.load_profile(profile_path)
	if cfg.load("user://record.cfg") == OK:
		best = int(cfg.get_value("record", "haul", 0))
		best_time = float(cfg.get_value("record", "seconds", 0.0))
		for i in 2: volumes[i] = clampf(float(cfg.get_value("audio", str(i), volumes[i])),0,1)
	apply_mix()
	setup({})


## Reset the gallery. `o` may override: pos, coins, stale, clock, hint.
func setup(o: Dictionary) -> void:
	watch = NightWatch.new()
	if loaded_job != job:
		Floors.load_floor(self, job)
		loaded_job = job
		walk_graph.clear()
		build_walk_graph()
	build_hop_matrix()
	ticks = 0
	calls = 0
	unseen = 0.0
	warned = false
	bird_exposure = 0.0
	cause = ""
	report = {}
	notice_time = 0.0
	aim = Vector2.ZERO
	smug = 0.0
	moving = false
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
	route_goals.fill(Vector2.INF)
	coins = o.get("coins", purse)
	suspicion = false
	alerted = [false, false, false, false]
	stealth = o.get("stealth", false)
	stride_left = 4.0
	foot_count = 0
	veil_flash = 0.0
	glance.fill(0.0)
	lift = 0.0
	lifting = -1
	elapsed = 0.0
	t = 0.0
	clock_running = o.get("clock", true)
	coin_anim = {}
	pending = []
	pending_serial = -1
	in_flight = false
	serial += 1
	request()


func face_of(t: int) -> float:
	return Floors.face(self, t)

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
		rooms.append(noises[k]["room"] if k < noises.size() and noises[k] != null else 2)
	for g in 3:
		for tt in TARGETS:
			if tt < POSTS:
				walk1.append(hop[starts[g]][tt])
				noise_pay.append(0)
			elif tt - POSTS < noises.size() and noises[tt - POSTS] != null and noises[tt - POSTS]["age"] < NOISE_LIFE and not noises[tt - POSTS].get("found", false):
				var cost: int = noises[tt - POSTS]["walk"][g]
				walk1.append(cost)
				var base: int = COIN_PAYS[noises[tt - POSTS]["age"]]
				if suspicion: base = base >> 1
				if job == 2 and g == 2: base += base >> 1
				noise_pay.append(0 if cost >= FORBIDDEN else base)
			else:
				walk1.append(FORBIDDEN)
				noise_pay.append(0)
	var check1 := PackedInt32Array()
	for r in 4:
		check1.append(WEIGHT[r] * (1 + stale[r]) + (ALERT_WEIGHT if alerted[r] else 0))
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
			pending = Array(r)
			pending_serial = serial
			for gi in 3:
				# A guard who bagged a coin holds his search until the sound's
				# beat runs out; the solver plans around him, not over him.
				var hold: bool = ends[gi] >= POSTS and ends[gi] - POSTS < noises.size() and noises[ends[gi] - POSTS] != null and noises[ends[gi] - POSTS].get("found", false) and noises[ends[gi] - POSTS]["age"] < NOISE_LIFE
				if job == 2 and gi == 2 and r[gi] >= POSTS and ends[gi] != r[gi] and not hold:
					chirp(260, 0.055)
				ends[gi] = r[gi] if not hold else ends[gi]
	if not in_flight and pending_serial != serial:
		request()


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
	# A guard who bagged a coin stays on his search until the sound's beat
	# runs out - protocol, not wandering - and only then returns to the plan.
	for i in 3:
		if ends[i] >= POSTS and ends[i] - POSTS < noises.size() and noises[ends[i] - POSTS] != null and noises[ends[i] - POSTS].get("found", false):
			starts[i] = ends[i]
			ends[i] = ends[i]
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
	if not FLOOR.has_point(at):
		return "Outside gallery"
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
	if why != "" or not coin_anim.is_empty():
		return false
	coins -= 1
	var flight := clampf(p.distance_to(at) / 900.0, 0.15, 0.35)
	coin_anim = {"from": p, "dir": p.direction_to(at), "dist": p.distance_to(at), "t": 0.0, "land": flight}
	chirp(1350, 0.12)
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
	# Reusing a noise slot must not relocate a guard's last known post.
	for i in 3:
		if starts[i] == POSTS+slot:
			var near := 0
			for j in POSTS:
				if guards[i].distance_to(POST_POS[j]) < guards[i].distance_to(POST_POS[near]): near = j
			starts[i] = near
	land_noise(at, slot)
	smug = 2.5
	chirp(1910,0.17)
	serial += 1
	pending = []
	pending_serial = -1
	poll()
	coin_anim = {}


# ---------------------------------------------------------------- simulation
func legal(v: Vector2) -> bool:
	if not FLOOR.grow(-BODY_RADIUS).has_point(v):
		return false
	for r in WALLS + CASES:
		if r.grow(BODY_RADIUS).has_point(v):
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
	return ((not stealth and d < PERIPHERAL) or watch.in_cone(g, Vector2.from_angle(angles[i]), target, SIGHT, cos(HALF_ANGLE))) \
		and ray_len(g, g.direction_to(target), d) + 0.01 >= d


## A guard who reaches his coin bags it as evidence. He stays to search the
## room for his beat; the radio goes out and takes effect at the next
## boundary: the room is marked as the thief's ground and draws weight for
## the rest of the run - the far guard comes to COVER it - and every later
## coin pays half, because the watch no longer buys a sound on faith.
func bag_evidence(i: int) -> void:
	var k: int = ends[i] - POSTS
	if k >= noises.size() or noises[k] == null or noises[k].get("found", false):
		return
	noises[k]["found"] = true
	noises[k]["age"] = NOISE_LIFE # bagged: it stops calling anyone
	alerted[noises[k]["room"]] = true
	if not suspicion: flash("Word’s out. Coins count half.")
	suspicion = true
	glance[i] = 0.9
	chirp(540, 0.07)


func move_guards(dt: float) -> void:
	if not clock_running: return
	for i in 3:
		var goal := target_pos(ends[i])
		if guards[i] == goal:
			if ends[i] >= POSTS:
				bag_evidence(i)
			angles[i] = lerp_angle(angles[i],face_of(ends[i]),0.2)
			continue
			angles[i] = lerp_angle(angles[i],face_of(ends[i]),0.2)
			continue
		if route_goals[i] != goal:
			route_goals[i] = goal
			routes[i] = walk_route(guards[i],goal)
			route_index[i] = 0
		var left := SPEED*dt
		while left > 0 and route_index[i] < routes[i].size():
			var target: Vector2 = routes[i][route_index[i]]
			var here: Vector2 = guards[i]
			guards[i] = here.move_toward(target,left)
			if guards[i] != here: angles[i] = lerp_angle(angles[i],here.direction_to(target).angle(),0.25)
			left -= here.distance_to(target)
			if guards[i] == target: route_index[i] += 1


func step(dt: float, d: Vector2, interact: bool) -> void:
	poll()
	fly_coin(dt)
	if status != "play":
		return
	ticks += 1
	elapsed += dt
	if job > 0 and fmod(elapsed + 0.12, BEAT) < dt: chirp(1180, 0.035)
	if clock_running:
		t += dt
		if t >= BEAT:
			boundary()
	veil_flash = maxf(0.0, veil_flash-dt)
	var before := p
	moving = d.length_squared() > 0.0
	if moving:
		d = d.normalized()
		facing = d.angle()
		gait += dt * 12.0
		var x := p + Vector2(d.x, 0) * SPEED * dt * (0.8 if stealth else 1.15)
		if legal(x):
			p = x
		var y := p + Vector2(0, d.y) * SPEED * dt * (0.8 if stealth else 1.15)
		if legal(y):
			p = y
	var travelled := before.distance_to(p)
	if travelled > 0.001:
		stride_left -= travelled
		if stride_left <= 0:
			footfall()
			stride_left += 32.0 if stealth else 40.0
	move_guards(dt)
	for i in 3:
		if glance[i] > 0:
			glance[i] -= dt
			angles[i] = lerp_angle(angles[i], guards[i].direction_to(heard_at[i]).angle(),0.55)
		exposed[i] = exposed[i] + dt if sees(i, p) else 0.0
		var touch: bool = guards[i].distance_to(p) < CONTACT
		if exposed[i] >= EXPOSURE or touch:
			cause = ["Gold watch", "Blue watch", "The Auditor" if job == 2 else "Rose watch"][i]
			cause += " · contact" if touch else " · spotted"
			finish(false)
			return
	bird_exposure = bird_exposure + dt if job > 0 and Floors.bird_sees(self) else 0.0
	if bird_exposure >= EXPOSURE:
		cause = "Clockwork Peacock · spotted"
		finish(false)
		return
	var sight := maxf(bird_exposure, exposed.max())
	unseen = unseen + dt if sight == 0 else 0.0
	if unseen >= 0.5: warned = false
	if sight >= 0.15 and not warned:
		warned = true
		calls += 1
		flash("Close call!", 0.75)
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
			flash(JEWEL_NAMES[near] + "  ·  E at the street to escape")
			lift = 0.0
			chirp(850, 0.13)


func haul() -> int:
	var n := 0
	for j in 2:
		if taken[j]:
			n += JEWEL_VALUES[j]
	return n


func finish(win: bool) -> void:
	if status != "play": return
	# Direct setup() sessions (route harnesses) have no ranked attempt either.
	guided = not ranked
	if ranked:
		if win:
			report = book.escape(int(taken[0]) + 2 * int(taken[1]), purse - coins, calls, ticks)
		else:
			book.capture()
	ranked = false
	screen("escaped" if win else "caught")
	chirp(720.0 if win else 120.0, 0.25)

func flash(message: String, seconds := 2.2) -> void:
	notice = message
	notice_time = seconds

func save_settings() -> void:
	for i in 2: cfg.set_value("audio", str(i), volumes[i])
	cfg.set_value("record", "haul", best)
	cfg.set_value("record", "seconds", best_time)
	cfg.save("user://record.cfg")


# Heel strike, toe scrape, and one short reflection off the marble.
func make_sole(quiet: bool, left: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 751 if left else 911
	var bytes := PackedByteArray()
	bytes.resize(10584)
	var grain := 0.0
	for i in 5292:
		var sec := i / 22050.0
		grain = lerpf(grain,rng.randf_range(-1,1),0.18 if quiet else 0.52)
		var tap := sin(TAU*(82.0 if left else 94.0)*sec + 1.8*(1-exp(-60*sec)))*exp(-38*sec)
		var scrape := grain * (exp(-53*sec) + 0.55*exp(-absf(sec-0.065)*52))
		var sample := (0.52*tap + scrape*0.68)*minf(1,sec*550)
		if i >= 1350: sample += bytes.decode_s16((i-1350)*2)/32768.0*0.16
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*28000))
	wav.data = bytes
	return wav

func footfall() -> void:
	foot_count += 1
	step_player.stream = soles[(2 if stealth else 0) + foot_count%2]
	step_player.volume_db = linear_to_db(maxf(0.00001,volumes[1])) - (12 if stealth else 1)
	step_player.play()
	if not stealth:
		for i in 3:
			var ear: Vector2 = guards[i]
			var d := ear.distance_to(p)
			if d < 165 and ray_len(ear,ear.direction_to(p),d)+0.01 >= d:
				heard_at[i] = p
				glance[i] = 0.8

func chirp(hz: float, seconds: float) -> void:
	if volumes[1] <= 0:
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
		if status != "play":
			var idx := menu_hit(at)
			if idx >= 0:
				selected = idx
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					if status == "sound" and idx < 2: adjust(idx, (at.x - 214.0) / 160.0)
					else: choose(idx)
			return
		aim = at
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and status == "play" and coin_anim.is_empty():
			if PLAY_AREA.has_point(at):
				throw_coin(at)
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	key(e.keycode)


var aim := Vector2.ZERO

func key(k: int) -> void:
	if status != "play":
		if k in [KEY_DOWN, KEY_S]: selected = posmod(selected + 1, choices().size())
		elif k in [KEY_UP, KEY_W]: selected = posmod(selected - 1, choices().size())
		elif status == "sound" and selected < 2 and k in [KEY_LEFT,KEY_RIGHT]: adjust(selected, volumes[selected] + (0.1 if k == KEY_RIGHT else -0.1))
		elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: choose(selected)
		elif k == KEY_ESCAPE and status == "pause": screen("play")
		elif k == KEY_ESCAPE and status != "title": choose(choices().size()-1)
		elif k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			selected = posmod(selected + (1 if k in [KEY_D, KEY_RIGHT] else -1), choices().size())
		return
	match k:
		KEY_ESCAPE: screen("pause")
		KEY_SHIFT:
			stealth = not stealth
			veil_flash = 0.45
			chirp(390 if stealth else 610,0.09)
		KEY_TAB: cycle_aim()
		KEY_SPACE: throw_coin(aim)


func _exit_tree() -> void:
	for player in music + [audio, step_player]:
		player.stop()
		player.stream = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and ranked:
		book.abandon()
		ranked = false
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and status == "play":
		screen("pause")


func _physics_process(dt: float) -> void:
	if status == "escaped" and not guided and screen_age < 1.5 and screen_age + dt >= 1.5:
		chirp(145, 0.1)
	screen_age += dt
	notice_time = maxf(0, notice_time - dt)
	queue_redraw()
	title_t += dt
	music_mix(dt)
	mood_t = minf(1.0, mood_t + dt * 3.5)
	smug = maxf(0.0, smug - dt)
	mood_update()
	if status != "play": return
	var d := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var nudge := Vector2(int(Input.is_key_pressed(KEY_L)) - int(Input.is_key_pressed(KEY_J)),
		int(Input.is_key_pressed(KEY_K)) - int(Input.is_key_pressed(KEY_I)))
	if nudge != Vector2.ZERO:
		if aim == Vector2.ZERO: aim = p
		aim = (aim + nudge.normalized() * 210 * dt).clamp(FLOOR.position, FLOOR.end - Vector2.ONE)
	step(dt, d, Input.is_key_pressed(KEY_E))

# ---------------------------------------------------------------- drawing
const THIEF := preload("res://assets/cordelia/overhead.png")
const THIEF_WALK := preload("res://assets/cordelia/overhead-walk.png")
const THIEF_WALK2 := preload("res://assets/cordelia/overhead-walk2.png")
const FLOOR_ART := preload("res://assets/glass-wing.svg")
const INK := Color("0b141b")
const PAPER := Color("eee8da")
const GOLD := Color("e0b96a")
const MUTED := Color("9fb0ab")
const DANGER := Color("e0563f")
const OK_GREEN := Color("8fe0a0")
var title_t := 0.0
var selected := 0
var return_to := "title"
var volumes := [0.7, 0.85]
var guided := false
const VAULT_ART := preload("res://assets/night-vault.svg")

func font() -> Font:
	return ThemeDB.fallback_font


func text(at: Vector2, s: String, size: int, col: Color = PAPER, outline := true) -> void:
	if outline:
		draw_string_outline(font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.04, 0.07, 0.09, 0.9))
	draw_string(font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func centered(at: Vector2, s: String, size: int, col: Color = PAPER) -> void:
	var w := font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(at - Vector2(w / 2, 0), s, size, col)





func _draw() -> void:
	if status not in ["play", "pause", "sound"]:
		CampaignUI.draw(self)
		draw_message()
		return
	if status == "sound" and return_to == "title":
		draw_menu()
		return
	if job == 0: draw_texture_rect(FLOOR_ART, Rect2(0, 0, 1024, STRIP_Y), false)
	else: Floors.draw_floor(self)
	draw_street()
	for c in CASES:
		draw_rect(c.grow(3), Color(0, 0, 0, 0.25))
		draw_rect(c, Color("384341"))
		draw_rect(c.grow(-3),Color("34232c"))
		var pin: Vector2 = c.get_center()-Vector2(12,0)
		for j in 3:
			var at := pin+Vector2(j*12,0)
			draw_arc(at,4.2,0,TAU,16,GOLD,1.4,true)
			draw_circle(at+Vector2.UP*3,2,Color("c3ded5"),true,-1,true)
		draw_colored_polygon(PackedVector2Array([c.position+Vector2(3,2),c.position+Vector2(24,2),c.position+Vector2(10,24),c.position+Vector2(3,24)]),Color(0.8,0.98,1.0,0.17))
		draw_rect(c, Color(0.85, 0.96, 1.0, 0.7), false, 1.5)
	draw_jewels()
	if job > 0: Floors.draw_bird(self)
	draw_cones()
	draw_noises()
	for i in WALLS.size():
		draw_wall(WALLS[i], job == 0 and i == WALLS.size() - 1)
	draw_guards()
	if job == 2: Floors.draw_auditor(self)
	draw_cordelia()
	draw_coin()
	draw_aim()
	if status == "play": draw_inventory()
	else: draw_menu()
	draw_message()

func draw_message() -> void:
	if book.save_failed:
		centered(Vector2(512, 16), "Save failed · progress in memory only", 13, DANGER)
	elif notice_time > 0:
		centered(Vector2(512, 31), notice, 15, PAPER)


func draw_street() -> void:
	draw_rect(Rect2(470, 566, 84, 18), Color("19303a"))
	draw_rect(Rect2(470, 566, 84, 3), Color("7fd0b8"))
	if haul() > 0:
		var glow := 0.4+0.4*sin(elapsed*3)
		for dx in [-34,34]:
			var beacon := Vector2(512+dx,559)
			draw_circle(beacon,6,Color(OK_GREEN,glow*0.35),true,-1,true)
			draw_circle(beacon,2.4,OK_GREEN,true,-1,true)
	centered(Vector2(512, 574), "EXIT", 11, Color("7fd0b8"))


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
			draw_circle(c, 12, Color("15181e"), true, -1, true)
			draw_arc(c, 12, .15, PI-.15, 20, Color("68515a"), 1.5, true)
			continue
		var glow := 0.55 + 0.25 * sin(elapsed * 3 + j)
		draw_circle(c, 30, Color(JEWEL_COLORS[j], 0.12 * glow))
		var gem := PackedVector2Array([c + Vector2(-9, -2), c + Vector2(-4, -9), c + Vector2(4, -9), c + Vector2(9, -2), c + Vector2(0, 10)])
		draw_colored_polygon(gem, JEWEL_COLORS[j])
		draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[4], gem[0]]), Color(1, 1, 1, 0.8), 1, true)
		draw_line(gem[1], gem[4], Color(1, 1, 1, 0.6), 1, true)
		var flash := pow(maxf(0.0,sin(elapsed*1.6+j*2)),14)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(gem[2]-axis*6*flash,gem[2]+axis*6*flash,Color(PAPER,flash),1.2,true)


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
		if not stealth:
			var fringe := PackedVector2Array()
			for k in 48:
				var ray := Vector2.from_angle(TAU*k/48.0)
				fringe.append(guards[i]+ray*ray_len(guards[i],ray,PERIPHERAL))
			draw_colored_polygon(fringe, Color(GUARD_COLORS[i],0.07))
			draw_polyline(fringe+PackedVector2Array([fringe[0]]),Color(GUARD_COLORS[i],0.20),1,true)
		draw_colored_polygon(poly, Color(DANGER if hot else GUARD_COLORS[i], 0.30 if hot else 0.16))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color(GUARD_COLORS[i], 0.55), 1, true)


func draw_noises() -> void:
	for n in noises:
		if n == null or n["age"] >= NOISE_LIFE:
			continue
		var c: Vector2 = n["pos"]
		var pulse := 8 + fmod(elapsed * 27.0,21.0)
		draw_circle(c,3,GOLD,true,-1,true)
		draw_arc(c, pulse, 0, TAU, 32, Color("ff9a3c", 1.0 - float(n["age"]) / NOISE_LIFE), 3, true)
		draw_arc(c, pulse + 8, 0, TAU, 32, Color("ff9a3c", 0.4), 2, true)





func draw_coin() -> void:
	if coin_anim.is_empty():
		return
	var k: float = coin_anim["t"] / coin_anim["land"]
	var at: Vector2 = coin_anim["from"] + coin_anim["dir"] * coin_anim["dist"] * k + Vector2.UP * sin(PI*k) * minf(30.0,coin_anim["dist"]*0.1)
	var shadow: Vector2 = coin_anim["from"] + coin_anim["dir"] * coin_anim["dist"] * k
	draw_circle(shadow, 5, Color(0,0,0,0.42), true, -1, true)
	draw_circle(at, 5, GOLD)
	draw_circle(at + Vector2(1, 1), 2, Color("8a6d33"))


## The watch, drawn: dark coats, caps, and a rifle held across. Vector
## shapes stay sharp at any window size, unlike the 33x43 pack sprite.
func draw_guards() -> void:
	for i in 3:
		var g: Vector2 = guards[i]
		draw_circle(g + Vector2(2, 4), 15.0, Color(0, 0, 0, 0.3))
		draw_set_transform(g, angles[i], Vector2(1.0, 0.82))
		draw_circle(Vector2.ZERO, 13.0, Color("222e38")) # coat
		draw_circle(Vector2.ZERO, 13.0, Color(GUARD_COLORS[i], 0.14))
		draw_circle(Vector2(-3, 9), 5.0, Color("1a242c")) # left shoulder
		draw_circle(Vector2(-3, -9), 5.0, Color("1a242c")) # right shoulder
		draw_set_transform(Vector2.ZERO)
		# The rifle, held across at an angle to his facing.
		var side := Vector2.from_angle(angles[i] + PI / 2)
		var front := Vector2.from_angle(angles[i])
		draw_line(g + side * 5 + front * 6, g + side * 2 + front * 22, Color("101820"), 4.0, true)
		draw_line(g + side * 5 + front * 6, g + side * 2 + front * 13, Color("2a3640"), 6.0, true)
		# Head and cap.
		draw_circle(g, 7.0, Color("3a4650"))
		draw_circle(g + front * 2.0, 6.0, Color("2b353d"))
		draw_line(g + front * 2 + side * 6, g + front * 2 - side * 6, Color("141d23"), 2.5, true)
		draw_circle(g - front * 6, 2.4, GUARD_COLORS[i], true, -1.0, true)
		if glance[i] > 0:
			var az := g.direction_to(heard_at[i]).angle()
			draw_arc(g,19+(0.8-glance[i])*5,az-0.44,az+0.44,12,Color(GOLD,glance[i]),2,true)


func walk_frame() -> Texture2D:
	# The run cycle: gather, right-diagonal stride, gather, left-diagonal
	# stride - the two painted strides alternate around the double-support
	# gather, driven by the gait phase.
	if not moving:
		return THIEF
	var phase := int(fmod(gait, TAU) / (TAU / 4.0)) % 4
	return [THIEF, THIEF_WALK, THIEF, THIEF_WALK2][phase]

func draw_cordelia() -> void:
	if status == "title":
		return
	# Her shadow rides the floor so the bob reads as height, not drift.
	draw_set_transform(p + Vector2(2, 4), facing, Vector2(1.0, 0.55))
	draw_texture_rect(THIEF, Rect2(-22, -22, 44, 44), false, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	var frame: Texture2D = walk_frame()
	var bob := absf(sin(gait)) * 2.5 if moving else 0.0
	var lean := sin(gait) * 0.07 if moving else 0.0
	# The stride frames reach: stretch her slightly along her run.
	var reach := 1.06 if moving and frame != THIEF else 1.0
	draw_set_transform(p - Vector2(0, bob), facing + lean, Vector2(reach, 1.0))
	draw_texture_rect(frame, Rect2(-25, -25, 50, 50), false,Color(0.78,0.93,1,0.78) if stealth else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if veil_flash > 0:
		draw_arc(p,18+(0.45-veil_flash)*50,0,TAU,48,Color(OK_GREEN if stealth else GOLD,veil_flash*2),1.8,true)
	var worst := maxf(bird_exposure, exposed.max())
	if worst > 0:
		draw_arc(p, 24, -PI / 2, -PI / 2 + TAU * minf(1.0, worst / EXPOSURE), 32, DANGER, 4, true)
	if lifting >= 0:
		centered(p + Vector2(0, -28), "HOLD E", 12, GOLD)
	if lift > 0:
		draw_rect(Rect2(p.x - 18, p.y + 24, 36 * lift / LIFT, 3), GOLD)
	if haul() > 0 and p.distance_to(STREET) < 30:
		centered(p + Vector2(0, -28), "E  LEAVE", 12, Color("7fd0b8"))


## Commandos-style aiming: a dotted arc from Cordelia to where the coin
## would land (a wall cuts it short), a ring on the landing spot, and the
## faint circle of her arm's range.
func draw_aim() -> void:
	if status != "play" or aim == Vector2.ZERO or coins <= 0:
		return
	draw_arc(p, THROW_RANGE, 0, TAU, 64, Color(PAPER, 0.10), 1.5, true)
	var why := throw_problem(aim)

	var dir := p.direction_to(aim)
	var dist: float = minf(ray_len(p, dir, p.distance_to(aim)), minf(THROW_RANGE,p.distance_to(aim)))
	var land := p + dir * dist
	var col := OK_GREEN if why == "" else DANGER
	# A lob: the arc peaks a little above the midpoint.
	var mid := (p + land) / 2.0 + Vector2(0, -minf(60.0, dist * 0.2))
	var prev := p
	for k in range(1, 25):
		var t := k / 24.0
		var dot := p.lerp(mid, t).lerp(mid.lerp(land, t), t)
		if k % 2 == 1:
			draw_circle(dot, 2.2, Color(col, 0.55))
		prev = dot
	draw_arc(land, 12, 0, TAU, 24, col, 2, true)
	if why != "": draw_line(land-Vector2(7,7),land+Vector2(7,7),col,2,true)




func screen(next: String) -> void:
	status = next
	screen_age = 0.0
	notice_time = 0.0
	selected = 0
	if next == "jobs":
		selected = book.last_job()
		for i in 3:
			if book.mask(i) == 0:
				selected = i
				break
	queue_redraw()

func begin(practice: bool, pick := -1) -> void:
	if ranked: book.abandon()
	guided = practice
	if practice: job = 0
	if pick >= 0: level = pick
	purse = 10 if practice else int(DIFFICULTIES[level].coins)
	setup({"pos":Vector2(300,430)} if practice else {"stealth":true})
	ranked = not practice
	if ranked: book.start(job, level)
	screen("play")
	if job == 1: flash("Watch the feathers. Cross behind the sweep.", 3.5)
	if job == 2: flash("The Auditor pays extra for loose change.", 3.5)

func choices() -> Array:
	match status:
		"title": return ["Choose a Job", "Practice", "The Collection", "Records", "Sound", "Quit"]
		"jobs": return ["The Glass Wing", "The Winter Garden", "The Founder’s Ball", "Back"]
		"collection", "ending": return ["Jobs", "Main menu"]
		"records": return ["Previous purse", "Next purse", "Back"]
		"difficulty":
			var rows := []
			for d in DIFFICULTIES:
				rows.append("%s · %d coins" % [d.name, d.coins])
			rows.append("Back")
			return rows
		"sound": return ["Music", "Effects", "Back"]
		"pause": return ["Resume", "Sound", "Restart", "Leave heist"]
		"caught": return ["Retry", "Main menu"]
		_: return ["Practice" if guided else ("Next job" if job < 2 else "See collection"), "Retry", "Jobs"]

func choose(idx: int) -> void:
	if idx < 0 or idx >= choices().size(): return
	if status == "escaped" and not guided and screen_age < 1.5:
		screen_age = 1.5
		chirp(145, 0.1)
		return
	match choices()[idx]:
		"Choose a Job", "Jobs": screen("jobs")
		"The Collection": screen("collection")
		"See collection": screen("ending")
		"Records": screen("records")
		"Previous purse", "Next purse": level = posmod(level + (-1 if idx == 0 else 1), 3)
		"Next job":
			job += 1
			screen("difficulty")
			selected = level
		"Practice": begin(true)
		"Retry", "Restart": begin(guided)
		"Resume": screen("play")
		"Sound":
			return_to = status
			screen("sound")
		"Music", "Effects": adjust(idx, fmod(volumes[idx]+0.25,1.25))
		"Leave heist":
			if ranked: book.abandon()
			ranked = false
			screen("jobs")
		"Quit": get_tree().quit()
		"Main menu": screen("title")
		"Back":
			match status:
				"sound": screen(return_to)
				"difficulty":
					screen("jobs")
					selected = job
				_: screen("title")
		_:
			if status == "jobs":
				if not book.open(idx):
					flash("Escape %s with either jewel first." % choices()[idx-1])
					chirp(120,0.12)
					return
				job = idx
				screen("difficulty")
				selected = level
			elif status == "difficulty": begin(false, idx)

func adjust(i: int, amount: float) -> void:
	volumes[i] = clampf(amount,0,1)
	apply_mix()
	save_settings()
	if i == 1: chirp(630,0.07)

func apply_mix() -> void:
	audio.volume_db = linear_to_db(maxf(0.00001,volumes[1]))

## Her face, top left, reacts to the night, on the brand sheet's vocabulary:
## waiting is scrutiny, a guard too close is defiance, the lift is resolve, a
## plan that just worked earns a small release of humor, a clean getaway is
## relief. The switch crossfades between the approved frames.
var mood_i := "scrutiny"
var mood_prev := "scrutiny"
var mood_t := 1.0
var smug := 0.0 # seconds of earned humor after a coin does its job

func mood_update() -> void:
	var next := "scrutiny"
	if status == "escaped":
		next = "relief"
	elif status == "caught":
		next = "awe"
	elif status == "play":
		var worst := maxf(bird_exposure, exposed.max())
		var close := false
		for i in 3:
			if guards[i].distance_to(p) < 90.0:
				close = true
		if worst > 0.1 or close:
			next = "scrutiny"
		elif lifting >= 0 or (moving and not stealth):
			next = "resolve"
		elif smug > 0.0:
			next = "humor"
	set_mood(next)

func set_mood(next: String) -> void:
	if next != mood_i:
		mood_prev = mood_i
		mood_i = next
		mood_t = 0.0

func draw_avatar(c: Vector2,r: float) -> void:
	draw_circle(c,r+3,INK,true,-1,true)
	var shape := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var dir := Vector2.from_angle(TAU*i/64.0)
		shape.append(c+dir*r*(1.0 + 0.05*sin(PI*mood_t)))
		uv.append(Vector2(0.5,0.5)+dir*0.5)
	if mood_t < 1.0:
		var fade := PackedColorArray([Color(1,1,1,1.0-mood_t)])
		draw_polygon(shape,fade,uv,PORTRAITS[mood_prev])
	var top := PackedColorArray([Color(1,1,1,minf(1.0,mood_t))])
	draw_polygon(shape,top,uv,PORTRAITS[mood_i])
	draw_arc(c,r+1,0,TAU,64,OK_GREEN if stealth else GOLD,1.4,true)

## Two demoscene scores: the nocturne for the museum at rest, the run for the
## heist. They crossfade by screen; the pause ducks whichever one is on.
func music_mix(dt: float) -> void:
	var want := 0
	if status == "play" or status == "pause" or (status == "sound" and return_to == "pause"):
		want = 1
	var duck := 0.35 if status == "pause" else 1.0
	for i in music.size():
		var target: float = volumes[0] * track_gain[i] * (duck if i == want else 0.0)
		var goal := linear_to_db(maxf(target, 0.0001))
		music[i].volume_db = move_toward(music[i].volume_db, goal, dt * 30.0)
		if i == want and not music[i].playing and target > 0.01:
			music[i].play()
		elif i != want and music[i].playing and music[i].volume_db <= -55.0:
			music[i].stop()

func menu_hit(at: Vector2) -> int:
	if status not in ["pause", "sound"]: return CampaignUI.hit(self, at)
	if at.x < 72 or at.x > 402: return -1
	var i := floori((at.y-315)/40.0)
	return i if i >= 0 and i < choices().size() else -1

func draw_menu() -> void:
	if status == "sound" and return_to == "title":
		draw_texture_rect(VAULT_ART,Rect2(0,0,1024,576),false)
		var shine := pow(maxf(0,sin(title_t*1.6)),9)
		var tip := Vector2(751,249)
		for dir in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(tip-dir*14*shine,tip+dir*14*shine,Color(PAPER,shine),1.2,true)
	else:
		draw_rect(Rect2(0,0,1024,576),Color(0.018,0.042,0.055,0.82))
	text(Vector2(76,260),"Paused" if status == "pause" else "Sound",76,PAPER,false)

	var labels := choices()
	for i in labels.size():
		var y := 343+i*40
		if i == selected:
			draw_colored_polygon(PackedVector2Array([Vector2(82,y-13),Vector2(90,y-7),Vector2(82,y-1)]),GOLD)
		text(Vector2(105,y), labels[i],22,PAPER if i==selected else MUTED,false)
		if status == "sound" and i<2:
			draw_line(Vector2(214,y-7),Vector2(374,y-7),MUTED,2,true)
			draw_circle(Vector2(214+160*volumes[i],y-7),6,GOLD,true,-1,true)

func draw_inventory() -> void:
	draw_avatar(Vector2(45,47),26)
	var cpos := Vector2(86,39)
	draw_circle(cpos,7,INK,true,-1,true)
	draw_arc(cpos,6,0,TAU,32,GOLD,2,true)
	if suspicion: draw_line(cpos + Vector2(-6,6), cpos + Vector2(6,-6), DANGER, 2, true)
	text(cpos+Vector2(12,6),str(coins),19,PAPER)
	if warned: draw_arc(Vector2(45,47),29,0,TAU,48,DANGER,2,true)
	text(Vector2(78,64),"Sneaking" if stealth else "Running",12,OK_GREEN if stealth else GOLD)
	for i in 2:
		var c := Vector2(958 + i*18,38)
		var shape := PackedVector2Array([c+Vector2.UP*8,c+Vector2.RIGHT*6,c+Vector2.DOWN*8,c+Vector2.LEFT*6])
		draw_colored_polygon(shape,JEWEL_COLORS[i] if taken[i] else INK)
		draw_polyline(shape+PackedVector2Array([shape[0]]),JEWEL_COLORS[i],1,true)
	if guided: draw_practice()
	elif lifting >= 0:
		centered(p + Vector2(0,-37), "Hold E · " + JEWEL_NAMES[lifting], 13, PAPER)
	elif haul() > 0 and p.distance_to(STREET) < 30:
		centered(p + Vector2(0,-37), "E · Escape", 14, OK_GREEN)

func draw_portrait(c: Vector2,r: float,face: String) -> void:
	var shape := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var dir := Vector2.from_angle(TAU*i/64.0)
		shape.append(c+dir*r)
		uv.append(Vector2(0.5,0.5)+dir*0.5)
	draw_circle(c,r+3,INK,true,-1,true)
	draw_polygon(shape,PackedColorArray([Color.WHITE]),uv,PORTRAITS[face])
	draw_arc(c,r+1,0,TAU,64,GOLD,1.4,true)

func practice_cue() -> Array:
	var door: Vector2 = POST_POS[EMERALD_DOOR]
	if haul() > 0: return [STREET,"Street exit · E to leave"]
	if not stealth: return [p,"Shift · sneak past the watch"]
	if lifting >= 0: return [] # the jewel has its own hold prompt
	if p.x < door.x-10: return [JEWELS[0],"Stand beside the emerald"]
	if not coin_anim.is_empty() or pending_serial != serial: return []
	if coins == purse:
		return [Vector2(240,300),"Click here · draw the guard away"]
	for i in 3:
		if sees(i, door): return [door,"Wait for the guard to look away"]
	if not stealth:
		for i in 3:
			if guards[i].distance_to(door) < 110.0:
				return [door,"Too close · Shift to sneak"]
	return [door,"Door clear · move with WASD"]

func draw_practice() -> void:
	var cue := practice_cue()
	if cue.is_empty(): return
	var c: Vector2 = cue[0]
	if c != p: draw_arc(c,14+2*sin(elapsed*3),0,TAU,32,Color(GOLD,0.8),1.4,true)
	centered(Vector2(clampf(c.x,122,902),clampf(c.y-30,95,540)),cue[1],14,GOLD)