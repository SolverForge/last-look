extends RefCounted
## Ranked attempts only. The catalogue outlives each edition of the scoring rules.

const JOBS := ["glass", "garden", "ball"]
const PURSES := ["venture", "seed", "bootstrapped"]
const EDITION := "v1"
const HZ := 60
const BEAT := 3 * HZ
# Provisional until practiced double escapes have been timed on all three floors.
const PAR := [60, 75, 90]

var save_failed := false
var _path := ""
var _data := _blank()


func _blank() -> Dictionary:
	var catalogue := {}
	for id in JOBS:
		catalogue[id] = {"mask": 0, "clasp": false}
	return {"version": 1, "catalogue": catalogue, "records": {}, "active": "", "last_job": JOBS[0]}


func _empty_record() -> Dictionary:
	return {"attempts": 0, "captures": 0, "abandons": 0, "clears": 0,
		"best": {}, "fastest": [0, 0, 0, 0], "last": ""}


func _key(job: int, level: int) -> String:
	return "%s/%s/%s" % [EDITION, JOBS[job], PURSES[level]]


func par(job: int) -> int:
	return PAR[job]


func mask(job: int) -> int:
	return _data.catalogue[JOBS[job]].mask


func clasp(job: int) -> bool:
	return _data.catalogue[JOBS[job]].clasp


func open(job: int) -> bool:
	return job == 0 or (job > 0 and job < JOBS.size() and mask(job - 1) != 0)


func last_job() -> int:
	return JOBS.find(_data.last_job)


func record(job: int, level: int) -> Dictionary:
	var r: Dictionary = _data.records.get(_key(job, level), _empty_record()).duplicate(true)
	for i in 4:
		r.fastest[i] = float(r.fastest[i]) / HZ
	if not r.best.is_empty():
		r.best.seconds = float(r.best.ticks) / HZ
	return r


func start(job: int, level: int) -> void:
	if not open(job) or level < 0 or level >= PURSES.size():
		return
	if _data.active != "":
		_close("abandon")
	_data.last_job = JOBS[job]
	_data.active = _key(job, level)
	var r: Dictionary = _data.records.get_or_add(_data.active, _empty_record())
	r.attempts += 1
	_save()


func _close(outcome: String) -> void:
	var r: Dictionary = _data.records[_data.active]
	r.last = outcome
	match outcome:
		"escape": r.clears += 1
		"capture": r.captures += 1
		_: r.abandons += 1
	_data.active = ""


func abandon() -> void:
	if _data.active != "":
		_close("abandon")
		_save()


func capture() -> void:
	if _data.active != "":
		_close("capture")
		_save()


func _card(job: int, jewels: int, throws: int, calls: int, ticks: int) -> Dictionary:
	var loot := 6000 if jewels == 3 else 3000
	var discretion := maxi(0, 2000 - 400 * calls)
	var expenses := maxi(0, 1000 - 250 * maxi(0, throws - 2))
	@warning_ignore("integer_division")
	var late := maxi(0, ticks - par(job) * HZ) / BEAT
	var time := maxi(0, 1000 - 50 * late)
	var score := loot + discretion + expenses + time
	var rank := "C"
	if score >= 9500 and calls == 0:
		rank = "S"
	elif score >= 8500:
		rank = "A"
	elif score >= 6500:
		rank = "B"
	return {"score": score, "rank": rank, "loot": loot, "discretion": discretion,
		"expenses": expenses, "time": time, "throws": throws, "calls": calls,
		"ticks": ticks, "mask": jewels}


func _better(card: Dictionary, best: Dictionary) -> bool:
	if best.is_empty():
		return true
	if card.rank != best.rank:
		return "SABC".find(card.rank) < "SABC".find(best.rank)
	if card.score != best.score:
		return card.score > best.score
	if card.throws != best.throws:
		return card.throws < best.throws
	return card.ticks < best.ticks


