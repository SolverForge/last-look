extends "res://tests/harness.gd"
## The showcase holds only if every jewel needs a coin, if the coin's pull is
## the solver's doing, and if the lesson's tricks work as advertised.


func run() -> void:
	await guard_walks_around_obstacles()
	await quiet_watch_never_leaves_a_jewel()
	await controls_throw_coins_anywhere()
	await stealth_and_marble()
	await a_coin_only_b_hears_empties_the_emerald()
	await a_found_coin_hardens_the_watch()
	walk_frame_toggles()
	await the_vault_opens_only_when_a_is_pulled()
	await selector_routes_the_purse()
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)


func walk_frame_toggles() -> void:
	# The two painted frames alternate with the gait while she moves.
	g.moving = true
	g.gait = 0.0
	check(g.walk_frame() == g.THIEF,"the gather phase shows the standing frame")
	g.gait = 2.0
	check(g.walk_frame() == g.THIEF_WALK,"the first stride shows the right-diagonal frame")
	g.gait = 4.0
	check(g.walk_frame() == g.THIEF,"the second gather shows the standing frame")
	g.gait = 6.0
	check(g.walk_frame() == g.THIEF_WALK2,"the second stride shows the left-diagonal frame")
	g.moving = false
	check(g.walk_frame() == g.THIEF,"standing always shows the standing frame")

func selector_routes_the_purse() -> void:
	# The difficulty selector routes: title -> jobs -> difficulty -> picked purse -> play.
	g.screen("title")
	g.choose(0)
	check(g.status == "jobs", "job selection precedes funding")
	g.choose(0)
	check(g.status == "difficulty","start heist opens the runway picker")
	g.choose(2)
	check(g.status == "play" and g.purse == 5 and g.stealth,"bootstrapped purse reaches the floor")
	g.screen("title")
	g.choose(0)
	check(g.status == "jobs", "job selection precedes funding")
	g.choose(0)
	g.choose(0)
	check(g.purse == 10 and g.status == "play","venture funded purse reaches the floor")


func stealth_and_marble() -> void:
	await fresh({"pos":Vector2(350,320),"clock":false,"stealth":true})
	g.guards[0] = Vector2(280,320)
	g.angles[0] = PI
	check(not g.sees(0,g.p), "sneaking outside a cone stays unseen")
	g.key(KEY_SHIFT)
	check(not g.stealth and g.sees(0,g.p), "running is visible outside the cone at close range")
	g.guards[0] = Vector2(350,230)
	check(not g.sees(0,g.p), "peripheral sight cannot pass through a wall")
	g.guards[0] = Vector2(280,320)
	g.step(0.05,Vector2.RIGHT,false)
	check(g.foot_count == 1 and g.glance[0] > 0 and g.step_player.stream != null, "a real stride sounds and turns a nearby guard")
	var loud: float = g.step_player.volume_db
	g.key(KEY_SHIFT)
	g.glance.fill(0.0)
	g.stride_left = 1.0
	g.step(0.05,Vector2.RIGHT,false)
	check(g.foot_count == 2 and g.glance[0] == 0 and g.step_player.volume_db < loud, "sneaking softens the audible step and does not alert the guard")
	g.step(0.1,Vector2.ZERO,false)
	check(g.foot_count == 2,"standing still makes no steps")
	g.begin(true)
	check(not g.stealth and g.coins == 10 and "Shift" in g.practice_cue()[1],"practice teaches the toggle with a full purse")
	g.key(KEY_SHIFT)
	await settle()
	check("Click" in g.practice_cue()[1],"practice advances to the lure on the floor")

func guard_walks_around_obstacles() -> void:
	await fresh({})
	var safe := true
	var arrived := true
	# Every directed post pair plus west-wall, sculpture and glass-case detours.
	var pairs := []
	for a in g.POST_POS:
		for b in g.POST_POS: pairs.append([a,b])
	pairs.append_array([[Vector2(350,220),Vector2(350,295)], [Vector2(375,425),Vector2(375,485)], [Vector2(440,385),Vector2(590,385)]])
	for pair in pairs:
		g.guards[0] = pair[0]
		g.noises = [{"pos":pair[1],"room":2}]
		g.ends[0] = g.POSTS
		for tick in 650:
			if g.guards[0] == pair[1]: break
			g.move_guards(DT)
			if not g.legal(g.guards[0]): safe = false
		arrived = arrived and g.guards[0] == pair[1]
	check(safe,"guards never enter a wall, sculpture or glass case")
	check(arrived,"guards reach every reachable destination without getting stuck")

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
	check(g.coins == 7, "a new heist starts on Seed Round: seven coins")
	await key(KEY_TAB)
	var spot: Vector2 = g.aim
	check(g.throw_problem(spot) == "", "TAB selects a throw spot in range")
	await key(KEY_SPACE)
	check(g.coins == 6 and not g.coin_anim.is_empty(), "SPACE throws the coin at the selected spot")
	g.coin_anim = {} # land it instantly for the rest of the test
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(300, 214) # a free point, no stud anywhere
	# Headless Godot drops synthetic mouse events; the xvfb run clicks for real.
	g._unhandled_input(click)
	check(g.coins == 5 and not g.coin_anim.is_empty(), "clicking any floor point throws there")
	land()
	for i in 8:
		await key(KEY_SPACE)
		land()
	check(g.coins == 0 and g.throw_problem(Vector2(512, 300)).contains("No coins"), "coins run out")


