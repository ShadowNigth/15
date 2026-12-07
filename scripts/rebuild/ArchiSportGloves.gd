extends RefCounted
## Uses previously converted Archi Rootns sport gloves for Sport finishes;
## does not alter the weapon skeleton or clips. Matching T sleeves are used
## for every agent when present, with fallback to the clean agent sleeves.
const FLAG := "CS15_ARCHI_GLOVES_EXPERIMENTAL"

static func install(root: Node3D, viewmodel_name: String) -> bool:
	if OS.get_environment(FLAG) == "0" or root == null or not root.has_meta("clean_view_assembly"): return false
	var option := GameData.get_selected_glove()
	if option.is_empty(): return false
	var model_name := GameData.get_knife_glove_model(viewmodel_name)
	var path := "res://assets/models/sport_gloves/" + model_name + ".glb"
	var hand_arms := "res://assets/models/archi_sleeves/t_armhand/"
	var aligned_glove := "res://assets/models/archi_sleeves/glove_hand_all/" + model_name + ".glb"
	# Install matching hand-aligned arms/gloves together, or keep the original
	# pair if any resource is missing. AK retains its rotated original cuff.
	var use_aligned := OS.get_environment("CS15_ARCHI_SLEEVES") != "0" and OS.get_environment("CS15_CUFF_HAND_PROBE") != "0" and ResourceLoader.exists(path) and ResourceLoader.exists(hand_arms + viewmodel_name + ".glb") and ResourceLoader.exists(hand_arms + "bare_arm_133.png") and (model_name == "v_ak47" or ResourceLoader.exists(aligned_glove))
	if use_aligned and model_name != "v_ak47": path = aligned_glove
	if model_name == "v_ak47" and OS.get_environment("CS15_AK_FACE_TEST") == "1":
		var face_probe := "res://assets/models/archi_sleeves/glove_face_test/v_ak47.glb"
		if ResourceLoader.exists(face_probe): path = face_probe
	if use_aligned and OS.get_environment("CS15_GLOVE_REFLECTION_PROBE") == "1":
		var probe := "res://assets/models/archi_sleeves/glove_reflection_test/" + model_name + ".glb"
		if ResourceLoader.exists(probe): path = probe
	if not ResourceLoader.exists(path): return false
	var packed := load(path) as PackedScene
	if packed == null: return false
	var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
	var target := assembly.adapter.target
	var original := packed.instantiate() as Node3D
	var copies: Array[MeshInstance3D] = []
	for mesh in SportGloves._find_meshes(original):
		if mesh.mesh == null or mesh.skin == null:
			_free(copies); original.free(); return false
		var skin := SportGloves._mapped_skin(mesh.skin, target)
		if skin == null:
			_free(copies); original.free(); return false
		# The user requested the cuff turn on the AK only; knife and other
		# weapons retain their original bind poses. Still experimental: this
		# hard turn visibly opens seams and is not a finished correction.
		if model_name == "v_ak47":
			flip_twist_binds(skin, target)
		# Diagnostic only: make the cuff follow the hand without changing its
		# rest position. The AK turn above is deliberately preserved.
		if OS.get_environment("CS15_ARCHI_CUFF_RIGID_TEST") == "1":
			stabilize_cuff_binds(skin, target)
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.skin = skin
		copy.layers = 4
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.set_meta("sport_gloves", true)
		copy.set_meta("clean_part", "glove")
		copy.set_meta("archi_glove", true)
		for surface in range(copy.mesh.get_surface_count()):
			var material := GameData.get_sport_glove_source_material(copy.mesh.surface_get_material(surface), option)
			if material == null:
				copy.free(); _free(copies); original.free(); return false
			# Face-direction probe: green is raster front, red is raster back.
			# Diagnostic only; production materials remain unchanged.
			if OS.get_environment("CS15_GLOVE_FACES_PROBE") == "1":
				var debug_shader := Shader.new()
				debug_shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment() { ALBEDO = FRONT_FACING ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0); }"
				var debug_material := ShaderMaterial.new()
				debug_material.shader = debug_shader
				copy.set_surface_override_material(surface, debug_material)
			else:
				copy.set_surface_override_material(surface, material)
		copies.append(copy)
	if copies.is_empty(): original.free(); return false
	# Hide the clean gloves only after all meshes, binds and finishes validated.
	var clean_meshes: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(assembly, clean_meshes)
	var hidden := 0
	for mesh in clean_meshes:
		if mesh.get_meta("clean_part", "") == "glove":
			mesh.visible = false
			mesh.set_meta("clean_part", "archi_replaced")
			hidden += 1
	if hidden == 0:
		_free(copies); original.free(); return false
	for copy in copies:
		root.add_child(copy)
		copy.global_transform = target.global_transform
		copy.skeleton = copy.get_path_to(target)
	root.set_meta("archi_gloves_experimental", true)
	root.set_meta("archi_hand_aligned", use_aligned)
	# Matching source sleeves retain the same rig for every weapon. On failure
	# the existing agent sleeves stay visible. The glove/AK binds are untouched.
	if OS.get_environment("CS15_ARCHI_SLEEVES") != "0" and install_source_sleeves(root, viewmodel_name, assembly, use_aligned):
		# Reduce cuff-to-sleeve poke-through. Only foretwist binds change; the
		# knife has no added rotation, and the AK half-turn is retained. Fallback
		# sleeves are deliberately untouched. The comparison flag is diagnostic.
		var diagnostic := OS.get_environment("CS15_ARCHI_CUFF_SHRINK_TEST")
		var radial_scale := clampf(float(diagnostic), 0.75, 1.0) if diagnostic.is_valid_float() else 0.9
		if radial_scale < 1.0:
			for copy in copies: shrink_cuff_binds(copy.skin, target, radial_scale)
			root.set_meta("archi_cuff_radial_fit", radial_scale)
	original.free()
	return true

