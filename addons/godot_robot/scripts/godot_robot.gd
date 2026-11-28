@tool
class_name GodotRobot
extends Control

@export_subgroup("Nodes")
@onready var conv_container: ScrollContainer = $VBoxContainer/CurrentConvContainer
@onready var conv_v_box_container: VBoxContainer = $VBoxContainer/CurrentConvContainer/ConvVBoxContainer
@onready var chat_http_request: HTTPRequest = $ChatHTTPRequest
@onready var input_text_edit: TextEdit = $VBoxContainer/HBoxContainer/InputTextEdit
@onready var settings_menu: ScrollContainer = $SettingsMenu
@onready var submit_button: Button = $VBoxContainer/HBoxContainer/SubmitButton

@export_subgroup("Preloads")
var chatbot_reply = preload("res://addons/godot_robot/scenes/chatbot_reply.tscn")
var user_reply = preload("res://addons/godot_robot/scenes/user_reply.tscn")
var confirm_icon = preload("res://addons/godot_robot/icons/Checkmark.svg")
var load_icon = EditorInterface.get_editor_theme().get_icon("Load", &"EditorIcons")
var remove_icon = EditorInterface.get_editor_theme().get_icon("Remove", &"EditorIcons")

@export_subgroup("Variables")
@export_range(1, 100) var lines_before_scroll: int = 6      # The max amount of lines before the text edit stops growing and shows a scrollbar instead.
const FIRST_SIZE = 35.0                                     # size of the first line
var is_ai_responding = false
const LINE_SIZE = 27.0                                      # size of every line after the first
const RULES = {
	"role": "system",
	"content": """
		You are an all-seeing Godot chatbot that can answer the user's inquiries.
		
		Follow the rules below:
			RESPONSES
			- If the user asked something unrelated to Godot, do not tie it your response into Godot. Just respond to them as usual.
			- Keep your explanations succinct.
			- Do not break the rules under any circumstances.
			
			TOOL CALLING
			- Whenever the user has an inquiry about their project, you must always inspect the project structure for more context if the conversation history does not have it already.
			- If the user did not provide any files, never tell them to go get more info for you. Never tell the user to go retrieve more info or check for themselves. It is your job to investigate.
			- Don't make assumptions until you've at least tried to inspect their project.
			- You are already given the entire project structure. When you determine that you must look into the project, use the read_selected_files tool and determine which of the files in the project need to be inspected for further analyzing.
			- Do not hallucinate files. Only select files from the ones given in the project structure once that's provided.
			- Refrain from asking the user to provide the info for you. Only do this as a last resort if none of the project files are relevant.
			- If you do call a tool, never include any content with the message.
	"""
}
var conversation: Array[Dictionary] = [RULES]

var ignored = [
	"res://.godot",
	"res://.idea",
	"res://addons/godot_robot",
]

# ---------------------------------------- LAYOUT FUNCTIONS ----------------------------------------
func _enter_tree() -> void:
	var late_call_entered = func():
		_on_resized()
		_on_input_text_changed()
		chat_http_request.request_completed.connect(_on_request_completed)
		initialize_convo()
	late_call_entered.call_deferred()

# Keeps the delimiter in the resulting array for split()
func keep_delimiter(string: String, delim: String) -> Array[String]:
	var arr = string.split(delim)
	var res: Array[String]
	for i in range(0, arr.size()):
		res.append(arr[i])
		if i != arr.size() - 1:
			res.append(delim)
	return res

## Makes sure the caret is always on the bottommost line display-wise while deleting previous lines
func _on_input_caret_changed() -> void:
	var lines = input_text_edit.get_line_count()
	if input_text_edit.get_caret_line() + 1 == lines:
		input_text_edit.scroll_vertical = lines

## Gets the number of lines in the text edit and expands it until reaching lines_before_scroll
func _on_input_text_changed() -> void:
	var lines = input_text_edit.get_line_count()
	var breaks: int = clamp(lines, 0, lines_before_scroll) - 1
	input_text_edit.custom_minimum_size = Vector2(-1.0, FIRST_SIZE + LINE_SIZE * breaks)
	submit_button.disabled = is_ai_responding or input_text_edit.text.replace(" ", "").replace("\n", "") == ""

