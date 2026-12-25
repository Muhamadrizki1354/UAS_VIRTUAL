extends Node

enum State {
	MAIN_MENU,
	BRIEFING,
	STAGE_1_INTERROGATE,
	STAGE_2_ASSAULT,
	STAGE_3_BOSS,
	STAGE_4_PLANT,
	STAGE_5_EVACUATE,
	VICTORY,
	GAME_OVER,
}

signal stats_changed
signal stage_changed(new_state: State)
signal intel_received(lines: String)
signal hud_message(text: String)
signal boss_hp_changed(current_hp: int, max_hp: int)
signal pause_toggled(is_paused: bool)
signal screen_shake_requested(intensity: float)
signal player_damaged(amount: int)
signal house_exploded
signal safe_keypad_requested(safe_node: Node)
signal elevator_requested

var state: State = State.MAIN_MENU
var hp: int = 100
var max_hp: int = 100
var armor: int = 100
var max_armor: int = 100
var medkits: int = 3
var ammo_m4: int = 30
var mag_size: int = 30
var reserve_ammo: int = 120
var grenades: int = 3
var tactical_nuke: int = 1
var bunker_buster: int = 1
var score: int = 0
var score_target: int = 400
var clues_found: int = 0
var safe_code: String = "4829"
var safe_code_found: bool = false
var safe_money_taken: bool = false
var boss_defeated: bool = false
var bunker_buster_planted: bool = false
var nuke_planted: bool = false
var bomb_planted: bool = false
var outside_safe: bool = false
var safe_radius: float = 18.0
var bomb_distance: float = 0.0
var evac_timer: float = 120.0
var is_paused: bool = false

var _bgm_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio()


func _setup_audio() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"Master"
	_bgm_player.volume_db = -12.0
	add_child(_bgm_player)
	var bgm := load("res://assets/audio/bgm_tactical.wav") as AudioStreamWAV
	if bgm:
		bgm.loop_mode = AudioStreamWAV.LOOP_FORWARD
		bgm.loop_begin = 0
		bgm.loop_end = int(bgm.mix_rate * 8.0)
		_bgm_player.stream = bgm

	var sfx_names := [
		"sfx_m4_shot", "sfx_m4_reload", "sfx_grenade_throw", "sfx_explosion",
		"sfx_hitmarker", "sfx_radio_beep", "sfx_interrogate", "sfx_heal",
		"sfx_bomb_beep", "sfx_victory", "sfx_defeat"
	]
	for n in sfx_names:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_sfx_cache[n] = load(path)


func play_bgm(active: bool) -> void:
	if not _bgm_player or not _bgm_player.stream:
		return
	if active and not _bgm_player.playing:
		_bgm_player.play()
	elif not active and _bgm_player.playing:
		_bgm_player.stop()


