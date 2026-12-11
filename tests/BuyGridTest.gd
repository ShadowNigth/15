extends Node3D
class BuyZoneStub extends Node3D:
	var allowed := false
	func is_in_buyzone(_pos: Vector3, _team: String) -> bool:
		return allowed
var checks := 0
var failures := 0
func expect(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[BUY GRID] " + text)
func settle() -> void:
	for i in 5: await get_tree().process_frame
func capture(name: String) -> void:
	var dir := OS.get_environment("BUY_GRID_CAPTURE_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 20: await get_tree().process_frame
	RenderingServer.force_draw(false)
	expect(get_tree().root.get_texture().get_image().save_png(dir.path_join(name + ".png")) == OK, "capture " + name)
func find_item(menu: BuyMenu, id: String) -> int:
	for i in range(menu._grid_items.size()):
		if String(menu._grid_items[i].entry.id) == id: return i
	return -1
func click_item(menu: BuyMenu, id: String) -> void:
	var index := find_item(menu, id)
	if index < 0:
		expect(false, "item exists " + id)
		return
	var item: Dictionary = menu._grid_items[index]
	menu._grid_scroll = clampi(int(item.row) - menu._visible_rows() + 1, 0, 100)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = menu._card_rect(int(item.column), int(item.row)).get_center()
	menu._on_wheel_gui_input(ev)
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.size = Vector2i(1280, 720)
	UICustomization.reset_hud_appearance()
	RoundManager.set_process(false)
	RoundManager.state = RoundManager.State.LIVE
	RoundManager.buy_time_left = 90
	RoundManager.game_world = null
	var player := PlayerController.new()
	add_child(player)
	player.set_team_and_class("CT", "urban")
	GameData.select_glove("classic")
	player.spawn_for_round(Vector3(0, 0, 0), 0, true)
	player.set_process(false)
	player.set_physics_process(false)
	player.weapon_ctrl.set_process(false)
	player.weapon_ctrl.set_physics_process(false)
	player.money = 16000
	var menu := BuyMenu.new()
	add_child(menu)
	menu.open_menu(player)
	await settle()
	expect(menu.is_open and menu._pv_model != null, "menu and real preview open")
	expect(player.ui_blocking_input, "gameplay input blocked")
	expect(menu._grid_items.size() > 20, "all categories shown together")
	expect(find_item(menu, "m4a1") >= 0 and find_item(menu, "ak47") < 0, "CT team filtering")
	expect(find_item(menu, "nightvision") < 0, "night vision absent from CT grid")
	expect(find_item(menu, "cz75") >= 0 and find_item(menu, "revolver") >= 0, "CZ and revolver remain available")
	expect(String(menu._grid_items[find_item(menu, "kevlar")].entry.name) == "Chaleco antibalas", "equipment translated")
	expect(String(menu._grid_items[find_item(menu, "hegrenade")].entry.name) == "Granada explosiva", "grenade translated")
	expect(menu._silhouette("640_hegrenade") != null, "high contrast grenade icon available")
	expect(menu._display_name("ammo2", "") == "Munición secundaria", "ammunition translated")
	for entry in menu._category_specs(5): expect(entry.id != "nightvision", "night vision absent from shortcuts too")
	expect(menu._hud_accent().is_equal_approx(Color(UICustomization.get_hud_color(), 1.0)), "menu uses HUD color")
	await capture("buy_ct")
	var m4_index := find_item(menu, "m4a1")
	var m4_item: Dictionary = menu._grid_items[m4_index]
	var motion := InputEventMouseMotion.new()
	motion.position = menu._card_rect(int(m4_item.column), int(m4_item.row)).get_center()
	menu._on_wheel_gui_input(motion)
	expect(menu._selected_entry().get("id") == "m4a1", "hover inspects the correct item")
	await capture("buy_ct_hover")
	var cyan := Color(0.25, 0.85, 1.0, 0.98)
	UICustomization.hud_appearance.color = cyan
	expect(menu._hud_accent().is_equal_approx(Color(cyan, 1.0)), "custom color updates live")
	await capture("buy_ct_color_hud")
	UICustomization.reset_hud_appearance()
	var before := player.money
	click_item(menu, "kevlar")
	expect(player.armor == 100 and player.money == before - 650, "armor purchased at real price")
	var kev := find_item(menu, "kevlar_helmet")
	expect(kev >= 0 and int(menu._grid_items[kev].entry.price) == 350, "helmet upgrade price refreshed")
	before = player.money
	click_item(menu, "kevlar_helmet")
	expect(player.has_helmet and player.money == before - 350, "helmet upgrade bought")
	player.buy_ammo_for_slot(2, true) # existing menu auto-refills owned ammo after purchase
	before = player.money
	click_item(menu, "hegrenade")
	expect(int(player.weapon_ctrl.grenades.get("hegrenade", 0)) == 1 and player.money == before - int(GameData.weapons.hegrenade.price), "grenade purchase and price")
	player.money = 0
	before = player.money
	click_item(menu, "m4a1")
	expect(player.money == before and String(player.weapon_ctrl.slots.get(1, "")) != "m4a1", "insufficient funds rejected")
	expect(menu._toast_text == "DINERO INSUFICIENTE", "insufficient funds feedback")
	player.money = 16000
	click_item(menu, "m4a1")
	expect(String(player.weapon_ctrl.slots.get(1, "")) == "m4a1" and player.money < 16000, "firearm purchased through real player flow")
	var max_row := 0
	for item in menu._grid_items: max_row = maxi(max_row, int(item.row))
	menu._grid_scroll = 0
	menu._scroll_grid(99)
	expect(menu._grid_scroll == maxi(0, max_row + 1 - menu._visible_rows()), "scroll reaches last rows")
	menu._scroll_grid(-99)
	expect(menu._grid_scroll == 0, "scroll returns to top")
	menu._hover_entry = {}
	menu._show_category(0)
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_4
	shortcut.pressed = true
	menu._unhandled_input(shortcut)
	expect(menu.current_category == 4, "numeric category path retained")
	menu._go_back()
	expect(menu.current_category == 0, "back returns to category shortcuts")
	for resolution in [Vector2i(1280,720), Vector2i(1024,768), Vector2i(800,600)]:
		get_tree().root.size = resolution
		await settle()
		var screen := Rect2(Vector2.ZERO, Vector2(resolution))
		for item in menu._grid_items:
			if int(item.row) < menu._visible_rows():
				expect(screen.encloses(menu._card_rect(int(item.column), int(item.row))), "card on screen at " + str(resolution))
		if resolution == Vector2i(1024,768):
			expect(menu._pv_camera.fov == 24.0, "wider preview for 4:3")
			await capture("buy_ct_4_3")
	menu.close_menu()
	expect(not menu.is_open and not player.ui_blocking_input, "closing releases input")
	get_tree().root.size = Vector2i(1280, 720)
	await settle()
	player.set_team_and_class("T", "terror")
	player.spawn_for_round(Vector3(0, 0, 0), 0, true)
	player.money = 16000
	menu.open_menu(player)
	expect(find_item(menu, "ak47") >= 0 and find_item(menu, "m4a1") < 0 and find_item(menu, "defuser") < 0, "T team restrictions")
	expect(find_item(menu, "nightvision") < 0, "night vision absent from T grid")
	expect(find_item(menu, "tec9") >= 0 and find_item(menu, "cz75") >= 0 and find_item(menu, "revolver") >= 0, "T pistols remain available")
	await capture("buy_t")
	RoundManager.buy_time_left = 0
	before = player.money
	click_item(menu, "ak47")
	expect(player.money == before and String(player.weapon_ctrl.slots.get(1, "")) != "ak47", "expired buy time prevents purchase")
	menu.close_menu()
	menu.open_menu(player)
	expect(not menu.is_open and not player.ui_blocking_input, "expired buy time prevents opening")
	# The UI may be open while the player leaves a buy zone; the actual
	# economy must still reject the click, not just disable the visual card.
	RoundManager.buy_time_left = 90
	var zone := BuyZoneStub.new()
	add_child(zone)
	RoundManager.game_world = zone
	menu.open_menu(player)
	expect(not menu.is_open, "outside buy zone cannot open")
	zone.allowed = true
	menu.open_menu(player)
	expect(menu.is_open, "inside buy zone opens")
	zone.allowed = false
	before = player.money
	click_item(menu, "ak47")
	expect(player.money == before, "leaving buy zone prevents purchase")
	zone.allowed = true
	var close_event := InputEventMouseButton.new()
	close_event.button_index = MOUSE_BUTTON_LEFT
	close_event.pressed = true
	close_event.position = menu._close_rect().get_center()
	menu._on_wheel_gui_input(close_event)
	expect(not menu.is_open and not player.ui_blocking_input, "close button releases gameplay input")
	RoundManager.game_world = null
	AudioManager.stop_all()
	print("[BUY GRID] ", "PASS: " if failures == 0 else "FAIL: ", checks, " checks, ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
