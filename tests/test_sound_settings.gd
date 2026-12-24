extends "res://tests/test_case.gd"

func test_every_match_event_has_a_sound_or_is_meant_to_be_silent() -> void:
	var re := RegEx.create_from_string("emit\\(\"([a-z_]+)\"")
	var found := re.search_all(FileAccess.get_file_as_string("res://src/core/match_sim.gd"))
	check(found.size() > 20, "events found")
	for m in found:
		var e := m.get_string(1)
		check(Sounds.EVENTS.has(e) != Sounds.SILENT.has(e), "sound decided for " + e)

func test_every_sound_has_a_file() -> void:
	for n in Sounds.EVENTS.values().map(func(r): return r[0]) + Sounds.OTHERS + ["music_menu", "music_battle"]:
		check(ResourceLoader.exists("res://assets/audio/%s.wav" % n), n)

func test_settings_survive_bad_or_old_saves() -> void:
	var d := Prefs.clean({})
	eq(d.size(), Prefs.ROWS.size(), "defaults complete")
	var c := Prefs.clean({"music": 99, "sfx": -4, "vibrate": true, "quality": "high", "fps": 2.0, "junk": 1})
	eq(c.music, 10, "too high")
	eq(c.sfx, 0, "too low")
	eq(c.vibrate, 1, "old on/off value")
	eq(c.quality, 1, "wrong type")
	eq(c.fps, 2, "number")
	check(not c.has("junk"), "unknown dropped")
