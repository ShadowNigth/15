class_name CleanGloveMaterials
extends RefCounted
## Experimental original-bake materials; deliberately not wired into game.
## Fails closed if any required map is missing, without using old catalog data.
static func create(original: BaseMaterial3D, finish_id: String, catalog: Dictionary) -> BaseMaterial3D:
	if original == null: return null
	var finishes: Dictionary = catalog.get("finishes", {})
	var finish: Dictionary = finishes.get(finish_id, {})
	var maps: Dictionary = finish.get(String(original.resource_name), {})
	var textures := {}
	for role in ["albedo", "normal", "orm"]:
		var info: Dictionary = maps.get(role, {})
		var path := String(info.get("path", ""))
		if path.is_empty() or not ResourceLoader.exists(path): return null
		var texture := load(path) as Texture2D
		if texture == null: return null
		textures[role] = texture
	var result := original.duplicate() as BaseMaterial3D
	result.albedo_color = Color.WHITE
	result.albedo_texture = textures.albedo
	result.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	result.normal_enabled = true
	result.normal_texture = textures.normal
	result.roughness = 1.0
	result.roughness_texture = textures.orm
	result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	result.metallic = 1.0
	result.metallic_texture = textures.orm
	result.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	result.ao_enabled = true
	result.ao_texture = textures.orm
	result.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return result
