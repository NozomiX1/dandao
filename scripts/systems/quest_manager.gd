extends Node

var daily_quests: Array = []
var active_quests: Array = []
var main_quest_index: int = 0
var main_quests: Array = []
var daily_pool: Array = []
var _gather_progress: Dictionary = {}

const MAX_ACTIVE: int = 3

func _ready() -> void:
	_load_data()
	TimeManager.day_changed.connect(_on_day_changed)
	EventBus.herb_collected.connect(_on_herb_collected)
	CultivationManager.level_up.connect(_on_level_up)
	call_deferred("_ensure_daily_quests")

func _ensure_daily_quests() -> void:
	if daily_quests.is_empty():
		refresh_daily_quests()

func _load_data() -> void:
	var f1 := FileAccess.open("res://data/daily_quest_pool.json", FileAccess.READ)
	daily_pool = JSON.parse_string(f1.get_as_text())
	var f2 := FileAccess.open("res://data/main_quests.json", FileAccess.READ)
	main_quests = JSON.parse_string(f2.get_as_text())

func refresh_daily_quests() -> void:
	daily_quests.clear()
	var templates := daily_pool.duplicate()
	templates.shuffle()
	var quest_count: int = 3
	if AffinityManager.get_tier("quest_board") >= 2:
		quest_count = 4
	for i in range(mini(quest_count, templates.size())):
		var t: Dictionary = templates[i]
		var quest := _generate_from_template(t, i)
		if i >= 3:
			quest["bonus"] = true
			quest["reward"]["value"] = int(quest["reward"]["value"] * 1.5)
		daily_quests.append(quest)

