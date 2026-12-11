class_name BuyMenu
extends CanvasLayer
## CS2-inspired purchase grid with five columns and a live character preview.
## All purchases still use the existing gameplay rules; number shortcuts remain.

signal menu_closed()

const GOLD := Color(0.86, 0.70, 0.33, 1.0)
const GREEN_MONEY := Color(0.47, 0.86, 0.38, 1.0)
const RED_PRICE := Color(0.93, 0.33, 0.30, 1.0)
const TEXT_WHITE := Color(0.94, 0.95, 0.97, 1.0)
const TEXT_DIM := Color(0.64, 0.68, 0.74, 0.95)
const TEXT_FAINT := Color(0.50, 0.54, 0.60, 0.85)
const SHADOW := Color(0.0, 0.0, 0.0, 0.75)
const PANEL_BG := Color(0.035, 0.042, 0.054, 0.86)
const PANEL_LINE := Color(0.60, 0.65, 0.72, 0.16)

## [id, title, icon vgui, rarity colour]
const CATEGORIES: Array = [
	[1, "PISTOLAS", "640_deagle", Color(0.37, 0.60, 0.85, 1.0)],
	[2, "PESADAS", "640_m249", Color(0.55, 0.40, 0.88, 1.0)],
	[3, "SUBFUSILES", "640_mp5", Color(0.29, 0.41, 0.95, 1.0)],
	[4, "RIFLES", "640_ak47", Color(0.80, 0.33, 0.85, 1.0)],
	[5, "EQUIPO", "", Color(0.68, 0.72, 0.78, 1.0)],
	[6, "GRANADAS", "640_hegrenade", Color(0.45, 0.72, 0.42, 1.0)],
]


var player: PlayerController = null
var is_open: bool = false
var current_category: int = 0  # 0 = sections, 1..6 = items

var _bg: Control = null
var _wheel: Control = null
var _pv_container: SubViewportContainer = null
var _pv_viewport: SubViewport = null
var _pv_pivot: Node3D = null
var _pv_camera: Camera3D = null
var _pv_model: Node3D = null
var _pv_anim: AnimationPlayer = null
var _pv_skel: Skeleton3D = null
var _pv_hand: BoneAttachment3D = null
var _pv_upper_mask: PackedByteArray = PackedByteArray()
var _pv_tracks: Dictionary = {}  # anim name -> [Animation, [[track, bone, is_pos], ...]]
var _pv_anim_t: float = 0.0
var _pv_grip_fit := ClassicPoseFit.new()
var _pv_class: String = ""
var _pv_weapon: String = "?"
var _pv_lower_name: String = ""
var _pv_upper_name: String = ""

var _entries: Array = []  # {num, id, kind, name, price, vgui, desc, owned, action}
var _sel: int = -1  # last hovered entry: drives preview + stats card
var _time: float = 0.0
var _open_t: float = 1.0
var _toast_t: float = 0.0
var _toast_text: String = ""
var _toast_col: Color = Color.WHITE
var _mouse_pos: Vector2 = Vector2.ZERO
var _icon_cache: Dictionary = {}
var _sil_cache: Dictionary = {}
var _warm_queue: Array = []
# Each cell keeps its original category and purchase action for keyboard parity.
var _grid_items: Array = []
var _grid_hover := -1
var _grid_scroll := 0
var _hover_entry: Dictionary = {}
const GRID_COLUMNS := [[5], [1], [2, 3], [4], [6]]
const GRID_NAMES := ["EQUIPO", "PISTOLAS", "INTERMEDIO", "RIFLES", "GRANADAS"]
const GRID_HINTS := ["5", "1", "2/3", "4", "6"]
const SPANISH_NAMES := {
	"kevlar": "Chaleco antibalas", "kevlar_helmet": "Chaleco y casco",
	"defuser": "Kit de desactivación", "flashbang": "Granada cegadora",
	"hegrenade": "Granada explosiva", "smokegrenade": "Granada de humo",
	"decoy": "Granada señuelo", "incendiary": "Granada incendiaria",
	"molotov": "Cóctel molotov", "ammo1": "Munición principal", "ammo2": "Munición secundaria",
	"elite": "Berettas dobles", "sawedoff": "Escopeta recortada",
	"g3sg1": "H&K G3/SG-1 francotirador", "sg550": "SIG SG-550 francotirador",
	"m4a1": "Colt M4A1 carabina", "tmp": "Steyr TMP",
}

func _hud_accent() -> Color:
	return Color(UICustomization.get_hud_color(), 1.0)

func _display_name(id: String, fallback: String) -> String:
	return String(SPANISH_NAMES.get(id, fallback))


func _ready() -> void:
	layer = 12
	visible = false

	_bg = Control.new()
	_bg.name = "BuyBackground"
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.draw.connect(_draw_bg)
	add_child(_bg)

	_build_preview_viewport()

	_wheel = Control.new()
	_wheel.name = "BuyWheel"
	_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wheel.mouse_filter = Control.MOUSE_FILTER_STOP
	_wheel.draw.connect(_draw_fg)
	_wheel.gui_input.connect(_on_wheel_gui_input)
	add_child(_wheel)

	# pre-build the white silhouettes a few per frame so opening never hitches
	for rc in CATEGORIES:
		_warm_queue.append(String(rc[2]))
	for wid in GameData.weapons.keys():
		_warm_queue.append(String((GameData.weapons[wid] as Dictionary).get("vgui", "")))


# --- Open / close ---------------------------------------------------------------

