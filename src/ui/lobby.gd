extends Screen
## Pick a name, colour and power. Used for solo play and for LAN games.

var rows: VBoxContainer
var colors: HBoxContainer
var powers: GridContainer
var about: Label
var note: Label
var go: Button
var bots_label: Label
var stage_label: Label
var _ready_up := false
var _dialog: FirewallDialog
var _page: Control
var _firewall: Button          # shown to a host whose firewall blocks others
var _fw_kind := ""
var _fw_nets: Array = []

func net() -> NetSession:
	return Game.net

func build() -> void:
	shade()
	var hosting := net() != null and net().host
	var box := page(36)
	_page = box.get_parent()
	var top := hbox(box)
	top.add_child(UiKit.button("Back", on_back, 28, 150))
	top.add_child(UiKit.title("SOLO MATCH" if net() == null else "LOBBY", 48, UiKit.ACCENT2))
	note = UiKit.label("", 24, UiKit.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(note)
	_firewall = UiKit.button("Allow connections", _ask_firewall, 26, 260)
	_firewall.visible = false
	top.add_child(_firewall)
	var mid := hbox(box, 28)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows = VBoxContainer.new()
	rows.custom_minimum_size.x = 470
	rows.add_theme_constant_override("separation", 8)
	mid.add_child(rows)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(right)
	var who := hbox(right)
	var name_edit := LineEdit.new()
	name_edit.text = Game.player_name
	name_edit.max_length = 12
	name_edit.custom_minimum_size = Vector2(300, 66)
	name_edit.text_changed.connect(func(t):
		Game.player_name = NetSession.clean_profile({"name": t}).name
		_changed())
	who.add_child(name_edit)
	colors = hbox(who, 6)
	for i in Tuning.MAX_PLAYERS:
		var b := UiKit.button("", func(): _pick_color(i), 20, 62)
		b.custom_minimum_size = Vector2(62, 66)
		colors.add_child(b)
	who.add_child(UiKit.button("Character", _wardrobe, 26, 170))
	right.add_child(UiKit.label("Choose your power", 28))
	powers = GridContainer.new()
	powers.columns = 2
	powers.add_theme_constant_override("h_separation", 12)
	powers.add_theme_constant_override("v_separation", 10)
	right.add_child(powers)
	for i in Powers.COUNT:
		var b := UiKit.button(Powers.INFO[i].name, func(): _pick_power(i), 27)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 68
		b.focus_entered.connect(func(): _describe(i))
		b.mouse_entered.connect(func(): _describe(i))
		powers.add_child(b)
	about = UiKit.label("", 26, UiKit.TEXT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.y = 72
	right.add_child(about)
	var bottom := hbox(box)
	if net() == null or hosting:
		bottom.add_child(UiKit.button("-", func(): _bots(-1), 36, 76))
		bots_label = UiKit.label("", 28)
		bots_label.custom_minimum_size.x = 130
		bots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bottom.add_child(bots_label)
		bottom.add_child(UiKit.button("+", func(): _bots(1), 36, 76))
	var picks := net() == null or hosting
	if picks:
		bottom.add_child(UiKit.button("<", func(): _stage(-1), 36, 76))
	stage_label = UiKit.label("", 26)
	stage_label.custom_minimum_size.x = 430
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(stage_label)
	if picks:
		bottom.add_child(UiKit.button(">", func(): _stage(1), 36, 76))
	if hosting:
		net().stage = Game.stage
		net().push_lobby()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	go = UiKit.big_button("START" if net() == null or hosting else "READY", _go)
	bottom.add_child(go)
	if net():
		net().lobby_changed.connect(_refresh)
		net().set_profile(Game.profile())
	_describe(Game.power)
	_refresh()
	go.grab_focus()
	if hosting:
		_check_firewall()

func _check_firewall() -> void:
	if Game.has_meta("no_save") and not Game.has_meta("firewall_test"):
		return                  # automated tests must not depend on this PC's firewall
	_fw_kind = Firewall.kind()
	_fw_nets = Firewall.blocked(_fw_kind, Game.firewall_ok)
	_firewall.visible = not _fw_nets.is_empty()
	if _firewall.visible and not Game.firewall_asked:
		_ask_firewall()

func _ask_firewall() -> void:
	if _dialog:
		return
	Game.firewall_asked = true
	_dialog = FirewallDialog.make(_fw_kind, _fw_nets)
	_page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_dialog.closed.connect(_firewall_done)
	ui.add_child(_dialog)

func _firewall_done(allowed: bool) -> void:
	_dialog.queue_free()
	_dialog = null
	_page.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if allowed:
		Game.firewall_ok = Game.firewall_ok + _fw_nets
		Game.save()
		_firewall.visible = false
	go.grab_focus()

func _changed() -> void:
	if net():
		net().set_profile(Game.profile(_ready_up))
	_refresh()

func _pick_color(i: int) -> void:
	Game.color = i
	_changed()

func _pick_power(i: int) -> void:
	Game.power = i
	_describe(i)
	_changed()

func _describe(i: int) -> void:
	var cd: float = Powers.INFO[i].cd
	about.text = "%s: %s%s" % [Powers.INFO[i].name, Powers.INFO[i].text, " (%d s cooldown)" % int(cd) if cd > 0.0 else ""]

func _stage(d: int) -> void:
	var n := Stages.LIST.size() + 1
	Game.stage = posmod(Game.stage + 1 + d, n) - 1
	if net():
		net().set_stage(Game.stage)
	_refresh()

func _wardrobe() -> void:
	Game.save()
	Game.wardrobe_from = "res://scenes/lobby.tscn"
	Game.goto("res://scenes/wardrobe.tscn")

func _bots(d: int) -> void:
	if net():
		net().set_bots(net().bots + d)
	else:
		Game.bots = clampi(Game.bots + d, 1, Tuning.MAX_PLAYERS - 1)
		_refresh()

func _go() -> void:
	Game.save()
	if net() == null:
		Game.start_solo()
	elif net().host:
		net().start_match()
	else:
		_ready_up = not _ready_up
		_changed()

func _refresh() -> void:
	var list := []
	var mine := {}
	var bots := Game.bots
	if net():
		bots = net().bots
		var ids := net().players.keys()
		ids.sort()
		for id in ids:
			var p: Dictionary = net().players[id]
			list.append([p, "HOST" if id == 1 else ("READY" if p.ready else "choosing"), id == net().my_peer()])
			if id == net().my_peer():
				mine = p
	else:
		mine = Game.profile()
		list.append([mine, "", true])
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	for e in list:
		_row(e[0].name + ("  (you)" if e[2] else ""), UiKit.player_color(e[0].color), Powers.INFO[e[0].power].name, e[1])
	for i in bots:
		_row(Bot.NAMES[i], Color("#7a869c"), "Random power", "BOT")
	for i in Tuning.MAX_PLAYERS - list.size() - bots:
		_row("Open", Color(1, 1, 1, 0.12), "", "")
	if mine.is_empty():
		return
	for i in Tuning.MAX_PLAYERS:
		var taken := list.any(func(e): return e[0].color == i and not e[2])
		var b: Button = colors.get_child(i)
		b.disabled = taken
		var c := UiKit.player_color(i)
		b.text = "X" if taken else ""
		var edge: Color = Color.WHITE if mine.color == i else Color(0, 0, 0, 0.3)
		for st in ["normal", "hover", "pressed"]:
			var s := UiKit._box(c, edge)
			s.set_border_width_all(5 if mine.color == i else 2)
			b.add_theme_stylebox_override(st, s)
		b.add_theme_stylebox_override("disabled", UiKit._box(Color(c, 0.25), Color(0, 0, 0, 0)))
	for i in Powers.COUNT:
		var b: Button = powers.get_child(i)
		var on: bool = Game.power == i
		var c := Powers.color(i)
		b.add_theme_stylebox_override("normal", UiKit._box(Color(c, 0.45 if on else 0.12), c if on else Color(c, 0.35)))
	var st: int = net().stage if net() else Game.stage
	stage_label.text = Stages.title(st) + ("\n" + Stages.LIST[st].text if st >= 0 else "\nA different one each match.")
	if bots_label:
		bots_label.text = "%d bot%s" % [bots, "" if bots == 1 else "s"]
	if net() == null:
		note.text = ""
	elif net().host:
		note.text = "Others on this Wi-Fi: Join a game, or type %s" % " or ".join(LanDiscovery.local_ipv4().slice(0, 2))
		go.disabled = not net().can_start()
		if net().players.size() + bots < 2:
			note.text += "\nAdd a bot or wait for a player to start."
	else:
		go.text = "NOT READY" if _ready_up else "READY"
		note.text = "Match running. You'll be in the next one." if net().in_match else ("Waiting for the host to start." if _ready_up else "")

func _row(title: String, c: Color, sub: String, tag: String) -> void:
	var p := PanelContainer.new()
	var st := UiKit._box(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 10)
	st.border_color = c
	st.set_border_width_all(0)
	st.border_width_left = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size.y = 66
	rows.add_child(p)
	var h := hbox(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UiKit.label(title, 25, UiKit.TEXT if title != "Open" else UiKit.MUTED))
	if sub != "":
		v.add_child(UiKit.label(sub, 19, UiKit.MUTED))
	h.add_child(UiKit.label(tag, 20, UiKit.ACCENT2 if tag in ["READY", "HOST"] else UiKit.MUTED))

func on_back() -> void:
	if _dialog:
		if not _dialog.busy():
			_firewall_done(false)
		return
	Game.save()
	if net():
		net().leave()
	super()
