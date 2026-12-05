extends Control
class_name CustomerSlot
## Customer counter slot with VIP archetypes, expressive sprites, order bubble, and patience bar.

signal customer_clicked(slot_index: int)
signal customer_expired(slot_index: int)

enum Archetype {
	REGULAR = 0,
	FOOD_CRITIC = 1,
	COMMUTER = 2,
	FAMILY_GROUP = 3,
}

const REGULAR_SHEETS := [
	"res://assets/sprites/customer_student_3x1.png",
	"res://assets/sprites/customer_auntie_3x1.png",
	"res://assets/sprites/customer_uncle_3x1.png",
	"res://assets/sprites/customer_foodie_3x1.png",
]

const CRITIC_SHEET := "res://assets/sprites/customer_critic_3x1.png"
const COMMUTER_SHEET := "res://assets/sprites/customer_commuter_3x1.png"
const FAMILY_SHEET := "res://assets/sprites/customer_family_3x1.png"
const CROWN_TEX := preload("res://assets/sprites/icon_crown.png")

const COMMUTER_FAST_THRESHOLD := 0.52

@export var slot_index: int = 0

var active: bool = false
var leaving: bool = false
var archetype: int = Archetype.REGULAR
var orders: Array[int] = []
var fulfilled: Array[bool] = []
var max_patience: float = 16.0
var patience: float = 16.0
var patience_decay_rate: float = 1.0
var event_tag_text: String = ""

var _atlas_tex: AtlasTexture
var _frame_w: int = 384
var _frame_h: int = 384
var _bob_time: float = 0.0
var _pulse_tween: Tween
var _char_base_y: float = 94.0
var _bubble_style: StyleBoxFlat
var _badge_style: StyleBoxFlat

@onready var root_holder: Control = $Holder
@onready var char_rect: TextureRect = $Holder/CharacterRect
@onready var bubble: PanelContainer = $Holder/OrderBubble
@onready var badge_row: HBoxContainer = $Holder/OrderBubble/VBox/BadgeRow
@onready var archetype_badge: Label = $Holder/OrderBubble/VBox/BadgeRow/ArchetypeBadge
@onready var bonus_tag: Label = $Holder/OrderBubble/VBox/BonusTag
@onready var items_row: HBoxContainer = $Holder/OrderBubble/VBox/ItemsRow
@onready var patience_bar: ProgressBar = $Holder/OrderBubble/VBox/PatienceBar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	root_holder.visible = false
	_atlas_tex = AtlasTexture.new()
	char_rect.texture = _atlas_tex
	_char_base_y = char_rect.position.y
	# Duplicate styles per slot so VIP colors don't bleed across slots
	var base_bubble := bubble.get_theme_stylebox("panel") as StyleBoxFlat
	if base_bubble != null:
		_bubble_style = base_bubble.duplicate() as StyleBoxFlat
		bubble.add_theme_stylebox_override("panel", _bubble_style)
	var base_badge := archetype_badge.get_theme_stylebox("normal") as StyleBoxFlat
	if base_badge != null:
		_badge_style = base_badge.duplicate() as StyleBoxFlat
		archetype_badge.add_theme_stylebox_override("normal", _badge_style)


func spawn_customer(char_idx: int, new_orders: Array[int], base_patience: float, p_archetype: int = Archetype.REGULAR, p_event_tag: String = "") -> void:
	active = true
	leaving = false
	archetype = p_archetype
	orders = new_orders.duplicate()
	fulfilled.clear()
	for _i in range(orders.size()):
		fulfilled.append(false)

	max_patience = base_patience * GameState.get_patience_mult()
	patience = max_patience
	event_tag_text = p_event_tag

	# Set decay rate per archetype + Patience Incense upgrade
	var base_decay := GameState.get_patience_decay_mult()
	if archetype == Archetype.FOOD_CRITIC:
		patience_decay_rate = 1.28 * base_decay
	elif archetype == Archetype.COMMUTER:
		patience_decay_rate = 1.08 * base_decay
	elif archetype == Archetype.FAMILY_GROUP:
		patience_decay_rate = 0.94 * base_decay
	else:
		patience_decay_rate = 1.0 * base_decay

	var sheet_path: String
	match archetype:
		Archetype.FOOD_CRITIC:
			sheet_path = CRITIC_SHEET
		Archetype.COMMUTER:
			sheet_path = COMMUTER_SHEET
		Archetype.FAMILY_GROUP:
			sheet_path = FAMILY_SHEET
		_:
			sheet_path = REGULAR_SHEETS[char_idx % REGULAR_SHEETS.size()]

	var tex: Texture2D = load(sheet_path)
	_frame_w = int(tex.get_width() / 3)
	_frame_h = tex.get_height()
	_atlas_tex.atlas = tex
	_set_pose(0)

	_apply_archetype_styling()
	_rebuild_order_icons()
	_update_patience_visuals()

	root_holder.visible = true
	root_holder.modulate = Color(1, 1, 1, 0)
	root_holder.position = Vector2(0, 42)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(root_holder, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root_holder, "modulate:a", 1.0, 0.20)


