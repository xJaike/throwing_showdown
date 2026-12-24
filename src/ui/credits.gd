extends Screen
## Who made it, where to find them, and the licences of what the game is built with.

const LINKS := [["Website: jakesidequests.com", "https://jakesidequests.com"],
	["Facebook: Jake Side Quests", "https://www.facebook.com/JakeSideQuests"],
	["Source code on GitHub", "https://github.com/xJaike/throwing_showdown"]]

static func licences() -> String:
	var out := "Fonts: Russo One and Exo 2, under the SIL Open Font License.\n\nMade with Godot Engine.\n\n" + Engine.get_license_text()
	for f in ["OFL-RussoOne.txt", "OFL-Exo2.txt"]:
		out += "\n\n----------------------------------------\n\n" + FileAccess.get_file_as_string("res://assets/fonts/" + f)
	out += "\n\n----------------------------------------\n\nGodot Engine includes these components:\n"
	for c in Engine.get_copyright_info():
		out += "\n" + c.name
		for p in c.parts:
			out += "\n    (c) " + "\n    (c) ".join(p.copyright) + "\n    Licence: " + p.license
	var texts := Engine.get_license_info()
	for k in texts:
		out += "\n\n----------------------------------------\n%s\n\n%s" % [k, texts[k]]
	return out

func build() -> void:
	shade(0.92)
	var box := page(40)
	var top := hbox(box)
	var back := UiKit.button("Back", on_back, 28, 160)
	top.add_child(back)
	top.add_child(UiKit.title("CREDITS", 52, UiKit.ACCENT2))
	var mid := hbox(box, 40)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 620
	mid.add_child(left)
	left.add_child(UiKit.label("Throwing Showdown " + Game.version(), 32))
	left.add_child(UiKit.label("Made by Jake Side Quests", 32, UiKit.ACCENT2))
	for l in LINKS:
		left.add_child(UiKit.button(l[0], func(): OS.shell_open(l[1]), 28, 600))
	var text := RichTextLabel.new()
	text.text = licences()
	text.add_theme_font_size_override("normal_font_size", 18)
	text.add_theme_color_override("default_color", UiKit.MUTED)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.focus_mode = Control.FOCUS_ALL
	mid.add_child(text)
	back.grab_focus()