func open_menu(p: PlayerController) -> void:
	player = p
	if not is_instance_valid(player) or not player.can_use_buy_menu():
		RoundManager.center_message.emit("No estás en la zona de compra o el tiempo ha terminado.", 1.8)
		return
	is_open = true
	visible = true
	_open_t = 0.0
	_time = 0.0
	_toast_t = 0.0
	player.ui_blocking_input = true
	GameplayInputGate.acquire(self)
	AudioManager.play_ui("launch_upmenu1.wav")
	_pv_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_ensure_preview_model()
	_grid_scroll = 0
	_grid_hover = -1
	_hover_entry = {}
	_show_category(0)
	_mouse_pos = get_viewport().get_mouse_position()
	_update_hover(_mouse_pos)
	_refresh_preview_weapon()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	_pv_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(player):
		player.ui_blocking_input = false
	GameplayInputGate.release(self)
	AudioManager.play_ui("launch_dnmenu1.wav")
	menu_closed.emit()


func open_category(cat: int) -> void:
	AudioManager.play_ui("launch_select1.wav")
	_show_category(cat)
	_update_hover(_mouse_pos)
	_refresh_preview_weapon()


func _process(delta: float) -> void:
	if not _warm_queue.is_empty():
		var vg := String(_warm_queue.pop_back())
		if not vg.is_empty():
			_silhouette(vg)
	if not is_open:
		return
	_time += delta
	if _open_t < 1.0:
		_open_t = minf(1.0, _open_t + delta * 5.0)
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - delta)
	_layout_preview()
	_animate_preview(delta)
	_bg.queue_redraw()
	_wheel.queue_redraw()


# --- Input ------------------------------------------------------------------------

func _on_wheel_gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = (event as InputEventMouseMotion).position
		_update_hover(_mouse_pos)
		_wheel.accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_wheel.accept_event()
		if not mb.pressed:
			return
		_mouse_pos = mb.position
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if _close_rect().has_point(_mouse_pos):
					close_menu()
					return
				_update_hover(_mouse_pos)
				if _grid_hover >= 0 and _grid_hover < _grid_items.size():
					var entry: Dictionary = _grid_items[_grid_hover]["entry"]
					(entry["action"] as Callable).call()
					_update_hover(_mouse_pos)
					_refresh_preview_weapon()
			MOUSE_BUTTON_RIGHT:
				_go_back()
			MOUSE_BUTTON_WHEEL_UP:
				_scroll_grid(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_scroll_grid(1)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).physical_keycode
		if kc == KEY_ESCAPE or kc == KEY_0 or kc == KEY_B:
			get_viewport().set_input_as_handled()
			if current_category > 0 and kc != KEY_B:
				_go_back()
			else:
				close_menu()
			return
		if kc >= KEY_1 and kc <= KEY_9:
			var num := kc - KEY_0
			if num >= 1 and num <= _entries.size():
				get_viewport().set_input_as_handled()
				_activate(num - 1)


func _go_back() -> void:
	if current_category > 0:
		AudioManager.play_ui("launch_dnmenu1.wav")
		_show_category(0)
		_update_hover(_mouse_pos)
		_refresh_preview_weapon()
	else:
		close_menu()


