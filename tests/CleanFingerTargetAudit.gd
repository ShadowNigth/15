extends Node3D
## Measures source joint-to-animation-bone discrepancy, not weapon contact.
var checks := 0
var failures := 0
var improved := 0
var worsened := 0
var before := PackedFloat32Array()
var after := PackedFloat32Array()
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12: push_error(message)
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
	for model in ["5030", "5033"]:
		for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			var source := (load("res://assets/models/clean_arms/glove/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root); add_child(source)
			var rig := find_rig(source)
			var adapter := CleanHandRetarget.new()
			add_child(adapter)
			adapter.target = find_rig(root)
			var swap := OS.get_environment("CLEAN_AUDIT_SAME_HAND") != "1"
			if not adapter.add_source(rig, swap, true, true):
				expect(false, "could not map " + model + "/" + weapon)
				adapter.free(); source.free(); root.free(); continue
			var drivers := {}
			adapter.finger_use_weapon_joint_goals = OS.get_environment("CLEAN_WEAPON_JOINT_GOALS") == "1"
			for driver in adapter.sources[0].drivers: drivers[int(driver.source)] = driver
			var player := find_animation(root)
			for clip in ["idle", "inspect", "reload"]:
				if not player.has_animation(clip): continue
				player.play(clip); player.pause()
				for phase in [0.0, 0.25, 0.5, 0.75, 0.95]:
					player.seek(player.get_animation(clip).length * phase, true)
					adapter.finger_contact_weight = 0.0
					adapter.sync_pose()
					var baseline := {}
					for side in ["L", "R"]:
						for finger in ["thumb", "index", "middle", "ring", "pinky"]:
							var ids := []
							for segment in 3: ids.append(rig.find_bone("finger_" + finger + "_" + str(segment) + "_" + side))
							if ids.any(func(i): return i < 0 or not drivers.has(i)): continue
							var p0 := rig.get_bone_global_pose(ids[0]).origin
							var p1 := rig.get_bone_global_pose(ids[1]).origin
							var p2 := rig.get_bone_global_pose(ids[2]).origin
							var driver: Dictionary = drivers[ids[2]]
							var space := rig.global_transform.affine_inverse() * adapter.target.global_transform
							var weapon_pose := space * adapter.target.get_bone_global_pose(driver.target)
							var goal: Vector3 = weapon_pose.origin if adapter.finger_use_weapon_joint_goals else (weapon_pose * driver.correction).origin
							var base_driver: Dictionary = drivers[ids[0]]
							var knuckle_goal := (space * adapter.target.get_bone_global_pose(base_driver.target)).origin
							baseline[ids[2]] = {"ids": ids, "goal": goal, "distance": p2.distance_to(goal), "len0": p0.distance_to(p1), "len1": p1.distance_to(p2), "p0": p0, "p1": p1, "p2": p2, "knuckle_goal": knuckle_goal}
					adapter.finger_knuckle_weight = 1.0
					adapter.sync_pose()
					for item in baseline.values():
						var ids: Array = item.ids
						var p0 := rig.get_bone_global_pose(ids[0]).origin
						var p1 := rig.get_bone_global_pose(ids[1]).origin
						var p2 := rig.get_bone_global_pose(ids[2]).origin
						var shift: Vector3 = p0 - item.p0
						expect(shift.length() <= adapter.finger_knuckle_max_offset + 0.00001, "knuckle shift exceeded bound")
						expect((p1 - item.p1).distance_to(shift) < 0.00001 and (p2 - item.p2).distance_to(shift) < 0.00001, "finger chain warped during translation")
						expect(p0.distance_to(item.knuckle_goal) <= item.p0.distance_to(item.knuckle_goal) + 0.00001, "knuckle moved away from target")
					adapter.finger_knuckle_weight = 0.0
					adapter.finger_contact_weight = 0.5
					adapter.sync_pose()
					for item in baseline.values():
						var ids: Array = item.ids
						var p0 := rig.get_bone_global_pose(ids[0]).origin
						var p1 := rig.get_bone_global_pose(ids[1]).origin
						var p2 := rig.get_bone_global_pose(ids[2]).origin
						var error := p2.distance_to(item.goal)
						before.append(item.distance * 1000.0); after.append(error * 1000.0)
						if error < item.distance - 0.000001: improved += 1
						if error > item.distance + 0.000001: worsened += 1
						expect(p0.is_finite() and p1.is_finite() and p2.is_finite(), "non-finite finger pose")
						expect(absf(p0.distance_to(p1) - item.len0) < 0.00001 and absf(p1.distance_to(p2) - item.len1) < 0.00001, "finger chain lengths changed")
			adapter.free(); source.free(); root.free()
	if before.is_empty(): expect(false, "no finger comparisons")
	else:
		before.sort(); after.sort()
		var p95 := int((before.size() - 1) * 0.95)
		print("CLEAN FINGER TARGETS: ", before.size(), " comparisons; improved=", improved, " worsened=", worsened, " baseline_p95_mm=", before[p95], " fit_p95_mm=", after[p95], " checks=", checks, " failures=", failures)
	get_tree().quit(1 if failures else 0)
