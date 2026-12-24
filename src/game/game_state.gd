extends Node
## Autoload "Game": your profile, saved settings, match roster and scene changes.

const SAVE_PATH := "user://save.cfg"

var player_name := ""
var color := 0
var power := Powers.HOMING
var bots := 3
var look: Array = [0, 0, 0, 0]
var stage := 0                  # chosen in the lobby; Stages.RANDOM picks one per match
var match_stage := 0            # the one being played
var wardrobe_from := "res://scenes/menu.tscn"
var settings := Prefs.clean({"fps": 2} if OS.has_feature("mobile") else {})
var net: NetSession = null      # null when playing solo
var message := ""               # shown once on the title screen
var roster: Array = [{"name": "Player"}, {"name": "Biscuit", "is_bot": true}]
var my_id := 0
var firewall_asked := false     # once per run; the lobby keeps a button
var firewall_ok: Array = []     # networks already allowed through this PC's firewall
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
		look = Look.clean(cfg.get_value("player", "look", look))
		stage = Stages.clean(int(cfg.get_value("match", "stage", 0)))
		bots = clampi(int(cfg.get_value("match", "bots", bots)), 0, Tuning.MAX_PLAYERS - 1)
		var ok = cfg.get_value("network", "firewall_ok", [])
		firewall_ok = ok if ok is Array else []
		var saved := settings.duplicate()
		for r in Prefs.ROWS:
			saved[r[0]] = cfg.get_value("settings", r[0], settings[r[0]])
		settings = Prefs.clean(saved)
	apply_settings()

func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))

## The fastest the screen can go.
func screen_hz() -> int:
	return maxi(AndroidFps.max_hz(), int(round(DisplayServer.screen_get_refresh_rate())))

## Applies everything that isn't read on the spot. Scenes call it once they are built.
func apply_settings() -> void:
	var fps: int = Prefs.FPS[settings.fps]
	Engine.max_fps = fps
	AndroidFps.request(fps if fps > 0 else screen_hz())
	var q: int = settings.quality
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.scaling_3d_scale = [0.7, 1.0, 1.0][q]
	get_tree().call_group("sun", "set_shadow", q > 0)
	get_tree().call_group("touch", "use_settings", settings)
	if has_node("/root/Sfx") and get_node("/root/Sfx").is_node_ready():
		get_node("/root/Sfx").set_volumes(settings.music, settings.sfx)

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
	cfg.set_value("player", "look", look)
	cfg.set_value("match", "stage", stage)
	cfg.set_value("match", "bots", bots)
	cfg.set_value("network", "firewall_ok", firewall_ok)
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.save(SAVE_PATH)

func profile(ready := false) -> Dictionary:
	return {"name": player_name, "color": color, "power": power, "look": look, "ready": ready}

## Humans first, then bots with the colours left over and random powers.
static func build_roster(humans: Array, bot_count: int) -> Array:
	var out := []
	var used := []
	for h in humans:
		out.append({"name": h.name, "color": h.color, "power": h.power, "look": h.get("look", [0, 0, 0, 0]), "is_bot": false})
		used.append(h.color)
	var free := range(Tuning.MAX_PLAYERS).filter(func(c): return not c in used)
	for i in mini(bot_count, Tuning.MAX_PLAYERS - humans.size()):
		out.append({"name": Bot.NAMES[i], "color": free[i], "power": randi() % Powers.COUNT, "look": Look.random(), "is_bot": true})
	return out

static func pick_stage(choice: int) -> int:
	return choice if choice >= 0 else randi() % Stages.LIST.size()

func start_solo() -> void:
	match_stage = pick_stage(stage)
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
