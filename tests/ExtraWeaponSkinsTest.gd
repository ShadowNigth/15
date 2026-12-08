extends Node
var checks := 0
var failures := 0
func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[EXTRA SKINS] " + label)
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	var seen := {}
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cs2go_cosmetics.json"))
	for row in report.weapons:
		if not String(row.texture).contains("/cs2go_extra/"): continue
		var wid: String = row.weapon
		seen[wid] = true
		expect(GameData.select_weapon_skin(wid, row.id), "select " + wid)
		expect(GameData.get_selected_weapon_skin_id(wid) == row.id, "selection retained " + wid)
		var tex := GameData.get_texture(row.texture)
		expect(tex != null and tex.get_width() == 512 and tex.get_height() == 512, "texture " + wid)
		var scene := GameData.get_model_scene("weapons/" + String(GameData.weapons[wid].v_model))
		expect(scene != null, "model " + wid)
		if scene == null: continue
		var model := scene.instantiate()
		add_child(model)
		var found := false
		for node in model.find_children("*", "MeshInstance3D", true, false):
			for surface in node.mesh.get_surface_count():
				var mat := node.mesh.surface_get_material(surface) as BaseMaterial3D
				if mat == null or mat.resource_name not in GameData.weapon_skins.weapons[wid].materials: continue
				found = true
				for mode in ["vm", "w_held", "w_drop"]:
					var styled := GameData.get_styled_model_material(mat, mode) as BaseMaterial3D
					expect(styled != null and styled.albedo_texture == tex, wid + " material " + mode)
		expect(found, "paintable material " + wid)
		model.free()
	expect(seen.size() == 34, "34 compatible firearms")
	print("[EXTRA SKINS] ", "PASS: " if failures == 0 else "FAIL: ", checks, " checks, ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
