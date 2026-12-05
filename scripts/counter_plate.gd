extends PanelContainer
class_name CounterPlate
## Serving counter slot holding a prepared dish ready to auto-serve on click or Space.

signal plate_clicked(plate_index: int)

@export var plate_index: int = 0

var has_dish: bool = false
var dish_type: int = 0
var quality: String = "normal"

var _bob_t: float = 0.0
var _matching_customer: bool = false

@onready var dish_rect: TextureRect = $Box/DishRect
@onready var star_badge: Label = $Box/StarBadge


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = size * 0.5
	clear_plate()


func set_dish(d_type: int, d_quality: String) -> void:
	has_dish = true
	dish_type = d_type
	quality = d_quality
	dish_rect.texture = load(GameState.DISH_TEXTURES[d_type])
	dish_rect.visible = true
	star_badge.visible = (d_quality == "perfect")
	scale = Vector2(0.75, 0.75)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func clear_plate() -> void:
	has_dish = false
	dish_rect.visible = false
	star_badge.visible = false
	_matching_customer = false
	modulate = Color(1, 1, 1, 0.65)
	dish_rect.position = Vector2.ZERO


func set_customer_match(matches: bool) -> void:
	_matching_customer = matches
	if not has_dish:
		modulate = Color(1, 1, 1, 0.65)
		return
	modulate = Color(1.12, 1.08, 0.85, 1.0) if matches else Color(1, 1, 1, 1.0)


func _process(delta: float) -> void:
	if has_dish and _matching_customer:
		_bob_t += delta
		dish_rect.position.y = sin(_bob_t * 8.5) * 3.0
	else:
		dish_rect.position.y = 0.0


func _gui_input(event: InputEvent) -> void:
	if not has_dish:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		plate_clicked.emit(plate_index)
	elif event is InputEventScreenTouch and event.pressed:
		accept_event()
		plate_clicked.emit(plate_index)
