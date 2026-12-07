extends Node3D
## Real PlayerController skin/pose sanity test, not a grip or collision test.
var checks := 0
var failures := 0
var clips := 0
var models := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 25: push_error(message)
func _ready() -> void: run.call_deferred()
func run() -> void:
	OS.set_environment(CleanViewRuntime.ENVIRONMENT_FLAG, "")
	OS.set_environment("CS15_ARCHI_GLOVES_EXPERIMENTAL", "")
	OS.set_environment("CS15_ARCHI_SLEEVES", "")
	OS.set_environment("CS15_ARCHI_CUFF_RIGID_TEST", "")
	GameData.select_glove("amphibious_ft")
	GameData.right_hand = true
	RoundManager.set_process(false)
	var player := PlayerController.new()
	add_child(player)
	player.set_process(false); player.set_physics_process(false)
	player.set_process_unhandled_input(false); player.weapon_ctrl.set_process(false)
	player.team = "CT"; player.class_id = "sas"
	for wid in GameData.weapons:
		if wid != "knife": audit_model(player, wid, wid)
	for option in GameData.get_knife_options():
		var id := String((option as Dictionary).get("id", ""))
		if GameData.select_knife(id): audit_model(player, "knife", "knife/" + id)
		else: expect(false, "selection missing " + id)
	print("ARCHI ANIMATION AUDIT: ", models, " viewmodels; ", clips, " clips; ", checks, " checks; ", failures, " failures; poses not visually validated")
	get_tree().quit(1 if failures else 0)

func audit_model(player: PlayerController, wid: String, label: String) -> void:
	player._rebuild_viewmodel(wid)
	var root := player._vm_model_root
	expect(root != null and root.has_meta("archi_gloves_experimental") and root.has_meta("archi_source_sleeves") and player._vm_anim != null, "missing installed cosmetics or player " + label)
	if root == null or not root.has_meta("archi_source_sleeves") or player._vm_anim == null: return
	expect(root.get_meta("archi_hand_aligned", false), "hand-aligned arm/glove resources not selected " + label)
	models += 1
	var assembly := root.get_meta("clean_view_assembly") as CleanViewAssembly
	assembly.set_process(false)
	var rig := assembly.adapter.target
	var meshes: Array[MeshInstance3D] = []
	CleanViewAssembly.meshes(root, meshes)
	var selected: Array[MeshInstance3D] = []
	for mesh in meshes:
		if mesh.visible and (mesh.has_meta("archi_glove") or mesh.has_meta("archi_sleeve")):
			selected.append(mesh)
	expect(selected.size() >= 2, "missing visible skin " + label)
	var count := 0
	for clip in player._vm_anim.get_animation_list():
		var anim := player._vm_anim.get_animation(clip)
		if anim.length <= 0.0: continue
		count += 1; clips += 1
		player._vm_anim.play(clip); player._vm_anim.pause()
		for fraction in [0.0, 0.5, 0.95]:
			player._vm_anim.seek(anim.length * fraction, true)
			assembly.adapter.sync_pose()
			rig.force_update_all_bone_transforms()
			for mesh in selected: audit_mesh(mesh, rig, label + "/" + String(clip))
	expect(count > 0, "no clips " + label)

func audit_mesh(mesh: MeshInstance3D, rig: Skeleton3D, label: String) -> void:
	if mesh.mesh == null or mesh.skin == null:
		expect(false, "missing skin " + label); return
	var transforms: Array[Transform3D] = []
	for bind in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(bind)
		if bone < 0 or bone >= rig.get_bone_count(): expect(false, "invalid bind " + label); return
		var pose := rig.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind)
		if not pose.origin.is_finite() or not is_finite(pose.basis.determinant()): expect(false, "invalid pose " + label); return
		transforms.append(pose)
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if vertices.is_empty() or bones.is_empty() or bones.size() != weights.size() or bones.size() % vertices.size() != 0:
			expect(false, "invalid arrays " + label); continue
		var stride := bones.size() / vertices.size()
		for i in range(0, vertices.size(), maxi(1, vertices.size() / 16)):
			var p := Vector3.ZERO
			var total := 0.0
			for j in stride:
				var index := i * stride + j
				var weight := weights[index]
				if weight <= 0.00001: continue
				var bind := bones[index]
				if bind < 0 or bind >= transforms.size(): expect(false, "invalid vertex bind " + label); return
				p += (transforms[bind] * vertices[i]) * weight
				total += weight
			expect(p.is_finite() and absf(total - 1.0) < 0.01, "invalid sample " + label)