func _activate(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	(_entries[idx]["action"] as Callable).call()
	_update_hover(_mouse_pos)
	_refresh_preview_weapon()


# --- Layout helpers ---------------------------------------------------------------

func _screen() -> Vector2:
	return _wheel.size if _wheel != null else Vector2(1280.0, 720.0)


func _preview_rect() -> Rect2:
	var sz := _screen()
	return Rect2(Vector2(sz.x * 0.69, sz.y * 0.10), Vector2(sz.x * 0.30, sz.y * 0.77))


func _grid_bounds() -> Rect2:
	var sz := _screen()
	return Rect2(Vector2(22.0, sz.y * 0.265), Vector2(sz.x * 0.67 - 22.0, maxf(80.0, sz.y * 0.59)))


func _card_height() -> float:
	return _grid_bounds().size.y / 5.0


func _visible_rows() -> int:
	return maxi(1, int(floor(_grid_bounds().size.y / _card_height())))


func _card_rect(column: int, row: int) -> Rect2:
	var bounds := _grid_bounds()
	var gap := 5.0
	var width := (bounds.size.x - gap * 4.0) / 5.0
	return Rect2(Vector2(bounds.position.x + float(column) * (width + gap), bounds.position.y + float(row - _grid_scroll) * _card_height()), Vector2(width, _card_height() - 5.0))


func _close_rect() -> Rect2:
	return Rect2(Vector2(_screen().x - 60.0, 14.0), Vector2(42.0, 34.0))


func _scroll_grid(amount: int) -> void:
	var max_row := 0
	for item in _grid_items:
		max_row = maxi(max_row, int(item["row"]) + 1)
	_grid_scroll = clampi(_grid_scroll + amount, 0, maxi(0, max_row - _visible_rows()))
	_update_hover(_mouse_pos)


func _rebuild_grid() -> void:
	_grid_items.clear()
	for column in range(GRID_COLUMNS.size()):
		var row := 0
		for cat in GRID_COLUMNS[column]:
			var specs := _category_specs(int(cat))
			for i in range(specs.size()):
				_grid_items.append({"column": column, "row": row, "category": int(cat), "number": i + 1, "entry": specs[i]})
				row += 1


# --- Wheel state -------------------------------------------------------------------

func _show_category(cat: int) -> void:
	current_category = cat
	_entries.clear()
	_sel = -1
	if cat == 0:
		for rc in CATEGORIES:
			var cid := int(rc[0])
			_entries.append({
				"num": cid,
				"id": "",
				"kind": "section",
				"name": String(rc[1]),
				"price": -2,
				"vgui": String(rc[2]),
				"desc": "%d ITEMS" % _category_specs(cid).size(),
				"owned": false,
				"action": func(): open_category(cid),
			})
	else:
		var specs := _category_specs(cat)
		for i in range(specs.size()):
			var e: Dictionary = specs[i]
			e["num"] = i + 1
			_entries.append(e)
	_rebuild_grid()


func _update_hover(mouse_pos: Vector2) -> void:
	var found := -1
	for i in range(_grid_items.size()):
		var item: Dictionary = _grid_items[i]
		var row := int(item["row"])
		if row < _grid_scroll or row >= _grid_scroll + _visible_rows():
			continue
		if _card_rect(int(item["column"]), row).has_point(mouse_pos):
			found = i
			break
	if found != _grid_hover:
		_grid_hover = found
		_hover_entry = _grid_items[found]["entry"] if found >= 0 else {}
		if found >= 0:
			AudioManager.play_ui("launch_glow1.wav")
		_refresh_preview_weapon()


# --- Icons ---------------------------------------------------------------------------

func _tex_for(vgui: String) -> Texture2D:
	if vgui.is_empty():
		return null
	if not _icon_cache.has(vgui):
		_icon_cache[vgui] = GameData.get_texture("res://assets/ui/vgui/%s.png" % vgui.to_lower())
	return _icon_cache[vgui] as Texture2D


## White silhouette of a VGUI icon, cropped to its used rect (CS:GO look).
func _silhouette(vgui: String) -> Texture2D:
	if vgui.is_empty():
		return null
	if _sil_cache.has(vgui):
		return _sil_cache[vgui] as Texture2D
	var src := _tex_for(vgui)
	var out: Texture2D = null
	if src != null:
		var img := src.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			var used := img.get_used_rect()
			if used.size.x > 2 and used.size.y > 2:
				img = img.get_region(used)
			var data := img.get_data()
			var nbytes := data.size()
			# brightest opaque pixel -> normalise so the icon keeps its engraved detail
			var max_l := 1
			var i := 0
			while i + 3 < nbytes:
				if data[i + 3] > 128:
					max_l = maxi(max_l, int(float(data[i] * 3 + data[i + 1] * 6 + data[i + 2]) * 0.1))
				i += 4
			i = 0
			while i + 3 < nbytes:
				var a := data[i + 3]
				var lum := float(data[i] * 3 + data[i + 1] * 6 + data[i + 2]) / 10.0
				var v := int(255.0 * (1.0 - (1.0 - clampf(lum / float(max_l), 0.0, 1.0)) * 0.42))
				data[i] = v
				data[i + 1] = v
				data[i + 2] = v
				if a < 40:
					data[i + 3] = 0  # drop the faint grey matte around the CS 1.5 icons
				i += 4
			var white := Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)
			out = ImageTexture.create_from_image(white)
	_sil_cache[vgui] = out
	return out


## Fits a texture into a box keeping its aspect ratio.
func _fit_rect(tex: Texture2D, box: Rect2) -> Rect2:
	var ts := Vector2(tex.get_width(), tex.get_height())
	if ts.x <= 0.0 or ts.y <= 0.0:
		return box
	var s := minf(box.size.x / ts.x, box.size.y / ts.y)
	var dsz := ts * s
	return Rect2(box.position + (box.size - dsz) * 0.5, dsz)


## Vector glyphs for gear that has no VGUI icon.
func _draw_glyph(ci: Control, kind: String, box: Rect2, col: Color) -> void:
	var c := box.get_center()
	var h := minf(box.size.x * 0.5, box.size.y)
	match kind:
		"kevlar", "kevlar_helmet":
			var w := h * 0.62
			var pts := PackedVector2Array([
				c + Vector2(-w * 0.55, -h * 0.48), c + Vector2(-w * 0.18, -h * 0.40),
				c + Vector2(0.0, -h * 0.28), c + Vector2(w * 0.18, -h * 0.40),
				c + Vector2(w * 0.55, -h * 0.48), c + Vector2(w * 0.62, h * 0.30),
				c + Vector2(0.0, h * 0.50), c + Vector2(-w * 0.62, h * 0.30),
			])
			if kind == "kevlar_helmet":
				var off := Vector2(-w * 0.55, 0.0)
				for i in range(pts.size()):
					pts[i] += off
			ci.draw_colored_polygon(pts, col)
			if kind == "kevlar_helmet":
				var hc := c + Vector2(w * 0.70, h * 0.05)
				ci.draw_circle(hc, h * 0.36, col)
				ci.draw_rect(Rect2(hc + Vector2(-h * 0.46, h * 0.02), Vector2(h * 0.92, h * 0.12)), col)
		"defuser":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.70, -h * 0.30), Vector2(h * 1.0, h * 0.60)), col)
			ci.draw_line(c + Vector2(h * 0.30, -h * 0.10), c + Vector2(h * 0.95, -h * 0.40), col, 3.0)
			ci.draw_line(c + Vector2(h * 0.30, h * 0.10), c + Vector2(h * 0.95, h * 0.40), col, 3.0)
		"nightvision":
			ci.draw_circle(c + Vector2(-h * 0.40, 0.0), h * 0.30, col)
			ci.draw_circle(c + Vector2(h * 0.40, 0.0), h * 0.30, col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.40, -h * 0.12), Vector2(h * 0.80, h * 0.24)), col)
		_:
			# ammo: three cartridges
			for i in range(3):
				var x := c.x + (float(i) - 1.0) * h * 0.36
				ci.draw_rect(Rect2(Vector2(x - h * 0.11, c.y - h * 0.20), Vector2(h * 0.22, h * 0.62)), col)
				ci.draw_circle(Vector2(x, c.y - h * 0.20), h * 0.11, col)


