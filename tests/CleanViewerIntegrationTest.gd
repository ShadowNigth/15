extends Node
## Real MainMenu viewer wiring in reduced headless project; no rendering claim.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _ready() -> void: run.call_deferred()
func run() -> void:
	var previous := OS.get_environment(CleanViewRuntime.ENVIRONMENT_FLAG)
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	var menu := (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate() as MainMenu
	add_child(menu)
	for agent in ["sas", "leet"]:
		GameData.view_agent_class = agent
		GameData.view_agent_team = "T" if agent == "leet" else "CT"
		for finish in ["classic", "amphibious_ft", "5033_10078"]:
			expect(GameData.select_glove(finish), "finish not selectable")
			menu._load_viewer_gloves()
			expect(menu._viewer_pivot.get_child_count() == 1, "viewer did not load")
			if menu._viewer_pivot.get_child_count() != 1: continue
			var root := menu._viewer_pivot.get_child(0) as Node3D
			expect(root.has_meta("clean_view_assembly"), "clean viewer did not install")
			var assembly := root.get_meta("clean_view_assembly", null) as CleanViewAssembly
			if assembly == null: continue
			expect(assembly.adapter.sources.size() == (1 if finish == "classic" else 2), "wrong viewer sources")
			var nodes: Array[MeshInstance3D] = []
			CleanViewAssembly.meshes(root, nodes)
			var selected := 0
			for mesh in nodes:
				if not mesh.visible or mesh.mesh == null: continue
				expect(mesh.has_meta("clean_source"), "viewer leaked weapon mesh")
				if not mesh.has_meta("clean_source"): continue
				var part := String(mesh.get_meta("clean_part", ""))
				expect(part == "glove" or (finish == "classic" and part == "agent" and String(mesh.name).begins_with("agent_hands_")), "viewer leaked sleeve")
				for i in mesh.mesh.get_surface_count():
					var mat := mesh.get_active_material(i)
					expect(mat != null, "viewer missing material")
					selected += 1
			expect(selected >= 2, "viewer missing hand surfaces")
			menu._inspect_gloves()
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "1")
	GameData.select_glove("amphibious_ft")
	menu._load_viewer_gloves()
	var archi_root := menu._viewer_pivot.get_child(0) as Node3D
	expect(archi_root.has_meta("archi_gloves_experimental"), "Archi viewer did not install")
	var visible_archi := 0
	for mesh in SportGloves._find_meshes(archi_root):
		if not mesh.visible: continue
		expect(mesh.has_meta("archi_glove"), "Archi viewer leaked non-glove geometry")
		if mesh.has_meta("archi_glove"): visible_archi += 1
	expect(visible_archi > 0, "Archi viewer missing visible gloves")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	GameData.view_agent_class = "sas"
	GameData.view_agent_team = "CT"
	GameData.select_glove("classic")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "0")
	menu._load_viewer_gloves()
	var legacy := menu._viewer_pivot.get_child(0) as Node3D
	expect(not legacy.has_meta("clean_view_assembly") and legacy.has_meta("native_view_rig"), "disabled viewer must retain current rig")
	GameData.selected_glove_id = "not_a_real_finish"
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	menu._load_viewer_gloves()
	legacy = menu._viewer_pivot.get_child(0) as Node3D
	expect(not legacy.has_meta("clean_view_assembly") and legacy.has_meta("native_view_rig"), "invalid viewer selection must retain current rig")
	GameData.select_glove("classic")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, previous)
	menu.free()
	print("CLEAN VIEWER INTEGRATION: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
