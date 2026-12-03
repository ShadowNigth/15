extends Node3D
## Checks segment direction fitting and bone lengths; not contact with weapons.
var checks := 0
var failures := 0
var improved := 0
var samples := 0
var before_sum := 0.0
var after_sum := 0.0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 12: push_error(message)
func find_rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var found := find_rig(child)
		if found: return found
	return null
func find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var found := find_player(child)
		if found: return found
	return null
func _ready() -> void: run.call_deferred()
func run() -> void:
	for model in ["5030", "5033"]:
		for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			var original := (load("res://assets/models/clean_arms/glove/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root); add_child(original)
			var rig := find_rig(original)
			var adapter := CleanHandRetarget.new()
			add_child(adapter); adapter.target = find_rig(root)
			var swap := OS.get_environment("CLEAN_AUDIT_SAME_HAND") != "1"
			if not adapter.add_source(rig, swap, true, true):
				expect(false, "missing rig mapping")
				adapter.free(); original.free(); root.free(); continue
			var player := find_player(root)
			for clip in ["idle", "inspect", "reload"]:
				if not player.has_animation(clip): continue
				player.play(clip); player.pause()
				for phase in [0.0, 0.25, 0.5, 0.75, 0.95]:
					player.seek(player.get_animation(clip).length * phase, true)
					adapter.finger_direction_weight = 0.0; adapter.sync_pose()
					var measurements := []
					var space := rig.global_transform.affine_inverse() * adapter.target.global_transform
					for side in ["L", "R"]:
						for finger in ["thumb", "index", "middle", "ring", "pinky"]:
							for segment in 2:
								var n0 := "finger_%s_%s_%s" % [finger, segment, side]
								var n1 := "finger_%s_%s_%s" % [finger, segment + 1, side]
								var a := rig.find_bone(n0); var b := rig.find_bone(n1)
								var ta := CleanHandRetarget.target_bone(adapter.target, CleanHandRetarget.target_name(n0, swap))
								var tb := CleanHandRetarget.target_bone(adapter.target, CleanHandRetarget.target_name(n1, swap))
								if a < 0 or b < 0 or ta < 0 or tb < 0: continue
								var direction := rig.get_bone_global_pose(b).origin - rig.get_bone_global_pose(a).origin
								var goal := (space * adapter.target.get_bone_global_pose(tb)).origin - (space * adapter.target.get_bone_global_pose(ta)).origin
								if direction.length_squared() < 0.00000001 or goal.length_squared() < 0.00000001: continue
								measurements.append({"a": a, "b": b, "goal": goal.normalized(), "length": direction.length(), "angle": direction.angle_to(goal)})
					adapter.finger_direction_weight = 0.5; adapter.sync_pose()
					for m in measurements:
						var result := rig.get_bone_global_pose(m.b).origin - rig.get_bone_global_pose(m.a).origin
						var angle := result.angle_to(m.goal)
						samples += 1; before_sum += m.angle; after_sum += angle
						if angle < m.angle - 0.000001: improved += 1
						expect(result.is_finite() and absf(result.length() - m.length) < 0.00001, "segment length changed")
						expect(angle <= m.angle + 0.0001, "segment direction worsened")
			adapter.free(); original.free(); root.free()
	expect(samples > 0, "no direction samples")
	print("CLEAN DIRECTION AUDIT: ", samples, " samples; improved=", improved, " mean_before_deg=", rad_to_deg(before_sum / maxi(samples, 1)), " mean_after_deg=", rad_to_deg(after_sum / maxi(samples, 1)), " checks=", checks, " failures=", failures)
	get_tree().quit(1 if failures else 0)
