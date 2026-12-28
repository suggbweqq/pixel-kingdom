extends Control
## Crisp retro Splash Screen revealing the Lost Crown emblem.

var timer: float = 0.0
var advanced: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_menu", true)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/backgrounds/bg_w1_green_hills.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.modulate = Color(0.65, 0.72, 0.92)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/icons/splash_logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = Vector2(360, 220)
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(logo)

	var title := PixelTheme.make_label("PIXEL KINGDOM", 48, PixelTheme.COL_BORDER_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := PixelTheme.make_label("THE LOST CROWN", 26, Color(1.0, 0.98, 0.90))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var tap := PixelTheme.make_label("TAP OR PRESS ANY KEY", 16, Color(0.85, 0.92, 1.0, 0.85))
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tap)


func _process(delta: float) -> void:
	timer += delta
	if timer >= 2.2 and not advanced:
		_go_menu()


func _input(event: InputEvent) -> void:
	if advanced:
		return
	if event is InputEventScreenTouch and event.pressed:
		_go_menu()
	elif event is InputEventMouseButton and event.pressed:
		_go_menu()
	elif event is InputEventKey and event.pressed:
		_go_menu()


func _go_menu() -> void:
	advanced = true
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