func _apply_archetype_styling() -> void:
	match archetype:
		Archetype.FOOD_CRITIC:
			badge_row.visible = true
			archetype_badge.text = "★ FOOD CRITIC ★"
			if _badge_style != null:
				_badge_style.bg_color = Color(0.68, 0.10, 0.24, 1.0)
			if _bubble_style != null:
				_bubble_style.bg_color = Color(1.0, 0.95, 0.78, 0.99)
				_bubble_style.border_color = Color(0.92, 0.65, 0.08, 1.0)
			bonus_tag.visible = true
			bonus_tag.text = "PERFECT = 2.5x ₹ + FEVER!"
			bonus_tag.add_theme_color_override("font_color", Color(0.76, 0.12, 0.20, 1.0))
		Archetype.COMMUTER:
			badge_row.visible = true
			archetype_badge.text = "⚡ CHAI COMMUTER"
			if _badge_style != null:
				_badge_style.bg_color = Color(0.06, 0.52, 0.68, 1.0)
			if _bubble_style != null:
				_bubble_style.bg_color = Color(0.92, 0.98, 1.0, 0.98)
				_bubble_style.border_color = Color(0.08, 0.68, 0.84, 1.0)
			bonus_tag.visible = true
			bonus_tag.text = "FAST SERVE +50%!"
			bonus_tag.add_theme_color_override("font_color", Color(0.04, 0.45, 0.62, 1.0))
		Archetype.FAMILY_GROUP:
			badge_row.visible = true
			archetype_badge.text = "★ GROUP COMBO"
			if _badge_style != null:
				_badge_style.bg_color = Color(0.56, 0.16, 0.72, 1.0)
			if _bubble_style != null:
				_bubble_style.bg_color = Color(0.99, 0.94, 1.0, 0.98)
				_bubble_style.border_color = Color(0.72, 0.24, 0.86, 1.0)
			bonus_tag.visible = true
			bonus_tag.text = "2-DISH BONUS +₹65!"
			bonus_tag.add_theme_color_override("font_color", Color(0.54, 0.12, 0.66, 1.0))
		_:
			if _bubble_style != null:
				_bubble_style.bg_color = Color(0.99, 0.96, 0.89, 0.98)
				_bubble_style.border_color = Color(0.86, 0.44, 0.08, 1.0)
			if not event_tag_text.is_empty():
				badge_row.visible = true
				archetype_badge.text = event_tag_text
				if _badge_style != null:
					_badge_style.bg_color = Color(0.88, 0.28, 0.12, 1.0)
			else:
				badge_row.visible = false
			if orders.size() > 1:
				bonus_tag.visible = true
				bonus_tag.text = "COMBO +₹30!"
				bonus_tag.add_theme_color_override("font_color", Color(0.75, 0.34, 0.04, 1.0))
			else:
				bonus_tag.visible = false


func _set_pose(idx: int) -> void:
	if _atlas_tex == null or _atlas_tex.atlas == null:
		return
	var clamped := clampi(idx, 0, 2)
	_atlas_tex.region = Rect2(clamped * _frame_w, 0, _frame_w, _frame_h)


func _rebuild_order_icons() -> void:
	for c in items_row.get_children():
		c.queue_free()

	for i in range(orders.size()):
		var dish: int = orders[i]
		var box := Control.new()
		box.custom_minimum_size = Vector2(46, 46)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var icon := TextureRect.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = load(GameState.DISH_TEXTURES[dish])
		if fulfilled[i]:
			icon.modulate = Color(0.55, 1.0, 0.65, 0.45)
		box.add_child(icon)

		# Food Critic crown badge on unfulfilled dishes
		if archetype == Archetype.FOOD_CRITIC and not fulfilled[i]:
			var crown := TextureRect.new()
			crown.custom_minimum_size = Vector2(18, 18)
			crown.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			crown.offset_left = -16.0
			crown.offset_top = -3.0
			crown.offset_right = 2.0
			crown.offset_bottom = 15.0
			crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
			crown.texture = CROWN_TEX
			box.add_child(crown)

		if fulfilled[i]:
			var done_lbl := Label.new()
			done_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			done_lbl.text = "✓"
			done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			done_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			done_lbl.add_theme_font_size_override("font_size", 26)
			done_lbl.add_theme_color_override("font_color", Color(0.25, 1.0, 0.45))
			done_lbl.add_theme_constant_override("outline_size", 4)
			done_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(done_lbl)

		items_row.add_child(box)


func wants_dish(dish_type: int) -> bool:
	if not active or leaving:
		return false
	for i in range(orders.size()):
		if not fulfilled[i] and orders[i] == dish_type:
			return true
	return false


func get_urgency_ratio() -> float:
	if max_patience <= 0.0:
		return 0.0
	return patience / max_patience


func is_commuter_fast_active() -> bool:
	return archetype == Archetype.COMMUTER and get_urgency_ratio() >= COMMUTER_FAST_THRESHOLD


