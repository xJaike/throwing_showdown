class_name Hud
extends Control
## Player cards, bars over heads, countdown, announcements and control hints.

var sim: MatchSim
var my_id := 0
var cam: Camera3D
var views: Array = []
var input: InputCtrl
var _shown_lp := {}
var _flash := {}
var _big := ""
var _big_t := 0.0
var _feed: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func say(text: String, secs := 1.4) -> void:
	_big = text
	_big_t = secs

func feed(text: String, c: Color) -> void:
	_feed.append({"s": text, "c": c, "t": 3.5})
	if _feed.size() > 4:
		_feed.pop_front()

func hit(id: int) -> void:
	_flash[id] = 1.0

func _process(dt: float) -> void:
	_big_t -= dt
	for m in _feed:
		m.t -= dt
	_feed = _feed.filter(func(m): return m.t > 0.0)
	for f in sim.fighters:
		_shown_lp[f.id] = move_toward(_shown_lp.get(f.id, f.lp), f.lp, dt * 45.0)
		_flash[f.id] = maxf(0.0, _flash.get(f.id, 0.0) - dt * 3.0)
	queue_redraw()

func _text(font: Font, p: Vector2, s: String, fs: int, c: Color, align := 0, outline := 6) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := p - Vector2(w * (0.5 if align == 1 else (1.0 if align == 2 else 0.0)), 0)
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0.05, 0.08, 0.15, c.a * 0.85))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func _draw() -> void:
	if sim == null:
		return
	var u := minf(size.x / 1600.0, size.y / 900.0)
	var big := UiKit.display_font()
	var small := UiKit.body_font()
	_cards(u, big, small)
	_overheads(u, small)
	var left := maxf(0.0, Tuning.SUDDEN_DEATH_AT - sim.time)
	var clock := "%d:%02d" % [int(ceil(left)) / 60, int(ceil(left)) % 60] if left > 0.0 else "SUDDEN DEATH"
	_text(big, Vector2(size.x * 0.5, 122 * u), clock, int(30 * u), UiKit.TEXT if left > 15.0 else UiKit.ACCENT, 1)
	for i in _feed.size():
		var m := _feed[i]
		_text(small, Vector2(24 * u, (150 + i * 32) * u), m.s, int(23 * u), Color(m.c, minf(1.0, m.t)))
	if sim.countdown > 0.0:
		var k := fmod(sim.countdown, 1.0)
		_text(big, Vector2(size.x * 0.5, size.y * 0.47), str(int(ceil(sim.countdown))), int((150 + 70 * k) * u), UiKit.ACCENT2, 1, 16)
	elif _big_t > 0.0:
		_text(big, Vector2(size.x * 0.5, size.y * 0.36), _big, int(84 * u), Color(UiKit.ACCENT2, minf(1.0, _big_t * 3.0)), 1, 14)
	var me := sim.fighter(my_id)
	if me and not sim.over:
		if me.held_by >= 0:
			var what: String = {"touch": "TAP BUTTONS", "pad": "MASH BUTTONS", "keys": "MASH KEYS"}[input.mode]
			_text(big, Vector2(size.x * 0.5, size.y * 0.68), what + " TO ESCAPE!", int(44 * u), Color.WHITE, 1, 10)
			var bar := Rect2(size.x * 0.5 - 170 * u, size.y * 0.7, 340 * u, 16 * u)
			draw_rect(bar, Color(0, 0, 0, 0.55))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(1.0 - me.escape, 0.0, 1.0), bar.size.y)), UiKit.ACCENT2)
		elif me.out:
			_text(small, Vector2(size.x * 0.5, size.y - 40 * u), "You're out. Watching the rest of the match.", int(26 * u), Color.WHITE, 1)
		elif input.mode != "touch":
			var act := "Throw" if me.held_item >= 0 or me.held_fighter >= 0 else "Grab"
			var pw: String = Powers.INFO[me.power].name if me.power >= 0 and me.power != Powers.GRIP else ""
			var hint := "[X] %s    [A] Jump%s    [Start] Menu" % [act, "    [B] " + pw if pw else ""]
			if input.mode == "keys":
				hint = "[WASD] Move    [J] %s    [Space] Jump%s    [Esc] Menu" % [act, "    [K] " + pw if pw else ""]
			_text(small, Vector2(size.x * 0.5, size.y - 26 * u), hint, int(22 * u), Color(1, 1, 1, 0.85), 1, 5)

