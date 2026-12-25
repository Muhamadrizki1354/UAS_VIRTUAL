extends StaticBody3D

@onready var door_pivot: Node3D = $DoorPivot
@onready var interact_zone: Area3D = $InteractZone
@onready var safe_light: OmniLight3D = $SafeLight
@onready var money_group: Node3D = $MoneyGroup

var _opened: bool = false
var _money_taken: bool = false
var _player: Node3D


func _ready() -> void:
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)
	safe_light.visible = false
	money_group.visible = false


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and not _money_taken:
		_player = body as Node3D
		if body.has_method("register_interactable"):
			body.register_interactable(self)
		if not _opened:
			GameManager.hud_message.emit("Tekan [E] untuk Masukkan Kode Brankas")
		else:
			GameManager.hud_message.emit("Tekan [E] untuk Ambil Uang 1 Miliar ($1,000,000,000)!")


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	if _money_taken:
		return

	if not _opened:
		GameManager.safe_keypad_requested.emit(self)
		return

	_money_taken = true
	money_group.visible = false
	GameManager.safe_money_taken = true
	if is_instance_valid(_player) and _player.has_method("unregister_interactable"):
		_player.unregister_interactable(self)
	GameManager.play_sfx("sfx_radio_beep", 0.0)
	GameManager.add_score(500)
	GameManager.intel_received.emit("UANG 1 MILIAR ($1,000,000,000) DIAMBIL!\nDana ilegal Mafia berhasil disita (+500 Score).")
	GameManager.hud_message.emit("JACKPOT! +500 Score — Uang 1 Miliar diambil!")


func unlock_from_keypad() -> void:
	if _opened:
		return
	_opened = true
	money_group.visible = true
	safe_light.visible = true
	GameManager.play_sfx("sfx_interrogate", 0.0)
	GameManager.intel_received.emit("KODE %s BENAR! BRANKAS TERBUKA!\nTekan [E] untuk mengambil Uang 1 Miliar ($1,000,000,000)!" % GameManager.safe_code)
	GameManager.hud_message.emit("Brankas terbuka! Tekan [E] untuk ambil Uang 1 Miliar!")

	var tween := create_tween()
	tween.tween_property(door_pivot, "rotation_degrees:y", -110.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
