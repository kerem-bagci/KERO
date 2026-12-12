extends Control

## Main menu scene featuring the static KERO title banner,
## continue/new-game actions, player name input, and top scores list.

const GAME_SCENE_PATH := "res://scenes/main.tscn"

@onready var name_input: LineEdit = %NameInput
@onready var personal_best_label: Label = %PersonalBestLabel
@onready var continue_button: Button = %ContinueButton
@onready var new_game_button: Button = %NewGameButton
@onready var leaderboard_list: VBoxContainer = %LeaderboardList
@onready var profile_card: PanelContainer = %ProfileCard
@onready var leaderboard_card: PanelContainer = %LeaderboardCard


func _ready() -> void:
	get_tree().paused = false

	name_input.text = GameData.get_player_name()
	name_input.text_changed.connect(_on_name_changed)

	personal_best_label.text = "En Yüksek Skorun: %d" % GameData.get_best_score()

	var has_save := GameData.has_saved_game()
	if has_save:
		var saved_score := GameData.get_saved_score()
		continue_button.disabled = false
		continue_button.text = "ÖNCEKİ OYUNA DEVAM ET (Skor: %d)" % saved_score
	else:
		continue_button.disabled = true
		continue_button.text = "KAYITLI OYUN YOK"

	continue_button.pressed.connect(_on_continue_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)

	_apply_styles()
	_populate_leaderboard()


func _on_name_changed(new_text: String) -> void:
	GameData.set_player_name(new_text)
	personal_best_label.text = "En Yüksek Skorun: %d" % GameData.get_player_best_score(new_text)


func _on_continue_pressed() -> void:
	GameData.set_player_name(name_input.text)
	GameData.resume_requested = true
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_new_game_pressed() -> void:
	GameData.set_player_name(name_input.text)
	GameData.resume_requested = false
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _populate_leaderboard() -> void:
	GameData.populate_leaderboard_container(leaderboard_list, 5)


func _apply_styles() -> void:
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#1B213B")
	card_style.border_color = Color("#2D365E")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(18)
	card_style.set_content_margin_all(16)

	profile_card.add_theme_stylebox_override("panel", card_style)
	leaderboard_card.add_theme_stylebox_override("panel", card_style.duplicate())

	var input_style := StyleBoxFlat.new()
	input_style.bg_color = Color("#121629")
	input_style.border_color = Color("#334155")
	input_style.set_border_width_all(2)
	input_style.set_corner_radius_all(12)
	input_style.set_content_margin_all(10)
	name_input.add_theme_stylebox_override("normal", input_style)
	name_input.add_theme_stylebox_override("focus", input_style)

	UIStyle.style_button(continue_button, Color("#38BDF8"), Color("#60D5FF"), Color("#0F172A"), 18, 7)
	UIStyle.style_button(new_game_button, Color("#4ADE80"), Color("#6EE79D"), Color("#0F172A"), 18, 7)