func _cards(u: float, big: Font, small: Font) -> void:
	var n := sim.fighters.size()
	var gap := 10.0 * u
	var room := size.x - 250.0 * u
	var w := minf(210.0 * u, (room - gap * (n - 1)) / n)
	var x := (size.x - (w * n + gap * (n - 1))) * 0.5
	for f in sim.fighters:
		var c := UiKit.player_color(f.color)
		var r := Rect2(x, 14 * u, w, 72 * u)
		var a := 0.4 if f.out else 1.0
		draw_rect(r, Color(0.07, 0.11, 0.2, 0.78 * a).lerp(Color.WHITE, _flash.get(f.id, 0.0) * 0.6))
		draw_rect(Rect2(r.position, Vector2(w, 5 * u)), Color(c, a))
		if f.id == my_id:
			draw_rect(r.grow(2 * u), Color.WHITE, false, 3 * u)
		var label: String = f.name
		while label.length() > 2 and small.get_string_size(label, 0, -1, int(20 * u)).x > w - 62 * u:
			label = label.left(-1)
		draw_string(small, r.position + Vector2(10, 31) * u, label, 0, -1, int(20 * u), Color(1, 1, 1, a))
		var num := "OUT" if f.out else str(int(ceil(f.lp)))
		var nw := big.get_string_size(num, 0, -1, int(24 * u)).x
		draw_string(big, Vector2(r.end.x - nw - 9 * u, r.position.y + 33 * u), num, 0, -1, int(24 * u), Color(1, 1, 1, a))
		_bar(Rect2(r.position + Vector2(10 * u, 46 * u), Vector2(w - 20 * u, 14 * u)), f, a)
		x += w + gap

func _bar(r: Rect2, f: Fighter, a := 1.0) -> void:
	draw_rect(r, Color(0, 0, 0, 0.6 * a))
	var max_lp := Tuning.START_LP
	draw_rect(Rect2(r.position, Vector2(r.size.x * _shown_lp.get(f.id, f.lp) / max_lp, r.size.y)), Color(1, 1, 1, 0.85 * a))
	var c := Color("#5fd36a") if f.lp > 60 else (Color("#ffc928") if f.lp > 30 else Color("#ff4b3e"))
	draw_rect(Rect2(r.position, Vector2(r.size.x * f.lp / max_lp, r.size.y)), Color(c, a))

## Points toward a fighter who is off screen.
func _arrow(p: Vector2, area: Rect2, c: Color, u: float) -> void:
	var at := p.clamp(area.position, area.end)
	var d := (p - at).normalized() if p != at else Vector2.UP
	var s := Vector2(-d.y, d.x)
	var tip := at + d * 20.0 * u
	draw_circle(at, 20.0 * u, Color(0.05, 0.09, 0.18, 0.55))
	draw_colored_polygon(PackedVector2Array([tip, at - d * 10.0 * u + s * 14.0 * u, at - d * 10.0 * u - s * 14.0 * u]), c)

func _overheads(u: float, small: Font) -> void:
	for v in views:
		var f: Fighter = v.f
		if not v.visible:
			continue
		var at: Vector3 = v.position + Vector3(0, 2.55 if f.held_item < 0 and f.held_fighter < 0 else 3.2, 0)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at) * size / cam.get_viewport().get_visible_rect().size
		var area := Rect2(Vector2(46, 150) * u, size - Vector2(92, 196) * u)
		if f.id != my_id and not Rect2(Vector2(0, 90 * u), size - Vector2(0, 90 * u)).has_point(p):
			_arrow(p, area, UiKit.player_color(f.color), u)
			continue
		_text(small, p, "YOU" if f.id == my_id else f.name, int(19 * u), UiKit.player_color(f.color).lightened(0.45), 1, 6)
		_bar(Rect2(p + Vector2(-34, 6) * u, Vector2(68, 8) * u), f)
