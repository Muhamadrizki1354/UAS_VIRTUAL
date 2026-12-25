extends CharacterBody3D

@export var speed: float = 6.5
@export var crouch_speed: float = 3.5
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0024
@export var fire_rate: float = 0.11
@export var m4_damage: int = 34

const GRENADE_SCENE := preload("res://scenes/Grenade.tscn")

@onready var head: Node3D = $Head
@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var agent_body: Node3D = $AgentBody
@onready var leg_l_pivot: Node3D = $AgentBody/LegLPivot
@onready var leg_r_pivot: Node3D = $AgentBody/LegRPivot
@onready var arm_l_pivot: Node3D = $AgentBody/ArmLPivot
@onready var arm_r_pivot: Node3D = $AgentBody/ArmRPivot
@onready var spring_arm: SpringArm3D = $Head/SpringArm3D
@onready var camera: Camera3D = $Head/SpringArm3D/Camera3D
@onready var hit_ray: RayCast3D = $Head/SpringArm3D/Camera3D/HitRay
@onready var muzzle_light: OmniLight3D = $Head/MuzzleLight
@onready var viewmodel: Node3D = $Head/M4Viewmodel

var is_crouching: bool = false
var is_scoped: bool = false
var is_parachuting: bool = false
var _walk_cycle: float = 0.0
var _parachute_time: float = 0.0
var _parachute_mesh: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _fire_cd: float = 0.0
var _reloading: bool = false
var _shake_amount: float = 0.0
var _anim_player: AnimationPlayer
var nearby_interactables: Array[Node] = []


func _ready() -> void:
	add_to_group("player")
	hit_ray.add_exception(self)
	spring_arm.add_excluded_object(self.get_rid())
	_anim_player = viewmodel.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player and _anim_player.has_animation("idle"):
		_anim_player.play("idle")
	GameManager.screen_shake_requested.connect(_on_screen_shake)


func _on_screen_shake(intensity: float) -> void:
	_shake_amount = max(_shake_amount, intensity)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := mouse_sensitivity * (0.5 if is_scoped else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens)
		head.rotation.x = clampf(head.rotation.x, -1.35, 1.35)

	if event.is_action_pressed("pause"):
		GameManager.toggle_pause()
		return

	if GameManager.is_paused or GameManager.state in [
		GameManager.State.MAIN_MENU,
		GameManager.State.BRIEFING,
		GameManager.State.VICTORY,
		GameManager.State.GAME_OVER,
	]:
		return

	if event.is_action_pressed("reload"):
		_try_reload()
	elif event.is_action_pressed("grenade"):
		_try_throw_grenade()
	elif event.is_action_pressed("heal"):
		GameManager.use_medkit()
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("detonate"):
		GameManager.trigger_detonation()
	elif event.is_action_pressed("plant_bomb"):
		get_tree().call_group("main_level", "try_plant_nuke_bomb")
	elif event.is_action_pressed("crouch"):
		_toggle_crouch()
	elif event.is_action_pressed("aim_scope"):
		_set_scoped(true)
	elif event.is_action_released("aim_scope"):
		_set_scoped(false)


func _physics_process(delta: float) -> void:
	if GameManager.state in [
		GameManager.State.MAIN_MENU,
		GameManager.State.BRIEFING,
		GameManager.State.VICTORY,
		GameManager.State.GAME_OVER,
	]:
		return

	_fire_cd = max(0.0, _fire_cd - delta)

	if _shake_amount > 0.0:
		_shake_amount = max(0.0, _shake_amount - delta * 1.4)
		camera.h_offset = randf_range(-_shake_amount, _shake_amount)
		camera.v_offset = randf_range(-_shake_amount, _shake_amount)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	var target_fov := 36.0 if is_scoped else 75.0
	camera.fov = lerpf(camera.fov, target_fov, min(1.0, delta * 14.0))
	var target_arm := 0.05 if is_scoped else 2.8
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_fov * 0.0 + target_arm, min(1.0, delta * 14.0))

	var target_head_y := 0.95 if is_crouching else 1.58
	head.position.y = lerpf(head.position.y, target_head_y, min(1.0, delta * 12.0))
	agent_body.scale.y = lerpf(agent_body.scale.y, 0.65 if is_crouching else 1.0, min(1.0, delta * 12.0))

	if is_parachuting:
		_parachute_time += delta
		velocity.y = -24.0
		velocity.x = 0.0
		velocity.z = 22.0
		move_and_slide()
		if _parachute_time >= 0.5 and is_on_floor():
			_stop_parachute()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = jump_velocity

	var cur_speed := crouch_speed if is_crouching else speed
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * cur_speed
		velocity.z = direction.z * cur_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, cur_speed)
		velocity.z = move_toward(velocity.z, 0.0, cur_speed)

	move_and_slide()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.4 and is_on_floor():
		_walk_cycle += delta * horiz_speed * 2.2
		var swing := sin(_walk_cycle) * 0.65
		leg_l_pivot.rotation.x = swing
		leg_r_pivot.rotation.x = -swing
		arm_l_pivot.rotation.x = -swing * 0.5
		arm_r_pivot.rotation.x = swing * 0.35
	else:
		leg_l_pivot.rotation.x = lerpf(leg_l_pivot.rotation.x, 0.0, min(1.0, delta * 12.0))
		leg_r_pivot.rotation.x = lerpf(leg_r_pivot.rotation.x, 0.0, min(1.0, delta * 12.0))
		arm_l_pivot.rotation.x = lerpf(arm_l_pivot.rotation.x, 0.0, min(1.0, delta * 12.0))
		arm_r_pivot.rotation.x = lerpf(arm_r_pivot.rotation.x, 0.0, min(1.0, delta * 12.0))

	if Input.is_action_pressed("shoot") and _fire_cd <= 0.0 and not _reloading:
		_try_shoot()

	if hit_ray.is_colliding():
		var aimed := hit_ray.get_collider()
		if aimed and aimed.has_method("threaten") and aimed.get("is_informant"):
			if global_position.distance_to(aimed.global_position) <= 6.5:
				aimed.threaten()


