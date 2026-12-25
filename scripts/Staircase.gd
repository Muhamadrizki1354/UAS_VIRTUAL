extends Node3D

@export var step_count: int = 14
@export var width: float = 5.4
@export var run_length: float = 10.0
@export var rise_height: float = 4.2


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.74, 0.7, 1)
	mat.roughness = 0.75

	var step_h := rise_height / float(step_count)
	var step_d := run_length / float(step_count)
	for i in range(step_count):
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width, step_h, step_d)
		box.material = mat
		m.mesh = box
		add_child(m)
		var z_pos := (run_length * 0.5) - step_d * (float(i) + 0.5)
		var y_pos := step_h * (float(i) + 0.5)
		m.position = Vector3(0.0, y_pos, z_pos)
