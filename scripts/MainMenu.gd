extends Control

@onready var tutorial_panel: PanelContainer = $TutorialPanel
@onready var play_btn: Button = $CenterContainer/VBox/PlayBtn


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.set_state(GameManager.State.MAIN_MENU)
	GameManager.play_bgm(false)
	tutorial_panel.visible = false
	play_btn.grab_focus()


func _on_play_pressed() -> void:
	GameManager.play_sfx("sfx_radio_beep")
	GameManager.reset_run()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_tutorial_pressed() -> void:
	GameManager.play_sfx("sfx_hitmarker")
	tutorial_panel.visible = not tutorial_panel.visible


func _on_close_tutorial_pressed() -> void:
	tutorial_panel.visible = false


func _on_exit_pressed() -> void:
	get_tree().quit()
