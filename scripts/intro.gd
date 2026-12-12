extends Control

## 2D animated intro splash screen featuring a bicycle riding along a road
## and the "Kerem BAĞCI" signature in the bottom-right corner.

const INTRO_DURATION := 2.9
const MENU_SCENE_PATH := "res://scenes/menu.tscn"

@onready var fade_rect: ColorRect = %FadeRect

var _elapsed: float = 0.0
var _wheel_angle: float = 0.0
var _road_scroll: float = 0.0
var _transitioning: bool = false


func _ready() -> void:
	fade_rect.color = Color(0.0705882, 0.0862745, 0.160784, 1.0)
	var fade_in := create_tween()
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.35)


func _process(delta: float) -> void:
	if _transitioning:
		return

	_elapsed += delta
	var speed := 320.0
	_road_scroll = fmod(_road_scroll + speed * delta, 96.0)
	_wheel_angle += delta * 9.0
	queue_redraw()

	if _elapsed >= INTRO_DURATION:
		_go_to_menu()


func _input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_go_to_menu()
	elif event is InputEventKey and (event as InputEventKey).pressed:
		_go_to_menu()


func _go_to_menu() -> void:
	if _transitioning:
		return
	_transitioning = true
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, 0.35)
	tween.tween_callback(func() -> void:
		get_tree().change_scene_to_file(MENU_SCENE_PATH)
	)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	# Sky backdrop
	draw_rect(Rect2(Vector2.ZERO, size), Color("#121629"))

	# Subtle stars
	var star_positions: Array[Vector2] = [
		Vector2(0.14, 0.12), Vector2(0.32, 0.08), Vector2(0.55, 0.15),
		Vector2(0.76, 0.10), Vector2(0.88, 0.22), Vector2(0.22, 0.28),
		Vector2(0.65, 0.26), Vector2(0.42, 0.20),
	]
	for i in range(star_positions.size()):
		var sp := Vector2(star_positions[i].x * w, star_positions[i].y * h)
		var alpha := 0.35 + 0.3 * sin(_elapsed * 3.0 + float(i))
		draw_circle(sp, 2.5, Color(0.88, 0.93, 1.0, alpha))

	# Moon
	draw_circle(Vector2(w * 0.78, h * 0.20), 34.0, Color("#FDE68A"))
	draw_circle(Vector2(w * 0.81, h * 0.185), 30.0, Color("#121629"))

	# Distant rolling hills
	var road_top := h * 0.62
	var hill_points := PackedVector2Array([
		Vector2(0.0, road_top),
		Vector2(0.0, road_top - 70.0),
		Vector2(w * 0.28, road_top - 110.0),
		Vector2(w * 0.58, road_top - 65.0),
		Vector2(w * 0.85, road_top - 125.0),
		Vector2(w, road_top - 80.0),
		Vector2(w, road_top),
	])
	draw_colored_polygon(hill_points, Color("#1A223E"))

	# Road surface
	var road_height := 160.0
	draw_rect(Rect2(0.0, road_top, w, road_height), Color("#1E293B"))
	draw_rect(Rect2(0.0, road_top, w, 6.0), Color("#334155"))
	draw_rect(Rect2(0.0, road_top + road_height, w, h - (road_top + road_height)), Color("#0F172A"))

	# Moving dashed center line
	var dash_y := road_top + road_height * 0.5 - 3.0
	var x := -_road_scroll
	while x < w + 96.0:
		draw_rect(Rect2(x, dash_y, 52.0, 6.0), Color("#FACC15"))
		x += 96.0

	# Bicycle moves across the road from left to right
	var progress := clampf(_elapsed / INTRO_DURATION, 0.0, 1.0)
	var eased := progress * (2.0 - progress) * 0.25 + progress * 0.75
	var bike_x := lerpf(-110.0, w + 110.0, eased)
	var bike_y := road_top + road_height * 0.45 + sin(_elapsed * 12.0) * 1.5
	_draw_bicycle(Vector2(bike_x, bike_y))


