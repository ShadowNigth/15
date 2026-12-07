extends Node

const Navigator = preload("res://BotNavigator.gd")

# The pre-optimization no-physics selection, retained as an independent oracle.
func legacy_nearest(nav, pos: Vector3, max_dy: float, walk: bool, banned: Dictionary) -> int:
	var candidates: Array = []
	var best_id := -1
	var best_cost := 1e9
	for i in range(nav.waypoints.size()):
		if walk and banned.has(i): continue
		var wp: Vector3 = nav.waypoints[i]
		var signed_dy: float = wp.y - pos.y
		var dy := absf(signed_dy)
		if walk:
			if (nav.wp_flags[i] & nav.FLAG_LADDER) == 0 and signed_dy > 0.56: continue
			if signed_dy < -2.4: continue
		elif dy > max_dy: continue
		var distance := Vector2(wp.x - pos.x, wp.z - pos.z).length()
		if distance > 18.0: continue
		var score := distance + dy * 3.5 + (maxf(0.0, signed_dy) * 8.0 if walk else 0.0)
		candidates.append([score, i])
	if candidates.is_empty():
		for i in range(nav.waypoints.size()):
			var wp: Vector3 = nav.waypoints[i]
			var dy: float = wp.y - pos.y
			var climb: float = 35.0 if walk and dy > 0.60 and (nav.wp_flags[i] & nav.FLAG_LADDER) == 0 else 0.0
			var score := Vector2(wp.x - pos.x, wp.z - pos.z).length() + absf(dy) * 2.8 + climb
			if score < best_cost:
				best_cost = score
				best_id = i
		return best_id
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return int(candidates[0][1])

func _ready() -> void:
	var maps := ["de_dust2", "de_nuke", "de_inferno"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 18453
	var checked := 0
	var old_us := 0
	var new_us := 0
	for map_name in maps:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + map_name + ".json"))
		var nav = Navigator.new()
		nav.setup_from_map(data)
		var positions: Array[Vector3] = []
		for i in range(350):
			var origin: Vector3 = nav.waypoints[rng.randi_range(0, nav.waypoints.size() - 1)]
			positions.append(origin + Vector3(rng.randf_range(-10, 10), rng.randf_range(-3, 3), rng.randf_range(-10, 10)))
		positions.append(Vector3(10000, 300, -10000)) # fallback outside graph
		for pos in positions:
			for walk in [false, true]:
				var banned := {0: true, 1: true} if walk else {}
				var expected := legacy_nearest(nav, pos, 3.6, walk, banned)
				var actual: int = nav.get_nearest_node(pos, null, 3.6, walk, banned)
				if actual != expected:
					push_error("Mismatch %s: %s expected %d got %d" % [map_name, pos, expected, actual])
					get_tree().quit(1); return
				checked += 1
		var start := Time.get_ticks_usec()
		for pos in positions: legacy_nearest(nav, pos, 3.6, false, {})
		old_us += Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		for pos in positions: nav.get_nearest_node(pos, null, 3.6, false, {})
		new_us += Time.get_ticks_usec() - start
	var tie = Navigator.new()
	tie.setup_from_map({"waypoints": [[1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]]})
	for walk in [false, true]:
		if tie.get_nearest_node(Vector3.ZERO, null, 3.6, walk) != legacy_nearest(tie, Vector3.ZERO, 3.6, walk, {}):
			push_error("Tie behavior changed"); get_tree().quit(1); return
		checked += 1
	var empty = Navigator.new()
	empty.setup_from_map({})
	if empty.get_nearest_node(Vector3.ZERO) != -1:
		push_error("Empty graph behavior changed"); get_tree().quit(1); return
	print("BOT NAVIGATION: %d comparisons; 0 failures; baseline %.1f ms; optimized %.1f ms (headless microbenchmark)" % [checked, old_us / 1000.0, new_us / 1000.0])
	get_tree().quit(0)
