# exportgamedatarun.gd - what export_gamedata.ps1 starts: the export
# (exportgamedata.gd), run once from scene/tests/exportgamedata.tscn.
#
# A SCENE, NOT --script: the exporter reads scripts that name the autoloads
# (Api, Settings...), and Godot has none of those outside a scene.
#
#     godot --headless --path . res://scene/tests/exportgamedata.tscn -- --api=<the API's gamedata.json>
#
# Exits 0 when the export is written or already up to date, 1 when anything
# stopped it.
extends Node

const Exporter := preload("res://src/tools/exportgamedata.gd")

const API_ARGUMENT := "--api="


func _ready() -> void:
	var api_path: String = ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(API_ARGUMENT):
			api_path = argument.trim_prefix(API_ARGUMENT)
	get_tree().quit(0 if Exporter.new().run(api_path) else 1)
