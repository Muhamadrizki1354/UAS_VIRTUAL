extends CharacterBody3D

@export var is_informant: bool = false
@export var has_ak47: bool = false
@export var intel_text: String = "INTEL: Boss is holed up in the inner vault. Watch his burst fire!"
@export var max_hp: int = 100
@export var move_speed: float = 3.2
@export var patrol_speed: float = 1.7
@export var patrol_offset: Vector3 = Vector3(3.5, 0.0, 0.0)
@export var attack_range: float = 22.0
@export var shoot_cooldown: float = 1.5
@export var damage_per_shot: int = 8

var hp: int = 100
var _dead: bool = false
var _interrogated: bool = false
var _surrendered: bool = false
var _alerted: bool = false
var _lose_sight_timer: float = 0.0
var _shoot_timer: float = 0.6
var _home_pos: Vector3
var _patrol_to_offset: bool = true
var _patrol_wait: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim_player: AnimationPlayer
var _player: Node3D

@onready var model: Node3D = $Model
@onready var ak47_mesh: Node3D = $AK47
@onready var zone: Area3D = $InterrogateZone
@onready var informant_light: OmniLight3D = $InformantLight


func _ready() -> void:
	if has_ak47:
		max_hp = 160
		shoot_cooldown = 1.1
		damage_per_shot = 10
	hp = max_hp
	if is_instance_valid(ak47_mesh):
		ak47_mesh.visible = has_ak47
	_home_pos = global_position
	add_to_group("enemies")
	_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player = get_tree().get_first_node_in_group("player") as Node3D

	if is_informant:
		informant_light.visible = false
		zone.monitoring = true
		zone.body_entered.connect(_on_zone_entered)
		zone.body_exited.connect(_on_zone_exited)
		if _anim_player and _anim_player.has_animation("idle"):
			_anim_player.play("idle")
	else:
		informant_light.visible = false
		zone.monitoring = false
		if _anim_player and _anim_player.has_animation("idle"):
			_anim_player.play("idle")


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if is_informant and _surrendered:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if GameManager.state in [
		GameManager.State.MAIN_MENU,
		GameManager.State.BRIEFING,
		GameManager.State.VICTORY,
		GameManager.State.GAME_OVER,
	]:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return

	var can_see := _can_see_player()
	if can_see:
		if not _alerted:
			_alerted = true
			GameManager.hud_message.emit("ALERT! Bodyguard spotted you!")
		_lose_sight_timer = 4.5
	elif _alerted:
		_lose_sight_timer -= delta
		if _lose_sight_timer <= 0.0:
			_alerted = false

	if _alerted:
		_process_combat(delta, can_see)
	else:
		_process_patrol(delta)


func _can_see_player() -> bool:
	if not is_instance_valid(_player):
		return false
	var crouching: bool = bool(_player.get("is_crouching"))
	var max_dist := 7.5 if crouching else 19.0
	var prox_dist := 2.2 if crouching else 5.0

	var to_player := _player.global_position - global_position
	if absf(to_player.y) > 3.5:
		return false
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat.length()
	if dist > max_dist:
		return false

	# Model faces +Z in local space
	var forward := global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var in_cone := (dist <= prox_dist) or (flat.normalized().dot(forward) > 0.2)
	if not in_cone:
		return false

	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.5, 0)
	var target_y := 0.75 if crouching else 1.35
	var to := _player.global_position + Vector3(0, target_y, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [self]
	var result := space.intersect_ray(query)
	return result and result.collider == _player


func _process_patrol(delta: float) -> void:
	if patrol_offset.length_squared() < 0.05:
		velocity.x = move_toward(velocity.x, 0.0, patrol_speed)
		velocity.z = move_toward(velocity.z, 0.0, patrol_speed)
		move_and_slide()
		return

	if _patrol_wait > 0.0:
		_patrol_wait -= delta
		velocity.x = move_toward(velocity.x, 0.0, patrol_speed)
		velocity.z = move_toward(velocity.z, 0.0, patrol_speed)
		if _anim_player and _anim_player.current_animation == "walk" and _anim_player.has_animation("idle"):
			_anim_player.play("idle")
		move_and_slide()
		return

	var target := _home_pos + patrol_offset if _patrol_to_offset else _home_pos
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.45:
		_patrol_to_offset = not _patrol_to_offset
		_patrol_wait = 1.4
		return

	var dir := to_target.normalized()
	look_at(global_position + dir, Vector3.UP)
	rotate_y(PI)
	velocity.x = dir.x * patrol_speed
	velocity.z = dir.z * patrol_speed
	if _anim_player and _anim_player.current_animation != "walk" and _anim_player.has_animation("walk"):
		_anim_player.play("walk")
	move_and_slide()


func _process_combat(delta: float, can_see: bool) -> void:
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist > 0.2:
		look_at(_player.global_position * Vector3(1, 0, 1) + Vector3(0, global_position.y, 0), Vector3.UP)
		rotate_y(PI)

	if dist > 5.5 and dist < 35.0:
		var dir := to_player.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		if _anim_player and _anim_player.current_animation != "walk" and _anim_player.current_animation != "hit":
			if _anim_player.has_animation("walk"):
				_anim_player.play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)
		if _anim_player and _anim_player.current_animation == "walk" and _anim_player.has_animation("idle"):
			_anim_player.play("idle")

	move_and_slide()

	if can_see and dist <= attack_range:
		_shoot_timer -= delta
		if _shoot_timer <= 0.0:
			_shoot_timer = shoot_cooldown + randf_range(-0.2, 0.3)
			_fire_at_player()


