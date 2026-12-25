extends Area3D

@export_enum("medkit", "ammo", "grenade") var pickup_type: String = "medkit"

@onready var med_model: Node3D = $MedkitModel
@onready var ammo_model: Node3D = $AmmoModel
@onready var grenade_model: Node3D = $GrenadeModel


func _ready() -> void:
	med_model.visible = (pickup_type == "medkit")
	ammo_model.visible = (pickup_type == "ammo")
	grenade_model.visible = (pickup_type == "grenade")
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(delta * 1.5)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if pickup_type == "medkit":
		GameManager.add_medkit(1)
	elif pickup_type == "ammo":
		GameManager.add_ammo(30)
	else:
		GameManager.add_grenade(1)
	queue_free()
