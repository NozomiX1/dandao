extends CanvasLayer

const NODE_RADIUS := 10
const LAYER_SPACING := 26
const NODE_SPACING := 50
const MAP_MARGIN_TOP := 12
const MAP_MARGIN_BOTTOM := 16
const MAP_MARGIN_LEFT := 24

const NODE_COLORS := {
	"battle": Color(0.9, 0.3, 0.3),
	"elite": Color(0.8, 0.2, 0.6),
	"gather": Color(0.3, 0.8, 0.3),
	"spring": Color(0.3, 0.7, 1.0),
	"treasure": Color(1.0, 0.85, 0.2),
	"trap": Color(0.9, 0.5, 0.1),
	"event": Color(0.7, 0.5, 1.0),
	"boss": Color(1.0, 0.15, 0.15),
}

const NODE_ICONS := {
	"battle": "剑",
	"elite": "骷",
	"gather": "草",
	"spring": "泉",
	"treasure": "宝",
	"trap": "险",
	"event": "？",
	"boss": "龙",
}

@onready var panel: PanelContainer = $Panel
@onready var map_canvas: Control = $Panel/MarginContainer/VBoxContainer/MapArea
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/TitleLabel
@onready var info_label: Label = $Panel/MarginContainer/VBoxContainer/InfoLabel
@onready var retreat_btn: Button = $Panel/MarginContainer/VBoxContainer/RetreatBtn
@onready var loot_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/LootLabel

var _node_positions: Array = []  # Array of layers, each = Array of Vector2 (local to map_canvas)
var _reachable: Array = []       # Indices of reachable nodes in next layer
var _pending_boss_layer: int = -1
var _pending_boss_index: int = -1
var _boss_confirm: PanelContainer = null

func _ready() -> void:
	panel.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	retreat_btn.pressed.connect(_on_retreat)
	map_canvas.draw.connect(_on_map_draw)
	map_canvas.gui_input.connect(_on_map_input)
	SecretRealmManager.map_generated.connect(_on_map_generated)
	SecretRealmManager.node_completed.connect(_on_node_completed)
	SecretRealmManager.show_map_requested.connect(_on_show_map_requested)

func _on_map_generated(realm_name: String) -> void:
	title_label.text = realm_name
	_calculate_positions()
	_update_reachable()
	_update_loot_display()
	_show()

func _on_node_completed(_node: Dictionary, _layer_loot: Array) -> void:
	# Don't auto-show map - realm_ui.gd shows loot first, then player clicks "查看地图"
	pass

func _on_show_map_requested() -> void:
	_calculate_positions()
	_update_reachable()
	_update_loot_display()
	_show()

func _show() -> void:
	var info_text := ""
	if SecretRealmManager.current_layer >= 0:
		info_text = "第%d层完成 — 选择下一个节点" % (SecretRealmManager.current_layer + 1)
	else:
		info_text = "选择起始节点"
	if SecretRealmManager.miasma_enabled and SecretRealmManager.miasma > 0:
		info_text += "  瘴气: %d/100" % SecretRealmManager.miasma
	info_label.text = info_text
	panel.visible = true
	get_tree().paused = true
	map_canvas.queue_redraw()

func hide_map() -> void:
	panel.visible = false
	get_tree().paused = false

func _calculate_positions() -> void:
	_node_positions = []
	var total_layers: int = SecretRealmManager.get_total_layers()
	var area_size: Vector2 = map_canvas.size
	for layer_i in range(total_layers):
		var layer_nodes: Array = SecretRealmManager.realm_map[layer_i]
		var count: int = layer_nodes.size()
		# Y: bottom = layer 0, top = layer N-1
		var y: float = area_size.y - MAP_MARGIN_BOTTOM - layer_i * LAYER_SPACING
		var positions: Array = []
		var usable_width: float = area_size.x - MAP_MARGIN_LEFT
		var total_width: float = (count - 1) * NODE_SPACING
		var start_x: float = MAP_MARGIN_LEFT + (usable_width - total_width) / 2.0
		for n in range(count):
			positions.append(Vector2(start_x + n * NODE_SPACING, y))
		_node_positions.append(positions)

func _update_reachable() -> void:
	var next_layer: int = SecretRealmManager.current_layer + 1
	if next_layer >= SecretRealmManager.get_total_layers():
		_reachable = []
		return
	_reachable = SecretRealmManager.get_reachable_nodes(next_layer)

