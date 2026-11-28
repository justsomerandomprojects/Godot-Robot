@tool
extends ScrollContainer
class_name SavedConvContainer

@onready var conv_text_edit: TextEdit = $SavedConvVBoxContainer/SavedConv/SavedConvTextEdit
@onready var delete_conv_button: Button = $SavedConvVBoxContainer/SavedConv/DeleteConvButton
@onready var load_conv_button: Button = $SavedConvVBoxContainer/SavedConv/LoadConvButton

var assistant_scene  # set by the settings menu upon instantiation
var settings_menu  # set by the settings menu upon instantiation
var last_caret_pos = 0
var last_valid_name  # must not be empty and also cannot have duplicates
var last_saved_name

## Called by settings_menu.gd
func set_text_edit(conv_name: String):
	conv_text_edit.text = conv_name
	last_saved_name = conv_name
	last_valid_name = conv_text_edit.text

func _on_visibility_changed() -> void:
	_late_visibility_changed.call_deferred()

## Needs to be called late because assistant_scene is set upon instantiation
func _late_visibility_changed() -> void:
	delete_conv_button.icon = assistant_scene.remove_icon
	delete_conv_button.tooltip_text = "Delete conversation"
	load_conv_button.icon = assistant_scene.load_icon
	load_conv_button.tooltip_text = "Load conversation and overwrite current"

## Either switch to become a confirm button or load this conv altogether
func _on_load_pressed() -> void:
	if load_conv_button.icon == assistant_scene.load_icon:
		load_conv_button.icon = assistant_scene.confirm_icon
		load_conv_button.tooltip_text = "Confirm load"
	else:
		load_conv_button.icon = assistant_scene.load_icon
		settings_menu.current_conv_text_edit.text = conv_text_edit.text
		
		# Delete everything in the current conversation and add the loaded conversation's dialog
		assistant_scene.conversation.clear()
		settings_menu.delete_current_conv()
		var read = FileAccess.open(settings_menu.SAVE_PATH, FileAccess.READ)		
		var history = JSON.parse_string(read.get_as_text())
		assistant_scene.conversation.append(assistant_scene.RULES)
		if history != null:
			assistant_scene.initialize_convo()
			for reply in history[conv_text_edit.text]:
				assistant_scene.conversation.append({"role": reply["role"], "content": reply["content"]})
				
				var role = reply["role"]
				if (role == "assistant" or role == "user") and reply["content"] != "":
					assistant_scene.update_text_display(reply)

## Either switch to become a confirm button or delete the current conv altogether
func _on_delete_pressed() -> void:
	if delete_conv_button.icon == assistant_scene.remove_icon:
		delete_conv_button.icon = assistant_scene.confirm_icon
		delete_conv_button.tooltip_text = "Confirm deletion"
	else:
		var file = FileAccess.open(settings_menu.SAVE_PATH, FileAccess.READ_WRITE)
		var history = JSON.parse_string(file.get_as_text())
		if history != null:
			history.erase(conv_text_edit.text)
			file.resize(0)
			file.store_string(JSON.stringify(history))
			settings_menu.on_current_text_changed()
		queue_free()

## Called whenever the caret position in the saved conv text edit is changed
func _on_caret_changed() -> void:
	last_caret_pos = conv_text_edit.get_caret_column()

## Called whenever the saved conv text edit's text is changed
func _on_conv_text_changed() -> void:
	if "\n" in conv_text_edit.text:
		conv_text_edit.text = last_valid_name
		conv_text_edit.set_caret_column(last_caret_pos)
	last_valid_name = conv_text_edit.text




## Called whenever the saved conv text edit is entered
func _on_conv_text_set() -> void:
	late_text_set.call_deferred()

func late_text_set():
	var file = FileAccess.open(settings_menu.SAVE_PATH, FileAccess.READ_WRITE)
	var history = JSON.parse_string(file.get_as_text())
	
	# Check for duplicates. Otherwise save the conversation's name
	if (history and history.keys().has(conv_text_edit.text)) or conv_text_edit.text.replace(" ", "") == "":
		conv_text_edit.text_set.disconnect(_on_conv_text_set)  # Prevents infinite recursion
		conv_text_edit.text = last_saved_name
		conv_text_edit.text_set.connect(_on_conv_text_set)
	else:
		history[conv_text_edit.text] = history[last_saved_name]
		history.erase(last_saved_name)
		last_saved_name = conv_text_edit.text
		file.resize(0)
		file.store_string(JSON.stringify(history))
