extends RigidBody3D

@export var fuse_time: float = 2.0
@export var explosion_radius: float = 7.5
@export var max_damage: int = 140

var _exploded: bool = false


func _ready() -> void:
	await get_tree().create_timer(fuse_time).timeout
	_explode()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	GameManager.play_sfx("sfx_explosion", 1.0)
	GameManager.screen_shake_requested.emit(0.25)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist <= explosion_radius:
			var falloff := 1.0 - (dist / explosion_radius) * 0.5
			var dmg := int(round(max_damage * falloff))
			if enemy.has_method("take_damage"):
				enemy.take_damage(dmg)

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.55, 0.15)
	flash.light_energy = 10.0
	flash.omni_range = 10.0
	get_parent().add_child(flash)
	flash.global_position = global_position

	var fireball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.1, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.38, 0.08)
	mat.emission_energy_multiplier = 3.5
	sphere.material = mat
	fireball.mesh = sphere
	get_parent().add_child(fireball)
	fireball.global_position = global_position
	fireball.scale = Vector3.ONE * 0.3

	var tw := fireball.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fireball, "scale", Vector3.ONE * 3.8, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(fireball.queue_free)

	get_tree().create_timer(0.22).timeout.connect(func():
		if is_instance_valid(flash):
			flash.queue_free()
	)

	queue_free()
