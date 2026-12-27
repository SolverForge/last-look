extends "res://tests/harness.gd"

# Advance active time only through player inputs. Resolve each submitted
# plan before the next tick, independent of host CPU and rendering speed.
func tick(direction := Vector2.ZERO, use := false) -> void:
	g.step(DT,direction,use)
	if g.in_flight: await settle()


func play(path: Array) -> void:
	for action in path:
		if g.status != "play": return
		if action is Vector2:
			for i in 300:
				if g.status != "play" or g.p.distance_to(action) < 2.5: break
				await tick(g.p.direction_to(action))
			if g.status == "play" and g.p.distance_to(action) >= 2.5:
				check(false,"blocked at %s toward %s" % [g.p,action])
				return
		elif action is Vector2i:
			check(g.throw_coin(action),"toss at %s" % action)
		elif action is float:
			while g.elapsed < action and g.status == "play": await tick()
		else:
			for i in action:
				if g.status == "play": await tick(Vector2.ZERO,true)
		if g.status == "caught": print(g.elapsed,g.p,g.ends,g.guards,g.cause)


# Vector2 walks, Vector2i throws, float waits until a simulation time, int holds use.
const PEARL = [Vector2(210,398),Vector2(213,203),6.0,Vector2i(33,246),6.42,Vector2(167,186),Vector2(166,133),50,Vector2(166,204),Vector2(210,395),Vector2(512,548)]
const OPAL = [Vector2(810,460),Vector2(805,326),3.0,Vector2i(780,44),3.54,Vector2(803,251),Vector2(861,250),50,Vector2(805,250),Vector2(804,441),Vector2(512,548)]
const STAR = [Vector2(215,494),Vector2(271,382),Vector2(266,194),6.0,Vector2i(105,264),6.25,Vector2(186,187),Vector2(186,124),50,Vector2(186,189),Vector2(262,220),Vector2(270,384),Vector2(213,492),Vector2(512,548)]
const EYE = [Vector2(809,494),Vector2(753,382),Vector2(758,194),6.0,Vector2i(919,264),6.25,Vector2(838,187),Vector2(838,124),50,Vector2(838,189),Vector2(762,220),Vector2(754,384),Vector2(811,492),Vector2(512,548)]

func pair(first: Array, second: Array) -> Array:
	var more := second.duplicate()
	for i in more.size():
		if more[i] is float: more[i] += 12.0
	return first + more

func run() -> void:
	await fresh({})
	var paths := [PEARL,OPAL,pair(OPAL,PEARL),STAR,EYE,pair(STAR,EYE)]
	for i in paths.size():
		var route: Array = paths[i]
		g.job = 1 if i < 3 else 2
		g.setup({"stealth":true,"coins":5})
		g.status = "play"
		await settle()
		await play(route + [1])
		var expected: int = [2,5,7][i % 3]
		check(g.status == "escaped" and g.haul() == expected and g.suspicion, "job %d, haul %d after evidence: %s" % [g.job,expected,g.status])
	g.queue_free()
	await create_timer(0.35).timeout # let the audio mixer release queued WAV streams
	quit(int(failed))
