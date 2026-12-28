extends Control
## Premium Animated Splash Screen — Phase 2 Overhaul.

var timer: float = 0.0
var advanced: bool = false
var logo_rect: TextureRect
var base_y: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_menu", true)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/backgrounds/bg_w1_far.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg)

	var mid := TextureRect.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.texture = load("res://assets/backgrounds/bg_w1_mid.png")
	mid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mid.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(mid)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.10, 0.24, 0.42)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	logo_rect = TextureRect.new()
	logo_rect.texture = load("res://assets/icons/splash_logo.png")
	logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo_rect.custom_minimum_size = Vector2(360, 210)
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(logo_rect)

	var title := PixelTheme.make_label("PIXEL KINGDOM", 52, PixelTheme.COL_BORDER_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := PixelTheme.make_label("THE LOST CROWN  •  v3.0", 24, Color(1.0, 0.98, 0.92))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var tap := PixelTheme.make_label("TAP OR PRESS ANY KEY TO START", 16, Color(0.76, 0.94, 1.0))
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tap)


func _process(delta: float) -> void:
	timer += delta
	if logo_rect:
		logo_rect.position.y = sin(timer * 3.0) * 6.0
	if timer >= 2.4 and not advanced:
		_go_menu()


func _input(event: InputEvent) -> void:
	if advanced:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_go_menu()


func _go_menu() -> void:
	advanced = true
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
