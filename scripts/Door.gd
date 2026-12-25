extends Node3D

@onready var hinge: Node3D = $Hinge
@onready var zone: Area3D = $InteractZone

var _is_open: bool = false
var _tween: Tween


func _ready() -> void:
	zone.body_entered.connect(_on_body_entered)
	zone.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("register_interactable"):
		body.register_interactable(self)
		var action := "Close" if _is_open else "Open"
		GameManager.hud_message.emit("Press [E] to %s Door" % action)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	_is_open = not _is_open
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	var target_deg := -95.0 if _is_open else 0.0
	_tween.tween_property(hinge, "rotation_degrees:y", target_deg, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	GameManager.play_sfx("sfx_hitmarker", -6.0)
