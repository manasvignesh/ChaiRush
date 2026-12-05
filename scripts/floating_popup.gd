extends Label
class_name FloatingPopup
## Pop-up arcade score/feedback label that bounces up and fades out.


func launch(msg: String, start_pos: Vector2, col: Color = Color(1.0, 0.92, 0.25), font_sz: int = 24) -> void:
	text = msg
	add_theme_color_override("font_color", col)
	add_theme_font_size_override("font_size", font_sz)
	global_position = start_pos - Vector2(120, 20)
	scale = Vector2(0.55, 0.55)
	pivot_offset = Vector2(120, 18)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y - 54.0, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.38).set_delay(0.42)
	tw.chain().tween_callback(queue_free)
