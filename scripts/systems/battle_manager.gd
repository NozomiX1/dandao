extends Node

signal turn_started(is_player: bool)
signal action_resolved(text: String, color: Color)
signal battle_over(victory: bool, rewards: Dictionary)

enum State { IDLE, PLAYER_TURN, PLAYER_ACTION, ENEMY_TURN, ENEMY_ACTION, VICTORY, DEFEAT }

var state: State = State.IDLE
var beasts: Dictionary = {}

var player_hp: int = 0
var player_max_hp: int = 0
var player_sp: int = 0
var player_max_sp: int = 0
var player_atk: int = 0
var player_def: int = 0
var player_defending: bool = false
var atk_buff: int = 0
var atk_buff_turns: int = 0
var def_buff: int = 0
var def_buff_turns: int = 0
var player_atk_element: String = ""
var atk_element_turns: int = 0
var miasma_immune_turns: int = 0

var enemy_id: String = ""
var enemy_data: Dictionary = {}
var enemy_hp: int = 0
var pending_elite: bool = false

const ELEMENT_OVERCOME := {
	"wood": "earth", "earth": "water", "water": "fire", "fire": "metal", "metal": "wood"
}
const FLEE_CHANCE := 0.6

func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var file := FileAccess.open("res://data/beasts.json", FileAccess.READ)
	beasts = JSON.parse_string(file.get_as_text())

func get_beast(beast_id: String) -> Dictionary:
	return beasts.get(beast_id, {})

func start_battle(beast_id: String) -> void:
	enemy_id = beast_id
	enemy_data = beasts[beast_id].duplicate(true)
	enemy_hp = int(enemy_data["hp"])
	if pending_elite:
		pending_elite = false
		_apply_elite_boost()
	_calc_player_stats()
	# Apply miasma ATK penalty
	if SecretRealmManager.miasma_enabled:
		var penalty: float = SecretRealmManager.get_miasma_atk_penalty()
		if penalty > 0.0:
			player_atk = int(player_atk * (1.0 - penalty))
	atk_buff = 0
	atk_buff_turns = 0
	def_buff = 0
	def_buff_turns = 0
	player_atk_element = ""
	atk_element_turns = 0
	miasma_immune_turns = 0
	state = State.PLAYER_TURN
	turn_started.emit(true)

func _calc_player_stats() -> void:
	var realm: int = CultivationManager.level
	player_max_hp = 100 + realm * 20
	player_hp = player_max_hp
	player_max_sp = 50 + realm * 10
	player_sp = player_max_sp
	player_atk = 10 + realm * 3
	player_def = 5 + realm * 2
	player_defending = false

func _calc_element_multiplier(atk_element: String) -> float:
	if atk_element == "":
		return 1.0
	var enemy_element: String = enemy_data.get("element", "")
	if enemy_element == "":
		return 1.0
	if ELEMENT_OVERCOME.get(atk_element, "") == enemy_element:
		return 1.5
	if ELEMENT_OVERCOME.get(enemy_element, "") == atk_element:
		return 0.75
	return 1.0

func player_attack() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	var atk := player_atk + atk_buff
	if player_sp >= 10:
		player_sp -= 10
	else:
		atk = int((player_atk + atk_buff) * 0.5)
	var multiplier := _calc_element_multiplier(player_atk_element)
	var damage := maxi(int(atk * multiplier) - int(enemy_data["def"]), 1)
	enemy_hp -= damage
	var text := "攻击！造成 %d 伤害" % damage
	if player_sp < 10:
		text += "（灵力不足，威力减半）"
	if multiplier > 1.0:
		text += "（克制！）"
	elif multiplier < 1.0:
		text += "（被克…）"
	action_resolved.emit(text, Color(1, 0.9, 0.5))
	_check_enemy_dead()

func player_spell_attack(element: String) -> void:
	if state != State.PLAYER_TURN:
		return
	if player_sp < 15:
		return
	state = State.PLAYER_ACTION
	player_sp -= 15
	var atk := player_atk + atk_buff
	var multiplier := _calc_element_multiplier(element)
	var damage := maxi(int(atk * multiplier) - int(enemy_data["def"]), 1)
	enemy_hp -= damage
	var element_names := {"wood": "木灵术", "fire": "火焰术", "water": "水流术", "earth": "土石术", "metal": "金刃术"}
	var spell_name: String = element_names.get(element, "术法")
	var text := "%s！造成 %d 伤害" % [spell_name, damage]
	if multiplier > 1.0:
		text += "（克制！）"
	elif multiplier < 1.0:
		text += "（被克…）"
	var color := Color(0.5, 1.0, 0.5) if multiplier > 1.0 else Color(1, 0.9, 0.5)
	action_resolved.emit(text, color)
	_check_enemy_dead()

func player_defend() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	player_defending = true
	player_sp = mini(player_sp + 5, player_max_sp)
	action_resolved.emit("防御姿态！恢复5灵力", Color(0.5, 0.8, 1.0))
	_start_enemy_turn()