func _draw_entry_icon(ci: Control, e: Dictionary, box: Rect2, col: Color) -> void:
	var id := String(e["id"])
	# These vector gear symbols and grenade silhouettes remain legible in any HUD tint.
	if id in ["kevlar", "kevlar_helmet", "defuser"]:
		_draw_glyph(ci, id, box, col)
		return
	if id in ["flashbang", "hegrenade", "smokegrenade", "decoy", "incendiary", "molotov"]:
		var grenade := _silhouette(String(e["vgui"]))
		if grenade != null:
			ci.draw_texture_rect(grenade, _fit_rect(grenade, box), false, col)
			return
	var native_icon := GameData.equipment_icon(id)
	if native_icon != null:
		ci.draw_texture_rect(native_icon, _fit_rect(native_icon, box), false, col)
		return
	var sil := _silhouette(String(e["vgui"]))
	if sil != null:
		ci.draw_texture_rect(sil, _fit_rect(sil, box), false, col)
	elif String(e["kind"]) == "section":
		_draw_glyph(ci, "kevlar_helmet", box, col)
	else:
		_draw_glyph(ci, String(e["id"]), box, col)


# --- Text helpers ---------------------------------------------------------------------

func _text(ci: Control, pos: Vector2, txt: String, fs: int, col: Color, width: float = -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, shadow: bool = true) -> void:
	var font := ci.get_theme_default_font()
	if shadow:
		ci.draw_string(font, pos + Vector2(1.0, 1.5), txt, align, width, fs, SHADOW)
	ci.draw_string(font, pos, txt, align, width, fs, col)


# --- Drawing: CS2-inspired grid ---------------------------------------------------

func _draw_bg() -> void:
	var sz := _bg.size
	# The match remains visible behind a single darkened layer, as in the reference.
	_bg.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.035, 0.045, 0.055, 0.78))
	var bounds := _grid_bounds()
	_bg.draw_rect(Rect2(Vector2(bounds.position.x - 8, bounds.position.y - 70), Vector2(bounds.size.x + 16, bounds.size.y + 76)), Color(0.025, 0.03, 0.035, 0.62))
	_bg.draw_rect(Rect2(Vector2(0, sz.y - 56), Vector2(sz.x, 56)), Color(0.025, 0.03, 0.035, 0.55))


func _ease_open() -> float:
	return 1.0 - pow(1.0 - _open_t, 3.0)


func _draw_fg() -> void:
	var sz := _wheel.size
	_draw_grid_header(sz)
	_draw_purchase_grid()
	_draw_preview_info()
	_draw_grid_footer(sz)
	_draw_toast(sz)


func _fit_text(value: String, width: float, size: int) -> String:
	var font := _wheel.get_theme_default_font()
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x <= width:
		return value
	var text := value
	while text.length() > 1 and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > width:
		text = text.left(text.length() - 1)
	return text + "…"


