extends Node3D
## Visual diagnostic from the real PlayerController/SubViewport. Images are
## evidence for human review, never an automated assertion that grips are good.
var failures := 0
var captured := 0
var directory := ""
func _ready() -> void: run.call_deferred()
func capture(player: PlayerController, name: String, allow_blank: bool = false) -> void:
	for frame in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := player._vm_viewport.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Missing viewport image: " + name)
		failures += 1
		return
	# Detect blank renders, not the correctness of the geometry or pose.
	var visible_samples := 0
	for y in range(0, image.get_height(), 16):
		for x in range(0, image.get_width(), 16):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.05 and maxf(pixel.r, maxf(pixel.g, pixel.b)) > 0.05: visible_samples += 1
	if visible_samples < 32:
		if not allow_blank:
			push_error("Nearly blank viewport image: " + name)
			failures += 1
			return
		# Some action clips move entirely out of frame. Keep the sample and flag
		# it for review; a numerical test cannot decide whether that is correct.
		print("MOTION EMPTY FRAME ", name)
	# SubViewportContainer applies this mirror at presentation time. Captures must
	# represent what the player sees, not the unmirrored viewport texture.
	if player._vm_container.scale.x < 0.0: image.flip_x()
	if image.save_png(directory.path_join(name + ".png")) != OK:
		push_error("Unable to save image: " + name)
		failures += 1
		return
	captured += 1
	print("CLEAN CAPTURE ", name, " ", image.get_size())
