extends Node

const BASE_WIDTH := 320.0

var scale: float = 1.0

var font_tiny: int = 5
var font_small: int = 8
var font_normal: int = 9
var font_large: int = 10
var font_title: int = 11
var font_zone: int = 12

var margin: int = 6
var margin_small: int = 4
var spacing: int = 4

func _ready() -> void:
	var vw: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	scale = vw / BASE_WIDTH
	_apply_scale()

func _apply_scale() -> void:
	font_tiny = roundi(5 * scale)
	font_small = roundi(8 * scale)
	font_normal = roundi(9 * scale)
	font_large = roundi(10 * scale)
	font_title = roundi(11 * scale)
	font_zone = roundi(12 * scale)
	margin = roundi(6 * scale)
	margin_small = roundi(4 * scale)
	spacing = roundi(4 * scale)

func scaled(value: float) -> int:
	return roundi(value * scale)