# Install the user-selected Rootns T bare arms transactionally across agents.
# If either model or texture is unavailable, preserve the existing agent sleeves.
static func install_source_sleeves(root: Node3D, model_name: String, assembly: CleanViewAssembly, use_aligned: bool = false) -> bool:
	var base := "res://assets/models/archi_sleeves/t/" if OS.get_environment("CS15_ARCHI_T_WRIST_TEST") == "0" else "res://assets/models/archi_sleeves/t_wrist/"
	if use_aligned: base = "res://assets/models/archi_sleeves/t_armhand/"
	var offset_probe := OS.get_environment("CS15_T_ARM_OFFSET_PROBE")
	if offset_probe in ["armhand", "armjoint"]: base = "res://assets/models/archi_sleeves/t_" + offset_probe + "/"
	var model_path := base + model_name + ".glb"
	var texture_path := base + "bare_arm_133.png"
	if not ResourceLoader.exists(model_path) or not ResourceLoader.exists(texture_path): return false
	var packed := load(model_path) as PackedScene
	var texture := load(texture_path) as Texture2D
	if packed == null or texture == null: return false
	var target := assembly.adapter.target
	var original := packed.instantiate()
	var copies: Array[MeshInstance3D] = []
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = 0.8
	for mesh in SportGloves._find_meshes(original):
		if mesh.mesh == null or mesh.skin == null:
			_free(copies); original.free(); return false
		var skin := SportGloves._mapped_skin(mesh.skin, target)
		if skin == null:
			_free(copies); original.free(); return false
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.skin = skin
		copy.layers = 4
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.set_meta("clean_part", "archi_sleeve")
		copy.set_meta("archi_sleeve", true)
		for surface in copy.mesh.get_surface_count(): copy.set_surface_override_material(surface, material)
		copies.append(copy)
	if copies.is_empty(): original.free(); return false
	var clean_meshes: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(assembly, clean_meshes)
	var agents: Array[MeshInstance3D] = []
	for mesh in clean_meshes:
		if mesh.get_meta("clean_part", "") == "agent" and mesh.visible: agents.append(mesh)
	if agents.is_empty(): _free(copies); original.free(); return false
	for mesh in agents: mesh.visible = false
	for copy in copies:
		root.add_child(copy)
		copy.global_transform = target.global_transform
		copy.skeleton = copy.get_path_to(target)
	root.set_meta("archi_source_sleeves", true)
	root.set_meta("archi_sleeve_family", "t")
	original.free()
	return true