func play_sfx(sfx_name: String, volume_db: float = -3.0) -> void:
	if not _sfx_cache.has(sfx_name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _sfx_cache[sfx_name]
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func reset_run() -> void:
	hp = max_hp
	armor = max_armor
	medkits = 3
	ammo_m4 = mag_size
	reserve_ammo = 120
	grenades = 3
	tactical_nuke = 1
	bunker_buster = 1
	score = 0
	clues_found = 0
	safe_code = str(randi_range(1000, 9999))
	safe_code_found = false
	safe_money_taken = false
	boss_defeated = false
	bunker_buster_planted = false
	nuke_planted = false
	bomb_planted = false
	outside_safe = false
	bomb_distance = 0.0
	evac_timer = 120.0
	is_paused = false
	get_tree().paused = false
	stats_changed.emit()


func set_state(new_state: State) -> void:
	state = new_state
	match state:
		State.MAIN_MENU, State.VICTORY, State.GAME_OVER:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().paused = false
			is_paused = false
			if state == State.VICTORY:
				play_sfx("sfx_victory", 0.0)
				play_bgm(false)
			elif state == State.GAME_OVER:
				play_sfx("sfx_defeat", 0.0)
				play_bgm(false)
		State.BRIEFING:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			play_bgm(true)
			play_sfx("sfx_radio_beep")
		_:
			if not is_paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			play_bgm(true)
	stage_changed.emit(state)
	stats_changed.emit()


func toggle_pause() -> void:
	if state in [State.MAIN_MENU, State.VICTORY, State.GAME_OVER, State.BRIEFING]:
		return
	is_paused = not is_paused
	get_tree().paused = is_paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_paused else Input.MOUSE_MODE_CAPTURED
	pause_toggled.emit(is_paused)


func damage_player(amount: int) -> void:
	if state in [State.MAIN_MENU, State.VICTORY, State.GAME_OVER, State.BRIEFING]:
		return
	var remaining := amount
	if armor > 0:
		var absorbed := mini(armor, remaining)
		armor -= absorbed
		remaining -= absorbed
	if remaining > 0:
		hp = max(0, hp - remaining)
	player_damaged.emit(amount)
	screen_shake_requested.emit(0.12)
	stats_changed.emit()
	if hp <= 0:
		set_state(State.GAME_OVER)


func use_medkit() -> bool:
	if medkits <= 0 or hp >= max_hp:
		return false
	medkits -= 1
	hp = min(max_hp, hp + 45)
	play_sfx("sfx_heal")
	hud_message.emit("Medkit used (+45 HP)")
	stats_changed.emit()
	return true


func add_medkit(count: int = 1) -> void:
	medkits += count
	play_sfx("sfx_heal", -6.0)
	hud_message.emit("Picked up Medkit (+%d)" % count)
	stats_changed.emit()


func add_ammo(amount: int = 30) -> void:
	reserve_ammo += amount
	play_sfx("sfx_m4_reload", -6.0)
	hud_message.emit("Picked up M4 Ammo (+%d)" % amount)
	stats_changed.emit()


func add_grenade(count: int = 1) -> void:
	grenades += count
	play_sfx("sfx_grenade_throw", -6.0)
	hud_message.emit("Picked up Frag Grenade (+%d)" % count)
	stats_changed.emit()


func add_score(points: int) -> void:
	score += points
	stats_changed.emit()
	if state == State.STAGE_2_ASSAULT and score >= score_target:
		set_state(State.STAGE_3_BOSS)
		hud_message.emit("BOSS GATE UNLOCKED! Eliminate the Mafia Boss!")
		play_sfx("sfx_radio_beep")


func add_clue(intel_text: String) -> void:
	clues_found += 1
	score += 50
	play_sfx("sfx_interrogate")
	intel_received.emit(intel_text)
	stats_changed.emit()
	if state == State.STAGE_1_INTERROGATE and clues_found >= 2:
		if score >= score_target:
			set_state(State.STAGE_3_BOSS)
			hud_message.emit("PINTU BOSS TERBUKA! Kalahkan Boss di Lantai 2, buka Brankas & ambil Berkas!")
		else:
			set_state(State.STAGE_2_ASSAULT)
			hud_message.emit("CLUE LENGKAP! Kalahkan penjaga (Score %d), ambil Berkas Basement & buka Brankas!" % score_target)
		play_sfx("sfx_radio_beep")


func on_boss_defeated() -> void:
	if boss_defeated:
		return
	boss_defeated = true
	score += 250
	play_sfx("sfx_radio_beep")
	set_state(State.STAGE_4_PLANT)
	hud_message.emit("BOSS KALAH! Ke tengah Lantai 1 dan tekan [U] untuk pasang Nuke & Bunker Buster!")


func on_bunker_buster_planted() -> void:
	if bunker_buster_planted:
		return
	bunker_buster_planted = true
	bunker_buster = 0
	play_sfx("sfx_bomb_beep", -2.0)
	stats_changed.emit()
	if nuke_planted:
		on_bomb_planted()
	else:
		hud_message.emit("BUNKER BUSTER TERPASANG di Basement! Sekarang pasang TACTICAL NUKE [U] di Lantai 1-4!")


func on_nuke_planted() -> void:
	if nuke_planted:
		return
	nuke_planted = true
	tactical_nuke = 0
	play_sfx("sfx_bomb_beep", -2.0)
	stats_changed.emit()
	if bunker_buster_planted:
		on_bomb_planted()
	else:
		hud_message.emit("TACTICAL NUKE TERPASANG! Sekarang pasang BUNKER BUSTER [U] di Basement!")


func on_bomb_planted() -> void:
	if bomb_planted:
		return
	bomb_planted = true
	tactical_nuke = 0
	bunker_buster = 0
	set_state(State.STAGE_5_EVACUATE)
	hud_message.emit("SEMUA BOM AKTIF (2 MENIT)! Naik Lift ke Lantai 50 & Kabur lewat Parasut Rooftop [E]!")


func trigger_detonation() -> void:
	if state != State.STAGE_5_EVACUATE:
		return
	if not outside_safe:
		hud_message.emit("Detonator LOCKED! Keluar dari rumah (>%dm) terlebih dahulu!" % int(safe_radius))
		return
	_execute_house_detonation(true)


func detonate_on_timeout() -> void:
	if state != State.STAGE_5_EVACUATE:
		return
	_execute_house_detonation(outside_safe)


func _execute_house_detonation(player_survived: bool) -> void:
	play_sfx("sfx_explosion", 3.0)
	screen_shake_requested.emit(0.75)
	house_exploded.emit()
	hud_message.emit("BOOM!! TACTICAL NUKE & BUNKER BUSTER MELEDAK!")
	await get_tree().create_timer(1.5).timeout
	if state == State.STAGE_5_EVACUATE:
		set_state(State.VICTORY if player_survived else State.GAME_OVER)


func spawn_tracer(parent: Node, from: Vector3, to: Vector3, color: Color = Color(1.0, 0.85, 0.35)) -> void:
	if not is_instance_valid(parent):
		return
	var dist := from.distance_to(to)
	if dist < 0.1:
		return
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.03, dist)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	box.material = mat
	mesh_inst.mesh = box
	parent.add_child(mesh_inst)
	var mid := (from + to) * 0.5
	var dir := (to - from).normalized()
	var up := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	mesh_inst.look_at_from_position(mid, to, up)
	get_tree().create_timer(0.06).timeout.connect(func():
		if is_instance_valid(mesh_inst):
			mesh_inst.queue_free()
	)


func spawn_impact_spark(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.45, 0.15)) -> void:
	if not is_instance_valid(parent):
		return
	var flash := OmniLight3D.new()
	flash.light_color = color
	flash.light_energy = 4.0
	flash.omni_range = 3.0
	parent.add_child(flash)
	flash.global_position = pos

	var spark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.0
	sphere.material = mat
	spark.mesh = sphere
	parent.add_child(spark)
	spark.global_position = pos

	get_tree().create_timer(0.09).timeout.connect(func():
		if is_instance_valid(flash):
			flash.queue_free()
		if is_instance_valid(spark):
			spark.queue_free()
	)
