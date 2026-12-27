extends RefCounted

# Post pairs stay in planner order (far then near), jewels in haul order.
static func load_floor(g, job: int) -> void:
	g.START = Vector2(512, 548)
	g.STREET = Vector2(512, 562)
	g.GUARD_STARTS = [0, 2, 8]
	if job == 0:
		g.WALLS = [ # block movement and sight
			Rect2(404, 16, 14, 134), Rect2(606, 16, 14, 134), Rect2(404, 136, 86, 14), Rect2(534, 136, 86, 14),
			Rect2(20, 150, 176, 14), Rect2(20, 406, 176, 14), Rect2(182, 150, 14, 103), Rect2(182, 297, 14, 123),
			Rect2(290, 250, 90, 12), Rect2(644, 250, 90, 12),
			Rect2(462, 352, 100, 64),
		]
		g.CASES = [Rect2(340, 440, 60, 26), Rect2(624, 440, 60, 26)]
		g.JEWELS = [Vector2(92, 282), Vector2(512, 70)]
		g.JEWEL_NAMES = ["Emerald", "Last Look diamond"]
		g.JEWEL_COLORS = [Color("4fd18b"), Color("cfe9ff")]
		g.POST_POS = [Vector2(512, 143), Vector2(512, 70), Vector2(189, 275), Vector2(92, 282),
			Vector2(512, 500), Vector2(862, 214), Vector2(300, 214), Vector2(352, 384), Vector2(672, 384)]
		g.POST_NAMES = ["Vault door", "Vault", "Emerald door", "Emerald", "Hall south", "Hall east", "Hall west", "Rotunda west", "Rotunda east"]
		g.ROOM_NAMES = ["the Vault", "the Emerald room", "the main hall", "the rotunda"]
	elif job == 1:
		g.WALLS = [
			Rect2(20,156,124,16), Rect2(188,156,100,16), Rect2(272,16,16,140),
			Rect2(820,120,184,16), Rect2(820,136,16,92),
			Rect2(820,272,16,96), Rect2(820,368,184,16),
			Rect2(242,302,112,32), Rect2(426,138,132,28),
			Rect2(677,148,34,72), Rect2(688,396,98,26), Rect2(474,274,104,64)]
		g.CASES = [Rect2(114,410,70,26), Rect2(369,394,64,26), Rect2(640,68,64,26)]
		g.JEWELS = [Vector2(166,105), Vector2(890,250)]
		g.JEWEL_NAMES = ["Moon Pearl", "Sun Opal"]
		g.JEWEL_COLORS = [Color("e3dbff"), Color("ffad59")]
		g.POST_POS = [Vector2(828,250), g.JEWELS[1], Vector2(166,164), g.JEWELS[0],
			Vector2(493,425), Vector2(858,455), Vector2(431,452), Vector2(444,390), Vector2(465,393)]
		g.POST_NAMES = ["Opal gate", "Sun Opal", "Fern gate", "Moon Pearl", "Glasshouse", "East path", "Potting passage", "Palm court", "Fan crossing"]
		g.ROOM_NAMES = ["the sun house", "the pearl house", "the arcade", "the palm court"]
	else:
		g.WALLS = [
			Rect2(20,146,144,20), Rect2(208,146,94,20), Rect2(282,16,20,130),
			Rect2(722,16,20,130), Rect2(722,146,94,20), Rect2(860,146,144,20),
			Rect2(100,300,134,30), Rect2(790,300,134,30),
			Rect2(324,236,30,116), Rect2(670,236,30,116),
			Rect2(248,434,136,24), Rect2(640,434,136,24), Rect2(462,146,100,60)]
		g.CASES = [Rect2(358,90,68,26), Rect2(598,90,68,26), Rect2(474,462,76,26)]
		g.JEWELS = [Vector2(186,96), Vector2(838,96)]
		g.JEWEL_NAMES = ["Black Star", "Regent’s Eye"]
		g.JEWEL_COLORS = [Color("bb96ff"), Color("ff7487")]
		g.POST_POS = [Vector2(838,156), g.JEWELS[1], Vector2(186,156), g.JEWELS[0],
			Vector2(512,416), Vector2(599,424), Vector2(425,424), Vector2(482,365), Vector2(542,365)]
		g.POST_NAMES = ["Regent’s door", "Regent’s Eye", "Star door", "Black Star", "Grand stair", "Pantry", "Coat check", "Dais", "Orchestra"]
		g.ROOM_NAMES = ["the Regent’s suite", "the star suite", "the staff passage", "the ballroom"]


