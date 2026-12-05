extends PanelContainer
class_name CookingStation
## Interactive street-food cooking station (Masala Chai Kettle, Samosa Kadai, or Pani Puri Chaat).

signal dish_produced(dish_type: int, quality: String, count: int, origin_pos: Vector2)
signal station_feedback(text: String, color: Color, origin_pos: Vector2)
signal station_burnt(origin_pos: Vector2)

enum Kind {
	CHAI = 0,
	SAMOSA = 1,
	PANIPURI = 2,
}

enum State {
	IDLE,
	COOKING,
	STEP_1, # Pani Puri stuffed
	POURING, # Brief finish animation
	BURNT,
}

const SHEET_PATHS := {
	Kind.CHAI: "res://assets/sprites/kettle_sheet_3x1.png",
	Kind.SAMOSA: "res://assets/sprites/kadai_sheet_4x1.png",
	Kind.PANIPURI: "res://assets/sprites/chaat_tray_sheet_3x1.png",
}

const SHEET_COLS := {
	Kind.CHAI: 3,
	Kind.SAMOSA: 4,
	Kind.PANIPURI: 3,
}

const STATION_TITLES := {
	Kind.CHAI: "MASALA CHAI",
	Kind.SAMOSA: "SAMOSA KADAI",
	Kind.PANIPURI: "PANI PURI",
}

@export var station_kind: int = Kind.CHAI
@export var key_hint: String = "1 / Q"

var state: int = State.IDLE
var progress: float = 0.0
var fever_active: bool = false
var current_combo: int = 1
var _step_timer: float = 0.0
var _pour_timer: float = 0.0
var _debounce_timer: float = 0.0
var _atlas_tex: AtlasTexture
var _frame_w: int = 256
var _frame_h: int = 256
var _base_scale := Vector2.ONE

@onready var title_label: Label = $VBox/HeaderRow/TitleLabel
@onready var key_badge: Label = $VBox/HeaderRow/KeyBadge
@onready var sprite_rect: TextureRect = $VBox/SpriteBox/SpriteRect
@onready var particles: CPUParticles2D = $VBox/SpriteBox/Particles
@onready var timing_bar: Control = $VBox/TimingBar
@onready var status_label: Label = $VBox/StatusLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = size * 0.5
	_setup_visuals()
	_refresh_ui()
	timing_bar.draw.connect(_on_timing_bar_draw)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _setup_visuals() -> void:
	title_label.text = STATION_TITLES.get(station_kind, "STATION")
	key_badge.text = key_hint
	var tex: Texture2D = load(SHEET_PATHS[station_kind])
	var cols: int = int(SHEET_COLS[station_kind])
	_frame_w = int(tex.get_width() / cols)
	_frame_h = tex.get_height()
	_atlas_tex = AtlasTexture.new()
	_atlas_tex.atlas = tex
	_atlas_tex.region = Rect2(0, 0, _frame_w, _frame_h)
	sprite_rect.texture = _atlas_tex

	# Configure station particles color
	if station_kind == Kind.CHAI:
		particles.color = Color(1.0, 0.96, 0.88, 0.72)
		particles.direction = Vector2(0, -1)
		particles.initial_velocity_min = 24.0
		particles.initial_velocity_max = 46.0
	elif station_kind == Kind.SAMOSA:
		particles.color = Color(1.0, 0.82, 0.25, 0.85)
		particles.direction = Vector2(0, -1)
		particles.initial_velocity_min = 18.0
		particles.initial_velocity_max = 42.0
	else:
		particles.color = Color(0.28, 0.92, 0.45, 0.85)
		particles.direction = Vector2(0, -1)
		particles.initial_velocity_min = 30.0
		particles.initial_velocity_max = 60.0
	particles.emitting = false


func _set_frame(idx: int) -> void:
	if _atlas_tex == null:
		return
	var cols: int = int(SHEET_COLS[station_kind])
	var clamped := clampi(idx, 0, cols - 1)
	_atlas_tex.region = Rect2(clamped * _frame_w, 0, _frame_w, _frame_h)


func reset_station() -> void:
	state = State.IDLE
	progress = 0.0
	_step_timer = 0.0
	_pour_timer = 0.0
	_debounce_timer = 0.0
	particles.emitting = false
	_set_frame(0)
	_refresh_ui()
	timing_bar.queue_redraw()


