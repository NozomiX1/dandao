extends CharacterBody2D

const SPEED: float = 80.0
const TILE_SIZE: int = 16
const ACTION_COLORS := {
	"till": Color(0.8, 0.6, 0.3),
	"water": Color(0.4, 0.7, 1.0),
	"plant": Color(0.5, 0.9, 0.4),
	"harvest": Color(1.0, 0.9, 0.3),
}
const FAIL_COLOR := Color(1.0, 0.4, 0.4)
const HIGHLIGHT_VALID := Color(1, 1, 1, 0.35)
const HIGHLIGHT_ACTION := Color(0.4, 1.0, 0.4, 0.4)
const HIGHLIGHT_INVALID := Color(1.0, 0.3, 0.3, 0.25)
const HIGHLIGHT_NEUTRAL := Color(1, 1, 1, 0.15)

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $InteractionRaycast
@onready var tile_highlight: Sprite2D = $TileHighlight

var facing: Vector2 = Vector2.DOWN
var _current_zone: String = ""

func _ready() -> void:
	add_to_group("player")
	EventBus.zone_entered.connect(func(z: String): _current_zone = z)
	EventBus.zone_exited.connect(func(z: String):
		if _current_zone == z: _current_zone = "")
	var save_data := SaveManager.load_game()
	var player_data: Dictionary = save_data.get("player", {})
	if player_data.has("x"):
		position = Vector2(player_data["x"], player_data["y"])
	TimeManager.season_changed.connect(_on_season_changed)

func _physics_process(_delta: float) -> void:
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_up", "move_down")

	if input != Vector2.ZERO:
		input = input.normalized()
		_update_facing(input)
		velocity = input * SPEED * CultivationManager.get_speed_multiplier()
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	_update_tile_highlight()

func _update_facing(input: Vector2) -> void:
	if abs(input.x) > abs(input.y):
		facing = Vector2.RIGHT if input.x > 0 else Vector2.LEFT
	else:
		facing = Vector2.DOWN if input.y > 0 else Vector2.UP
	raycast.target_position = facing * TILE_SIZE

func get_faced_tile() -> Vector2i:
	var face_pos := position + facing * TILE_SIZE
	return Vector2i(
		int(floor(face_pos.x / TILE_SIZE)),
		int(floor(face_pos.y / TILE_SIZE))
	)

func _update_tile_highlight() -> void:
	var tile := get_faced_tile()
	@warning_ignore("integer_division")
	tile_highlight.global_position = Vector2(tile.x * TILE_SIZE + TILE_SIZE / 2, tile.y * TILE_SIZE + TILE_SIZE / 2)
	tile_highlight.modulate = _get_highlight_color(tile)

func _get_highlight_color(tile: Vector2i) -> Color:
	var item_id := Hotbar.get_selected_item()
	var state := FarmManager.get_tile_state(tile)
	match item_id:
		"hoe":
			if FarmManager.is_farmable(tile) and state == FarmManager.TileState.NONE:
				return HIGHLIGHT_ACTION
			return HIGHLIGHT_INVALID
		"watering_can":
			if (state == FarmManager.TileState.PLANTED or state == FarmManager.TileState.MATURE):
				var tile_data := FarmManager.get_tile(tile)
				if not tile_data.get("watered_today", false):
					return HIGHLIGHT_ACTION
			return HIGHLIGHT_INVALID
		"":
			if state == FarmManager.TileState.MATURE:
				return HIGHLIGHT_ACTION
			return HIGHLIGHT_NEUTRAL
		_:
			if ItemDB.is_seed(item_id):
				if state == FarmManager.TileState.TILLED:
					return HIGHLIGHT_ACTION
				return HIGHLIGHT_INVALID
			return HIGHLIGHT_NEUTRAL

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_use_hotbar_item()

