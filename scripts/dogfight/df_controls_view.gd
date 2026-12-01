class_name DfControlsView
extends Control
## Draws DfControls on the pixel-true HUD layer (DfPix). Input stays on DfControls in the main view.
var src: Control = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if src != null and src.has_method("draw_into"):
		src.draw_into(self)
