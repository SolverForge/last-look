extends RefCounted
## The Permanent Collection · all coordinates are in the gallery's design space.

const INK := Color("07171d")
const PANEL := Color("10282e")
const BRASS := Color("aa8650")
const GOLD := Color("f4cd83")
const IVORY := Color("fff3d8")
const SILVER := Color("bad1c9")
const WINE := Color("923131")
const JOBS := ["The Glass Wing", "The Winter Garden", "The Founder's Ball"]
const ROMAN := ["I", "II", "III"]
const STONES := ["Emerald", "Last Look diamond", "Moon Pearl", "Sun Opal", "Black Star", "Regent's Eye"]
const OWNERS := ["Vera Shaw", "Lotte Bell", "Mei Lin", "Ana Reis", "Ida Fox", "Noor Ali"]
const HUES := [Color("4fd797"), Color("a2e3ff"), Color("ebe1fd"), Color("ff965d"), Color("806db5"), Color("f55664")]
const HEADLINES := {
	"S": "MUSEUM DENIES OWNING JEWELS",
	"A": "SECURITY PRAISES THIEF'S PROFESSIONALISM",
	"B": "COLLECTION NOW MORE EXCLUSIVE",
	"C": "LOCAL WOMAN LEAVES BUILDING",
}

static func _row(g, i: int, n: int) -> Rect2:
	var screen: String = g.status
	match screen:
		"title": return Rect2(95, 205 + i * 46, 347, 42)
		"jobs":
			if i < 3: return Rect2(47 + i * 316, 101, 298, 376)
		"difficulty":
			if i < 3: return Rect2(88, 159 + i * 94, 430, 80)
		"caught": return Rect2(306 + i * 212, _arrest_y(g) + 144, 200, 42)
	var count := 1 if screen in ["jobs", "difficulty"] else n
	var slot := 0 if count == 1 else i
	return Rect2(512 - count * 115 + slot * 230 + 6, 496, 218, 43)

static func hit(g, at: Vector2) -> int:
	# During the tally, choose() consumes one press without firing an action.
	if g.status == "escaped" and not g.guided and g.screen_age < 1.5:
		return g.selected if Rect2(0, 0, 1024, 576).has_point(at) else -1
	var n: int = g.choices().size()
	for i in n:
		if _row(g, i, n).has_point(at): return i
	return -1

static func _label(g, x: float, y: float, s: String, size: int, col := IVORY, width := 940) -> void:
	var w: float = g.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if w > width:
		size = floori(size * width / w)
		w = g.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	g.text(Vector2(roundf(x - w * 0.5), y), s, size, col, false)

static func _rule(g, x: float, y: float, half: float, col := BRASS) -> void:
	for side in [-1, 1]:
		g.draw_line(Vector2(x + side * 11, y), Vector2(x + side * half, y), col, 1, true)
		g.draw_line(Vector2(x + side * 16, y + 4), Vector2(x + side * half * 0.72, y + 4), col, 1, true)
	_star(g, Vector2(x, y), 8, col)

