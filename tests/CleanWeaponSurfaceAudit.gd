extends Node3D
## Diagnostic point-to-triangle distances, not a collision or grip acceptance test.
## Samples distal-influenced glove surface vertices against rendered weapon mesh.
var cases := 0
var samples := 0
var failures := 0
var distances := PackedFloat32Array()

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
func meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D: result.append(node)
	for child in node.get_children(): meshes(child, result)
func skin_vertices(mesh: MeshInstance3D, arrays: Array) -> PackedVector3Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if mesh.skin == null:
		var plain := PackedVector3Array()
		for v in verts: plain.append(mesh.global_transform * v)
		return plain
	var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if rig == null: return PackedVector3Array()
	var transforms: Array[Transform3D] = []
	for bind in mesh.skin.get_bind_count():
		var name := String(mesh.skin.get_bind_name(bind))
		var bone := rig.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(bind)
		if bone < 0: return PackedVector3Array()
		transforms.append(rig.global_transform * rig.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind))
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if verts.is_empty() or bones.is_empty(): return PackedVector3Array()
	var stride := bones.size() / verts.size()
	var output := PackedVector3Array()
	for i in verts.size():
		var position := Vector3.ZERO
		for j in stride:
			var index := i * stride + j
			if weights[index] > 0.00001: position += (transforms[bones[index]] * verts[i]) * weights[index]
		output.append(position)
	return output

# Closest point on a triangle, including vertices and edges.
func closest_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a; var ac := c - a; var ap := p - a
	var d1 := ab.dot(ap); var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0: return a
	var bp := p - b; var d3 := ab.dot(bp); var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3: return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0: return a + ab * (d1 / (d1 - d3))
	var cp := p - c; var d5 := ab.dot(cp); var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6: return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0: return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0: return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var sum := va + vb + vc
	if absf(sum) < 0.00000000001: return a
	return a + ab * (vb / sum) + ac * (vc / sum)

# Cosmetic geometry must never be mistaken for weapon triangles. Otherwise a
# distance probe can report a nearby sleeve or glove as "weapon contact".
static func is_weapon_mesh(mesh: MeshInstance3D) -> bool:
	if mesh == null or mesh.mesh == null or not mesh.visible: return false
	for marker in ["clean_source", "archi_glove", "archi_sleeve", "sport_gloves", "native_view_cosmetic"]:
		if mesh.has_meta(marker): return false
	return true

func weapon_triangles(root: Node) -> Array:
	var nodes: Array[MeshInstance3D] = []
	meshes(root, nodes)
	var out := []
	for mesh in nodes:
		if not is_weapon_mesh(mesh): continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material == null: continue
			var name := String(material.resource_name).to_lower()
			if name in ["ct_arms.bmp", "ct_base_glove.bmp"]: continue
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices := skin_vertices(mesh, arrays)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if vertices.is_empty() or indices.is_empty(): continue
			for i in range(0, indices.size() - 2, 3):
				var a: Vector3 = vertices[indices[i]]; var b: Vector3 = vertices[indices[i + 1]]; var c: Vector3 = vertices[indices[i + 2]]
				if (b - a).cross(c - a).length_squared() < 0.000000000001: continue
				var low := a.min(b).min(c); var high := a.max(b).max(c)
				out.append([a, b, c, low, high])
	return out

func glove_samples(root: Node) -> Array:
	var nodes: Array[MeshInstance3D] = []
	meshes(root, nodes)
	var candidates := {}
	for mesh in nodes:
		if mesh.mesh == null or mesh.skin == null: continue
		if root.name == "CleanViewAssembly" and (not mesh.has_meta("clean_source") or String(mesh.get_meta("clean_part", "")) != "glove"): continue
		if not mesh.visible: continue
		var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		if rig == null: continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material == null or not String(material.resource_name).begins_with("glove_"): continue
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices := skin_vertices(mesh, arrays)
			var original: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.size() != original.size() or original.is_empty(): continue
			var stride := bones.size() / original.size()
			for i in vertices.size():
				for j in stride:
					var offset := i * stride + j
					if weights[offset] < 0.65: continue
					var bind := bones[offset]
					var name := String(mesh.skin.get_bind_name(bind))
					if not name.begins_with("finger_") or not name.contains("_2_"): continue
					var id := rig.find_bone(name)
					if id < 0: continue
					var wrist_name := "hand_L" if name.ends_with("_L") else "hand_R"
					var wrist := rig.find_bone(wrist_name)
					if wrist < 0: continue
					var rest_distance := original[i].distance_squared_to(rig.get_bone_global_rest(wrist).origin)
					if not candidates.has(name) or rest_distance > candidates[name].score:
						candidates[name] = {"score": rest_distance, "point": vertices[i], "name": name, "mesh": mesh, "rig": rig, "arrays": arrays, "index": i}
	return candidates.values()

