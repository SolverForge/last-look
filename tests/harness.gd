extends SceneTree
## Headless checks for Last Look: drives the real scene through step() at 60 Hz.
var g
var failed := false
const DT := 1.0 / 60.0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error(msg)
	print(("PASS " if ok else "FAIL ") + msg)


func _initialize() -> void:
	call_deferred("run")


func fresh(o: Dictionary) -> void:
	if g:
		g.queue_free()
	g = load("res://gallery.tscn").instantiate()
	g.profile_path = "user://heist-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	g.set_physics_process(false)
	g.setup(o)
	g.status = "play"
	await settle()


## Wait for the watch to answer the current question.
func settle() -> void:
	for i in 400:
		g.poll()
		if not g.in_flight and g.pending_serial == g.serial and g.pending.size() == 6:
			return
		await process_frame
	check(false, "watch produced no plan")


## Fly a thrown coin until it lands.
func land() -> void:
	while not g.coin_anim.is_empty():
		g.fly_coin(DT)


## Run one full beat at fixed dt.
func beat(n := 1) -> void:
	for i in int(60 * 3.0 * n):
		g.poll()
		g.fly_coin(DT)
		if g.status != "play":
			return
		g.move_guards(DT)
		g.t += DT
		if g.t >= 3.0:
			g.boundary()


## Stand still, watching for capture, until `until` holds or time runs out.
func wait(until: Callable, limit := 12.0) -> void:
	var spent := 0.0
	while spent < limit and g.status == "play" and not until.call():
		g.step(DT, Vector2.ZERO, false)
		spent += DT


## Walk straight to a point (axis-separated like the real mover).
func go(target: Vector2, limit := 20.0) -> void:
	var spent := 0.0
	while spent < limit and g.status == "play" and g.p.distance_to(target) >= 3.0:
		g.step(DT, g.p.direction_to(target), false)
		spent += DT


func lift_jewel() -> void:
	for i in 90:
		if g.status != "play":
			return
		g.step(DT, Vector2.ZERO, true)


func key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame