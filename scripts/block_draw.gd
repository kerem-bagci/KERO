class_name BlockDraw
extends RefCounted

## Shared procedural block renderer for consistent rounded bevel blocks
## across the 8x8 board, drag preview, and tray pieces.


static func draw_rounded_rect(
	canvas: CanvasItem,
	rect: Rect2,
	color: Color,
	radius: float = 8.0
) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	var r := int(roundf(radius))
	style.corner_radius_top_left = r
	style.corner_radius_top_right = r
	style.corner_radius_bottom_left = r
	style.corner_radius_bottom_right = r
	style.anti_aliasing = true
	canvas.draw_style_box(style, rect)


static func draw_block(
	canvas: CanvasItem,
	rect: Rect2,
	base_color: Color,
	alpha: float = 1.0
) -> void:
	var radius := clampf(rect.size.x * 0.18, 4.0, 12.0)

	# Bottom bevel / shadow edge
	var shadow_col := base_color.darkened(0.32)
	shadow_col.a *= alpha
	draw_rounded_rect(canvas, rect, shadow_col, radius)

	# Main face slightly inset toward top to reveal bottom rim
	var face_inset := maxf(2.0, rect.size.x * 0.06)
	var face_rect := Rect2(
		rect.position + Vector2(1.0, 1.0),
		Vector2(rect.size.x - 2.0, rect.size.y - face_inset - 1.0)
	)
	var main_col := base_color
	main_col.a *= alpha
	draw_rounded_rect(canvas, face_rect, main_col, maxf(2.0, radius - 1.0))

	# Subtle top glossy highlight strip
	var highlight_rect := Rect2(
		face_rect.position + Vector2(face_rect.size.x * 0.14, face_rect.size.y * 0.10),
		Vector2(face_rect.size.x * 0.72, maxf(3.0, face_rect.size.y * 0.18))
	)
	var hi_col := base_color.lightened(0.35)
	hi_col.a = 0.45 * alpha
	draw_rounded_rect(canvas, highlight_rect, hi_col, maxf(1.5, radius * 0.4))
