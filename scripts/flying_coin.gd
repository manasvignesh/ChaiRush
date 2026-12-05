extends TextureRect
class_name FlyingItem
## Visual flying dish or Rupee coin arcing cleanly across the stall.


func fly(tex: Texture2D, from_pos: Vector2, to_pos: Vector2, icon_size: float = 48.0, duration: float = 0.26) -> void:
	texture = tex
	custom_minimum_size = Vector2(icon_size, icon_size)
	size = Vector2(icon_size, icon_size)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	global_position = from_pos - Vector2(icon_size, icon_size) * 0.5

	var mid := (from_pos + to_pos) * 0.5 - Vector2(0, 48.0) - Vector2(icon_size, icon_size) * 0.5
	var end_p := to_pos - Vector2(icon_size, icon_size) * 0.5

	var tw := create_tween()
	tw.tween_property(self, "global_position", mid, duration * 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", end_p, duration * 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector2(0.7, 0.7), duration * 0.52)
	tw.tween_callback(queue_free)