static func in_room(job: int, v: Vector2, room: int) -> bool:
	if job == 0:
		match room:
			0: return Rect2(418,16,188,150).has_point(v)
			1: return Rect2(20,150,176,256).has_point(v)
			3: return Vector2(512,384).distance_to(v) < 170.0
		return false # Glass falls back to the hall in land_noise.
	var district := 2
	if job == 1:
		if v.x >= 820 and v.y >= 120 and v.y < 384: district = 0
		elif v.x < 288 and v.y < 172: district = 1
		elif Rect2(354,173,324,228).has_point(v): district = 3
	else:
		if v.x >= 722 and v.y < 166: district = 0
		elif v.x < 302 and v.y < 166: district = 1
		elif Rect2(354,146,316,254).has_point(v): district = 3
	return district == room


static func face(g, t: int) -> float:
	if t >= 9: return (Vector2(512,384) - g.target_pos(t)).angle()
	if g.job == 0:
		if t <= 1: return PI / 2
		if t == 2: return PI
		if t == 3: return 0.0
		return (Vector2(512,400) - g.POST_POS[t]).angle()
	if t <= 1 and g.job == 1: return PI
	if t <= 3: return PI / 2
	return (Vector2(512,300) - g.POST_POS[t]).angle()


const HALF_FAN := 0.164
const SWING := 0.97
const BRASS := Color("f1c47f")
const ENAMEL := Color("68ffe3")

static func pivot(job: int) -> Vector2:
	return Vector2(579,306) if job == 1 else Vector2(512,207)


static func bearing(g) -> float:
	var axis := 0.0 if g.job == 1 else PI / 2
	return axis + SWING * (2.0 * pingpong(g.elapsed / g.BEAT, 1.0) - 1.0)


# Split the fan on both sides of each visible silhouette edge so rays
# never interpolate across a planter. The outline itself is the hit test.
static func fan(g) -> PackedVector2Array:
	var o := pivot(g.job)
	var mid := bearing(g)
	var reach := 258.0 if g.job == 1 else 234.0
	var rays: Array[float] = []
	for i in 17: rays.append(mid + HALF_FAN * (i / 8.0 - 1.0))
	for r: Rect2 in g.WALLS:
		for c: Vector2 in [r.position, r.end, Vector2(r.end.x,r.position.y), Vector2(r.position.x,r.end.y)]:
			var a := o.angle_to_point(c)
			if absf(a - mid) < HALF_FAN and o.distance_to(c) < reach:
				rays.append(a - 0.0001)
				rays.append(a + 0.0001)
	rays.sort()
	var shape := PackedVector2Array([o])
	for a in rays:
		var d := Vector2.from_angle(a)
		shape.append(o + d * g.ray_len(o, d, reach))
	return shape


static func bird_sees(g) -> bool:
	if g.job == 0: return false
	var offset: Vector2 = g.p - pivot(g.job)
	if absf(offset.angle() - bearing(g)) > HALF_FAN + 0.001: return false
	return Geometry2D.is_point_in_polygon(g.p, fan(g))