static func _free(copies: Array[MeshInstance3D]) -> void:
	for copy in copies: copy.free()

# Rotate only the cuff-weighted portion in bind space, about the anatomical
# forearm axis. This is an experimental AK-only turn, not a seam-safe fix.
static func flip_twist_binds(skin: Skin, target: Skeleton3D) -> int:
	var changed := 0
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0 or bone >= target.get_bone_count(): continue
		var name := String(target.get_bone_name(bone))
		if not name.to_lower().ends_with("_foretwist"): continue
		var side := "L" if name.to_lower().contains("_l_") else "R"
		var hand := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("hand_" + side))
		if hand < 0: continue
		var twist_rest := target.get_bone_global_rest(bone)
		var hand_rest := target.get_bone_global_rest(hand)
		var axis := twist_rest.basis.inverse() * (hand_rest.origin - twist_rest.origin)
		if axis.length_squared() < 0.00000001: continue
		var rotation := Transform3D(Basis(axis.normalized(), PI), Vector3.ZERO)
		skin.set_bind_pose(bind, rotation * skin.get_bind_pose(bind))
		changed += 1
	return changed

# Experimental: preserve the rest-space cuff geometry while parenting the two
# foretwist skin binds to their hand. It does not change the skeleton or clips.
# This cannot repair already split rest vertices or sleeve intersections.
static func stabilize_cuff_binds(skin: Skin, target: Skeleton3D) -> int:
	var changed := 0
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0 or bone >= target.get_bone_count(): continue
		var name := String(target.get_bone_name(bone)).to_lower()
		if not name.ends_with("_foretwist"): continue
		var side := "L" if name.contains("_l_") else "R"
		var hand := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("hand_" + side))
		if hand < 0: continue
		var twist_rest := target.get_bone_global_rest(bone)
		var hand_rest := target.get_bone_global_rest(hand)
		skin.set_bind_pose(bind, hand_rest.affine_inverse() * twist_rest * skin.get_bind_pose(bind))
		skin.set_bind_bone(bind, hand)
		changed += 1
	return changed

# Radial cuff fit, centered on the foretwist axis. It changes only ForeTwist
# inverse binds and does not change finger poses; not a guarantee of no clipping.
static func shrink_cuff_binds(skin: Skin, target: Skeleton3D, scale: float) -> int:
	var changed := 0
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0 or bone >= target.get_bone_count(): continue
		var name := String(target.get_bone_name(bone)).to_lower()
		if not name.ends_with("_foretwist"): continue
		var side := "L" if name.contains("_l_") else "R"
		var hand := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("hand_" + side))
		if hand < 0: continue
		var rest := target.get_bone_global_rest(bone)
		var axis := rest.basis.inverse() * (target.get_bone_global_rest(hand).origin - rest.origin)
		if axis.length_squared() < 0.00000001: continue
		axis = axis.normalized()
		var k := 1.0 - scale
		var basis := Basis(Vector3(scale + k * axis.x * axis.x, k * axis.y * axis.x, k * axis.z * axis.x), Vector3(k * axis.x * axis.y, scale + k * axis.y * axis.y, k * axis.z * axis.y), Vector3(k * axis.x * axis.z, k * axis.y * axis.z, scale + k * axis.z * axis.z))
		skin.set_bind_pose(bind, Transform3D(basis, Vector3.ZERO) * skin.get_bind_pose(bind))
		changed += 1
	return changed
