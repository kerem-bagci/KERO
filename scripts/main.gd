class_name MainGame
extends Control

## Main game controller for the 8x8 tetromino placement puzzle.
## Coordinates score/streak state, tray refills, drag-and-drop placement,
## floating score popups, persistence, and game-over flow.

const MENU_SCENE_PATH := "res://scenes/menu.tscn"

@onready var game_board: GameBoard = %GameBoard
@onready var board_center: CenterContainer = %BoardCenter
@onready var score_value: Label = %ScoreValue
@onready var best_value: Label = %BestValue
@onready var pause_button: Button = %PauseButton
@onready var mute_button: Button = %MuteButton
@onready var restart_button: Button = %RestartButton
@onready var fx_layer: Control = %FXLayer
@onready var pause_overlay: ColorRect = %PauseOverlay
@onready var pause_card: PanelContainer = %PauseCard
@onready var pause_score_label: Label = %PauseScoreLabel
@onready var pause_best_label: Label = %PauseBestLabel
@onready var pause_leaderboard_panel: PanelContainer = %PauseLeaderboardPanel
@onready var pause_leaderboard_list: VBoxContainer = %PauseLeaderboardList
@onready var resume_button: Button = %ResumeButton
@onready var pause_restart_button: Button = %PauseRestartButton
@onready var pause_menu_button: Button = %PauseMenuButton
@onready var game_over_overlay: ColorRect = %GameOverOverlay
@onready var new_best_label: Label = %NewBestLabel
@onready var final_score_label: Label = %FinalScoreLabel
@onready var best_score_label: Label = %BestScoreLabel
@onready var play_again_button: Button = %PlayAgainButton
@onready var game_over_menu_button: Button = %GameOverMenuButton
@onready var sfx: SoundFX = %SoundFX

@onready var score_card: PanelContainer = %ScoreCard
@onready var best_card: PanelContainer = %BestCard
@onready var tray_panel: PanelContainer = %TrayPanel
@onready var game_over_card: PanelContainer = %GameOverCard

@onready var piece_views: Array[PieceView] = [
	%PieceView0,
	%PieceView1,
	%PieceView2,
]

var _rng := RandomNumberGenerator.new()
var _score: int = 0
var _displayed_score: int = 0
var _best_score: int = 0
var _combo_count: int = 0
var _blocks_since_clear: int = 0
var _beaten_best_this_run: bool = false
var _score_tween: Tween = null
var _active_combo_banner: Control = null


func _ready() -> void:
	_rng.randomize()
	_apply_ui_styles()
	_load_save_data()

	for pv: PieceView in piece_views:
		pv.drag_started.connect(_on_piece_drag_started)
		pv.drag_moved.connect(_on_piece_drag_moved)
		pv.drag_ended.connect(_on_piece_drag_ended)

	pause_button.pressed.connect(_on_pause_pressed)
	mute_button.pressed.connect(_on_mute_pressed)
	restart_button.pressed.connect(start_new_game)
	resume_button.pressed.connect(_resume_game)
	pause_restart_button.pressed.connect(start_new_game)
	pause_menu_button.pressed.connect(_go_to_menu_from_pause)
	play_again_button.pressed.connect(start_new_game)
	game_over_menu_button.pressed.connect(_go_to_menu)
	board_center.resized.connect(_sync_board_size)

	call_deferred("_post_ready_init")


func _post_ready_init() -> void:
	_sync_board_size()
	if GameData.resume_requested:
		GameData.resume_requested = false
		if _try_resume_saved_game():
			return
	start_new_game()


func _sync_board_size() -> void:
	var avail := board_center.size
	if avail.x <= 0.0 or avail.y <= 0.0:
		return
	var side := clampf(minf(avail.x, avail.y), 320.0, 660.0)
	game_board.custom_minimum_size = Vector2(side, side)
	game_board.size = Vector2(side, side)
	var cell_sz := game_board.get_cell_size()
	for pv: PieceView in piece_views:
		pv.update_board_metrics(cell_sz, GameBoard.CELL_GAP)


func start_new_game() -> void:
	get_tree().paused = false
	_score = 0
	_displayed_score = 0
	_combo_count = 0
	_blocks_since_clear = 0
	_beaten_best_this_run = false

	score_value.text = "0"
	best_value.text = str(_best_score)
	pause_overlay.visible = false
	game_over_overlay.visible = false
	if is_instance_valid(_active_combo_banner):
		_active_combo_banner.queue_free()
		_active_combo_banner = null

	game_board.reset_board()
	_set_tray_locked(false)
	_refill_tray()
	_refresh_tray_playability()
	GameData.clear_active_game()


