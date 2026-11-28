@tool
extends ScrollContainer

@onready var assistant_scene: GodotRobot = $".."
@onready var ollama_label: RichTextLabel = $WarningBackground/WarningHBoxContainer/OllamaWarning/OllamaVBoxContainer/OllamaWarningLabel
@onready var qwen_label: RichTextLabel = $WarningBackground/WarningHBoxContainer/QwenWarning/QwenVBoxContainer/QwenWarningLabel

var has_ollama = false
var has_qwen = false

var process_io: FileAccess

func _enter_tree() -> void:
	_late_enter_tree.call_deferred()

func _late_enter_tree() -> void:
	# Check if Ollama is downloaded
	has_ollama = OS.execute("ollama", ["--version"]) == 0
	
	# Check if qwen3:latest is downloaded
	var output2 = []
	var test2 = OS.execute("ollama", ["ls"], output2)
	for model in output2[0].split("\n"):
		if model.split(" ")[0] == "qwen3.5:9b":
			has_qwen = true
			break
	
	# Change visibility and determine text if missing either of the two dependencies
	var is_missing_any = !has_ollama or !has_qwen
	visible = is_missing_any
	assistant_scene.get_node("VBoxContainer").visible = !visible
	
	if !is_missing_any:
		# assistant_scene.update_text_display(assistant_scene.conversation[1])
		return
	
	visible = true
	ollama_label.meta_clicked.connect(_on_link_clicked)
	qwen_label.meta_clicked.connect(_on_link_clicked)
	
	# Change the text accordingly
	update_warnings()

func _on_link_clicked(meta):
	OS.shell_open(meta)

func update_warnings() -> void:
	if !has_ollama:
		ollama_label.text = "This plugin requires Ollama, which your system does not have.\n\nTo use it, go to [color=#3B73DB][url=https://ollama.com]ollama.com[/url][/color] and [b]download Ollama.[/b]"
	else:
		ollama_label.text = "Your system has Ollama."
	
	if !has_ollama and !has_qwen:
		qwen_label.text = "This plugin requires Ollama and qwen3.5:9b, which your system does not have.\n\nTo download qwen3.5:9b, first [b]download Ollama.[/b]"
	elif has_ollama and !has_qwen:
		qwen_label.text = "This plugin requires Ollama and qwen3.5:9b, and you only have Ollama.\n\nTo use it, refer to [color=#3B73DB][url=https://ollama.com/library/qwen3.5:9b]ollama.com/library/qwen3.5:9b[/url][/color] to [b]download qwen3.5:9b.[/b]"
