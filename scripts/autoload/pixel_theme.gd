extends Node
## Shared crisp retro pixel-UI styling helpers.

const COL_BG_DARK := Color(0.08, 0.11, 0.22, 1.0)
const COL_PANEL := Color(0.11, 0.16, 0.31, 0.94)
const COL_BORDER_GOLD := Color(1.0, 0.85, 0.30, 1.0)
const COL_BORDER_CYAN := Color(0.30, 0.82, 1.0, 1.0)
const COL_BTN_PRIMARY := Color(0.16, 0.56, 0.92, 1.0)
const COL_BTN_GREEN := Color(0.18, 0.68, 0.35, 1.0)
const COL_BTN_CORAL := Color(0.88, 0.30, 0.38, 1.0)
const COL_BTN_GOLD := Color(0.92, 0.64, 0.14, 1.0)
const COL_TEXT_CREAM := Color(1.0, 0.97, 0.88, 1.0)
const COL_TEXT_DIM := Color(0.72, 0.79, 0.92, 1.0)


func make_box(bg: Color, border: Color, border_w: int = 3, radius: int = 6, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


func style_button(btn: Button, bg: Color, border: Color = Color(1, 0.96, 0.82, 0.9), font_size: int = 20) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, border, 3, 8, 16, 10))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.14), COL_BORDER_GOLD, 3, 8, 16, 10))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.18), COL_BORDER_GOLD, 3, 8, 16, 10))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.24, 0.26, 0.34, 0.85), Color(0.42, 0.45, 0.55, 0.7), 2, 8, 16, 10))
	btn.add_theme_color_override("font_color", COL_TEXT_CREAM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_BORDER_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.62, 0.7))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE


func style_panel(panel: PanelContainer, bg: Color = COL_PANEL, border: Color = COL_BORDER_GOLD, pad_x: int = 18, pad_y: int = 14) -> void:
	panel.add_theme_stylebox_override("panel", make_box(bg, border, 3, 10, pad_x, pad_y))


func make_label(text: String, font_size: int = 18, color: Color = COL_TEXT_CREAM, shadow: bool = true) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if shadow:
		lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.05, 0.12, 0.9))
		lbl.add_theme_constant_override("shadow_offset_x", 2)
		lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl
