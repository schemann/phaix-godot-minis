extends Node3D
## Not part of the lesson. The demo of the Short: the project's own scene with the water as it looks without the ROUGHNESS line
## (water_matte.gdshader is water.gdshader minus that one line), fix() puts the project's own shader back, and code_on() / code_off() show and hide the
## code window of the script line "It is the last line of fragment, under ALBEDO and ALPHA." (code_panel.gd: fragment() of the project's own water.gdshader
## with ROUGHNESS = 0.05 framed). Take S3 starts with the fix already made.

const CodePanel := preload("res://short/code_panel.gd")

@onready var _water := $Main/Water as MeshInstance3D
var _code: Control

func _ready() -> void:
	# A copy, so the material of main.tscn stays as it is for everything else that loads it.
	_water.material_override = (_water.material_override as ShaderMaterial).duplicate()
	(_water.material_override as ShaderMaterial).shader = load("res://short/water_matte.gdshader") as Shader
	var layer := CanvasLayer.new()
	layer.name = "CodeLayer"
	add_child(layer)
	_code = CodePanel.new() as Control
	_code.name = "CodePanel"
	layer.add_child(_code)

func fix() -> void:
	(_water.material_override as ShaderMaterial).shader = load("res://water.gdshader") as Shader

func code_on() -> void:
	_code.call("show_panel")

func code_off() -> void:
	_code.call("hide_panel")
