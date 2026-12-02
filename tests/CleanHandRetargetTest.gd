extends Node3D
## Structural audit only: not a visual or grip/contact validation.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(message)
func find_rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var result := find_rig(child)
		if result: return result
	return null
func find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var result := find_animation(child)
		if result: return result
	return null
func _ready() -> void: run.call_deferred()
func run() -> void:
	var weapons: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/weapons.json"))
	for model in ["glove/5030", "glove/5033", "agent/5105", "agent/5200", "agent/5308", "agent/5401", "agent/5500", "agent/5600", "agent/5601"]:
		var packed := load("res://assets/models/clean_arms/" + model + ".glb") as PackedScene
		expect(packed != null, "missing clean original " + model)
		if packed == null: continue
		for weapon in weapons:
			var target_scene := load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene
			var target_root := target_scene.instantiate() as Node3D
			add_child(target_root)
			var target := find_rig(target_root)
			var source := packed.instantiate() as Node3D
			add_child(source)
			var original := find_rig(source)
			var adapter := CleanHandRetarget.new()
			add_child(adapter)
			adapter.target = target
			var swap: bool = String(model).begins_with("glove/")
			var added := adapter.add_source(original, swap)
			expect(added, "calibrate " + model + " " + weapon)
			if added:
				for side in ["L", "R"]:
					var target_side := ("R" if side == "L" else "L") if swap else String(side)
					var calibration: Transform3D = adapter.sources[0].calibration[side]
					var source_frame := CleanHandRetarget.hand_frame(original, true, side)
					var target_frame := CleanHandRetarget.hand_frame(target, false, target_side)
					expect(calibration.basis.determinant() > 0.000001, "calibration must not reflect")
					expect((calibration * source_frame.origin).distance_to(target_frame.origin) < 0.00001, "wrist mapped to expected side")
				if swap:
					var flipped := CleanHandRetarget.new()
					add_child(flipped)
					flipped.target = target
					flipped.flip_glove_palm_back = true
					expect(flipped.add_source(original, true), "flipped calibration")
					if not flipped.sources.is_empty():
						for side in ["L", "R"]:
							var frame := CleanHandRetarget.hand_frame(original, true, side)
							var normal: Transform3D = adapter.sources[0].calibration[side] * frame
							var turned: Transform3D = flipped.sources[0].calibration[side] * frame
							expect(normal.origin.distance_to(turned.origin) < 0.00001, "palm flip moved wrist")
							expect(normal.basis.y.normalized().dot(turned.basis.y.normalized()) > 0.999, "palm flip changed finger axis")
							expect(normal.basis.z.normalized().dot(turned.basis.z.normalized()) < -0.999, "palm flip did not reverse normal")
							expect(turned.basis.determinant() > 0.000001, "palm flip reflected geometry")
					flipped.free()
				var animation := find_animation(target_root)
				expect(animation != null, "missing weapon animation " + weapon)
				if animation:
					var moved := false
					for clip in ["idle", "inspect"]:
						if not animation.has_animation(clip): continue
						animation.play(clip); animation.pause()
						var previous := {}
						for phase in [0.0, 0.5, 0.95]:
							animation.seek(animation.get_animation(clip).length * phase, true)
							adapter.sync_pose()
							for driver in adapter.sources[0].drivers:
								var pose := original.get_bone_global_pose(driver.source)
								expect(pose.origin.is_finite() and is_finite(pose.basis.determinant()) and absf(pose.basis.determinant()) > 0.000001, "non-finite/singular pose")
								if previous.has(driver.source):
									var old: Transform3D = previous[driver.source]
									if pose.origin.distance_to(old.origin) > 0.0001 or pose.basis.x.distance_to(old.basis.x) > 0.001: moved = true
								previous[driver.source] = pose
					expect(moved, "no source movement " + model + "/" + weapon)
			adapter.free(); source.free(); target_root.free()
	print("CLEAN RETARGET TEST: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
