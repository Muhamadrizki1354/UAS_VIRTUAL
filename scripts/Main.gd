extends Node3D

const BOMB_SCENE := preload("res://scenes/Bomb3D.tscn")
const STAIR_SCENE := preload("res://scenes/Staircase.tscn")
const ELEV_SCENE := preload("res://scenes/Elevator.tscn")

@onready var player: CharacterBody3D = $Player
@onready var boss_gate: StaticBody3D = $BossGate
@onready var bomb_anchor: Marker3D = $BombAnchor
@onready var basement_anchor: Marker3D = $BasementBombAnchor
@onready var plant_marker_main: Node3D = $PlantZone/PlantMarker
@onready var plant_marker_base: Node3D = $PlantZoneBasement/PlantMarker

var _detonated: bool = false
var _tower_shell: Node3D


func _ready() -> void:
	add_to_group("main_level")
	GameManager.stage_changed.connect(_on_stage_changed)
	GameManager.house_exploded.connect(_on_house_exploded)

	_build_skyscraper_shell()
	_spawn_stairs_and_elevators()

	if is_instance_valid(boss_gate):
		boss_gate.visible = false
		boss_gate.get_node("CollisionShape3D").set_deferred("disabled", true)

	GameManager.set_state(GameManager.State.BRIEFING)
	await get_tree().create_timer(6.0).timeout
	if is_instance_valid(self) and GameManager.state == GameManager.State.BRIEFING:
		GameManager.set_state(GameManager.State.STAGE_1_INTERROGATE)


func _process(delta: float) -> void:
	if GameManager.is_paused:
		return

	if GameManager.state == GameManager.State.STAGE_5_EVACUATE and not _detonated:
		if is_instance_valid(player):
			var flat_p := Vector2(player.global_position.x, player.global_position.z)
			var flat_b := Vector2(bomb_anchor.global_position.x, bomb_anchor.global_position.z)
			var dist := flat_p.distance_to(flat_b)
			GameManager.bomb_distance = dist
			GameManager.outside_safe = (dist > GameManager.safe_radius and player.global_position.y < 12.0)
		GameManager.evac_timer = max(0.0, GameManager.evac_timer - delta)
		if GameManager.evac_timer <= 0.0:
			_detonated = true
			GameManager.detonate_on_timeout()


func _build_skyscraper_shell() -> void:
	_tower_shell = Node3D.new()
	_tower_shell.name = "TowerShell"
	add_child(_tower_shell)

	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.94, 0.94, 0.92)
	mat_white.roughness = 0.7

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.24, 0.45, 0.65)
	mat_glass.metallic = 0.65
	mat_glass.roughness = 0.12

	# Central Tower mid-section (Lantai 5 to 46: y = 16.8 .. 193.2)
	var mid_h := 193.2 - 16.8
	var mid_y := 16.8 + mid_h * 0.5
	_add_tower_block(Vector3(0, mid_y, -6), Vector3(36.4, mid_h, 28.4), mat_glass, true)
	# Horizontal white floor bands every 4.2m on central tower
	for f in range(5, 47):
		var fy := float(f) * 4.2
		_add_tower_block(Vector3(0, fy, -6), Vector3(37.0, 0.45, 29.0), mat_white, false)

	# 4 White vertical corner pillars on central tower (full 50 floors: 0 .. 210)
	for sx in [-18.2, 18.2]:
		for sz in [-20.2, 8.2]:
			_add_tower_block(Vector3(sx, 105.0, sz), Vector3(1.4, 210.0, 1.4), mat_white, false)

	# Two flanking 42-floor Side Towers (matching reference photo!)
	var side_h := 176.4
	for wx in [-24.5, 24.5]:
		_add_tower_block(Vector3(wx, side_h * 0.5, -6), Vector3(11.6, side_h, 23.0), mat_glass, true)
		_add_tower_block(Vector3(wx, side_h + 0.8, -6), Vector3(12.2, 1.6, 23.6), mat_white, false)
		for f in range(1, 42, 2):
			_add_tower_block(Vector3(wx, float(f) * 4.2, -6), Vector3(12.0, 0.4, 23.4), mat_white, false)


func _add_tower_block(pos: Vector3, sz: Vector3, mat: Material, with_col: bool) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	box.material = mat
	m.mesh = box
	_tower_shell.add_child(m)
	m.global_position = pos
	if with_col:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		sb.add_child(cs)
		_tower_shell.add_child(sb)
		sb.global_position = pos


