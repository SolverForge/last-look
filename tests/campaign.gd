extends "res://tests/routes.gd"

# From the front door, let the west sentry leave south, then pass behind him.
func run() -> void:
	await fresh({})
	g.screen("title")
	g.key(KEY_ENTER)
	g.choose(1)
	check(g.status == "jobs" and not g.book.open(1), "a locked poster stays locked")
	g.choose(0)
	g.choose(2)
	await settle()
	check(g.stealth and g.coins == 5, "ranked launch sneaks on five coins")
	go(Vector2(302, 492))
	go(Vector2(254, 228))
	while g.elapsed < 3.05 and g.status == "play": g.step(DT,Vector2.ZERO,false)
	await settle()
	check(g.throw_coin(Vector2(211, 520)), "south arcade lure")
	while not g.coin_anim.is_empty() and g.status == "play": g.step(DT,Vector2.ZERO,false)
	await settle()
	check(g.throw_coin(Vector2(512, 150)), "hold the vault guard")
	while not g.coin_anim.is_empty() and g.status == "play": g.step(DT,Vector2.ZERO,false)
	await settle()
	check(g.throw_coin(Vector2(240, 40)), "draw the relief north")
	while not g.coin_anim.is_empty() and g.status == "play": g.step(DT,Vector2.ZERO,false)
	await settle()
	print("watch: ",g.ends, " at ",g.guards, " player ",g.p)
	wait(func(): return g.guards[1].y > 313,0.5)
	go(Vector2(217,276),0.5)
	go(Vector2(122,276),1.0)
	for frame in 50: g.step(DT,Vector2.ZERO,true)
	go(Vector2(223,276),1.0)
	go(Vector2(282,454),2.0)
	go(Vector2(492,547),2.0)
	g.step(DT,Vector2.ZERO,true)
	print("exit: ",g.status," ",g.cause," ",g.p," ",g.guards," ",g.taken," ",g.report)
	check(g.status == "escaped" and g.book.open(1), "escape opens the Garden")
	if g.status == "escaped":
		g.screen_age = 2.0
		if DisplayServer.get_name() != "headless":
			g.queue_redraw()
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://dist"))
			root.get_texture().get_image().save_png("res://dist/edition.png")
		g.key(KEY_ENTER)
		check(g.job == 1 and g.status == "difficulty", "next job advances exactly one poster")
		await fresh({})
		check(g.book.mask(0) == 1 and g.book.open(1), "new scene reads the recovered Emerald")
		g.screen("jobs")
		for j in [1,2]:
			if g.status == "jobs": g.choose(j)
			check(g.status == "difficulty" and g.job == j, "fund the next unlocked job")
			g.choose(2)
			await settle()
			await play((pair(OPAL,PEARL) if j == 1 else pair(STAR,EYE)) + [1])
			check(g.status == "escaped" and g.book.clasp(j), "earned clasp on job %d: %s" % [j,g.report])
			if g.status != "escaped": break
			g.key(KEY_ENTER)
			check(g.status == "escaped", "first press skips tally only")
			if j == 2 and DisplayServer.get_name() != "headless":
				g.queue_redraw()
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("res://dist/rank-s.png") == OK, "rank-s")
			g.key(KEY_ENTER)
		check(g.status == "ending", "campaign concludes at the catalogue")
		if DisplayServer.get_name() != "headless":
			for page in ["ending", "collection", "records", "jobs"]:
				g.screen(page)
				g.screen_age = 2.0
				g.queue_redraw()
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("res://dist/" + page + ".png") == OK, page)
		var attempts: int = g.book.record(0,2).attempts
		g.begin(true)
		g.finish(false)
		check(g.book.record(0,2).attempts == attempts, "practice is unranked")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.profile_path + suffix))
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)
