extends Screen
## Settings, opened from the title.

func build() -> void:
	shade(0.75)
	var c := CenterContainer.new()
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(SettingsPanel.make(on_back))
