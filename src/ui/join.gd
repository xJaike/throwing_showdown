extends Screen
## Finds games on the same Wi-Fi, or joins by typed address.

var list: VBoxContainer
var status: Label
var ip: LineEdit
var back: Button
var _joining := false
var _count := 0
var _buttons := {}              # session id -> button

func build() -> void:
	shade()
	var net := NetSession.create()
	net.discovery.start_client()
	net.join_result.connect(_on_result)
	var box := page()
	var top := hbox(box)
	back = UiKit.button("Back", on_back, 28, 160)
	top.add_child(back)
	top.add_child(UiKit.title("JOIN A GAME", 52, UiKit.ACCENT2))
	status = UiKit.label("Looking for games on this Wi-Fi...", 28, UiKit.MUTED)
	box.add_child(status)
	list = VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(list)
	var row := hbox(box)
	row.add_child(UiKit.label("Not listed? Type the host's address:", 26, UiKit.MUTED))
	ip = LineEdit.new()
	ip.placeholder_text = "192.168.1.20"
	ip.custom_minimum_size = Vector2(320, 70)
	ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	ip.text_submitted.connect(func(_t): _join_typed())
	row.add_child(ip)
	row.add_child(UiKit.button("Join", _join_typed, 30, 160))
	back.grab_focus()

func _process(dt: float) -> void:
	super(dt)
	if Game.net == null or _joining:
		return
	var hosts: Dictionary = Game.net.discovery.hosts
	var seen := {}
	for k in hosts:
		var h: Dictionary = hosts[k]
		if seen.has(h.sid):         # same game at a second address
			continue
		seen[h.sid] = true
		if not _buttons.has(h.sid):
			var b := UiKit.button("", _join_host.bind(h.sid), 32, 700)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			list.add_child(b)
			_buttons[h.sid] = b
			if _buttons.size() == 1 and not ip.has_focus():
				b.grab_focus()
		_buttons[h.sid].text = "%s's game     %d/%d players%s" % [h.name, h.players, Tuning.MAX_PLAYERS, "     (match running)" if h.busy else ""]
	for sid in _buttons.keys():
		if not seen.has(sid):
			if _buttons[sid].has_focus():
				back.grab_focus()
			_buttons[sid].queue_free()
			_buttons.erase(sid)
	if seen.size() != _count:
		_count = seen.size()
		status.text = "Looking for games on this Wi-Fi..." if _count == 0 else "Games found:"

func _join_host(sid: int) -> void:
	if Game.net:
		var hosts: Dictionary = Game.net.discovery.hosts
		var at := hosts.keys().filter(func(k): return hosts[k].sid == sid)
		if not at.is_empty():
			_join(at[0], at)

func _join_typed() -> void:
	var a := ip.text.strip_edges().replace(",", ".")
	if a.is_valid_ip_address():
		_join(a)
	else:
		status.text = "That is not an address like 192.168.1.20."

func _join(address: String, others := []) -> void:
	if _joining or Game.net == null:
		return
	_joining = true
	status.text = "Joining..."
	Game.net.join_game(address, others)

func _on_result(ok: bool, _reason: String) -> void:
	Game.goto("res://scenes/lobby.tscn" if ok else "res://scenes/menu.tscn")

func on_back() -> void:
	if Game.net:
		Game.net.leave()
	super()
