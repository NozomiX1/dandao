extends Node

var active_event: Dictionary = {}
var pending_event: Dictionary = {}
var days_since_event: int = 0

const EVENT_CHANCE := 0.4
const GUARANTEE_DAYS := 3

const ELEMENT_NAMES := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
const ELEMENTS := ["wood", "fire", "water", "earth", "metal"]

func roll_next_event() -> void:
	var should_trigger := randf() < EVENT_CHANCE or days_since_event >= GUARANTEE_DAYS
	if not should_trigger:
		days_since_event += 1
		pending_event = {}
		return

	days_since_event = 0
	var event_types := ["lingqi_tide", "sanxiu_visit", "yaoen"]
	var picked: String = event_types[randi() % event_types.size()]

	match picked:
		"lingqi_tide":
			var element: String = ELEMENTS[randi() % ELEMENTS.size()]
			pending_event = {
				"type": "lingqi_tide",
				"element": element,
			}
		"sanxiu_visit":
			var recipe_id := _random_unlocked_recipe()
			if recipe_id == "":
				pending_event = {}
				days_since_event += 1
				return
			pending_event = {
				"type": "sanxiu_visit",
				"recipe_id": recipe_id,
			}
		"yaoen":
			pending_event = {
				"type": "yaoen",
				"count": randi_range(1, 2),
			}

func _random_unlocked_recipe() -> String:
	var recipes: Array = AlchemyManager.unlocked_recipes
	if recipes.is_empty():
		return ""
	return recipes[randi() % recipes.size()]

func activate_pending() -> void:
	active_event = pending_event.duplicate(true)
	pending_event = {}
	if active_event.get("type", "") == "yaoen":
		_apply_yaoen()

func _apply_yaoen() -> void:
	var planted_positions: Array = []
	for pos in FarmManager.tiles:
		var tile: Dictionary = FarmManager.tiles[pos]
		if tile["state"] == FarmManager.TileState.PLANTED:
			planted_positions.append(pos)
	if planted_positions.is_empty():
		return
	planted_positions.shuffle()
	var count: int = int(active_event.get("count", 1))
	for i in range(mini(count, planted_positions.size())):
		var pos: Vector2i = planted_positions[i]
		FarmManager.tiles[pos]["state"] = FarmManager.TileState.TILLED
		FarmManager.tiles[pos]["herb_id"] = ""
		FarmManager.tiles[pos]["growth_day"] = 0.0
		FarmManager.tiles[pos]["missed_days"] = 0
		FarmManager.tiles[pos]["watered_today"] = false
		FarmManager.tile_updated.emit(pos, FarmManager.tiles[pos])

func clear_active() -> void:
	active_event = {}

func get_preview_text() -> String:
	if pending_event.is_empty():
		return ""
	match pending_event.get("type", ""):
		"lingqi_tide":
			var elem_name: String = ELEMENT_NAMES.get(pending_event["element"], "")
			return "灵气潮汐（%s）— %s系灵草产量翻倍" % [elem_name, elem_name]
		"sanxiu_visit":
			var recipe := AlchemyManager.get_recipe(pending_event["recipe_id"])
			var recipe_name: String = recipe.get("name", pending_event["recipe_id"])
			return "散修来访 — %s需求大增，售价三倍" % recipe_name
		"yaoen":
			return "药瘟将至 — 部分田地作物将枯萎"
		_:
			return ""

func get_preview_color() -> Color:
	match pending_event.get("type", ""):
		"lingqi_tide":
			return Color(0.4, 1.0, 0.4)
		"sanxiu_visit":
			return Color(1.0, 0.9, 0.3)
		"yaoen":
			return Color(1.0, 0.4, 0.4)
		_:
			return Color.WHITE

func get_active_color() -> Color:
	match active_event.get("type", ""):
		"lingqi_tide":
			return Color(0.4, 1.0, 0.4)
		"sanxiu_visit":
			return Color(1.0, 0.9, 0.3)
		"yaoen":
			return Color(1.0, 0.4, 0.4)
		_:
			return Color.WHITE

func is_lingqi_tide_active(element: String) -> bool:
	return active_event.get("type", "") == "lingqi_tide" and active_event.get("element", "") == element

func is_sanxiu_visit_active(recipe_id: String) -> bool:
	return active_event.get("type", "") == "sanxiu_visit" and active_event.get("recipe_id", "") == recipe_id

func get_save_data() -> Dictionary:
	return {
		"active_event": active_event.duplicate(true),
		"pending_event": pending_event.duplicate(true),
		"days_since_event": days_since_event,
	}

func load_save_data(data: Dictionary) -> void:
	active_event = data.get("active_event", {})
	pending_event = data.get("pending_event", {})
	days_since_event = data.get("days_since_event", 0)