func _try_resume_saved_game() -> bool:
	var saved := GameData.load_active_game()
	if not saved.get("valid", false):
		return false

	get_tree().paused = false
	_score = int(saved["score"])
	_displayed_score = _score
	_combo_count = int(saved["combo_count"])
	_blocks_since_clear = int(saved["blocks_since_clear"])
	_beaten_best_this_run = _score >= _best_score and _score > 0

	score_value.text = str(_score)
	best_value.text = str(_best_score)
	pause_overlay.visible = false
	game_over_overlay.visible = false

	game_board.load_grid_state(saved["grid"])
	var cell_sz := game_board.get_cell_size()
	var tray_data: Array = saved["tray"]
	for i in range(piece_views.size()):
		if i < tray_data.size() and tray_data[i] != null:
			piece_views[i].setup(tray_data[i], i, cell_sz, GameBoard.CELL_GAP)
		else:
			piece_views[i].clear_piece()

	_set_tray_locked(false)
	if _is_tray_empty():
		_refill_tray()
	if not _refresh_tray_playability():
		return false
	return true


func _refill_tray() -> void:
	var cell_sz := game_board.get_cell_size()
	var used_colors: Array[Color] = []
	for i in range(piece_views.size()):
		var data := PieceData.create_random(_rng, used_colors)
		used_colors.append(data.color)
		piece_views[i].setup(data, i, cell_sz, GameBoard.CELL_GAP)


func _is_tray_empty() -> bool:
	for pv: PieceView in piece_views:
		if pv.piece_data != null:
			return false
	return true


func _refresh_tray_playability() -> bool:
	var any_fit := false
	for pv: PieceView in piece_views:
		if pv.piece_data == null:
			continue
		var can_fit := game_board.can_place_anywhere(pv.piece_data.cells)
		pv.set_placeable(can_fit)
		if can_fit:
			any_fit = true
	return any_fit


func _set_tray_locked(locked: bool) -> void:
	for pv: PieceView in piece_views:
		pv.input_locked = locked


func _on_piece_drag_started(_pv: PieceView) -> void:
	sfx.play_pickup()


func _on_piece_drag_moved(pv: PieceView, top_left_global: Vector2) -> void:
	if pv.piece_data == null:
		return
	var origin := game_board.global_top_left_to_grid(top_left_global)
	game_board.set_preview(pv.piece_data.cells, origin, pv.piece_data.color)


func _on_piece_drag_ended(pv: PieceView, top_left_global: Vector2) -> void:
	game_board.clear_preview()
	if pv.piece_data == null:
		pv.snap_back_to_tray()
		return

	var origin := game_board.global_top_left_to_grid(top_left_global)
	if not game_board.can_place(pv.piece_data.cells, origin):
		sfx.play_invalid()
		pv.snap_back_to_tray()
		return

	var placed_data := pv.piece_data
	var result := game_board.place_piece(placed_data.cells, origin, placed_data.color)
	if not result.get("success", false):
		pv.snap_back_to_tray()
		return

	pv.clear_piece()
	_handle_placement_scoring(result, origin, placed_data)

	if _is_tray_empty():
		_refill_tray()

	var can_continue := _refresh_tray_playability()
	if not can_continue:
		_trigger_game_over()
	else:
		GameData.save_active_game(_score, _combo_count, _blocks_since_clear, game_board.grid, piece_views)