func player_use_elixir(item_id: String) -> void:
	if state != State.PLAYER_TURN:
		return
	if not Inventory.has_item(item_id):
		return
	state = State.PLAYER_ACTION
	Inventory.remove_item(item_id)
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var quality_str: String = parts[2]
	var is_mutant := quality_str == "mutant"
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary
	if is_mutant:
		effect = AlchemyManager.get_mutant_effect(recipe_id)
	else:
		effect = recipe.get("effect", {})
	var effect_type: String = effect.get("type", "cultivation")
	var recipe_name: String = recipe.get("name", recipe_id)
	if is_mutant:
		recipe_name += "·异"
	var quality_mult := [0.5, 0.75, 1.0, 1.5]
	var mult: float = 1.5 if is_mutant else quality_mult[clampi(int(quality_str), 0, 3)]

	match effect_type:
		"heal":
			var amount := int(int(effect.get("amount", 0)) * mult)
			player_hp = mini(player_hp + amount, player_max_hp)
			action_resolved.emit("服用%s！恢复 %d 生命" % [recipe_name, amount], Color(0.5, 1.0, 0.5))
		"atk_buff":
			atk_buff = int(int(effect.get("amount", 0)) * mult)
			atk_buff_turns = int(effect.get("turns", 3))
			var buff_element: String = effect.get("element", "")
			if buff_element != "":
				player_atk_element = buff_element
				atk_element_turns = atk_buff_turns
				var elem_names := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
				var elem_name: String = elem_names.get(buff_element, "")
				action_resolved.emit("服用%s！攻击力 +%d，附带%s属性（%d回合）" % [recipe_name, atk_buff, elem_name, atk_buff_turns], Color(1.0, 0.8, 0.3))
			else:
				action_resolved.emit("服用%s！攻击力 +%d（%d回合）" % [recipe_name, atk_buff, atk_buff_turns], Color(1.0, 0.8, 0.3))
		"def_buff":
			def_buff = int(int(effect.get("amount", 0)) * mult)
			def_buff_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！防御力 +%d（%d回合）" % [recipe_name, def_buff, def_buff_turns], Color(0.3, 0.8, 1.0))
		"atk_element_buff":
			player_atk_element = effect.get("element", "")
			atk_element_turns = int(effect.get("turns", 3))
			var elem_names := {"wood": "木", "fire": "火", "water": "水", "earth": "土", "metal": "金"}
			var elem_name: String = elem_names.get(player_atk_element, "")
			action_resolved.emit("服用%s！攻击附带%s属性（%d回合）" % [recipe_name, elem_name, atk_element_turns], Color(0.9, 0.7, 1.0))
		"clear_miasma":
			var amount := int(int(effect.get("amount", 20)) * mult)
			SecretRealmManager.reduce_miasma(amount)
			action_resolved.emit("服用%s！瘴气值 -%d" % [recipe_name, amount], Color(0.5, 1.0, 0.8))
		"miasma_immunity":
			miasma_immune_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！免疫瘴气伤害（%d回合）" % [recipe_name, miasma_immune_turns], Color(0.5, 1.0, 0.8))
		"heal_and_atk":
			var heal := int(int(effect.get("heal", 0)) * mult)
			player_hp = mini(player_hp + heal, player_max_hp)
			atk_buff = int(int(effect.get("atk_amount", 0)) * mult)
			atk_buff_turns = int(effect.get("turns", 3))
			action_resolved.emit("服用%s！恢复 %d 生命，攻击力 +%d（%d回合）" % [recipe_name, heal, atk_buff, atk_buff_turns], Color(1.0, 0.8, 0.3))
		_:
			# cultivation elixirs used in battle -> heal based on base_exp
			var base_exp: int = int(effect.get("base_exp", 0))
			var heal := int(base_exp * mult)
			player_hp = mini(player_hp + heal, player_max_hp)
			action_resolved.emit("服用%s！恢复 %d 生命" % [recipe_name, heal], Color(0.5, 1.0, 0.5))
	_start_enemy_turn()

func player_flee() -> void:
	if state != State.PLAYER_TURN:
		return
	state = State.PLAYER_ACTION
	if randf() < FLEE_CHANCE:
		action_resolved.emit("逃跑成功！", Color(0.8, 0.8, 0.8))
		state = State.IDLE
		battle_over.emit(false, {})
		EventBus.battle_ended.emit(false)
	else:
		action_resolved.emit("逃跑失败！", Color(1.0, 0.5, 0.5))
		_start_enemy_turn()

func _check_enemy_dead() -> void:
	if enemy_hp <= 0:
		enemy_hp = 0
		state = State.VICTORY
		var rewards := _calc_rewards()
		_grant_rewards(rewards)
		EventBus.beast_defeated.emit(enemy_id)
		battle_over.emit(true, rewards)
		EventBus.battle_ended.emit(true)
	else:
		_start_enemy_turn()

