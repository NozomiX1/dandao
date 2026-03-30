extends Node

var reputation: int = 20
var today_demands: Array = []
var preview_demands: Array = []

var _demands_data: Array = []
var _events_data: Array = []

const CUSTOMER_TYPE_NORMAL := "normal"
const CUSTOMER_TYPE_RICH := "rich"

const QUALITY_PRICE_MULT := [0.7, 1.0, 1.3, 1.6]
const QUALITY_REP_BONUS := [-1, 0, 1, 2]

func _ready() -> void:
	_load_data()
	TimeManager.day_changed.connect(_on_day_changed)
	if today_demands.is_empty():
		roll_today_demands()

func _load_data() -> void:
	var demands_file := FileAccess.open("res://data/shop_demands.json", FileAccess.READ)
	_demands_data = JSON.parse_string(demands_file.get_as_text())
	var events_file := FileAccess.open("res://data/shop_events.json", FileAccess.READ)
	_events_data = JSON.parse_string(events_file.get_as_text())

func _on_day_changed(_day: int) -> void:
	reputation = maxi(reputation - 1, 0)

func roll_today_demands() -> void:
	today_demands.clear()
	var count := randi_range(1, 2)
	var pool: Array = _events_data.duplicate()
	pool.shuffle()
	for i in range(mini(count, pool.size())):
		today_demands.append(pool[i]["id"])

func roll_preview_demands() -> void:
	preview_demands.clear()
	var count := randi_range(1, 2)
	var pool: Array = _events_data.duplicate()
	pool.shuffle()
	for i in range(mini(count, pool.size())):
		preview_demands.append(pool[i]["id"])

func get_preview_descriptions() -> Array:
	var descs: Array = []
	for event_id in preview_demands:
		for event in _events_data:
			if event["id"] == event_id:
				descs.append(event["description"])
	return descs

func activate_preview_demands() -> void:
	today_demands = preview_demands.duplicate()
	preview_demands.clear()

func get_boosted_categories() -> Array:
	var categories: Array = []
	for event_id in today_demands:
		for event in _events_data:
			if event["id"] == event_id:
				for cat in event["boosted_categories"]:
					if cat not in categories:
						categories.append(cat)
	return categories

func get_demand_descriptions() -> Array:
	var descs: Array = []
	for event_id in today_demands:
		for event in _events_data:
			if event["id"] == event_id:
				descs.append(event["description"])
	return descs

func can_open_shop() -> bool:
	return TimeManager.hour < 19

func generate_customers() -> Array:
	var count: int
	var rich_chance: float
	if reputation <= 30:
		count = randi_range(2, 3)
		rich_chance = 0.0
	elif reputation <= 60:
		count = randi_range(3, 4)
		rich_chance = 0.2
	else:
		count = randi_range(4, 5)
		rich_chance = 0.4

	if RandomEventManager.active_event.get("type", "") == "sanxiu_visit":
		count += 2

	var boosted := get_boosted_categories()
	var customers: Array = []

	if RandomEventManager.active_event.get("type", "") == "sanxiu_visit":
		var sanxiu := _make_customer(CUSTOMER_TYPE_RICH, boosted)
		sanxiu["name"] = "散修"
		customers.append(sanxiu)

	while customers.size() < count:
		var ctype: String = CUSTOMER_TYPE_RICH if randf() < rich_chance else CUSTOMER_TYPE_NORMAL
		customers.append(_make_customer(ctype, boosted))
	return customers

func _make_customer(ctype: String, boosted: Array) -> Dictionary:
	var symptom := _pick_symptom(boosted)
	var names_normal := ["村民", "农夫", "樵夫", "旅人", "药童"]
	var names_rich := ["商人", "门派弟子", "富家少爷", "江湖侠客"]
	var name_pool: Array = names_rich if ctype == CUSTOMER_TYPE_RICH else names_normal
	return {
		"name": name_pool[randi() % name_pool.size()],
		"type": ctype,
		"symptom_id": symptom["id"],
		"symptom_desc": symptom["description"],
		"perfect_match": symptom["perfect_match"],
		"related_match": symptom["related_match"],
		"category": symptom["category"],
	}

func _pick_symptom(boosted: Array) -> Dictionary:
	var weighted: Array = []
	for s in _demands_data:
		var w: int = 3 if s["category"] in boosted else 1
		for i in range(w):
			weighted.append(s)
	return weighted[randi() % weighted.size()]

func judge_match(customer: Dictionary, recipe_id: String, quality: int) -> Dictionary:
	var perfect: Array = customer["perfect_match"]
	var related: Array = customer["related_match"]
	var boosted := get_boosted_categories()
	var is_boosted: bool = customer["category"] in boosted
	var customer_mult: float = 1.5 if customer["type"] == CUSTOMER_TYPE_RICH else 1.0

	var base_price: int = ItemDB.get_elixir_sale_price(recipe_id, 2)

	if recipe_id in perfect:
		var demand_bonus: float = 1.5 if is_boosted else 1.0
		var quality_mult: float = QUALITY_PRICE_MULT[clampi(quality, 0, 3)]
		var price := int(base_price * customer_mult * demand_bonus * quality_mult)
		var rep: int = 3 + QUALITY_REP_BONUS[clampi(quality, 0, 3)]
		return {"tier": "perfect", "price": price, "rep_change": rep}
	elif recipe_id in related:
		var quality_mult: float = QUALITY_PRICE_MULT[clampi(quality, 0, 3)]
		var price := int(base_price * 0.6 * customer_mult * quality_mult)
		var rep: int = 1 + QUALITY_REP_BONUS[clampi(quality, 0, 3)]
		return {"tier": "related", "price": price, "rep_change": rep}
	else:
		return {"tier": "mismatch", "price": 0, "rep_change": -2}

func apply_result(result: Dictionary) -> void:
	if result["price"] > 0:
		Inventory.add_gold(result["price"])
	reputation = clampi(reputation + result["rep_change"], 0, 100)

func advance_shop_time() -> void:
	TimeManager.hour = mini(TimeManager.hour + 3, TimeManager.DAY_END_HOUR)
	TimeManager.minute = 0
	TimeManager.time_changed.emit(TimeManager.hour, TimeManager.minute)

func get_save_data() -> Dictionary:
	return {
		"reputation": reputation,
		"today_demands": today_demands.duplicate(),
		"preview_demands": preview_demands.duplicate(),
	}

func load_save_data(data: Dictionary) -> void:
	reputation = data.get("reputation", 20)
	today_demands = data.get("today_demands", [])
	preview_demands = data.get("preview_demands", [])
