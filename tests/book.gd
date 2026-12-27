extends SceneTree

const Book := preload("res://book.gd")
var path := "user://book-test-%d.cfg" % OS.get_process_id()
var book := Book.new()
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
	else:
		print("PASS ", message)


func reload_book() -> void:
	book = Book.new()
	book.load_profile(path)


func run_card(mask: int, throws: int, calls: int, late: int, level := 0) -> Dictionary:
	book.start(0, level)
	return book.escape(mask, throws, calls, book.par(0) * 60 + late)


func scores() -> void:
	var one := run_card(1, 1, 0, 0)
	check(one.score == 7000 and one.rank == "B" and one.pb, "first single earns B")
	reload_book()
	check(book.mask(0) == 1 and book.open(1) and not book.open(2), "single unlocks only the next job after reload")
	var other := run_card(2, 4, 0, 179, 1)
	check(other.score == 6500 and other.rank == "B" and other.time == 1000, "B threshold and partial beat")
	check(book.mask(0) == 3 and not book.clasp(0), "separate purses fill sockets but not the clasp")
	var slow := run_card(2, 10, 7, 4000)
	check(slow.score == 3000 and slow.rank == "C" and slow.delta == -4000, "penalty floors and PB deficit")
	var a := run_card(3, 3, 1, 900)
	check(a.score == 9100 and a.rank == "A" and a.time == 750 and a.delta == 2100, "newspaper example at five full beats")
	var edge := run_card(3, 6, 0, 1800)
	check(edge.score == 8500 and edge.rank == "A", "inclusive A threshold")
	var noisy := run_card(3, 2, 1, 0)
	check(noisy.score == 9600 and noisy.rank == "A", "a close call bars S")
	var clean := run_card(3, 4, 0, 0)
	check(clean.score == 9500 and clean.rank == "S" and clean.pb and clean.delta == -100, "rank beats higher points")
	var perfect := run_card(3, 2, 0, 0)
	check(perfect.score == 10000 and perfect.rank == "S" and book.clasp(0), "two free throws and clasp")
	check(run_card(3, 1, 0, 120).pb, "fewer throws outrank speed")
	check(run_card(3, 1, 0, 119).pb and not run_card(3, 1, 0, 119).pb, "one tick breaks tie; exact tie keeps earlier")
	reload_book()
	var r := book.record(0, 0)
	check(r.best.throws == 1 and r.best.ticks == book.par(0) * 60 + 119 and r.fastest[3] == float(book.par(0)), "fastest stays independent of best scorecard")
	check(r.fastest[0] == 0.0 and r.fastest[1] == one.seconds and r.fastest[2] == slow.seconds, "times indexed by mask")
	check(book.record(0, 1).best == other and book.record(0, 2).best.is_empty(), "separate purse records")


func attempts() -> void:
	book.start(1, 2)
	book.capture()
	book.abandon()
	check(book.escape(3, 1, 0, 600).is_empty() and not book.open(2), "capture resolves once without unlock")
	book.start(1, 2)
	book.start(1, 2)
	check(book.escape(0, 1, 0, 60).is_empty(), "empty escape is not a clear")
	book.abandon()
	book.start(1, 2)
	reload_book()
	reload_book()
	var r := book.record(1, 2)
	check(r.attempts == 4 and r.captures == 1 and r.abandons == 3 and r.clears == 0 and r.last == "interrupted", "restart, leave and interrupted launch counted exactly once")
	book.start(1, 2)
	book.escape(2, 1, 0, 3000)
	book.start(2, 2)
	book.escape(3, 2, 0, book.par(2) * 60)
	reload_book()
	check(book.last_job() == 2 and book.clasp(2) and book.record(2, 2).best.rank == "S", "third job survives reload")


func recovery() -> void:
	book.start(0, 1)
	var cfg := ConfigFile.new()
	check(cfg.load(path) == OK, "read saved profile for corruption test")
	var profile: Dictionary = cfg.get_value("campaign", "profile")
	profile.records[profile.active].fastest = [0, -1, 0, 0]
	cfg.set_value("campaign", "profile", profile)
	check(cfg.save(path) == OK, "write structurally corrupt primary")
	reload_book()
	check(not book.save_failed and book.clasp(2) and book.record(0, 1).attempts == 1, "recover known-good backup, not malformed primary")
	DirAccess.remove_absolute(path)
	reload_book()
	check(book.clasp(2) and FileAccess.file_exists(path), "restore missing primary between renames")
	book.reset_profile()
	DirAccess.remove_absolute(path)
	reload_book()
	check(not book.open(1) and book.record(0, 0).attempts == 0 and not book.clasp(2), "reset cannot resurrect stale backup")
	book.load_profile(path + ".missing/test.cfg")
	book.start(0, 2)
	book.escape(1, 1, 0, 600)
	check(book.save_failed and book.open(1) and book.record(0, 2).clears == 1, "unwritable save retains session progress and warning")


func _initialize() -> void:
	reload_book()
	check(book.open(0) and not book.open(1) and not book.save_failed, "new local campaign")
	scores()
	attempts()
	recovery()
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	quit(1 if failed else 0)
