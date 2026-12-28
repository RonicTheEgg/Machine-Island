extends Node
# Graphics settings: High is the level as it was made, presets change the level, the values survive a
# config file, and lights follow the light distance. Never writes the real user://settings.cfg.
# Test autoload; not part of the game. Roles: sp (checks), shot (Low and High screenshots).
var role := OS.get_environment("T_ROLE")
func _ready() -> void:
	if role == "sp": sp()
	elif role == "shot": shot()
func say(s) -> void: print("[%s] %s" % [role, s])
func ok(n, c) -> void: say(("PASS " if c else "FAIL ") + n)
func w(t) -> void: await get_tree().create_timer(t).timeout
func main() -> Node: return get_tree().current_scene
func level() -> Node: return GraphicsLevelComponent.find_in(get_tree().root.find_children("Map", "", true, false)[0]).get_parent()
func env() -> Environment: return (level().get_node("WorldEnvironment") as WorldEnvironment).environment
func sun() -> DirectionalLight3D: return level().get_node("DirectionalLight3D")
func terrain() -> Terrain: return level().get_node("Terrain")
func sky() -> ShaderMaterial: return env().sky.sky_material
func set_preset(p: GraphicsSettings.Preset) -> void:
	Settings.graphics.apply_preset(p); Settings.apply_graphics()
func sp() -> void:
	await w(5.0)
	var e := env(); var g := Settings.graphics
	ok("starts on High", g.preset == GraphicsSettings.Preset.HIGH)
	ok("High is the level as it was made", e.ssr_enabled and e.ssil_enabled and e.glow_enabled and e.volumetric_fog_enabled and !e.ssao_enabled and sun().shadow_enabled and sun().directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and is_equal_approx(sun().directional_shadow_max_distance, 100.0))
	ok("High keeps the clouds, grass and trees (%s, %.1f/%.0f, %.0f)" % [sky().get_shader_parameter("march_steps"), terrain().grass_density, terrain().grass_view_distance, terrain().tree_view_distance], sky().get_shader_parameter("march_steps") == 48 and is_equal_approx(terrain().grass_density, 1.5) and is_equal_approx(terrain().grass_view_distance, 80.0) and is_equal_approx(terrain().tree_view_distance, 160.0) and get_viewport().msaa_3d == Viewport.MSAA_2X)
	var heard := [0]; Settings.graphics_changed.connect(func(): heard[0] += 1)
	set_preset(GraphicsSettings.Preset.LOW); await w(1.5)
	ok("Low turns the costly effects off", !e.ssr_enabled and !e.ssil_enabled and !e.volumetric_fog_enabled and e.glow_enabled and sun().directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and is_equal_approx(sun().directional_shadow_max_distance, 50.0))
	ok("Low: cheaper clouds, less grass, nearer trees (%s, %.2f, %.0f)" % [sky().get_shader_parameter("march_steps"), terrain().grass_density, terrain().tree_view_distance], sky().get_shader_parameter("march_steps") == 24 and is_equal_approx(terrain().grass_density, 0.75) and is_equal_approx(terrain().tree_view_distance, 110.0) and e.sky.radiance_size == Sky.RADIANCE_SIZE_64)
	ok("Low: far trees end nearer", is_equal_approx(FarTreesComponent.find_in(terrain()).view_distance, 400.0))
	ok("Low: render scale and FXAA", is_equal_approx(get_viewport().scaling_3d_scale, 0.75) and get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA and get_viewport().msaa_3d == Viewport.MSAA_DISABLED)
	ok("levels were told once", heard[0] == 1)
	var glow := NightGlowComponent.find_in(main().get_node("World/EntityRoot").get_children().filter(func(n): return n is Player)[0])
	ok("player lights follow the light distance (%.0f)" % glow.distance_fade_begin, is_equal_approx(glow.distance_fade_begin, 30.0))
	ok("grass and trees are built again", terrain().get_node_or_null("GrassChunks") == null or terrain().get_node("GrassChunks").get_child_count() > 0)
	g.shadow_quality = GraphicsSettings.Quality.OFF; Settings.apply_graphics(); await w(0.2)
	ok("shadows can be off", !sun().shadow_enabled)
	var config := ConfigFile.new(); g.preset = GraphicsSettings.Preset.CUSTOM; g.grass_distance = 55.0; g.save_to(config, "graphics")
	var back := GraphicsSettings.new(); back.load_from(config, "graphics")
	ok("values survive a config file", back.preset == GraphicsSettings.Preset.CUSTOM and is_equal_approx(back.grass_distance, 55.0) and back.shadow_quality == GraphicsSettings.Quality.OFF and !back.reflections)
	config.set_value("graphics", "render_scale", "broken"); back.load_from(config, "graphics")
	ok("a broken value is ignored", is_equal_approx(back.render_scale, 0.75))
	set_preset(GraphicsSettings.Preset.ULTRA); await w(0.5)
	ok("Ultra adds ambient occlusion and more grass", e.ssao_enabled and is_equal_approx(terrain().grass_density, 2.25) and sky().get_shader_parameter("march_steps") == 64)
	set_preset(GraphicsSettings.Preset.HIGH); await w(0.5)
	ok("back to High", e.ssil_enabled and !e.ssao_enabled and is_equal_approx(terrain().grass_density, 1.5) and sky().get_shader_parameter("march_steps") == 48)
	# The mouse turns the view by screen pixels, not by the stretched ones of the window.
	var p: Player = main().get_node("World/EntityRoot").get_children().filter(func(n): return n is Player)[0]
	var cam := CameraComponent.find_in(p); var knock_cam := KnockCameraComponent.find_in(p)
	var motion := InputEventMouseMotion.new(); motion.relative = Vector2(300, 0); motion.screen_relative = Vector2(100, 0)
	var turn := p.rotation.y; cam._input(motion); turn = angle_difference(turn, p.rotation.y)
	ok("mouse look ignores the window stretch (%.1f degrees)" % rad_to_deg(turn), is_equal_approx(rad_to_deg(turn), -100.0 * cam.sensitivity))
	var yaw := knock_cam.yaw; knock_cam.set_process(true); knock_cam._input(motion); knock_cam.set_process(false)
	ok("so does the knocked camera (%.1f degrees)" % rad_to_deg(knock_cam.yaw - yaw), is_equal_approx(rad_to_deg(knock_cam.yaw - yaw), -100.0 * knock_cam.sensitivity))
	ok("never wrote the real settings file", !FileAccess.file_exists(Settings.PATH))
	get_tree().quit()
func snap(n: String) -> void:
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("T_OUT") + "/" + n + ".png"); say("shot " + n)
func shot() -> void:
	await w(8.0)
	var p: Player = main().get_node("World/EntityRoot").get_children().filter(func(n): return n is Player)[0]
	p.get_node("CameraRoot").rotation.x = -0.1
	for preset in [GraphicsSettings.Preset.LOW, GraphicsSettings.Preset.MEDIUM, GraphicsSettings.Preset.HIGH]:
		set_preset(preset); await w(4.0); await snap(GraphicsSettings.Preset.keys()[preset].to_lower())
	get_tree().quit()
