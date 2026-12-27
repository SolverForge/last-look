extends "res://tests/harness.gd"

func run() -> void:
	await fresh({})
	g.job = 2
	g.setup({"pos":Vector2(110,230),"clock":false,"stealth":true})
	g.status = "play"
	await settle()
	var table := Vector2(49,230)
	check(not g.legal(table),"supper table has a footprint")
	check(not g.walk_clear(Vector2(49,422),Vector2(49,180)),"guard path cannot cross the table")
	check(not g.throw_coin(table),"cannot place evidence on the dishes")
	g.p = Vector2(49,460)
	for frame in 45: g.step(DT,Vector2.UP,false)
	check(g.p.y > 320,"Cordelia stops at the foot of the table")
	check(not g.legal(Vector2(73,429)),"chair blocks movement")
	g.queue_free()
	await create_timer(0.35).timeout
	quit(int(failed))
