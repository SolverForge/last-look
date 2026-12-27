extends "res://tests/routes.gd"

# Run with a graphical Godot build. Captures are from the live canvas.
func snap(label: String) -> void:
	g.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png("res://dist/" + label + ".png") == OK, label)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://dist"))
	await fresh({})
	g.screen("title")
	await snap("title")
	g.choose(1)
	await settle()
	g.key(KEY_SHIFT)
	g.aim = g.practice_cue()[0]
	await snap("practice-aim")
	g.key(KEY_SPACE)
	g.aim = Vector2.ZERO
	var opened := false
	for frame in 480:
		await tick()
		var cue: Array = g.practice_cue()
		if not cue.is_empty() and cue[1].begins_with("Door clear"):
			opened = true
			await snap("practice-heist")
			break
	check(opened, "practice lure opens the west door")
	g.begin(true)
	await settle()
	for frame in 240:
		await tick(g.p.direction_to(g.guards[1]))
		if g.warned:
			await snap("practice-recovery")
			break
	check(g.warned and g.status == "play", "practice close call")
	for frame in 120:
		if g.status != "play": break
		await tick(g.p.direction_to(g.guards[1]))
	check(g.status == "caught", "watch catches the runner")
	await snap("caught")
	g.screen("title")
	g.choose(0)
	await snap("locked")
	g.choose(0)
	await snap("difficulty")
	for j in 3:
		g.job = j
		g.begin(false,1)
		await settle()
		await snap("floor%d" % j)
		if j == 0:
			var start: float = g.elapsed
			g.elapsed += 4.0
			await snap("glass-reflections")
			g.elapsed = start
		if j == 2:
			g.p = Vector2(165,290)
			g.facing = PI/2
			await snap("behind-sofa")
			g.p = Vector2(165,340)
			g.facing = -PI/2
			await snap("before-sofa")
		g.key(KEY_ESCAPE)
		g.choose(3)
	g.screen("records")
	await snap("empty-records")
	g.screen("collection")
	await snap("empty-collection")
	g.queue_free()
	await create_timer(0.35).timeout # let the audio mixer release queued WAV streams
	quit(1 if failed else 0)