func _draw_grid_header(sz: Vector2) -> void:
	var bounds := _grid_bounds()
	var header_y := bounds.position.y - 46.0
	var money := int(player.money) if is_instance_valid(player) else 0
	_text(_wheel, Vector2(bounds.position.x, header_y), "$%d" % money, 19, _hud_accent())
	var seconds := maxi(0, int(ceil(RoundManager.buy_time_left)))
	var time_label := "TIEMPO DE COMPRA  %d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else "TIEMPO DE COMPRA AGOTADO"
	_text(_wheel, Vector2(bounds.position.x, header_y), time_label, 16, TEXT_WHITE if seconds > 0 else RED_PRICE, bounds.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var close := _close_rect()
	_wheel.draw_rect(close, Color(0.08, 0.09, 0.10, 0.75))
	_text(_wheel, close.position + Vector2(0, 24), "×", 21, TEXT_WHITE, close.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if current_category > 0:
		_text(_wheel, Vector2(22, sz.y - 69), "ATAJO: " + _category_title(current_category) + "  /  1–9 PARA COMPRAR", 12, _hud_accent())


func _draw_purchase_grid() -> void:
	var bounds := _grid_bounds()
	var cell_width := (bounds.size.x - 20.0) / 5.0
	var accent := _hud_accent()
	for col in range(5):
		var x := bounds.position.x + float(col) * (cell_width + 5.0)
		var fs := 13 if cell_width >= 130.0 else 10
		_text(_wheel, Vector2(x + 2, bounds.position.y - 13), String(GRID_HINTS[col]), fs, TEXT_DIM)
		_text(_wheel, Vector2(x + 30, bounds.position.y - 13), _fit_text(String(GRID_NAMES[col]), cell_width - 32, fs), fs, TEXT_WHITE)
		_wheel.draw_line(Vector2(x, bounds.position.y - 7), Vector2(x + cell_width, bounds.position.y - 7), PANEL_LINE)
	for i in range(_grid_items.size()):
		var item: Dictionary = _grid_items[i]
		var row := int(item["row"])
		if row < _grid_scroll or row >= _grid_scroll + _visible_rows():
			continue
		var rect := _card_rect(int(item["column"]), row)
		var e: Dictionary = item["entry"]
		var hovered := i == _grid_hover
		var affordable := int(e["price"]) < 0 or (is_instance_valid(player) and player.money >= int(e["price"]))
		_wheel.draw_rect(rect, Color(0.20, 0.22, 0.23, 0.94) if hovered else Color(0.14, 0.15, 0.16, 0.90))
		_wheel.draw_rect(rect, accent if hovered else Color(0.01, 0.015, 0.02, 0.80), false, 1.0)
		var fs := 12 if rect.size.x >= 130.0 else 10
		var enabled_tint := Color(accent, 0.98 if affordable else 0.40)
		var hint := "%d·%d" % [int(item["category"]), int(item["number"])]
		_text(_wheel, rect.position + Vector2(7, 16), hint, 10, TEXT_FAINT)
		_text(_wheel, rect.position + Vector2(28, 16), _fit_text(String(e["name"]), rect.size.x - 34, fs), fs, enabled_tint, rect.size.x - 34, HORIZONTAL_ALIGNMENT_RIGHT)
		var icon_box := Rect2(rect.position + Vector2(12, 21), Vector2(rect.size.x - 24, maxf(18.0, rect.size.y - 45)))
		_draw_entry_icon(_wheel, e, icon_box, enabled_tint)
		var price := int(e["price"])
		var price_text := "EN USO" if bool(e["owned"]) else ("$%d" % price if price >= 0 else "MUNICIÓN")
		_text(_wheel, rect.position + Vector2(0, rect.size.y - 5), price_text, fs, enabled_tint if affordable else RED_PRICE, rect.size.x - 7, HORIZONTAL_ALIGNMENT_RIGHT)
	var max_row := 0
	for item in _grid_items: max_row = maxi(max_row, int(item["row"]) + 1)
	if max_row > _visible_rows():
		_text(_wheel, Vector2(bounds.position.x, bounds.end.y + 19), "RUEDA DEL RATÓN  ·  MÁS ARTÍCULOS", 11, TEXT_DIM)


func _selected_entry() -> Dictionary:
	if not _hover_entry.is_empty(): return _hover_entry
	if current_category > 0 and _sel >= 0 and _sel < _entries.size(): return _entries[_sel]
	return {}


func _draw_preview_info() -> void:
	var sz := _screen()
	var x := sz.x * 0.72
	var width := sz.x * 0.26
	var e := _selected_entry()
	var title := "TU EQUIPAMIENTO"
	var subtitle := "Pasa el cursor sobre un artículo"
	if not e.is_empty():
		title = String(e["name"])
		var price := int(e["price"])
		subtitle = ("$%d" % price if price >= 0 else "MUNICIÓN") + ("  ·  EQUIPADO" if bool(e["owned"]) else "")
	_text(_wheel, Vector2(x, sz.y * 0.90), _fit_text(title.to_upper(), width, 16), 16, TEXT_WHITE)
	_text(_wheel, Vector2(x, sz.y * 0.90 + 20), _fit_text(subtitle, width, 12), 12, TEXT_DIM)


func _draw_grid_footer(sz: Vector2) -> void:
	var held: Array[String] = []
	if is_instance_valid(player) and player.weapon_ctrl != null:
		for slot in [1, 2]:
			var wid := String(player.weapon_ctrl.slots.get(slot, ""))
			if not wid.is_empty() and GameData.weapons.has(wid):
				held.append(_display_name(wid, String(GameData.weapons[wid].get("name", wid))))
		if player.armor > 0:
			held.append("Chaleco %d" % player.armor)
	var summary := "EQUIPADO  /  " + ("  ·  ".join(held) if not held.is_empty() else "Sin equipamiento")
	_text(_wheel, Vector2(22, sz.y - 35), _fit_text(summary, sz.x * 0.62, 12), 12, TEXT_WHITE)
	_text(_wheel, Vector2(22, sz.y - 12), _fit_text("CLIC IZQUIERDO COMPRAR  ·  1–6 CATEGORÍA  ·  1–9 ARTÍCULO  ·  B / ESC CERRAR", sz.x - 44, 11), 11, TEXT_DIM)


func _draw_toast(sz: Vector2) -> void:
	if _toast_t <= 0.0:
		return
	var a := clampf(_toast_t / 0.35, 0.0, 1.0)
	var font := _wheel.get_theme_default_font()
	var tw := font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x + 40.0
	var r := Rect2(Vector2((sz.x - tw) * 0.5, 66.0), Vector2(tw, 32.0))
	_wheel.draw_rect(r, Color(0.03, 0.035, 0.045, 0.92 * a))
	_wheel.draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), Color(_toast_col.r, _toast_col.g, _toast_col.b, a))
	_text(_wheel, r.position + Vector2(0.0, 22.0), _toast_text, 16,
		Color(_toast_col.r, _toast_col.g, _toast_col.b, a), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _toast(txt: String, col: Color) -> void:
	_toast_text = txt
	_toast_col = col
	_toast_t = 1.6


# --- Character preview --------------------------------------------------------------

func _build_preview_viewport() -> void:
	_pv_container = SubViewportContainer.new()
	_pv_container.name = "CharacterPreview"
	_pv_container.stretch = true
	_pv_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pv_container)

	_pv_viewport = SubViewport.new()
	_pv_viewport.own_world_3d = true
	_pv_viewport.transparent_bg = true
	_pv_viewport.handle_input_locally = false
	_pv_viewport.msaa_3d = Viewport.MSAA_4X
	_pv_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_pv_container.add_child(_pv_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.64)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_pv_viewport.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(-35.0), 0.0)
	_pv_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.85
	rim.light_color = Color(0.62, 0.74, 1.0)
	rim.rotation = Vector3(deg_to_rad(-12.0), deg_to_rad(150.0), 0.0)
	_pv_viewport.add_child(rim)

	_pv_camera = Camera3D.new()
	_pv_camera.fov = 20.0
	_pv_camera.near = 0.05
	_pv_camera.far = 50.0
	_pv_camera.position = Vector3(0.0, 0.10, 5.6)
	_pv_camera.current = true
	_pv_viewport.add_child(_pv_camera)
	_pv_camera.look_at_from_position(_pv_camera.position, Vector3(0.0, 0.02, 0.0), Vector3.UP)

	_pv_pivot = Node3D.new()
	_pv_pivot.name = "Turntable"
	_pv_viewport.add_child(_pv_pivot)


