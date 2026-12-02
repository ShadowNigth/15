class_name CleanSurfaceSelection
extends RefCounted
## Experimental first-person selection. Arrays and weights remain original.
## Leet's bare arm contains torso, so use only triangles whose three vertices
## have >50% arm weights; visual continuity is not yet established.
static func select(mesh: MeshInstance3D, surface: int, kind: String, model_id: String, include_default_hands: bool = false) -> Array:
	if mesh.mesh == null or mesh.skin == null: return []
	var material := mesh.mesh.surface_get_material(surface)
	if material == null: return []
	var name := String(material.resource_name).to_lower()
	var mesh_name := String(mesh.name)
	if kind == "glove":
		return mesh.mesh.surface_get_arrays(surface) if name.begins_with("glove_") else []
	if kind != "agent": return []
	if model_id != "5105":
		return mesh.mesh.surface_get_arrays(surface) if mesh_name.begins_with("agent_sleeves_") or (include_default_hands and mesh_name.begins_with("agent_hands_")) else []
	if not mesh_name.begins_with("agent_hands_"): return []
	if include_default_hands and name.begins_with("glove_"): return mesh.mesh.surface_get_arrays(surface)
	if not name.begins_with("bare_arm_"): return []
	var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if rig == null: return []
	var arrays := mesh.mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if verts.is_empty() or joints.size() != weights.size() or joints.size() % verts.size() != 0 or index.size() % 3 != 0: return []
	var stride := joints.size() / verts.size()
	var arm_weight := PackedFloat32Array()
	arm_weight.resize(verts.size())
	for v in verts.size():
		for slot in stride:
			var offset := v * stride + slot
			if weights[offset] <= 0.00001: continue
			var bind := joints[offset]
			if bind < 0 or bind >= mesh.skin.get_bind_count(): return []
			var bone_name := String(mesh.skin.get_bind_name(bind))
			if bone_name.is_empty():
				var bone := mesh.skin.get_bind_bone(bind)
				if bone < 0 or bone >= rig.get_bone_count(): return []
				bone_name = String(rig.get_bone_name(bone))
			if bone_name.begins_with("arm_") or (include_default_hands and (bone_name.begins_with("hand_") or bone_name.begins_with("finger_") or bone_name.begins_with("attachHand_"))):
				arm_weight[v] += weights[offset]
	var kept := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var a := index[i]; var b := index[i + 1]; var c := index[i + 2]
		if min(a, b, c) < 0 or max(a, b, c) >= verts.size(): return []
		if minf(arm_weight[a], minf(arm_weight[b], arm_weight[c])) > 0.5:
			kept.append_array(PackedInt32Array([a, b, c]))
	if kept.is_empty(): return []
	arrays[Mesh.ARRAY_INDEX] = kept
	return arrays
