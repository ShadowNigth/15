extends Node3D
## Samples every clip on four viewmodels against all nine source skeletons.
## This is a numerical test, not a visual or contact test.
var checks := 0
var failures := 0
var clips := 0
func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20: push_error(message)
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
		var target := (load("res://assets/models/weapons/" + weapon + ".glb") as PackedScene).instantiate() as Node3D
		add_child(target)
		var rig := find_rig(target)
		var player := find_player(target)
		expect(rig != null and player != null, "missing rig or animation player " + weapon)
		if rig == null or player == null: target.free(); continue
		for model in ["glove/5030", "glove/5033", "agent/5105", "agent/5200", "agent/5308", "agent/5401", "agent/5500", "agent/5600", "agent/5601"]:
			var source := (load("res://assets/models/clean_arms/" + model + ".glb") as PackedScene).instantiate() as Node3D
			add_child(source)
			var source_rig := find_rig(source)
			var adapter := CleanHandRetarget.new()
			add_child(adapter)
			adapter.target = rig
			if not adapter.add_source(source_rig, String(model).begins_with("glove/")):
				expect(false, "failed calibration " + weapon + "/" + model)
				adapter.free(); source.free(); continue
			var count := 0
			for clip in player.get_animation_list():
				var animation := player.get_animation(clip)
				if animation.length <= 0.0: continue
				count += 1
				clips += 1
				player.play(clip); player.pause()
				for phase in [0.0, 0.5, 0.95]:
					player.seek(animation.length * phase, true)
					adapter.sync_pose()
					for driver in adapter.sources[0].drivers:
						var pose := source_rig.get_bone_global_pose(driver.source)
						expect(pose.origin.is_finite() and is_finite(pose.basis.determinant()) and absf(pose.basis.determinant()) > 0.000001, "invalid pose " + weapon + "/" + model + "/" + String(clip))
			expect(count > 0, "no clips " + weapon)
			adapter.free(); source.free()
		target.free()
	print("CLEAN ALL CLIPS AUDIT: ", clips, " model/clip combinations; ", checks, " checks; ", failures, " failures")
	get_tree().quit(1 if failures else 0)