func _layout_preview() -> void:
	var pr := _preview_rect()
	# Narrow 4:3 windows need a wider view so the held gun stays in frame.
	_pv_camera.fov = 24.0 if pr.size.x / pr.size.y < 0.58 else 20.0
	if _pv_container.position != pr.position:
		_pv_container.position = pr.position
	if _pv_container.size != pr.size:
		_pv_container.size = pr.size
	_pv_container.modulate.a = _ease_open()


func _preview_class_id() -> String:
	if not is_instance_valid(player):
		return "urban"
	return String(player.class_id)


func _ensure_preview_model() -> void:
	var cid := _preview_class_id()
	if cid == _pv_class and _pv_model != null:
		return
	if _pv_model != null:
		_pv_pivot.remove_child(_pv_model)
		_pv_model.queue_free()
	_pv_model = null
	_pv_anim = null
	_pv_skel = null
	_pv_hand = null
	_pv_tracks.clear()
	_pv_upper_name = ""
	_pv_lower_name = ""
	_pv_weapon = "?"
	_pv_class = cid
	var sc := GameData.get_model_scene("players/" + cid)
	if sc == null:
		sc = GameData.get_model_scene("players/" + ("urban" if player.team == "CT" else "terror"))
	if sc == null:
		return
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return
	_pv_model = inst
	_style_meshes(inst)
	_pv_pivot.add_child(inst)
	ModernAgentPose.prepare_model(inst, ModernAgentPose.role(player.team, player.class_id))
	_pv_anim = _find_node_of(inst, "AnimationPlayer") as AnimationPlayer
	_pv_skel = _find_node_of(inst, "Skeleton3D") as Skeleton3D
	if _pv_anim != null:
		# Same approach as CSActor: the AnimationPlayer stays inactive and the
		# GoldSrc gait (lower body) + aim (upper body) clips are sampled by hand.
		_pv_anim.stop()
		_pv_anim.active = false
	if _pv_skel != null:
		_build_preview_mask()
		_pv_lower_name = _anim_named(_pv_anim, "idle1")
		var hand_name := "hand_R" if ModernAgentPose.is_modern(_pv_skel) else "Bip01 R Hand"
		if ModernAgentPose.is_modern(_pv_skel):
			inst.position.y = -CSActor.MODEL_STAND_OFFSET_Y
		if _pv_skel.find_bone(hand_name) >= 0:
			_pv_hand = BoneAttachment3D.new()
			_pv_hand.bone_name = hand_name
			_pv_skel.add_child(_pv_hand)
		_animate_preview(0.0)


func _style_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var styled := GameData.get_styled_model_material(mi.mesh.surface_get_material(s), "char")
				if styled:
					mi.set_surface_override_material(s, styled)
	for ch in n.get_children():
		_style_meshes(ch)