static func _star(g, p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		pts.append(p + Vector2.from_angle(k * PI / 4) * r * (1.0 if k % 2 == 0 else 0.23))
	g.draw_colored_polygon(pts, col)

static func _frame(g, r: Rect2, col := BRASS) -> void:
	g.draw_rect(r, col, false, 1)
	g.draw_rect(r.grow(-5), Color(col, 0.62), false, 1)
	for x in [r.position.x, r.end.x]:
		for y in [r.position.y, r.end.y]:
			var p := Vector2(x, y)
			var d := (r.get_center() - p).sign()
			for k in [12, 17]:
				g.draw_line(p + Vector2(k * d.x, 0), p + Vector2(0, k * d.y), col, 1, true)

static func _base(g) -> void:
	g.draw_rect(Rect2(0, 0, 1024, 640), INK)
	for i in 36:
		g.draw_rect(Rect2(i * 14, 0, 1024 - i * 28, 576), Color(0.13, 0.34, 0.32, 0.017))
	for side in [0, 1024]:
		for i in 16:
			g.draw_line(Vector2(side, i * 28), Vector2(512, 576), Color(GOLD, 0.052), 1, true)
	_frame(g, Rect2(14, 13, 996, 550))

static func _heading(g, title: String, subtitle: String) -> void:
	_label(g, 512, 60, title, 32)
	_label(g, 512, 85, subtitle, 15, GOLD)
	for x in [168, 856]: _rule(g, x, 55, 119)

static func _cameo(g, p: Vector2, r: int, face: String) -> void:
	for k in 72:
		var d := Vector2.from_angle(k * TAU / 72)
		g.draw_line(p + d * (r + 12), p + d * (r + (38 if k % 3 == 0 else 26)), BRASS, 1, true)
	for a in [r + 7, r + 12, r + 29]: g.draw_arc(p, a, 0, TAU, 128, GOLD, 1, true)
	g.draw_portrait(p, r, face)
	for d in [Vector2.RIGHT, Vector2.LEFT]:
		var q: Vector2 = p + d * (r + 29)
		g.draw_circle(q, 9, INK)
		_star(g, q, 10 + 3 * sin(g.screen_age * 2.0), GOLD)

static func _button(g, r: Rect2, caption: String, active: bool) -> void:
	g.draw_rect(r, GOLD if active else PANEL)
	g.draw_rect(r.grow(-3), BRASS if active else Color(BRASS, 0.45), false, 1)
	var p := r.get_center()
	if active:
		for side in [-1, 1]: _star(g, p + Vector2(side * (r.size.x / 2 - 19), 0), 7, INK)
	_label(g, p.x, p.y + 7, caption, 20, INK if active else IVORY, int(r.size.x - 56))

static func draw(g) -> void:
	var labels: Array = g.choices()
	var start := 0
	if g.status != "caught": _base(g)
	match g.status:
		"title": _title(g)
		"jobs":
			_jobs(g)
			start = 3
		"difficulty":
			_difficulty(g)
			start = 3
		"records": _records(g)
		"collection", "ending": _catalogue(g)
		"caught": _caught(g)
		"escaped":
			_edition(g)
			if not g.guided and g.screen_age < 1.5:
				_label(g, 512, 524, "Enter or click to finish the tally", 17, GOLD)
				return
	for i in range(start, labels.size()):
		_button(g, _row(g, i, labels.size()), labels[i], i == g.selected)

static func _title(g) -> void:
	for k in 5:
		g.draw_arc(Vector2(722, 250), 192 + k * 8, PI, TAU, 96, Color(BRASS, 0.45), 1, true)
		for side in [-1, 1]:
			var x: int = 722 + side * (192 + k * 8)
			g.draw_line(Vector2(x, 250), Vector2(x, 520 - k * 12), Color(BRASS, 0.45), 1)
	_label(g, 269, 76, "T H E    P E R M A N E N T    C O L L E C T I O N", 14, GOLD, 365)
	_label(g, 269, 152, "LAST LOOK", 74, BRASS, 391)
	_label(g, 269, 149, "LAST LOOK", 74, IVORY, 391)
	_rule(g, 269, 174, 178, GOLD)
	_cameo(g, Vector2(722, 250), 147, ["humor", "scrutiny", "awe", "resolve", "relief", "scrutiny"][g.selected])
	_label(g, 722, 469, "C O R D E L I A", 19, GOLD)
	_label(g, 722, 496, "The Founder has six stolen jewels.", 17)
	_label(g, 722, 519, "She has the receipts.", 17)
	_label(g, 269, 518, "Arrows to choose    ·    Enter or click", 15, SILVER)

static func _difficulty(g) -> void:
	_heading(g, "How much runway?", "%s    /    Par %d s    /    Escape with either jewel" % [JOBS[g.job], g.book.par(g.job)])
	for i in 3:
		var d: Dictionary = g.DIFFICULTIES[i]
		var r := _row(g, i, 4)
		var active: bool = g.selected == i
		var c := r.get_center()
		var fg := INK if active else IVORY
		g.draw_rect(r, GOLD if active else PANEL)
		_frame(g, r, BRASS)
		g.draw_circle(c - Vector2(158, 0), 27, fg, false, 2, true)
		_label(g, c.x - 158, c.y + 10, str(d.coins), 28, fg)
		g.text(c - Vector2(106, -8), d.name, 24, fg, false)
		g.text(c + Vector2(142, 6), "coins", 15, fg, false)
	var choice: Dictionary = g.DIFFICULTIES[g.selected if g.selected < 3 else g.level]
	_cameo(g, Vector2(748, 252), 109, choice.face)
	for i in 2: _label(g, 748, 433 + i * 24, choice.lines[i], 17, GOLD if i == 0 else IVORY, 426)

static func _gem(g, p: Vector2, id: int, r: float, filled: bool) -> void:
	var hue: Color = HUES[id]
	var pts := PackedVector2Array()
	var sides: int = [8, 6, 32, 12, 12, 8][id]
	for k in sides:
		var a := TAU * (k + (0.5 if id == 0 else 0.0)) / sides - PI / 2
		var d := Vector2.from_angle(a)
		if id == 0: d.x *= 0.77
		if id == 1 and k in [1, 5]: d.y = -0.22
		if id == 3: d.y *= 0.8
		if id == 4 and k % 2: d *= 0.55
		if id == 5: d.x *= 1.24 if k in [2, 6] else 0.72
		pts.append(p + r * d)
	pts.append(pts[0])
	g.draw_colored_polygon(pts.slice(0, sides), hue.darkened(0.35) if filled else INK)
	if filled:
		for k in sides:
			var c := hue.lerp(IVORY, 0.5) if k % 2 else hue.darkened(0.25)
			g.draw_colored_polygon(PackedVector2Array([p, pts[k], pts[k+1]]), c)
		g.draw_circle(p, r * 0.49, hue, true, -1, true)
		_star(g, p - Vector2.ONE * r * 0.32, 0.41 * r, IVORY)
	g.draw_polyline(pts, IVORY if filled else BRASS, 1.3, true)

static func _poster(g, p: Vector2, j: int) -> void:
	var tone: Color = [Color("245674"), Color("15645d"), Color("77283a")][j]
	g.draw_rect(Rect2(p - Vector2(135, 90), Vector2(270, 180)), tone.darkened(0.43))
	for i in 27:
		var offset := Vector2(10 * i - 130, -90)
		var base := p + Vector2(0, 89)
		g.draw_colored_polygon(PackedVector2Array([base, p + offset - Vector2(5, 0), p + offset + Vector2(1, 0)]), tone)
	g.draw_circle(p, 73, tone, true, -1, true)
	g.draw_arc(p, 76, 0, TAU, 96, GOLD, 1, true)
	for s in [-1, 1]:
		for x in [98, 109, 120]:
			g.draw_line(p + Vector2(s * x, -90), p + Vector2(s * x, 90), Color(GOLD, 0.45), 1)
		_star(g, p + Vector2(s * 109, -55), 9, GOLD)
	match j:
		0: # A cut crystal suspended above the rotunda.
			for k in 7:
				var y := 80 - k * 5
				g.draw_line(p + Vector2(-106 + k * 12, y), p + Vector2(106 - k * 12, y), GOLD, 2)
			for s in [-1, 1]:
				for k in 4:
					var rad := 56 + k * 4
					g.draw_arc(p, rad, PI, TAU, 64, Color(IVORY, 0.7), 1, true)
					var q := p + Vector2(s * rad, 0)
					g.draw_line(q, q + Vector2(0, 64), IVORY, 1)
			_gem(g, p, 1, 42, true)
		1: # Cloisonné tail and a hooked neck.
			var foot := p + Vector2(0, 58)
			for k in range(-6, 7):
				var d := Vector2.UP.rotated(k * 0.207)
				var tip := foot + d * 119
				var w := d.orthogonal() * 12
				g.draw_colored_polygon(PackedVector2Array([foot, tip + w, tip + d * 18, tip - w]), tone.lightened(0.14) if k % 2 else INK)
				g.draw_line(foot, tip, GOLD, 1, true)
				for a in [9, 6, 3]: g.draw_circle(tip, a, GOLD if a != 6 else INK, true, -1, true)
			g.draw_circle(foot - Vector2(0, 14), 20, INK, true, -1, true)
			var neck := PackedVector2Array([foot, p + Vector2(-7, 9), p + Vector2(1, -12), p + Vector2(12, -16)])
			g.draw_polyline(neck, GOLD, 14, true)
			g.draw_polyline(neck, INK, 10, true)
			g.draw_line(p + Vector2(11, -16), p + Vector2(29, -11), GOLD, 4, true)
			g.draw_circle(p + Vector2(11, -16), 10, INK, true, -1, true)
			g.draw_circle(p + Vector2(14, -17), 2, IVORY)
		2: # Brass swags, upright candles and teardrop prisms.
			for k in range(-3, 4):
				var x := k * 28
				var y := 16 - absi(k) * 11
				var q := p + Vector2(x, y)
				g.draw_line(p + Vector2(0, -72), q, GOLD, 1.5, true)
				g.draw_line(q, q - Vector2(0, 20), IVORY, 4)
				_star(g, q - Vector2(0, 26), 8, GOLD)
				g.draw_line(q, q + Vector2(0, 27), GOLD, 1)
				_gem(g, q + Vector2(0, 32), 1, 8, true)
				if k < 3: g.draw_arc(q + Vector2(14, 0), 14, 0, PI, 24, GOLD, 2, true)
			g.draw_line(p - Vector2(0, 90), p + Vector2(0, 63), GOLD, 3)
			_gem(g, p + Vector2(0, 65), 5, 14, true)

static func _jobs(g) -> void:
	_heading(g, "Choose a Job", "Best ranks for %s    /    Change your purse after choosing a night" % g.DIFFICULTIES[g.level].name)
	for j in 3:
		var r := _row(g, j, 4)
		var x := r.get_center().x
		var active: bool = g.selected == j
		var unlocked: bool = g.book.open(j)
		var best: Dictionary = g.book.record(j, g.level).best
		g.draw_rect(r, PANEL if unlocked else INK)
		_frame(g, r, GOLD if active else BRASS)
		if active: g.draw_rect(r.grow(2), GOLD, false, 3)
		_label(g, x, 132, "N I G H T    " + ROMAN[j], 16, GOLD)
		_poster(g, Vector2(x, 235), j)
		if active: g.draw_rect(Rect2(x - 135, 325, 270, 41), GOLD)
		_label(g, x, 353, JOBS[j], 21, INK if active else IVORY)
		for i in 2: _gem(g, Vector2(x - 82 + i * 50, 392), j * 2 + i, 16, bool(g.book.mask(j) & (1 << i)))
		if g.book.clasp(j): _star(g, Vector2(x - 57, 392), 7, GOLD)
		_label(g, x + 61, 399, "BEST   " + best.get("rank", "—"), 17, GOLD)
		var brief := ["Lure a guard off the door.", "Time the peacock's sweep.", "Mind the Auditor's appetite."]
		_label(g, x, 431, brief[j] if unlocked else "LOCKED   /   Escape", 15, IVORY)
		_label(g, x, 453, ("Par %d s" % g.book.par(j)) if unlocked else JOBS[j-1] + " with either jewel.", 15, SILVER, 270)

static func _records(g) -> void:
	var rows := []
	var total := 0
	var worst := -1
	var target := -1
	for j in 3:
		var entry: Dictionary = g.book.record(j, g.level)
		rows.append(entry)
		var grade := 4 if entry.best.is_empty() else "SABC".find(entry.best.rank)
		total += int(entry.best.get("score", 0))
		if grade > worst or (grade == worst and entry.best.get("score", 0) < rows[target].best.get("score", 0)):
			worst = grade
			target = j
	var summary := "Escape all three nights with this purse for a grade"
	if worst < 4: summary = "%s    ·    %d / 30,000" % ["SABC"[worst], total]
	_heading(g, "Best collection", g.DIFFICULTIES[g.level].name + "     /     " + summary)
	for j in 3:
		var r: Dictionary = rows[j]
		var x := 196 + j * 316
		var focus := j == target and total < 30000
		var panel := Rect2(x - 149, 108, 298, 339)
		g.draw_rect(panel, PANEL)
		_frame(g, panel, GOLD if focus else BRASS)
		_label(g, x, 143, JOBS[j], 21)
		_rule(g, x, 158, 118)
		if r.best.is_empty():
			_label(g, x, 208, "No escape yet", 21, SILVER)
		else:
			_label(g, x, 207, "%s    %d" % [r.best.rank, r.best.score], 34, GOLD)
			_label(g, x, 233, "%.2f s   ·   Throws: %d   ·   Close calls: %d" % [r.best.seconds, r.best.throws, r.best.calls], 14, SILVER, 270)
		_label(g, x, 264, "Attempts: %d    /    Escapes: %d" % [r.attempts, r.clears], 16)
		_label(g, x, 287, "Caught: %d    /    Abandoned: %d" % [r.captures, r.abandons], 15, SILVER)
		_rule(g, x, 302, 118)
		_label(g, x, 329, "F A S T E S T    E S C A P E S", 13, GOLD)
		for i in 3:
			var t: float = r.fastest[i + 1]
			g.text(Vector2(x - 121, 357 + i * 27), STONES[j*2+i] if i < 2 else "Both jewels", 15, IVORY, false)
			_label(g, x + 85, 357 + i * 27, "%.2f s" % t if t else "—", 15, SILVER)
	var next: String = "Next mark: " + JOBS[target] if total < 30000 else "A perfect collection."
	if g.best > 0: next += "     /     Legacy Glass Wing: %d of 7 in %.2f s" % [g.best, g.best_time]
	_label(g, 512, 476, next, 17, GOLD)

static func _catalogue(g) -> void:
	var ending: bool = g.status == "ending"
	var count := 0
	var clasps := 0
	for j in 3:
		for i in 2: count += int(bool(g.book.mask(j) & (1 << i)))
		clasps += int(g.book.clasp(j))
	var complete := count == 6
	var donor := "Original owners" if complete else "Gift of the Founder"
	_heading(g, "Opening night" if ending else "The Permanent Collection", "%s     /     %d of 6 recovered     /     %d of 3 clasps" % [donor, count, clasps])
	if clasps == 3: _frame(g, Rect2(29, 98, 966, 295), GOLD)
	for j in 3:
		var x := 196 + j * 316
		var mask: int = g.book.mask(j)
		var panel := Rect2(x - 149, 111, 298, 268)
		g.draw_rect(panel, Color("461c2a") if ending else PANEL)
		_frame(g, panel, GOLD if g.book.clasp(j) else BRASS)
		_label(g, x, 144, JOBS[j], 20)
		_rule(g, x, 163, 120)
		for i in 2:
			var id := j * 2 + i
			var p := Vector2(x - 69 + i * 138, 220)
			var recovered := bool(mask & (1 << i))
			g.draw_circle(p, 43, Color("071114"), true, -1, true)
			g.draw_arc(p, 43, 0, TAU, 56, BRASS, 1, true)
			_gem(g, p, id, 29, not recovered if ending else recovered)
			_label(g, p.x, 286, STONES[id], 15, IVORY, 132)
			_label(g, p.x, 308, OWNERS[id] if recovered else "Sealed", 14, GOLD if recovered else SILVER)
		if g.book.clasp(j):
			g.draw_line(Vector2(x-25, 220), Vector2(x+25, 220), GOLD, 3)
			_star(g, Vector2(x, 220), 12, GOLD)
		var note := ["Loan. Three days.", "Return by opening night.", "Receipt signed by the Founder."]
		_label(g, x, 349, note[j] if mask else "Catalogue card sealed", 15, SILVER)
	if ending:
		_label(g, 512, 426, "The Founder lifts the silk. Six velvet hollows. " + ("All empty." if complete else "%d still occupied." % (6 - count)), 19)
		_label(g, 512, 463, "An accurate inventory, at last.", 24, GOLD)
	else:
		_label(g, 512, 424, "Six names restored. The Founder's plaque has gone missing." if complete else "Escape with a jewel to uncover its owner's name.", 19)
		_label(g, 512, 459, "Gold edition   ·   All three settings paired" if clasps == 3 else "Bring both jewels home in one escape to earn that night's clasp.", 16, GOLD)

# Keep the arrest card in the half opposite Cordelia. The last view stays
# frozen under it, including the actual cone or fan that caught her.
static func _arrest_y(g) -> int:
	return 36 if g.p.y > 288 else 332

static func _caught(g) -> void:
	if g.job == 0: g.draw_texture_rect(g.FLOOR_ART, Rect2(0, 0, 1024, g.STRIP_Y), false)
	else: g.Floors.draw_floor(g)
	for r in g.CASES: g.draw_rect(r, SILVER, false, 2)
	g.draw_jewels()
	if g.job > 0: g.Floors.draw_bird(g)
	g.draw_cones()
	for i in g.WALLS.size(): g.draw_wall(g.WALLS[i], g.job == 0 and i == g.WALLS.size() - 1)
	g.draw_rect(Rect2(0, 0, 1024, 576), Color(INK, 0.48))
	var observer: int = ["Gold watch", "Blue watch", "The Auditor" if g.job == 2 else "Rose watch"].find(g.cause.get_slice(" · ", 0))
	var origin: Vector2 = g.p
	if observer >= 0: origin = g.guards[observer]
	elif g.cause.begins_with("Clockwork"): origin = g.Floors.pivot(g.job)
	g.draw_line(origin, g.p, GOLD, 2, true)
	for p in [origin, g.p]: g.draw_arc(p, 22, 0, TAU, 48, GOLD, 1.7, true)
	g.draw_guards()
	if g.job == 2: g.Floors.draw_auditor(g)
	g.draw_cordelia()
	var y := _arrest_y(g)
	var panel := Rect2(136, y, 752, 208)
	g.draw_rect(panel, INK)
	_frame(g, panel)
	g.draw_portrait(Vector2(232, y + 98), 66, "awe")
	_label(g, 574, y + 50, "Caught", 34, GOLD)
	_label(g, 574, y + 84, g.cause, 20, IVORY, 520)
	var advice := ["Throw a coin beyond the doorway to draw the guard out.", "Let the last feather pass before crossing.", "Try tossing a coin outside the Auditor's jurisdiction."]
	_label(g, 574, y + 116, advice[g.job], 16, SILVER, 520)

static func _edition(g) -> void:
	var card: Dictionary = g.report
	var practice: bool = g.guided
	var done: bool = practice or g.screen_age >= 1.5
	if not done:
		var drop: float = pow(maxf(0.0, 1.0 - g.screen_age / 0.2), 3)
		g.draw_set_transform(Vector2(0, -180 * drop), -0.07 * drop)
	var paper := Rect2(67, 33, 890, 440)
	g.draw_rect(paper.grow(6), Color("030d10"))
	g.draw_rect(paper, Color("f0dfb8"))
	_frame(g, paper.grow(-6), INK)
	_label(g, 512, 83, "The Morning Edition", 35, INK)
	_label(g, 198, 76, "NIGHT   " + ROMAN[g.job], 15, INK)
	_label(g, 825, 76, "PRACTICE" if practice else g.DIFFICULTIES[g.level].name.to_upper(), 14, INK)
	for y in [96, 100, 158]: g.draw_line(Vector2(93, y), Vector2(931, y), INK, 2)
	_label(g, 512, 141, "DRESS REHEARSAL A SUCCESS" if practice else HEADLINES[card.rank], 31, INK, 824)
	for i in 2:
		var p := Vector2(194, 219 + i * 118)
		g.draw_circle(p, 39, PANEL, true, -1, true)
		_gem(g, p, 2 * g.job + i, 27, g.taken[i])
		_label(g, p.x, p.y + 60, g.JEWEL_NAMES[i], 16, INK, 194)
	_label(g, 194, 437, "Haul   %d / 7" % g.haul(), 18, WINE)
	g.draw_line(Vector2(302, 178), Vector2(302, 444), INK, 1)
	if practice:
		g.draw_portrait(Vector2(621, 275), 84, "relief")
		_label(g, 621, 397, "Practice is off the record.", 23, INK)
		_label(g, 621, 428, "Choose a job to start your collection.", 17, INK)
		return
	var lines := ["Recovered", "Discretion", "Expenses", "Time"]
	var details := ["3,000 per jewel", "Close calls: %d" % card.calls, "%d thrown · 2 free" % card.throws, "%.2f s · par %d s" % [card.seconds, g.book.par(g.job)]]
	var total := 0
	for i in 4:
		var y := 208 + i * 51
		var progress := clampf((g.screen_age - i * 0.29) / 0.28, 0, 1)
		var value := roundi(card[["loot", "discretion", "expenses", "time"][i]] * progress)
		total += value
		g.text(Vector2(324, y), lines[i], 19, INK, false)
		g.text(Vector2(457, y), details[i], 15, INK, false)
		_label(g, 669, y, str(value), 21, INK)
		g.draw_line(Vector2(324, y + 14), Vector2(707, y + 14), BRASS, 1)
	_label(g, 515, 427, "TOTAL     %d / 10,000" % (card.score if done else total), 26, INK)
	g.draw_set_transform(Vector2.ZERO)
	if done:
		for r in [67, 73]: g.draw_arc(Vector2(822, 266), r, 0, TAU, 96, WINE, 3, true)
		_label(g, 822, 295, card.rank, 87, WINE)
		_label(g, 822, 376, "PERSONAL BEST" if card.pb else "VERSUS BEST", 17, WINE)
		_label(g, 822, 410, "First escape" if card.score == card.delta else "%+d pts" % card.delta, 21, WINE)