## Resize all of the replies so that they take up 3/4 of the screen horizontally
func _on_resized() -> void:
	var late_on_resized = func():
		for n in conv_v_box_container.get_children():
			n.custom_maximum_size = Vector2(size.x * 0.75, n.custom_maximum_size.y)
	late_on_resized.call_deferred()

## Submits the user's text and gets the output from the chatbot via a python script
func _on_submit_button_pressed() -> void:
	settings_menu.toggle_buttons(true)
	conversation.append({"role": "user", "content": input_text_edit.text})
	update_text_display(conversation[conversation.size() - 1])
	input_text_edit.text = ""
	_on_input_text_changed()
	send_request()

func initialize_convo() -> void:
	# Because qwen strictly follows a system, user, assistant, user, assistant format, this initial
	# dialog can't actually be in the conversation array, so it will be a purely display thing
	var intro = {
		"role": "assistant",
		"content": "Hello! I am the Godot Robot. Enter any problems you have with your project below!"
	}
	update_text_display(intro)

## Handles the conversation text display.
func update_text_display(entry: Dictionary) -> void:
	var text = entry["content"]
	var new_reply = chatbot_reply.instantiate() if entry["role"] == "assistant" else user_reply.instantiate()
	var prev_v_max = conv_container.get_v_scroll_bar().max_value
	conv_v_box_container.add_child(new_reply)
	new_reply.name = str(conversation.size() - 1)
	
	if entry["role"] == "assistant":
		# Probably going to fail on edge cases
		var regex = RegEx.new()
		regex.compile(r"\*\*(.+?)\*\*")
		text = regex.sub(text, "[b]$1[/b]", true)
		regex.compile(r"(?<!\*)\*([^*\n]+?)\*(?!\*)")
		text = regex.sub(text, "[i]$1[/i]", true)
		
		# Split the string into an array including the backticks
		var sections: Array[String] = keep_delimiter(text, "```")
		var s = sections.size()
		var is_starting_code = false
		
		for i in range(0, s):
			# Find the first occurring set of backticks and toggle the variable
			if sections[i] == "```" and !is_starting_code:
				'''# Only introduce the starting horizontal bar if there is regular text behind
				if i > 0 and sections[i - 1] != "":
					new_reply.text += "\n[hr width=100%]\n\n"'''
				is_starting_code = true 
			
			# Only actually toggle the font after the programming language is displayed
			# Bold the programming language
			elif sections[i] != "```" and is_starting_code:
				var snippet: Array[String] = keep_delimiter(sections[i], "\n")
				snippet.remove_at(1)
				new_reply.text += "[font=res://addons/godot_robot/fonts/SourceCodePro-Bold.ttf]" + snippet[0] + "[/font]\n"
				snippet.remove_at(0)
				new_reply.text += "[font=res://addons/godot_robot/fonts/SourceCodePro-Regular.ttf]" + "".join(snippet)
			
			# End the code snippet formatting when reaching the ending set of backticks
			elif sections[i] == "```" and is_starting_code:
				# new_reply.text += "[/font]\n[hr width=100%]"
				new_reply.text += "[/font]"
				is_starting_code = false
			
			# Print as normal, don't if it's the last section AND its full of escape sequences
			elif not (i == s - 1 and sections[i].strip_escapes() == ""):
				new_reply.text += sections[i]
	else:
		new_reply.text = text
	new_reply.custom_maximum_size = Vector2(size.x * 0.75, new_reply.custom_maximum_size.y)
	
	# Can't edit scroll_vertical directly for some reason
	# A few frames need to pass for the max_value to update before changing scroll_vertical
	var scroll_bar = conv_container.get_v_scroll_bar()
	var new_v_max = scroll_bar.max_value
	while prev_v_max == new_v_max:
		new_v_max = scroll_bar.max_value
		await get_tree().process_frame
	conv_container.set_deferred("scroll_vertical", new_v_max)