func _process(delta: float) -> void:
	if _debounce_timer > 0.0:
		_debounce_timer -= delta

	if state == State.POURING:
		_pour_timer -= delta
		if _pour_timer <= 0.0:
			state = State.IDLE
			progress = 0.0
			particles.emitting = false
			_set_frame(0)
			_refresh_ui()
			timing_bar.queue_redraw()
		return

	if state == State.STEP_1:
		_step_timer += delta
		timing_bar.queue_redraw()
		return

	if state != State.COOKING:
		return

	var fever_mult := 1.85 if fever_active else 1.0

	if station_kind == Kind.CHAI:
		var spd := 0.48 * GameState.get_chai_speed_mult() * fever_mult
		progress += spd * delta
		if fever_active and progress >= 0.72:
			_finish_chai(true)
			return
		if progress >= 1.0:
			_finish_chai(false)
			return
		_refresh_ui()
		timing_bar.queue_redraw()

	elif station_kind == Kind.SAMOSA:
		if progress < 0.55:
			var raw_spd := 0.38 * fever_mult
			progress += raw_spd * delta
			if progress >= 0.55:
				_set_frame(2) # Golden-brown samosas!
				if fever_active:
					_finish_samosa(true)
					return
		else:
			if fever_active:
				# Never burn in Masala Fever; auto-plate golden!
				_finish_samosa(true)
				return
			var burn_spd := 0.36 / GameState.get_kadai_burn_slowdown()
			progress += burn_spd * delta
			if progress >= 1.0:
				state = State.BURNT
				progress = 1.0
				_set_frame(3)
				particles.color = Color(0.35, 0.32, 0.34, 0.75)
				particles.emitting = true
				SoundManager.play_sfx("burn")
				station_burnt.emit(_center_global())
				station_feedback.emit("BURNT! TOSS IT!", Color(1.0, 0.32, 0.28), _center_global())
		_refresh_ui()
		timing_bar.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		trigger_action()
	elif event is InputEventScreenTouch and event.pressed:
		accept_event()
		trigger_action()


func trigger_action() -> void:
	if _debounce_timer > 0.0:
		return
	_debounce_timer = 0.08
	_pulse_card()

	match station_kind:
		Kind.CHAI:
			_handle_chai_action()
		Kind.SAMOSA:
			_handle_samosa_action()
		Kind.PANIPURI:
			_handle_panipuri_action()


func _handle_chai_action() -> void:
	if state == State.IDLE or state == State.POURING:
		state = State.COOKING
		progress = 0.0
		_set_frame(1)
		particles.color = Color(1.0, 0.96, 0.88, 0.72)
		particles.emitting = true
		SoundManager.play_sfx("kettle_brew")
		_refresh_ui()
		timing_bar.queue_redraw()
	elif state == State.COOKING:
		if progress < 0.16:
			return # Prevent accidental instant double-tap
		var half_w := GameState.get_chai_sweet_half_width()
		var center := 0.72
		var is_perfect := absf(progress - center) <= half_w
		_finish_chai(is_perfect)


func _finish_chai(is_perfect: bool) -> void:
	state = State.POURING
	_pour_timer = 0.24
	_set_frame(2)
	particles.emitting = false
	var quality := "perfect" if is_perfect else "normal"
	if is_perfect:
		SoundManager.play_sfx("perfect_pour")
		station_feedback.emit("PERFECT POUR!", Color(1.0, 0.88, 0.25), _center_global())
	else:
		SoundManager.play_sfx("tap")
		station_feedback.emit("CHAI READY!", Color(0.98, 0.78, 0.45), _center_global())
	dish_produced.emit(GameState.Dish.CHAI, quality, 1, _center_global())
	_refresh_ui()
	timing_bar.queue_redraw()


