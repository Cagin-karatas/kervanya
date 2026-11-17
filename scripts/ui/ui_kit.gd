class_name UiKit
extends RefCounted
## Gri prototip için ortak arayüz yardımcıları: renkler, güvenli alan, butonlar.

const BG := Color("#2b2622")
const PANEL := Color("#3a332d")
const TEXT := Color("#f3ead9")
const MUTED := Color("#a79a88")
const ACCENT := Color("#e0a93b")


## Arka plan + güvenli alan kenar boşlukları + dikey kutu kurar, kutuyu döndürür.
static func build_screen(root: Control, separation: int = 24, backdrop: String = "") -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(Backdrop.new(backdrop))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := safe_margins(root)
	margin.add_theme_constant_override("margin_left", 32 + int(safe.x))
	margin.add_theme_constant_override("margin_top", 32 + int(safe.y))
	margin.add_theme_constant_override("margin_right", 32 + int(safe.z))
	margin.add_theme_constant_override("margin_bottom", 32 + int(safe.w))
	root.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	margin.add_child(box)
	return box


## Mobilde çentik/gezinme çubuğu boşlukları (sol, üst, sağ, alt) görünüm biriminde.
static func safe_margins(node: Control) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var vp := node.get_viewport_rect().size
	var sx := vp.x / float(win.x)
	var sy := vp.y / float(win.y)
	return Vector4(
		maxf(0.0, safe.position.x * sx),
		maxf(0.0, safe.position.y * sy),
		maxf(0.0, (win.x - safe.end.x) * sx),
		maxf(0.0, (win.y - safe.end.y) * sy))


static func button(text: String, on_pressed: Callable, min_height: int = 120) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", int(44 * text_scale()))
	style_button(b)
	b.pressed.connect(_tap_sound)
	b.pressed.connect(on_pressed)
	return b


const BTN := Color("#c8653a")
const BTN_EDGE := Color("#4a2a1a")


static func _box(bg: Color, bottom: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = BTN_EDGE
	sb.set_border_width_all(4)
	sb.border_width_bottom = bottom
	sb.set_corner_radius_all(26)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 4)
	return sb


## Görsel paketle uyumlu buton: kiremit renkli, koyu kahve kenarlı, basılınca "iner".
static func style_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _box(BTN, 10))
	b.add_theme_stylebox_override("hover", _box(BTN.lightened(0.08), 10))
	b.add_theme_stylebox_override("pressed", _box(BTN.darkened(0.15), 4))
	b.add_theme_stylebox_override("hover_pressed", _box(BTN.darkened(0.15), 4))
	b.add_theme_stylebox_override("disabled", _box(Color("#5d554d"), 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("#fff6e6"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#ffe9c9"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.06, 0.8))
	b.add_theme_constant_override("outline_size", 6)


static func _tap_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var am := tree.root.get_node_or_null("AudioManager") if tree != null else null
	if am != null:
		am.play_sfx("ui_tap")


static func label(text: String, font_size: int = 40, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", int(font_size * text_scale()))
	l.add_theme_color_override("font_color", color)
	return l


## Erişilebilirlik ayarları (Ayarlar ekranı). Kayıt yokken (testler) varsayılan kapalı.
static func setting(key: String) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gs = tree.root.get_node_or_null("GameState") if tree != null else null
	if gs == null:
		return false
	return bool(gs.data.get("settings", {}).get(key, false))


static func text_scale() -> float:
	return 1.15 if setting("large_text") else 1.0


static func reduce_motion() -> bool:
	return setting("reduce_motion")


## Ekranın üstünde karartılmış soru penceresi. Evet'e basılırsa true döner (await ile).
static func ask(parent: Node, title: String, body: String, yes_text: String, no_text: String) -> bool:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.name = "AskDialog"
	parent.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = ACCENT.darkened(0.3)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(32)
	sb.set_content_margin_all(40)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(860, 0)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	panel.add_child(box)
	box.add_child(label(title, 60, ACCENT))
	box.add_child(label(body, 38, TEXT))
	var state := {"done": false, "yes": false}
	box.add_child(button(yes_text, func() -> void:
		state["done"] = true
		state["yes"] = true, 130))
	box.add_child(button(no_text, func() -> void:
		state["done"] = true, 110))
	# Panel, içerik boyutu belli olunca ortalanır.
	await parent.get_tree().process_frame
	panel.position = (root.size - panel.size) / 2.0
	while not state["done"]:
		await parent.get_tree().process_frame
	root.queue_free()
	return state["yes"]


## Görsel paketten kare bir ikon (TextureRect). Doku yoksa null.
static func icon(rel: String, px: float) -> TextureRect:
	var t := Art.tex(rel)
	if t == null:
		return null
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func stars_text(stars: int) -> String:
	return "★".repeat(stars) + "☆".repeat(3 - stars)