func _handle_placement_scoring(result: Dictionary, origin: Vector2i, data: PieceData) -> void:
	var placed_count: int = result["placed_count"]
	var total_lines: int = result["total_lines"]

	var gained := placed_count
	if total_lines > 0:
		_blocks_since_clear = 0
		_combo_count += total_lines
		var line_bonus := 10 * total_lines * total_lines
		var combo_bonus := maxi(0, _combo_count - 1) * 10
		gained += line_bonus + combo_bonus

		var board_center_pos := game_board.get_global_rect().get_center()
		if _combo_count >= 2:
			sfx.play_combo(_combo_count)
			var combo_text := "%dx COMBO" % _combo_count
			var screen_center_pos := fx_layer.get_global_rect().get_center()
			_spawn_combo_banner(combo_text, screen_center_pos)
			_spawn_floating_text("+%d" % gained, board_center_pos + Vector2(0.0, 56.0), Color("#FACC15"), 46)
		else:
			sfx.play_clear()
			_spawn_floating_text("+%d" % gained, board_center_pos, Color("#FACC15"), 36)
	else:
		if _combo_count > 0:
			_blocks_since_clear += 1
			if _blocks_since_clear >= 3:
				_combo_count = 0
				_blocks_since_clear = 0
		sfx.play_place()
		var center_cell := origin + Vector2i(data.size.x / 2, data.size.y / 2)
		center_cell.x = clampi(center_cell.x, 0, GameBoard.GRID_SIZE - 1)
		center_cell.y = clampi(center_cell.y, 0, GameBoard.GRID_SIZE - 1)
		var popup_pos := game_board.get_cell_global_center(center_cell.x, center_cell.y)
		_spawn_floating_text("+%d" % gained, popup_pos, Color("#E2E8F0"), 24)

	_add_score(gained)


func _add_score(amount: int) -> void:
	_score += amount
	if _score > _best_score:
		_best_score = _score
		_beaten_best_this_run = true
		best_value.text = str(_best_score)
		_save_data()

	if _score_tween != null and _score_tween.is_valid():
		_score_tween.kill()

	_score_tween = create_tween()
	_score_tween.tween_method(
		func(val: int) -> void:
			_displayed_score = val
			score_value.text = str(val),
		_displayed_score,
		_score,
		0.25
	)


func _spawn_combo_banner(text_str: String, global_pos: Vector2) -> void:
	if is_instance_valid(_active_combo_banner):
		_active_combo_banner.queue_free()
		_active_combo_banner = null

	var banner := Control.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(banner)
	_active_combo_banner = banner

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(hbox)

	var char_labels: Array[Label] = []
	for i in range(text_str.length()):
		var ch := text_str.substr(i, 1)
		var lbl := Label.new()
		lbl.text = ch
		lbl.add_theme_font_size_override("font_size", 76)
		var hue := fmod(float(i) * 0.11, 1.0)
		lbl.add_theme_color_override("font_color", Color.from_hsv(hue, 0.85, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.12, 0.92))
		lbl.add_theme_constant_override("outline_size", 12)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)
		char_labels.append(lbl)

	var total_size := hbox.get_combined_minimum_size()
	hbox.size = total_size
	banner.size = total_size
	var local_pos := fx_layer.get_global_transform().affine_inverse() * global_pos
	banner.position = local_pos - total_size * 0.5
	banner.pivot_offset = total_size * 0.5
	banner.scale = Vector2(0.4, 0.4)

	# Shimmer rainbow hues across all characters while displayed
	var color_tween := banner.create_tween()
	color_tween.tween_method(
		func(phase: float) -> void:
			for idx in range(char_labels.size()):
				var hue := fmod(phase + float(idx) * 0.11, 1.0)
				char_labels[idx].add_theme_color_override("font_color", Color.from_hsv(hue, 0.88, 1.0)),
		0.0,
		2.0,
		2.6
	)

	var tween := banner.create_tween()
	# Pop in at screen center, hold for 1.5s, then slowly spin & shrink out
	tween.tween_property(banner, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(1.5)
	tween.tween_property(banner, "rotation", TAU * 2.0, 0.95).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(banner, "scale", Vector2.ZERO, 0.95).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(banner, "modulate:a", 0.0, 0.65).set_delay(0.3).set_ease(Tween.EASE_IN)
	tween.tween_callback(banner.queue_free)


func _spawn_floating_text(text_str: String, global_pos: Vector2, color: Color, font_size: int) -> void:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.78))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(lbl)

	lbl.reset_size()
	var local_pos := fx_layer.get_global_transform().affine_inverse() * global_pos
	lbl.position = local_pos - lbl.size * 0.5
	lbl.pivot_offset = lbl.size * 0.5

	var tween := lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 64.0, 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.65).set_delay(0.15)
	tween.chain().tween_callback(lbl.queue_free)