func _try_shoot() -> void:
	if GameManager.ammo_m4 <= 0:
		_try_reload()
		return

	_fire_cd = fire_rate
	GameManager.ammo_m4 -= 1
	GameManager.stats_changed.emit()
	GameManager.play_sfx("sfx_m4_shot", -4.0)

	if _anim_player and _anim_player.has_animation("fire"):
		_anim_player.stop()
		_anim_player.play("fire")

	muzzle_light.light_energy = 5.0
	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(muzzle_light):
			muzzle_light.light_energy = 0.0
	)

	hit_ray.force_raycast_update()
	var muzzle_pos := muzzle_light.global_position
	var end_pos := camera.global_position + (-camera.global_transform.basis.z * 60.0)
	if hit_ray.is_colliding():
		end_pos = hit_ray.get_collision_point()
		var col := hit_ray.get_collider()
		if col and col.is_in_group("enemies") and col.has_method("take_damage"):
			var is_hs: bool = col.has_method("is_headshot") and col.is_headshot(end_pos)
			var dmg := m4_damage
			if is_hs:
				dmg = (m4_damage * 3) if col.is_in_group("boss") else 9999
				GameManager.hud_message.emit("HEADSHOT!")
			col.take_damage(dmg)
			GameManager.play_sfx("sfx_hitmarker", 0.0 if is_hs else -2.0)
			var spark_col := Color(1.0, 0.85, 0.2) if is_hs else Color(1.0, 0.25, 0.2)
			GameManager.spawn_impact_spark(get_parent(), end_pos, spark_col)
		else:
			GameManager.spawn_impact_spark(get_parent(), end_pos, Color(1.0, 0.75, 0.3))
	GameManager.spawn_tracer(get_parent(), muzzle_pos, end_pos, Color(1.0, 0.9, 0.45))


func _try_reload() -> void:
	if _reloading or GameManager.ammo_m4 >= GameManager.mag_size or GameManager.reserve_ammo <= 0:
		return
	_reloading = true
	GameManager.play_sfx("sfx_m4_reload")
	if _anim_player and _anim_player.has_animation("reload"):
		_anim_player.play("reload")
	await get_tree().create_timer(1.1).timeout
	if not is_instance_valid(self):
		return
	var needed := GameManager.mag_size - GameManager.ammo_m4
	var take := mini(needed, GameManager.reserve_ammo)
	GameManager.ammo_m4 += take
	GameManager.reserve_ammo -= take
	_reloading = false
	GameManager.stats_changed.emit()


func _try_throw_grenade() -> void:
	if GameManager.grenades <= 0:
		GameManager.hud_message.emit("No grenades left!")
		return
	GameManager.grenades -= 1
	GameManager.stats_changed.emit()
	GameManager.play_sfx("sfx_grenade_throw")

	var gr := GRENADE_SCENE.instantiate() as RigidBody3D
	gr.add_collision_exception_with(self)
	get_parent().add_child(gr)
	var forward := -camera.global_transform.basis.z
	gr.global_position = camera.global_position + forward * 0.8
	gr.apply_central_impulse(forward * 14.0 + Vector3.UP * 4.5)


func _try_interact() -> void:
	for item in nearby_interactables:
		if is_instance_valid(item) and item.has_method("interact"):
			item.interact()
			return


func _toggle_crouch() -> void:
	is_crouching = not is_crouching
	var cap := col_shape.shape as CapsuleShape3D
	if cap:
		cap.height = 1.1 if is_crouching else 1.8
		col_shape.position.y = 0.55 if is_crouching else 0.9
	GameManager.hud_message.emit("CROUCH (Stealth)" if is_crouching else "STAND")


func _set_scoped(active: bool) -> void:
	is_scoped = active
	agent_body.visible = not active
	viewmodel.visible = not active
	GameManager.hud_message.emit("SCOPE ON" if active else "")
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("set_scope_visible"):
		hud.set_scope_visible(active)


func start_parachute() -> void:
	if is_parachuting:
		return
	is_parachuting = true
	_parachute_time = 0.0
	if is_scoped:
		_set_scoped(false)
	# Clear the rooftop parapet (+Z) and lift into mid-air
	global_position = Vector3(global_position.x, global_position.y + 2.5, maxf(global_position.z, 9.5))
	velocity = Vector3(0.0, -2.0, 22.0)
	var canopy := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 2.4
	sphere.height = 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.45, 0.85)
	mat.roughness = 0.6
	sphere.material = mat
	canopy.mesh = sphere
	add_child(canopy)
	canopy.position = Vector3(0, 3.3, 0)
	_parachute_mesh = canopy
	GameManager.hud_message.emit("PARASUT TERBUKA! Meluncur keluar area!")


func _stop_parachute() -> void:
	is_parachuting = false
	if is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
		_parachute_mesh = null
	GameManager.hud_message.emit("Mendarat aman! Tekan [X] untuk Ledakkan Rumah!")


func register_interactable(node: Node) -> void:
	if not nearby_interactables.has(node):
		nearby_interactables.append(node)


func unregister_interactable(node: Node) -> void:
	nearby_interactables.erase(node)
