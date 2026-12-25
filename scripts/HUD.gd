extends CanvasLayer

@onready var armor_bar: ProgressBar = $Root/BottomLeft/ArmorRow/ArmorBar
@onready var armor_label: Label = $Root/BottomLeft/ArmorRow/ArmorLabel
@onready var hp_bar: ProgressBar = $Root/BottomLeft/HpRow/HpBar
@onready var hp_label: Label = $Root/BottomLeft/HpRow/HpLabel
@onready var damage_delta_label: Label = $Root/BottomLeft/HpRow/DamageDeltaLabel
@onready var damage_flash: ColorRect = $Root/DamageFlash
@onready var scope_overlay: Control = $Root/ScopeOverlay
@onready var medkit_label: Label = $Root/BottomLeft/MedkitRow/MedkitLabel
@onready var heal_prompt: Label = $Root/BottomLeft/HealPrompt
@onready var ammo_label: Label = $Root/BottomRight/AmmoRow/AmmoLabel
@onready var grenade_label: Label = $Root/BottomRight/GrenadeRow/GrenadeLabel
@onready var c4_label: Label = $Root/BottomRight/C4Label
@onready var score_label: Label = $Root/TopRight/ScoreRow/ScoreLabel
@onready var objective_label: Label = $Root/TopLeft/ObjectiveLabel
@onready var evac_label: Label = $Root/TopLeft/EvacLabel
@onready var boss_box: VBoxContainer = $Root/BossBox
@onready var boss_bar: ProgressBar = $Root/BossBox/BossBar
@onready var prompt_label: Label = $Root/PromptLabel
@onready var intel_panel: PanelContainer = $Root/IntelPanel
@onready var intel_label: Label = $Root/IntelPanel/Margin/IntelLabel
@onready var clue_box: PanelContainer = $Root/ClueBox
@onready var clue_text: Label = $Root/ClueBox/Margin/ClueText

@onready var briefing_panel: PanelContainer = $BriefingPanel
@onready var pause_panel: PanelContainer = $PausePanel
@onready var pause_controls_panel: PanelContainer = $PauseControlsPanel
@onready var safe_keypad_panel: PanelContainer = $SafeKeypadPanel
@onready var elevator_panel: PanelContainer = $ElevatorPanel
@onready var keypad_hint: Label = $SafeKeypadPanel/Margin/VBox/HintLabel
@onready var keypad_display: Label = $SafeKeypadPanel/Margin/VBox/CodeDisplay
@onready var victory_panel: PanelContainer = $VictoryPanel
@onready var victory_score: Label = $VictoryPanel/VBox/FinalScore
@onready var gameover_panel: PanelContainer = $GameOverPanel
@onready var gameover_score: Label = $GameOverPanel/VBox/FinalScore

var _msg_timer: float = 0.0
var _intel_timer: float = 0.0
var _damage_flash_alpha: float = 0.0
var _damage_delta_timer: float = 0.0
var _active_safe: Node = null
var _entered_code: String = ""


func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.stats_changed.connect(_refresh)
	GameManager.stage_changed.connect(_on_stage_changed)
	GameManager.hud_message.connect(_on_hud_message)
	GameManager.intel_received.connect(_on_intel_received)
	GameManager.pause_toggled.connect(_on_pause_toggled)
	GameManager.boss_hp_changed.connect(_on_boss_hp_changed)
	GameManager.player_damaged.connect(_on_player_damaged)
	GameManager.safe_keypad_requested.connect(_on_safe_keypad_requested)
	GameManager.elevator_requested.connect(_on_elevator_requested)
	_refresh()
	_on_stage_changed(GameManager.state)


func _process(delta: float) -> void:
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = max(0.0, _damage_flash_alpha - delta * 1.5)
		damage_flash.color.a = _damage_flash_alpha
	if _damage_delta_timer > 0.0:
		_damage_delta_timer -= delta
		damage_delta_label.modulate.a = clampf(_damage_delta_timer / 0.9, 0.0, 1.0)
		if _damage_delta_timer <= 0.0:
			damage_delta_label.visible = false
			hp_bar.modulate = Color.WHITE
			hp_label.modulate = Color.WHITE
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			prompt_label.visible = false
	if _intel_timer > 0.0:
		_intel_timer -= delta
		if _intel_timer <= 0.0:
			intel_panel.visible = false

	if GameManager.state == GameManager.State.STAGE_5_EVACUATE:
		evac_label.visible = true
		var mins := int(GameManager.evac_timer) / 60
		var secs := int(GameManager.evac_timer) % 60
		var status := "AMAN! Tekan [X] Ledakkan!" if GameManager.outside_safe else "BAHAYA! KELUAR DARI RUMAH (>%dm)!" % int(GameManager.safe_radius)
		evac_label.text = "Timer Bom: %02d:%02d | Jarak: %.1fm / %dm\n%s" % [
			mins,
			secs,
			GameManager.bomb_distance,
			int(GameManager.safe_radius),
			status,
		]
		evac_label.modulate = Color(0.3, 1.0, 0.45) if GameManager.outside_safe else Color(1.0, 0.45, 0.35)
	else:
		evac_label.visible = false


