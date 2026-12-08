extends Node
var checks := 0
var failures := 0
func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[KNIFE FINISHES] " + label)
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cs2go_knife_finishes.json"))
	var menu := load("res://scenes/MainMenu.tscn").instantiate() as MainMenu
	add_child(menu)
	var seen := {}
	for row in report.finishes:
		var id: String = row.knife
		var key := "knife_" + id
		seen[id] = true
		expect(GameData.select_knife(id), "select knife " + id)
		expect(GameData.select_weapon_skin("knife", row.id), "select finish " + id)
		expect(GameData.get_selected_weapon_skin_id("knife") == row.id, "selection retained " + id)
		var tex := GameData.get_texture(row.texture)
		expect(tex != null and tex.get_width() == 1024 and tex.get_height() == 1024, "paint map " + id)
		menu._populate_viewer_skin_options("knife")
		var choice := -1
		for index in range(menu._skin_opt.item_count):
			if menu._skin_opt.get_item_metadata(index) == row.id: choice = index
		expect(choice >= 0 and menu._skin_opt.selected == choice, "menu option " + id)
		for pair in [["v_model", "vm"], ["p_model", "w_held"], ["w_model", "w_drop"]]:
			var path := "weapons/" + String(GameData.weapons.knife[pair[0]])
			var scene := GameData.get_model_scene(path)
			expect(scene != null, "model " + path)
			if scene == null: continue
			var model := scene.instantiate()
			add_child(model)
			var found := false
			for node in model.find_children("*", "MeshInstance3D", true, false):
				for surface in node.mesh.get_surface_count():
					var mat := node.mesh.surface_get_material(surface) as BaseMaterial3D
					if mat == null or mat.resource_name not in GameData.weapon_skins.weapons[key].materials: continue
					found = true
					var styled := GameData.get_styled_model_material(mat, pair[1]) as BaseMaterial3D
					expect(styled != null and styled.albedo_texture == tex, "paint " + id + " " + pair[1])
			expect(found, "paintable material " + path)
			model.free()
	expect(seen.size() == 20 and report.finishes.size() == 60, "three finishes for 20 knife models")
	menu.free()
	print("[KNIFE FINISHES] ", "PASS: " if failures == 0 else "FAIL: ", checks, " checks, ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