func _handle_samosa_action() -> void:
	if state == State.IDLE or state == State.POURING:
		state = State.COOKING
		progress = 0.0
		_set_frame(1)
		particles.color = Color(1.0, 0.82, 0.25, 0.85)
		particles.emitting = true
		SoundManager.play_sfx("sizzle")
		_refresh_ui()
		timing_bar.queue_redraw()
	elif state == State.COOKING:
		if progress < 0.44:
			station_feedback.emit("STILL FRYING...", Color(1.0, 0.82, 0.35), _center_global())
			SoundManager.play_sfx("tap", 0.05, -4.0)
			return
		var is_perfect := progress >= 0.56 and progress <= 0.86
		_finish_samosa(is_perfect)
	elif state == State.BURNT:
		state = State.IDLE
		progress = 0.0
		particles.emitting = false
		_set_frame(0)
		SoundManager.play_sfx("tap")
		station_feedback.emit("CLEANED!", Color(0.75, 0.9, 1.0), _center_global())
		_refresh_ui()
		timing_bar.queue_redraw()


func _finish_samosa(is_perfect: bool) -> void:
	state = State.IDLE
	progress = 0.0
	particles.emitting = false
	_set_frame(0)
	var count := 1
	if is_perfect and randf() < GameState.get_kadai_double_chance():
		count = 2
	var quality := "perfect" if is_perfect else "normal"
	SoundManager.play_sfx("samosa_plate")
	if count > 1:
		station_feedback.emit("TWIN GOLDEN x2!", Color(1.0, 0.92, 0.22), _center_global())
	elif is_perfect:
		station_feedback.emit("CRISPY GOLDEN!", Color(1.0, 0.86, 0.25), _center_global())
	else:
		station_feedback.emit("SAMOSA PLATED!", Color(0.98, 0.78, 0.42), _center_global())
	dish_produced.emit(GameState.Dish.SAMOSA, quality, count, _center_global())
	_refresh_ui()
	timing_bar.queue_redraw()


func _handle_panipuri_action() -> void:
	if state == State.IDLE or state == State.POURING:
		if fever_active or GameState.has_panipuri_express(current_combo):
			_finish_panipuri(true)
			return
		state = State.STEP_1
		_step_timer = 0.0
		_set_frame(1)
		particles.color = Color(0.95, 0.85, 0.45, 0.85)
		particles.emitting = true
		SoundManager.play_sfx("pani_stuff")
		_refresh_ui()
		timing_bar.queue_redraw()
	elif state == State.STEP_1:
		var is_perfect := _step_timer <= 1.25
		_finish_panipuri(is_perfect)


func _finish_panipuri(is_perfect: bool) -> void:
	state = State.POURING
	_pour_timer = 0.20
	_set_frame(2)
	particles.color = Color(0.28, 0.94, 0.48, 0.9)
	particles.emitting = true
	SoundManager.play_sfx("pani_serve")
	var quality := "perfect" if is_perfect else "normal"
	if is_perfect:
		station_feedback.emit("SNAPPY CHAAT!", Color(0.45, 1.0, 0.58), _center_global())
	else:
		station_feedback.emit("PANI PURI!", Color(0.65, 0.98, 0.65), _center_global())
	dish_produced.emit(GameState.Dish.PANIPURI, quality, 1, _center_global())
	_refresh_ui()
	timing_bar.queue_redraw()


func _refresh_ui() -> void:
	match station_kind:
		Kind.CHAI:
			if state == State.IDLE:
				status_label.text = "TAP TO BREW"
				status_label.modulate = Color(1.0, 0.92, 0.75)
			elif state == State.COOKING:
				var half_w := GameState.get_chai_sweet_half_width()
				if absf(progress - 0.72) <= half_w:
					status_label.text = "POUR NOW!"
					status_label.modulate = Color(1.0, 0.92, 0.25)
				else:
					status_label.text = "BREWING..."
					status_label.modulate = Color(0.95, 0.88, 0.75)
			elif state == State.POURING:
				status_label.text = "POURING!"
				status_label.modulate = Color(1.0, 0.9, 0.35)
		Kind.SAMOSA:
			if state == State.IDLE:
				status_label.text = "DROP SAMOSAS"
				status_label.modulate = Color(1.0, 0.92, 0.75)
			elif state == State.COOKING:
				if progress < 0.55:
					status_label.text = "SIZZLING..."
					status_label.modulate = Color(0.96, 0.85, 0.68)
				elif progress <= 0.87:
					status_label.text = "PLATE GOLDEN!"
					status_label.modulate = Color(1.0, 0.92, 0.22)
				else:
					status_label.text = "HURRY! BURNING!"
					status_label.modulate = Color(1.0, 0.36, 0.28)
			elif state == State.BURNT:
				status_label.text = "BURNT! TAP TOSS"
				status_label.modulate = Color(1.0, 0.32, 0.28)
		Kind.PANIPURI:
			if state == State.IDLE:
				if fever_active or GameState.has_panipuri_express(current_combo):
					status_label.text = "1-TAP EXPRESS!"
					status_label.modulate = Color(0.5, 1.0, 0.62)
				else:
					status_label.text = "1. STUFF PURIS"
					status_label.modulate = Color(1.0, 0.92, 0.75)
			elif state == State.STEP_1:
				status_label.text = "2. SPLASH PANI!"
				status_label.modulate = Color(0.45, 1.0, 0.58)
			elif state == State.POURING:
				status_label.text = "SERVED!"
				status_label.modulate = Color(0.5, 1.0, 0.6)


