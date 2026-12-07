extends Node3D
## Real PlayerController wiring in a stripped headless project; not a visual test.
var checks := 0
var failures := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
func _ready() -> void: run.call_deferred()
func run() -> void:
	RoundManager.set_process(false)
	var previous := OS.get_environment(CleanViewRuntime.ENVIRONMENT_FLAG)
	var player := PlayerController.new()
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.weapon_ctrl.set_process(false)
	player.team = "CT"
	player.class_id = "sas"
	for finish in ["classic", "amphibious_ft", "5033_10078"]:
		expect(GameData.select_glove(finish), "missing selection " + finish)
		for wid in ["ak47", "glock18", "awp", "knife"]:
			OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
			player._rebuild_viewmodel(wid)
			var root := player._vm_model_root
			expect(root != null, "missing viewmodel " + wid)
			if root == null: continue
			expect(root.has_meta("clean_view_assembly"), "experimental rig not installed " + wid + "/" + finish)
			if not root.has_meta("clean_view_assembly"): continue
			var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
			expect(assembly != null and is_instance_valid(assembly.adapter), "missing assembly")
			expect(player._vm_anim != null, "missing existing animation")
			if player._vm_anim != null and player._vm_anim.has_animation("idle"):
				player._vm_anim.play("idle")
				player._vm_anim.seek(player._vm_anim.get_animation("idle").length * 0.5, true)
				assembly.adapter.sync_pose()
			for source in assembly.adapter.sources:
				for driver in source.drivers:
					var pose: Transform3D = source.rig.get_bone_global_pose(driver.source)
					expect(pose.origin.is_finite(), "invalid posed source")
	# A mirrored SubViewport changes the displayed handedness. Exercise both
	# preferences against both an authored legacy and a native knife model.
	var previous_hand := GameData.right_hand
	OS.set_environment("CLEAN_EXPERIMENTAL_SWAP_HANDS", "")
	GameData.select_glove("amphibious_ft")
	for right in [true, false]:
		GameData.right_hand = right
		for wid in ["ak47", "knife"]:
			player._rebuild_viewmodel(wid)
			if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly"):
				expect(false, "missing mirror test rig " + wid)
				continue
			var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
			var mirrored := player._vm_container.scale.x < 0.0
			expect(assembly.presentation_mirrored == mirrored, "presentation mirror not passed to assembly")
			for source in assembly.adapter.sources:
				if source.is_glove: expect(source.swap_hands == mirrored, "glove mapping does not account for mirror")
	# A selected Sport finish installs Archi without environment flags in normal play.
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	GameData.select_glove("amphibious_ft")
	player._rebuild_viewmodel("ak47")
	expect(player._vm_model_root != null and player._vm_model_root.has_meta("archi_gloves_experimental"), "default Sport selection did not install Archi")
	expect(player._vm_model_root != null and player._vm_model_root.has_meta("archi_source_sleeves"), "default Sport selection did not install source sleeves")
	expect(player._vm_model_root.get_meta("archi_sleeve_family", "") == "ct", "default Sport selection did not install CT sleeves")
	expect(player._vm_model_root.has_meta("archi_cuff_radial_fit"), "default cuff fit missing")
	var source_root := player._vm_model_root
	var source_assembly := source_root.get_meta("clean_view_assembly") as CleanViewAssembly
	expect(not source_assembly.is_processing(), "hidden clean rigs should not retarget each frame")
	if OS.get_environment("CLEAN_RETARGET_BENCHMARK") == "1":
		var start_usec := Time.get_ticks_usec()
		for i in 200: source_assembly.adapter.sync_pose()
		var elapsed := Time.get_ticks_usec() - start_usec
		print("CLEAN RETARGET BENCHMARK: 200 previously unnecessary updates in ", snappedf(elapsed / 1000.0, 0.01), " ms (headless CPU, not FPS)")
	var source_meshes: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(source_root, source_meshes)
	var visible_source_sleeves := 0
	for mesh in source_meshes:
		if mesh.has_meta("archi_glove") or mesh.has_meta("archi_sleeve"):
			expect(not preload("res://tests/CleanWeaponSurfaceAudit.gd").is_weapon_mesh(mesh), "cosmetic falsely classified as weapon geometry")
		if mesh.has_meta("archi_sleeve") and mesh.visible:
			visible_source_sleeves += 1
			var material := mesh.get_active_material(0) as BaseMaterial3D
			expect(material != null and material.albedo_texture != null and material.roughness >= 0.79 and material.metallic == 0.0, "source sleeve material was restyled as weapon")
			expect(material != null and material.albedo_texture != null and material.albedo_texture.resource_path.ends_with("/archi_sleeves/sleeve.png"), "source sleeve is not the CT texture")
		if mesh.get_meta("clean_part", "") == "agent": expect(not mesh.visible, "old sleeves remain visible")
	expect(visible_source_sleeves > 0, "source sleeves not visible")
	expect(not preload("res://scripts/rebuild/ArchiSportGloves.gd").install_source_sleeves(source_root, "v_missing_test", source_assembly), "missing sleeve must not install")
	OS.set_environment("CS15_ARCHI_SLEEVES", "0")
	player._rebuild_viewmodel("knife")
	expect(not player._vm_model_root.has_meta("archi_source_sleeves"), "sleeve opt-out ignored")
	expect(not player._vm_model_root.has_meta("archi_cuff_radial_fit"), "cuff fit applied without source sleeves")
	var fallback_assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
	expect(fallback_assembly.is_processing(), "visible fallback sleeves must keep retargeting")
	OS.set_environment("CS15_ARCHI_SLEEVES", "")
	player._rebuild_viewmodel("knife")
	expect(player._vm_model_root.has_meta("archi_source_sleeves"), "knife source sleeves not installed")
	expect(player._vm_model_root.get_meta("archi_sleeve_family", "") == "ct", "knife did not install CT sleeves")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	# Archi must fall back safely when the converted asset
	# is absent from this reduced test project.
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "1")
	for wid in ["ak47", "knife", "glock18"]:
		player._rebuild_viewmodel(wid)
		expect(player._vm_model_root != null and player._vm_model_root.has_meta("clean_view_assembly"), "missing clean rig in Archi test")
		if player._vm_model_root != null:
			var asset_exists := ResourceLoader.exists("res://assets/models/sport_gloves/v_" + wid + ".glb")
			expect(player._vm_model_root.has_meta("archi_gloves_experimental") == asset_exists, "incorrect Archi install/fallback for " + wid)
	# Compare normal installed skin to original: only the two cuff binds change.
	# The knife gets radial scaling only; AK retains its 180 degree turn first.
	for wid in ["ak47", "knife"]:
		player._rebuild_viewmodel(wid)
		var root := player._vm_model_root
		var target := (root.get_meta("clean_view_assembly") as CleanViewAssembly).adapter.target
		var installed_mesh: MeshInstance3D
		for mesh in SportGloves._find_meshes(root):
			if mesh.has_meta("archi_glove"): installed_mesh = mesh; break
		var packed := load("res://assets/models/sport_gloves/v_" + wid + ".glb") as PackedScene
		var original_scene := packed.instantiate()
		var original_meshes := SportGloves._find_meshes(original_scene)
		expect(installed_mesh != null and not original_meshes.is_empty(), "missing Archi binding test mesh " + wid)
		if installed_mesh != null and not original_meshes.is_empty():
			var original := SportGloves._mapped_skin(original_meshes[0].skin, target)
			var expected := original.duplicate() as Skin
			if wid == "ak47": preload("res://scripts/rebuild/ArchiSportGloves.gd").flip_twist_binds(expected, target)
			preload("res://scripts/rebuild/ArchiSportGloves.gd").shrink_cuff_binds(expected, target, 0.9)
			var changed_binds := 0
			for i in original.get_bind_count():
				var name := String(target.get_bone_name(original.get_bind_bone(i))).to_lower()
				var differs := not installed_mesh.skin.get_bind_pose(i).is_equal_approx(original.get_bind_pose(i))
				if differs: changed_binds += 1
				expect(differs == name.ends_with("_foretwist"), "unexpected bind change for " + wid + "/" + name)
				expect(installed_mesh.skin.get_bind_pose(i).is_equal_approx(expected.get_bind_pose(i)), "unexpected transform for " + wid + "/" + name)
			expect(changed_binds == 2, "unexpected cuff bind count for " + wid)
		original_scene.free()
	# Cuff experiment must retain each foretwist bind's rest-space transform.
	for wid in ["ak47", "knife"]:
		player._rebuild_viewmodel(wid)
		var root := player._vm_model_root
		var target := (root.get_meta("clean_view_assembly") as CleanViewAssembly).adapter.target
		var mesh: MeshInstance3D
		for item in SportGloves._find_meshes(root):
			if item.has_meta("archi_glove"): mesh = item; break
		if mesh == null: expect(false, "missing cuff test mesh"); continue
		var original := mesh.skin
		var stabilized := original.duplicate() as Skin
		var changed: int = preload("res://scripts/rebuild/ArchiSportGloves.gd").stabilize_cuff_binds(stabilized, target)
		expect(changed == 2, "expected two cuff binds " + wid)
		for i in original.get_bind_count():
			var before := original.get_bind_bone(i)
			var after := stabilized.get_bind_bone(i)
			var name := String(target.get_bone_name(before)).to_lower()
			if name.ends_with("_foretwist"):
				expect(target.get_bone_global_rest(before) * original.get_bind_pose(i) == target.get_bone_global_rest(after) * stabilized.get_bind_pose(i) or (target.get_bone_global_rest(before) * original.get_bind_pose(i)).is_equal_approx(target.get_bone_global_rest(after) * stabilized.get_bind_pose(i)), "cuff rest transform changed")
			else:
				expect(before == after and original.get_bind_pose(i).is_equal_approx(stabilized.get_bind_pose(i)), "non-cuff bind changed")
	# Radial diagnostic is cuff-only and keeps every hand/finger bind intact.
	player._rebuild_viewmodel("knife")
	var shrink_root := player._vm_model_root
	var shrink_target := (shrink_root.get_meta("clean_view_assembly") as CleanViewAssembly).adapter.target
	for item in SportGloves._find_meshes(shrink_root):
		if not item.has_meta("archi_glove"): continue
		var original_skin := item.skin
		var altered := original_skin.duplicate() as Skin
		expect(preload("res://scripts/rebuild/ArchiSportGloves.gd").shrink_cuff_binds(altered, shrink_target, 0.9) == 2, "expected two cuff shrink binds")
		for i in original_skin.get_bind_count():
			var name := String(shrink_target.get_bone_name(original_skin.get_bind_bone(i))).to_lower()
			expect(original_skin.get_bind_bone(i) == altered.get_bind_bone(i), "cuff shrink changed bind bone")
			if not name.ends_with("_foretwist"):
				expect(original_skin.get_bind_pose(i).is_equal_approx(altered.get_bind_pose(i)), "cuff shrink changed hand or finger bind")
	# Check that the diagnostic only modifies foretwist inverse binds.
	player._rebuild_viewmodel("ak47")
	var archi_mesh: MeshInstance3D
	for mesh in SportGloves._find_meshes(player._vm_model_root):
		if mesh.has_meta("archi_glove"): archi_mesh = mesh; break
	expect(archi_mesh != null, "missing Archi mesh for cuff diagnostic")
	if archi_mesh != null:
		var original_skin := archi_mesh.skin
		var altered := original_skin.duplicate() as Skin
		var target := (player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly).adapter.target
		var changed: int = preload("res://scripts/rebuild/ArchiSportGloves.gd").flip_twist_binds(altered, target)
		expect(changed == 2, "expected one foretwist bind per hand")
		for i in altered.get_bind_count():
			var bone_name := String(target.get_bone_name(altered.get_bind_bone(i))).to_lower()
			if not bone_name.ends_with("_foretwist"):
				expect(altered.get_bind_pose(i).is_equal_approx(original_skin.get_bind_pose(i)), "non-cuff bind was modified")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "0")
	GameData.right_hand = true
	player._rebuild_viewmodel("knife")
	if player._vm_model_root == null or not player._vm_model_root.has_meta("clean_view_assembly"):
		expect(false, "missing rig for surface probe")
	else:
		var assembly := player._vm_model_root.get_meta("clean_view_assembly") as CleanViewAssembly
		player._vm_anim.play("inspect"); player._vm_anim.pause()
		player._vm_anim.seek(player._vm_anim.get_animation("inspect").length * 0.5, true)
		assembly.adapter.sync_pose()
		var probe: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife")
		print("SURFACE PROBE RESULT ", probe)
		expect(not probe.has("error"), "surface probe could not inspect real viewmodel: " + str(probe))
		if not probe.has("error"):
			expect(probe.samples > 0 and probe.rotations > 0 and is_finite(probe.after_mm), "surface probe has no valid samples: " + str(probe))
		assembly.adapter.sync_pose()
		var guided: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", true)
		print("GUIDED SURFACE PROBE RESULT ", guided)
		expect(not guided.has("error") and guided.get("samples", 0) > 0, "guided surface probe missing samples")
		if not guided.has("error") and guided.get("samples", 0) > 0:
			expect(guided.after_mm <= guided.before_mm + 0.01, "guided fit moved farther from its fixed goals")
		assembly.adapter.sync_pose()
		var regional: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, true)
		print("REGIONAL SURFACE PROBE RESULT ", regional)
		expect(not regional.has("error") and regional.get("samples", 0) == 5, "regional fit must evaluate all five fingers")
		if not regional.has("error") and regional.get("samples", 0) > 0:
			expect(regional.after_mm <= regional.before_mm + 0.01, "regional fit moved farther from fixed goals")
		assembly.adapter.sync_pose()
		var left := player._vm_camera.global_basis.x * (1.0 if player._vm_container.scale.x < 0.0 else -1.0)
		var directional: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, false, left)
		print("KNIFE LEFTWARD PROBE RESULT ", directional)
		expect(not directional.has("error") and directional.get("samples", 0) == 4, "knife directional fit must evaluate four fingers")
		if directional.get("samples", 0) > 0:
			expect(directional.after_mm < directional.before_mm, "knife fingers did not move toward screen left")
		assembly.adapter.sync_pose()
		var curl: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, false, left, 0.04)
		print("KNIFE CURL PROBE RESULT ", curl)
		expect(not curl.has("error") and curl.get("samples", 0) == 4, "knife curl fit must evaluate four fingers")
		if curl.get("samples", 0) > 0:
			expect(curl.after_mm < curl.before_mm, "knife fingers did not move toward curl goals")
		assembly.adapter.sync_pose()
		var flex: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, false, left, 0.0, 35.0)
		print("KNIFE FLEX PROBE RESULT ", flex)
		expect(not flex.has("error") and flex.get("samples", 0) == 4 and is_finite(flex.get("after_mm", INF)), "knife joint flex probe failed")
		assembly.adapter.sync_pose()
		var deeper: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, false, left, 0.0, 80.0)
		print("KNIFE DEEP FLEX PROBE RESULT ", deeper)
		expect(not deeper.has("error") and deeper.get("samples", 0) == 4 and is_finite(deeper.get("after_mm", INF)), "deep flex probe failed")
		assembly.adapter.sync_pose()
		var tip: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").apply(player._vm_model_root, assembly, "knife", false, false, left, 0.0, 0.0, true)
		print("KNIFE TIP SURFACE PROBE RESULT ", tip)
		expect(not tip.has("error") and tip.get("samples", 0) == 4 and is_finite(tip.get("after_mm", INF)), "knife tip surface fit failed")
		var spacing: Dictionary = preload("res://tests/CleanSurfaceGripProbe.gd").close_finger_spacing(assembly)
		print("KNIFE SPACING PROBE RESULT ", spacing)
		expect(not spacing.has("error") and spacing.get("samples", 0) == 4 and spacing.get("rotations", 0) > 0, "finger spacing probe failed: " + str(spacing))
		if not spacing.has("error"):
			expect(spacing.after_mm < spacing.before_mm, "finger samples did not approach spacing targets")
	GameData.right_hand = previous_hand
	# Real, warm weapon switches with the heaviest arm-filtering agent.
	if OS.get_environment("CLEAN_EQUIP_BENCHMARK") == "1":
		player.team = "T"; player.class_id = "leet"
		OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
		GameData.select_glove("amphibious_ft")
		OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
		player._rebuild_viewmodel("ak47")
		await get_tree().process_frame
		var elapsed_usec := 0
		for i in 12:
			var before_usec := Time.get_ticks_usec()
			player._rebuild_viewmodel("knife" if i % 2 == 0 else "ak47")
			expect(player._vm_model_root.has_meta("archi_source_sleeves"), "benchmark did not use CT gloves")
			elapsed_usec += Time.get_ticks_usec() - before_usec
			await get_tree().process_frame
		print("CLEAN EQUIP BENCHMARK: 12 warm weapon switches; ", snappedf(elapsed_usec / 1000.0, 0.01), " ms (headless CPU)")
		player.team = "CT"; player.class_id = "sas"
	# Cached geometry must be reused without changing per-instance presentation.
	CleanViewAssembly.clear_agent_mesh_cache()
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	GameData.select_glove("amphibious_ft")
	player._rebuild_viewmodel("ak47")
	var first_agents: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(player._vm_model_root, first_agents)
	var first_mesh: Mesh
	for item in first_agents:
		if item.get_meta("clean_part", "") == "agent" and item.mesh != null:
			first_mesh = item.mesh; break
	expect(first_mesh != null and not CleanViewAssembly._agent_mesh_cache.is_empty(), "agent mesh cache was not populated")
	player._rebuild_viewmodel("knife")
	var second_agents: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(player._vm_model_root, second_agents)
	var second_mesh: Mesh
	for item in second_agents:
		if item.get_meta("clean_part", "") == "agent" and item.mesh != null:
			second_mesh = item.mesh; break
	expect(first_mesh != null and first_mesh == second_mesh, "repeated agent geometry was not reused")
	expect(CleanViewAssembly._agent_mesh_cache.size() <= CleanViewAssembly.AGENT_MESH_CACHE_LIMIT, "agent geometry cache exceeded its limit")
	expect(player._vm_model_root.get_meta("archi_sleeve_family", "") == "ct", "cached switch changed CT sleeves")
	CleanViewAssembly.clear_agent_mesh_cache()
	expect(CleanViewAssembly._agent_mesh_cache.is_empty(), "agent geometry cache did not clear")
	var synthetic_mesh := ArrayMesh.new()
	var synthetic_skin := Skin.new()
	for i in CleanViewAssembly.AGENT_MESH_CACHE_LIMIT + 3:
		CleanViewAssembly.remember_agent_mesh("test_" + str(i), synthetic_mesh, synthetic_skin, ArrayMesh.new())
	expect(CleanViewAssembly._agent_mesh_cache.size() == CleanViewAssembly.AGENT_MESH_CACHE_LIMIT, "agent cache eviction limit failed")
	expect(not CleanViewAssembly._agent_mesh_cache.has("test_0") and CleanViewAssembly._agent_mesh_cache.has("test_26"), "agent cache did not evict oldest entries")
	CleanViewAssembly.clear_agent_mesh_cache()
	# Disabled or invalid selections must retain the previous runtime.
	GameData.select_glove("classic")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "0")
	player._rebuild_viewmodel("ak47")
	expect(not player._vm_model_root.has_meta("clean_view_assembly"), "disabled path unexpectedly installed clean rig")
	expect(player._vm_model_root.has_meta("native_view_rig"), "disabled path lost current rig")
	GameData.selected_glove_id = "not_a_real_finish"
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "1")
	player._rebuild_viewmodel("ak47")
	expect(not player._vm_model_root.has_meta("clean_view_assembly"), "invalid selection installed clean rig")
	expect(player._vm_model_root.has_meta("native_view_rig"), "invalid selection failed to retain current rig")
	GameData.select_glove("classic")
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, previous)
	player.free()
	print("CLEAN PLAYER INTEGRATION: ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
