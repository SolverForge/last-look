extends RefCounted

# Atlas coordinates in game units. All sprites are painted at twice this size.
const ATLAS := preload("res://assets/floors/furniture.png")
const SUPPER := Rect2(0,0,54,232)
const SEAT := Rect2(60,0,32,38)
const PALM := Rect2(96,0,48,48)
const ROSES := Rect2(96,50,48,48)
const STAND := Rect2(60,50,38,38)
const ORCHIDS := Rect2(60,102,112,34)
const FOUNTAIN := Rect2(60,140,112,68)
const ARMILLARY := Rect2(184,104,104,68)
const GRAND := Rect2(184,176,100,60)
const SETTEE := Rect2(60,244,128,36)
const URNS := Rect2(190,245,100,24)

# A prop occupies its drawn rectangle. High pieces are part of the sight map;
# glass, cushions, supper service and the plinths can be seen over.
static func place(g, rect: Rect2, sprite: Rect2, high := false) -> void:
	g.fittings.append([rect, sprite, high])
	if high: g.WALLS.append(rect)
	else: g.CASES.append(rect)

static func furnish(g) -> void:
	g.fittings.clear()
	var walls: Array = g.WALLS.duplicate()
	var cases: Array = g.CASES.duplicate()
	g.WALLS = []
	g.CASES = []
	for i in walls.size():
		var art := Rect2(228,g.job*32,128,28)
		if g.job == 0:
			if i in [8,9]: art = URNS
			if i == 10: art = ARMILLARY
		elif g.job == 1:
			if i >= 7: art = ORCHIDS
			if i == 11: art = FOUNTAIN
		else:
			if i in [6,7,10,11]: art = SETTEE
			if i == 12: art = GRAND
		place(g,walls[i],art,art != SETTEE)
	for c in cases: place(g,c,Rect2(148,32*g.job,72,30))
	for j in 2:
		var center: Vector2 = g.JEWELS[j]
		place(g,Rect2(center-Vector2(16,16),Vector2(32,32)),STAND)
		# Inspect the velvet from the aisle instead of standing on it.
		var index := 3 if j == 0 else 1
		g.POST_POS[index] = center + center.direction_to(g.POST_POS[index-1])*28
	if g.job == 0:
		for center in [Vector2(48,44),Vector2(976,44),Vector2(48,540),Vector2(976,540),Vector2(140,44),Vector2(840,44)]:
			place(g,Rect2(center-Vector2(21,21),Vector2(42,42)),PALM,true)
	elif g.job == 1:
		for x in [36,932]:
			for y in [40,478]: place(g,Rect2(x,y,52,52),ROSES,true)
		place(g,Rect2(89,333,92,32),ORCHIDS,true)
		place(g,Rect2(885,421,96,32),ORCHIDS,true)
	else:
		for x in [22,948]: place(g,Rect2(x,169,54,232),SUPPER)
		place(g,Rect2(55,410,36,41),SEAT)
		for x in [36,942]: place(g,Rect2(x,478,46,46),ROSES,true)
	if g.job > 0:
		# Solid clockwork housing. Its light must be able to leave the pivot.
		g.CASES.append(Rect2(g.Floors.pivot(g.job)-Vector2(20,20),Vector2(40,40)))
	g.blocked.clear()
	for rect: Rect2 in g.WALLS + g.CASES: g.blocked.append(rect.grow(g.BODY_RADIUS))

static func paint(g, item: Array, shadow := false) -> void:
	var rect: Rect2 = item[0]
	var src: Rect2 = item[1]
	var upright := rect.size.y > rect.size.x * 1.4 and src.size.x > src.size.y
	var size := Vector2(rect.size.y,rect.size.x) if upright else rect.size
	var displacement := Vector2(3,5) if item[2] else Vector2(2,3)
	var shift := displacement if shadow else Vector2.ZERO
	g.draw_set_transform(rect.get_center()+shift, PI/2 if upright else 0.0)
	var tint := Color(0.01,0.015,0.03,0.43) if shadow else Color.WHITE
	g.draw_texture_rect_region(ATLAS,Rect2(-size*0.5,size),Rect2(src.position*2,src.size*2),tint)
	g.draw_set_transform(Vector2.ZERO)

static func draw(g) -> void:
	for item in g.fittings: paint(g,item,true)
	for item in g.fittings: paint(g,item)

# Objects in front conceal the trailing part of a stride. Keep glints, alarms,
# interaction marks and airborne coins in a separate pass above the furniture.
static func draw_actors(g) -> void:
	var actors: Array = g.guards + [g.p]
	var order := [0,1,2,3]
	order.sort_custom(func(a,b): return actors[a].y < actors[b].y)
	for i in order:
		var actor: Vector2 = actors[i]
		if i == 3:
			g.draw_cordelia()
		else:
			g.draw_guard(i)
			if g.job == 2 and i == 2: g.Floors.draw_auditor(g)
		for item in g.fittings:
			var box: Rect2 = item[0]
			if actor.y < box.position.y and box.grow(29).has_point(actor):
				paint(g,item)
				if item[1] == STAND: g.draw_jewels(box.get_center())
