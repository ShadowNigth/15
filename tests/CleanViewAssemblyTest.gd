extends Node3D
## Transaction and source selection only; no visual/contact assertions.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(message)
func _ready() -> void: run.call_deferred()
func run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/clean_glove_materials.json"))
	for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
		for agent in ["5105", "5200", "5308", "5401", "5500", "5600", "5601"]:
			for option in [["5030", "amphibious_ft"], ["5033", "5033_10078"], ["", "classic"]]:
				var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
				add_child(root)
				var before: Array[MeshInstance3D] = []
				CleanViewAssembly.meshes(root, before)
				var original := []
				for mesh in before: original.append(mesh.mesh)
				var invalid := CleanViewAssembly.install(root, option[0], agent, "does_not_exist", catalog)
				expect(invalid == null, "invalid material did not fail")
				for i in before.size(): expect(before[i].mesh == original[i], "failure mutated target")
				var installed := CleanViewAssembly.install(root, option[0], agent, option[1], catalog)
				expect(installed != null, "install failed " + weapon + "/" + agent + "/" + option[1])
				if installed != null:
					expect(installed.adapter.sources.size() == (1 if option[1] == "classic" else 2), "missing source rig")
					for source in installed.adapter.sources:
						if not source.is_glove: continue
						expect(not source.swap_hands, "glove hands unexpectedly exchanged")
						for side in ["L", "R"]:
							var index: int = source.rig.find_bone("hand_" + side)
							var expected := CleanHandRetarget.target_bone(installed.adapter.target, CleanHandRetarget.target_name("hand_" + side))
							var found := false
							for driver in source.drivers:
								if driver.source == index and driver.target == expected: found = true
							expect(index >= 0 and expected >= 0 and found, "wrong-side wrist mapping " + side)
					expect(CleanViewAssembly.install(root, option[0], agent, option[1], catalog) == null, "repeated installation must fail closed")
					var all: Array[MeshInstance3D] = []
					CleanViewAssembly.meshes(root, all)
					var selected := 0
					for mesh in all:
						if mesh.has_meta("clean_source") and mesh.visible: selected += mesh.mesh.get_surface_count()
						if installed.is_ancestor_of(mesh) or mesh.mesh == null: continue
						for i in mesh.mesh.get_surface_count():
							var material := mesh.get_active_material(i)
							if material != null: expect(not String(material.resource_name).to_lower() in ["ct_arms.bmp", "ct_base_glove.bmp"], "legacy weapon hand remains")
					expect(selected >= 2, "missing visible glove or sleeve")
				root.free()
	print("CLEAN ASSEMBLY TEST: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