func _draw_bicycle(pos: Vector2) -> void:
	var wheel_r := 32.0
	var rear_center := pos + Vector2(-48.0, 0.0)
	var front_center := pos + Vector2(48.0, 0.0)

	# Ground shadow
	draw_rect(Rect2(pos.x - 66.0, pos.y + wheel_r + 2.0, 132.0, 6.0), Color(0.0, 0.0, 0.0, 0.35))

	# Headlight beam
	var lamp_pos := pos + Vector2(44.0, -48.0)
	var beam := PackedVector2Array([
		lamp_pos,
		lamp_pos + Vector2(140.0, -18.0),
		lamp_pos + Vector2(140.0, 38.0),
	])
	draw_colored_polygon(beam, Color(0.98, 0.85, 0.35, 0.14))

	# Wheels
	_draw_wheel(rear_center, wheel_r)
	_draw_wheel(front_center, wheel_r)

	# Frame geometry
	var bb := pos + Vector2(-8.0, 4.0)         # Bottom bracket
	var seat_top := pos + Vector2(-24.0, -44.0)
	var head_top := pos + Vector2(30.0, -44.0)
	var head_bot := pos + Vector2(36.0, -30.0)

	var frame_col := Color("#38BDF8")
	var accent_col := Color("#FACC15")

	# Rear triangle & main diamond
	draw_line(rear_center, bb, frame_col, 5.0, true)
	draw_line(rear_center, seat_top, frame_col, 4.5, true)
	draw_line(bb, seat_top, frame_col, 5.5, true)
	draw_line(bb, head_bot, frame_col, 6.0, true)
	draw_line(seat_top + Vector2(2.0, 6.0), head_top, frame_col, 5.5, true)
	# Fork & head tube
	draw_line(head_top, head_bot, frame_col, 6.0, true)
	draw_line(head_bot, front_center, frame_col, 5.0, true)

	# Seat post & saddle
	draw_line(seat_top, seat_top + Vector2(-4.0, -14.0), Color("#CBD5E1"), 4.0, true)
	draw_line(seat_top + Vector2(-18.0, -14.0), seat_top + Vector2(10.0, -14.0), accent_col, 6.5, true)

	# Handlebar stem & bars
	var stem_top := head_top + Vector2(-4.0, -14.0)
	draw_line(head_top, stem_top, Color("#CBD5E1"), 4.0, true)
	draw_line(stem_top, stem_top + Vector2(16.0, -2.0), Color("#CBD5E1"), 4.5, true)
	draw_line(stem_top + Vector2(14.0, -2.0), stem_top + Vector2(22.0, 6.0), accent_col, 5.5, true)

	# Headlight
	draw_circle(lamp_pos, 5.5, Color("#FEF08A"))

	# Crankset & rotating pedals
	draw_circle(bb, 9.0, Color("#94A3B8"))
	var pedal_offset := Vector2(cos(_wheel_angle), sin(_wheel_angle)) * 16.0
	draw_line(bb - pedal_offset, bb + pedal_offset, Color("#E2E8F0"), 3.5, true)
	draw_circle(bb + pedal_offset, 4.0, accent_col)
	draw_circle(bb - pedal_offset, 4.0, accent_col)


func _draw_wheel(center: Vector2, radius: float) -> void:
	# Outer tire
	draw_arc(center, radius, 0.0, TAU, 36, Color("#0F172A"), 7.0, true)
	# Rim
	draw_arc(center, radius - 4.0, 0.0, TAU, 36, Color("#E2E8F0"), 2.5, true)
	# Spokes
	for i in range(8):
		var ang := _wheel_angle + float(i) * (TAU / 8.0)
		var rim_pt := center + Vector2(cos(ang), sin(ang)) * (radius - 5.0)
		draw_line(center, rim_pt, Color(0.75, 0.82, 0.92, 0.65), 1.5, true)
	# Hub
	draw_circle(center, 4.5, Color("#38BDF8"))
