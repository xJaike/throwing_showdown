class_name UiKit
## Shared fonts, colours and widget styling.

const ACCENT := Color("#ff5a3c")
const ACCENT2 := Color("#ffd23f")
const BG := Color("#14213a")
const PANEL := Color(0.07, 0.11, 0.2, 0.9)
const TEXT := Color("#fff8ea")
const MUTED := Color("#a9b8d0")

static var _display: Font
static var _body: FontVariation

static func display_font() -> Font:
	if _display == null:
		_display = load("res://assets/fonts/RussoOne-Regular.ttf")
	return _display

static func body_font(weight: int = 500) -> Font:
	if _body == null:
		_body = FontVariation.new()
		_body.base_font = load("res://assets/fonts/Exo2.ttf")
		_body.variation_opentype = {"wght": weight}
	return _body

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font(600)
	t.default_font_size = 30
	var normal := _box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25))
	var hover := _box(Color(1, 1, 1, 0.14), ACCENT2)
	var pressed := _box(Color(ACCENT, 0.35), ACCENT)
	var focus := _box(Color(0, 0, 0, 0), ACCENT2)
	for cls in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("focus", cls, focus)
		t.set_stylebox("disabled", cls, _box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.1)))
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, Color.WHITE)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, Color(1, 1, 1, 0.12), 18))
	t.set_stylebox("panel", "Panel", _box(PANEL, Color(1, 1, 1, 0.12), 18))
	t.set_color("font_color", "Label", TEXT)
	var grab := StyleBoxFlat.new()
	grab.bg_color = ACCENT2
	grab.set_corner_radius_all(8)
	t.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.15), Color(0, 0, 0, 0), 6))
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	t.set_stylebox("normal", "LineEdit", _box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3)))
	t.set_stylebox("focus", "LineEdit", _box(Color(1, 1, 1, 0.1), ACCENT2))
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.07, 0.11, 0.2, 0.98), ACCENT2, 12))
	t.set_constant("separation", "VBoxContainer", 14)
	t.set_constant("separation", "HBoxContainer", 14)
	return t

static func _box(bg: Color, border: Color, radius: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s

static func title(text: String, size: int = 64, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", display_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 8)
	return l

static func label(text: String, size: int = 28, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, cb: Callable, size: int = 32, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(min_w, 76)
	b.pressed.connect(func():
		var tree := Engine.get_main_loop() as SceneTree
		if tree.root.has_node("Sfx"):       # absent in rule tests
			tree.root.get_node("Sfx").play("ui", -8.0, 0.0)
		cb.call())
	return b

static func big_button(text: String, cb: Callable, color: Color = ACCENT) -> Button:
	var b := button(text, cb, 40, 360)
	b.add_theme_font_override("font", display_font())
	var st := _box(Color(color, 0.85), color.lightened(0.4), 16)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", _box(color.lightened(0.15), Color.WHITE, 16))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.2), Color.WHITE, 16))
	b.custom_minimum_size.y = 96
	return b

## One colour per player slot. FighterView also gives each a distinct hat.
const PLAYER_COLORS := [Color("#ef3e4a"), Color("#2f7bf6"), Color("#ffc928"), Color("#37b34a"),
	Color("#9b4de0"), Color("#ff8a1f"), Color("#22c7d6"), Color("#ff7ac0")]

static func player_color(i: int) -> Color:
	return PLAYER_COLORS[posmod(i, PLAYER_COLORS.size())]