func _refresh() -> void:
	armor_bar.max_value = GameManager.max_armor
	armor_bar.value = GameManager.armor
	armor_label.text = "Armor: %d / %d" % [GameManager.armor, GameManager.max_armor]
	hp_bar.max_value = GameManager.max_hp
	hp_bar.value = GameManager.hp
	hp_label.text = "%d / %d" % [GameManager.hp, GameManager.max_hp]
	medkit_label.text = "Medkits [H]: %d" % GameManager.medkits
	heal_prompt.visible = (GameManager.hp <= 35 and GameManager.medkits > 0)
	ammo_label.text = "M4: %d / %d" % [GameManager.ammo_m4, GameManager.reserve_ammo]
	grenade_label.text = "Frag Grenade [G]: %d" % GameManager.grenades
	score_label.text = "Score: %d / %d" % [GameManager.score, GameManager.score_target]
	_update_objective()


func _update_objective() -> void:
	match GameManager.state:
		GameManager.State.BRIEFING:
			objective_label.text = "BRIEFING: Baca Tips Misi FBI..."
			c4_label.text = "Tactical Nuke: %d | Bunker Buster: %d" % [GameManager.tactical_nuke, GameManager.bunker_buster]
			c4_label.modulate = Color(0.95, 0.78, 0.35)
		GameManager.State.STAGE_1_INTERROGATE:
			objective_label.text = "STAGE 1: Ancam & Interogasi Informan [E] (%d/2)" % GameManager.clues_found
			c4_label.text = "Tactical Nuke: %d | Bunker Buster: %d (Tunggu Boss)" % [GameManager.tactical_nuke, GameManager.bunker_buster]
			c4_label.modulate = Color(0.95, 0.78, 0.35)
		GameManager.State.STAGE_2_ASSAULT:
			objective_label.text = "STAGE 2: Kalahkan Guard (Score %d/%d) & Cek Basement" % [GameManager.score, GameManager.score_target]
			c4_label.text = "Tactical Nuke: %d | Bunker Buster: %d (Tunggu Boss)" % [GameManager.tactical_nuke, GameManager.bunker_buster]
			c4_label.modulate = Color(0.95, 0.78, 0.35)
		GameManager.State.STAGE_3_BOSS:
			objective_label.text = "STAGE 3: Naik Lift ke Lantai 50 & Kalahkan Boss [AK-47]!"
			c4_label.text = "Tactical Nuke: %d | Bunker Buster: %d (Kalahkan Boss)" % [GameManager.tactical_nuke, GameManager.bunker_buster]
			c4_label.modulate = Color(0.95, 0.65, 0.35)
		GameManager.State.STAGE_4_PLANT:
			objective_label.text = "STAGE 4: Pasang Bom di Lantai 1 [U] dan Keluar dari Rumah!"
			c4_label.text = "Nuke & Bunker Buster: SIAP — Pasang [U]"
			c4_label.modulate = Color(0.35, 0.95, 1.0)
		GameManager.State.STAGE_5_EVACUATE:
			objective_label.text = "STAGE 5: KELUAR DARI RUMAH (>%dm) & Tekan [X]!" % int(GameManager.safe_radius)
			c4_label.text = "Nuke & Bunker Buster: AKTIF — [X] Ledakkan!"
			c4_label.modulate = Color(1.0, 0.35, 0.3)
		GameManager.State.VICTORY:
			objective_label.text = "CASE CLOSED! Rumah & Bunker Hancur!"
			c4_label.text = "Nuke & Bunker Buster: MELEDAK"
			c4_label.modulate = Color(0.35, 1.0, 0.45)
		GameManager.State.GAME_OVER:
			objective_label.text = "MISSION FAILED"
	if GameManager.safe_code_found and not GameManager.safe_money_taken:
		clue_box.visible = true
		clue_text.text = "CLUE AKTIF:\nKode Brankas Boss: %s\n(Buka Brankas Lantai 50 & Cek Basement)" % GameManager.safe_code
	elif GameManager.clues_found > 0:
		clue_box.visible = true
		clue_text.text = "CLUE (%d/2):\nBerkas Penting ada di Basement!" % GameManager.clues_found
	else:
		clue_box.visible = false