func nearest(point: Vector3, triangles: Array) -> float:
	var best := INF
	for tri in triangles:
		var lo: Vector3 = tri[3]; var hi: Vector3 = tri[4]
		var nearest_box := Vector3(clampf(point.x, lo.x, hi.x), clampf(point.y, lo.y, hi.y), clampf(point.z, lo.z, hi.z))
		if point.distance_squared_to(nearest_box) >= best: continue
		best = minf(best, point.distance_squared_to(closest_triangle(point, tri[0], tri[1], tri[2])))
	return sqrt(best)

func _ready() -> void: run.call_deferred()
func run() -> void:
	# Known points exercise face, edge, and vertex regions.
	var a := Vector3.ZERO; var b := Vector3.RIGHT; var c := Vector3.UP
	for item in [[Vector3(0.25, 0.25, 1.0), Vector3(0.25, 0.25, 0.0)], [Vector3(0.5, -1.0, 0.0), Vector3(0.5, 0.0, 0.0)], [Vector3(-1.0, -1.0, 0.0), a]]:
		if closest_triangle(item[0], a, b, c).distance_to(item[1]) > 0.00001:
			push_error("Closest-triangle geometry check failed")
			failures += 1
	for weapon in ["v_ak47", "v_knife"]:
		for model in ["5030", "5033"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			var original := (load("res://assets/models/clean_arms/glove/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root); add_child(original)
			var rig := find_rig(original); var adapter := CleanHandRetarget.new(); add_child(adapter)
			adapter.target = find_rig(root)
			var swap := OS.get_environment("CLEAN_AUDIT_SAME_HAND") != "1"
			if not adapter.add_source(rig, swap, true, true): failures += 1; continue
			var anim := find_player(root)
			for clip in ["idle", "inspect"]:
				if not anim.has_animation(clip): continue
				anim.play(clip); anim.pause(); anim.seek(anim.get_animation(clip).length * 0.5, true)
				adapter.finger_use_weapon_joint_goals = true
				adapter.finger_contact_weight = float(OS.get_environment("CLEAN_FINGER_CONTACT"))
				adapter.finger_knuckle_weight = float(OS.get_environment("CLEAN_FINGER_KNUCKLE"))
				adapter.sync_pose()
				var triangles := weapon_triangles(root)
				var points := glove_samples(original)
				if triangles.is_empty() or points.size() < 4:
					push_error("Insufficient mesh data " + weapon + "/" + model)
					failures += 1; continue
				var values := PackedFloat32Array()
				for point in points:
					# Knife is animated in target hand R; exclude the non-gripping
					# hand, which may intentionally be far away during inspect.
					var source_grip_side := "_L" if swap else "_R"
					if weapon == "v_knife" and not String(point.name).ends_with(source_grip_side): continue
					var dist := nearest(point.point, triangles)
					if not is_finite(dist): failures += 1; continue
					values.append(dist * 1000.0); distances.append(dist * 1000.0); samples += 1
					print("SURFACE SAMPLE: ", weapon, " ", model, " ", clip, " ", point.name, " distance_mm=", snappedf(dist * 1000.0, 0.1))
				if values.is_empty(): failures += 1; continue
				values.sort(); cases += 1
				print("SURFACE CASE: ", weapon, " ", model, " ", clip, " vertices=", values.size(), " triangles=", triangles.size(), " median_mm=", values[values.size() / 2], " max_mm=", values[values.size() - 1])
			adapter.free(); original.free(); root.free()
	if cases != 8 or samples < 32: failures += 1
	if not distances.is_empty():
		distances.sort()
		print("CLEAN WEAPON SURFACE AUDIT: ", cases, " cases; ", samples, " fingertip-surface samples; median_mm=", distances[distances.size() / 2], " p95_mm=", distances[int((distances.size() - 1) * 0.95)], " failures=", failures, "; distance only, not proof of grip or penetration")
	get_tree().quit(1 if failures else 0)
