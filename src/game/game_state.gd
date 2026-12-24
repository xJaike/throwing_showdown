extends Node
## Autoload "Game": who is playing, saved settings and scene changes.

const SAVE_PATH := "user://save.cfg"

var player_name := "Player"
var bots := 3
var settings := {"vibrate": true}
var roster: Array = [{"name": "Player"}, {"name": "Biscuit", "is_bot": true}]
var my_id := 0
var match_seed := 1

func _ready() -> void:
	_bind_pad("ui_accept", JOY_BUTTON_A)
	_bind_pad("ui_cancel", JOY_BUTTON_B)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		player_name = str(cfg.get_value("player", "name", player_name)).left(12)
		bots = clampi(int(cfg.get_value("match", "bots", bots)), 1, Tuning.MAX_PLAYERS - 1)
		settings.vibrate = bool(cfg.get_value("settings", "vibrate", true))

## Godot's default menu actions have no controller buttons for accept and cancel.
func _bind_pad(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	InputMap.action_add_event(action, e)

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("match", "bots", bots)
	cfg.set_value("settings", "vibrate", settings.vibrate)
	cfg.save(SAVE_PATH)

func start_solo(n: int) -> void:
	bots = clampi(n, 1, Tuning.MAX_PLAYERS - 1)
	save()
	my_id = 0
	match_seed = randi()
	roster = [{"name": player_name, "color": 0}]
	for i in bots:
		roster.append({"name": Bot.NAMES[i], "color": i + 1, "is_bot": true})
	goto("res://scenes/match.tscn")

func goto(scene: String) -> void:
	get_tree().change_scene_to_file.call_deferred(scene)

func vibrate(ms: int, strength := 0.5) -> void:
	if not settings.vibrate:
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, strength * 0.6, strength, ms / 1000.0)