func _update_loot_display() -> void:
	if SecretRealmManager.realm_loot.is_empty():
		loot_label.text = ""
	else:
		var text := "[color=#aaaaff]战利品：[/color]"
		for entry in SecretRealmManager.realm_loot:
			text += " %s x%d" % [ItemDB.get_item_display_name(entry["item"]), int(entry["count"])]
		loot_label.text = text

func _on_map_draw() -> void:
	var total_layers: int = SecretRealmManager.get_total_layers()

	# Draw edges first (below nodes)
	for layer_i in range(total_layers - 1):
		for edge in SecretRealmManager.realm_edges[layer_i]:
			var from_pos: Vector2 = _node_positions[layer_i][int(edge["from"])]
			var to_pos: Vector2 = _node_positions[layer_i + 1][int(edge["to"])]
			var edge_color := Color(0.4, 0.4, 0.4)
			# Highlight edges from current node to reachable
			if layer_i == SecretRealmManager.current_layer and int(edge["from"]) == SecretRealmManager.current_node_index:
				edge_color = Color(1.0, 1.0, 0.6, 0.8)
			map_canvas.draw_line(from_pos, to_pos, edge_color, 1.0)

	# Draw nodes
	for layer_i in range(total_layers):
		var layer_nodes: Array = SecretRealmManager.realm_map[layer_i]
		for n in range(layer_nodes.size()):
			var pos: Vector2 = _node_positions[layer_i][n]
			var node: Dictionary = layer_nodes[n]
			var node_type: String = node["type"]
			var base_color: Color = NODE_COLORS.get(node_type, Color.WHITE)

			var is_visited := SecretRealmManager.is_node_visited(layer_i, n)
			var is_reachable := (layer_i == SecretRealmManager.current_layer + 1) and _reachable.has(n)
			var is_current := (layer_i == SecretRealmManager.current_layer and n == SecretRealmManager.current_node_index)

			if is_visited and not is_current:
				base_color = base_color.darkened(0.5)
			elif is_reachable:
				base_color = base_color.lightened(0.2)

			# Node circle
			map_canvas.draw_circle(pos, NODE_RADIUS, base_color)

			# Border for reachable nodes
			if is_reachable:
				map_canvas.draw_arc(pos, NODE_RADIUS + 2, 0, TAU, 24, Color(1.0, 1.0, 0.6), 2.0)

			# Current node marker
			if is_current:
				map_canvas.draw_arc(pos, NODE_RADIUS + 2, 0, TAU, 24, Color.WHITE, 2.0)

			# Icon text
			var icon: String = NODE_ICONS.get(node_type, "?")
			map_canvas.draw_string(
				ThemeDB.fallback_font, pos + Vector2(-UIConfig.font_small * 0.3, UIConfig.font_small * 0.3),
				icon, HORIZONTAL_ALIGNMENT_LEFT, -1, UIConfig.font_small, Color.WHITE
			)

	# Layer labels on the left
	for layer_i in range(total_layers):
		if _node_positions[layer_i].is_empty():
			continue
		var y: float = _node_positions[layer_i][0].y
		var layer_text := "%d" % (layer_i + 1)
		map_canvas.draw_string(
			ThemeDB.fallback_font, Vector2(4, y + UIConfig.font_tiny * 0.3),
			layer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UIConfig.font_tiny, Color(0.6, 0.6, 0.6)
		)

func _on_map_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return

	var click_pos: Vector2 = mb.position
	var next_layer: int = SecretRealmManager.current_layer + 1
	if next_layer >= SecretRealmManager.get_total_layers():
		return

	# Check click against reachable node positions
	for idx in _reachable:
		var node_pos: Vector2 = _node_positions[next_layer][idx]
		if click_pos.distance_to(node_pos) <= NODE_RADIUS + 4:
			var node: Dictionary = SecretRealmManager.realm_map[next_layer][idx]
			if node["type"] == "boss":
				_pending_boss_layer = next_layer
				_pending_boss_index = idx
				_show_boss_confirm()
				return
			hide_map()
			SecretRealmManager.select_node(next_layer, idx)
			return

func _on_retreat() -> void:
	hide_map()
	SecretRealmManager.retreat()
	GameManager.change_scene("res://scenes/maps/wilderness.tscn", "spawn_from_homestead")

func _unhandled_input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
