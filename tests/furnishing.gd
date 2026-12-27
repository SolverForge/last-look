extends "res://tests/harness.gd"

func run() -> void:
	await fresh({})
	for job in 3:
		g.job = job
		g.setup({"stealth":true})
		await settle()
		var solid := true
		for item in g.fittings:
			solid = solid and not g.legal(item[0].get_center())
		check(solid and not g.fittings.is_empty(),"floor %d: %d solid furnishings" % [job,g.fittings.size()])
		for post in g.POST_POS:
			var route: PackedVector2Array = g.walk_route(g.START,post)
			var prev: Vector2 = g.START
			var clear := not route.is_empty()
			for point in route:
				clear = clear and g.walk_clear(prev,point)
				prev = point
			check(clear and prev.is_equal_approx(post),"floor %d: reachable %s" % [job,post])
	g.job = 2
	g.setup({"pos":Vector2(110,230),"clock":false,"stealth":true})
	g.status = "play"
	await settle()
	var table := Vector2(49,230)
	check(not g.legal(table),"supper table has a footprint")
	check(g.ray_len(Vector2(49,422),Vector2.UP,240) >= 239,"watch can see over low tables")
	var aisle := Vector2(110,220)
	var south := Vector2(42,460)
	check(g.legal(aisle) and g.legal(south) and not g.walk_clear(aisle,south),"guard path cannot cross the table")
	check(g.walk_route(aisle,south).size() > 1,"watch detours around the supper service")
	check(not g.throw_coin(table),"cannot place evidence on the dishes")
	g.p = Vector2(42,460)
	for frame in 75: g.step(DT,Vector2.UP,false)
	check(g.p.y >= 410 and g.p.y < 415,"Cordelia stops at the foot of the table")
	check(not g.moving,"no walking animation while blocked")
	check(not g.legal(Vector2(73,429)),"chair blocks movement")
	g.p = Vector2(165,275)
	g.step(0.9,Vector2.DOWN,false)
	check(g.p.y < 291 and g.p.y >= 287,"a slow frame cannot skip the settee")
	g.queue_free()
	await create_timer(0.35).timeout
	quit(int(failed))
