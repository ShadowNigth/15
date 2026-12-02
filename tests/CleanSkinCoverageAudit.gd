extends Node3D
## Checks selected geometry and driven weighted bones, not visual continuity.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20: push_error(message)
func rigs(node: Node, out: Array[Skeleton3D]) -> void:
	if node is Skeleton3D: out.append(node)
	for child in node.get_children(): rigs(child, out)
func meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D: out.append(node)
	for child in node.get_children(): meshes(child, out)
func _ready() -> void: run.call_deferred()
func run() -> void:
	var default_hands := OS.get_environment("CLEAN_DEFAULT_HANDS") == "1"
	for model in ["glove/5030", "glove/5033", "agent/5105", "agent/5200", "agent/5308", "agent/5401", "agent/5500", "agent/5600", "agent/5601"]:
		for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root)
			var target_rigs: Array[Skeleton3D] = []
			rigs(root, target_rigs)
			var source := (load("res://assets/models/clean_arms/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(source)
			var source_rigs: Array[Skeleton3D] = []
			rigs(source, source_rigs)
			var adapter := CleanHandRetarget.new()
			add_child(adapter)
			adapter.target = target_rigs[0]
			var glove: bool = String(model).begins_with("glove/")
			expect(adapter.add_source(source_rigs[0], glove), "calibration " + model + "/" + weapon)
			if adapter.sources.is_empty(): adapter.free(); source.free(); root.free(); continue
			var driven := {}
			for driver in adapter.sources[0].drivers: driven[int(driver.source)] = true
			var nodes: Array[MeshInstance3D] = []
			meshes(source, nodes)
			var selected := 0
			for instance in nodes:
				for surface in instance.mesh.get_surface_count():
					var arrays := CleanSurfaceSelection.select(instance, surface, "glove" if glove else "agent", String(model).get_file(), default_hands and not glove)
					if arrays.is_empty(): continue
					selected += 1
					var original := instance.mesh.surface_get_arrays(surface)
					for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
						expect(arrays[slot] == original[slot], "source attributes changed")
					var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
					var old_indices: PackedInt32Array = original[Mesh.ARRAY_INDEX]
					if model == "agent/5105" and String(instance.mesh.surface_get_material(surface).resource_name).begins_with("bare_arm_"):
						var cursor := 0
						for i in range(0, old_indices.size(), 3):
							if cursor + 2 < indices.size() and indices[cursor] == old_indices[i] and indices[cursor + 1] == old_indices[i + 1] and indices[cursor + 2] == old_indices[i + 2]: cursor += 3
						expect(cursor == indices.size() and (default_hands or indices.size() < old_indices.size()), "invalid selected triangle sequence")
					else: expect(indices == old_indices, "changed original triangles")
					var used := {}
					for index in indices: used[index] = true
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
					var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
					var stride := bones.size() / vertices.size()
					var rig := instance.get_node(instance.skeleton) as Skeleton3D
					for vertex in used:
						for slot in stride:
							var offset: int = int(vertex) * stride + slot
							if weights[offset] <= 0.00001: continue
							var bind := bones[offset]
							var bone_name := String(instance.skin.get_bind_name(bind))
							var bone := rig.find_bone(bone_name) if not bone_name.is_empty() else instance.skin.get_bind_bone(bind)
							expect(driven.has(bone), "unmapped weighted bone " + model + "/" + weapon + "/" + bone_name)
			expect(selected >= (2 if glove or default_hands else 1), "missing selected geometry " + model)
			adapter.free(); source.free(); root.free()
	print("CLEAN SKIN COVERAGE: ", checks, " checks; ", failures, " failures; default_hands=", default_hands)
	get_tree().quit(1 if failures else 0)
