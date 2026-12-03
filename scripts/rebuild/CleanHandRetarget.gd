class_name CleanHandRetarget
extends Node3D
## Experimental retargeter from original rests; not integrated into gameplay.
var target: Skeleton3D
var sources: Array[Dictionary] = []
## Optional research parameter; default retains original animation mapping.
var finger_base_relaxation := 0.0
## Separate experimental CCD fit. Disabled unless explicitly set by a test.
var finger_contact_weight := 0.0
## Diagnostic only: fit joints directly to the weapon rig rather than to the
## source-rest-corrected trajectories. The latter preserve an open source rest.
var finger_use_weapon_joint_goals := false
## Diagnostic direction matching; disabled in the runtime by default.
var finger_direction_weight := 0.0
## Experimental bounded knuckle placement. Zero leaves the approved mapping
## untouched; positive values can stretch the palm and require visual review.
var finger_knuckle_weight := 0.0
var finger_knuckle_max_offset := 0.008
## Diagnostic half-turn about the hand's longitudinal axis. Off by default;
## changing this requires rebuilding the source calibration.
var flip_glove_palm_back := false

static func target_name(source_name: String, swap_hands: bool = false) -> String:
	var side := "L" if source_name.ends_with("_L") or source_name.contains("_L_") else ("R" if source_name.ends_with("_R") or source_name.contains("_R_") else "")
	if side.is_empty(): return ""
	if swap_hands: side = "R" if side == "L" else "L"
	var part := ""
	if source_name.begins_with("hand_") or source_name.begins_with("attachHand_"):
		part = "Hand"
	elif source_name.begins_with("arm_lower_"):
		part = "Forearm"
	elif source_name.begins_with("arm_upper_") or source_name.begins_with("clavicle_"):
		part = "UpperArm"
	elif source_name.begins_with("finger_"):
		var fields := source_name.split("_")
		if fields.size() < 4: return ""
		var fingers := ["thumb", "index", "middle", "ring", "pinky"]
		var index := fingers.find(fields[1])
		if index < 0: return ""
		if fields[2] == "meta": return "v_weapon.Bip01_" + side + "_Hand"
		if not fields[2].is_valid_int(): return ""
		var segment := int(fields[2])
		if segment < 0 or segment > 2: return ""
		part = "Finger" + str(index) + (str(segment) if segment > 0 else "")
	if part.is_empty(): return ""
	return "v_weapon.Bip01_" + side + "_" + part

static func target_bone(rig: Skeleton3D, name: String) -> int:
	var index := rig.find_bone(name)
	return index if index >= 0 else rig.find_bone(name.replace(".", "_"))

static func hand_frame(rig: Skeleton3D, source: bool, side: String) -> Transform3D:
	var names := ["hand_" + side, "finger_middle_0_" + side, "finger_index_0_" + side, "finger_pinky_0_" + side]
	var positions: Array[Vector3] = []
	for name in names:
		var bone := rig.find_bone(name) if source else target_bone(rig, target_name(name))
		if bone < 0: return Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
		positions.append(rig.get_bone_global_rest(bone).origin)
	var y := (positions[1] - positions[0]).normalized()
	var x := positions[2] - positions[3]
	x = (x - y * x.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), positions[0])

func add_source(rig: Skeleton3D, swap_hands: bool = false, stabilize_cuff: bool = true, glove_without_swap: bool = false) -> bool:
	if not is_instance_valid(target) or not is_instance_valid(rig): return false
	var is_glove := (swap_hands or glove_without_swap) and stabilize_cuff
	var calibration := {}
	for side in ["L", "R"]:
		var target_side: String = ("R" if side == "L" else "L") if swap_hands else side
		var src := hand_frame(rig, true, side)
		var dst := hand_frame(target, false, target_side)
		if absf(src.basis.determinant()) < 0.001 or absf(dst.basis.determinant()) < 0.001: return false
		var src_middle := rig.find_bone("finger_middle_0_" + side)
		var dst_middle := target_bone(target, target_name("finger_middle_0_" + target_side))
		var src_span := rig.get_bone_global_rest(src_middle).origin.distance_to(src.origin)
		var dst_span := target.get_bone_global_rest(dst_middle).origin.distance_to(dst.origin)
		if src_span < 0.0001 or dst_span < 0.0001: return false
		var scale := dst_span / src_span
		var half_turn := Basis(Vector3.UP, PI) if is_glove and flip_glove_palm_back else Basis.IDENTITY
		calibration[side] = dst * Transform3D(half_turn.scaled(Vector3.ONE * scale), Vector3.ZERO) * src.affine_inverse()
	var drivers: Array[Dictionary] = []
	for i in rig.get_bone_count():
		var name := String(rig.get_bone_name(i))
		var to_name := target_name(name, swap_hands)
		if to_name.is_empty(): continue
		var target_index := target_bone(target, to_name)
		var side := "L" if name.ends_with("_L") or name.contains("_L_") else "R"
		if target_index < 0 and (name.begins_with("arm_upper_") or name.begins_with("clavicle_")):
			target_index = target_bone(target, target_name("arm_lower_" + side, swap_hands))
		if target_index < 0: continue
		var source_rest := rig.get_bone_global_rest(i)
		var correction: Transform3D = target.get_bone_global_rest(target_index).affine_inverse() * calibration[side] * source_rest
		drivers.append({"source": i, "target": target_index, "correction": correction})
	if drivers.is_empty(): return false
	sources.append({"rig": rig, "drivers": drivers, "calibration": calibration, "is_glove": is_glove, "swap_hands": swap_hands})
	return true

