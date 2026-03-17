extends Node

signal scene_changed(scene_name: String)

var current_scene_path: String = ""

func change_scene(path: String) -> void:
	current_scene_path = path
	get_tree().change_scene_to_file(path)
	scene_changed.emit(path)
