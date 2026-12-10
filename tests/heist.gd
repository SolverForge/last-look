extends "res://tests/harness.gd"
## The showcase holds only if every jewel needs the watch to be manipulated,
## and the manipulation the lesson teaches actually works.


func run() -> void:
	await quiet_watch_never_opens_a_door()
	await controls_throw_coins()
	await emerald_needs_the_handoff()
	await vault_needs_pin_and_pull()
	await lesson_walkthrough()
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)


func quiet_watch_never_opens_a_door() -> void:
	await fresh({})
	var held := true
	for beat in 10:
		await settle()
		g.boundary()
		held = held and g.starts[0] == g.VAULT and g.ends[0] == g.VAULT and g.starts[1] == g.EMERALD and g.ends[1] == g.EMERALD
	check(held, "without coins A holds the Vault door and B the Emerald door for 10 beats")
	check(not reachable([g.VAULT, g.EMERALD], 0) and not reachable([g.VAULT, g.EMERALD], 1),
		"with both doors held, no jewel can be reached from the street at all")
	check(reachable([g.VAULT], 0) and reachable([g.EMERALD], 1),
		"each door's guard is the only thing keeping its jewel out of reach")


## Flood fill on a 4 px grid: can Cordelia stand within lifting reach of `jewel`
## while the guards at `blockers` never move? Sight cones are ignored, which
## only makes reaching easier, so `false` here is a proof.
func reachable(held: Array, jewel: int) -> bool:
	var blocked := func(v: Vector2) -> bool:
		if not g.legal(v):
			return true
		for post in held:
			if g.POST_POS[post].distance_to(v) < g.CONTACT:
				return true
		return false
	var seen := {}
	var start := Vector2i(int(g.START.x / 4), int(g.START.y / 4))
	var queue := [start]
	seen[start] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		var v := Vector2(c) * 4.0
		if v.distance_to(g.JEWELS[jewel]) < 34.0:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and not blocked.call(Vector2(n) * 4.0):
				seen[n] = true
				queue.append(n)
	return false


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


func controls_throw_coins() -> void:
	await fresh({"pos": Vector2(430, 220)})
	await key(KEY_TAB)
	check(g.aim >= 0 and g.throw_problem(g.aim) == "", "TAB selects a stud in range")
	var aimed: int = g.aim
	await key(KEY_SPACE)
	check(g.coins == 2 and g.noise.has(aimed), "SPACE throws the coin at the selected stud")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = g.POST_POS[g.BRONZE] + Vector2(6, -4)
	# Headless Godot drops synthetic mouse events; the xvfb run clicks for real.
	g._unhandled_input(click)
	check(g.coins == 1 and g.noise.has(g.BRONZE), "clicking a stud throws a coin there")


## Same opening, same route, twice: the only difference is the coin at the Bronze.
func emerald_run(with_coin: bool) -> Array:
	await fresh({"pos": Vector2(445, 195), "coins": 1})
	if with_coin:
		g.throw_coin(g.BRONZE)
		await settle()
	var plan: Array = g.pending.slice(0, 3)
	await go(Vector2(335, 290))
	await wait(func(): return g.guards[1].x > 420.0, 8.0)
	for wp in [Vector2(215, 278), Vector2(120, 282)]:
		await go(wp)
	lift()
	for wp in [Vector2(215, 278), Vector2(215, 540), Vector2(500, 556)]:
		await go(wp)
	g.step(DT, Vector2.ZERO, true)
	return [g.status, g.haul(), plan]


func emerald_needs_the_handoff() -> void:
	var coin := await emerald_run(true)
	check(coin[2][0] == g.BRONZE and coin[2][1] == g.VAULT, "coin at the Bronze: A investigates, B covers the Vault")
	check(coin[0] == "escaped" and coin[1] == 2, "with the coin Cordelia escapes with the emerald")
	var quiet := await emerald_run(false)
	check(quiet[0] == "caught", "without the coin B catches her on the same route")


