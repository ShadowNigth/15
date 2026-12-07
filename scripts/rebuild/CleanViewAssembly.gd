class_name CleanViewAssembly
extends Node3D
## Experimental assembly; enabled in game and viewer only by explicit opt-in.
## It prepares both source parts before replacing any weapon hand surface.
var adapter: CleanHandRetarget
## True when the whole view is mirrored at presentation time.
var presentation_mirrored := false
# Reuse immutable filtered agent geometry for repeated weapon switches. This
# bounded cache retains the source resources to prevent instance-ID reuse.
const AGENT_MESH_CACHE_LIMIT := 24
static var _agent_mesh_cache: Dictionary = {}
static var _agent_mesh_cache_order: Array[String] = []

static func clear_agent_mesh_cache() -> void:
	_agent_mesh_cache.clear()
	_agent_mesh_cache_order.clear()

static func agent_cache_key(instance: MeshInstance3D, model_id: String, default_hands: bool) -> String:
	return "%s:%s:%s:%s:%s" % [instance.mesh.get_instance_id(), instance.skin.get_instance_id(), instance.name, model_id, str(default_hands)]

static func remember_agent_mesh(key: String, source_mesh: Mesh, source_skin: Skin, filtered: ArrayMesh) -> void:
	if _agent_mesh_cache.size() >= AGENT_MESH_CACHE_LIMIT:
		_agent_mesh_cache.erase(_agent_mesh_cache_order.pop_front())
	_agent_mesh_cache[key] = {"mesh": source_mesh, "skin": source_skin, "filtered": filtered}
	_agent_mesh_cache_order.append(key)

static func meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D: out.append(node)
	for child in node.get_children(): meshes(child, out)

static func find_rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var found := find_rig(child)
		if found: return found
	return null

func _process(_delta: float) -> void:
	if is_instance_valid(adapter): adapter.sync_pose()

func prepare(kind: String, model_id: String, finish: String, catalog: Dictionary, default_hands: bool = false) -> bool:
	var path := "res://assets/models/clean_arms/" + kind + "/" + model_id + ".glb"
	if not ResourceLoader.exists(path): return false
	var packed := load(path) as PackedScene
	if packed == null: return false
	var source := packed.instantiate() as Node3D
	add_child(source)
	var source_meshes: Array[MeshInstance3D] = []
	meshes(source, source_meshes)
	var rigs := {}
	var count := 0
	for instance in source_meshes:
		if instance.mesh == null or instance.skin == null: return false
		var key := agent_cache_key(instance, model_id, default_hands) if kind == "agent" else ""
		var filtered: ArrayMesh
		if kind == "agent" and _agent_mesh_cache.has(key):
			filtered = _agent_mesh_cache[key].filtered
			count += filtered.get_surface_count()
		else:
			filtered = ArrayMesh.new()
			for i in instance.mesh.get_surface_count():
				var arrays := CleanSurfaceSelection.select(instance, i, kind, model_id, default_hands)
				if arrays.is_empty(): continue
				var original := instance.mesh.surface_get_material(i) as BaseMaterial3D
				if original == null: return false
				var material := CleanGloveMaterials.create(original, finish, catalog) if kind == "glove" else original.duplicate() as BaseMaterial3D
				if material == null: return false
				filtered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				filtered.surface_set_material(filtered.get_surface_count() - 1, material)
				count += 1
			if kind == "agent": remember_agent_mesh(key, instance.mesh, instance.skin, filtered)
		if filtered.get_surface_count() == 0:
			instance.visible = false
			continue
		var rig := instance.get_node_or_null(instance.skeleton) as Skeleton3D
		if rig == null: return false
		rigs[rig] = true
		instance.mesh = filtered
		instance.layers = 4
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.set_meta("clean_source", true)
		instance.set_meta("clean_part", kind)
	if count == 0 or rigs.is_empty(): return false
	for rig in rigs:
		var is_glove := kind == "glove"
		# A presentation mirror reverses chirality. Choose the opposite source
		# hand before the mirror so the displayed hand has the intended side.
		var override := OS.get_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS")
		var swap := is_glove and (presentation_mirrored if override.is_empty() else override == "1")
		if not adapter.add_source(rig, swap, true, is_glove): return false
	return true

static func install_selection(root: Node3D, role: String, finish: String, agents: Dictionary, finishes: Dictionary, materials: Dictionary, presentation_mirrored: bool = false) -> CleanViewAssembly:
	var selection := CleanViewSelection.resolve(role, finish, agents, finishes)
	if selection.has("error"): return null
	return install(root, selection.glove_model, selection.agent_model, selection.finish, materials, presentation_mirrored)

static func install(root: Node3D, glove_model: String, agent_model: String, finish: String, catalog: Dictionary, presentation_mirrored: bool = false) -> CleanViewAssembly:
	if root == null or root.has_meta("clean_view_assembly"): return null
	var default_hands := finish == "classic" and glove_model.is_empty()
	if finish == "classic" and not default_hands: return null
	var rig := find_rig(root)
	if rig == null: return null
	var assembly := CleanViewAssembly.new()
	assembly.presentation_mirrored = presentation_mirrored
	assembly.name = "CleanViewAssembly"
	assembly.process_priority = 100
	root.add_child(assembly)
	assembly.adapter = CleanHandRetarget.new()
	assembly.add_child(assembly.adapter)
	assembly.adapter.target = rig
	# Explicit diagnostic opt-in; not a gameplay default or a visual approval.
	assembly.adapter.flip_glove_palm_back = OS.get_environment("CLEAN_EXPERIMENTAL_PALM_FLIP") == "1"
	if not assembly.prepare("agent", agent_model, finish, catalog, default_hands) or (not default_hands and not assembly.prepare("glove", glove_model, finish, catalog)):
		assembly.free()
		return null
	var old_meshes: Array[MeshInstance3D] = []
	meshes(root, old_meshes)
	var replacements := []
	var removed := 0
	for instance in old_meshes:
		if assembly.is_ancestor_of(instance) or instance.mesh == null: continue
		var filtered := ArrayMesh.new()
		var has_old := false
		for i in instance.mesh.get_surface_count():
			var material := instance.get_active_material(i)
			if material != null and String(material.resource_name).to_lower() in ["ct_arms.bmp", "ct_base_glove.bmp"]:
				has_old = true
				removed += 1
				continue
			filtered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, instance.mesh.surface_get_arrays(i))
			filtered.surface_set_material(filtered.get_surface_count() - 1, material)
		if has_old: replacements.append([instance, filtered])
	if removed == 0:
		assembly.free()
		return null
	for pair in replacements:
		var instance: MeshInstance3D = pair[0]
		for i in instance.mesh.get_surface_count(): instance.set_surface_override_material(i, null)
		instance.mesh = pair[1]
		instance.visible = instance.mesh.get_surface_count() > 0
	root.set_meta("clean_view_assembly", assembly)
	assembly.adapter.sync_pose()
	return assembly
