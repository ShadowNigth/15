extends Node3D
var checks := 0
var failures := 0
func expect(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[HUD CS2] " + text)
func settle(frames: int = 6) -> void:
	for i in frames: await get_tree().process_frame
func capture(name: String) -> void:
	var dir := OS.get_environment("HUD_CS2_CAPTURE_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dir)
	await settle(20)
	RenderingServer.force_draw(false)
	expect(get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png")) == OK, "capture " + name)
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.size = Vector2i(1280, 720)
	UICustomization.hud.clear()
	UICustomization.reset_hud_appearance()
	RoundManager.set_process(false)
	RoundManager.state = RoundManager.State.LIVE
	RoundManager.state_timer = 88
	# A small neutral test range provides contrast; gameplay and HUD are real nodes.
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.28, 0.38, 0.46)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.78, 0.72)
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	for spec in [[Vector3(0, -0.2, -5), Vector3(24, 0.4, 25), Color(0.46, 0.40, 0.31)], [Vector3(0, 2, -12), Vector3(24, 4, 0.4), Color(0.62, 0.55, 0.43)], [Vector3(-4, 1, -7), Vector3(2, 2, 2), Color(0.38, 0.34, 0.27)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = spec[1]
		mesh.mesh = box
		mesh.position = spec[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec[2]
		mesh.material_override = mat
		add_child(mesh)
	var player := PlayerController.new()
	add_child(player)
	player.set_team_and_class("CT", "urban")
	player.spawn_for_round(Vector3.ZERO, 0, true)
	player.set_process(false)
	player.set_physics_process(false)
	player.graffiti_sprayer._notice_time = 0.0
	player.weapon_ctrl.set_process(false)
	player.weapon_ctrl.set_physics_process(false)
	# Populate the reference-style 5v5 strip with real actors in this test scene.
	for spec in [["CT", "gsg9"], ["CT", "sas"], ["CT", "gign"], ["CT", "urban"], ["T", "leet"], ["T", "arctic"], ["T", "terror"], ["T", "guerilla"], ["T", "leet"]]:
		var actor := CSActor.new()
		actor.team = spec[0]
		actor.class_id = spec[1]
		actor.is_alive = true
		add_child(actor)
		actor.position = Vector3(200, 0, 200)
		actor.set_physics_process(false)
		actor.set_process(false)
		actor.weapon_ctrl.set_physics_process(false)
		actor.weapon_ctrl.set_process(false)
	var hud := CSHud.new()
	add_child(hud)
	hud.bind_player(player)
	player.money = 1400
	player.health = 100
	player.armor = 100
	player.has_helmet = true
	player.weapon_ctrl.give_weapon("m4a1", 30, 90)
	player.weapon_ctrl.equip_weapon_by_id("m4a1")
	hud._on_money(1400, 0)
	hud._on_hp_armor(100, 100, true)
	hud._on_ammo_updated(30, 90)
	await settle()
	expect(hud.layout_elements.size() == 10, "editor layout groups preserved")
	expect(RoundManager.actors.size() == 10, "scoreboard receives the 5v5 actor roster")
	expect(hud._money_label.text == "$1400", "money displayed")
	expect(hud._hp_icon.texture != null and hud._ap_icon.texture != null, "health and armor icons loaded")
	expect(hud._inv_icons[0].texture != null and hud._inv_icons[2].texture != null, "weapon and knife icons loaded")
	expect(hud._hp_label.text == "100" and hud._armor_label.text == "100", "vitals displayed")
	expect(hud._ammo_label.text == "30" and hud._ammo_reserve_label.text.contains("90"), "ammo displayed")
	expect(hud._ammo_bullet.get_parent().visible, "bullet mark appears for firearms")
	expect(hud._killcards.team == "CT", "medal follows CT team")
	expect(not hud._hp_icon.visible, "health number has no extra glyph")
	expect(absf(hud._ammo_label.global_position.x / 1280.0 - 0.63) < 0.03, "ammunition is beside the central medal")
	expect(hud._armor_label.global_position.x > 1100, "armor is on the right")
	expect(hud._inv_icons[0].global_position.x > 1100, "inventory is on the right")
	await capture("hud_cs2")
	var dir := OS.get_environment("HUD_CS2_CAPTURE_DIR")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		var crop := get_viewport().get_texture().get_image().get_region(Rect2i(365, 640, 570, 80))
		expect(crop.save_png(dir.path_join("hud_detalle_ct.png")) == OK, "capture CT detail")
	player.team = "T"
	await settle()
	expect(hud._killcards.team == "T", "medal follows T team")
	await capture("hud_cs2_t")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		var crop := get_viewport().get_texture().get_image().get_region(Rect2i(365, 640, 570, 80))
		expect(crop.save_png(dir.path_join("hud_detalle_t.png")) == OK, "capture T detail")
	player.team = "CT"
	await settle()
	var cards := hud._killcards
	cards.set_process(false) # Freeze a real signal-driven animation for repeatable captures.
	var my_name := String(player.actor_name)
	RoundManager.kill_detailed.emit(my_name, "CT", "Compañero", "CT", "m4a1", false, {})
	expect(cards.kills == 0 and cards._beam_intensity() == 0.0, "team kill does not trigger effect")
	RoundManager.kill_detailed.emit(my_name, "CT", "Enemigo", "T", "m4a1", false, {})
	expect(cards.kills == 1 and cards.cards.size() == 1 and cards.flash_age == 0.0, "enemy kill triggers card and beam")
	cards._process(0.25)
	expect(cards._beam_intensity() > 0.8, "beam reaches full brightness")
	var triangle := cards._beam_triangle(100, 20, 220, -58, 58)
	expect(triangle.size() == 3 and triangle[0] == Vector2(100, 20), "beam layers converge at the tip")
	expect(triangle[1] == Vector2(158, 220) and triangle[2] == Vector2(42, 220), "beam base is wider than its tip")
	var tail := cards._beam_tail_points(100, 220, 255, -58, 58)
	expect(tail[0] == triangle[2] and tail[1] == triangle[1], "halo tail joins the beam without a gap")
	expect(tail[2].y > tail[1].y and tail[3].y > tail[0].y, "beam continues below the emblem before fading")
	await capture("killcard_haz_ct")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		var effect_crop := get_viewport().get_texture().get_image().get_region(Rect2i(465, 400, 350, 320))
		expect(effect_crop.save_png(dir.path_join("killcard_detalle_ct.png")) == OK, "capture beam detail")
	cards._process(cards.FLASH_DUR)
	expect(cards._beam_intensity() == 0.0 and cards.kills == 1, "beam fades but card persists")
	RoundManager.kill_detailed.emit(my_name, "CT", "Enemigo 2", "T", "m4a1", false, {})
	expect(cards.kills == 2 and cards.flash_age == 0.0, "subsequent enemy kill retriggers beam")
	cards._process(0.25)
	await capture("killcard_doble")
	cards.reset_round()
	expect(cards.kills == 0 and cards.cards.is_empty() and cards._beam_intensity() == 0.0, "new round clears effect and cards")
	cards.set_process(true)
	player.health = 12
	player.armor = 0
	player.has_helmet = false
	hud._on_hp_armor(12, 0, false)
	hud._on_ammo_updated(0, 90)
	expect(hud._hp_label.get_theme_color("font_color") == CSHud.RED_WARN, "critical health warning")
	expect(hud._ammo_label.text == "0", "empty magazine")
	await capture("hud_cs2_warning")
	hud._on_ammo_updated(-1, 0)
	expect(hud._ammo_label.text.is_empty() and hud._ammo_reserve_label.text.is_empty(), "knife has no ammunition")
	expect(not hud._ammo_bullet.get_parent().visible, "knife hides bullet mark")
	var cyan := Color(0.2, 0.9, 1.0, 0.98)
	UICustomization.hud_appearance.color = cyan
	hud.update_hud_color(true)
	expect(hud._money_label.get_theme_color("font_color").is_equal_approx(cyan), "custom color retained")
	expect(hud._hp_label.get_theme_color("font_color") == CSHud.RED_WARN, "warning overrides custom color")
	UICustomization.reset_hud_appearance()
	player.health = 100
	player.armor = 100
	player.has_helmet = true
	hud._on_hp_armor(100, 100, true)
	hud._on_ammo_updated(30, 90)
	get_tree().root.size = Vector2i(1024, 768)
	await settle()
	for id in ["radar", "score", "health", "equipment"]:
		var rect: Rect2 = hud.layout_elements[id].get_global_rect()
		expect(Rect2(Vector2.ZERO, Vector2(1024, 768)).encloses(rect), "4:3 group visible " + id)
	await capture("hud_cs2_4_3")
	print("[HUD CS2] %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
