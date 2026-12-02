extends Node3D
## Exercises actual source maps and selection resolver. Does not prove visuals.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(message)
func read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
func _ready() -> void: run.call_deferred()
func run() -> void:
	var agents := read_json("res://data/clean_view_agents.json")
	var finishes := read_json("res://data/clean_glove_finishes.json")
	var materials := read_json("res://data/clean_glove_materials.json")
	for option in finishes.finishes:
		for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root)
			var invalid := CleanViewAssembly.install_selection(root, "unknown", option.id, agents, finishes, materials)
			expect(invalid == null and not root.has_meta("clean_view_assembly"), "invalid role changed root")
			var installed := CleanViewAssembly.install_selection(root, "sas", option.id, agents, finishes, materials)
			expect(installed != null, "install failed: " + option.id + "/" + weapon)
			if installed:
				var nodes: Array[MeshInstance3D] = []
				CleanViewAssembly.meshes(installed, nodes)
				var gloves := 0
				for mesh in nodes:
					if not mesh.visible or mesh.mesh == null: continue
					for surface in mesh.mesh.get_surface_count():
						var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
						if material == null or not String(material.resource_name).begins_with("glove_"): continue
						gloves += 1
						var expected: Dictionary = materials.finishes[option.id].get(material.resource_name, {})
						expect(not expected.is_empty(), "unexpected glove material")
						if not expected.is_empty():
							expect(material.albedo_texture != null and material.albedo_texture.resource_path == expected.albedo.path, "incorrect albedo")
							expect(material.normal_texture != null and material.normal_texture.resource_path == expected.normal.path, "incorrect normal")
							expect(material.roughness_texture != null and material.roughness_texture.resource_path == expected.orm.path, "incorrect orm")
				expect(gloves == 2, "expected both glove materials")
			root.free()
	print("CLEAN ALL FINISHES ASSEMBLY: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
