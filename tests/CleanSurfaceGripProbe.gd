extends RefCounted
## One-frame diagnostic only. Rotates finger joints toward the nearest weapon
## surface; no collision sign, anatomical limits, temporal stability, or
## production runtime guarantee. Never enabled in gameplay.
const SurfaceAudit = preload("res://tests/CleanWeaponSurfaceAudit.gd")

static func point_position(sample: Dictionary) -> Vector3:
	var mesh: MeshInstance3D = sample.mesh
	var rig: Skeleton3D = sample.rig
	var arrays: Array = sample.arrays
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := bones.size() / vertices.size()
	var result := Vector3.ZERO
	for j in stride:
		var index: int = sample.index * stride + j
		if weights[index] <= 0.00001: continue
		var bind := bones[index]
		var name := String(mesh.skin.get_bind_name(bind))
		var bone := rig.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(bind)
		if bone < 0: return Vector3(INF, INF, INF)
		var transform := rig.global_transform * rig.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind)
		result += (transform * vertices[sample.index]) * weights[index]
	return result

static func closest_surface(point: Vector3, triangles: Array, audit: Node) -> Vector3:
	var best := INF
	var nearest := Vector3(INF, INF, INF)
	for tri in triangles:
		var low: Vector3 = tri[3]; var high: Vector3 = tri[4]
		var box := Vector3(clampf(point.x, low.x, high.x), clampf(point.y, low.y, high.y), clampf(point.z, low.z, high.z))
		if point.distance_squared_to(box) >= best: continue
		var surface: Vector3 = audit.closest_triangle(point, tri[0], tri[1], tri[2])
		var d := point.distance_squared_to(surface)
		if d < best:
			best = d
			nearest = surface
	return nearest

