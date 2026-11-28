# Godot Robot

Godot Robot is a local chatbot plugin powered by Ollama and qwen3.5:9b that is built into the Godot 4.X editor UI. It also grants the ability for the user to save, load, and rename past conversations. Additionally, the prompts are designed for the chatbot to look into your project structure for more context if needed.

## Requirements

- Godot 4.X (can work in Godot 3.X, but the plugin primarily works with 4.X)
- Ollama
- qwen3.5:9b

## Installation

- If you are downloading via the Godot Asset Library, find and download the "Godot Robot" plugin.
- If you are downloading via Github, download the repository.
- After using one of the two methods above, copy or drag the "godot_robot" folder into your project's "addons" folder. If an "addons" folder does not exist in the project's root folder, create one.

## Activation

1. At the top of your project, select Project > Project Settings > Plugins, and enable the plugin "Godot Robot". A new window should pop up at the bottom right of the editor.
2. If you do not have Ollama or qwen3.5:9b, the plugin will first ask that you download Ollama from the website ollama.com. Check to see that you have it by running "ollama" on your device's CLI.
3. If you have Ollama but not qwen3.5:9b, the plugin will then ask that you download it by following the website https://ollama.com/library/qwen3.5:9b, or running "ollama pull qwen3.5:9b" on your device's CLI. Check to see that you have it by running "ollama ls". qwen3.5:9b should be listed.

## License

This project is under the MIT license. See the file in the "godot_robot" folder for more details.
