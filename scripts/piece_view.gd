class_name PieceView
extends Control

## Interactive draggable tetromino widget living in a tray slot.
## Scales cleanly inside its tray slot when idle, and pops up to full
## board-cell scale with a mobile finger offset when dragged.

signal drag_started(piece_view: PieceView)
signal drag_moved(piece_view: PieceView, top_left_global: Vector2)
signal drag_ended(piece_view: PieceView, top_left_global: Vector2)

const DRAG_Y_OFFSET := -95.0
const TRAY_GAP := 4.0

var piece_data: PieceData = null
var slot_index: int = -1
var board_cell_size: float = 64.0
var board_cell_gap: float = 6.0
var is_placeable: bool = true
var input_locked: bool = false

var _is_dragging: bool = false
var _pointer_global: Vector2 = Vector2.ZERO
var _home_rect_global: Rect2 = Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not _is_dragging:
		pivot_offset = size * 0.5


func setup(data: PieceData, idx: int, cell_sz: float, cell_gap: float) -> void:
	piece_data = data
	slot_index = idx
	board_cell_size = cell_sz
	board_cell_gap = cell_gap
	_is_dragging = false
	top_level = false
	z_index = 0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	is_placeable = true
	scale = Vector2.ONE
	modulate = Color.WHITE
	queue_redraw()

	if data != null:
		scale = Vector2(0.2, 0.2)
		pivot_offset = size * 0.5
		var tween := create_tween()
		tween.set_ease(Tween.EASE_OUT)
		tween.set_trans(Tween.TRANS_BACK)
		tween.tween_property(self, "scale", Vector2.ONE, 0.24)


func clear_piece() -> void:
	piece_data = null
	_is_dragging = false
	top_level = false
	z_index = 0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scale = Vector2.ONE
	modulate = Color.WHITE
	queue_redraw()


func set_placeable(can_fit: bool) -> void:
	is_placeable = can_fit
	if not _is_dragging:
		modulate = Color.WHITE if can_fit else Color(1, 1, 1, 0.42)


func update_board_metrics(cell_sz: float, cell_gap: float) -> void:
	board_cell_size = cell_sz
	board_cell_gap = cell_gap
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if piece_data == null or input_locked or _is_dragging:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_begin_drag(get_global_mouse_position())
			accept_event()


func _input(event: InputEvent) -> void:
	if not _is_dragging:
		return

	if event is InputEventMouseMotion:
		_pointer_global = get_global_mouse_position()
		_update_drag_transform()
		drag_moved.emit(self, global_position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_end_drag()
			get_viewport().set_input_as_handled()


func _begin_drag(pointer_global: Vector2) -> void:
	_is_dragging = true
	_home_rect_global = get_global_rect()
	_pointer_global = pointer_global
	modulate = Color.WHITE
	scale = Vector2.ONE

	top_level = true
	z_index = 50
	_update_drag_transform()
	queue_redraw()

	drag_started.emit(self)
	drag_moved.emit(self, global_position)


func _end_drag() -> void:
	_is_dragging = false
	var drop_pos := global_position
	drag_ended.emit(self, drop_pos)


func snap_back_to_tray() -> void:
	_is_dragging = false
	top_level = false
	z_index = 0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_placeable(is_placeable)
	queue_redraw()

	# Subtle bounce when returning to tray
	pivot_offset = size * 0.5
	scale = Vector2(0.88, 0.88)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "scale", Vector2.ONE, 0.18)


func _get_drag_pixel_size() -> Vector2:
	if piece_data == null:
		return Vector2.ZERO
	return Vector2(
		float(piece_data.size.x) * board_cell_size + float(maxi(0, piece_data.size.x - 1)) * board_cell_gap,
		float(piece_data.size.y) * board_cell_size + float(maxi(0, piece_data.size.y - 1)) * board_cell_gap
	)


func _update_drag_transform() -> void:
	var drag_sz := _get_drag_pixel_size()
	size = drag_sz
	global_position = _pointer_global + Vector2(0.0, DRAG_Y_OFFSET) - drag_sz * 0.5


func _draw() -> void:
	if piece_data == null:
		return

	if _is_dragging:
		var step := board_cell_size + board_cell_gap
		for c: Vector2i in piece_data.cells:
			var rect := Rect2(
				Vector2(float(c.x) * step, float(c.y) * step),
				Vector2(board_cell_size, board_cell_size)
			)
			BlockDraw.draw_block(self, rect, piece_data.color, 0.95)
	else:
		# Fit piece cleanly inside the tray slot
		var max_dim := maxf(float(piece_data.size.x), float(piece_data.size.y))
		var avail := minf(size.x, size.y) * 0.78
		var tray_cell := minf(34.0, (avail - TRAY_GAP * maxf(0.0, max_dim - 1.0)) / maxf(1.0, max_dim))
		var step := tray_cell + TRAY_GAP

		var total_w := float(piece_data.size.x) * tray_cell + float(maxi(0, piece_data.size.x - 1)) * TRAY_GAP
		var total_h := float(piece_data.size.y) * tray_cell + float(maxi(0, piece_data.size.y - 1)) * TRAY_GAP
		var origin := (size - Vector2(total_w, total_h)) * 0.5

		for c: Vector2i in piece_data.cells:
			var rect := Rect2(
				origin + Vector2(float(c.x) * step, float(c.y) * step),
				Vector2(tray_cell, tray_cell)
			)
			BlockDraw.draw_block(self, rect, piece_data.color, 1.0)
