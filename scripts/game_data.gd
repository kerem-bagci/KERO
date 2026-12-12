class_name GameData
extends RefCounted

## Shared persistence helper for player profile, personal best,
## leaderboard rankings, audio settings, and in-progress game resume.

const SAVE_PATH := "user://save_data.cfg"
const MAX_LEADERBOARD_ENTRIES := 50

static var resume_requested: bool = false


static func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return cfg


static func get_player_name() -> String:
	var cfg := _load_cfg()
	var n := str(cfg.get_value("profile", "player_name", "Oyuncu")).strip_edges()
	return "Oyuncu" if n.is_empty() else n


static func set_player_name(new_name: String) -> void:
	var clean := new_name.strip_edges()
	if clean.is_empty():
		clean = "Oyuncu"
	var cfg := _load_cfg()
	cfg.set_value("profile", "player_name", clean)
	cfg.save(SAVE_PATH)


static func get_best_score() -> int:
	return get_player_best_score(get_player_name())


static func get_player_best_score(player_name: String) -> int:
	var key := _normalize_name(player_name).to_lower()
	for entry: Dictionary in get_leaderboard(MAX_LEADERBOARD_ENTRIES):
		if str(entry["name"]).to_lower() == key:
			return int(entry["score"])
	return 0


static func set_best_score(score: int) -> void:
	record_score(get_player_name(), score)


static func _normalize_name(raw_name: String) -> String:
	var clean := raw_name.strip_edges()
	return "Oyuncu" if clean.is_empty() else clean


static func get_muted() -> bool:
	var cfg := _load_cfg()
	return bool(cfg.get_value("settings", "muted", false))


static func set_muted(muted: bool) -> void:
	var cfg := _load_cfg()
	cfg.set_value("settings", "muted", muted)
	cfg.save(SAVE_PATH)


static func get_leaderboard(limit: int = 5) -> Array[Dictionary]:
	var cfg := _load_cfg()
	var raw = cfg.get_value("stats", "leaderboard", [])
	var best_by_player: Dictionary = {} # lower_name -> {"name": String, "score": int}

	if raw is Array:
		for item in raw:
			if item is Dictionary and item.has("name") and item.has("score"):
				var display_name := _normalize_name(str(item["name"]))
				var key := display_name.to_lower()
				var sc := int(item["score"])
				if sc <= 0:
					continue
				if not best_by_player.has(key) or sc > int(best_by_player[key]["score"]):
					best_by_player[key] = {
						"name": display_name,
						"score": sc,
					}

	var result: Array[Dictionary] = []
	for entry in best_by_player.values():
		result.append(entry)

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)
	if result.size() > limit:
		result.resize(limit)
	return result


