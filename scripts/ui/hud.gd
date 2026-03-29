extends CanvasLayer

@onready var time_label: Label = $MarginContainer/HBoxContainer/TimeLabel
@onready var realm_label: Label = $MarginContainer/HBoxContainer/RealmLabel
@onready var gold_label: Label = $MarginContainer/HBoxContainer/GoldLabel
@onready var save_indicator: Label = $SaveIndicator
@onready var quest_tracker: Label = $QuestTracker

const SEASON_COLORS := {
	"spring": Color(0.54, 0.76, 0.29),
	"summer": Color(1.0, 0.34, 0.13),
	"autumn": Color(1.0, 0.6, 0.0),
	"winter": Color(0.26, 0.65, 0.96)
}

var _gold_tween: Tween
var _save_tween: Tween
var _realm_tween: Tween

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	Inventory.gold_changed.connect(_on_gold_changed)
	EventBus.game_saved.connect(_on_game_saved)
	CultivationManager.level_up.connect(_on_level_up)
	CultivationManager.exp_changed.connect(_on_exp_changed)
	TimeManager.season_changed.connect(_on_season_changed)
	save_indicator.modulate.a = 0.0
	_update()
	EventBus.quest_accepted.connect(func(_id: String): _update_quests(); _update_quest_tracker())
	EventBus.quest_completed.connect(func(_id: String): _update_quests(); _update_quest_tracker())
	Inventory.inventory_changed.connect(_update_quest_tracker)

func _on_time_changed(_h: int, _m: int) -> void:
	_update_time()

func _on_gold_changed(_amount: int) -> void:
	_update_gold()
	_flash_gold()

func _update() -> void:
	_update_time()
	_update_quests()
	_update_realm()
	_update_quest_tracker()

func _update_time() -> void:
	time_label.text = TimeManager.get_time_string()
	var color: Color = SEASON_COLORS.get(TimeManager.get_season(), Color.WHITE)
	time_label.add_theme_color_override("font_color", color)

func _update_gold() -> void:
	_update_quests()

func _update_quests() -> void:
	var count := QuestManager.active_quests.size()
	if count > 0:
		gold_label.text = "灵石:%d 任务:%d" % [Inventory.gold, count]
	else:
		gold_label.text = "灵石:%d" % Inventory.gold

func _update_realm() -> void:
	var threshold := CultivationManager.get_next_threshold()
	realm_label.text = "%s %d/%d" % [CultivationManager.get_level_name(), CultivationManager.exp, threshold]

func _update_quest_tracker() -> void:
	if QuestManager.active_quests.is_empty():
		quest_tracker.text = ""
		return
	var quest: Dictionary = QuestManager.active_quests[0]
	var progress := QuestManager.get_quest_progress(quest)
	var count: int = int(quest.get("count", 1))
	quest_tracker.text = "%s [%d/%d]" % [quest["description"], progress, count]
	quest_tracker.add_theme_font_size_override("font_size", UIConfig.font_small)

func _flash_gold() -> void:
	if _gold_tween:
		_gold_tween.kill()
	gold_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_gold_tween = create_tween()
	_gold_tween.tween_property(gold_label, "scale", Vector2(1.3, 1.3), 0.1)
	_gold_tween.tween_property(gold_label, "scale", Vector2.ONE, 0.2)
	_gold_tween.tween_interval(0.3)
	_gold_tween.tween_callback(func(): gold_label.remove_theme_color_override("font_color"))

func _on_exp_changed(_amount: int) -> void:
	_update_realm()

func _on_season_changed(_season: String) -> void:
	_update_time()

func _on_level_up(level_name: String) -> void:
	_update_realm()
	if _realm_tween:
		_realm_tween.kill()
	realm_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_realm_tween = create_tween()
	_realm_tween.tween_property(realm_label, "scale", Vector2(1.3, 1.3), 0.15)
	_realm_tween.tween_property(realm_label, "scale", Vector2.ONE, 0.25)
	_realm_tween.tween_interval(1.0)
	_realm_tween.tween_callback(func(): realm_label.remove_theme_color_override("font_color"))
	var player := get_tree().get_first_node_in_group("player")
	if player:
		EventBus.show_floating_text.emit("突破！%s境" % level_name, player.position - Vector2(0, 24), Color(1, 0.85, 0.2))

func _on_game_saved() -> void:
	if _save_tween:
		_save_tween.kill()
	save_indicator.text = "已保存"
	save_indicator.modulate.a = 1.0
	_save_tween = create_tween()
	_save_tween.tween_interval(1.5)
	_save_tween.tween_property(save_indicator, "modulate:a", 0.0, 0.5)
