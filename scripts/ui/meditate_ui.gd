extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var realm_label: Label = $Panel/MarginContainer/VBoxContainer/RealmLabel
@onready var exp_label: Label = $Panel/MarginContainer/VBoxContainer/ExpLabel
@onready var progress_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/ProgressBar
@onready var rate_label: Label = $Panel/MarginContainer/VBoxContainer/RateLabel
@onready var result_label: Label = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var breakthrough_btn: Button = $Panel/MarginContainer/VBoxContainer/BreakthroughBtn
@onready var btn_1h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn1H
@onready var btn_2h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn2H
@onready var btn_4h: Button = $Panel/MarginContainer/VBoxContainer/BtnRow/Btn4H
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn
@onready var fire_minigame: CanvasLayer = $FireMinigame

var _in_trial: bool = false
var _trial_narrowing: float = 1.0

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.meditate_requested.connect(_open)
	btn_1h.pressed.connect(func(): _meditate(1))
	btn_2h.pressed.connect(func(): _meditate(2))
	btn_4h.pressed.connect(func(): _meditate(4))
	breakthrough_btn.pressed.connect(_start_breakthrough)
	close_btn.pressed.connect(_close)
	fire_minigame.minigame_finished.connect(_on_fire_finished)
	EventBus.battle_ended.connect(_on_battle_ended)

func _open() -> void:
	TimeManager.paused = true
	get_tree().paused = true
	result_label.text = ""
	_in_trial = false
	_refresh()
	panel.visible = true

func _close() -> void:
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _refresh() -> void:
	realm_label.text = "境界: %s" % CultivationManager.get_level_name()
	var threshold := CultivationManager.get_next_threshold()
	exp_label.text = "修为: %d / %d" % [CultivationManager.exp, threshold]
	progress_bar.value = CultivationManager.get_progress() * 100.0
	rate_label.text = "打坐效率: %d修为/时辰" % CultivationManager.get_meditate_rate()
	var is_ready: bool = CultivationManager.breakthrough_ready
	breakthrough_btn.visible = is_ready
	btn_1h.visible = not is_ready
	btn_2h.visible = not is_ready
	btn_4h.visible = not is_ready
	if is_ready:
		var next_name := CultivationManager.get_next_realm_name()
		breakthrough_btn.text = "突破试炼 → %s" % next_name

func _meditate(hours: int) -> void:
	var remaining := TimeManager.DAY_END_HOUR - TimeManager.hour
	if remaining <= 0:
		result_label.text = "天色已晚"
		return
	var actual_hours := mini(hours, remaining)
	var rate := CultivationManager.get_meditate_rate()
	var gained := rate * actual_hours
	CultivationManager.add_exp(gained)
	TimeManager.hour += actual_hours
	TimeManager.minute = 0
	TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)
	if TimeManager.hour >= TimeManager.DAY_END_HOUR:
		result_label.text = "获得 %d 修为（天黑了）" % gained
		_refresh()
		return
	result_label.text = "获得 %d 修为" % gained
	_refresh()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("+%d修为" % gained, player.position - Vector2(0, 16), Color(0.6, 0.8, 1.0))

func _start_breakthrough() -> void:
	var trial_type := CultivationManager.get_trial_type()
	var config := CultivationManager.get_trial_config()
	if trial_type == "alchemy":
		_start_alchemy_trial(config)
	elif trial_type == "combat":
		_start_combat_trial(config)

func _start_alchemy_trial(config: Dictionary) -> void:
	var recipe_id: String = config.get("recipe_id", "")
	var narrowing: float = config.get("narrowing", 1.0)
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var mats: Array = recipe.get("materials", [])
	# Check materials
	for mat_id in mats:
		var has_mat := false
		if ItemDB.is_beast_material(mat_id):
			has_mat = Inventory.has_item(mat_id)
		else:
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(mat_id + ":"):
					has_mat = true
					break
		if not has_mat:
			result_label.text = "材料不足！需要：%s" % ItemDB.get_item_display_name(mat_id)
			return
	# Consume materials
	for mat_id in mats:
		if ItemDB.is_beast_material(mat_id):
			Inventory.remove_item(mat_id)
		else:
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(mat_id + ":"):
					Inventory.remove_item(item_id)
					break
	# Launch fire minigame
	_in_trial = true
	_trial_narrowing = narrowing
	var targets: Array = recipe.get("fire_targets", [0.5, 0.5])
	var narrowed: Array = []
	for t in targets:
		narrowed.append(t)
	fire_minigame.start(narrowed)

func _on_fire_finished(fire_modifier: int) -> void:
	if not _in_trial:
		return
	_in_trial = false
	# Narrowing determines success threshold:
	# 0.7 = need total >= 1 (at least one green hit)
	# 0.6 = need total >= 2 (both green hits)
	var required: int = 0
	if _trial_narrowing <= 0.6:
		required = 2
	elif _trial_narrowing <= 0.7:
		required = 1
	if fire_modifier >= required:
		CultivationManager.on_trial_success()
		var realm_name := CultivationManager.get_level_name()
		result_label.text = "突破成功！晋升 %s！" % realm_name
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("突破 %s！" % realm_name, player.position - Vector2(0, 16), Color(1.0, 0.9, 0.3))
	else:
		CultivationManager.on_trial_failure()
		result_label.text = "突破失败…修为回退"
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("突破失败…", player.position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
	_refresh()

func _start_combat_trial(config: Dictionary) -> void:
	var beast_id: String = config.get("beast_id", "")
	if beast_id == "" or not CultivationManager.HEART_DEMON.has(beast_id):
		return
	_in_trial = true
	# Inject heart demon into BattleManager temporarily
	var demon_data: Dictionary = CultivationManager.HEART_DEMON[beast_id]
	BattleManager.enemy_id = beast_id
	BattleManager.enemy_data = demon_data
	BattleManager.enemy_hp = int(demon_data["hp"])
	BattleManager._calc_player_stats()
	BattleManager.atk_buff = 0
	BattleManager.atk_buff_turns = 0
	BattleManager.def_buff = 0
	BattleManager.def_buff_turns = 0
	BattleManager.player_atk_element = ""
	BattleManager.atk_element_turns = 0
	BattleManager.state = BattleManager.State.PLAYER_TURN
	BattleManager.turn_started.emit(true)
	_close()

func _on_battle_ended(victory: bool) -> void:
	if not _in_trial:
		return
	_in_trial = false
	# Re-open meditate panel to show result
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	if victory:
		CultivationManager.on_trial_success()
		var realm_name := CultivationManager.get_level_name()
		result_label.text = "突破成功！晋升 %s！" % realm_name
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("突破 %s！" % realm_name, player.position - Vector2(0, 16), Color(1.0, 0.9, 0.3))
	else:
		CultivationManager.on_trial_failure()
		result_label.text = "突破失败…修为回退"
		var player := get_tree().get_first_node_in_group("player")
		if player:
			EventBus.show_floating_text.emit("突破失败…", player.position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
