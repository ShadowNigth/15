extends Node3D
## Inspects authored weapon finger motion. Does not assess weapon contact.
func find_rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node
	for child in node.get_children():
		var found := find_rig(child)
		if found: return found
	return null
func find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var found := find_player(child)
		if found: return found
	return null
func _ready() -> void: run.call_deferred()
func run() -> void:
	for weapon in ["v_ak47", "v_glock18", "v_awp", "v_knife"]:
		var root := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate()
		add_child(root)
		var rig := find_rig(root)
		var anim := find_player(root)
		for clip in ["idle", "inspect", "reload"]:
			if not anim.has_animation(clip): continue
			anim.play(clip); anim.pause()
			anim.seek(anim.get_animation(clip).length * 0.5, true)
			rig.force_update_all_bone_transforms()
			for side in ["L", "R"]:
				var angles := []
				for finger in ["index", "middle", "ring", "pinky"]:
					for segment in 3:
						var name := CleanHandRetarget.target_name("finger_%s_%s_%s" % [finger, segment, side])
						var id := CleanHandRetarget.target_bone(rig, name)
						if id < 0: continue
						var rest := rig.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion()
						var pose := rig.get_bone_pose_rotation(id)
						angles.append(snappedf(rad_to_deg(rest.angle_to(pose)), 0.1))
				print("CLEAN ANIM ROTATIONS: ", weapon, " ", clip, " ", side, " degrees=", angles)
		root.free()
	get_tree().quit()