static func apply(root: Node3D, assembly: CleanViewAssembly, weapon: String, guide_by_animation: bool = false, restrict_to_wrist_region: bool = false, display_left: Vector3 = Vector3.ZERO, curl_depth: float = 0.0, extra_joint_curl: float = 0.0, tip_surface_fit: bool = false) -> Dictionary:
	var audit := SurfaceAudit.new()
	var triangles: Array = audit.weapon_triangles(root)
	var samples: Array = audit.glove_samples(assembly)
	if triangles.is_empty() or samples.is_empty():
		audit.free()
		return {"error": "missing weapon triangles or weighted glove surface samples"}
	var changed := 0
	var before_sum := 0.0
	var after_sum := 0.0
	var count := 0
	for sample in samples:
		var rig: Skeleton3D = sample.rig
		var name: String = sample.name
		var source_side := "L" if name.ends_with("_L") else "R"
		var source_info := {}
		for source in assembly.adapter.sources:
			if source.rig == rig and source.is_glove: source_info = source; break
		if source_info.is_empty():
			continue
		var target_side := ("R" if source_side == "L" else "L") if source_info.swap_hands else source_side
		if weapon == "knife" and target_side != "R": continue
		var fields := name.split("_")
		if fields.size() != 4: continue
		var eligible := triangles
		if restrict_to_wrist_region:
			# Diagnostic local region only: triangles intersecting a sphere around
			# the animated target wrist. This is not a semantic grip mask.
			var wrist_id := CleanHandRetarget.target_bone(assembly.adapter.target, CleanHandRetarget.target_name("hand_" + source_side, source_info.swap_hands))
			if wrist_id < 0: continue
			var center := assembly.adapter.target.global_transform * assembly.adapter.target.get_bone_global_pose(wrist_id).origin
			eligible = []
			for tri in triangles:
				var lo: Vector3 = tri[3]; var hi: Vector3 = tri[4]
				var box := Vector3(clampf(center.x, lo.x, hi.x), clampf(center.y, lo.y, hi.y), clampf(center.z, lo.z, hi.z))
				if center.distance_squared_to(box) <= 0.09 * 0.09: eligible.append(tri)
			if eligible.is_empty(): continue
		var p0 := point_position(sample)
		var directional := weapon == "knife" and display_left.length_squared() > 0.5
		if directional and fields[1] == "thumb": continue
		var goal := closest_surface(p0, eligible, audit)
		if directional:
			# One-frame visual experiment: direct non-thumb fingertips toward
			# screen-left. Not a mesh-contact constraint or production pose.
			goal = p0 + display_left.normalized() * 0.09
			if curl_depth > 0.0:
				# Encourage fingertip to fold back toward its knuckle rather
				# than remain straight after moving screen-left. This is an
				# unsigned target and does not detect knife intersections.
				var knuckle := rig.find_bone("finger_%s_0_%s" % [fields[1], source_side])
				if knuckle < 0: continue
				var knuckle_pos := rig.global_transform * rig.get_bone_global_pose(knuckle).origin
				var toward_knuckle := knuckle_pos - p0
				if toward_knuckle.length_squared() > 0.00000001:
					goal += toward_knuckle.normalized() * minf(curl_depth, 0.05)
		elif guide_by_animation:
			# Select a stable surface near the existing weapon animation, rather
			# than jumping between arbitrary triangles as the finger moves.
			var target_id := CleanHandRetarget.target_bone(assembly.adapter.target, CleanHandRetarget.target_name(name, source_info.swap_hands))
			if target_id < 0: continue
			var target_point := assembly.adapter.target.global_transform * assembly.adapter.target.get_bone_global_pose(target_id).origin
			goal = closest_surface(target_point, eligible, audit)
		if not p0.is_finite() or not goal.is_finite():
			continue
		var before := p0.distance_to(goal)
		count += 1; before_sum += before
		# The point's unsigned nearest surface may be the wrong side or part.
		# Keep each joint rotation small; this does not prevent penetration.
		for iteration in 3:
			for segment in [1, 0]:
				var id := rig.find_bone("finger_%s_%s_%s" % [fields[1], segment, source_side])
				if id < 0: continue
				var point := point_position(sample)
				if not directional and not guide_by_animation and not restrict_to_wrist_region: goal = closest_surface(point, eligible, audit)
				if not goal.is_finite(): continue
				var pose := rig.get_bone_global_pose(id)
				var pivot := rig.global_transform * pose.origin
				var actual := point - pivot; var desired := goal - pivot
				if actual.length_squared() < 0.00000001 or desired.length_squared() < 0.00000001: continue
				var angle := actual.angle_to(desired)
				if angle < 0.00001: continue
				var turn := Quaternion(actual.normalized(), desired.normalized())
				turn = Quaternion.IDENTITY.slerp(turn, minf(1.0, deg_to_rad(12.0) / angle))
				var local_turn := rig.global_basis.inverse() * Basis(turn) * rig.global_basis
				# Parent global-pose overrides do not automatically move children
				# which also have overrides: rotate the full affected chain.
				for child_segment in range(segment, 3):
					var child := rig.find_bone("finger_%s_%s_%s" % [fields[1], child_segment, source_side])
					if child < 0: continue
					var child_pose := rig.get_bone_global_pose(child)
					child_pose.origin = pose.origin + local_turn * (child_pose.origin - pose.origin)
					child_pose.basis = local_turn * child_pose.basis
					rig.set_bone_global_pose_override(child, child_pose, 1.0, true)
				rig.force_update_all_bone_transforms()
				changed += 1
		if directional and extra_joint_curl > 0.0:
			# Diagnostic additional flexion on the middle joint, bringing the
			# distal segment back toward its knuckle. No collision guarantee.
			var first := rig.find_bone("finger_%s_0_%s" % [fields[1], source_side])
			var middle := rig.find_bone("finger_%s_1_%s" % [fields[1], source_side])
			var distal := rig.find_bone("finger_%s_2_%s" % [fields[1], source_side])
			if first >= 0 and middle >= 0 and distal >= 0:
				var a := rig.get_bone_global_pose(first).origin
				var b := rig.get_bone_global_pose(middle).origin
				var c := rig.get_bone_global_pose(distal).origin
				var forward := c - b
				var back := a - b
				if forward.length_squared() > 0.00000001 and back.length_squared() > 0.00000001:
					var angle := forward.angle_to(back)
					if angle > 0.00001:
						var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(forward.normalized(), back.normalized()), minf(1.0, deg_to_rad(clampf(extra_joint_curl, 0.0, 90.0)) / angle)))
						for child in [middle, distal]:
							var pose := rig.get_bone_global_pose(child)
							pose.origin = b + turn * (pose.origin - b)
							pose.basis = turn * pose.basis
							rig.set_bone_global_pose_override(child, pose, 1.0, true)
							rig.force_update_all_bone_transforms()
		if directional and tip_surface_fit:
			# After orienting left, try rotating each joint toward the nearest
			# surface, including the distal joint. Reject a step that increases
			# unsigned distance. Not a signed collision/penetration solver.
			for iteration in 4:
				for segment in [2, 1, 0]:
					var joint := rig.find_bone("finger_%s_%s_%s" % [fields[1], segment, source_side])
					if joint < 0: continue
					var point := point_position(sample)
					var surface := closest_surface(point, eligible, audit)
					if not surface.is_finite(): continue
					var joint_pose := rig.get_bone_global_pose(joint)
					var pivot := rig.global_transform * joint_pose.origin
					var actual := point - pivot
					var desired := surface - pivot
					if actual.length_squared() < 0.00000001 or desired.length_squared() < 0.00000001: continue
					var angle := actual.angle_to(desired)
					if angle < 0.00001: continue
					var q := Quaternion.IDENTITY.slerp(Quaternion(actual.normalized(), desired.normalized()), minf(1.0, deg_to_rad(8.0) / angle))
					var turn := rig.global_basis.inverse() * Basis(q) * rig.global_basis
					var old_poses := {}
					for child_segment in range(segment, 3):
						var child := rig.find_bone("finger_%s_%s_%s" % [fields[1], child_segment, source_side])
						if child < 0: continue
						var pose := rig.get_bone_global_pose(child)
						old_poses[child] = pose
						pose.origin = joint_pose.origin + turn * (pose.origin - joint_pose.origin)
						pose.basis = turn * pose.basis
						rig.set_bone_global_pose_override(child, pose, 1.0, true)
						rig.force_update_all_bone_transforms()
					if point_position(sample).distance_to(surface) > point.distance_to(surface) + 0.000001:
						for child in old_poses: rig.set_bone_global_pose_override(child, old_poses[child], 1.0, true)
						rig.force_update_all_bone_transforms()
		var final_point := point_position(sample)
		var final_goal := goal if directional or guide_by_animation or restrict_to_wrist_region else closest_surface(final_point, eligible, audit)
		after_sum += final_point.distance_to(final_goal)
	audit.free()
	return {"samples": count, "rotations": changed, "before_mm": before_sum * 1000.0, "after_mm": after_sum * 1000.0}

