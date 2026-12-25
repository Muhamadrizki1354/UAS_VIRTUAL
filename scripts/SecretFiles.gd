extends Area3D

var _collected: bool = false
var _player: Node3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and not _collected:
		_player = body as Node3D
		if body.has_method("register_interactable"):
			body.register_interactable(self)
		GameManager.hud_message.emit("Press [E] to Collect Classified Mafia Files (Berkas Penting)")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	if _collected:
		return
	_collected = true
	if is_instance_valid(_player) and _player.has_method("unregister_interactable"):
		_player.unregister_interactable(self)
	GameManager.play_sfx("sfx_interrogate", 0.0)
	GameManager.add_score(200)
	GameManager.intel_received.emit("BERKAS PENTING DIAMANKAN!\nDokumen transaksi rahasia Mafia di Basement berhasil disita (+200 Score).")
	GameManager.hud_message.emit("CLASSIFIED FILES SECURED! (+200 Score)")
	queue_free()
