@tool
extends ScrollContainer

@export_subgroup("Nodes")
var assistant_scene: GodotRobot
@onready var current_conv_text_edit: TextEdit = $SettingsVBoxContainer/CurrentConvInputContainer/CurrentConvTextEdit
@onready var no_saved_label: Label = $SettingsVBoxContainer/NoSavedLabel
@onready var delete_current_button: Button = $SettingsVBoxContainer/CurrentConvInputContainer/DeleteCurrentButton
@onready var save_current_button: Button = $SettingsVBoxContainer/CurrentConvInputContainer/SaveCurrentButton
var settings_button: Button
@onready var settings_v_box_container: VBoxContainer = $SettingsVBoxContainer

@export_subgroup("Preloads")
var saved_conv = preload("res://addons/godot_robot/scenes/saved_conv_container.tscn")
var settings_icon = EditorInterface.get_editor_theme().get_icon("GDScript", &"EditorIcons")

@export_subgroup("Variables")
var last_valid_name = ""  # prevents \n
var last_caret_pos = 0
const SAVE_PATH = "user://conversations.dat"

func _enter_tree() -> void:
	assistant_scene = get_parent()
	settings_button = assistant_scene.get_node("VBoxContainer/HBoxContainer/SettingsButton")
	settings_button.icon = settings_icon
	
	self.visible = false
	on_current_text_changed.call_deferred()
	load_history.call_deferred()

# SETTINGS
func _on_settings_button_pressed() -> void:
	self.visible = !self.visible
	on_current_text_changed()
	delete_current_button.icon = assistant_scene.remove_icon
	delete_current_button.tooltip_text = "Delete current conversation"

## Enabled the save button if the input is not empty. Also get rid of new lines
func on_current_text_changed() -> void:
	if "\n" in current_conv_text_edit.text:
		current_conv_text_edit.text = last_valid_name
		current_conv_text_edit.set_caret_column(last_caret_pos)
	last_valid_name = current_conv_text_edit.text
	
	# Disable the save current button if the name is blank, if the ai is responding, or if the save
	# file already has the name
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var history = JSON.parse_string(file.get_as_text()) if file else null
	var has_duplicates = true if history and history.keys().has(current_conv_text_edit.text) else false
	save_current_button.disabled = current_conv_text_edit.text.replace(" ", "") == "" or assistant_scene.is_ai_responding or has_duplicates

## Wipes out the current conversation and restart
func _on_delete_current_button_pressed() -> void:
	if delete_current_button.icon == assistant_scene.remove_icon:
		delete_current_button.icon = assistant_scene.confirm_icon
		delete_current_button.tooltip_text = "Confirm current conversation deletion"
	else:
		delete_current_conv()
		assistant_scene.initialize_convo()
		current_conv_text_edit.text = ""
		delete_current_button.icon = assistant_scene.remove_icon
		delete_current_button.tooltip_text = "Delete current conversation"

## Save the current conversation onto the user's device
func _on_save_current_button_pressed() -> void:
	save_current_button.disabled = true
	add_conv_container()
	save_history(current_conv_text_edit.text)

## Appends a new saved conv container node to the settings menu
func add_conv_container():
	var new_conv = saved_conv.instantiate()
	settings_v_box_container.add_child(new_conv)
	new_conv.assistant_scene = assistant_scene
	new_conv.set_text_edit.call_deferred(current_conv_text_edit.text)
	new_conv.settings_menu = self
	no_saved_label.visible = settings_v_box_container.get_child_count() <= 2

## Helps prevent the caret from going to the first column when hitting enter
func _on_current_caret_changed() -> void:
	last_caret_pos = current_conv_text_edit.get_caret_column()

## Turns every button either on or off
func toggle_buttons(is_ai_responding: bool):
	assistant_scene.submit_button.disabled = is_ai_responding or assistant_scene.input_text_edit.text.replace(" ", "").replace("\n", "") == ""
	delete_current_button.disabled = is_ai_responding
	save_current_button.disabled = is_ai_responding or current_conv_text_edit.text.replace(" ", "").replace("\n", "") == ""
	for container in settings_v_box_container.get_children():
		if container is SavedConvContainer:
			container.delete_conv_button.disabled = is_ai_responding
			container.load_conv_button.disabled = is_ai_responding or container.conv_text_edit.text.replace(" ", "").replace("\n", "") == ""

## Deletes all of the current conversation nodes
func delete_current_conv():
	for n in assistant_scene.conv_v_box_container.get_children():
		n.queue_free()



## Save the history into a file on the user's computer
func save_history(conversation_name: String):
	var edited = assistant_scene.conversation.slice(1)
	if FileAccess.file_exists(SAVE_PATH):
		var file = FileAccess.open(SAVE_PATH, FileAccess.READ_WRITE)
		var history = JSON.parse_string(file.get_as_text())
		if history == null:
			file.store_string(JSON.stringify({conversation_name: edited}))
		else:
			history[conversation_name] = edited
			file.store_string(JSON.stringify(history))
	else:
		var write = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		write.store_string(JSON.stringify({conversation_name: edited}))

## Pulls the history from a file on the user's computer
func load_history():
	if FileAccess.file_exists(SAVE_PATH):
		var read = FileAccess.open(SAVE_PATH, FileAccess.READ)
		var history = JSON.parse_string(read.get_as_text())
		if history:
			var keys = history.keys()
			var values = history.values()
			for i in range(0, history.size()):
				current_conv_text_edit.text = keys[i]
				add_conv_container()
		current_conv_text_edit.text = ""
