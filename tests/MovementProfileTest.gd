extends Node3D
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[MOVEMENT] " + message)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	RoundManager.set_process(false)
	RoundManager.state = RoundManager.State.LIVE
	RoundManager.game_world = self
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 0.5, 100)
	collision.shape = box
	floor_body.position.y = -0.25
	floor_body.add_child(collision)
	add_child(floor_body)
	await get_tree().physics_frame
	for human in [true, false]:
		var actor: CSActor = PlayerController.new() if human else CSBot.new()
		add_child(actor)
		actor.set_team_and_class("CT" if human else "T", "sas" if human else "terror")
		actor.spawn_for_round(Vector3(0, 0.02, 0), 0, true)
		actor.set_process(false)
		actor.set_physics_process(false)
		actor.set_process_unhandled_input(false)
		actor.weapon_ctrl.set_physics_process(false)
		actor.weapon_ctrl.set_process(false)
		for tick in 20:
			await get_tree().physics_frame
			actor.apply_goldsrc_movement(Vector3.ZERO, false, false, false, 1.0 / 60)
		expect(actor.is_on_floor(), "GoldSrc actual floor contact")
		var supported_position := actor.global_position
		actor.global_position = Vector3(50.15, 0.03, 0)
		expect(actor._has_nearby_step_support(), "capsule edge support found when centre ray misses")
		actor.global_position = Vector3(50.6, 0.03, 0)
		expect(not actor._has_nearby_step_support(), "no support beyond capsule footprint")
		actor.global_position = Vector3(0, 0.8, 0)
		expect(not actor._has_nearby_step_support(), "airborne actor cannot step on a distant floor")
		actor.global_position = supported_position

		actor.velocity = Vector3(4, 0, 0)
		actor.stamina_factor = 1.0
		var max_speed := actor.weapon_ctrl.get_max_speed_gs() * GameData.SCALE
		var expected_x := 4.0 * (1.0 - CSActor.FRICTION / 60.0) - CSActor.GROUND_ACCEL * max_speed / 60.0
		await get_tree().physics_frame
		actor.apply_goldsrc_movement(Vector3.LEFT, false, false, false, 1.0 / 60)
		expect(absf(actor.velocity.x - expected_x) < 0.001, "GoldSrc real actor selects correct equations")
		expect(is_equal_approx(actor._capsule.height, CSActor.STAND_HEIGHT), "movement hull unchanged")
		actor.velocity = Vector3.ZERO
		for tick in 60:
			await get_tree().physics_frame
			actor.apply_goldsrc_movement(Vector3.RIGHT, false, false, false, 1.0 / 60)
		expect(absf(actor.velocity.x - max_speed) < 0.01, "GoldSrc live grounded acceleration reaches weapon speed")
		actor.stamina_factor = 1.0
		await get_tree().physics_frame
		actor.apply_goldsrc_movement(Vector3.ZERO, true, false, false, 1.0 / 60)
		var jump_speed := CSActor.JUMP_VEL_MPS
		expect(absf(actor.velocity.y - jump_speed) < 0.01, "GoldSrc jump impulse selected")
		# The next move is airborne: GoldSrc caps the projected air wish speed.
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		await get_tree().physics_frame
		actor.apply_goldsrc_movement(Vector3.RIGHT, false, false, false, 1.0 / 60)
		var expected_air := minf(30.0 * GameData.SCALE, CSActor.AIR_ACCEL * max_speed / 60.0)
		expect(absf(actor.velocity.x - expected_air) < 0.001, "GoldSrc airborne acceleration")
		expect(absf(actor.velocity.y - (jump_speed - CSActor.GRAVITY_MPS2 / 60.0)) < 0.001, "GoldSrc airborne gravity")
		actor.position = Vector3(0, 20, 0)
		actor._corpse_vel = Vector3.ZERO
		actor._tick_corpse_grounding(1.0 / 60)
		expect(actor._corpse_vel.y < 0 and actor.position.y < 20, "GoldSrc corpse actually falls")
		actor.free()
	var grenade := GrenadeProjectile.new()
	add_child(grenade)
	grenade.set_physics_process(false)
	grenade.position = Vector3(0, 20, 0)
	grenade.velocity = Vector3(4, 0, 0)
	grenade._physics_process(1.0 / 60)
	var grenade_gravity := 21.0
	expect(absf(grenade.velocity.y + grenade_gravity / 60.0) < 0.001, "GoldSrc real grenade gravity")
	expect(grenade.position.x > 0, "real grenade keeps horizontal flight")
	grenade.free()
	var drop := DroppedWeapon.new()
	add_child(drop)
	drop.set_physics_process(false)
	drop.position = Vector3(0, 20, 0)
	drop._vel = Vector3(4, 0, 0)
	drop._step_swept_physics(get_world_3d().direct_space_state, 1.0 / 60)
	var drop_gravity := 21.5
	expect(absf(drop._vel.y + drop_gravity / 60.0) < 0.001, "GoldSrc real equipment gravity")
	expect(drop.position.y < 20, "real equipment falls through swept path")
	drop.free()

	var menu := load("res://scenes/MainMenu.tscn").instantiate() as MainMenu
	add_child(menu)
	var value := menu.find_child("MovementProfile", true, false)
	expect(value is Label and not value is OptionButton, "movement is not a selectable profile")
	if value is Label: expect((value as Label).text.contains("GoldSrc"), "menu identifies GoldSrc")
	menu.free()
	print("[MOVEMENT] ", "PASS: " if failures == 0 else "FAIL: ", checks, " checks, ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
