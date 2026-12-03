extends Node3D
## Experimental CPU skinning diagnostic, not a visual/contact test.
var failures := 0
var cases := 0
var worst_p99 := 0.0
var worst_mm := 0.0
var worst_case := {}

func find_animation(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for child in n.get_children():
		var result := find_animation(child)
		if result: return result
	return null

func cpu_skin(arrays: Array, skin: Skin, rig: Skeleton3D) -> PackedVector3Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := bones.size() / vertices.size()
	var transforms: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var name := String(skin.get_bind_name(bind))
		var bone := rig.find_bone(name) if not name.is_empty() else skin.get_bind_bone(bind)
		transforms.append(rig.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
	var result := PackedVector3Array()
	result.resize(vertices.size())
	for i in vertices.size():
		var v := Vector3.ZERO
		for j in count:
			var k := i * count + j
			if weights[k] > 0.00001: v += (transforms[bones[k]] * vertices[i]) * weights[k]
		result[i] = v
	return result

func measure(source: PackedVector3Array, posed: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var ratios := PackedFloat32Array()
	var max_elongation := 0.0
	for triangle in range(0, indices.size(), 3):
		for edge in 3:
			var a := indices[triangle + edge]
			var b := indices[triangle + (edge + 1) % 3]
			var original := source[a].distance_to(source[b])
			if original < 0.001: continue
			var current := posed[a].distance_to(posed[b])
			ratios.append(current / original)
			max_elongation = maxf(max_elongation, current - original)
	ratios.sort()
	return [ratios[mini(ratios.size() - 1, int(float(ratios.size() - 1) * 0.99))], max_elongation * 1000.0]

func all_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D: out.append(n)
	for child in n.get_children(): all_meshes(child, out)

func _ready() -> void: run.call_deferred()
func run() -> void:
	for model in ["5030", "5033"]:
		for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root)
			var source := (load("res://assets/models/clean_arms/glove/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(source)
			var adapter := CleanHandRetarget.new()
			add_child(adapter)
			adapter.target = find_rig(root)
			adapter.finger_base_relaxation = float(OS.get_environment("CLEAN_FINGER_RELAX"))
			adapter.finger_contact_weight = float(OS.get_environment("CLEAN_FINGER_CONTACT"))
			adapter.finger_use_weapon_joint_goals = OS.get_environment("CLEAN_WEAPON_JOINT_GOALS") == "1"
			adapter.finger_direction_weight = float(OS.get_environment("CLEAN_FINGER_DIRECTION"))
			adapter.finger_knuckle_weight = float(OS.get_environment("CLEAN_FINGER_KNUCKLE"))
			var rig := find_rig(source)
			var swap := OS.get_environment("CLEAN_AUDIT_SAME_HAND") != "1"
			if not adapter.add_source(rig, swap, true, true):
				failures += 1
				adapter.free(); source.free(); root.free(); continue
			var list: Array[MeshInstance3D] = []
			all_meshes(source, list)
			var player := find_animation(root)
			if player == null:
				failures += 1
				adapter.free(); source.free(); root.free(); continue
			for clip in ["idle", "inspect", "reload"]:
				if not player.has_animation(clip): continue
				for phase in [0.0, 0.25, 0.5, 0.75, 0.95]:
					player.play(clip); player.pause()
					player.seek(player.get_animation(clip).length * phase, true)
					adapter.sync_pose()
					for mesh in list:
						for surface in mesh.mesh.get_surface_count():
							var mat := mesh.mesh.surface_get_material(surface)
							if mat == null or not String(mat.resource_name).begins_with("glove_"): continue
							var arrays := mesh.mesh.surface_get_arrays(surface)
							var posed := cpu_skin(arrays, mesh.skin, rig)
							var values := measure(arrays[Mesh.ARRAY_VERTEX], posed, arrays[Mesh.ARRAY_INDEX])
							cases += 1
							worst_p99 = maxf(worst_p99, values[0])
							if values[1] > worst_mm:
								worst_case = identify_edge(arrays, posed, mesh.skin)
								worst_case["case"] = [model, weapon, clip, phase, String(mat.resource_name)]
							worst_mm = maxf(worst_mm, values[1])
							if not is_finite(values[0]) or not is_finite(values[1]): failures += 1
			adapter.free(); source.free(); root.free()
	if cases != 220: failures += 1
	print("CLEAN WORST EDGE: ", worst_case)
	print("CLEAN DEFORMATION AUDIT: ", cases, " cases, ", failures, " errors; worst p99=", worst_p99, " max_mm=", worst_mm, " finger_relax=", OS.get_environment("CLEAN_FINGER_RELAX"), " contact_fit=", OS.get_environment("CLEAN_FINGER_CONTACT"))
	get_tree().quit(1 if failures else 0)

func find_rig(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for child in n.get_children():
		var result := find_rig(child)
		if result: return result
	return null

func identify_edge(arrays: Array, posed: PackedVector3Array, skin: Skin) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := bones.size() / vertices.size()
	var worst := -INF
	var ids := Vector2i(-1, -1)
	for i in range(0, indices.size(), 3):
		for e in 3:
			var a := indices[i + e]; var b := indices[i + (e + 1) % 3]
			var rest := vertices[a].distance_to(vertices[b])
			if rest < 0.001: continue
			var stretch := posed[a].distance_to(posed[b]) - rest
			if stretch > worst: worst = stretch; ids = Vector2i(a, b)
	var influences := []
	for vertex in [ids.x, ids.y]:
		var item := []
		for slot in stride:
			var offset: int = int(vertex) * stride + slot
			if weights[offset] > 0.00001:
				item.append([String(skin.get_bind_name(bones[offset])), weights[offset]])
		influences.append(item)
	return {"vertices": ids, "influences": influences, "stretch_mm": worst * 1000.0}
