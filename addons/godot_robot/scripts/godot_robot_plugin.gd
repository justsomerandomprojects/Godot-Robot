@tool
extends EditorPlugin

var scene = preload("res://addons/godot_robot/scenes/assistant_scene.tscn")
var current
const PLUGIN_NAME = "Godot Robot"

# Initialization of the plugin goes here.
func _enter_tree() -> void:
	current = scene.instantiate()
	add_control_to_dock(EditorPlugin.DOCK_SLOT_RIGHT_BL, current)

# Clean-up of the plugin goes here.
func _exit_tree() -> void:
	remove_control_from_docks(current)
	current.free()