# Diagnostic only: bring the four sampled distal vertices toward regularly
# spaced targets along the existing index-to-little-finger direction. A single
# vertex per finger is not a mesh gap/contact or penetration measurement.
static func close_finger_spacing(assembly: CleanViewAssembly) -> Dictionary:
	var audit := SurfaceAudit.new()
	var samples: Array = audit.glove_samples(assembly)
	audit.free()
	var chosen := {}
	for sample in samples:
		var fields: PackedStringArray = String(sample.name).split("_")
		if fields.size() != 4 or fields[1] not in ["index", "middle", "ring", "pinky"]: continue
		var source_side := fields[3]
		for source in assembly.adapter.sources:
			if source.rig != sample.rig or not source.is_glove: continue
			var target_side := ("R" if source_side == "L" else "L") if source.swap_hands else source_side
			if target_side == "R": chosen[fields[1]] = sample
	var names := ["index", "middle", "ring", "pinky"]
	for name in names:
		if not chosen.has(name): return {"error": "missing finger sample " + name}
	var positions: Array[Vector3] = []
	var center := Vector3.ZERO
	for name in names:
		var p := point_position(chosen[name])
		if not p.is_finite(): return {"error": "invalid finger sample"}
		positions.append(p); center += p
	center /= 4.0
	var axis: Vector3 = positions[3] - positions[0]
	if axis.length_squared() < 0.00000001: return {"error": "degenerate finger axis"}
	axis = axis.normalized()
	var before := 0.0
	var after := 0.0
	var rotations := 0
	for i in 4:
		var sample: Dictionary = chosen[names[i]]
		var rig: Skeleton3D = sample.rig
		var side: String = String(sample.name).split("_")[3]
		# 14 mm is a provisional spacing between sample points, not a measured
		# finger width. It can still overlap geometry or miss the handle.
		var goal := center + axis * ((float(i) - 1.5) * 0.014)
		before += point_position(sample).distance_to(goal)
		for iteration in 5:
			for segment in [2, 1, 0]:
				var id := rig.find_bone("finger_%s_%d_%s" % [names[i], segment, side])
				if id < 0: continue
				var pose := rig.get_bone_global_pose(id)
				var pivot := rig.global_transform * pose.origin
				var actual := point_position(sample) - pivot
				var desired := goal - pivot
				if actual.length_squared() < 0.00000001 or desired.length_squared() < 0.00000001: continue
				var angle := actual.angle_to(desired)
				if angle < 0.00001: continue
				var q := Quaternion.IDENTITY.slerp(Quaternion(actual.normalized(), desired.normalized()), minf(1.0, deg_to_rad(6.0) / angle))
				var turn := rig.global_basis.inverse() * Basis(q) * rig.global_basis
				for child_segment in range(segment, 3):
					var child := rig.find_bone("finger_%s_%d_%s" % [names[i], child_segment, side])
					if child < 0: continue
					var child_pose := rig.get_bone_global_pose(child)
					child_pose.origin = pose.origin + turn * (child_pose.origin - pose.origin)
					child_pose.basis = turn * child_pose.basis
					rig.set_bone_global_pose_override(child, child_pose, 1.0, true)
					rig.force_update_all_bone_transforms()
				rotations += 1
		after += point_position(sample).distance_to(goal)
	return {"samples": 4, "rotations": rotations, "before_mm": before * 1000.0, "after_mm": after * 1000.0}
