extends CharacterBody3D

@export var max_hp: int = 600
@export var move_speed: float = 3.0
@export var burst_cooldown: float = 2.1

var hp: int = 600
var _dead: bool = false
var _burst_timer: float = 1.2
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim_player: AnimationPlayer
var _player: Node3D

@onready var model: Node3D = $Model
@onready var muzzle_point: Marker3D = $AK47/MuzzlePoint


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	add_to_group("boss")
	_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _anim_player and _anim_player.has_animation("idle"):
		_anim_player.play("idle")
	GameManager.boss_hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta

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

	# Wait until player is on the same floor as the Boss (Lantai 50)
	if absf(_player.global_position.y - global_position.y) > 3.2:
		velocity.x = 0.0
		velocity.z = 0.0
		if _anim_player and _anim_player.current_animation == "walk" and _anim_player.has_animation("idle"):
			_anim_player.play("idle")
		move_and_slide()
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist > 0.2:
		look_at(_player.global_position * Vector3(1, 0, 1) + Vector3(0, global_position.y, 0), Vector3.UP)
		rotate_y(PI)

	if dist > 7.0:
		var dir := to_player.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		if _anim_player and _anim_player.current_animation != "walk" and _anim_player.current_animation != "hit":
			if _anim_player.has_animation("walk"):
				_anim_player.play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)

	move_and_slide()

	_burst_timer -= delta
	if _burst_timer <= 0.0:
		_burst_timer = burst_cooldown
		_fire_burst()


func _fire_burst() -> void:
	for i in range(4):
		if _dead or GameManager.state in [GameManager.State.MAIN_MENU, GameManager.State.VICTORY, GameManager.State.GAME_OVER]:
			return
		_fire_single()
		await get_tree().create_timer(0.13).timeout


func _fire_single() -> void:
	if not is_instance_valid(_player):
		return
	var crouching: bool = bool(_player.get("is_crouching"))
	var space := get_world_3d().direct_space_state
	var from := muzzle_point.global_position if is_instance_valid(muzzle_point) else (global_position + Vector3(0, 1.8, 0))
	var to := _player.global_position + Vector3(0, 0.75 if crouching else 1.3, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [self]
	var result := space.intersect_ray(query)
	if result and result.collider == _player:
		GameManager.play_sfx("sfx_m4_shot", -6.0)
		GameManager.spawn_impact_spark(get_parent(), from, Color(1.0, 0.55, 0.15))
		var hit := randf() < 0.7
		var end_pt := to if hit else to + Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.6), randf_range(-1.0, 1.0))
		GameManager.spawn_tracer(get_parent(), from, end_pt, Color(1.0, 0.28, 0.18))
		if hit:
			GameManager.damage_player(8)


func is_headshot(hit_pos: Vector3) -> bool:
	return hit_pos.y >= global_position.y + 1.75


func take_damage(amount: int) -> void:
	if _dead or GameManager.state in [GameManager.State.MAIN_MENU, GameManager.State.VICTORY, GameManager.State.GAME_OVER]:
		return
	hp = max(0, hp - amount)
	GameManager.boss_hp_changed.emit(hp, max_hp)
	GameManager.spawn_impact_spark(get_parent(), global_position + Vector3(0, 1.5, 0), Color(1.0, 0.2, 0.2))
	if _anim_player and _anim_player.has_animation("hit") and hp > 0:
		_anim_player.play("hit")
	if hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	$CollisionShape3D.set_deferred("disabled", true)
	GameManager.on_boss_defeated()
	if _anim_player and _anim_player.has_animation("death"):
		_anim_player.play("death")
		await get_tree().create_timer(1.0).timeout
	queue_free()