func _on_timing_bar_draw() -> void:
	var r := Rect2(Vector2.ZERO, timing_bar.size)
	if r.size.x <= 4.0 or r.size.y <= 4.0:
		return

	# Track background
	timing_bar.draw_rect(r, Color(0.08, 0.03, 0.10, 0.95), true)
	timing_bar.draw_rect(r, Color(0.96, 0.70, 0.22, 0.7), false, 2.0)

	if station_kind == Kind.CHAI:
		var half_w := GameState.get_chai_sweet_half_width()
		var s0 := clampf(0.72 - half_w, 0.0, 1.0)
		var s1 := clampf(0.72 + half_w, 0.0, 1.0)
		var sweet_rect := Rect2(s0 * r.size.x, 2, (s1 - s0) * r.size.x, r.size.y - 4)
		timing_bar.draw_rect(sweet_rect, Color(1.0, 0.84, 0.18, 0.42), true)
		if state == State.COOKING:
			var fill_w := clampf(progress, 0.0, 1.0) * r.size.x
			var col := Color(1.0, 0.88, 0.22) if (progress >= s0 and progress <= s1) else Color(0.92, 0.48, 0.14)
			timing_bar.draw_rect(Rect2(2, 3, maxf(0.0, fill_w - 4), r.size.y - 6), col, true)
			timing_bar.draw_rect(Rect2(clampf(fill_w - 2.0, 1.0, r.size.x - 4.0), 0, 4, r.size.y), Color.WHITE, true)

	elif station_kind == Kind.SAMOSA:
		# Golden zone: 0.55..0.87, Danger: 0.87..1.0
		var gold_rect := Rect2(0.55 * r.size.x, 2, 0.32 * r.size.x, r.size.y - 4)
		var danger_rect := Rect2(0.87 * r.size.x, 2, 0.13 * r.size.x, r.size.y - 4)
		timing_bar.draw_rect(gold_rect, Color(1.0, 0.82, 0.15, 0.42), true)
		timing_bar.draw_rect(danger_rect, Color(0.95, 0.20, 0.18, 0.45), true)
		if state == State.COOKING or state == State.BURNT:
			var fill_w := clampf(progress, 0.0, 1.0) * r.size.x
			var col := Color(0.94, 0.68, 0.32)
			if progress >= 0.87:
				col = Color(1.0, 0.24, 0.22)
			elif progress >= 0.55:
				col = Color(1.0, 0.88, 0.18)
			timing_bar.draw_rect(Rect2(2, 3, maxf(0.0, fill_w - 4), r.size.y - 6), col, true)
			timing_bar.draw_rect(Rect2(clampf(fill_w - 2.0, 1.0, r.size.x - 4.0), 0, 4, r.size.y), Color.WHITE, true)

	elif station_kind == Kind.PANIPURI:
		var half := (r.size.x - 6.0) * 0.5
		var seg1 := Rect2(3, 3, half - 2, r.size.y - 6)
		var seg2 := Rect2(5 + half, 3, half - 2, r.size.y - 6)
		var c1 := Color(0.96, 0.72, 0.22) if (state == State.STEP_1 or state == State.POURING) else Color(0.25, 0.16, 0.28, 0.8)
		var c2 := Color(0.25, 0.92, 0.48) if state == State.POURING else Color(0.25, 0.16, 0.28, 0.8)
		timing_bar.draw_rect(seg1, c1, true)
		timing_bar.draw_rect(seg2, c2, true)


func _pulse_card() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.96, 0.96), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _center_global() -> Vector2:
	return global_position + size * 0.5