func _use_hotbar_item() -> void:
	var item_id := Hotbar.get_selected_item()
	var tile := get_faced_tile()

	# Zone-specific interactions (empty hand)
	if item_id == "":
		if _current_zone.begins_with("采集:"):
			_collect_nearby_gatherable()
			return
		if _current_zone.begins_with("灵兽:"):
			_engage_nearby_beast()
			return
		if _current_zone == "秘境:撤退":
			_retreat_from_realm()
			return
		if _current_zone.begins_with("秘境:"):
			_enter_realm()
			return
		match _current_zone:
			"丹房":
				EventBus.alchemy_requested.emit()
				return
			"药铺":
				EventBus.shop_manage_requested.emit()
				return
			"卧房":
				EventBus.meditate_requested.emit()
				return
			"方老":
				EventBus.recipe_shop_requested.emit()
				return
			"悬赏榜":
				EventBus.quest_board_requested.emit()
				return
			"无名道人":
				EventBus.elder_requested.emit()
				return
			"药婆":
				EventBus.material_shop_requested.emit()
				return

	@warning_ignore("integer_division")
	var tile_world := Vector2(tile.x * TILE_SIZE + TILE_SIZE / 2, tile.y * TILE_SIZE)
	match item_id:
		"hoe":
			if FarmManager.till(tile):
				EventBus.action_performed.emit("till", tile)
				EventBus.show_floating_text.emit("耕地", tile_world, ACTION_COLORS["till"])
			else:
				_show_till_fail(tile, tile_world)
		"watering_can":
			if FarmManager.water(tile):
				EventBus.action_performed.emit("water", tile)
				EventBus.show_floating_text.emit("浇水", tile_world, ACTION_COLORS["water"])
			else:
				_show_water_fail(tile, tile_world)
		_:
			if ItemDB.is_seed(item_id):
				var herb_id := ItemDB.get_herb_id_from_seed(item_id)
				var result := FarmManager.plant(tile, herb_id)
				if result == FarmManager.PlantResult.OK:
					EventBus.action_performed.emit("plant", tile)
					var herb := ItemDB.get_herb(herb_id)
					EventBus.show_floating_text.emit("播种 " + herb.get("name", ""), tile_world, ACTION_COLORS["plant"])
				else:
					_show_plant_fail(tile, tile_world, item_id, result)
			elif ItemDB.is_elixir(item_id):
				_consume_elixir(item_id, tile_world)
			elif item_id == "":
				var result := FarmManager.harvest(tile)
				if not result.is_empty():
					EventBus.action_performed.emit("harvest", tile)
					var herb := ItemDB.get_herb(result.get("herb_id", ""))
					var qname := ItemDB.get_quality_name(result.get("quality", 0))
					EventBus.show_floating_text.emit("收获 %s(%s)" % [herb.get("name", ""), qname], tile_world, ACTION_COLORS["harvest"])
			else:
				raycast.force_raycast_update()
				if raycast.is_colliding():
					var collider := raycast.get_collider()
					if collider.has_method("interact"):
						collider.interact()

func _show_till_fail(tile: Vector2i, tile_world: Vector2) -> void:
	if not FarmManager.is_farmable(tile):
		EventBus.show_floating_text.emit("不能耕这里", tile_world, FAIL_COLOR)
	else:
		var state := FarmManager.get_tile_state(tile)
		if state == FarmManager.TileState.TILLED:
			EventBus.show_floating_text.emit("已经耕过了", tile_world, FAIL_COLOR)
		elif state == FarmManager.TileState.PLANTED or state == FarmManager.TileState.MATURE:
			EventBus.show_floating_text.emit("已有作物", tile_world, FAIL_COLOR)
		elif state == FarmManager.TileState.NONE:
			EventBus.show_floating_text.emit("需要更高境界才能开垦", tile_world, FAIL_COLOR)

func _show_water_fail(tile: Vector2i, tile_world: Vector2) -> void:
	var state := FarmManager.get_tile_state(tile)
	if state == FarmManager.TileState.NONE or state == FarmManager.TileState.TILLED:
		EventBus.show_floating_text.emit("没有作物", tile_world, FAIL_COLOR)
	else:
		var tile_data := FarmManager.get_tile(tile)
		if tile_data.get("watered_today", false):
			EventBus.show_floating_text.emit("今天浇过了", tile_world, FAIL_COLOR)

func _show_plant_fail(_tile: Vector2i, tile_world: Vector2, _item_id: String, result: int) -> void:
	match result:
		FarmManager.PlantResult.WRONG_STATE:
			EventBus.show_floating_text.emit("需要先耕地", tile_world, FAIL_COLOR)
		FarmManager.PlantResult.OFF_SEASON:
			EventBus.show_floating_text.emit("非当季无法播种", tile_world, FAIL_COLOR)
		FarmManager.PlantResult.NO_SEED:
			EventBus.show_floating_text.emit("种子不足", tile_world, FAIL_COLOR)

