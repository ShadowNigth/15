extends Node
## Tests isolated material construction; does not validate rendering.
var checks := 0
var failures := 0
func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)
func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/clean_glove_materials.json"))
	expect(parsed is Dictionary, "material catalog parse")
	if not parsed is Dictionary: get_tree().quit(1); return
	var catalog: Dictionary = parsed
	for pair in [["amphibious_ft", "glove_sporty"], ["superconductor_ft", "glove_sporty"], ["vice_ft", "glove_sporty"], ["5033_10078", "glove_motorcycle"]]:
		for side in ["left", "right"]:
			var original := StandardMaterial3D.new()
			original.resource_name = String(pair[1]) + "_" + side
			var output := CleanGloveMaterials.create(original, pair[0], catalog)
			expect(output != null, "failed fresh material " + pair[0] + "/" + side)
			if output == null: continue
			var maps: Dictionary = catalog.finishes[pair[0]][original.resource_name]
			expect(output != original, "original material mutated")
			expect(output.albedo_texture.resource_path == String(maps.albedo.path), "wrong color texture")
			expect(output.normal_enabled and output.normal_texture.resource_path == String(maps.normal.path), "wrong normal map")
			expect(output.roughness_texture.resource_path == String(maps.orm.path) and output.ao_enabled and output.ao_texture == output.metallic_texture, "wrong ORM map")
			expect(output.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN and output.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE, "wrong ORM channels")
			expect(original.albedo_texture == null, "original material changed")
			expect(CleanGloveMaterials.create(original, "does_not_exist", catalog) == null, "missing finish must fail closed")
			var broken: Dictionary = catalog.duplicate(true)
			broken.finishes[pair[0]][original.resource_name].normal.path = "res://missing-normal.webp"
			expect(CleanGloveMaterials.create(original, pair[0], broken) == null, "missing normal must fail closed")
	print("CLEAN MATERIALS TEST: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
