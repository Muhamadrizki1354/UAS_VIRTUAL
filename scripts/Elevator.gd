extends StaticBody3D

@onready var zone: Area3D = $InteractZone


func _ready() -> void:
	zone.body_entered.connect(_on_body_entered)
	zone.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("register_interactable"):
		body.register_interactable(self)
		GameManager.hud_message.emit("Tekan [E] untuk Menggunakan LIFT")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	GameManager.elevator_requested.emit()