func sync_pose() -> void:
	if not is_instance_valid(target): return
	target.force_update_all_bone_transforms()
	for source in sources:
		var rig: Skeleton3D = source.rig
		var space := rig.global_transform.affine_inverse() * target.global_transform
		var posed := {}
		var animated_goals := {}
		for driver in source.drivers:
			var result: Transform3D = space * target.get_bone_global_pose(driver.target) * driver.correction
			animated_goals[driver.source] = (space * target.get_bone_global_pose(driver.target)).origin if finger_use_weapon_joint_goals else result.origin
			var name := String(rig.get_bone_name(driver.source))
			if name.begins_with("finger_"):
				var parent := rig.get_bone_parent(driver.source)
				if posed.has(parent):
					var parent_pose: Transform3D = posed[parent]
					var parent_rest := rig.get_bone_global_rest(parent)
					var bone_rest := rig.get_bone_global_rest(driver.source)
					if source.is_glove and name.contains("_0_") and finger_base_relaxation > 0.0:
						var relaxed: Transform3D = parent_pose * parent_rest.affine_inverse() * bone_rest
						result = result.interpolate_with(relaxed, clampf(finger_base_relaxation, 0.0, 1.0))
					result.origin = parent_pose * (parent_rest.affine_inverse() * bone_rest.origin)
			posed[driver.source] = result
		if source.is_glove:
			if finger_knuckle_weight > 0.0:
				_fit_knuckle_positions(rig, posed, space, source.swap_hands)
			if finger_direction_weight > 0.0:
				_fit_finger_directions(rig, posed, space, clampf(finger_direction_weight, 0.0, 1.0), source.swap_hands)
			if finger_contact_weight > 0.0:
				_fit_finger_targets(rig, posed, animated_goals, clampf(finger_contact_weight, 0.0, 1.0))
			for side in ["L", "R"]:
				var hand := rig.find_bone("hand_" + side)
				if not posed.has(hand): continue
				var wrist: Transform3D = posed[hand]
				var inverse_rest := rig.get_bone_global_rest(hand).affine_inverse()
				for bone in posed:
					if String(rig.get_bone_name(bone)).begins_with("arm_lower_" + side):
						posed[bone] = wrist * inverse_rest * rig.get_bone_global_rest(bone)
		for bone in posed:
			rig.set_bone_global_pose_override(bone, posed[bone], 1.0, true)
		rig.force_update_all_bone_transforms()

