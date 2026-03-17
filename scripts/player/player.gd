extends CharacterBody2D

const SPEED: float = 80.0
const TILE_SIZE: int = 16

@onready var sprite: Sprite2D = $Sprite2D
@onready var raycast: RayCast2D = $InteractionRaycast
@onready var tile_highlight: Sprite2D = $TileHighlight

var facing: Vector2 = Vector2.DOWN

func _ready() -> void:
	add_to_group("player")
	var save_data := SaveManager.load_game()
	var player_data: Dictionary = save_data.get("player", {})
	if player_data.has("x"):
		position = Vector2(player_data["x"], player_data["y"])

func _physics_process(_delta: float) -> void:
	var input := Vector2.ZERO
	input.x = Input.get_axis("move_left", "move_right")
	input.y = Input.get_axis("move_up", "move_down")

	if input != Vector2.ZERO:
		input = input.normalized()
		_update_facing(input)
		velocity = input * SPEED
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
	tile_highlight.global_position = Vector2(tile.x * TILE_SIZE + TILE_SIZE / 2, tile.y * TILE_SIZE + TILE_SIZE / 2)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_use_hotbar_item()

func _use_hotbar_item() -> void:
	var item_id := Hotbar.get_selected_item()
	var tile := get_faced_tile()

	match item_id:
		"hoe":
			if FarmManager.till(tile):
				EventBus.action_performed.emit("till", tile)
		"watering_can":
			if FarmManager.water(tile):
				EventBus.action_performed.emit("water", tile)
		_:
			if ItemDB.is_seed(item_id):
				var herb_id := ItemDB.get_herb_id_from_seed(item_id)
				if FarmManager.plant(tile, herb_id):
					EventBus.action_performed.emit("plant", tile)
			elif item_id == "":
				var result := FarmManager.harvest(tile)
				if not result.is_empty():
					EventBus.action_performed.emit("harvest", tile)
			else:
				raycast.force_raycast_update()
				if raycast.is_colliding():
					var collider := raycast.get_collider()
					if collider.has_method("interact"):
						collider.interact()
