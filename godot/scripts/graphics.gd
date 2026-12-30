class_name Graphics
extends Node
## Applies the Graphics page to the window, renderer, sun and grass.

const SHADOW_SIZES := {"Low": 2048, "Medium": 4096, "High": 8192}
const SHADOW_FILTERS := {
	"Low": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	"Medium": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	"High": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
}
const MSAA := {"MSAA 2x": Viewport.MSAA_2X, "MSAA 4x": Viewport.MSAA_4X, "MSAA 8x": Viewport.MSAA_8X}
const GRASS := {"Off": 0.0, "Low": 0.25, "Medium": 0.5, "High": 1.0}
const VSYNC := {"Off": DisplayServer.VSYNC_DISABLED, "On": DisplayServer.VSYNC_ENABLED, "Adaptive": DisplayServer.VSYNC_ADAPTIVE}
const WINDOW_MODES := {
	"Windowed": DisplayServer.WINDOW_MODE_WINDOWED,
	"Borderless fullscreen": DisplayServer.WINDOW_MODE_FULLSCREEN,
	"Exclusive fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
}

# The window as last set from here. Static, because the window outlives "Start over".
static var _window := ["Windowed", "1600 x 900"]


func apply(settings: GameSettings) -> void:
	var environment: Environment = (%Environment as WorldEnvironment).environment
	environment.tonemap_exposure = settings.factor("brightness")
	environment.ssao_enabled = settings.value("ssao")
	(%Camera as Camera3D).fov = settings.value("fov")
	(%Grass as Grass).set_density(GRASS[settings.value("grass")])

	var shadows: String = settings.value("shadows")
	(%Sun as DirectionalLight3D).shadow_enabled = shadows != "Off"
	(%Headlamp as SpotLight3D).shadow_enabled = shadows != "Off"
	if shadows != "Off":
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[shadows], true)
		RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[shadows])

	var view := get_viewport()
	var scale := settings.factor("render_scale")
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale
	var smoothing: String = settings.value("antialiasing")
	view.msaa_3d = MSAA.get(smoothing, Viewport.MSAA_DISABLED)
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if smoothing == "FXAA" else Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = smoothing == "TAA"
	view.anisotropic_filtering_level = ["Off", "2x", "4x", "8x", "16x"].find(settings.value("textures")) as Viewport.AnisotropicFiltering
	get_window().content_scale_factor = settings.factor("ui_scale")

	var limit: String = settings.value("max_fps")
	Engine.max_fps = 0 if limit == "Unlimited" else limit.to_int()
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_vsync_mode() != VSYNC[settings.value("vsync")]:
		DisplayServer.window_set_vsync_mode(VSYNC[settings.value("vsync")])
	_apply_window(settings.value("window_mode"), settings.value("window_size"))


## Only touches the window when its own settings change, so a window you
## resized by hand stays as it is.
func _apply_window(mode: String, size: String) -> void:
	var wanted := [mode, size]
	if wanted == _window:
		return
	_window = wanted
	DisplayServer.window_set_mode(WINDOW_MODES[mode])
	if mode != "Windowed":
		return
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var pixels := Vector2i(size.get_slice(" x ", 0).to_int(), size.get_slice(" x ", 1).to_int()).min(screen.size)
	DisplayServer.window_set_size(pixels)
	DisplayServer.window_set_position(screen.position + (screen.size - pixels) / 2)
