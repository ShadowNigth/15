extends Node
var checks := 0
var failures := 0
func expect(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[CLASSIC MENU] " + text)
func settle() -> void:
	for i in 5: await get_tree().process_frame
func capture(name: String) -> void:
	var dir := OS.get_environment("CLASSIC_MENU_CAPTURE_DIR")
	if dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 20: await get_tree().process_frame
	RenderingServer.force_draw(false)
	expect(get_tree().root.get_texture().get_image().save_png(dir.path_join(name + ".png")) == OK, "capture " + name)
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	var config := ConfigFile.new()
	config.set_value("background", "map", "de_dust2")
	config.set_value("background", "motion", false)
	config.save(MenuBackdrop.SETTINGS)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.size = Vector2i(1280, 720)
	var menu := (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate() as MainMenu
	add_child(menu)
	await settle()
	var rail := menu.find_child("HomeNavigation", true, false) as Control
	expect(rail != null, "navigation exists")
	var actions := ["HomeJugar", "HomeArsenal", "HomeAjustes", "HomeSalir"]
	for action in actions:
		var button := menu.find_child(action, true, false) as Button
		expect(button != null and button.visible and button.focus_mode != Control.FOCUS_NONE, "visible and focusable " + action)
	await capture("home_16_9")
	var play := menu.find_child("HomeJugar", true, false) as Button
	play.pressed.emit()
	expect(menu._play_panel.visible and menu._modal_shade.visible, "play opens setup")
	expect(menu._map_item_list.item_count > 0 and menu._game_mode_opt.item_count == 2, "maps and modes remain available")
	expect(menu.find_child("MovementProfile", true, false).text.contains("GoldSrc"), "classic movement shown")
	expect(menu.find_child("MapFilter_cs", true, false) == null, "no empty map-mode filters")
	await capture("play")
	menu._close_panels()
	var arsenal := menu.find_child("HomeArsenal", true, false) as Button
	arsenal.pressed.emit()
	expect(menu._arsenal_panel.visible and menu._arsenal_list.item_count > 0, "arsenal opens with catalogue")
	expect(menu._viewer_pivot.get_child_count() > 0, "arsenal loads its actual preview model")
	await capture("arsenal")
	menu._close_panels()
	var settings := menu.find_child("HomeAjustes", true, false) as Button
	settings.pressed.emit()
	expect(menu._options_panel.visible and menu._modal_shade.visible, "settings opens")
	await capture("settings")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	menu._unhandled_key_input(escape)
	expect(not menu._modal_shade.visible and not menu._options_panel.visible, "escape returns home")
	for resolution in [Vector2i(1280,720), Vector2i(1024,768), Vector2i(800,600)]:
		get_tree().root.size = resolution
		await settle()
		var screen := Rect2(Vector2.ZERO, Vector2(resolution))
		for action in actions:
			var button := menu.find_child(action, true, false) as Button
			expect(screen.grow(1).encloses(button.get_global_rect()), "home button fits " + action + " at " + str(resolution))
		menu._show_subpanel(menu._play_panel)
		await settle()
		expect(screen.grow(1).encloses(menu._play_panel.get_global_rect()), "play panel fits " + str(resolution))
		var start := menu.find_child("StartMatch", true, false) as Button
		expect(menu._play_panel.get_global_rect().grow(1).encloses(start.get_global_rect()), "start button fully visible " + str(resolution))
		menu._close_panels()
		menu._show_subpanel(menu._arsenal_panel)
		await settle()
		expect(screen.grow(1).encloses(menu._arsenal_panel.get_global_rect()), "arsenal panel fits " + str(resolution))
		expect(menu._arsenal_panel.get_global_rect().grow(1).encloses(menu._arsenal_list.get_global_rect()), "catalogue fits " + str(resolution))
		menu._close_panels()
		if resolution == Vector2i(1024,768): await capture("home_4_3")
	# Inject an additional map mode to exercise the optional filter and its callback.
	var original_maps := GameData.maps_index.duplicate(true)
	GameData.maps_index.append({"name": "cs_test", "mode": "cs"})
	var varied := (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate() as MainMenu
	add_child(varied)
	await settle()
	var filter := varied.find_child("MapFilter_cs", true, false) as Button
	expect(filter != null, "additional map mode gets a filter")
	if filter:
		filter.button_pressed = true
		filter.pressed.emit()
		expect(filter.button_pressed and varied._filtered_maps.size() == 1 and varied._filtered_maps[0].get("mode") == "cs", "map filter routes to correct mode")
	varied.free()
	GameData.maps_index = original_maps
	AudioManager.stop_all()
	print("[CLASSIC MENU] ", "PASS: " if failures == 0 else "FAIL: ", checks, " checks, ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