func escape(mask: int, throws: int, calls: int, ticks: int) -> Dictionary:
	if _data.active == "" or mask not in [1, 2, 3] or throws < 0 or calls < 0 or ticks <= 0:
		return {}
	var r: Dictionary = _data.records[_data.active]
	var card := _card(last_job(), mask, throws, calls, ticks)
	card.delta = card.score - r.best.get("score", 0)
	card.pb = _better(card, r.best)
	if card.pb:
		r.best = card.duplicate()
	if not r.fastest[mask] or ticks < r.fastest[mask]:
		r.fastest[mask] = ticks
	var entry: Dictionary = _data.catalogue[_data.last_job]
	entry.mask |= mask
	entry.clasp = entry.clasp or mask == 3
	_close("escape")
	_save()
	card.seconds = float(ticks) / HZ
	return card


func load_profile(path: String = "user://campaign.cfg") -> void:
	_path = path
	save_failed = false
	_data = _read(path)
	var fallback := _data.is_empty()
	if fallback:
		_data = _read(path + ".bak")
	if _data.is_empty():
		save_failed = FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
		_data = _blank()
		return
	if _data.active != "":
		_close("interrupted")
		_save()
	elif fallback:
		_save()


func reset_profile() -> void:
	_data = _blank()
	_save()
	# A damaged fresh profile must not resurrect the previous campaign.
	if not save_failed:
		_save()


func _save() -> void:
	save_failed = not _replace()


func _replace() -> bool:
	if _path.is_empty():
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("campaign", "profile", _data)
	var tmp := _path + ".tmp"
	if cfg.save(tmp) != OK or _read(tmp) != _data:
		return false
	# Never rotate a corrupt primary over the last readable snapshot.
	if not _read(_path).is_empty():
		if DirAccess.rename_absolute(_path, _path + ".bak") != OK:
			return false
	return DirAccess.rename_absolute(tmp, _path) == OK


func _read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path) != OK or not cfg.has_section_key("campaign", "profile"):
		return {}
	var data = cfg.get_value("campaign", "profile")
	if not data is Dictionary or data.get("version") != 1 or not data.get("catalogue") is Dictionary:
		return {}
	if not data.get("records") is Dictionary or not data.get("active") is String or data.get("last_job") not in JOBS:
		return {}
	var active_found: bool = data.active == ""
	for job in JOBS.size():
		var entry = data.catalogue.get(JOBS[job])
		if not entry is Dictionary or not entry.get("mask") is int or entry.mask not in [0, 1, 2, 3]:
			return {}
		if not entry.get("clasp") is bool or (entry.clasp and entry.mask != 3):
			return {}
		if job > 0 and entry.mask and not data.catalogue[JOBS[job - 1]].mask:
			return {}
		for level in PURSES.size():
			var key := _key(job, level)
			if not data.records.has(key):
				continue
			var active: bool = key == data.active
			if active and data.last_job == JOBS[job]:
				active_found = true
			var r = data.records[key]
			if not r is Dictionary or not _valid_record(r, job, entry, active):
				return {}
	return data if active_found else {}


func _valid_record(r: Dictionary, job: int, entry: Dictionary, active: bool) -> bool:
	for field in ["attempts", "captures", "abandons", "clears"]:
		if not r.get(field) is int or r[field] < 0:
			return false
	if r.attempts != r.captures + r.abandons + r.clears + int(active):
		return false
	if r.get("last") not in ["", "interrupted", "escape", "capture", "abandon"]:
		return false
	if not r.get("fastest") is Array or r.fastest.size() != 4 or r.fastest[0] != 0:
		return false
	var routes := 0
	for i in 4:
		if not r.fastest[i] is int or r.fastest[i] < 0:
			return false
		if r.fastest[i]:
			routes += 1
			if (entry.mask & i) != i or (i == 3 and not entry.clasp):
				return false
	if routes > r.clears or not r.get("best") is Dictionary:
		return false
	var best: Dictionary = r.best
	if r.clears == 0:
		return best.is_empty()
	for field in ["mask", "throws", "calls", "ticks"]:
		if not best.get(field) is int or best[field] < 0:
			return false
	if best.mask not in [1, 2, 3] or not r.fastest[best.mask] or best.ticks < r.fastest[best.mask]:
		return false
	var expected := _card(job, best.mask, best.throws, best.calls, best.ticks)
	for field in expected:
		if best.get(field) != expected[field]:
			return false
	return best.get("pb") == true and best.get("delta") is int
