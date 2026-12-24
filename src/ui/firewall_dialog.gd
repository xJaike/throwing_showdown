class_name FirewallDialog
extends Control
## Asks the host whether other devices may join through this PC's firewall, then does it.

signal closed(allowed: bool)

static var runner := ""             # tests: a program to run instead of the real one

var which := ""
var nets: Array = []
var text: Label
var allow: Button
var later: Button
var _queue: Array = []
var _pid := -1

static func make(kind: String, networks: Array) -> FirewallDialog:
	var d := FirewallDialog.new()
	d.which = kind
	d.nets = networks
	return d

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.14, 0.75)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var c := CenterContainer.new()
	add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	c.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 900
	p.add_child(box)
	box.add_child(UiKit.title("LET OTHERS JOIN?", 48, UiKit.ACCENT2))
	text = UiKit.label("This PC's firewall is keeping other devices out of your game.\n\nAllow connections from devices on your own network? Only this game's ports (UDP %s) are opened, not the internet. %s" % [Firewall.ports("-"),
		"Windows will ask you to confirm." if which == "windows" else "Your system will ask for your password."], 28)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	allow = UiKit.big_button("ALLOW CONNECTIONS", _allow)
	box.add_child(allow)
	later = UiKit.button("Not now", func(): closed.emit(false), 30, 360)
	box.add_child(later)
	allow.grab_focus()

func busy() -> bool:
	return _pid > 0

func _allow() -> void:
	if busy():
		return
	allow.disabled = true
	later.disabled = true
	text.text = "Waiting for you to confirm in the system window..."
	_queue = Firewall.commands(which, nets)
	_next()

func _next() -> void:
	if _queue.is_empty():
		closed.emit(true)
		return
	var c: Array = _queue.pop_front()
	# a separate process, so the game keeps running while the password window is open
	_pid = OS.create_process(runner if runner != "" else c[0], c[1])
	if _pid <= 0:
		_failed()

func _process(_dt: float) -> void:
	if _pid <= 0 or OS.is_process_running(_pid):
		return
	var code := OS.get_process_exit_code(_pid)
	_pid = -1
	if code == 0:
		_next()
	else:
		_failed()

func _failed() -> void:
	_pid = -1
	_queue.clear()
	allow.disabled = false
	later.disabled = false
	allow.text = "TRY AGAIN"
	var hand := Firewall.by_hand(which, nets)
	text.text = "Nothing was changed: it was cancelled or the system refused." + ("" if hand == "" else "\n\nYou can also run this in a terminal:\n" + hand)
	allow.grab_focus()
