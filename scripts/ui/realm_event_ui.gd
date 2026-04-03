extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var desc_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/DescLabel
@onready var options_container: VBoxContainer = $Panel/MarginContainer/VBoxContainer/OptionsContainer
@onready var result_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ResultLabel
@onready var close_btn: Button = $Panel/MarginContainer/VBoxContainer/CloseBtn

var _current_event_id: String = ""
var _resolved: bool = false
var pending_battle_beast: String = ""

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_btn.pressed.connect(_on_close)
	close_btn.visible = false

func show_event(event_id: String) -> void:
	_current_event_id = event_id
	_resolved = false
	var ev: Dictionary = SecretRealmManager.realm_events[event_id]
	title_label.text = ev["name"]
	desc_label.text = ev["description"]
	result_label.text = ""
	close_btn.visible = false

	# Clear old buttons
	for child in options_container.get_children():
		child.queue_free()

	# Create option buttons
	var options: Array = ev["options"]
	for i in range(options.size()):
		var opt: Dictionary = options[i]
		var btn := Button.new()
		btn.text = opt["text"]
		btn.add_theme_font_size_override("font_size", UIConfig.font_normal)
		var opt_index: int = i
		btn.pressed.connect(func(): _on_option_selected(opt_index))
		options_container.add_child(btn)

	panel.visible = true
	get_tree().paused = true

func _on_option_selected(index: int) -> void:
	if _resolved:
		return
	_resolved = true
	var ev: Dictionary = SecretRealmManager.realm_events[_current_event_id]
	var opt: Dictionary = ev["options"][index]

	# Hide option buttons
	for child in options_container.get_children():
		child.queue_free()

	var result_text := _resolve_option(opt)
	result_label.text = result_text
	close_btn.visible = true

func _resolve_option(opt: Dictionary) -> String:
	var opt_type: String = opt["type"]
	match opt_type:
		"nothing":
			return "[color=#888888]你选择了无视，继续前行。[/color]"
		"item":
			return _resolve_item_reward(opt["reward"])
		"reward":
			return _resolve_item_reward(opt["reward"])
		"battle_reward":
			var reward: Dictionary = opt["reward"]
			if reward["type"] == "exp":
				var amount: int = int(reward["amount"])
				CultivationManager.add_exp(amount)
				return "[color=#aaffaa]切磋获胜！获得修为 +%d[/color]" % amount
			return _resolve_item_reward(reward)
		"gamble":
			var chance: float = float(opt["success_chance"])
			if randf() < chance:
				return "[color=#aaffaa]成功！[/color]\n" + _resolve_reward(opt["success_reward"])
			else:
				return "[color=#ff6666]失败…[/color]\n" + _resolve_penalty(opt["fail_penalty"])
		"spend_item":
			var has_elixir := false
			for item_id in Inventory.items.keys():
				if item_id.begins_with("elixir:") and int(Inventory.items[item_id]) > 0:
					Inventory.remove_item(item_id, 1)
					has_elixir = true
					break
			if has_elixir:
				return "[color=#aaffaa]你用丹药救治了灵兽。[/color]\n" + _resolve_item_reward(opt["reward"])
			else:
				return "[color=#ff6666]你没有丹药可用…灵兽警惕地逃走了。[/color]"
	return ""

func _resolve_reward(reward: Dictionary) -> String:
	return _resolve_item_reward(reward)

func _resolve_item_reward(reward: Dictionary) -> String:
	var reward_type: String = reward["type"]
	match reward_type:
		"exp":
			var amount: int = int(reward["amount"])
			CultivationManager.add_exp(amount)
			return "[color=#aaffaa]获得修为 +%d[/color]" % amount
		"random_herb":
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var pool: Array = cfg["gather_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			var quality := randi_range(int(cfg["gather_quality_min"]), int(cfg["gather_quality_max"]))
			var item_key := herb_id + ":" + str(quality)
			var count: int = int(reward.get("count", 1))
			SecretRealmManager.add_loot(item_key, count)
			return "[color=#aaffaa]获得 %s x%d[/color]" % [ItemDB.get_item_display_name(item_key), count]
		"recipe_fragment":
			var count: int = int(reward.get("count", 1))
			SecretRealmManager.add_loot("recipe_fragment", count)
			return "[color=#aaffaa]获得 丹方碎片 x%d[/color]" % count
		"beast_material":
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var beast_pool: Array = cfg["beast_pool"]
			var beast_id: String = beast_pool[randi() % beast_pool.size()]
			var beast_data: Dictionary = BattleManager.beasts.get(beast_id, {})
			var drops: Array = beast_data.get("drops", [])
			var count: int = int(reward.get("count", 1))
			if not drops.is_empty():
				var drop_id: String = drops[0]["item"]
				SecretRealmManager.add_loot(drop_id, count)
				return "[color=#aaffaa]获得 %s x%d[/color]" % [ItemDB.get_item_display_name(drop_id), count]
			return "[color=#888888]什么也没有获得。[/color]"
		"gold":
			var amount_min: int = int(reward.get("amount_min", reward.get("amount", 20)))
			var amount_max: int = int(reward.get("amount_max", reward.get("amount", 50)))
			var amount := randi_range(amount_min, amount_max)
			Inventory.add_gold(amount)
			var miasma_amount: int = int(reward.get("miasma", 0))
			if miasma_amount > 0:
				SecretRealmManager._add_miasma(miasma_amount)
				return "[color=#ffdd55]获得 %d 灵石[/color] [color=#9944cc]瘴气 +%d[/color]" % [amount, miasma_amount]
			return "[color=#ffdd55]获得 %d 灵石[/color]" % amount
		"heal":
			var percent: float = float(reward.get("percent", 30))
			var heal_amount := int(BattleManager.player_max_hp * percent / 100.0)
			BattleManager.player_hp = mini(BattleManager.player_hp + heal_amount, BattleManager.player_max_hp)
			return "[color=#55ddff]恢复生命 +%d[/color]" % heal_amount
	return ""

func _resolve_penalty(penalty: Dictionary) -> String:
	var pen_type: String = penalty["type"]
	match pen_type:
		"damage":
			var amount: int = 0
			if penalty.has("percent"):
				amount = int(BattleManager.player_max_hp * float(penalty["percent"]) / 100.0)
			else:
				amount = int(penalty.get("amount", 20))
			BattleManager.player_hp = maxi(BattleManager.player_hp - amount, 1)
			return "[color=#ff6666]受到 %d 点伤害[/color]" % amount
		"battle":
			var cfg: Dictionary = SecretRealmManager.get_layer_config_for(SecretRealmManager.current_layer)
			var pool: Array = cfg["beast_pool"]
			var beast_id: String = pool[randi() % pool.size()]
			_close_for_battle(beast_id)
			return "[color=#ff6666]灵兽守护者出现了！[/color]"
		"miasma":
			var amount: int = int(penalty.get("amount", 10))
			SecretRealmManager._add_miasma(amount)
			return "[color=#9944cc]瘴气值 +%d[/color]" % amount
	return ""

func _close_for_battle(beast_id: String) -> void:
	pending_battle_beast = beast_id
	panel.visible = false
	get_tree().paused = false

func _on_close() -> void:
	panel.visible = false
	get_tree().paused = false
	SecretRealmManager.on_node_complete()
	SecretRealmManager.show_map_requested.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
