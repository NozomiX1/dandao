extends CanvasModulate

const TINTS := {
	"morning": Color(1.0, 1.0, 1.0),
	"afternoon": Color(1.0, 0.95, 0.85),
	"evening": Color(0.85, 0.75, 0.65),
	"night": Color(0.45, 0.45, 0.7),
}

var _current_phase: String = ""
var _tween: Tween

func _ready() -> void:
	TimeManager.phase_changed.connect(_on_phase_changed)
	_current_phase = TimeManager.get_phase()
	color = TINTS.get(_current_phase, Color.WHITE)

func _on_phase_changed(phase: String) -> void:
	if phase == _current_phase:
		return
	_current_phase = phase
	var target_color: Color = TINTS.get(phase, Color.WHITE)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "color", target_color, 2.0)
