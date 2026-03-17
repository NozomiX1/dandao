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

func _update_tile_highlight() -> void:
	var face_pos := position + facing * TILE_SIZE
	tile_highlight.global_position = Vector2(
		snappedi(int(face_pos.x), TILE_SIZE),
		snappedi(int(face_pos.y), TILE_SIZE)
	)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_try_interact()

func _try_interact() -> void:
	raycast.force_raycast_update()
	if raycast.is_colliding():
		var collider := raycast.get_collider()
		if collider.has_method("interact"):
			collider.interact()
