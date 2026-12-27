extends SceneTree

# Restarting immediately can release the last watch reference mid-solve.
func _initialize() -> void:
	for i in 3:
		var watch := NightWatch.new()
		var costs := PackedInt32Array()
		costs.resize(36)
		if not watch.request(PackedInt32Array([0,2,8]), costs, costs,
			PackedInt32Array([14,11,12,10]), PackedInt32Array([0,0,1,1,2,2,2,3,3,2,2,2])):
			quit(1)
			return
	quit(0)
