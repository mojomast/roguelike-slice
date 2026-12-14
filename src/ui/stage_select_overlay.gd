class_name StageSelectOverlay
extends Control
## Drawn above the preview and the tab copy. Holds no input.

var card: StageDossier
var layout: Dictionary = {}
var tab := 0
var time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	StageSelectDraw.overlay(self, card, layout, tab, time)
