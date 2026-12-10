extends "res://tests/harness.gd"
## The showcase holds only if every jewel needs a coin, if the coin's pull is
## the solver's doing, and if the lesson's tricks work as advertised.


func run() -> void:
	await quiet_watch_never_leaves_a_jewel()
	await controls_throw_coins_anywhere()
	await a_coin_only_b_hears_empties_the_emerald()
	await the_vault_opens_only_when_a_is_pulled()
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)


func guarded(jewel: int) -> bool:
	for i in 3:
		if g.ROOM_OF[g.ends[i]] == [0, 1][jewel] or g.guards[i].distance_to(g.JEWELS[jewel]) < 200.0:
			return true
	return false


func quiet_watch_never_leaves_a_jewel() -> void:
	await fresh({})
	var held := true
	for beat_n in 14:
		await settle()
		held = held and guarded(0) and guarded(1)
		beat()
	check(held, "without coins some guard stays within reach of each jewel for 14 beats")


func controls_throw_coins_anywhere() -> void:
	await fresh({"pos": Vector2(430, 220)})
	await key(KEY_TAB)
	var spot: Vector2 = g.aim
	check(g.throw_problem(spot) == "", "TAB selects a throw spot in range")
	await key(KEY_SPACE)
	check(g.coins == 2 and not g.coin_anim.is_empty(), "SPACE throws the coin at the selected spot")
	g.coin_anim = {} # land it instantly for the rest of the test
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(300, 214) # a free point, no stud anywhere
	# Headless Godot drops synthetic mouse events; the xvfb run clicks for real.
	g._unhandled_input(click)
	check(g.coins == 1 and not g.coin_anim.is_empty(), "clicking any floor point throws there")
	g.coin_anim = {}
	await key(KEY_SPACE)
	check(g.coins == 0 and g.throw_problem(Vector2(512, 300)).contains("No coins"), "coins run out")


func a_coin_only_b_hears_empties_the_emerald() -> void:
	# Same start, same route, twice: the only difference is the coin.
	var coin := await emerald_run(true)
	var quiet := await emerald_run(false)
	check(
		coin == "escaped" and quiet == "caught",
		"west-hall coin: escape; no coin: caught on the same route (%s / %s)" % [coin, quiet]
	)


func emerald_run(with_coin: bool) -> String:
	await fresh({"pos": Vector2(300, 430)})
	if with_coin:
		check(g.throw_coin(Vector2(240, 300)), "the west-hall throw is accepted")
		land()
		await settle()
		check(g.ends[1] >= g.POSTS, "B is sent to the coin")
	# Follow B's exit through the doorway, then take the emerald and leave.
	await wait(func(): return g.guards[1].distance_to(Vector2(189, 275)) > 40.0 or g.status != "play", 8.0)
	for wp in [Vector2(189, 275), Vector2(120, 282)]:
		await go(wp)
	lift_jewel()
	for wp in [Vector2(189, 275), Vector2(280, 450), Vector2(430, 530), Vector2(505, 556)]:
		await go(wp)
	g.step(DT, Vector2.ZERO, true)
	return g.status


func the_vault_opens_only_when_a_is_pulled() -> void:
	var both := await vault_run(true)
	var quiet := await vault_run(false)
	check(
		both == "escaped" and quiet == "caught",
		"pull coin: escape with the diamond; no coin: caught (%s / %s)" % [both, quiet]
	)


func vault_run(with_coin: bool) -> String:
	await fresh({"pos": Vector2(430, 220), "coins": 3, "stale": [0, 0, 2, 1]})
	if with_coin:
		check(g.throw_coin(Vector2(330, 180)), "the pull throw is accepted")
		land()
		g.p = Vector2(280, 420)
		check(g.throw_coin(Vector2(189, 275)), "the pin at B's door is accepted")
		land()
		g.p = Vector2(500, 450)
		check(g.throw_coin(Vector2(672, 384)), "the pin at C's post is accepted")
		land()
		await settle()
		check(g.ends[0] >= g.POSTS, "A is sent to the pull coin")
		check(g.ends[1] >= g.POSTS and g.ends[2] >= g.POSTS, "B and C are pinned by theirs")
	g.p = Vector2(430, 220) # back to the vault approach for the route below
	# Shadow A out of the doorway, then beat B, who is walking over from the
	# emerald door to cover the Vault once the Vault goes stale.
	await wait(func(): return g.guards[0].distance_to(Vector2(512, 143)) > 100.0 or g.status != "play", 8.0)

	for wp in [Vector2(512, 200), Vector2(512, 143), Vector2(512, 100)]:
		await go(wp, 10.0)
	if with_coin:
		check(g.status == "play", "still free at the vault door")
	lift_jewel()

	for wp in [Vector2(512, 143), Vector2(512, 235), Vector2(430, 300), Vector2(430, 520), Vector2(500, 556)]:
		await go(wp, 10.0)

	g.step(DT, Vector2.ZERO, true)
	return g.status