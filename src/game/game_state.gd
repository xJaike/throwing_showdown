extends Node
## Autoload "Game": your profile, saved settings, match roster and scene changes.

const SAVE_PATH := "user://save.cfg"

var player_name := ""
var color := 0
var power := Powers.HOMING
var bots := 3
var settings := {"vibrate": true}
var net: NetSession = null      # null when playing solo
var message := ""               # shown once on the title screen
var roster: Array = [{"name": "Player"}, {"name": "Biscuit", "is_bot": true}]
var my_id := 0
var match_seed := 1

func _ready() -> void:
	_bind_pad("ui_accept", JOY_BUTTON_A)
	_bind_pad("ui_cancel", JOY_BUTTON_B)
	player_name = "Player %d" % randi_range(10, 99)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var p := NetSession.clean_profile({"name": cfg.get_value("player", "name", player_name),
			"color": cfg.get_value("player", "color", 0), "power": cfg.get_value("player", "power", 0)})
		player_name = p.name
		color = p.color
		power = p.power
		bots = clampi(int(cfg.get_value("match", "bots", bots)), 0, Tuning.MAX_PLAYERS - 1)
		settings.vibrate = bool(cfg.get_value("settings", "vibrate", true))

## Godot's default menu actions have no controller buttons for accept and cancel.
func _bind_pad(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	InputMap.action_add_event(action, e)

func save() -> void:
	if has_meta("no_save"):     # automated tests must not touch the player's profile
		return
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "color", color)
	cfg.set_value("player", "power", power)
	cfg.set_value("match", "bots", bots)
	cfg.set_value("settings", "vibrate", settings.vibrate)
	cfg.save(SAVE_PATH)

func profile(ready := false) -> Dictionary:
	return {"name": player_name, "color": color, "power": power, "ready": ready}

## Humans first, then bots with the colours left over and random powers.
static func build_roster(humans: Array, bot_count: int) -> Array:
	var out := []
	var used := []
	for h in humans:
		out.append({"name": h.name, "color": h.color, "power": h.power, "is_bot": false})
		used.append(h.color)
	var free := range(Tuning.MAX_PLAYERS).filter(func(c): return not c in used)
	for i in mini(bot_count, Tuning.MAX_PLAYERS - humans.size()):
		out.append({"name": Bot.NAMES[i], "color": free[i], "power": randi() % Powers.COUNT, "is_bot": true})
	return out

func start_solo() -> void:
	bots = clampi(bots, 1, Tuning.MAX_PLAYERS - 1)
	save()
	my_id = 0
	match_seed = randi()
	roster = build_roster([profile()], bots)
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
