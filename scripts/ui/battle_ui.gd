extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var enemy_name_label: Label = $Panel/MarginContainer/VBoxContainer/EnemySection/EnemyName
@onready var enemy_hp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/EnemySection/EnemyHPBar
@onready var player_hp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/PlayerSection/PlayerHPBar
@onready var player_sp_bar: ProgressBar = $Panel/MarginContainer/VBoxContainer/PlayerSection/PlayerSPBar
@onready var log_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/LogLabel
@onready var action_box: HBoxContainer = $Panel/MarginContainer/VBoxContainer/ActionBox
@onready var attack_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/AttackBtn
@onready var elixir_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/ElixirBtn
@onready var defend_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/DefendBtn
@onready var flee_btn: Button = $Panel/MarginContainer/VBoxContainer/ActionBox/FleeBtn
@onready var elixir_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ElixirList
@onready var result_box: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ResultBox
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultBox/ResultLabel
@onready var result_btn: Button = $Panel/MarginContainer/VBoxContainer/ResultBox/ResultBtn

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.battle_requested.connect(_on_battle_requested)
	BattleManager.turn_started.connect(_on_turn_started)
	BattleManager.action_resolved.connect(_on_action_resolved)
	BattleManager.battle_over.connect(_on_battle_over)
	attack_btn.pressed.connect(_on_attack)
	defend_btn.pressed.connect(_on_defend)
	elixir_btn.pressed.connect(_on_show_elixirs)
	flee_btn.pressed.connect(_on_flee)
	result_btn.pressed.connect(_on_result_close)

func _on_battle_requested(beast_id: String) -> void:
	TimeManager.paused = true
	get_tree().paused = true
	panel.visible = true
	elixir_list.visible = false
	result_box.visible = false
	action_box.visible = false
	log_label.text = ""
	var beast := BattleManager.get_beast(beast_id)
	enemy_name_label.text = "%s (%s)" % [beast.get("name", ""), _element_name(beast.get("element", ""))]
	BattleManager.start_battle(beast_id)
	_update_bars()

func _on_turn_started(is_player: bool) -> void:
	if is_player:
		action_box.visible = true
		elixir_list.visible = false
		_set_buttons_enabled(true)
	else:
		action_box.visible = false
		_enemy_act_delayed()

func _enemy_act_delayed() -> void:
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(func():
		BattleManager.enemy_act()
		_update_bars()
	)

func _on_action_resolved(text: String, color: Color) -> void:
	log_label.text += "[color=#%s]%s[/color]\n" % [color.to_html(false), text]
	_update_bars()

func _on_battle_over(victory: bool, rewards: Dictionary) -> void:
	action_box.visible = false
	elixir_list.visible = false
	result_box.visible = true
	if victory:
		var text := "[color=#66ff77]战斗胜利！[/color]\n"
		text += "+%d灵石  +%d修为\n" % [int(rewards.get("stones", 0)), int(rewards.get("exp", 0))]
		for drop in rewards.get("items", []):
			text += "获得 %s x%d\n" % [_item_display_name(str(drop["item"])), int(drop["count"])]
		result_label.text = text
		result_btn.text = "继续"
	else:
		if BattleManager.state == BattleManager.State.DEFEAT:
			result_label.text = "[color=#ff6666]战败！失去部分采集物…[/color]"
			result_btn.text = "返回"
		else:
			result_label.text = "成功逃离战斗"
			result_btn.text = "继续"

func _on_result_close() -> void:
	if BattleManager.state == BattleManager.State.DEFEAT:
		BattleManager.apply_defeat_penalty()
	BattleManager.state = BattleManager.State.IDLE
	panel.visible = false
	get_tree().paused = false
	TimeManager.paused = false

func _on_attack() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_attack()

func _on_defend() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_defend()

func _on_flee() -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_flee()

func _on_show_elixirs() -> void:
	elixir_list.visible = not elixir_list.visible
	if not elixir_list.visible:
		return
	for child in elixir_list.get_children():
		child.queue_free()
	for item_id in Inventory.get_all_items():
		if not item_id.begins_with("elixir:"):
			continue
		var in_hotbar := false
		for i in range(8):
			if Hotbar.slots[i] == item_id:
				in_hotbar = true
				break
		if not in_hotbar:
			continue
		var count: int = Inventory.get_count(item_id)
		if count <= 0:
			continue
		var parts: PackedStringArray = item_id.split(":")
		var recipe := AlchemyManager.get_recipe(parts[1])
		var quality_name := ItemDB.get_quality_name(int(parts[2]))
		var btn := Button.new()
		btn.text = "%s(%s) x%d" % [recipe.get("name", ""), quality_name, count]
		btn.add_theme_font_size_override("font_size", UIConfig.font_normal)
		var eid: String = item_id
		btn.pressed.connect(func(): _use_elixir(eid))
		elixir_list.add_child(btn)
	if elixir_list.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "快捷栏中没有丹药"
		empty.add_theme_font_size_override("font_size", UIConfig.font_small)
		empty.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		elixir_list.add_child(empty)

func _use_elixir(item_id: String) -> void:
	_set_buttons_enabled(false)
	elixir_list.visible = false
	BattleManager.player_use_elixir(item_id)

func _update_bars() -> void:
	enemy_hp_bar.max_value = int(BattleManager.enemy_data.get("hp", 1))
	enemy_hp_bar.value = BattleManager.enemy_hp
	player_hp_bar.max_value = BattleManager.player_max_hp
	player_hp_bar.value = BattleManager.player_hp
	player_sp_bar.max_value = BattleManager.player_max_sp
	player_sp_bar.value = BattleManager.player_sp

func _set_buttons_enabled(enabled: bool) -> void:
	attack_btn.disabled = not enabled
	elixir_btn.disabled = not enabled
	defend_btn.disabled = not enabled
	flee_btn.disabled = not enabled

const ITEM_NAMES := {
	"beast_lingtu_fur": "灵兔毛",
	"beast_huoque_feather": "火雀羽",
	"beast_hangui_shell": "龟甲片",
}

func _item_display_name(item_id: String) -> String:
	if ITEM_NAMES.has(item_id):
		return ITEM_NAMES[item_id]
	if item_id.begins_with("seed_"):
		var herb_id := item_id.substr(5)
		var herb := ItemDB.get_herb(herb_id)
		if not herb.is_empty():
			return herb.get("name", herb_id) + "种子"
	return item_id

func _element_name(element: String) -> String:
	match element:
		"wood": return "木"
		"fire": return "火"
		"water": return "水"
		"earth": return "土"
		"metal": return "金"
		_: return ""

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		if result_box.visible:
			_on_result_close()
		get_viewport().set_input_as_handled()