func _on_season_changed(season: String) -> void:
	var season_names := {"spring": "春", "summer": "夏", "autumn": "秋", "winter": "冬"}
	var season_colors := {
		"spring": Color(0.54, 0.76, 0.29),
		"summer": Color(1.0, 0.34, 0.13),
		"autumn": Color(1.0, 0.6, 0.0),
		"winter": Color(0.26, 0.65, 0.96)
	}
	var season_label: String = season_names.get(season, "")
	var color: Color = season_colors.get(season, Color.WHITE)
	EventBus.show_floating_text.emit("— %s —" % season_label, position - Vector2(0, 24), color)

func _collect_nearby_gatherable() -> void:
	var gatherables := get_tree().get_nodes_in_group("gatherable")
	for g in gatherables:
		if g.has_method("interact") and position.distance_to(g.position) < 20.0:
			g.interact()
			return

func _engage_nearby_beast() -> void:
	var beasts := get_tree().get_nodes_in_group("beast")
	for b in beasts:
		if b.has_method("interact") and position.distance_to(b.position) < 24.0:
			b.interact()
			return

func _retreat_from_realm() -> void:
	if SecretRealmManager.realm_active:
		SecretRealmManager.retreat()
		GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _enter_realm() -> void:
	if TimeManager.hour >= TimeManager.DAY_END_HOUR - 3:
		EventBus.show_floating_text.emit("时间不够了", position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
		return
	if _current_zone == "秘境:毒瘴林":
		if CultivationManager.level < 2:
			EventBus.show_floating_text.emit("瘴气太浓，修为不足以抵御", position - Vector2(0, 16), Color(1.0, 0.4, 0.4))
			return
		SecretRealmManager.pending_realm = "duzhanglin"
	else:
		SecretRealmManager.pending_realm = "lingquan"
	GameManager.call_deferred("change_scene", "res://scenes/maps/secret_realm.tscn", "default_spawn")

func _consume_elixir(item_id: String, tile_world: Vector2) -> void:
	if not Inventory.remove_item(item_id):
		return
	var parts: PackedStringArray = item_id.split(":")
	var recipe_id: String = parts[1]
	var recipe := AlchemyManager.get_recipe(recipe_id)
	var effect: Dictionary = recipe.get("effect", {})
	if effect.get("type", "") == "cultivation":
		var base_exp: int = effect.get("base_exp", 0)
		var quality_str: String = parts[2]
		var is_mutant := quality_str == "mutant"
		if is_mutant:
			var meffect: Dictionary = recipe.get("mutant_effect", effect)
			base_exp = meffect.get("base_exp", base_exp)
		var multipliers := [0.5, 0.75, 1.0, 1.5]
		var mult: float = 1.5 if is_mutant else multipliers[clampi(int(quality_str), 0, 3)]
		var gained := int(base_exp * mult)
		CultivationManager.add_exp(gained)
		var recipe_name: String = recipe.get("name", recipe_id)
		if is_mutant:
			recipe_name += "·异"
		EventBus.show_floating_text.emit("+%d修为 (%s)" % [gained, recipe_name], tile_world, Color(0.7, 0.5, 1.0))
	elif effect.get("type", "") == "clear_miasma":
		if not SecretRealmManager.miasma_enabled:
			EventBus.show_floating_text.emit("此处无瘴气", tile_world, Color(1.0, 0.4, 0.4))
			Inventory.add_item(item_id)
			return
		var quality_str: String = parts[2]
		var is_mutant := quality_str == "mutant"
		var eff: Dictionary = recipe.get("mutant_effect", effect) if is_mutant else effect
		var multipliers := [0.5, 0.75, 1.0, 1.5]
		var mult: float = 1.5 if is_mutant else multipliers[clampi(int(quality_str), 0, 3)]
		var amount := int(int(eff.get("amount", 20)) * mult)
		SecretRealmManager.reduce_miasma(amount)
		var recipe_name: String = recipe.get("name", recipe_id)
		if is_mutant:
			recipe_name += "·异"
		EventBus.show_floating_text.emit("%s 瘴气 -%d" % [recipe_name, amount], tile_world, Color(0.5, 1.0, 0.8))