func run() -> void:
	directory = OS.get_environment("CLEAN_CAPTURE_DIR")
	if directory.is_empty():
		push_error("CLEAN_CAPTURE_DIR is required")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	# Keep the previous swapped captures only as a historical comparison.
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "1")
	GameData.right_hand = true
	RoundManager.set_process(false)
	var player := PlayerController.new()
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.weapon_ctrl.set_process(false)
	if OS.get_environment("CLEAN_AGENT_SLEEVE_REVIEW") == "1":
		await capture_agent_sleeve_review(player)
		return
	if OS.get_environment("CLEAN_PALM_REFLECTION_REVIEW") == "1":
		await capture_palm_reflection_review(player)
		return
	if OS.get_environment("CLEAN_CUFF_SHRINK_REVIEW") == "1":
		await capture_cuff_shrink_review(player)
		return
	if OS.get_environment("CLEAN_MOTION_BASELINE") == "1":
		await capture_motion_baseline(player)
		return
	if OS.get_environment("CLEAN_MOTION_REVIEW") == "1":
		await capture_motion_review(player)
		return
	if OS.get_environment("CLEAN_CUFF_REVIEW") == "1":
		await capture_cuff_review(player)
		return
	if OS.get_environment("CLEAN_ALL_ARCHI") == "1":
		await capture_all_archi(player)
		return
	if OS.get_environment("CLEAN_ALTERNATE_ARMS") == "1":
		await capture_alternative_arms(player)
		return
	# Historical clean-rig diagnostics must not silently switch to Archi.
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	for spec in [["sas", "CT", "classic"], ["sas", "CT", "amphibious_ft"], ["sas", "CT", "5033_10078"], ["leet", "T", "amphibious_ft"]]:
		player.class_id = spec[0]
		player.team = spec[1]
		if not GameData.select_glove(spec[2]):
			failures += 1
			continue
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly") or player._vm_anim == null:
				push_error("Clean rig/animation missing: " + str(spec) + "/" + wid)
				failures += 1
				continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			for pose in [["idle", 0.5], ["inspect", 0.5]]:
				var clip: String = pose[0]
				if not player._vm_anim.has_animation(clip):
					push_error("Missing clip " + wid + "/" + clip)
					failures += 1
					continue
				player._vm_anim.play(clip)
				player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * float(pose[1]), true)
				assembly.adapter.sync_pose()
				var label := "%s_%s_%s_%s" % [spec[0], spec[2], wid, clip]
				assembly.adapter.finger_base_relaxation = 0.0
				assembly.adapter.sync_pose()
				await capture(player, label)
				# An optional diagnostic, not enabled in the game: compare its
				# numerical improvement against actual grip and appearance.
				if spec[0] == "sas" and spec[2] != "classic":
					assembly.adapter.finger_base_relaxation = 0.5
					assembly.adapter.sync_pose()
					await capture(player, label + "_relax")
					assembly.adapter.finger_base_relaxation = 0.0
					assembly.adapter.finger_contact_weight = 0.5
					assembly.adapter.sync_pose()
					await capture(player, label + "_fit")
					assembly.adapter.finger_contact_weight = 0.0
					assembly.adapter.sync_pose()
					if (wid == "ak47" and clip == "idle") or (wid == "knife" and clip == "inspect"):
						var changed := set_glove_cull_disabled(assembly)
						await capture(player, label + "_double_sided")
						for entry in changed: entry[0].cull_mode = entry[1]
						assembly.adapter.finger_use_weapon_joint_goals = true
						assembly.adapter.finger_contact_weight = 0.5
						assembly.adapter.sync_pose()
						await capture(player, label + "_weaponfit")
						if wid == "ak47":
							await capture_hand_detail(player, assembly, label + "_weaponfit", "L")
							await capture_hand_detail(player, assembly, label + "_weaponfit", "R")
						assembly.adapter.finger_use_weapon_joint_goals = false
						assembly.adapter.finger_contact_weight = 0.0
						assembly.adapter.finger_direction_weight = 0.5
						assembly.adapter.sync_pose()
						await capture(player, label + "_direction")
						if wid == "ak47":
							await capture_hand_detail(player, assembly, label + "_direction", "L")
							await capture_hand_detail(player, assembly, label + "_direction", "R")
						assembly.adapter.finger_direction_weight = 0.0
						assembly.adapter.sync_pose()
					if wid == "ak47" and clip == "idle":
						await capture_hand_detail(player, assembly, label, "L")
						await capture_hand_detail(player, assembly, label, "R")
						assembly.adapter.finger_contact_weight = 0.5
						assembly.adapter.sync_pose()
						await capture_hand_detail(player, assembly, label + "_fit", "L")
						await capture_hand_detail(player, assembly, label + "_fit", "R")
						assembly.adapter.finger_contact_weight = 0.0
						assembly.adapter.sync_pose()
	# Rebuild with a diagnostic palm/back half-turn; compare with the same
	# baseline camera and independent close-ups. Nothing is approved by capture.
	OS.set_environment("CLEAN_EXPERIMENTAL_PALM_FLIP", "1")
	player.class_id = "sas"
	player.team = "CT"
	for finish in ["amphibious_ft", "5033_10078"]:
		GameData.select_glove(finish)
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly") or player._vm_anim == null:
				push_error("Palm flip rig missing: " + finish + "/" + wid)
				failures += 1
				continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			var clip := "idle" if wid == "ak47" else "inspect"
			player._vm_anim.play(clip); player._vm_anim.pause()
			player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
			assembly.adapter.sync_pose()
			var label := "sas_%s_%s_%s_palmflip" % [finish, wid, clip]
			await capture(player, label)
			if wid == "ak47":
				await capture_hand_detail(player, assembly, label, "L")
				await capture_hand_detail(player, assembly, label, "R")
	OS.set_environment("CLEAN_EXPERIMENTAL_PALM_FLIP", "0")
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "0")
	# Same-side rebuilt gloves, without the extra palm half-turn.
	for finish in ["amphibious_ft", "5033_10078"]:
		GameData.select_glove(finish)
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly") or player._vm_anim == null:
				push_error("Same-side rig missing: " + finish + "/" + wid)
				failures += 1
				continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			var clip := "idle" if wid == "ak47" else "inspect"
			player._vm_anim.play(clip); player._vm_anim.pause()
			player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
			assembly.adapter.sync_pose()
			var label := "sas_%s_%s_%s_samehand" % [finish, wid, clip]
			await capture(player, label)
			if wid == "ak47":
				await capture_hand_detail(player, assembly, label, "L")
				await capture_hand_detail(player, assembly, label, "R")
	# Actual display-aware mapping for both handedness preferences. Do not
	# force either diagnostic side: use the viewport's real mirror state.
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	for right in [true, false]:
		GameData.right_hand = right
		for finish in ["amphibious_ft", "5033_10078"]:
			GameData.select_glove(finish)
			for wid in ["ak47", "knife"]:
				player._rebuild_viewmodel(wid)
				if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly") or player._vm_anim == null:
					push_error("Display-aware rig missing: " + finish + "/" + wid)
					failures += 1
					continue
				var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
				# User reference distinguishes the normal knife hold from inspect.
				# These are static idle samples, not a simulation of walking.
				if right and finish == "amphibious_ft" and wid == "knife":
					if not player._vm_anim.has_animation("idle"):
						push_error("Missing knife idle clip")
						failures += 1
					else:
						player._vm_anim.play("idle"); player._vm_anim.pause()
						for sample in [["start", 0.0], ["middle", 0.5]]:
							player._vm_anim.seek(player._vm_anim.get_animation("idle").length * float(sample[1]), true)
							assembly.adapter.sync_pose()
							await capture(player, "sas_amphibious_ft_knife_idle_display_right_" + str(sample[0]))
				var clip := "idle" if wid == "ak47" else "inspect"
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
				assembly.adapter.sync_pose()
				var label := "sas_%s_%s_%s_display_%s" % [finish, wid, clip, "right" if right else "left"]
				await capture(player, label)
				if wid == "knife":
					await capture_hand_detail(player, assembly, label, "L")
					await capture_hand_detail(player, assembly, label, "R")
				if right:
					# Compare existing fit methods under the real display-aware side
					# mapping; these diagnostics are not enabled in gameplay.
					assembly.adapter.finger_direction_weight = 0.5
					assembly.adapter.sync_pose()
					await capture(player, label + "_directionfit")
					await capture_hand_detail(player, assembly, label + "_directionfit", "L")
					await capture_hand_detail(player, assembly, label + "_directionfit", "R")
					assembly.adapter.finger_direction_weight = 0.0
					assembly.adapter.finger_use_weapon_joint_goals = true
					assembly.adapter.finger_contact_weight = 0.5
					assembly.adapter.sync_pose()
					await capture(player, label + "_jointfit")
					await capture_hand_detail(player, assembly, label + "_jointfit", "L")
					await capture_hand_detail(player, assembly, label + "_jointfit", "R")
					assembly.adapter.finger_knuckle_weight = 1.0
					assembly.adapter.sync_pose()
					await capture(player, label + "_knucklefit")
					await capture_hand_detail(player, assembly, label + "_knucklefit", "L")
					await capture_hand_detail(player, assembly, label + "_knucklefit", "R")
					assembly.adapter.finger_knuckle_weight = 0.0
					assembly.adapter.finger_contact_weight = 0.0
					assembly.adapter.finger_use_weapon_joint_goals = false
					assembly.adapter.sync_pose()
					if finish == "amphibious_ft":
						# One frame only; the solver is not part of the gameplay rig.
						assembly.set_process(false)
						var result: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid)
						if result.has("error") or result.get("samples", 0) == 0:
							push_error("Surface probe failed: " + str(result))
							failures += 1
						else:
							print("SURFACE FIT PROBE ", wid, " ", result)
							await capture(player, label + "_surfaceprobe")
							await capture_hand_detail(player, assembly, label + "_surfaceprobe", "L")
							await capture_hand_detail(player, assembly, label + "_surfaceprobe", "R")
						assembly.adapter.sync_pose()
						var guided: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, true)
						if guided.has("error") or guided.get("samples", 0) == 0:
							push_error("Guided surface probe failed: " + str(guided))
							failures += 1
						else:
							print("GUIDED SURFACE FIT PROBE ", wid, " ", guided)
							await capture(player, label + "_guidedprobe")
							await capture_hand_detail(player, assembly, label + "_guidedprobe", "L")
							await capture_hand_detail(player, assembly, label + "_guidedprobe", "R")
						assembly.adapter.sync_pose()
						var regional: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, true)
						if regional.has("error") or regional.get("samples", 0) == 0:
							push_error("Regional surface probe failed: " + str(regional))
							failures += 1
						else:
							print("REGIONAL SURFACE FIT PROBE ", wid, " ", regional)
							await capture(player, label + "_regionalprobe")
							await capture_hand_detail(player, assembly, label + "_regionalprobe", "L")
							await capture_hand_detail(player, assembly, label + "_regionalprobe", "R")
						if wid == "knife":
							assembly.adapter.sync_pose()
							var left := player._vm_camera.global_basis.x * (1.0 if player._vm_container.scale.x < 0.0 else -1.0)
							var directional: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, false, left)
							if directional.has("error") or directional.get("samples", 0) != 4:
								push_error("Knife leftward probe failed: " + str(directional))
								failures += 1
							else:
								print("KNIFE LEFTWARD PROBE ", directional)
								await capture(player, label + "_leftwardprobe")
								await capture_hand_detail(player, assembly, label + "_leftwardprobe", "R")
							assembly.adapter.sync_pose()
							var curl: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, false, left, 0.04)
							if curl.has("error") or curl.get("samples", 0) != 4:
								push_error("Knife curl probe failed: " + str(curl))
								failures += 1
							else:
								print("KNIFE CURL PROBE ", curl)
								await capture(player, label + "_curlprobe")
								await capture_hand_detail(player, assembly, label + "_curlprobe", "R")
							assembly.adapter.sync_pose()
							var flex: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, false, left, 0.0, 35.0)
							if flex.has("error") or flex.get("samples", 0) != 4:
								push_error("Knife flex probe failed: " + str(flex))
								failures += 1
							else:
								print("KNIFE FLEX PROBE ", flex)
								await capture(player, label + "_flexprobe")
								await capture_hand_detail(player, assembly, label + "_flexprobe", "R")
							assembly.adapter.sync_pose()
							var deeper: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, false, left, 0.0, 80.0)
							if deeper.has("error") or deeper.get("samples", 0) != 4:
								push_error("Knife deep flex probe failed: " + str(deeper))
								failures += 1
							else:
								print("KNIFE DEEP FLEX PROBE ", deeper)
								await capture(player, label + "_deepflexprobe")
								await capture_hand_detail(player, assembly, label + "_deepflexprobe", "R")
							assembly.adapter.sync_pose()
							var tip: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, wid, false, false, left, 0.0, 0.0, true)
							if tip.has("error") or tip.get("samples", 0) != 4:
								push_error("Knife tip surface probe failed: " + str(tip))
								failures += 1
							else:
								print("KNIFE TIP SURFACE PROBE ", tip)
								await capture(player, label + "_tipfitprobe")
								await capture_hand_detail(player, assembly, label + "_tipfitprobe", "R")
								var spacing: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").close_finger_spacing(assembly)
								if spacing.has("error"):
									push_error("Knife spacing probe failed: " + str(spacing))
									failures += 1
								else:
									print("KNIFE SPACING PROBE ", spacing)
									await capture(player, label + "_spacingprobe")
									await capture_hand_detail(player, assembly, label + "_spacingprobe", "R")
						assembly.set_process(true)
						assembly.adapter.sync_pose()
	GameData.right_hand = true
	# Capture the currently shipped implementation as a reference only; it is
	# never used as a dependency of the rebuilt rig.
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "0")
	player.class_id = "sas"
	player.team = "CT"
	for finish in ["amphibious_ft", "5033_10078"]:
		GameData.select_glove(finish)
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("native_view_rig") or player._vm_anim == null:
				push_error("Reference rig missing: " + finish + "/" + wid)
				failures += 1
				continue
			var rig := player._vm_model_root.get_meta("native_view_rig") as NativeViewRig
			for clip in ["idle", "inspect"]:
				if not player._vm_anim.has_animation(clip): failures += 1; continue
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
				rig.sync_pose()
				await capture(player, "sas_%s_%s_%s_legacy" % [finish, wid, clip])
	if captured != 164: failures += 1
	print("CLEAN RENDER CAPTURE: ", captured, " images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func set_glove_cull_disabled(assembly: CleanViewAssembly) -> Array:
	var result := []
	var instances: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(assembly, instances)
	for instance in instances:
		if String(instance.get_meta("clean_part", "")) != "glove" or instance.mesh == null: continue
		for surface in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null: continue
			result.append([material, material.cull_mode])
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result

func capture_hand_detail(player: PlayerController, assembly: CleanViewAssembly, label: String, side: String) -> void:
	# A separate diagnostic camera moves independently from the weapon; it is not
	# a gameplay camera and does not alter any skeletons or the approved hand swap.
	var target := assembly.adapter.target
	var wrist := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("hand_" + side))
	var middle := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("finger_middle_0_" + side))
	if wrist < 0 or middle < 0:
		push_error("Missing debug wrist or middle finger " + side)
		failures += 1
		return
	var wrist_pos := target.global_transform * target.get_bone_global_pose(wrist).origin
	var middle_pos := target.global_transform * target.get_bone_global_pose(middle).origin
	var center := (wrist_pos + middle_pos) * 0.5
	var camera := Camera3D.new()
	camera.name = "DiagnosticHandCamera"
	camera.cull_mask = 4
	camera.near = 0.01
	camera.far = 10.0
	camera.fov = 45.0
	player._vm_viewport.add_child(camera)
	camera.global_position = center + Vector3(0.16, 0.08, 0.22)
	camera.look_at(center, Vector3.UP)
	camera.make_current()
	await capture(player, label + "_detail_" + side.to_lower())
	player._vm_camera.make_current()
	camera.queue_free()