func _fit_finger_targets(rig: Skeleton3D, poses: Dictionary, goals: Dictionary, strength: float) -> void:
	# Two joint-coordinate descent passes move the original finger joints toward
	# the existing clip's bone trajectories. Only rigid bone rotations change;
	# no reflection, mesh edits, reweighting, or old rig tables are involved.
	# This is a research option, not an assertion of weapon-surface contact.
	for side in ["L", "R"]:
		for finger in ["thumb", "index", "middle", "ring", "pinky"]:
			var a := rig.find_bone("finger_" + finger + "_0_" + side)
			var b := rig.find_bone("finger_" + finger + "_1_" + side)
			var c := rig.find_bone("finger_" + finger + "_2_" + side)
			if not poses.has(a) or not poses.has(b) or not poses.has(c) or not goals.has(c): continue
			var p0: Transform3D = poses[a]
			var p1: Transform3D = poses[b]
			var p2: Transform3D = poses[c]
			var goal: Vector3 = goals[c]
			for iteration in 2:
				for joint in [1, 0]:
					var pivot: Vector3 = p1.origin if joint == 1 else p0.origin
					var actual := p2.origin - pivot
					var desired := goal - pivot
					if actual.length_squared() < 0.00000001 or desired.length_squared() < 0.00000001: continue
					var rotation := Quaternion(actual.normalized(), desired.normalized())
					rotation = Quaternion.IDENTITY.slerp(rotation, strength)
					var turn := Basis(rotation)
					if joint == 0:
						p0.basis = turn * p0.basis
						p1.origin = pivot + turn * (p1.origin - pivot)
						p1.basis = turn * p1.basis
					else:
						p1.basis = turn * p1.basis
					p2.origin = pivot + turn * (p2.origin - pivot)
					p2.basis = turn * p2.basis
			poses[a] = p0
			poses[b] = p1
			poses[c] = p2

func _fit_finger_directions(rig: Skeleton3D, poses: Dictionary, space: Transform3D, strength: float, swap_hands: bool) -> void:
	# Match segment directions, not joint positions: each chain retains its
	# original lengths and source knuckle locations. No reflection is applied.
	for side in ["L", "R"]:
		for finger in ["thumb", "index", "middle", "ring", "pinky"]:
			var ids: Array[int] = []
			var target_ids: Array[int] = []
			for segment in 3:
				var name := "finger_%s_%s_%s" % [finger, segment, side]
				ids.append(rig.find_bone(name))
				target_ids.append(target_bone(target, target_name(name, swap_hands)))
			if ids.any(func(i): return i < 0 or not poses.has(i)) or target_ids.any(func(i): return i < 0): continue
			var chain: Array[Transform3D] = [poses[ids[0]], poses[ids[1]], poses[ids[2]]]
			# Remember the initial distal direction: rotating the proximal
			# segment can otherwise make the distal fit worse than baseline.
			var distal_initial: Vector3 = chain[2].origin - chain[1].origin
			for segment in 2:
				var pivot: Vector3 = chain[segment].origin
				var actual: Vector3 = chain[segment + 1].origin - pivot
				var from := (space * target.get_bone_global_pose(target_ids[segment])).origin
				var to := (space * target.get_bone_global_pose(target_ids[segment + 1])).origin
				var desired := to - from
				if actual.length_squared() < 0.00000001 or desired.length_squared() < 0.00000001: continue
				var effective_strength := strength
				if segment == 1 and distal_initial.length_squared() > 0.00000001:
					var angle := actual.angle_to(desired)
					var initial_angle := distal_initial.angle_to(desired)
					if angle > 0.000001:
						effective_strength = maxf(strength, clampf(1.0 - initial_angle / angle + 0.00001, 0.0, 1.0))
				var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(actual.normalized(), desired.normalized()), effective_strength))
				for j in range(segment, 3):
					chain[j].origin = pivot + turn * (chain[j].origin - pivot)
					chain[j].basis = turn * chain[j].basis
			for segment in 3: poses[ids[segment]] = chain[segment]

func _fit_knuckle_positions(rig: Skeleton3D, poses: Dictionary, space: Transform3D, swap_hands: bool) -> void:
	# Move each entire finger chain by a bounded offset toward the animated
	# weapon knuckle before applying joint rotations. Segment lengths are
	# preserved; the palm mesh may stretch, so this is diagnostic only.
	var weight := clampf(finger_knuckle_weight, 0.0, 1.0)
	for side in ["L", "R"]:
		for finger in ["thumb", "index", "middle", "ring", "pinky"]:
			var ids: Array[int] = []
			for segment in 3: ids.append(rig.find_bone("finger_%s_%s_%s" % [finger, segment, side]))
			if ids.any(func(i): return i < 0 or not poses.has(i)): continue
			var target_id := target_bone(target, target_name("finger_%s_0_%s" % [finger, side], swap_hands))
			if target_id < 0: continue
			var desired: Vector3 = (space * target.get_bone_global_pose(target_id)).origin
			var base: Transform3D = poses[ids[0]]
			var offset := (desired - base.origin).limit_length(maxf(finger_knuckle_max_offset, 0.0)) * weight
			for id in ids:
				var joint: Transform3D = poses[id]
				joint.origin += offset
				poses[id] = joint