static func draw_bird(g) -> void:
	if g.job == 0: return
	var o := pivot(g.job)
	var a := bearing(g)
	var axis := 0.0 if g.job == 1 else PI / 2
	var shape := fan(g)
	g.draw_colored_polygon(shape, Color("21ebcb45"))
	for i in range(2,shape.size(),2):
		g.draw_line(o,shape[i],Color("b8ffdf69"),1.0,true)
	shape.append(o)
	g.draw_polyline(shape, ENAMEL, 1.6, true)
	g.draw_arc(o,34,axis-SWING,axis+SWING,40,BRASS,1.3,true)
	for i in range(-6,7):
		var ray := Vector2.from_angle(axis + SWING * i / 6.0)
		g.draw_line(o+ray*31,o+ray*(42 if abs(i)==6 else 36),BRASS,2.0,true)
	g.draw_set_transform(o,a)
	var side := 1 if fmod(g.elapsed,g.BEAT*2) < g.BEAT else -1
	g.draw_colored_polygon(PackedVector2Array([Vector2(40,0),Vector2(52,0),Vector2(46,side*12)]),BRASS)
	for i in range(-3,4):
		var tip := Vector2.from_angle(i*0.305)*24
		g.draw_line(Vector2.ZERO,tip,Color("144652"),7,true)
		g.draw_circle(tip,4,BRASS)
		g.draw_circle(tip,2.6,Color("037978"))
		g.draw_circle(tip,1.4,ENAMEL)
	g.draw_circle(Vector2.ZERO,14,Color("101e31"))
	g.draw_circle(Vector2.ZERO,13,BRASS,false,2,true)
	g.draw_line(Vector2(4,0),Vector2(-12,-4),Color("238399"),10,true)
	g.draw_circle(Vector2(-12,-4),6,ENAMEL)
	g.draw_circle(Vector2(-14,-5),2,Color.BLACK)
	g.draw_line(Vector2(-18,-3),Vector2(-23,0),BRASS,3,true)
	g.draw_set_transform(Vector2.ZERO)


static func draw_auditor(g) -> void:
	g.draw_set_transform(g.guards[2],g.angles[2])
	var silver := Color("d9edf9")
	g.draw_arc(Vector2.ZERO,8,-1.45,1.45,18,silver,4,true)
	g.draw_line(Vector2(7,-4),Vector2(7,4),Color("324356"),1.8,true)
	var assigned: bool = g.ends[2] >= g.POSTS
	var book := Rect2(-9,8,21 if assigned else 12,13)
	g.draw_rect(book,Color("551e33"))
	g.draw_rect(book,BRASS,false,1.4)
	if assigned:
		g.draw_rect(book.grow(-2),Color("fff2ce"))
		g.draw_line(Vector2(1,9),Vector2(1,20),Color("805039"),1.3)
	else:
		g.draw_line(Vector2(-6,11),Vector2(0,11),silver,2)
	g.draw_set_transform(Vector2.ZERO)


const GLASS = preload("res://assets/floors/glass.webp")
const GARDEN = preload("res://assets/floors/garden.png")
const BALL = preload("res://assets/floors/ball.png")

static func draw_floor(g) -> void:
	if g.job != 0:
		g.draw_texture(GARDEN if g.job == 1 else BALL, Vector2.ZERO)
		return
	g.draw_texture_rect(GLASS,Rect2(0,0,1024,584),false)
	var time: float = g.elapsed
	# Reflected pinpoints travel along the brass, below cones and actors.
	for i in 3:
		var radius: float = [157,142,65][i]
		var angle := time * (0.13 if i != 1 else -0.09) + i * 2.1
		for k in 8:
			var head := angle - k * 0.029
			g.draw_arc(Vector2(512,384),radius,head-0.029,head,3,Color(1,0.87,0.6,0.58-k*0.07),1.25,true)
	# Glints stay fixed to leaded panes, never on a new landing point.
	for x in [80,182,284,372,652,740,842,944]:
		var shine := pow(maxf(0.0,cos(time*0.96+x*0.071)),12)
		if shine < 0.02: continue
		var c := Vector2(x,16)
		var tint := Color(0.78,0.97,1,shine*0.86)
		g.draw_line(c-Vector2(7,0),c+Vector2(7,0),tint,0.9,true)
		g.draw_line(c-Vector2(0,6),c+Vector2(0,12),tint,1.1,true)
