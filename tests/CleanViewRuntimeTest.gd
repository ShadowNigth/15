extends Node3D
## Exercise the opt-in bridge in isolation; no visual claims.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20: push_error(message)
func _ready() -> void: run.call_deferred()
func run() -> void:
	var previous := OS.get_environment(CleanViewRuntime.ENVIRONMENT_FLAG)
	var archi_previous := OS.get_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	GameData.selected = {}
	expect(not CleanViewRuntime.enabled(), "empty glove should not enable automatic sport assembly")
	GameData.selected = {"textures": {"sport_glove_l_0": "test"}}
	expect(CleanViewRuntime.enabled(), "Sport glove should enable automatic assembly")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	expect(not CleanViewRuntime.enabled(), "explicit Archi opt-out should disable automatic assembly")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", archi_previous)
	for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
		for finish in ["classic", "amphibious_ft", "5033_10078"]:
			var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
			add_child(root)
			var initial: Array[MeshInstance3D] = []
			CleanViewAssembly.meshes(root, initial)
			var old := []
			for mesh in initial: old.append(mesh.mesh)
			OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "0")
			expect(not CleanViewRuntime.install(root, "sas", finish), "disabled must not install")
			OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
			expect(not CleanViewRuntime.install(root, "unknown_role", finish), "unknown role must fail")
			expect(not CleanViewRuntime.install(root, "sas", "missing_finish"), "unknown finish must fail")
			for i in initial.size(): expect(initial[i].mesh == old[i], "failure mutated weapon")
			expect(CleanViewRuntime.install(root, "sas", finish), "enabled install failed " + weapon + "/" + finish)
			expect(root.has_meta("clean_view_assembly"), "missing runtime marker")
			expect(not CleanViewRuntime.install(root, "sas", finish), "repeated install must fail")
			var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
			if assembly:
				var sources := 0
				var meshes: Array[MeshInstance3D] = []
				CleanViewAssembly.meshes(assembly, meshes)
				for mesh in meshes:
					if mesh.has_meta("clean_source") and mesh.visible:
						sources += 1
						expect(mesh.layers == 4 and mesh.get_meta("clean_part", "") in ["agent", "glove"], "invalid source metadata")
				expect(sources > 0, "missing source mesh")
			root.free()
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, previous)
	print("CLEAN RUNTIME BRIDGE: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