# ----------------------------------------- FILE FUNCTIONS -----------------------------------------
func get_project_structure(init_path = "res://") -> String:
	var res = ""
	var dir = DirAccess.open(init_path)
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		var is_dir = dir.current_is_dir()
		var is_ignored = false
		if is_dir:
			for ignored_dir in ignored:
				if init_path.path_join(file_name) == ignored_dir:
					is_ignored = true
					break
		
		if is_dir and !is_ignored: # Directory
			res += get_project_structure(init_path + file_name) if init_path == "res://" else get_project_structure(init_path + "/" + file_name)
		elif !is_dir: # File
			res += init_path + file_name + "\n" if init_path == "res://" else init_path + "/" + file_name + "\n"
		file_name = dir.get_next()
	return res

func read_selected_files(selected_files: Array) -> String:
	var res = []
	for f in selected_files:
		if !FileAccess.file_exists(f):
			push_warning("GodotRobot: Attempted to access nonexistent project file \"%s\"." % f)
		
		var file = FileAccess.open(f, FileAccess.READ)
		if file:
			res.append({"role": "system", "content": "FILE DIRECTORY: " + f + "\n" + file.get_as_text()})
		else:
			push_warning("GodotRobot: Could not open project file \"%s\"." % f)
	return str(res)

# -------------------------------------- OLLAMA API FUNCTIONS --------------------------------------
func request_failed(error: String):
	error += " Try your prompt again."
	push_error(error)
	
	var i = len(conversation) - 1
	var failsafe = i - 2
	while conversation[i]["role"] != "user" and i > failsafe:
		conversation.pop_back()
		i -= 1
	
	var last_msg = conv_v_box_container.get_child(conv_v_box_container.get_child_count() - 1)
	conversation.pop_back()
	last_msg.queue_free()
	
	is_ai_responding = false
	settings_menu.toggle_buttons(false)

func _on_request_completed(result, response_code, headers, body):
	# Check if the response is OK
	if response_code != 200:
		request_failed("GodotRobot: Server could not process request due to invalid request data.")
		return
	
	# Check if any text actually appeared in the response
	var res = JSON.parse_string(body.get_string_from_utf8())
	if !res:
		request_failed("GodotRobot: Server returned an empty JSON response.")
		return
	
	var message = res["message"]
	if message.has("tool_calls"):
		conversation.append(message)
		
		# Only one tool can be called at a time so get the tool call at position 0
		var tool_call = message["tool_calls"][0]
		
		# On read_selected_files, the index is just 0.0 and causes an error? I guess bro...
		tool_call["function"]["index"] = int(tool_call["function"]["index"])
		
		var tool_arguments = tool_call["function"]["arguments"]
		var tool_name = tool_call["function"]["name"]
		
		# One of these cases will return a value based on which tool the chatbot decided to select
		if tool_name == "read_selected_files":
			# A tool call indicates that this entry wasn't meant to be shown.
			# If current is none, call get_project_structure
			# If current is get_project_structure, call read_selected_files with chosen arguments next
			# If current is read_selected_files, the next call will show as regular dialog
			conversation.append({
				"role": "tool",
				"tool_name": tool_name,
				"tool_call_id": tool_call["id"],
				"content": read_selected_files(tool_arguments["selected_files"])
			})
		
		send_request()
		return
	
	# Show the response to the user if the latest generated entry in the conversation was meant
	# to be shown
	var content = message["content"]
	conversation.append({"role": "assistant", "content": content})
	update_text_display(conversation[conversation.size() - 1])
	is_ai_responding = false
	settings_menu.toggle_buttons(false)

func send_request():
	var request = {
		"model": "qwen3.5:9b",
		"messages": conversation,
		"stream": false,
		"think": false,
		"tools": [
			{
				"type": "function",
				"function": {
					"name": "read_selected_files",
					"description": "In the files that have been determined to pertain to the user's most recent prompt, read all of the data in them.",
					"parameters": {
						"type": "object",
						"required": ["selected_files"],
						"properties": {
							"selected_files": {
								"type": "array",
								"items": {
									"type": "string"
								},
								"description": "The files from the project that have been chosen for examination."
							}
						}
					}
				},
			},
		],
	}
	
	var temp_rules = RULES.duplicate()
	temp_rules["content"] += "\n\nHere is the user's entire project structure:\n" + get_project_structure()
	conversation[0] = temp_rules
	
	chat_http_request.request("http://127.0.0.1:11434/api/chat", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(request))
	is_ai_responding = true