func _generate_from_template(t: Dictionary, index: int) -> Dictionary:
	var quest := {}
	quest["id"] = "daily_%d_%d" % [TimeManager.day, index]
	quest["type"] = t["type"]
	var count_range: Array = t.get("count_range", [1, 1])
	quest["count"] = randi_range(int(count_range[0]), int(count_range[1]))
	var reward_range: Array = t.get("reward_range", [30, 50])
	quest["reward"] = {"type": "spirit_stones", "value": randi_range(int(reward_range[0]), int(reward_range[1]))}
	quest["progress"] = 0
	quest["min_quality"] = t.get("min_quality", 0)

	match t["type"]:
		"deliver_herb":
			var pool: Array = t["herb_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			quest["target"] = herb_id
			var herb := ItemDB.get_herb(herb_id)
			var herb_name: String = herb.get("name", herb_id)
			var quality_name := ItemDB.get_quality_name(int(quest["min_quality"]))
			quest["description"] = "交付%d株%s（%s以上）" % [quest["count"], herb_name, quality_name]
		"deliver_elixir":
			var pool: Array = t["recipe_pool"]
			var recipe_id: String = pool[randi() % pool.size()]
			quest["target"] = recipe_id
			var recipe := AlchemyManager.get_recipe(recipe_id)
			var elixir_name: String = recipe.get("name", recipe_id)
			var quality_name := ItemDB.get_quality_name(int(quest["min_quality"]))
			quest["description"] = "交付%d颗%s（%s以上）" % [quest["count"], elixir_name, quality_name]
		"gather_rare":
			var pool: Array = t["herb_pool"]
			var herb_id: String = pool[randi() % pool.size()]
			quest["target"] = herb_id
			var herb := ItemDB.get_herb(herb_id)
			var herb_name: String = herb.get("name", herb_id)
			quest["description"] = "采集%d株%s" % [quest["count"], herb_name]
	return quest

func accept_quest(quest_id: String) -> bool:
	if active_quests.size() >= MAX_ACTIVE:
		return false
	for i in range(daily_quests.size()):
		if daily_quests[i]["id"] == quest_id:
			var quest: Dictionary = daily_quests[i].duplicate(true)
			active_quests.append(quest)
			daily_quests.remove_at(i)
			if quest["type"] == "gather_rare":
				_gather_progress[quest_id] = 0
			EventBus.quest_accepted.emit(quest_id)
			return true
	return false

func abandon_quest(quest_id: String) -> bool:
	for i in range(active_quests.size()):
		if active_quests[i]["id"] == quest_id:
			active_quests.remove_at(i)
			_gather_progress.erase(quest_id)
			return true
	return false

func submit_quest(quest_id: String) -> Dictionary:
	for i in range(active_quests.size()):
		if active_quests[i]["id"] == quest_id:
			var quest: Dictionary = active_quests[i]
			if not _check_completion(quest):
				return {}
			_deduct_items(quest)
			var reward: Dictionary = quest["reward"]
			_grant_reward(reward)
			active_quests.remove_at(i)
			_gather_progress.erase(quest_id)
			EventBus.quest_completed.emit(quest_id)
			return reward
	return {}

func _check_completion(quest: Dictionary) -> bool:
	var qtype: String = quest.get("type", "")
	match qtype:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			var needed: int = int(quest["count"])
			var found := 0
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						found += Inventory.get_count(item_id)
			return found >= needed
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			var needed: int = int(quest["count"])
			var found := 0
			for item_id in Inventory.get_all_items():
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						found += Inventory.get_count(item_id)
			return found >= needed
		"gather_rare":
			return _gather_progress.get(quest.get("id", ""), 0) >= int(quest["count"])
		"reach_realm":
			return CultivationManager.level >= int(quest.get("target_realm", 0))
	return false

func _deduct_items(quest: Dictionary) -> void:
	var qtype: String = quest.get("type", "")
	match qtype:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			var remaining: int = int(quest["count"])
			for item_id in Inventory.get_all_items():
				if remaining <= 0:
					break
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						var available: int = Inventory.get_count(item_id)
						var to_take := mini(available, remaining)
						Inventory.remove_item(item_id, to_take)
						remaining -= to_take
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			var remaining: int = int(quest["count"])
			for item_id in Inventory.get_all_items():
				if remaining <= 0:
					break
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						var available: int = Inventory.get_count(item_id)
						var to_take := mini(available, remaining)
						Inventory.remove_item(item_id, to_take)
						remaining -= to_take

func _grant_reward(reward: Dictionary) -> void:
	var rtype: String = str(reward.get("type", ""))
	var rvalue = reward.get("value", 0)
	match rtype:
		"spirit_stones":
			Inventory.add_gold(int(rvalue))
		"recipe_unlock":
			AlchemyManager.unlock_recipe(str(rvalue))
		"farm_expand":
			_expand_farm(int(rvalue))

func _expand_farm(extra_tiles: int) -> void:
	var herb_garden := get_tree().get_first_node_in_group("herb_garden")
	if herb_garden == null:
		return
	for child in herb_garden.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape := child.shape as RectangleShape2D
			shape.size.x += extra_tiles * 16

func get_quest_progress(quest: Dictionary) -> int:
	var qtype: String = quest.get("type", "")
	match qtype:
		"gather_rare":
			return _gather_progress.get(quest.get("id", ""), 0)
		"deliver_herb", "deliver_elixir":
			return _count_matching_items(quest)
		"reach_realm":
			return CultivationManager.level
	return 0

func _count_matching_items(quest: Dictionary) -> int:
	var found := 0
	var qtype: String = quest.get("type", "")
	match qtype:
		"deliver_herb":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			for item_id in Inventory.get_all_items():
				if item_id.begins_with(target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[1])
					if q >= min_q:
						found += Inventory.get_count(item_id)
		"deliver_elixir":
			var target: String = quest["target"]
			var min_q: int = int(quest.get("min_quality", 0))
			for item_id in Inventory.get_all_items():
				if item_id.begins_with("elixir:" + target + ":"):
					var parts: PackedStringArray = item_id.split(":")
					var q := int(parts[2])
					if q >= min_q:
						found += Inventory.get_count(item_id)
	return found

func get_current_main_quest() -> Dictionary:
	if main_quest_index >= main_quests.size():
		return {}
	return main_quests[main_quest_index]

func is_main_quest_complete() -> bool:
	var quest := get_current_main_quest()
	if quest.is_empty():
		return false
	return _check_completion(quest)

func submit_main_quest() -> Dictionary:
	var quest := get_current_main_quest()
	if quest.is_empty():
		return {}
	if not _check_completion(quest):
		return {}
	_deduct_items(quest)
	var reward: Dictionary = quest["reward"]
	_grant_reward(reward)
	main_quest_index += 1
	EventBus.quest_completed.emit(quest.get("id", ""))
	return reward

func _on_day_changed(_day: int) -> void:
	refresh_daily_quests()

func _on_herb_collected(herb_id: String, _quality: String) -> void:
	for quest in active_quests:
		if quest["type"] == "gather_rare" and quest["target"] == herb_id:
			_gather_progress[quest["id"]] = _gather_progress.get(quest["id"], 0) + 1

func _on_level_up(_level_name: String) -> void:
	pass

func get_save_data() -> Dictionary:
	return {
		"daily_quests": daily_quests.duplicate(true),
		"active_quests": active_quests.duplicate(true),
		"main_quest_index": main_quest_index,
		"gather_progress": _gather_progress.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	daily_quests = data.get("daily_quests", [])
	active_quests = data.get("active_quests", [])
	main_quest_index = data.get("main_quest_index", 0)
	_gather_progress = data.get("gather_progress", {})
	if daily_quests.is_empty():
		refresh_daily_quests()