## Same opening, same route: pin B with a coin at its own door, or don't.
func vault_run(pin: bool) -> Array:
	await fresh({"pos": Vector2(440, 170), "coins": 2})
	if pin:
		g.throw_coin(g.EMERALD)
	g.throw_coin(g.BRONZE)
	await settle()
	var plan: Array = g.pending.slice(0, 3)
	await wait(func(): return g.guards[0].x > 565.0, 8.0)
	for wp in [Vector2(500, 165), Vector2(512, 130), Vector2(512, 100)]:
		await go(wp)
	lift()
	for wp in [Vector2(512, 165), Vector2(512, 235), Vector2(430, 300), Vector2(430, 520), Vector2(500, 556)]:
		await go(wp)
	g.step(DT, Vector2.ZERO, true)
	return [g.status, g.haul(), plan]


func vault_needs_pin_and_pull() -> void:
	var both := await vault_run(true)
	check(both[2][0] == g.BRONZE and both[2][1] == g.EMERALD, "coins at the Emerald door and the Bronze: B stays pinned, nobody covers the Vault")
	check(both[0] == "escaped" and both[1] == 5, "with both coins Cordelia escapes with the diamond")
	var pull := await vault_run(false)
	check(pull[2][1] == g.VAULT, "Bronze coin alone: B walks over to cover the Vault")
	check(pull[0] == "caught", "without the pin B catches her at the Vault door")

func lesson_walkthrough() -> void:
	if g:
		g.queue_free()
	g = load("res://gallery.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await key(KEY_ENTER)
	check(g.chapter == 1 and g.stage == "throw", "ENTER on the title opens the lesson")
	await settle()
	check(not g.throw_coin(g.BRONZE) and g.coins == 1, "step 1 only accepts the Emerald door")
	g.throw_coin(g.EMERALD)
	await settle()
	g.step(DT, Vector2.ZERO, false)
	check(g.stage == "debrief" and g.pending[1] == g.EMERALD, "step 1 shows B pinned by the coin")
	check(g.replan_reason().begins_with("B already stands there"), "the plan card explains the pin")
	await key(KEY_ENTER)
	check(g.chapter == 2, "ENTER moves on to the handoff")
	await settle()
	g.throw_coin(g.BRONZE)
	await settle()
	g.step(DT, Vector2.ZERO, false)
	check(g.stage == "predict" and g.t == 0.0, "the watch waits for a prediction")
	check(g.replan_reason() == "If B kept its old order: %d (-8)." % (g.pending[3] - 8), "the plan card names the rejected runner-up")
	await key(KEY_2)
	check(g.guess == 1 and g.stage == "run" and g.clock_running, "answering starts the beat clock")
	await go(Vector2(335, 290))
	await wait(func(): return g.guards[1].x > 420.0, 8.0)
	for wp in [Vector2(215, 278), Vector2(120, 282)]:
		await go(wp)
	lift()
	for wp in [Vector2(215, 278), Vector2(215, 540), Vector2(500, 556)]:
		await go(wp)
	g.step(DT, Vector2.ZERO, true)
	check(g.status == "escaped", "step 2 can be won by following its instructions")
	await key(KEY_ENTER)
	check(g.chapter == 3 and g.coins == 2, "step 3 hands out two coins")
	g.throw_coin(g.EMERALD)
	g.throw_coin(g.BRONZE)
	await settle()
	await wait(func(): return g.guards[0].x > 565.0, 8.0)
	for wp in [Vector2(500, 165), Vector2(512, 130), Vector2(512, 100)]:
		await go(wp)
	lift()
	for wp in [Vector2(512, 165), Vector2(512, 235), Vector2(430, 300), Vector2(430, 520), Vector2(500, 556)]:
		await go(wp)
	g.step(DT, Vector2.ZERO, true)
	check(g.status == "escaped" and g.haul() == 5, "step 3 can be won by following its instructions")
	await key(KEY_ENTER)
	check(g.chapter == 0 and g.status == "play" and g.coins == 3, "the lesson ends in the full heist")