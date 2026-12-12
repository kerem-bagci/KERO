class_name GameBoard
extends Control

## 8x8 puzzle board: manages occupied cells, placement validation,
## live line-clear previews, simultaneous horizontal/vertical clearing,
## and animated pop effects.

const GRID_SIZE := 8
const BOARD_PADDING := 12.0
const CELL_GAP := 6.0

const COLOR_BOARD_BG := Color("#1B213B")
const COLOR_BOARD_BORDER := Color("#2D365E")
const COLOR_SLOT_A := Color("#232A4A")
const COLOR_SLOT_B := Color("#262E51")

var grid: Array = [] # 8x8: null or Color

# Placement preview state
var _preview_cells: Array[Vector2i] = []
var _preview_color: Color = Color.TRANSPARENT
var _preview_clear_rows: Array[int] = []
var _preview_clear_cols: Array[int] = []
var _preview_valid: bool = false

# Active cell clear animations: Array of {pos: Vector2i, color: Color, progress: float}
var _clear_fx: Array[Dictionary] = []
# Newly placed pulse animations: Array of {pos: Vector2i, progress: float}
var _place_fx: Dictionary = {} # Vector2i -> float (0..1)


func _ready() -> void:
	reset_board()


func reset_board() -> void:
	grid.clear()
	for r in range(GRID_SIZE):
		var row: Array = []
		row.resize(GRID_SIZE)
		row.fill(null)
		grid.append(row)
	_preview_cells.clear()
	_preview_clear_rows.clear()
	_preview_clear_cols.clear()
	_preview_valid = false
	_clear_fx.clear()
	_place_fx.clear()
	queue_redraw()


func load_grid_state(saved_grid: Array) -> void:
	reset_board()
	for r in range(mini(GRID_SIZE, saved_grid.size())):
		for c in range(mini(GRID_SIZE, saved_grid[r].size())):
			grid[r][c] = saved_grid[r][c]
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false

	if not _clear_fx.is_empty():
		dirty = true
		for i in range(_clear_fx.size() - 1, -1, -1):
			_clear_fx[i]["progress"] += delta * 3.6
			if _clear_fx[i]["progress"] >= 1.0:
				_clear_fx.remove_at(i)

	if not _place_fx.is_empty():
		dirty = true
		var done_keys: Array[Vector2i] = []
		for key: Vector2i in _place_fx.keys():
			_place_fx[key] += delta * 5.5
			if _place_fx[key] >= 1.0:
				done_keys.append(key)
		for key: Vector2i in done_keys:
			_place_fx.erase(key)

	if dirty:
		queue_redraw()


func get_cell_size() -> float:
	var side := minf(size.x, size.y)
	var usable := side - BOARD_PADDING * 2.0 - CELL_GAP * float(GRID_SIZE - 1)
	return maxf(16.0, usable / float(GRID_SIZE))


func get_board_origin_local() -> Vector2:
	var side := minf(size.x, size.y)
	var offset := (size - Vector2(side, side)) * 0.5
	return offset + Vector2(BOARD_PADDING, BOARD_PADDING)


func get_cell_rect(col: int, row: int) -> Rect2:
	var cell_sz := get_cell_size()
	var step := cell_sz + CELL_GAP
	var origin := get_board_origin_local()
	return Rect2(
		origin + Vector2(float(col) * step, float(row) * step),
		Vector2(cell_sz, cell_sz)
	)


func get_cell_global_center(col: int, row: int) -> Vector2:
	var rect := get_cell_rect(col, row)
	return get_global_transform() * rect.get_center()


func global_top_left_to_grid(top_left_global: Vector2) -> Vector2i:
	var local_pos := get_global_transform().affine_inverse() * top_left_global
	var origin := get_board_origin_local()
	var step := get_cell_size() + CELL_GAP
	var rel := local_pos - origin
	return Vector2i(roundi(rel.x / step), roundi(rel.y / step))


func can_place(cells: Array[Vector2i], origin: Vector2i) -> bool:
	for offset: Vector2i in cells:
		var pos := origin + offset
		if pos.x < 0 or pos.x >= GRID_SIZE or pos.y < 0 or pos.y >= GRID_SIZE:
			return false
		if grid[pos.y][pos.x] != null:
			return false
	return true


func can_place_anywhere(cells: Array[Vector2i]) -> bool:
	for r in range(GRID_SIZE):
		for c in range(GRID_SIZE):
			if can_place(cells, Vector2i(c, r)):
				return true
	return false


func set_preview(cells: Array[Vector2i], origin: Vector2i, color: Color) -> bool:
	_preview_cells.clear()
	_preview_clear_rows.clear()
	_preview_clear_cols.clear()
	_preview_valid = can_place(cells, origin)

	if not _preview_valid:
		queue_redraw()
		return false

	_preview_color = color
	var preview_set := {}
	for offset: Vector2i in cells:
		var p := origin + offset
		_preview_cells.append(p)
		preview_set[p] = true

	# Determine which rows and columns would become full with this placement
	for r in range(GRID_SIZE):
		var row_full := true
		for c in range(GRID_SIZE):
			if grid[r][c] == null and not preview_set.has(Vector2i(c, r)):
				row_full = false
				break
		if row_full:
			_preview_clear_rows.append(r)

	for c in range(GRID_SIZE):
		var col_full := true
		for r in range(GRID_SIZE):
			if grid[r][c] == null and not preview_set.has(Vector2i(c, r)):
				col_full = false
				break
		if col_full:
			_preview_clear_cols.append(c)

	queue_redraw()
	return true


