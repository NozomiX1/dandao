extends CanvasLayer

const MINIMAP_W: int = 120
const MINIMAP_H: int = 80
const MARGIN: int = 8

const COLOR_PLAYER := Color.WHITE
const COLOR_EXIT := Color(1.0, 0.84, 0.0)       # #FFD700
const COLOR_NPC := Color(0.0, 1.0, 0.5)          # #00FF7F
const COLOR_ZONE := Color(0.0, 0.81, 0.82)       # #00CED1
const COLOR_REALM := Color(0.72, 0.33, 0.83)     # #BA55D3

var _viewport: SubViewport
var _camera: Camera2D
var _overlay: Control
var _panel: PanelContainer

var _map_origin := Vector2.ZERO
var _map_size := Vector2(640, 360)
var _markers: Array[Dictionary] = []
var _visible_pref: bool = true

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	call_deferred("_setup_after_scene_ready")

func _setup_after_scene_ready() -> void:
	_viewport.world_2d = get_tree().root.world_2d
	_find_bounds()
	_configure_camera()
	_collect_markers()

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.anchors_preset = Control.PRESET_TOP_RIGHT
	margin.anchor_left = 1.0
	margin.anchor_right = 1.0
	margin.anchor_top = 0.0
	margin.anchor_bottom = 0.0
	margin.offset_left = -(MINIMAP_W + MARGIN * 2)
	margin.offset_top = 0
	margin.offset_right = 0
	margin.offset_bottom = MINIMAP_H + MARGIN * 2
	margin.add_theme_constant_override("margin_top", MARGIN)
	margin.add_theme_constant_override("margin_right", MARGIN)
	margin.add_theme_constant_override("margin_bottom", MARGIN)
	margin.add_theme_constant_override("margin_left", MARGIN)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(MINIMAP_W, MINIMAP_H)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.border_color = Color(0.3, 0.3, 0.3, 1.0)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.content_margin_left = 0
	style.content_margin_right = 0
	_panel.add_theme_stylebox_override("panel", style)
	margin.add_child(_panel)

	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(MINIMAP_W, MINIMAP_H)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(container)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(MINIMAP_W, MINIMAP_H)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	container.add_child(_viewport)

	_camera = Camera2D.new()
	_camera.enabled = true
	_viewport.add_child(_camera)

	_overlay = Control.new()
	_overlay.custom_minimum_size = Vector2(MINIMAP_W, MINIMAP_H)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_on_overlay_draw)
	_panel.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _find_bounds() -> void:
	var tl_node := get_tree().get_first_node_in_group("minimap_topleft")
	var br_node := get_tree().get_first_node_in_group("minimap_bottomright")
	if tl_node and br_node:
		var size: Vector2 = br_node.global_position - tl_node.global_position
		if size.x > 0 and size.y > 0:
			_map_origin = tl_node.global_position
			_map_size = size

func _configure_camera() -> void:
	_camera.position = _map_origin + _map_size / 2.0
	var zoom_x: float = float(MINIMAP_W) / _map_size.x
	var zoom_y: float = float(MINIMAP_H) / _map_size.y
	var z: float = minf(zoom_x, zoom_y)
	_camera.zoom = Vector2(z, z)

func _collect_markers() -> void:
	_markers.clear()
	for node in get_tree().get_nodes_in_group("map_exit"):
		_markers.append({"node": node, "type": "exit"})
	for node in get_tree().get_nodes_in_group("npc_zone"):
		_markers.append({"node": node, "type": "npc"})
	for node in get_tree().get_nodes_in_group("homestead_zone"):
		_markers.append({"node": node, "type": "zone"})
	for node in get_tree().get_nodes_in_group("realm_entrance"):
		_markers.append({"node": node, "type": "realm"})

func _world_to_minimap(world_pos: Vector2) -> Vector2:
	var rel: Vector2 = world_pos - _map_origin
	return Vector2(
		rel.x / _map_size.x * MINIMAP_W,
		rel.y / _map_size.y * MINIMAP_H
	)

func _process(_delta: float) -> void:
	if not _visible_pref:
		return
	var should_hide: bool = get_tree().paused
	_panel.visible = not should_hide
	if not should_hide:
		_overlay.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("minimap"):
		_visible_pref = not _visible_pref
		_panel.visible = _visible_pref and not get_tree().paused
		get_viewport().set_input_as_handled()

func _on_overlay_draw() -> void:
	for marker in _markers:
		var node: Node2D = marker["node"]
		if not is_instance_valid(node):
			continue
		var pos: Vector2 = _world_to_minimap(node.global_position)
		var type: String = marker["type"]
		match type:
			"exit":
				_overlay.draw_rect(Rect2(pos.x - 2, pos.y - 1, 4, 2), COLOR_EXIT)
			"npc":
				_overlay.draw_circle(pos, 2.0, COLOR_NPC)
			"zone":
				_overlay.draw_rect(Rect2(pos.x - 1.5, pos.y - 1.5, 3, 3), COLOR_ZONE)
			"realm":
				_draw_diamond(pos, 3.0, COLOR_REALM)

	var player := get_tree().get_first_node_in_group("player")
	if player:
		var ppos: Vector2 = _world_to_minimap(player.global_position)
		_overlay.draw_circle(ppos, 3.0, COLOR_PLAYER)

func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array([
		Vector2(center.x, center.y - radius),
		Vector2(center.x + radius, center.y),
		Vector2(center.x, center.y + radius),
		Vector2(center.x - radius, center.y),
	])
	_overlay.draw_colored_polygon(points, color)
