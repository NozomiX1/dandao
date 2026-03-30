extends Node

var affinities: Dictionary = {}
var gift_given_today: Dictionary = {}
var teaching_given_today: bool = false

const NPC_IDS := ["fang_lao", "yao_po", "elder", "quest_board"]
const NPC_NAMES := {
	"fang_lao": "方老",
	"yao_po": "药婆",
	"elder": "无名道人",
	"quest_board": "悬赏榜",
}
const TIER_THRESHOLDS := [0, 30, 70]
const TIER_NAMES := ["陌生", "熟悉", "信赖"]
const TIER_DISCOUNTS := [0.0, 0.1, 0.2]

func _ready() -> void:
	TimeManager.day_changed.connect(_on_day_changed)

func _on_day_changed(_day: int) -> void:
	gift_given_today.clear()
	teaching_given_today = false

func add_affinity(npc_id: String, amount: int) -> void:
	var current: int = affinities.get(npc_id, 0)
	affinities[npc_id] = clampi(current + amount, 0, 100)

func get_affinity(npc_id: String) -> int:
	return affinities.get(npc_id, 0)

func get_tier(npc_id: String) -> int:
	var val: int = get_affinity(npc_id)
	if val >= TIER_THRESHOLDS[2]:
		return 2
	elif val >= TIER_THRESHOLDS[1]:
		return 1
	return 0

func get_tier_name(npc_id: String) -> String:
	return TIER_NAMES[get_tier(npc_id)]

func get_discount(npc_id: String) -> float:
	return TIER_DISCOUNTS[get_tier(npc_id)]

func can_gift(npc_id: String) -> bool:
	return not gift_given_today.get(npc_id, false)

func get_gift_value(item_id: String) -> int:
	if item_id.begins_with("elixir:"):
		var parts: PackedStringArray = item_id.split(":")
		var quality := int(parts[2])
		return 8 if quality >= 2 else 5
	elif ":" in item_id:
		var parts: PackedStringArray = item_id.split(":")
		var quality := int(parts[1])
		return 5 if quality >= 2 else 3
	return 3

func give_gift(npc_id: String, item_id: String) -> int:
	if not can_gift(npc_id):
		return 0
	if not Inventory.remove_item(item_id):
		return 0
	var value := get_gift_value(item_id)
	add_affinity(npc_id, value)
	gift_given_today[npc_id] = true
	return value

func apply_discount(base_price: int, npc_id: String) -> int:
	var discount := get_discount(npc_id)
	return int(base_price * (1.0 - discount))

func get_save_data() -> Dictionary:
	return {
		"affinities": affinities.duplicate(),
		"gift_given_today": gift_given_today.duplicate(),
		"teaching_given_today": teaching_given_today,
	}

func load_save_data(data: Dictionary) -> void:
	affinities = data.get("affinities", {})
	gift_given_today = data.get("gift_given_today", {})
	teaching_given_today = data.get("teaching_given_today", false)