func _trigger_game_over() -> void:
	_set_tray_locked(true)
	sfx.play_game_over()
	GameData.clear_active_game()
	GameData.record_score(GameData.get_player_name(), _score)
	_save_data()

	final_score_label.text = "Skor: %d" % _score
	best_score_label.text = "En İyi Skor: %d" % _best_score
	new_best_label.visible = _beaten_best_this_run and _score > 0

	game_over_overlay.modulate.a = 0.0
	game_over_overlay.visible = true
	game_over_card.pivot_offset = game_over_card.size * 0.5
	game_over_card.scale = Vector2(0.85, 0.85)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(game_over_overlay, "modulate:a", 1.0, 0.25)
	tween.tween_property(game_over_card, "scale", Vector2.ONE, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_pause_pressed() -> void:
	if game_over_overlay.visible or get_tree().paused:
		return
	_set_tray_locked(true)
	pause_score_label.text = "Mevcut Skor: %d" % _score
	pause_best_label.text = "Senin En Yüksek Skorun: %d" % _best_score
	GameData.populate_leaderboard_container(pause_leaderboard_list, 5)
	pause_overlay.modulate.a = 0.0
	pause_overlay.visible = true
	pause_card.reset_size()
	pause_card.pivot_offset = pause_card.size * 0.5
	pause_card.scale = Vector2(0.85, 0.85)
	get_tree().paused = true

	var tween := pause_overlay.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(pause_overlay, "modulate:a", 1.0, 0.18)
	tween.tween_property(pause_card, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _resume_game() -> void:
	if not get_tree().paused:
		return
	pause_overlay.visible = false
	get_tree().paused = false
	_set_tray_locked(false)


func _go_to_menu_from_pause() -> void:
	GameData.save_active_game(_score, _combo_count, _blocks_since_clear, game_board.grid, piece_views)
	_go_to_menu()


func _go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE_PATH)


func _on_mute_pressed() -> void:
	sfx.muted = not sfx.muted
	_update_mute_button()
	_save_data()


func _update_mute_button() -> void:
	mute_button.text = "SESSİZ" if sfx.muted else "SES AÇIK"


func _load_save_data() -> void:
	_best_score = GameData.get_player_best_score(GameData.get_player_name())
	sfx.muted = GameData.get_muted()
	best_value.text = str(_best_score)
	_update_mute_button()


func _save_data() -> void:
	GameData.record_score(GameData.get_player_name(), _best_score)
	GameData.set_muted(sfx.muted)


func _apply_ui_styles() -> void:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#1B213B")
	card_style.border_color = Color("#2D365E")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(16)
	card_style.set_content_margin_all(12)

	score_card.add_theme_stylebox_override("panel", card_style)
	best_card.add_theme_stylebox_override("panel", card_style.duplicate())

	var tray_style := card_style.duplicate() as StyleBoxFlat
	tray_style.set_corner_radius_all(20)
	tray_panel.add_theme_stylebox_override("panel", tray_style)

	var modal_style := card_style.duplicate() as StyleBoxFlat
	modal_style.bg_color = Color("#181E38")
	modal_style.border_color = Color("#38BDF8")
	modal_style.set_border_width_all(3)
	modal_style.set_corner_radius_all(24)
	game_over_card.add_theme_stylebox_override("panel", modal_style)
	pause_card.add_theme_stylebox_override("panel", modal_style.duplicate())

	var lb_panel_style := card_style.duplicate() as StyleBoxFlat
	lb_panel_style.bg_color = Color("#121629")
	lb_panel_style.set_corner_radius_all(14)
	pause_leaderboard_panel.add_theme_stylebox_override("panel", lb_panel_style)

	UIStyle.style_button(pause_button, Color("#3B82F6"), Color("#60A5FA"), Color("#F8FAFC"), 13, 5)
	UIStyle.style_button(mute_button, Color("#2E3A6E"), Color("#3B4A8B"), Color("#E2E8F0"), 12, 4)
	UIStyle.style_button(restart_button, Color("#F59E0B"), Color("#FBBF24"), Color("#0F172A"), 12, 4)
	UIStyle.style_button(resume_button, Color("#4ADE80"), Color("#6EE79D"), Color("#0F172A"), 16, 7)
	UIStyle.style_button(pause_restart_button, Color("#F59E0B"), Color("#FBBF24"), Color("#0F172A"), 14, 6)
	UIStyle.style_button(pause_menu_button, Color("#6366F1"), Color("#818CF8"), Color("#F8FAFC"), 14, 6)
	UIStyle.style_button(play_again_button, Color("#4ADE80"), Color("#6EE79D"), Color("#0F172A"), 16, 7)
	UIStyle.style_button(game_over_menu_button, Color("#6366F1"), Color("#818CF8"), Color("#F8FAFC"), 14, 6)