func _spawn_stairs_and_elevators() -> void:
	# Playable staircases: L1->2, L2->3, L3->4, L47->48, L48->49, L49->50, L50->Rooftop
	var stair_specs := [
		Vector3(14.55, 0.0, -0.5),
		Vector3(-14.55, 4.2, -0.5),
		Vector3(14.55, 8.4, -0.5),
		Vector3(14.55, 193.2, -0.5),
		Vector3(-14.55, 197.4, -0.5),
		Vector3(14.55, 201.6, -0.5),
		Vector3(-14.55, 205.8, -0.5),
	]
	for sp in stair_specs:
		var st := STAIR_SCENE.instantiate()
		$House.add_child(st)
		st.global_position = sp

	# Elevators on L1-4 and L47-50
	var elev_ys := [0.0, 4.2, 8.4, 12.6, 193.2, 197.4, 201.6, 205.8]
	for ey in elev_ys:
		var el := ELEV_SCENE.instantiate()
		$House.add_child(el)
		el.global_position = Vector3(10.5, ey, -17.0)


func _on_stage_changed(new_state: GameManager.State) -> void:
	if new_state == GameManager.State.STAGE_3_BOSS:
		if is_instance_valid(boss_gate):
			boss_gate.visible = false
			boss_gate.get_node("CollisionShape3D").set_deferred("disabled", true)


func try_plant_nuke_bomb() -> void:
	if not is_instance_valid(player):
		return
	var ppos := player.global_position

	# Basement Bunker Buster
	if not GameManager.bunker_buster_planted and ppos.distance_to(basement_anchor.global_position) <= 5.5:
		var buster := BOMB_SCENE.instantiate()
		add_child(buster)
		buster.global_position = basement_anchor.global_position
		if is_instance_valid(plant_marker_base):
			plant_marker_base.visible = false
		GameManager.on_bunker_buster_planted()
		return

	# Lantai 1-4 Tactical Nuke
	if not GameManager.nuke_planted and ppos.y >= -1.0 and ppos.y <= 16.0:
		var flat_dist := Vector2(ppos.x, ppos.z).distance_to(Vector2(bomb_anchor.global_position.x, bomb_anchor.global_position.z))
		if flat_dist <= 6.0:
			var bomb := BOMB_SCENE.instantiate()
			add_child(bomb)
			bomb.global_position = Vector3(bomb_anchor.global_position.x, floorf(ppos.y / 4.2) * 4.2, bomb_anchor.global_position.z)
			if is_instance_valid(plant_marker_main):
				plant_marker_main.visible = false
			GameManager.on_nuke_planted()
			return

	GameManager.hud_message.emit("Dekati zona biru di Basement (Bunker Buster) atau tengah Lantai 1-4 (Tactical Nuke) lalu tekan [U]!")


func _on_house_exploded() -> void:
	_detonated = true
	for node_path in ["House", "BossGate", "Furniture", "LuxuryDecor", "Props", "ParachuteZone", "TowerShell"]:
		var n := get_node_or_null(node_path)
		if n:
			n.visible = false
			for child in n.find_children("*", "CollisionShape3D", true, false):
				child.set_deferred("disabled", true)

	_spawn_nuke_fireball(bomb_anchor.global_position, 28.0)
	_spawn_nuke_fireball(basement_anchor.global_position, 16.0)
	_spawn_nuke_fireball(Vector3(0, 195.0, -6.0), 26.0)

	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.albedo_color = Color(0.18, 0.16, 0.15)
	rubble_mat.roughness = 0.95
	for i in range(20):
		var rb := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(randf_range(1.4, 3.8), randf_range(0.5, 1.6), randf_range(1.4, 3.8))
		box.material = rubble_mat
		rb.mesh = box
		add_child(rb)
		rb.global_position = Vector3(randf_range(-18.0, 18.0), 0.4, randf_range(-20.0, 8.0))
		rb.rotation = Vector3(randf_range(-0.2, 0.2), randf_range(0, PI), randf_range(-0.2, 0.2))


func _spawn_nuke_fireball(pos: Vector3, max_scale: float) -> void:
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.55, 0.15)
	flash.light_energy = 18.0
	flash.omni_range = 65.0
	add_child(flash)
	flash.global_position = pos + Vector3(0, 2.0, 0)

	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.48, 0.1, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.35, 0.08)
	mat.emission_energy_multiplier = 4.5
	sphere.material = mat
	ball.mesh = sphere
	add_child(ball)
	ball.global_position = pos
	ball.scale = Vector3.ONE * 0.5

	var tw := ball.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * max_scale, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.35)
	tw.chain().tween_callback(ball.queue_free)
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(flash):
			flash.queue_free()
	)
