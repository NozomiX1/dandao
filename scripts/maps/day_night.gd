extends CanvasModulate

const TINTS := {
	"morning": Color(1.0, 1.0, 1.0),
	"afternoon": Color(1.0, 0.95, 0.85),
	"evening": Color(0.85, 0.75, 0.65),
	"night": Color(0.45, 0.45, 0.7),
}

func _ready() -> void:
	TimeManager.time_changed.connect(_on_time_changed)
	_update_tint()

func _on_time_changed(_hour: int, _minute: int) -> void:
	_update_tint()

func _update_tint() -> void:
	var phase := TimeManager.get_phase()
	var target_color: Color = TINTS.get(phase, Color.WHITE)
	var tween := create_tween()
	tween.tween_property(self, "color", target_color, 2.0)
