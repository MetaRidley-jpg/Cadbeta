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
		# DfControls is moved in clear of the notch (offset_left = Game.safe_lr.x); this layer is not.
		# Draw at DfControls' own place, or every button is drawn one notch width LEFT of where it
		# takes the tap (T's iPhone, 2026-12-05: "the buttons are mismapped").
		var box := get_viewport().get_parent() as Control
		if box != null:
			draw_set_transform(src.global_position - box.global_position)
		src.draw_into(self)
		draw_set_transform(Vector2.ZERO)
