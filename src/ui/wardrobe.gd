extends Screen
## Dress your character: hat, face, back, skin and colour, with a live preview.

var model: FighterView
var labels: Array[Label] = []
var _spin := PI * 0.5 + 0.3

func build() -> void:
	var panel := ColorRect.new()
	panel.color = Color(UiKit.BG, 0.92)
	ui.add_child(panel)
	panel.anchor_bottom = 1.0
	panel.offset_right = 800
	var box := VBoxContainer.new()
	ui.add_child(box)
	box.anchor_bottom = 1.0
	box.offset_left = 60
	box.offset_right = 740
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(UiKit.title("YOUR CHARACTER", 52, UiKit.ACCENT2))
	for i in Look.PARTS.size() + 1:
		var row := hbox(box)
		var n := UiKit.label(Look.PARTS[i][0] if i < Look.PARTS.size() else "Colour", 30, UiKit.MUTED)
		n.custom_minimum_size.x = 130
		row.add_child(n)
		row.add_child(UiKit.button("<", _change.bind(i, -1), 34, 84))
		var l := UiKit.label("", 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		labels.append(l)
		row.add_child(UiKit.button(">", _change.bind(i, 1), 34, 84))
	box.add_child(UiKit.button("Surprise me", func():
		Game.look = Look.random()
		_show(), 30, 360))
	var done := UiKit.big_button("DONE", on_back)
	box.add_child(done)
	_show()
	done.grab_focus()

const COLOR_NAMES := ["Red", "Blue", "Yellow", "Green", "Purple", "Orange", "Cyan", "Pink"]

func _change(part: int, d: int) -> void:
	if part == Look.PARTS.size():
		Game.color = posmod(Game.color + d, Tuning.MAX_PLAYERS)
	else:
		Game.look[part] = posmod(Game.look[part] + d, Look.PARTS[part][1].size())
	_show()

func _show() -> void:
	for i in Look.PARTS.size():
		labels[i].text = Look.PARTS[i][1][Game.look[i]]
	labels[-1].text = COLOR_NAMES[Game.color]
	if model:
		_views.erase(model)
		model.queue_free()
	model = pose(Vector3(1.75, 0, 2.6), Game.color, _spin, Game.look)
	model.scale = Vector3.ONE * 1.5

func _process(dt: float) -> void:
	_spin += dt * 0.7
	model.f.facing = _spin
	super(dt)

func on_back() -> void:
	Game.save()
	Game.goto(Game.wardrobe_from)