func clear_preview() -> void:
	if _preview_valid or not _preview_cells.is_empty():
		_preview_cells.clear()
		_preview_clear_rows.clear()
		_preview_clear_cols.clear()
		_preview_valid = false
		queue_redraw()


func place_piece(cells: Array[Vector2i], origin: Vector2i, color: Color) -> Dictionary:
	if not can_place(cells, origin):
		return {"success": false}

	for offset: Vector2i in cells:
		var pos := origin + offset
		grid[pos.y][pos.x] = color
		_place_fx[pos] = 0.0

	clear_preview()

	# Check all rows and columns BEFORE clearing so intersections count cleanly
	var full_rows: Array[int] = []
	for r in range(GRID_SIZE):
		var full := true
		for c in range(GRID_SIZE):
			if grid[r][c] == null:
				full = false
				break
		if full:
			full_rows.append(r)

	var full_cols: Array[int] = []
	for c in range(GRID_SIZE):
		var full := true
		for r in range(GRID_SIZE):
			if grid[r][c] == null:
				full = false
				break
		if full:
			full_cols.append(c)

	var cleared_cells := {}
	for r: int in full_rows:
		for c in range(GRID_SIZE):
			cleared_cells[Vector2i(c, r)] = true

	for c: int in full_cols:
		for r in range(GRID_SIZE):
			cleared_cells[Vector2i(c, r)] = true

	for pos: Vector2i in cleared_cells.keys():
		var cell_color: Color = grid[pos.y][pos.x]
		_clear_fx.append({
			"pos": pos,
			"color": cell_color,
			"progress": 0.0,
		})
		grid[pos.y][pos.x] = null
		_place_fx.erase(pos)

	queue_redraw()
	return {
		"success": true,
		"placed_count": cells.size(),
		"cleared_rows": full_rows,
		"cleared_cols": full_cols,
		"total_lines": full_rows.size() + full_cols.size(),
		"cleared_cell_count": cleared_cells.size(),
	}


func _draw() -> void:
	var side := minf(size.x, size.y)
	var bg_offset := (size - Vector2(side, side)) * 0.5
	var bg_rect := Rect2(bg_offset, Vector2(side, side))

	# Outer board frame
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = COLOR_BOARD_BG
	frame_style.border_color = COLOR_BOARD_BORDER
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(18)
	frame_style.shadow_color = Color(0, 0, 0, 0.35)
	frame_style.shadow_size = 12
	frame_style.shadow_offset = Vector2(0, 6)
	draw_style_box(frame_style, bg_rect)

	# Empty slots & placed blocks
	for r in range(GRID_SIZE):
		for c in range(GRID_SIZE):
			var rect := get_cell_rect(c, r)
			var slot_col := COLOR_SLOT_A if (r + c) % 2 == 0 else COLOR_SLOT_B
			BlockDraw.draw_rounded_rect(self, rect, slot_col, 7.0)

			var will_clear := _preview_valid and (
				_preview_clear_rows.has(r) or _preview_clear_cols.has(c)
			)

			var cell_val = grid[r][c]
			if cell_val != null:
				var col: Color = cell_val
				var draw_rect := rect
				var pos := Vector2i(c, r)
				if _place_fx.has(pos):
					var t: float = _place_fx[pos]
					var bump := sin(t * PI) * 0.08
					draw_rect = _scale_rect(rect, 1.0 + bump)
				if will_clear:
					col = col.lerp(_preview_color, 0.35).lightened(0.22)
				BlockDraw.draw_block(self, draw_rect, col, 1.0)
			elif will_clear:
				# Highlight empty slots in a line about to clear
				var tint := _preview_color
				tint.a = 0.22
				BlockDraw.draw_rounded_rect(self, rect, tint, 7.0)

	# Ghost placement preview
	if _preview_valid:
		for pos: Vector2i in _preview_cells:
			var rect := get_cell_rect(pos.x, pos.y)
			BlockDraw.draw_block(self, rect, _preview_color, 0.55)

	# Pop/shrink FX for cleared cells
	for fx: Dictionary in _clear_fx:
		var pos: Vector2i = fx["pos"]
		var col: Color = fx["color"]
		var t: float = fx["progress"]
		var rect := get_cell_rect(pos.x, pos.y)

		var scale_factor: float
		if t < 0.25:
			scale_factor = lerpf(1.0, 1.15, t / 0.25)
			col = col.lightened(0.45 * (t / 0.25))
		else:
			var shrink_t := (t - 0.25) / 0.75
			scale_factor = lerpf(1.15, 0.0, shrink_t * shrink_t)

		var fx_rect := _scale_rect(rect, scale_factor)
		if fx_rect.size.x > 1.0:
			BlockDraw.draw_block(self, fx_rect, col, clampf(1.0 - t * 0.85, 0.0, 1.0))


static func _scale_rect(rect: Rect2, factor: float) -> Rect2:
	var center := rect.get_center()
	var new_size := rect.size * factor
	return Rect2(center - new_size * 0.5, new_size)
