class_name SettingsPanel
extends PanelContainer
## All settings as "< value >" rows, so touch, mouse, keyboard and controller work alike.
## Used by the title's settings screen and by the menu during a match.

var first: Button
var _done: Callable

static func make(done: Callable) -> SettingsPanel:
	var p := SettingsPanel.new()
	p._done = done
	return p

func _ready() -> void:
	var box := VBoxContainer.new()
	add_child(box)
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.title("SETTINGS", 46, UiKit.ACCENT2))
	for r in Prefs.ROWS:
		var row := HBoxContainer.new()
		box.add_child(row)
		var n := UiKit.label(r[1], 28, UiKit.MUTED)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.custom_minimum_size.x = 280
		row.add_child(n)
		var value := UiKit.label(r[2][Game.settings[r[0]]], 28)
		value.custom_minimum_size.x = 250
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var less := UiKit.button("<", _change.bind(r, -1, value), 30, 96)
		var more := UiKit.button(">", _change.bind(r, 1, value), 30, 96)
		for b in [less, more]:
			b.custom_minimum_size.y = 66
		row.add_child(less)
		row.add_child(value)
		row.add_child(more)
		if first == null:
			first = less
	var done := UiKit.big_button("DONE", _done)
	done.custom_minimum_size.y = 76
	box.add_child(done)
	first.grab_focus()

func _change(r: Array, d: int, value: Label) -> void:
	var n: int = r[2].size()
	var i: int = Game.settings[r[0]]
	i = clampi(i + d, 0, n - 1) if n > 4 and r[0] != "fps" else posmod(i + d, n)
	while r[0] == "fps" and Prefs.FPS[i] > Game.screen_hz() + 1:     # skip rates this screen can't show
		i = posmod(i + d, n)
	Game.settings[r[0]] = i
	value.text = r[2][i]
	Game.apply_settings()
	Game.save()
	if r[0] == "vibrate":
		Game.vibrate(80)
