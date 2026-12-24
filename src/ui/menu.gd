extends Screen
## Title screen.

func build() -> void:
	for i in 5:
		pose(Vector3(-0.2 + (i % 3) * 1.6, 0, 3.4 - (i / 3) * 1.8), Game.color if i == 0 else (Game.color + i) % 8, PI * 0.5 + 0.15, Game.look if i == 0 else [[1, 0, 0, 0], [3, 2, 3, 2], [8, 6, 1, 5], [9, 1, 0, 3], [2, 4, 4, 0]][i])
	var back := ColorRect.new()
	back.color = Color(UiKit.BG, 0.9)
	ui.add_child(back)
	back.anchor_bottom = 1.0
	back.offset_right = 716
	var box := VBoxContainer.new()
	ui.add_child(box)
	box.anchor_bottom = 1.0
	box.offset_left = 70
	box.offset_right = 646
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(UiKit.title("THROWING", 92, UiKit.ACCENT2))
	box.add_child(UiKit.title("SHOWDOWN", 92, UiKit.TEXT))
	if Game.message != "":
		var m := UiKit.label(Game.message, 26, UiKit.ACCENT2)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(m)
		Game.message = ""
	var solo := UiKit.big_button("PLAY SOLO", func(): Game.goto("res://scenes/lobby.tscn"))
	box.add_child(solo)
	box.add_child(UiKit.button("Host a game", _host, 34, 360))
	box.add_child(UiKit.button("Join a game", func(): Game.goto("res://scenes/join.tscn"), 34, 360))
	box.add_child(UiKit.button("Your character", func():
		Game.wardrobe_from = "res://scenes/menu.tscn"
		Game.goto("res://scenes/wardrobe.tscn"), 34, 360))
	var row := hbox(box)
	row.add_child(UiKit.button("Settings", func(): Game.goto("res://scenes/settings.tscn"), 28, 160))
	row.add_child(UiKit.button("Credits", func(): Game.goto("res://scenes/credits.tscn"), 28, 160))
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not OS.has_feature("mobile"):
		row.add_child(UiKit.button("Quit", func(): get_tree().quit(), 28, 160))
	var e: TextureRect = load("res://src/ui/intro.gd").emblem(210)
	ui.add_child(e)
	e.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	e.offset_left = -234
	e.offset_top = 24
	e.offset_right = -24
	e.offset_bottom = 234
	var v := UiKit.label("v" + Game.version(), 20, UiKit.BG)
	ui.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	solo.grab_focus()

func _host() -> void:
	var err := NetSession.create().host_game()
	if err != "":
		Game.message = err
		Game.goto("res://scenes/menu.tscn")
	else:
		Game.net.set_bots(0)
		Game.goto("res://scenes/lobby.tscn")

func on_back() -> void:
	if OS.has_feature("mobile"):
		get_tree().quit()
