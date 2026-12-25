extends Node
## The player's own settings, saved in user://settings.cfg: graphics, and the name
## and color others see.
## Applies what belongs to the whole game (window, upscaling, anti-aliasing, shadow
## maps); GraphicsLevelComponent applies the rest to each level. Local, never synced.
## For testing without a menu: start the game with `-- --graphics=low` (or medium,
## high, ultra).

## The graphics settings changed and were applied to the game. Levels apply theirs.
signal graphics_changed

const PATH: String = "user://settings.cfg"
const GRAPHICS_SECTION: String = "graphics"
const PLAYER_SECTION: String = "player"

## Change values, then call apply_graphics() and save().
var graphics: GraphicsSettings = GraphicsSettings.new()
## Change values, then call save(). PlayerRoster sends them when a session starts.
var player: PlayerProfile = PlayerProfile.new()

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		graphics.load_from(config, GRAPHICS_SECTION)
	player.load_from(config, PLAYER_SECTION)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--graphics="):
			graphics.apply_preset(GraphicsSettings.preset_from_name(argument.get_slice("=", 1)))
	apply_graphics()

## Applies the current graphics settings everywhere.
func apply_graphics() -> void:
	var viewport := get_viewport()
	var aa := graphics.anti_aliasing
	viewport.msaa_3d = Viewport.MSAA_2X if aa == GraphicsSettings.AntiAliasing.MSAA_2X else Viewport.MSAA_4X if aa == GraphicsSettings.AntiAliasing.MSAA_4X else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == GraphicsSettings.AntiAliasing.FXAA else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa = aa == GraphicsSettings.AntiAliasing.TAA
	viewport.scaling_3d_scale = graphics.render_scale
	var upscalers: Array[Viewport.Scaling3DMode] = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2]
	viewport.scaling_3d_mode = upscalers[graphics.upscaler] if graphics.render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	Engine.max_fps = graphics.max_fps
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if graphics.vsync else DisplayServer.VSYNC_DISABLED)
	var sizes: Array[int] = [1024, 1024, 2048, 4096, 8192]
	RenderingServer.directional_shadow_atlas_set_size(sizes[graphics.shadow_quality], true)
	var filters: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM]
	RenderingServer.directional_soft_shadow_filter_set_quality(filters[graphics.shadow_quality])
	graphics_changed.emit()

## Writes every setting to user://settings.cfg.
func save() -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	graphics.save_to(config, GRAPHICS_SECTION)
	player.save_to(config, PLAYER_SECTION)
	if config.save(PATH) != OK:
		push_error("settings: could not save %s" % PATH)