func a_found_coin_hardens_the_watch() -> void:
	# The evidence protocol: when a guard reaches a coin, he bags it. The
	# room turns fresh under his boots, every later coin pays half, and the
	# watch re-plans - so a lure cannot be spammed into opening the floor.
	await fresh({"pos": Vector2(300, 430)})
	var room := 1
	g.noises = [null, null]
	g.land_noise(g.guards[0] + Vector2(12, 0), 0)
	g.ends[0] = g.POSTS + 0
	var full: PackedInt32Array = g.situation_arrays()[2]
	var pay_before: int = full[g.TARGETS * 0 + g.POSTS]
	var check_before: int = g.situation_arrays()[3][g.noises[0]["room"]]
	g.bag_evidence(0)
	check(g.noises[0]["found"], "the guard bags the coin he was sent to")
	check(g.alerted[g.noises[0]["room"]], "the room is marked as the thief's ground")
	check(g.suspicion, "the watch learns the thief throws")
	var after: PackedInt32Array = g.situation_arrays()[2]
	var pay_after: int = after[g.TARGETS * 0 + g.POSTS]
	var check_after: int = g.situation_arrays()[3][g.noises[0]["room"]]
	var spot := Vector2.ZERO
	for off in [Vector2(-24, 0), Vector2(24, 0), Vector2(0, 24), Vector2(0, -24), Vector2(48, 0)]:
		var cand: Vector2 = g.guards[0] + off
		if g.legal(cand) and g.hops(g.bfs_from(cand), cand, g.guards[0]) != g.FORBIDDEN:
			spot = cand
			break
	check(spot != Vector2.ZERO, "a second throw spot exists in reach")
	g.land_noise(spot, 1)
	var later: PackedInt32Array = g.situation_arrays()[2]
	var pay_second: int = later[g.POSTS + 1]
	check(pay_before > 0 and pay_after == 0, "a bagged coin stops calling anyone (%d -> %d)" % [pay_before, pay_after])
	check(check_after >= check_before + g.ALERT_WEIGHT, "the alerted room draws watch weight (%d -> %d)" % [check_before, check_after])
	check(pay_second > 0 and pay_second * 2 <= g.COIN_PAYS[0], "the next coin pays half once the watch is suspicious (%d)" % pay_second)

func a_coin_only_b_hears_empties_the_emerald() -> void:
	# Same start, same route, twice: the coin pulls the door guard, but the
	# evidence he bags re-covers the room before the lift ends. The escape
	# needs a route whose lure room is not the loot room - the vault run
	# below shows one.
	var coin := await emerald_run(true)
	var quiet := await emerald_run(false)
	check(
		coin == "caught" and quiet == "caught",
		"the bagged coin closes the naive lure-and-loot route (%s / %s)" % [coin, quiet]
	)


func emerald_run(with_coin: bool) -> String:
	await fresh({"pos": Vector2(300, 430)})
	await key(KEY_SHIFT)
	check(g.stealth, "the heist runs sneaking: only cones catch her")
	if with_coin:
		check(g.throw_coin(Vector2(240, 300)), "the west-hall throw is accepted")
		land()
		await settle()
		# The evidence protocol in play: the coin pulls the door guard, but
		# the moment he bags it the room draws watch weight and the door
		# re-covers before the lift finishes - the naive route is closed.
		await wait(func(): return g.guards[1].distance_to(Vector2(189, 275)) > 40.0 or g.status != "play", 8.0)
		var sent := false
		for i in 3:
			if g.ends[i] >= g.POSTS:
				sent = true
		check(sent, "the watch sends someone to the coin")
		await go(Vector2(189, 275))
		check(g.throw_coin(Vector2(66, 175)), "the second throw keeps him hunting west")
		land()
		await settle()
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
	await key(KEY_SHIFT)
	check(g.stealth, "the vault run sneaks too")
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