# Isolated comparison only; candidates are neither installed nor distributed.
# Diagnostic matching sleeves from the same Archi source. No production path.
func install_source_sleeves(root: Node3D, wid: String, rotate_ak: bool) -> bool:
	var model := String((GameData.weapons.get(wid, {}) as Dictionary).get("v_model", ""))
	var path := "res://assets/models/archi_sleeve_test/" + model + ".glb"
	var packed := load(path) as PackedScene
	var texture := load("res://assets/models/archi_sleeve_test/sleeve.png") as Texture2D
	if packed == null or texture == null: return false
	var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
	var target := assembly.adapter.target
	var original := packed.instantiate()
	var copies: Array[MeshInstance3D] = []
	for mesh in SportGloves._find_meshes(original):
		if mesh.mesh == null or mesh.skin == null: original.free(); return false
		var skin := SportGloves._mapped_skin(mesh.skin, target)
		if skin == null: original.free(); return false
		if rotate_ak and model == "v_ak47": preload("res://scripts/rebuild/ArchiSportGloves.gd").flip_twist_binds(skin, target)
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.skin = skin
		copy.layers = 4
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.roughness = 0.8
		for surface in copy.mesh.get_surface_count(): copy.set_surface_override_material(surface, material)
		copies.append(copy)
	if copies.is_empty(): original.free(); return false
	var existing: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(assembly, existing)
	for mesh in existing:
		if mesh.get_meta("clean_part", "") == "agent": mesh.visible = false
	for copy in copies:
		root.add_child(copy)
		copy.global_transform = target.global_transform
		copy.skeleton = copy.get_path_to(target)
	original.free()
	return true

