extends Node3D

func _ready() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#e9dac2")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#fff3db")
	environment.environment.ambient_light_energy = 0.55
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -25, 0)
	light.light_energy = 1.0
	add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0.02, 0.22, 0.28)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.39
	add_child(camera)
	camera.look_at(Vector3(0.02, 0.01, 0))
	camera.make_current()
	var base: String = get_script().resource_path.get_base_dir()
	for entry in [["fortune_cookie_cozy.glb", -0.10], ["cookie_half_left.glb", 0.01], ["cookie_half_right.glb", 0.019], ["fortune_cookie_pile_lod.glb", 0.13]]:
		var model := (load(base + "/" + entry[0]) as PackedScene).instantiate() as Node3D
		model.position.x = entry[1]
		add_child(model)
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Label.new()
	title.position = Vector2(35, 25)
	title.text = "FORTUNE CRACK · COZY COOKIE\nTripo → Blender → Godot · asset preview"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#4b3825"))
	ui.add_child(title)
	var caption := Label.new()
	caption.position = Vector2(75, 570)
	caption.text = "Whole cookie                       Broken shells                         Pile LOD"
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color("#4b3825"))
	ui.add_child(caption)
	if OS.get_cmdline_user_args().has("--capture-cookie"):
		for frame in range(5):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://cookie-godot.png")
		print("COOKIE_GODOT_CHECK passed")
		get_tree().quit()