func fulfill_dish(dish_type: int) -> Dictionary:
	# Returns {"accepted": bool, "completed_order": bool, "archetype": int, "speed_bonus": bool, "urgency_ratio": float}
	if not active or leaving:
		return {"accepted": false, "completed_order": false, "archetype": archetype, "speed_bonus": false, "urgency_ratio": 0.0}

	var matched_idx := -1
	for i in range(orders.size()):
		if not fulfilled[i] and orders[i] == dish_type:
			matched_idx = i
			break

	if matched_idx < 0:
		return {"accepted": false, "completed_order": false, "archetype": archetype, "speed_bonus": false, "urgency_ratio": 0.0}

	var urgency_before := get_urgency_ratio()
	var fast_bonus := (archetype == Archetype.COMMUTER and urgency_before >= COMMUTER_FAST_THRESHOLD)

	fulfilled[matched_idx] = true
	patience = minf(max_patience, patience + max_patience * 0.22)
	_rebuild_order_icons()
	_bounce_happy()

	var all_done := true
	for f in fulfilled:
		if not f:
			all_done = false
			break

	if all_done:
		leaving = true
		active = false
		_set_pose(2) # Delighted!
		_play_leave_animation(true)
		return {"accepted": true, "completed_order": true, "archetype": archetype, "speed_bonus": fast_bonus, "urgency_ratio": urgency_before}

	return {"accepted": true, "completed_order": false, "archetype": archetype, "speed_bonus": fast_bonus, "urgency_ratio": urgency_before}


func set_highlighted(highlight: bool) -> void:
	if highlight and active and not leaving:
		bubble.self_modulate = Color(1.18, 1.12, 0.78)
	else:
		bubble.self_modulate = Color.WHITE


func _process(delta: float) -> void:
	if not active or leaving:
		return

	_bob_time += delta
	patience -= delta * patience_decay_rate
	_update_patience_visuals()

	# Live commuter speed bonus tag update
	if archetype == Archetype.COMMUTER and bonus_tag.visible:
		if get_urgency_ratio() >= COMMUTER_FAST_THRESHOLD:
			bonus_tag.text = "FAST SERVE +50%!"
			bonus_tag.add_theme_color_override("font_color", Color(0.04, 0.48, 0.65, 1.0))
		else:
			bonus_tag.text = "SPEED WINDOW MISSED"
			bonus_tag.add_theme_color_override("font_color", Color(0.55, 0.48, 0.46, 1.0))

	var ratio := get_urgency_ratio()
	if ratio <= 0.50:
		_set_pose(1) # Impatient
		var shake_amp := 3.5 if ratio <= 0.25 else 1.5
		char_rect.position.x = sin(_bob_time * 18.0) * shake_amp
	else:
		_set_pose(0) # Eager
		char_rect.position.x = 0.0
		char_rect.position.y = _char_base_y + sin(_bob_time * 3.5 + float(slot_index)) * 2.5

	if patience <= 0.0:
		active = false
		leaving = true
		_set_pose(1)
		_play_leave_animation(false)
		customer_expired.emit(slot_index)


func _update_patience_visuals() -> void:
	var ratio := clampf(get_urgency_ratio(), 0.0, 1.0)
	patience_bar.value = ratio * 100.0
	if ratio > 0.55:
		patience_bar.modulate = Color(0.32, 0.95, 0.42)
	elif ratio > 0.26:
		patience_bar.modulate = Color(1.0, 0.80, 0.16)
	else:
		var flash := 0.7 + 0.3 * sin(_bob_time * 14.0)
		patience_bar.modulate = Color(1.0, 0.24 * flash, 0.22 * flash)


func _bounce_happy() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(root_holder, "scale", Vector2(1.07, 1.07), 0.07)
	_pulse_tween.tween_property(root_holder, "scale", Vector2.ONE, 0.12)


func _play_leave_animation(happy: bool) -> void:
	var tw := create_tween()
	if happy:
		tw.tween_interval(0.34)
		tw.tween_property(root_holder, "position:y", -18.0, 0.10)
	else:
		tw.tween_property(root_holder, "modulate", Color(1.0, 0.45, 0.45, 1.0), 0.12)
	tw.set_parallel(true)
	tw.tween_property(root_holder, "modulate:a", 0.0, 0.22)
	tw.tween_property(root_holder, "position:y", 38.0, 0.22)
	tw.chain().tween_callback(func() -> void:
		root_holder.visible = false
		root_holder.position = Vector2.ZERO
		root_holder.modulate = Color.WHITE
		char_rect.position = Vector2(0, _char_base_y)
		leaving = false
	)


func _gui_input(event: InputEvent) -> void:
	if not active or leaving:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		customer_clicked.emit(slot_index)
	elif event is InputEventScreenTouch and event.pressed:
		accept_event()
		customer_clicked.emit(slot_index)


func get_serve_target_pos() -> Vector2:
	return bubble.global_position + bubble.size * 0.5
