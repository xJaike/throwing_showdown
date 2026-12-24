extends SceneTree
## Renders the app icons from the game's own models. godot --path . -s res://tools/icon.gd

func _initialize() -> void:
	await process_frame
	var fg := await _render(432, 7.2)
	fg.save_png("res://assets/icon/adaptive_fg.png")
	var mono := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	for y in 432:
		for x in 432:
			mono.set_pixel(x, y, Color(1, 1, 1, fg.get_pixel(x, y).a))
	mono.save_png("res://assets/icon/monochrome.png")
	var bg := _background(432)
	bg.save_png("res://assets/icon/adaptive_bg.png")
	var big := _background(512)
	var art := await _render(512, 5.0)
	big.blend_rect(art, Rect2i(0, 0, 512, 512), Vector2i.ZERO)
	big.save_png("res://icon.png")
	big.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	big.save_png("res://assets/icon/icon_192.png")
	quit()

func _background(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var ray := int(floorf((atan2(y - n * 0.55, x - n * 0.5) + PI) / TAU * 16.0)) % 2
			img.set_pixel(x, y, Color("#ffb52e") if ray == 0 else Color("#ffd23f"))
	return img

func _render(n: int, view: float) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(n, n)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#cfe0ff")
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view * 0.62
	vp.add_child(cam)
	cam.position = Vector3(0, 2.6, 8)
	cam.look_at(Vector3(0, 1.45, 0))
	var f := Fighter.new()
	f.look = [0, 1, 0, 0]
	f.facing = PI * 0.5 - 0.35
	f.held_item = 1
	var v := FighterView.new()
	vp.add_child(v)
	v.setup(f, false)
	var it := Item.new()
	it.kind = Item.ROCKET
	it.state = Item.HELD
	var iv := ItemView.new()
	vp.add_child(iv)
	iv.setup(it)
	var arena := Arena.new()
	arena.rings_gone = 99           # no floor, so no shadow blobs
	for i in 40:
		v.render(1.0, 0.016, arena)
		iv.render(1.0, 0.016, arena, v)
		iv.rotation.y = -0.45
		v.body.scale = Vector3.ONE
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return img