func _on_stage_changed(new_state: GameManager.State) -> void:
	briefing_panel.visible = (new_state == GameManager.State.BRIEFING)
	boss_box.visible = (new_state == GameManager.State.STAGE_3_BOSS)
	victory_panel.visible = (new_state == GameManager.State.VICTORY)
	gameover_panel.visible = (new_state == GameManager.State.GAME_OVER)
	if new_state == GameManager.State.VICTORY:
		victory_score.text = "Final Score: %d" % GameManager.score
	elif new_state == GameManager.State.GAME_OVER:
		gameover_score.text = "Final Score: %d" % GameManager.score
	_update_objective()


func set_scope_visible(vis: bool) -> void:
	scope_overlay.visible = vis


func _on_boss_hp_changed(cur: int, mx: int) -> void:
	boss_bar.max_value = mx
	boss_bar.value = cur


func _on_player_damaged(amount: int) -> void:
	_damage_flash_alpha = 0.42
	damage_flash.color.a = _damage_flash_alpha
	damage_delta_label.text = "-%d HP" % amount
	damage_delta_label.visible = true
	damage_delta_label.modulate.a = 1.0
	_damage_delta_timer = 0.9
	hp_bar.modulate = Color(1.0, 0.35, 0.35)
	hp_label.modulate = Color(1.0, 0.35, 0.35)


func _on_hud_message(text: String) -> void:
	prompt_label.text = text
	prompt_label.visible = true
	_msg_timer = 3.2


func _on_intel_received(lines: String) -> void:
	intel_label.text = lines
	intel_panel.visible = true
	_intel_timer = 4.5


func _on_pause_toggled(paused: bool) -> void:
	pause_panel.visible = paused
	if not paused:
		pause_controls_panel.visible = false


func _on_controls_pressed() -> void:
	pause_panel.visible = false
	pause_controls_panel.visible = true


func _on_close_controls_pressed() -> void:
	pause_controls_panel.visible = false
	pause_panel.visible = true


func _on_safe_keypad_requested(safe_node: Node) -> void:
	_active_safe = safe_node
	_entered_code = ""
	keypad_display.text = "_ _ _ _"
	keypad_display.modulate = Color(0.35, 1.0, 0.45)
	keypad_hint.text = ("Clue Kode: %s" % GameManager.safe_code) if GameManager.safe_code_found else "Ancam Bodyguard di bawah untuk tahu kode!"
	safe_keypad_panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_keypad_digit(digit: String) -> void:
	if _entered_code.length() >= 4:
		return
	_entered_code += digit
	GameManager.play_sfx("sfx_radio_beep", -6.0)
	_update_keypad_display()


func _on_keypad_clear() -> void:
	_entered_code = ""
	keypad_display.modulate = Color(0.35, 1.0, 0.45)
	_update_keypad_display()


func _update_keypad_display() -> void:
	var chars: Array[String] = []
	for i in range(4):
		chars.append(_entered_code[i] if i < _entered_code.length() else "_")
	keypad_display.text = " ".join(chars)


func _on_keypad_enter() -> void:
	if _entered_code == GameManager.safe_code:
		safe_keypad_panel.visible = false
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if is_instance_valid(_active_safe) and _active_safe.has_method("unlock_from_keypad"):
			_active_safe.unlock_from_keypad()
		_active_safe = null
	else:
		GameManager.play_sfx("sfx_hitmarker", -2.0)
		keypad_display.text = "SALAH!"
		keypad_display.modulate = Color(1.0, 0.3, 0.3)
		_entered_code = ""


func _on_keypad_cancel() -> void:
	safe_keypad_panel.visible = false
	_active_safe = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_elevator_requested() -> void:
	elevator_panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_elev_floor(target_y: float) -> void:
	elevator_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if is_instance_valid(p):
		p.global_position = Vector3(10.5, target_y + 0.2, -13.5)
	GameManager.play_sfx("sfx_radio_beep", -4.0)


func _on_elev_close() -> void:
	elevator_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_skip_briefing_pressed() -> void:
	if GameManager.state == GameManager.State.BRIEFING:
		GameManager.set_state(GameManager.State.STAGE_1_INTERROGATE)


func _on_pause_btn_pressed() -> void:
	GameManager.toggle_pause()


func _on_resume_pressed() -> void:
	GameManager.toggle_pause()


func _on_restart_pressed() -> void:
	GameManager.reset_run()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_menu_pressed() -> void:
	GameManager.reset_run()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
