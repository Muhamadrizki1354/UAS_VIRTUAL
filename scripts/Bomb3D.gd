extends Node3D

@onready var led_light: OmniLight3D = $LedLight
@onready var beep_timer: Timer = $BeepTimer

var _blink_on: bool = true


func _ready() -> void:
	beep_timer.timeout.connect(_on_beep)
	_on_beep()


func _on_beep() -> void:
	if GameManager.state != GameManager.State.STAGE_5_EVACUATE:
		return
	_blink_on = not _blink_on
	led_light.light_energy = 4.5 if _blink_on else 0.3
	GameManager.play_sfx("sfx_bomb_beep", -5.0)