static func record_score(player_name: String, score: int) -> void:
	if score <= 0:
		return
	var clean := _normalize_name(player_name)
	var key := clean.to_lower()

	var cfg := _load_cfg()
	var prev_best := int(cfg.get_value("stats", "best_score", 0))
	if score > prev_best:
		cfg.set_value("stats", "best_score", score)

	var entries := get_leaderboard(MAX_LEADERBOARD_ENTRIES)
	var found := false
	for i in range(entries.size()):
		if str(entries[i]["name"]).to_lower() == key:
			found = true
			if score > int(entries[i]["score"]):
				entries[i]["score"] = score
				entries[i]["name"] = clean
			break

	if not found:
		entries.append({
			"name": clean,
			"score": score,
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)
	if entries.size() > MAX_LEADERBOARD_ENTRIES:
		entries.resize(MAX_LEADERBOARD_ENTRIES)

	cfg.set_value("stats", "leaderboard", entries)
	cfg.save(SAVE_PATH)


static func has_saved_game() -> bool:
	var cfg := _load_cfg()
	return bool(cfg.get_value("active_game", "has_save", false))


static func get_saved_score() -> int:
	var cfg := _load_cfg()
	if not bool(cfg.get_value("active_game", "has_save", false)):
		return 0
	return int(cfg.get_value("active_game", "score", 0))


static func save_active_game(
	score: int,
	combo_count: int,
	blocks_since_clear: int,
	grid: Array,
	piece_views: Array[PieceView]
) -> void:
	var cfg := _load_cfg()

	var serialized_grid: Array = []
	for r in range(grid.size()):
		var row_arr: Array = []
		for c in range(grid[r].size()):
			var val = grid[r][c]
			if val == null:
				row_arr.append("")
			else:
				row_arr.append((val as Color).to_html(false))
		serialized_grid.append(row_arr)

	var serialized_tray: Array = []
	for pv: PieceView in piece_views:
		if pv.piece_data == null:
			serialized_tray.append(null)
		else:
			var pd := pv.piece_data
			var cell_pairs: Array = []
			for cell: Vector2i in pd.cells:
				cell_pairs.append([cell.x, cell.y])
			serialized_tray.append({
				"family": pd.family_name,
				"color": pd.color.to_html(false),
				"size": [pd.size.x, pd.size.y],
				"cells": cell_pairs,
			})

	cfg.set_value("active_game", "has_save", true)
	cfg.set_value("active_game", "score", score)
	cfg.set_value("active_game", "combo_count", combo_count)
	cfg.set_value("active_game", "blocks_since_clear", blocks_since_clear)
	cfg.set_value("active_game", "grid", serialized_grid)
	cfg.set_value("active_game", "tray", serialized_tray)
	cfg.save(SAVE_PATH)


static func load_active_game() -> Dictionary:
	var cfg := _load_cfg()
	if not bool(cfg.get_value("active_game", "has_save", false)):
		return {"valid": false}

	var raw_grid = cfg.get_value("active_game", "grid", [])
	var raw_tray = cfg.get_value("active_game", "tray", [])
	if not (raw_grid is Array) or raw_grid.size() != GameBoard.GRID_SIZE:
		return {"valid": false}
	if not (raw_tray is Array) or raw_tray.size() != 3:
		return {"valid": false}

	var parsed_grid: Array = []
	for r in range(GameBoard.GRID_SIZE):
		var src_row = raw_grid[r]
		if not (src_row is Array) or src_row.size() != GameBoard.GRID_SIZE:
			return {"valid": false}
		var dst_row: Array = []
		for c in range(GameBoard.GRID_SIZE):
			var hex := str(src_row[c])
			if hex.is_empty():
				dst_row.append(null)
			else:
				dst_row.append(Color.html(hex))
		parsed_grid.append(dst_row)

	var parsed_tray: Array = []
	for item in raw_tray:
		if item == null:
			parsed_tray.append(null)
		elif item is Dictionary:
			var pd := PieceData.new()
			pd.family_name = str(item.get("family", ""))
			pd.color = Color.html(str(item.get("color", "FFFFFF")))
			var sz_arr = item.get("size", [1, 1])
			pd.size = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
			for pair in item.get("cells", []):
				pd.cells.append(Vector2i(int(pair[0]), int(pair[1])))
			parsed_tray.append(pd)
		else:
			parsed_tray.append(null)

	return {
		"valid": true,
		"score": int(cfg.get_value("active_game", "score", 0)),
		"combo_count": int(cfg.get_value("active_game", "combo_count", 0)),
		"blocks_since_clear": int(cfg.get_value("active_game", "blocks_since_clear", 0)),
		"grid": parsed_grid,
		"tray": parsed_tray,
	}


static func clear_active_game() -> void:
	var cfg := _load_cfg()
	cfg.set_value("active_game", "has_save", false)
	cfg.save(SAVE_PATH)


static func populate_leaderboard_container(container: VBoxContainer, limit: int = 5) -> void:
	for child in container.get_children():
		child.queue_free()

	var entries := get_leaderboard(limit)
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Henüz kayıtlı skor yok.\nİlk rekoru sen kır!"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
		empty_lbl.add_theme_font_size_override("font_size", 17)
		container.add_child(empty_lbl)
		return

	var rank_colors: Array[Color] = [
		Color("#FACC15"), # 1st Gold
		Color("#CBD5E1"), # 2nd Silver
		Color("#FB923C"), # 3rd Bronze
	]

	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var rank_lbl := Label.new()
		rank_lbl.text = "#%d" % (i + 1)
		rank_lbl.custom_minimum_size = Vector2(38, 0)
		var col: Color = rank_colors[i] if i < rank_colors.size() else Color("#94A3B8")
		rank_lbl.add_theme_color_override("font_color", col)
		rank_lbl.add_theme_font_size_override("font_size", 19)
		row.add_child(rank_lbl)

		var name_lbl := Label.new()
		name_lbl.text = str(entry["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
		name_lbl.add_theme_font_size_override("font_size", 19)
		row.add_child(name_lbl)

		var score_lbl := Label.new()
		score_lbl.text = str(entry["score"])
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.add_theme_color_override("font_color", col)
		score_lbl.add_theme_font_size_override("font_size", 20)
		row.add_child(score_lbl)

		container.add_child(row)