func _find_node_of(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for ch in n.get_children():
		var f := _find_node_of(ch, cls)
		if f != null:
			return f
	return null


func _anim_named(ap: AnimationPlayer, short_name: String) -> String:
	if ap == null:
		return ""
	if ap.has_animation(short_name):
		return short_name
	for a in ap.get_animation_list():
		var s := String(a)
		if s.ends_with("/" + short_name):
			return s
	return ""


## Weapon shown in the character's hand: hovered weapon, else what you hold.
func _refresh_preview_weapon() -> void:
	var wid := ""
	var e := _selected_entry()
	if not e.is_empty() and String(e["kind"]) == "weapon":
		wid = String(e["id"])
	if wid.is_empty() and is_instance_valid(player) and player.weapon_ctrl != null:
		wid = String(player.weapon_ctrl.current_weapon_id)
	_set_preview_weapon(wid)


func _set_preview_weapon(wid: String) -> void:
	if wid == _pv_weapon or _pv_model == null:
		return
	_pv_weapon = wid
	if _pv_hand != null:
		for ch in _pv_hand.get_children():
			_pv_hand.remove_child(ch)
			ch.queue_free()
		if GameData.weapons.has(wid):
			var spec: Dictionary = GameData.weapons[wid]
			var v_name := String(spec.get("v_model", ""))
			var p_name := ("p_" + v_name.substr(2)) if v_name.begins_with("v_") else ("p_" + wid)
			var p_sc := GameData.get_model_scene("weapons/" + p_name)
			if p_sc != null:
				var p_inst := p_sc.instantiate()
				_style_meshes(p_inst)
				_pv_hand.add_child(p_inst)
				if ModernAgentPose.is_modern(_pv_skel):
					ModernAgentPose.fit_prop(p_inst, ModernAgentPose.role(player.team, player.class_id), wid)
	if _pv_anim != null and is_instance_valid(player):
		var ext := String(player.call("_get_weapon_anim_ext", wid)) if not wid.is_empty() else "carbine"
		var an := _anim_named(_pv_anim, "ref_aim_" + ext)
		if an.is_empty():
			an = _anim_named(_pv_anim, "ref_aim_carbine")
		if ModernAgentPose.is_modern(_pv_skel) and _pv_anim.has_animation("modern_idle_" + wid):
			an = "modern_idle_" + wid
		_pv_upper_name = an


func _animate_preview(delta: float) -> void:
	if _pv_pivot == null:
		return
	# 3/4 turntable facing the camera with a slow idle sway (model faces -Z at yaw 0)
	_pv_pivot.rotation.y = PI + 0.42 + sin(_time * 0.55) * 0.16
	if _pv_skel == null or _pv_anim == null:
		return
	_pv_grip_fit.restore()
	_pv_anim_t += delta
	_apply_preview_clip(_pv_lower_name, 0)
	_apply_preview_clip(_pv_upper_name, 1)
	if is_instance_valid(player):
		ModernPreviewGrip.fit_support(_pv_skel, _pv_grip_fit, ModernAgentPose.role(player.team, player.class_id), _pv_weapon)


## Upper body = Bip01 Spine and everything below it in the hierarchy.
func _build_preview_mask() -> void:
	var nb := _pv_skel.get_bone_count()
	_pv_upper_mask.resize(nb)
	_pv_upper_mask.fill(0)
	var spine := _pv_skel.find_bone("spine_0" if ModernAgentPose.is_modern(_pv_skel) else "Bip01 Spine")
	if spine < 0:
		return
	_pv_upper_mask[spine] = 1
	for bi in range(nb):
		var cur := _pv_skel.get_bone_parent(bi)
		var guard := 0
		while cur >= 0 and guard < 96:
			guard += 1
			if _pv_upper_mask[cur] == 1:
				_pv_upper_mask[bi] = 1
				break
			cur = _pv_skel.get_bone_parent(cur)


## mode 0 = lower-body bones only, 1 = upper-body bones only.
func _apply_preview_clip(anim_name: String, mode: int) -> void:
	if anim_name.is_empty():
		return
	if not _pv_tracks.has(anim_name):
		var res: Animation = null
		if _pv_anim.has_animation(anim_name):
			res = _pv_anim.get_animation(anim_name)
		var entries: Array = []
		if res != null:
			for ti in range(res.get_track_count()):
				var tt := res.track_get_type(ti)
				if tt != Animation.TYPE_POSITION_3D and tt != Animation.TYPE_ROTATION_3D:
					continue
				var bname := String(res.track_get_path(ti).get_concatenated_subnames())
				var bidx := _pv_skel.find_bone(bname)
				if bidx >= 0:
					entries.append([ti, bidx, tt == Animation.TYPE_POSITION_3D])
		_pv_tracks[anim_name] = [res, entries]
	var pack: Array = _pv_tracks[anim_name]
	var anim_res := pack[0] as Animation
	if anim_res == null:
		return
	var t := fposmod(_pv_anim_t, maxf(0.05, anim_res.length))
	var has_mask := _pv_upper_mask.size() == _pv_skel.get_bone_count()
	for entry in (pack[1] as Array):
		var e := entry as Array
		var ti2 := int(e[0])
		var bi2 := int(e[1])
		if has_mask:
			if mode == 0 and _pv_upper_mask[bi2] == 1:
				continue
			if mode == 1 and _pv_upper_mask[bi2] == 0:
				continue
		if bool(e[2]):
			_pv_skel.set_bone_pose_position(bi2, anim_res.position_track_interpolate(ti2, t))
		else:
			_pv_skel.set_bone_pose_rotation(bi2, anim_res.rotation_track_interpolate(ti2, t))


# --- Catalogue -----------------------------------------------------------------------------

func _category_title(cat: int) -> String:
	for rc in CATEGORIES:
		if int(rc[0]) == cat:
			return String(rc[1])
	return "MENÚ DE COMPRA"


func _category_color(cat: int) -> Color:
	for rc in CATEGORIES:
		if int(rc[0]) == cat:
			var col: Color = rc[3]
			return col
	return GOLD


func _cat_for_weapon(wid: String) -> int:
	if not GameData.weapons.has(wid):
		return 0
	match int((GameData.weapons[wid] as Dictionary).get("buy_cat", 0)):
		1: return 1
		2, 5: return 2
		3: return 3
		4: return 4
		8: return 6
		9: return 5
	return 0


## Purchase entries for a category, already team-filtered & ordered.
func _category_specs(cat: int) -> Array:
	var out: Array = []
	if not is_instance_valid(player):
		return out
	match cat:
		1, 2, 3, 4, 6:
			var want_cats: Array = []
			match cat:
				1: want_cats = [1]
				2: want_cats = [2, 5]  # CS:GO HEAVY = shotguns + machine guns
				3: want_cats = [3]
				4: want_cats = [4]
				6: want_cats = [8]     # grenades live in buy_cat 8
			var list: Array = []
			for wid in GameData.weapons.keys():
				var spec: Dictionary = GameData.weapons[wid]
				if int(spec.get("buy_cat", 0)) not in want_cats:
					continue
				var wteam := String(spec.get("team", "ANY"))
				if wteam != "ANY" and wteam != player.team:
					continue
				list.append(spec)
			list.sort_custom(func(a, b):
				var ka := int(a.get("buy_cat", 0)) * 100 + int(a.get("buy_num", 0))
				var kb := int(b.get("buy_cat", 0)) * 100 + int(b.get("buy_num", 0))
				return ka < kb
			)
			for spec in list:
				var wid2 := String(spec["id"])
				out.append({
					"id": wid2,
					"kind": "weapon",
					"name": _display_name(wid2, String(spec.get("name", wid2))),
					"price": int(spec.get("price", 0)),
					"vgui": String(spec.get("vgui", "")),
					"desc": "",
					"owned": _owns_weapon(wid2, spec),
					"action": func(): _purchase_weapon(wid2),
				})
		5:
			for wid in GameData.weapons.keys():
				var spec: Dictionary = GameData.weapons[wid]
				if int(spec.get("buy_cat", 0)) != 9:
					continue
				var wteam := String(spec.get("team", "ANY"))
				if wteam != "ANY" and wteam != player.team:
					continue
				var wid2 := String(wid)
				out.append({
					"id": wid2, "kind": "weapon", "name": _display_name(wid2, String(spec.get("name", wid2))),
					"price": int(spec.get("price", 0)), "vgui": String(spec.get("vgui", "")),
					"desc": "Arma eléctrica de un solo uso y corto alcance.",
					"owned": _owns_weapon(wid2, spec), "action": func(): _purchase_weapon(wid2),
				})
			var eq_order := ["kevlar", "kevlar_helmet", "defuser"]
			for eid in eq_order:
				if not GameData.equipment.has(eid):
					continue
				var eq: Dictionary = GameData.equipment[eid]
				var eteam := String(eq.get("team", "ANY"))
				if eteam != "ANY" and eteam != player.team:
					continue
				var eqid := String(eid)
				var eprice := int(eq.get("price", 0))
				if eqid == "kevlar_helmet" and player.armor >= 100 and not player.has_helmet:
					eprice = int(eq.get("upgrade_price", eprice))
				out.append({
					"id": eqid,
					"kind": "gear",
					"name": _display_name(eqid, String(eq.get("name", eid))),
					"price": eprice,
					"vgui": "",
					"desc": _short_desc(String(eq.get("description", ""))),
					"owned": _owns_gear(eqid),
					"action": func(): _purchase_eq(eqid),
				})
			out.append({
				"id": "ammo1",
				"kind": "ammo",
				"name": "Munición principal",
				"price": -1,
				"vgui": "",
				"desc": "Repone la reserva del arma principal.",
				"owned": false,
				"action": func(): _buy_ammo(1),
			})
			out.append({
				"id": "ammo2",
				"kind": "ammo",
				"name": "Munición secundaria",
				"price": -1,
				"vgui": "",
				"desc": "Repone la reserva del arma secundaria.",
				"owned": false,
				"action": func(): _buy_ammo(2),
			})
	if cat == 5:
		var order := ["kevlar", "kevlar_helmet", "taser", "defuser", "ammo1", "ammo2"]
		out.sort_custom(func(a, b): return order.find(String(a.id)) < order.find(String(b.id)))
	return out


func _owns_weapon(wid: String, spec: Dictionary) -> bool:
	if not is_instance_valid(player) or player.weapon_ctrl == null:
		return false
	var wc: WeaponController = player.weapon_ctrl
	if int(spec.get("buy_cat", 0)) == 8:
		return int(wc.grenades.get(wid, 0)) >= int(spec.get("max_ammo", 1))
	var slot_num := int(spec.get("slot", 1))
	if String(wc.slots.get(slot_num, "")) != wid:
		return false
	return slot_num != 4 or int(wc.clips.get(wid, 0)) > 0


func _owns_gear(eid: String) -> bool:
	if not is_instance_valid(player):
		return false
	match eid:
		"kevlar":
			return player.armor >= 100
		"kevlar_helmet":
			return player.armor >= 100 and player.has_helmet
		"defuser":
			return player.has_defuser
		"nightvision":
			return player.has_nvg
	return false


## Turns the classic CS 1.5 info block ("Price\t: $650\nDescription\t: ...")
## into a caption.
func _short_desc(raw: String) -> String:
	var flat := raw.replace("\t", " ").replace("\n", " ")
	var di := flat.find("Description")
	if di >= 0:
		flat = flat.substr(di + 11).lstrip(": ").strip_edges()
	flat = " ".join(flat.split(" ", false))
	return flat


# --- Purchases -------------------------------------------------------------------------------

func _purchase_weapon(wid: String) -> void:
	if is_instance_valid(player) and player.buy_weapon(wid):
		player.buy_ammo_for_slot(1, true)
		player.buy_ammo_for_slot(2, true)
		AudioManager.play_ui("launch_select2.wav")
		var nm := _display_name(wid, String((GameData.weapons[wid] as Dictionary).get("name", wid)))
		_toast("COMPRADO  " + nm.to_upper(), _hud_accent())
		_rebuild_keep_selection()
	else:
		_flash_deny(wid)


func _purchase_eq(eid: String) -> void:
	if is_instance_valid(player) and player.buy_equipment(eid):
		AudioManager.play_ui("launch_select2.wav")
		var nm := _display_name(eid, String((GameData.equipment[eid] as Dictionary).get("name", eid)))
		_toast("COMPRADO  " + nm.to_upper(), _hud_accent())
		_rebuild_keep_selection()
	else:
		_deny_eq(eid)


func _buy_ammo(sl: int) -> void:
	if is_instance_valid(player) and player.buy_ammo_for_slot(sl, true):
		AudioManager.play_ui("launch_select2.wav")
		_toast("MUNICIÓN REPUESTA", _hud_accent())
	else:
		_set_deny(0)
	_rebuild_keep_selection()


func _rebuild_keep_selection() -> void:
	var keep_sel := _sel
	_show_category(current_category)
	_grid_hover = -1
	_hover_entry = {}
	if keep_sel >= 0 and keep_sel < _entries.size():
		_sel = keep_sel
	_pv_weapon = "?"


func _deny_eq(eid: String) -> void:
	var price := 0
	if GameData.equipment.has(eid):
		price = int((GameData.equipment[eid] as Dictionary).get("price", 0))
	_set_deny(price)


func _flash_deny(wid: String) -> void:
	var price := 0
	if GameData.weapons.has(wid):
		price = int((GameData.weapons[wid] as Dictionary).get("price", 0))
	_set_deny(price)


func _set_deny(price: int) -> void:
	AudioManager.play_ui("launch_deny2.wav")
	if is_instance_valid(player) and price > 0 and player.money < price:
		_toast("DINERO INSUFICIENTE", RED_PRICE)
	else:
		_toast("NO PUEDES COMPRAR AHORA", RED_PRICE)
