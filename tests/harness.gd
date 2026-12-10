extends SceneTree
## Headless checks for Last Look. Drives the real scene through step() at 60 Hz.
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
	root.add_child(g)
	g.set_physics_process(false)
	g.setup(o)
	g.status = "play"
	await settle()


func settle() -> void:
	for i in 400:
		g.poll()
		if g.pending_serial == g.serial and g.pending.size() == 6:
			return
		await process_frame
	check(false, "watch produced no plan")


## Walk straight to `target`.
func go(target: Vector2, limit := 12.0) -> void:
	var spent := 0.0
	while spent < limit and g.status == "play" and g.p.distance_to(target) >= 2.0:
		g.step(DT, g.p.direction_to(target), false)
		spent += DT
		if int(spent * 60) % 6 == 0:
			await settle_quick()


## Stand still until `until` holds.
func wait(until: Callable, limit := 12.0) -> void:
	var spent := 0.0
	while spent < limit and g.status == "play" and not until.call():
		g.step(DT, Vector2.ZERO, false)
		spent += DT
		if int(spent * 60) % 6 == 0:
			await settle_quick()


func settle_quick() -> void:
	if g.in_flight >= 0:
		for i in 200:
			g.poll()
			if g.in_flight < 0:
				return
			await process_frame


func lift() -> void:
	for i in 70:
		if g.status != "play":
			return
		g.step(DT, Vector2.ZERO, true)