func capture_cuff_review(player: PlayerController) -> void:
	OS.set_environment("CS15_ARCHI_SLEEVES", "0")
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "1")
	player.class_id = "sas"
	player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for variant in ["original", "rigid", "source_sleeve", "source_sleeve_akturn"]:
		OS.set_environment("CS15_ARCHI_CUFF_RIGID_TEST", "1" if variant == "rigid" else "0")
		for wid in ["ak47", "glock18", "awp", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("archi_gloves_experimental") or player._vm_anim == null:
				push_error("Cuff review missing Archi: " + wid)
				failures += 1
				continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			assembly.set_process(false)
			if variant.begins_with("source_sleeve") and not install_source_sleeves(player._vm_model_root, wid, variant == "source_sleeve_akturn"):
				push_error("Unable to install diagnostic sleeves: " + wid)
				failures += 1
				continue
			var clips := ["idle", "inspect"] if wid == "knife" else ["idle"]
			for clip in clips:
				if not player._vm_anim.has_animation(clip):
					failures += 1
					push_error("Cuff review missing clip: " + wid + "/" + clip)
					continue
				for fraction in ([0.25, 0.5, 0.75] if clip == "inspect" else [0.5]):
					player._vm_anim.play(clip); player._vm_anim.pause()
					player._vm_anim.seek(player._vm_anim.get_animation(clip).length * float(fraction), true)
					assembly.adapter.sync_pose()
					var label := "cuff_%s_%s_%s_%02d" % [variant, wid, clip, int(fraction * 100)]
					if not archi_skin_is_finite(player._vm_model_root):
						failures += 1
						push_error("Invalid cuff vertices " + label)
					await capture(player, label)
					await capture_archi_angle(player, assembly, label, "R", "side", Vector3(-0.22, 0.04, 0.05))
					await capture_archi_angle(player, assembly, label, "L", "side", Vector3(-0.22, 0.04, 0.05))
	OS.set_environment("CS15_ARCHI_CUFF_RIGID_TEST", "0")
	print("CLEAN RENDER CAPTURE: ", captured, " cuff review images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

# Samples of existing actual clips only. Frames do not certify grip or collision.
# Paired frames in the previous rig, to distinguish offscreen source clips
# from a cosmetic-regression hypothesis. This does not validate playback timing.
# Diagnostic only; compare radial bind scaling, never modify finger poses.
# Source-family comparison is test-only, never changes production selection.
func install_agent_sleeve_candidate(root: Node3D, model_name: String, family: String) -> bool:
	var base := "res://assets/models/archi_family_test/" + family + "/"
	var path := base + model_name + ".glb"
	if not ResourceLoader.exists(path): return false
	var packed := load(path) as PackedScene
	if packed == null: return false
	var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
	var target := assembly.adapter.target
	var original := packed.instantiate()
	var copies: Array[MeshInstance3D] = []
	for mesh in SportGloves._find_meshes(original):
		if mesh.mesh == null or mesh.skin == null: original.free(); return false
		var skin := SportGloves._mapped_skin(mesh.skin, target)
		if skin == null: original.free(); return false
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh; copy.skin = skin; copy.layers = 4
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.set_meta("archi_sleeve", true)
		for i in copy.mesh.get_surface_count():
			var original_mat := copy.mesh.surface_get_material(i)
			if original_mat == null: copy.free(); original.free(); return false
			var mat_name := String(original_mat.resource_name).to_lower().trim_prefix("sport_glove_")
			var texture_path := base + mat_name + ".png"
			if not ResourceLoader.exists(texture_path): copy.free(); original.free(); return false
			var material := StandardMaterial3D.new()
			material.albedo_texture = load(texture_path) as Texture2D
			material.roughness = 0.8
			copy.set_surface_override_material(i, material)
		copies.append(copy)
	if copies.is_empty(): original.free(); return false
	for mesh in SportGloves._find_meshes(root):
		if mesh.has_meta("archi_sleeve"): mesh.visible = false
	for copy in copies:
		root.add_child(copy)
		copy.global_transform = target.global_transform
		copy.skeleton = copy.get_path_to(target)
	original.free()
	return true

func capture_agent_sleeve_review(player: PlayerController) -> void:
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for family in ["clean", "ct", "t", "anarchist", "balkan"]:
		OS.set_environment("CS15_ARCHI_SLEEVES", "0" if family == "clean" else "")
		for agent in ["terror", "arctic", "leet", "guerilla"]:
			player.class_id = agent; player.team = "T"
			for wid in ["ak47", "knife"]:
				GameData.select_knife("original")
				player._rebuild_viewmodel(wid)
				var root := player._vm_model_root
				if root == null or not root.has_meta("archi_gloves_experimental") or player._vm_anim == null:
					failures += 1; push_error("Agent sleeve missing rig " + agent + "/" + wid); continue
				var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
				assembly.set_process(false)
				if family not in ["clean", "ct"] and not install_agent_sleeve_candidate(root, "v_" + wid, family):
					failures += 1; push_error("Agent sleeve missing source " + family); continue
				player._vm_anim.play("idle"); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation("idle").length * 0.5, true)
				assembly.adapter.sync_pose()
				var name := "agent_sleeve_%s_%s_%s" % [agent, family, wid]
				if not archi_skin_is_finite(root): failures += 1; push_error("Invalid agent sleeve " + name)
				await capture(player, name)
	OS.set_environment("CS15_ARCHI_SLEEVES", "")
	print("CLEAN RENDER CAPTURE: ", captured, " agent sleeve review images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_cuff_shrink_review(player: PlayerController) -> void:
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	OS.set_environment("CS15_ARCHI_SLEEVES", "")
	OS.set_environment("CS15_ARCHI_T_WRIST_TEST", "")
	player.class_id = "sas"; player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for variant in ["original", "armhand", "armjoint"]:
		OS.set_environment("CS15_CUFF_HAND_PROBE", "1")
		OS.set_environment("CS15_T_ARM_OFFSET_PROBE", variant if variant in ["armhand", "armjoint"] else "")
		for id in ["original", "push", "butterfly"]:
			if not GameData.select_knife(id): failures += 1; continue
			player._rebuild_viewmodel("knife")
			var root := player._vm_model_root
			if root == null or not root.has_meta("archi_source_sleeves") or player._vm_anim == null:
				failures += 1; push_error("Cuff test missing rig " + id); continue
			var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
			assembly.set_process(false)
			for clip in ["idle", "inspect"]:
				if not player._vm_anim.has_animation(clip): failures += 1; continue
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
				assembly.adapter.sync_pose()
				var name := "jointarm_%s_%s_%s" % [variant, id, clip]
				if not archi_skin_is_finite(root): failures += 1; push_error("Invalid cuff skin " + name)
				await capture(player, name)
				await capture_archi_angle(player, assembly, name, "R", "side", Vector3(-0.22, 0.04, 0.05))
				await capture_archi_angle(player, assembly, name, "L", "side", Vector3(-0.22, 0.04, 0.05))
	OS.set_environment("CS15_CUFF_HAND_PROBE", "")
	OS.set_environment("CS15_T_ARM_OFFSET_PROBE", "")
	print("CLEAN RENDER CAPTURE: ", captured, " cuff hand probe images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_palm_reflection_review(player: PlayerController) -> void:
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	player.class_id = "sas"; player.team = "CT"
	for variant in ["original", "flipped", "original_faces", "flipped_faces"]:
		OS.set_environment("CS15_GLOVE_FACES_PROBE", "1" if variant.ends_with("_faces") else "0")
		OS.set_environment("CS15_AK_FACE_TEST", "1" if variant.begins_with("flipped") else "0")
		for wid in ["ak47"]:
			player._rebuild_viewmodel(wid)
			var root := player._vm_model_root
			if root == null or not root.has_meta("archi_source_sleeves") or player._vm_anim == null:
				failures += 1; continue
			var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
			assembly.set_process(false)
			for clip in ["idle", "reload"]:
				if not player._vm_anim.has_animation(clip): continue
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
				assembly.adapter.sync_pose()
				var name := "akface_%s_%s_%s" % [variant, wid, clip]
				await capture(player, name)
				for side in ["R", "L"]:
					await capture_anatomical(player, assembly, name, side, 1.0)
					await capture_anatomical(player, assembly, name, side, -1.0)
	OS.set_environment("CS15_GLOVE_FACES_PROBE", "")
	OS.set_environment("CS15_AK_FACE_TEST", "")
	print("CLEAN RENDER CAPTURE: ", captured, " front/back review images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_anatomical(player: PlayerController, assembly: CleanViewAssembly, label: String, side: String, direction: float) -> void:
	var target := assembly.adapter.target
	var pts: Array[Vector3] = []
	for part in ["hand_", "finger_middle_0_", "finger_index_0_", "finger_pinky_0_"]:
		var id := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name(part + side))
		if id < 0: failures += 1; return
		pts.append(target.global_transform * target.get_bone_global_pose(id).origin)
	var center := (pts[0] + pts[1]) * 0.5
	var normal := (pts[2] - pts[3]).cross(pts[1] - pts[0]).normalized()
	var camera := Camera3D.new()
	camera.cull_mask = 4; camera.near = 0.01; camera.far = 10.0; camera.fov = 50.0
	player._vm_viewport.add_child(camera)
	camera.global_position = center + normal * direction * 0.23
	camera.look_at(center, (pts[1] - pts[0]).normalized())
	camera.make_current()
	await capture(player, label + "_" + side.to_lower() + ("_positive" if direction > 0 else "_negative"))
	player._vm_camera.make_current()
	camera.queue_free()

func capture_motion_baseline(player: PlayerController) -> void:
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "0")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	player.class_id = "sas"; player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for spec in [["ak47", "", "draw", 0.0], ["glock18", "", "draw", 0.0], ["awp", "", "draw", 0.0], ["knife", "original", "draw", 0.0], ["knife", "original", "slash1", 0.5], ["knife", "original", "stab", 0.5], ["knife", "butterfly", "draw", 0.0], ["knife", "butterfly", "slash1", 0.0], ["knife", "butterfly", "slash1", 0.5], ["knife", "butterfly", "stab", 0.5], ["knife", "karambit", "draw", 0.0], ["knife", "push", "draw", 0.0]]:
		var wid := String(spec[0]); var id := String(spec[1]); var clip := String(spec[2]); var fraction := float(spec[3])
		if wid == "knife" and not GameData.select_knife(id): failures += 1; continue
		player._rebuild_viewmodel(wid)
		var root := player._vm_model_root
		var label := "knife_" + id if wid == "knife" else wid
		if root == null or player._vm_anim == null or not player._vm_anim.has_animation(clip):
			failures += 1; push_error("Baseline clip missing " + label + "/" + clip); continue
		player._vm_anim.play(clip); player._vm_anim.pause()
		player._vm_anim.seek(player._vm_anim.get_animation(clip).length * fraction, true)
		if root.has_meta("native_view_rig"):
			(root.get_meta("native_view_rig") as NativeViewRig).sync_pose()
		await capture(player, "baseline_%s_%s_%02d" % [label, clip, int(fraction * 100)], true)
	print("CLEAN RENDER CAPTURE: ", captured, " baseline images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_motion_review(player: PlayerController) -> void:
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	OS.set_environment("CS15_ARCHI_SLEEVES", "")
	player.class_id = "sas"; player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for spec in [["ak47", ""], ["glock18", ""], ["awp", ""], ["knife", "original"], ["knife", "butterfly"], ["knife", "karambit"], ["knife", "push"]]:
		var wid := String(spec[0])
		var id := String(spec[1])
		if wid == "knife" and not GameData.select_knife(id):
			failures += 1; continue
		OS.set_environment("CS15_CUFF_HAND_PROBE", "1" if wid == "knife" else "")
		OS.set_environment("CS15_T_ARM_OFFSET_PROBE", "armhand" if wid == "knife" else "")
		player._rebuild_viewmodel(wid)
		var root := player._vm_model_root
		var label := "knife_" + id if wid == "knife" else wid
		if root == null or not root.has_meta("archi_source_sleeves") or player._vm_anim == null:
			failures += 1; push_error("Motion review missing cosmetics " + label); continue
		var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
		assembly.set_process(false)
		var requested := ["idle", "draw", "inspect", "slash1", "stab"] if wid == "knife" else ["idle", "draw", "inspect", "shoot", "reload"]
		for clip in requested:
			if not player._vm_anim.has_animation(clip):
				print("MOTION CLIP UNAVAILABLE ", label, "/", clip)
				continue
			var animation := player._vm_anim.get_animation(clip)
			for fraction in [0.0, 0.5, 0.9]:
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(animation.length * float(fraction), true)
				assembly.adapter.sync_pose()
				var name := "jointmotion_%s_%s_%02d" % [label, clip, int(fraction * 100)]
				if not archi_skin_is_finite(root): failures += 1; push_error("Invalid glove skin " + name)
				await capture(player, name, true)
	OS.set_environment("CS15_CUFF_HAND_PROBE", "")
	OS.set_environment("CS15_T_ARM_OFFSET_PROBE", "")
	print("CLEAN RENDER CAPTURE: ", captured, " motion review images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_all_archi(player: PlayerController) -> void:
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	player.class_id = "sas"
	player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for wid in GameData.weapons:
		if wid == "knife": continue
		await capture_all_archi_weapon(player, wid, wid)
	for raw in GameData.get_knife_options():
		var id := String((raw as Dictionary).get("id", ""))
		if not GameData.select_knife(id):
			push_error("Knife selection failed: " + id)
			failures += 1
			continue
		await capture_all_archi_weapon(player, "knife", "knife_" + id)
	print("CLEAN RENDER CAPTURE: ", captured, " all-weapon Archi images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

func capture_all_archi_weapon(player: PlayerController, wid: String, label: String) -> void:
	player._rebuild_viewmodel(wid)
	if player._vm_model_root == null or not player._vm_model_root.has_meta("archi_gloves_experimental") or not player._vm_model_root.has_meta("archi_source_sleeves") or player._vm_anim == null:
		push_error("Archi gloves or source sleeves missing: " + label)
		failures += 1
		return
	var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
	assembly.set_process(false)
	if not player._vm_anim.has_animation("idle"):
		push_error("Idle animation missing: " + label)
		failures += 1
		return
	player._vm_anim.play("idle")
	player._vm_anim.pause()
	player._vm_anim.seek(player._vm_anim.get_animation("idle").length * 0.5, true)
	assembly.adapter.sync_pose()
	if not archi_skin_is_finite(player._vm_model_root):
		push_error("Invalid Archi skin vertices: " + label)
		failures += 1
	await capture(player, "all_archi_" + label + "_idle")

func capture_alternative_arms(player: PlayerController) -> void:
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	player.class_id = "sas"
	player.team = "CT"
	GameData.right_hand = true
	GameData.select_glove("amphibious_ft")
	for variant in ["archi", "gdquest", "wrad", "cs2_sport", "css"]:
		OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "1" if variant == "archi" else "0")
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly"):
				push_error("Alternative arm test: missing weapon rig " + wid)
				failures += 1; continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			assembly.set_process(false)
			if variant == "archi":
				if not player._vm_model_root.has_meta("archi_gloves_experimental"):
					push_error("Actual Archi runtime did not install: " + wid)
					failures += 1; continue
				var archi_clips := ["idle"] if wid == "ak47" else ["idle", "inspect"]
				for clip in archi_clips:
					if player._vm_anim == null or not player._vm_anim.has_animation(clip):
						push_error("Missing Archi review clip " + wid + "/" + clip)
						failures += 1; continue
					var samples := [0.0, 0.25, 0.5, 0.75, 0.9] if clip == "inspect" else [0.0, 0.5]
					for fraction in samples:
						player._vm_anim.play(clip); player._vm_anim.pause()
						player._vm_anim.seek(player._vm_anim.get_animation(clip).length * float(fraction), true)
						assembly.adapter.sync_pose()
						var label := "alternative_%s_%s_%s_t%02d" % [variant, wid, clip, int(round(float(fraction) * 100.0))]
						if not archi_skin_is_finite(player._vm_model_root):
							push_error("Invalid Archi skin vertices: " + label)
							failures += 1
						await capture(player, label)
						if is_equal_approx(float(fraction), 0.5):
							await capture_archi_angle(player, assembly, label, "R", "front", Vector3(0.15, 0.08, 0.22))
							await capture_archi_angle(player, assembly, label, "R", "side", Vector3(-0.22, 0.04, 0.05))
							await capture_archi_angle(player, assembly, label, "R", "top", Vector3(0.0, 0.23, 0.05))
							if wid == "ak47": await capture_archi_angle(player, assembly, label, "L", "front", Vector3(0.15, 0.08, 0.22))
				continue
			var instances: Array[MeshInstance3D] = []
			CleanViewAssembly.meshes(assembly, instances)
			for old in instances: old.visible = false
			assembly.adapter.sources.clear()
			var packed := load("res://assets/models/alternative_arms/" + variant + ".glb") as PackedScene
			if packed == null:
				push_error("Alternative arm test: cannot load " + variant)
				failures += 1; continue
			var candidate := packed.instantiate() as Node3D
			assembly.add_child(candidate)
			var rig := CleanViewAssembly.find_rig(candidate)
			if rig == null or not assembly.adapter.add_source(rig, assembly.presentation_mirrored, false):
				push_error("Alternative arm test: unable to calibrate " + variant + "/" + wid)
				failures += 1; continue
			instances.clear()
			CleanViewAssembly.meshes(candidate, instances)
			for mesh in instances:
				mesh.layers = 4
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mesh.extra_cull_margin = 2.0
			var clips := ["idle"] if wid == "ak47" else ["idle", "inspect"]
			for clip in clips:
				if player._vm_anim == null or not player._vm_anim.has_animation(clip):
					push_error("Missing alternative test clip " + wid + "/" + clip)
					failures += 1; continue
				player._vm_anim.play(clip); player._vm_anim.pause()
				player._vm_anim.seek(player._vm_anim.get_animation(clip).length * 0.5, true)
				assembly.adapter.sync_pose()
				await capture(player, "alternative_%s_%s_%s" % [variant, wid, clip])
				if wid == "knife": await capture_hand_detail(player, assembly, "alternative_%s_%s_%s" % [variant, wid, clip], "R")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	print("CLEAN RENDER CAPTURE: ", captured, " alternative images; ", failures, " errors; visual review required")
	get_tree().quit(1 if failures else 0)

# CPU skin sanity check, not an intersection/continuity or visual quality test.
func archi_skin_is_finite(root: Node3D) -> bool:
	var audit := preload("res://tests/CleanWeaponSurfaceAudit.gd").new()
	var count := 0
	for mesh in SportGloves._find_meshes(root):
		if not (mesh.has_meta("archi_glove") or mesh.has_meta("archi_sleeve")) or not mesh.visible: continue
		for surface in mesh.mesh.get_surface_count():
			var vertices: PackedVector3Array = audit.skin_vertices(mesh, mesh.mesh.surface_get_arrays(surface))
			if vertices.is_empty(): audit.free(); return false
			for v in vertices:
				if not v.is_finite(): audit.free(); return false
			count += vertices.size()
	audit.free()
	print("ARCHI FINITE SKIN VERTICES ", count)
	return count > 0

# Independent close-up camera. Side labels refer to weapon skeleton bone names,
# and the actual presented view can be mirrored by the SubViewportContainer.
func capture_archi_angle(player: PlayerController, assembly: CleanViewAssembly, label: String, side: String, angle: String, offset: Vector3) -> void:
	var target := assembly.adapter.target
	var wrist := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("hand_" + side))
	var middle := CleanHandRetarget.target_bone(target, CleanHandRetarget.target_name("finger_middle_0_" + side))
	if wrist < 0 or middle < 0:
		push_error("Missing Archi camera target " + side)
		failures += 1; return
	var center := (target.global_transform * target.get_bone_global_pose(wrist).origin + target.global_transform * target.get_bone_global_pose(middle).origin) * 0.5
	var camera := Camera3D.new()
	camera.cull_mask = 4; camera.near = 0.01; camera.far = 10.0; camera.fov = 45.0
	player._vm_viewport.add_child(camera)
	camera.global_position = center + player._vm_camera.global_basis * offset
	camera.look_at(center, player._vm_camera.global_basis.y)
	camera.make_current()
	await capture(player, label + "_" + side.to_lower() + "_" + angle)
	player._vm_camera.make_current()
	camera.queue_free()
