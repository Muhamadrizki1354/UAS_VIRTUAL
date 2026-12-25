extends Area3D

var _player: Node3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body as Node3D
		if body.has_method("register_interactable"):
			body.register_interactable(self)
		if GameManager.state == GameManager.State.STAGE_5_EVACUATE or GameManager.boss_defeated or GameManager.bomb_planted:
			GameManager.hud_message.emit("Tekan [E] untuk Terjun dengan PARASUT!")
		else:
			GameManager.hud_message.emit("Pasang bom [U] (Basement & Lantai 1-4) atau kalahkan Boss dulu!")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	if GameManager.state != GameManager.State.STAGE_5_EVACUATE and not GameManager.boss_defeated and not GameManager.bomb_planted:
		GameManager.hud_message.emit("Pasang bom Tactical Nuke & Bunker Buster [U] atau kalahkan Boss dulu!")
		return
	if is_instance_valid(_player) and _player.has_method("start_parachute"):
		_player.start_parachute()