func _fire_at_player() -> void:
	if not is_instance_valid(_player):
		return
	var crouching: bool = bool(_player.get("is_crouching"))
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.4, 0)
	var to := _player.global_position + Vector3(0, 0.75 if crouching else 1.3, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [self]
	var result := space.intersect_ray(query)
	if result and result.collider == _player:
		GameManager.play_sfx("sfx_m4_shot", -8.0)
		GameManager.spawn_impact_spark(get_parent(), from, Color(1.0, 0.7, 0.25))
		var hit := randf() < 0.65
		var end_pt := to if hit else to + Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.6), randf_range(-1.0, 1.0))
		GameManager.spawn_tracer(get_parent(), from, end_pt, Color(1.0, 0.45, 0.2))
		if hit:
			GameManager.damage_player(damage_per_shot)


func is_headshot(hit_pos: Vector3) -> bool:
	return hit_pos.y >= global_position.y + 1.35


func threaten() -> void:
	if not is_informant or _surrendered or _dead:
		return
	_surrendered = true
	_alerted = false
	informant_light.visible = true
	informant_light.light_color = Color(1.0, 0.78, 0.15)
	if _anim_player and _anim_player.has_animation("surrender"):
		_anim_player.play("surrender")
	GameManager.play_sfx("sfx_hitmarker", -4.0)
	GameManager.hud_message.emit("Bodyguard menyerah diancam senjata! Tekan [E] untuk interogasi!")


func take_damage(amount: int) -> void:
	if _dead:
		return
	if is_informant:
		hp = max(15, hp - amount)
		threaten()
		return

	_alerted = true
	_lose_sight_timer = 6.0
	hp -= amount
	GameManager.spawn_impact_spark(get_parent(), global_position + Vector3(0, 1.2, 0), Color(1.0, 0.2, 0.2))
	if _anim_player and _anim_player.has_animation("hit") and hp > 0:
		_anim_player.play("hit")
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	$CollisionShape3D.set_deferred("disabled", true)
	GameManager.add_score(50)
	if _anim_player and _anim_player.has_animation("death"):
		_anim_player.play("death")
		await get_tree().create_timer(0.8).timeout
	queue_free()


func _on_zone_entered(body: Node) -> void:
	if body.is_in_group("player") and not _interrogated:
		if body.has_method("register_interactable"):
			body.register_interactable(self)
		if _surrendered:
			GameManager.hud_message.emit("Press [E] to Interrogate Bodyguard")
		else:
			GameManager.hud_message.emit("Ancam Bodyguard dengan senjata (bidik dekat / tembak) dulu!")


func _on_zone_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("unregister_interactable"):
		body.unregister_interactable(self)


func interact() -> void:
	if not is_informant or _interrogated:
		return
	if not _surrendered:
		GameManager.hud_message.emit("Dia belum menyerah! Bidik dekat atau tembak untuk mengancam!")
		return
	_interrogated = true
	informant_light.light_color = Color(0.2, 0.9, 0.4)
	informant_light.light_energy = 1.0
	if is_instance_valid(_player) and _player.has_method("unregister_interactable"):
		_player.unregister_interactable(self)
	var msg := intel_text
	if "{SAFE_CODE}" in msg:
		GameManager.safe_code_found = true
		msg = msg.replace("{SAFE_CODE}", GameManager.safe_code)
	GameManager.add_clue(msg)