func _start_enemy_turn() -> void:
	state = State.ENEMY_TURN
	turn_started.emit(false)

func enemy_act() -> void:
	if state != State.ENEMY_TURN:
		return
	state = State.ENEMY_ACTION
	var enemy_atk: int = int(enemy_data["atk"])
	var damage := maxi(enemy_atk - (player_def + def_buff), 1)
	if player_defending:
		damage = int(damage * 0.5)
		player_defending = false
	player_hp -= damage
	var beast_name: String = enemy_data.get("name", enemy_id)
	action_resolved.emit("%s 攻击！受到 %d 伤害" % [beast_name, damage], Color(1.0, 0.4, 0.4))
	_tick_buffs()
	# Miasma HP tick
	if SecretRealmManager.miasma_enabled and miasma_immune_turns <= 0:
		var tick_percent: float = SecretRealmManager.get_miasma_hp_tick_percent()
		if tick_percent > 0.0:
			var miasma_dmg := maxi(int(player_max_hp * tick_percent), 1)
			player_hp -= miasma_dmg
			action_resolved.emit("瘴气侵蚀！受到 %d 伤害" % miasma_dmg, Color(0.6, 0.2, 0.8))
	if player_hp <= 0:
		player_hp = 0
		state = State.DEFEAT
		battle_over.emit(false, {})
		EventBus.battle_ended.emit(false)
	else:
		state = State.PLAYER_TURN
		turn_started.emit(true)

func _tick_buffs() -> void:
	if atk_buff_turns > 0:
		atk_buff_turns -= 1
		if atk_buff_turns <= 0:
			atk_buff = 0
			action_resolved.emit("攻击增幅消退", Color(0.6, 0.6, 0.6))
	if def_buff_turns > 0:
		def_buff_turns -= 1
		if def_buff_turns <= 0:
			def_buff = 0
			action_resolved.emit("防御增幅消退", Color(0.6, 0.6, 0.6))
	if atk_element_turns > 0:
		atk_element_turns -= 1
		if atk_element_turns <= 0:
			player_atk_element = ""
			action_resolved.emit("属性附魔消退", Color(0.6, 0.6, 0.6))
	if miasma_immune_turns > 0:
		miasma_immune_turns -= 1
		if miasma_immune_turns <= 0:
			action_resolved.emit("抗瘴效果消退", Color(0.6, 0.6, 0.6))

func _calc_rewards() -> Dictionary:
	var rewards := {"items": [], "stones": 0, "exp": 0}
	rewards["exp"] = int(enemy_data.get("exp", 0))
	rewards["stones"] = randi_range(int(enemy_data.get("stones_min", 0)), int(enemy_data.get("stones_max", 0)))
	var drops: Array = enemy_data.get("drops", [])
	for drop in drops:
		if randf() <= float(drop.get("chance", 0)):
			var count := randi_range(int(drop.get("count_min", 1)), int(drop.get("count_max", 1)))
			rewards["items"].append({"item": drop["item"], "count": count})
	return rewards

func _grant_rewards(rewards: Dictionary) -> void:
	Inventory.add_gold(int(rewards["stones"]))
	CultivationManager.add_exp(int(rewards["exp"]))
	for drop in rewards["items"]:
		var item_id: String = drop["item"]
		var count: int = drop["count"]
		if SecretRealmManager.realm_active:
			SecretRealmManager.add_loot(item_id, count)
		else:
			if item_id.begins_with("seed_"):
				Inventory.add_item(item_id, count)
				Hotbar.add_to_hotbar(item_id)
			else:
				Inventory.add_item(item_id, count)
				if ItemDB.is_beast_material(item_id):
					var unlocked := AlchemyManager.check_material_unlocks(item_id)
					for rid in unlocked:
						var recipe := AlchemyManager.get_recipe(rid)
						action_resolved.emit("领悟新丹方：%s！" % recipe.get("name", rid), Color(1.0, 0.9, 0.3))

func _apply_elite_boost() -> void:
	# Called after battle starts for elite encounters
	enemy_hp = int(ceil(enemy_hp * 1.5))
	enemy_data["hp"] = enemy_hp
	enemy_data["atk"] = int(ceil(float(enemy_data["atk"]) * 1.5))
	# Double drop counts for elite
	if enemy_data.has("drops"):
		for drop in enemy_data["drops"]:
			drop["count_min"] = int(drop.get("count_min", 1)) * 2
			drop["count_max"] = int(drop.get("count_max", 1)) * 2

func apply_defeat_penalty() -> void:
	var total := WildernessManager.collected_today.size()
	var to_remove := int(ceil(total * 0.5))
	var shuffled := WildernessManager.collected_today.duplicate()
	shuffled.shuffle()
	for i in range(mini(to_remove, shuffled.size())):
		pass
	WildernessManager.collected_today.resize(total - to_remove)
