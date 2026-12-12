class_name UIStyle
extends RefCounted

## Shared tactile 3D-arcade mobile button styling with bottom bevel,
## top glossy highlight strip, drop shadow, and subtle press bounce.


static func style_button(
	btn: Button,
	normal_col: Color,
	hover_col: Color,
	text_col: Color = Color("#F8FAFC"),
	radius: int = 15,
	lip_depth: int = 6
) -> void:
	var border_col := normal_col.darkened(0.42)

	var normal := StyleBoxFlat.new()
	normal.bg_color = normal_col
	normal.border_color = border_col
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = lip_depth
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8 + maxi(0, lip_depth - 2)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 4)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_col
	hover.border_color = hover_col.darkened(0.35)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = hover_col.darkened(0.12)
	pressed.border_color = border_col
	pressed.border_width_top = maxi(3, lip_depth - 1)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 10
	pressed.content_margin_bottom = 8
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)

	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color("#1E243D")
	disabled.border_color = Color("#2C3558")
	disabled.set_border_width_all(2)
	disabled.set_corner_radius_all(radius)
	disabled.set_content_margin_all(10)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#64748B"))

	# Subtle glossy top highlight strip inside the button face
	if not btn.has_node("_Gloss"):
		var gloss := Panel.new()
		gloss.name = "_Gloss"
		gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gloss.show_behind_parent = false
		gloss.anchor_left = 0.04
		gloss.anchor_right = 0.96
		gloss.anchor_top = 0.08
		gloss.anchor_bottom = 0.40
		gloss.offset_left = 0.0
		gloss.offset_right = 0.0
		gloss.offset_top = 0.0
		gloss.offset_bottom = 0.0
		gloss.visible = not btn.disabled

		var gloss_style := StyleBoxFlat.new()
		gloss_style.bg_color = Color(1.0, 1.0, 1.0, 0.22)
		gloss_style.set_corner_radius_all(maxi(4, radius - 4))
		gloss.add_theme_stylebox_override("panel", gloss_style)
		btn.add_child(gloss)

		# Tactile press bounce centered on the button
		btn.resized.connect(func() -> void:
			btn.pivot_offset = btn.size * 0.5
		)
		btn.button_down.connect(func() -> void:
			if btn.disabled:
				return
			btn.pivot_offset = btn.size * 0.5
			var tw := btn.create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(btn, "scale", Vector2(0.95, 0.95), 0.07)
		)
		btn.button_up.connect(func() -> void:
			btn.pivot_offset = btn.size * 0.5
			var tw := btn.create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(btn, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		)
	else:
		var existing_gloss := btn.get_node("_Gloss") as Control
		existing_gloss.visible = not btn.disabled
