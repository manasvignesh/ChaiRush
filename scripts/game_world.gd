extends Control
## Active arcade gameplay loop for Chai Rush Blitz (Shift Mode & Endless Rush Mode).

const POPUP_SCENE := preload("res://scenes/floating_popup.tscn")
const FLY_SCENE := preload("res://scenes/flying_coin.tscn")
const RUPEE_TEX := preload("res://assets/sprites/icon_rupee.png")

enum RushEvent {
	NONE = 0,
	MONSOON = 1,
	FESTIVAL = 2,
	LUNCH_BLITZ = 3,
}

@onready var play_root: Control = $Playfield
@onready var event_tint: ColorRect = $EventTint
@onready var rain_particles: CPUParticles2D = $RainParticles
@onready var fever_border: ColorRect = $FeverBorder
@onready var fever_confetti: CPUParticles2D = $FeverConfetti
@onready var customers_row: HBoxContainer = $Playfield/StallMargin/StallVBox/CustomersRow
@onready var plates_row: HBoxContainer = $Playfield/StallMargin/StallVBox/CounterShelf/CounterRow/PlatesRow
@onready var serve_all_btn: Button = $Playfield/StallMargin/StallVBox/CounterShelf/CounterRow/ServeAllBtn
@onready var stations_row: HBoxContainer = $Playfield/StallMargin/StallVBox/StationsRow
@onready var effects_layer: Control = $EffectsLayer/EffectsRoot

# HUD nodes
@onready var rupees_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/LeftGroup/RupeePill/Row/RupeeValue
@onready var high_score_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/LeftGroup/HighPill/HighValue
@onready var hearts_row: HBoxContainer = $HUDLayer/HUDMargin/HUDVBox/TopHUD/LeftGroup/HeartsPill/HeartsRow
@onready var timer_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/LeftGroup/TimerPill/TimerValue
@onready var wave_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/CenterGroup/TopMetaRow/WaveBadge
@onready var combo_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/CenterGroup/TopMetaRow/ComboBadge
@onready var fever_bar: ProgressBar = $HUDLayer/HUDMargin/HUDVBox/TopHUD/CenterGroup/FeverRow/FeverBar
@onready var fever_label: Label = $HUDLayer/HUDMargin/HUDVBox/TopHUD/CenterGroup/FeverRow/FeverLabel
@onready var mute_btn: Button = $HUDLayer/HUDMargin/HUDVBox/TopHUD/RightGroup/MuteBtn
@onready var pause_btn: Button = $HUDLayer/HUDMargin/HUDVBox/TopHUD/RightGroup/PauseBtn
@onready var event_banner: Label = $HUDLayer/HUDMargin/HUDVBox/BannerRow/EventBanner
@onready var mission_toast: PanelContainer = $HUDLayer/HUDMargin/HUDVBox/BannerRow/MissionToast
@onready var mission_toast_lbl: Label = $HUDLayer/HUDMargin/HUDVBox/BannerRow/MissionToast/Row/Lbl

# Pause overlay
@onready var pause_overlay: CanvasLayer = $PauseOverlay
@onready var pause_missions_vbox: VBoxContainer = $PauseOverlay/Center/PauseCard/VBox/MissionsPanel/MissionsVBox
@onready var resume_btn: Button = $PauseOverlay/Center/PauseCard/VBox/ResumeBtn
@onready var restart_btn: Button = $PauseOverlay/Center/PauseCard/VBox/RestartBtn
@onready var menu_btn: Button = $PauseOverlay/Center/PauseCard/VBox/MenuBtn

var customers: Array[CustomerSlot] = []
var plates: Array[CounterPlate] = []
var stations: Array[CookingStation] = []

var rupees: int = 0
var dishes_served: int = 0
var perfects_count: int = 0
var hearts: int = 3
var max_hearts: int = 3

var combo_count: int = 0
var combo_mult: int = 1
var max_combo_reached: int = 1
var combo_timer: float = 0.0
const COMBO_WINDOW := 5.8

var fever_charge: float = 0.0
var fever_active: bool = false
var fever_timer: float = 0.0

var elapsed_time: float = 0.0
var shift_time_left: float = GameState.SHIFT_DURATION
var wave: int = 1
var spawn_timer: float = 0.6

# Mid-shift dynamic events
var active_event: int = RushEvent.NONE
var event_timer: float = 0.0
var next_event_in: float = 16.0
var _last_event: int = RushEvent.NONE
var _event_banner_style: StyleBoxFlat

var _mission_toast_timer: float = 0.0
var _shake_amount: float = 0.0
var _ending_shift: bool = false
var _last_char_idx: int = -1


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	SoundManager.set_fever_music(false)
	pause_overlay.visible = false
	get_tree().paused = false

	var base_banner := event_banner.get_theme_stylebox("normal") as StyleBoxFlat
	if base_banner != null:
		_event_banner_style = base_banner.duplicate() as StyleBoxFlat
		event_banner.add_theme_stylebox_override("normal", _event_banner_style)

	for child in customers_row.get_children():
		if child is CustomerSlot:
			customers.append(child)
			child.customer_clicked.connect(_on_customer_clicked)
			child.customer_expired.connect(_on_customer_expired)

	for child in plates_row.get_children():
		if child is CounterPlate:
			plates.append(child)
			child.plate_clicked.connect(_on_plate_clicked)

	for child in stations_row.get_children():
		if child is CookingStation:
			stations.append(child)
			child.dish_produced.connect(_on_dish_produced)
			child.station_feedback.connect(_on_station_feedback)
			child.station_burnt.connect(_on_station_burnt)

	serve_all_btn.pressed.connect(_on_serve_all_pressed)
	mute_btn.pressed.connect(_on_mute_pressed)
	pause_btn.pressed.connect(_toggle_pause)
	resume_btn.pressed.connect(_toggle_pause)
	restart_btn.pressed.connect(_on_restart_pressed)
	menu_btn.pressed.connect(_on_menu_pressed)
	GameState.mission_completed.connect(_on_mission_completed)

	shift_time_left = GameState.SHIFT_DURATION
	_refresh_hud()
	# Spawn 2 welcoming customers right away!
	_spawn_customer_now()
	_spawn_customer_now()


func _exit_tree() -> void:
	if GameState.mission_completed.is_connected(_on_mission_completed):
		GameState.mission_completed.disconnect(_on_mission_completed)


func _unhandled_input(event: InputEvent) -> void:
	if _ending_shift:
		return
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return

	if event.is_action_pressed("station_1") and stations.size() >= 1:
		stations[0].trigger_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("station_2") and stations.size() >= 2:
		stations[1].trigger_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("station_3") and stations.size() >= 3:
		stations[2].trigger_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("serve_all"):
		_on_serve_all_pressed()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _ending_shift or get_tree().paused:
		return

	elapsed_time += delta
	_update_shift_timer(delta)
	if _ending_shift:
		return
	_update_shake(delta)
	_update_combo(delta)
	_update_fever(delta)
	_update_dynamic_event(delta)
	_update_mission_toast(delta)
	_update_spawner(delta)
	_update_match_highlights()


func _update_shift_timer(delta: float) -> void:
	if GameState.active_mode == GameState.GameMode.SHIFT:
		shift_time_left = maxf(0.0, shift_time_left - delta)
		_refresh_timer_label()
		if shift_time_left <= 0.0:
			# Shift survived! Award remaining-hearts bonus!
			var heart_bonus := hearts * 50
			if heart_bonus > 0:
				rupees += heart_bonus
				GameState.record_mission_event("shift_rupees", rupees, true)
				_spawn_popup("SHIFT COMPLETE! +₹%d BONUS!" % heart_bonus, Vector2(640, 220), Color(0.45, 1.0, 0.58), 34)
			else:
				_spawn_popup("SHIFT COMPLETE!", Vector2(640, 220), Color(1.0, 0.90, 0.28), 34)
			SoundManager.play_sfx("mission_done")
			_trigger_game_over(true)
	else:
		_refresh_timer_label()


func _refresh_timer_label() -> void:
	if GameState.active_mode == GameState.GameMode.SHIFT:
		var secs := ceili(shift_time_left)
		var mins := int(secs / 60)
		var rem := secs % 60
		timer_label.text = "SHIFT %d:%02d" % [mins, rem]
		if shift_time_left <= 12.0:
			var pulse := 0.55 + 0.45 * sin(elapsed_time * 10.0)
			timer_label.add_theme_color_override("font_color", Color(1.0, 0.35 * pulse + 0.15, 0.25))
		else:
			timer_label.add_theme_color_override("font_color", Color(0.48, 0.96, 1.0))
	else:
		var secs := int(elapsed_time)
		var mins := int(secs / 60)
		var rem := secs % 60
		timer_label.text = "∞ %d:%02d" % [mins, rem]
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.88))


func _update_shake(delta: float) -> void:
	if _shake_amount > 0.1:
		play_root.position = Vector2(
			randf_range(-_shake_amount, _shake_amount),
			randf_range(-_shake_amount, _shake_amount)
		)
		_shake_amount = lerpf(_shake_amount, 0.0, 12.0 * delta)
	else:
		_shake_amount = 0.0
		play_root.position = Vector2.ZERO


func _add_shake(amount: float) -> void:
	_shake_amount = minf(14.0, maxf(_shake_amount, amount))


func _update_combo(delta: float) -> void:
	if combo_count > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0
			combo_mult = 1
			_sync_station_state()
			_refresh_hud()


func _update_fever(delta: float) -> void:
	if fever_active:
		var total_dur := GameState.get_fever_duration()
		fever_timer -= delta
		fever_charge = maxf(0.0, (fever_timer / total_dur) * 100.0)
		var pulse := 0.35 + 0.25 * sin(elapsed_time * 12.0)
		fever_border.color = Color(1.0, 0.78, 0.12, pulse)
		if fever_timer <= 0.0:
			_end_fever()
		_refresh_hud()


func _start_fever() -> void:
	fever_active = true
	fever_timer = GameState.get_fever_duration()
	fever_charge = 100.0
	fever_border.visible = true
	fever_confetti.emitting = true
	SoundManager.set_fever_music(true)
	SoundManager.play_sfx("fever", 0.0, 2.0)
	_add_shake(9.0)
	_sync_station_state()
	GameState.record_mission_event("fever_triggers", 1)
	_spawn_popup("MASALA FEVER! 2x ₹!", Vector2(640, 250), Color(1.0, 0.92, 0.18), 38)
	_serve_all_matching_plates()
	_refresh_hud()


func _end_fever() -> void:
	fever_active = false
	fever_charge = 0.0
	fever_border.visible = false
	fever_confetti.emitting = false
	SoundManager.set_fever_music(false)
	_sync_station_state()
	_refresh_hud()


func _sync_station_state() -> void:
	for st in stations:
		st.fever_active = fever_active
		st.current_combo = combo_mult


func _update_dynamic_event(delta: float) -> void:
	if active_event != RushEvent.NONE:
		event_timer -= delta
		_refresh_event_banner()
		if event_timer <= 0.0:
			_end_dynamic_event()
	else:
		next_event_in -= delta
		if next_event_in <= 0.0:
			_trigger_random_event()


func _trigger_random_event() -> void:
	var options := [RushEvent.MONSOON, RushEvent.FESTIVAL, RushEvent.LUNCH_BLITZ]
	if _last_event in options and options.size() > 1:
		options.erase(_last_event)
	active_event = options[randi() % options.size()]
	_last_event = active_event

	match active_event:
		RushEvent.MONSOON:
			event_timer = 18.0
			rain_particles.emitting = true
			event_tint.color = Color(0.08, 0.24, 0.46, 0.22)
			event_tint.visible = true
			SoundManager.play_sfx("event_monsoon", 0.0, 1.5)
			_spawn_popup("MONSOON DOWNPOUR! Chai +50% Tips!", Vector2(640, 210), Color(0.55, 0.88, 1.0), 32)
		RushEvent.FESTIVAL:
			event_timer = 16.0
			rain_particles.emitting = false
			event_tint.color = Color(0.55, 0.30, 0.05, 0.16)
			event_tint.visible = true
			SoundManager.play_sfx("event_festival", 0.0, 1.5)
			_spawn_popup("FESTIVAL RUSH! 2x Fever Charge!", Vector2(640, 210), Color(1.0, 0.86, 0.22), 32)
		RushEvent.LUNCH_BLITZ:
			event_timer = 18.0
			rain_particles.emitting = false
			event_tint.color = Color(0.45, 0.08, 0.14, 0.15)
			event_tint.visible = true
			SoundManager.play_sfx("combo", 0.0, 1.5)
			_spawn_popup("LUNCHTIME BLITZ! Fast Crowd +25% Tips!", Vector2(640, 210), Color(1.0, 0.46, 0.34), 32)

	_refresh_event_banner()


func _end_dynamic_event() -> void:
	active_event = RushEvent.NONE
	rain_particles.emitting = false
	event_tint.visible = false
	event_banner.visible = false
	next_event_in = randf_range(20.0, 25.0)


func _refresh_event_banner() -> void:
	if active_event == RushEvent.NONE:
		event_banner.visible = false
		return
	event_banner.visible = true
	var t_str := "%.1fs" % maxf(0.0, event_timer)
	match active_event:
		RushEvent.MONSOON:
			event_banner.text = "MONSOON DOWNPOUR • Chai Orders Surge & +50%% Chai Tips! (%s)" % t_str
			if _event_banner_style != null:
				_event_banner_style.bg_color = Color(0.10, 0.40, 0.68, 0.96)
				_event_banner_style.border_color = Color(0.62, 0.92, 1.0, 1.0)
		RushEvent.FESTIVAL:
			event_banner.text = "FESTIVAL RUSH • Fever Meter Charges 2x Faster! (%s)" % t_str
			if _event_banner_style != null:
				_event_banner_style.bg_color = Color(0.72, 0.38, 0.04, 0.96)
				_event_banner_style.border_color = Color(1.0, 0.88, 0.28, 1.0)
		RushEvent.LUNCH_BLITZ:
			event_banner.text = "LUNCHTIME BLITZ • Rapid Crowd & +25%% All Tips! (%s)" % t_str
			if _event_banner_style != null:
				_event_banner_style.bg_color = Color(0.78, 0.16, 0.16, 0.96)
				_event_banner_style.border_color = Color(1.0, 0.82, 0.38, 1.0)


func _update_mission_toast(delta: float) -> void:
	if _mission_toast_timer > 0.0:
		_mission_toast_timer -= delta
		if _mission_toast_timer <= 0.0:
			mission_toast.visible = false


func _on_mission_completed(title: String, reward: int) -> void:
	if not is_inside_tree():
		return
	mission_toast_lbl.text = "MISSION DONE: %s (+₹%d!)" % [title, reward]
	mission_toast.visible = true
	_mission_toast_timer = 3.2
	SoundManager.play_sfx("mission_done", 0.02, 1.5)


func _update_spawner(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn_customer_now()
		var wave_step := 0.30 if GameState.active_mode == GameState.GameMode.ENDLESS else 0.24
		var min_interval := 0.78 if GameState.active_mode == GameState.GameMode.ENDLESS else 1.25
		var base_interval := maxf(min_interval, 2.95 - float(wave - 1) * wave_step)
		if active_event == RushEvent.LUNCH_BLITZ:
			base_interval *= 0.65
		elif active_event == RushEvent.MONSOON:
			base_interval *= 0.86
		spawn_timer = base_interval


func _has_active_critic() -> bool:
	for c in customers:
		if c.active and c.archetype == CustomerSlot.Archetype.FOOD_CRITIC:
			return true
	return false


func _pick_dish_for_spawn(archetype: int) -> int:
	if active_event == RushEvent.MONSOON and randf() < 0.72:
		return GameState.Dish.CHAI
	if archetype == CustomerSlot.Archetype.COMMUTER and randf() < 0.70:
		return GameState.Dish.CHAI
	return randi() % 3


func _spawn_customer_now() -> void:
	var max_slots := 3 if (wave == 1 and dishes_served < 3) else 4
	var free_slots: Array[CustomerSlot] = []
	for i in range(mini(max_slots, customers.size())):
		if not customers[i].active and not customers[i].leaving:
			free_slots.append(customers[i])

	if free_slots.is_empty():
		return

	var slot: CustomerSlot = free_slots[randi() % free_slots.size()]
	var char_idx := randi() % 4
	if char_idx == _last_char_idx:
		char_idx = (char_idx + 1) % 4
	_last_char_idx = char_idx

	# Pick customer archetype (keep first 2 welcoming spawns simple, then bring in VIPs!)
	var archetype := CustomerSlot.Archetype.REGULAR
	if dishes_served >= 2:
		var roll := randf()
		var vip_boost := minf(0.15, float(wave - 1) * 0.03)
		if roll < (0.18 + vip_boost * 0.4) and not _has_active_critic():
			archetype = CustomerSlot.Archetype.FOOD_CRITIC
		elif roll < (0.42 + vip_boost * 0.7):
			archetype = CustomerSlot.Archetype.COMMUTER
		elif roll < (0.64 + vip_boost):
			archetype = CustomerSlot.Archetype.FAMILY_GROUP

	var orders: Array[int] = [_pick_dish_for_spawn(archetype)]
	if archetype == CustomerSlot.Archetype.FAMILY_GROUP:
		# Family group always orders a 2-dish combo!
		var second_dish := _pick_dish_for_spawn(archetype)
		if randf() < 0.75:
			# Bias towards distinct dishes for fun street combo!
			second_dish = (orders[0] + 1 + (randi() % 2)) % 3
		orders.append(second_dish)
	elif archetype == CustomerSlot.Archetype.REGULAR:
		var combo_chance := clampf(float(wave - 1) * 0.12, 0.0, 0.42)
		if randf() < combo_chance:
			orders.append(_pick_dish_for_spawn(archetype))

	var patience_floor := 9.2 if GameState.active_mode == GameState.GameMode.ENDLESS else 11.5
	var wave_penalty := 1.05 if GameState.active_mode == GameState.GameMode.ENDLESS else 0.95
	var base_patience := maxf(patience_floor, 19.0 - float(wave - 1) * wave_penalty)
	if orders.size() > 1:
		base_patience += 4.8
	if active_event == RushEvent.LUNCH_BLITZ:
		base_patience *= 0.92

	var e_tag := ""
	if active_event == RushEvent.MONSOON and GameState.Dish.CHAI in orders:
		e_tag = "MONSOON +50%"
	elif active_event == RushEvent.LUNCH_BLITZ:
		e_tag = "BLITZ +25%"

	slot.spawn_customer(char_idx, orders, base_patience, archetype, e_tag)


func _on_dish_produced(dish_type: int, quality: String, count: int, origin_pos: Vector2) -> void:
	for _i in range(count):
		if fever_active:
			var target := _find_most_urgent_customer(dish_type)
			if target != null:
				_fly_dish_and_serve(dish_type, quality, origin_pos, target)
				continue

		var empty_plate := _find_empty_plate()
		if empty_plate != null:
			empty_plate.set_dish(dish_type, quality)
			_fly_visual(load(GameState.DISH_TEXTURES[dish_type]), origin_pos, empty_plate.global_position + empty_plate.size * 0.5, 42.0, 0.18)
		else:
			var target := _find_most_urgent_customer(dish_type)
			if target != null:
				_fly_dish_and_serve(dish_type, quality, origin_pos, target)
			else:
				plates[0].set_dish(dish_type, quality)
				_spawn_popup("COUNTER FULL!", origin_pos - Vector2(0, 30), Color(1.0, 0.55, 0.3), 18)


func _find_empty_plate() -> CounterPlate:
	for p in plates:
		if not p.has_dish:
			return p
	return null


func _find_most_urgent_customer(dish_type: int) -> CustomerSlot:
	var best: CustomerSlot = null
	var best_ratio := 999.0
	for c in customers:
		if c.wants_dish(dish_type):
			var r := c.get_urgency_ratio()
			if r < best_ratio:
				best_ratio = r
				best = c
	return best


func _on_plate_clicked(plate_index: int) -> void:
	if _ending_shift or get_tree().paused:
		return
	var p: CounterPlate = plates[plate_index]
	if not p.has_dish:
		return
	var target := _find_most_urgent_customer(p.dish_type)
	if target == null:
		SoundManager.play_sfx("tap", 0.05, -5.0)
		_spawn_popup("NO MATCHING ORDER!", p.global_position + p.size * 0.5, Color(1.0, 0.62, 0.36), 18)
		return
	var d_type := p.dish_type
	var qual := p.quality
	var from_p := p.global_position + p.size * 0.5
	p.clear_plate()
	_fly_dish_and_serve(d_type, qual, from_p, target)


func _on_customer_clicked(slot_index: int) -> void:
	if _ending_shift or get_tree().paused:
		return
	var c: CustomerSlot = customers[slot_index]
	if not c.active or c.leaving:
		return

	var best_plate: CounterPlate = null
	for p in plates:
		if p.has_dish and c.wants_dish(p.dish_type):
			if best_plate == null or (p.quality == "perfect" and best_plate.quality != "perfect"):
				best_plate = p

	if best_plate == null:
		SoundManager.play_sfx("tap", 0.05, -5.0)
		_spawn_popup("COOK IT FIRST!", c.get_serve_target_pos(), Color(1.0, 0.72, 0.35), 18)
		return

	var d_type := best_plate.dish_type
	var qual := best_plate.quality
	var from_p := best_plate.global_position + best_plate.size * 0.5
	best_plate.clear_plate()
	_fly_dish_and_serve(d_type, qual, from_p, c)


func _on_serve_all_pressed() -> void:
	if _ending_shift or get_tree().paused:
		return
	var served_any := _serve_all_matching_plates()
	if not served_any:
		SoundManager.play_sfx("tap", 0.04, -6.0)


func _serve_all_matching_plates() -> bool:
	var any_served := false
	for p in plates:
		if p.has_dish:
			var target := _find_most_urgent_customer(p.dish_type)
			if target != null:
				var d_type := p.dish_type
				var qual := p.quality
				var from_p := p.global_position + p.size * 0.5
				p.clear_plate()
				_fly_dish_and_serve(d_type, qual, from_p, target)
				any_served = true
	return any_served


func _fly_dish_and_serve(dish_type: int, quality: String, from_pos: Vector2, customer: CustomerSlot) -> void:
	var result := customer.fulfill_dish(dish_type)
	if not result["accepted"]:
		return

	_fly_visual(load(GameState.DISH_TEXTURES[dish_type]), from_pos, customer.get_serve_target_pos(), 46.0, 0.20)
	_fly_visual(RUPEE_TEX, customer.get_serve_target_pos(), rupees_label.global_position + Vector2(20, 12), 28.0, 0.42)

	combo_count += 1
	combo_timer = COMBO_WINDOW
	combo_mult = clampi(1 + int(combo_count / 2), 1, 5)
	max_combo_reached = maxi(max_combo_reached, combo_mult)
	_sync_station_state()

	var base_pay: float = float(GameState.DISH_BASE_PAY[dish_type])
	if dish_type == GameState.Dish.PANIPURI:
		base_pay += float(GameState.get_panipuri_bonus_pay())
	if quality == "perfect":
		base_pay *= 1.5
		perfects_count += 1

	var payout_f: float = base_pay * float(combo_mult) * GameState.get_total_tip_mult()

	# Archetype payout & mission hooks
	var arch: int = int(result["archetype"])
	var special_tag := ""
	var fever_bonus := 0.0

	if arch == CustomerSlot.Archetype.FOOD_CRITIC:
		if quality == "perfect":
			payout_f *= 2.5
			fever_bonus += 24.0
			special_tag = "CRITIC 2.5x!"
			GameState.record_mission_event("critic_perfect", 1)
		else:
			payout_f *= 0.65
			special_tag = "CRITIC MEH"
	elif arch == CustomerSlot.Archetype.COMMUTER:
		if bool(result["speed_bonus"]):
			payout_f *= 1.5
			special_tag = "FAST +50%!"
			GameState.record_mission_event("commuter_fast", 1)

	# Dynamic event bonuses
	if active_event == RushEvent.MONSOON and dish_type == GameState.Dish.CHAI:
		payout_f *= 1.5
	elif active_event == RushEvent.LUNCH_BLITZ:
		payout_f *= 1.25

	var payout := int(round(payout_f))
	if result["completed_order"] and customer.orders.size() > 1:
		if arch == CustomerSlot.Archetype.FAMILY_GROUP:
			payout += 65
			fever_bonus += 8.0
			special_tag = "FAMILY +₹65!"
			GameState.record_mission_event("family_complete", 1)
		else:
			payout += 30
	if fever_active:
		payout *= 2

	rupees += payout
	dishes_served += 1
	var dishes_per_wave := 8 if GameState.active_mode == GameState.GameMode.ENDLESS else 10
	wave = 1 + int(dishes_served / dishes_per_wave)

	# Mission tracking
	if dish_type == GameState.Dish.CHAI and quality == "perfect":
		GameState.record_mission_event("perfect_chai", 1)
	elif dish_type == GameState.Dish.SAMOSA and quality == "perfect":
		GameState.record_mission_event("perfect_samosa", 1)
	elif dish_type == GameState.Dish.PANIPURI:
		GameState.record_mission_event("pani_puri", 1)
	GameState.record_mission_event("shift_dishes", 1)
	GameState.record_mission_event("shift_rupees", rupees, true)
	GameState.record_mission_event("shift_max_combo", max_combo_reached, true)

	# Charge Fever meter
	if not fever_active:
		var fever_gain := 13.0
		if quality == "perfect":
			fever_gain += 9.0
		if result["completed_order"]:
			fever_gain += 6.0
		fever_gain += fever_bonus
		fever_gain *= GameState.get_fever_charge_mult()
		if active_event == RushEvent.FESTIVAL:
			fever_gain *= 2.0
		fever_charge = minf(100.0, fever_charge + fever_gain)
		if fever_charge >= 100.0:
			_start_fever()

	# Sound & popup juice
	SoundManager.play_sfx("serve_coin", 0.05)
	if combo_mult >= 2 and combo_count % 2 == 0:
		SoundManager.play_sfx("combo", 0.03, -2.0)

	var label_txt := "+₹%d" % payout
	var popup_col := Color(0.5, 1.0, 0.58)
	if quality == "perfect":
		label_txt = "+₹%d PERFECT!" % payout
		popup_col = Color(1.0, 0.90, 0.22)
	if not special_tag.is_empty():
		label_txt += " " + special_tag
		if arch == CustomerSlot.Archetype.FOOD_CRITIC and quality == "perfect":
			popup_col = Color(1.0, 0.72, 0.95)
		elif arch == CustomerSlot.Archetype.COMMUTER:
			popup_col = Color(0.48, 0.96, 1.0)
	if fever_active:
		label_txt += " FEVER!"
	_spawn_popup(label_txt, customer.get_serve_target_pos() + Vector2(0, 56), popup_col, 22)

	if result["completed_order"] and customers_active_count() == 0:
		spawn_timer = minf(spawn_timer, 0.25)

	_refresh_hud()


func customers_active_count() -> int:
	var n := 0
	for c in customers:
		if c.active:
			n += 1
	return n


func _on_customer_expired(slot_index: int) -> void:
	if _ending_shift:
		return
	hearts = maxi(0, hearts - 1)
	combo_count = 0
	combo_mult = 1
	_sync_station_state()
	SoundManager.play_sfx("angry")
	_add_shake(11.0)

	var c: CustomerSlot = customers[slot_index]
	_spawn_popup("LEFT ANGRY! -1 ❤", c.get_serve_target_pos(), Color(1.0, 0.28, 0.28), 26)
	_refresh_hud()

	if hearts <= 0:
		_trigger_game_over(false)


func _on_station_feedback(msg: String, col: Color, origin_pos: Vector2) -> void:
	_spawn_popup(msg, origin_pos - Vector2(0, 62), col, 22)


func _on_station_burnt(_origin_pos: Vector2) -> void:
	combo_count = 0
	combo_mult = 1
	_sync_station_state()
	_add_shake(7.0)
	_refresh_hud()


func _update_match_highlights() -> void:
	var any_match := false
	for p in plates:
		if p.has_dish:
			var m := _find_most_urgent_customer(p.dish_type) != null
			p.set_customer_match(m)
			if m:
				any_match = true
		else:
			p.set_customer_match(false)

	serve_all_btn.disabled = not any_match
	serve_all_btn.modulate = Color(1.15, 1.05, 0.72) if any_match else Color(0.8, 0.8, 0.8)

	for c in customers:
		var has_match := false
		if c.active and not c.leaving:
			for p in plates:
				if p.has_dish and c.wants_dish(p.dish_type):
					has_match = true
					break
		c.set_highlighted(has_match)


func _refresh_hud() -> void:
	rupees_label.text = "₹%d" % rupees
	var mode_best := GameState.endless_high_score if GameState.active_mode == GameState.GameMode.ENDLESS else GameState.high_score
	high_score_label.text = "Best: ₹%d" % maxi(mode_best, rupees)
	wave_label.text = ("ENDLESS W%d" % wave) if GameState.active_mode == GameState.GameMode.ENDLESS else ("WAVE %d" % wave)

	if combo_mult > 1:
		combo_label.text = "x%d COMBO!" % combo_mult
		combo_label.visible = true
	else:
		combo_label.visible = false

	fever_bar.value = fever_charge
	if fever_active:
		fever_label.text = "MASALA FEVER! %.1fs" % maxf(0.0, fever_timer)
		fever_bar.modulate = Color(1.0, 0.9, 0.22)
	else:
		fever_label.text = "FEVER %d%%" % int(fever_charge)
		fever_bar.modulate = Color(1.0, 0.52, 0.16)

	for i in range(hearts_row.get_child_count()):
		var h_node: CanvasItem = hearts_row.get_child(i)
		h_node.modulate = Color.WHITE if i < hearts else Color(0.25, 0.15, 0.18, 0.45)

	mute_btn.text = "MUTE" if GameState.muted else "SOUND"
	_refresh_timer_label()


func _refresh_pause_missions() -> void:
	for c in pause_missions_vbox.get_children():
		c.queue_free()

	var hdr := Label.new()
	hdr.text = "ACTIVE MISSIONS"
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_missions_vbox.add_child(hdr)

	for m in GameState.get_active_mission_views():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := Label.new()
		lbl.text = "• %s" % m["title"]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(lbl)

		var prog := Label.new()
		prog.text = "%d/%d (+₹%d)" % [m["progress"], m["target"], m["reward"]]
		prog.add_theme_font_size_override("font_size", 14)
		prog.add_theme_color_override("font_color", Color(0.48, 1.0, 0.62))
		row.add_child(prog)
		pause_missions_vbox.add_child(row)


func _spawn_popup(msg: String, world_pos: Vector2, col: Color, font_sz: int) -> void:
	var pop: FloatingPopup = POPUP_SCENE.instantiate()
	effects_layer.add_child(pop)
	pop.launch(msg, world_pos, col, font_sz)


func _fly_visual(tex: Texture2D, from_pos: Vector2, to_pos: Vector2, sz: float, dur: float) -> void:
	var f: FlyingItem = FLY_SCENE.instantiate()
	effects_layer.add_child(f)
	f.fly(tex, from_pos, to_pos, sz, dur)


func _toggle_pause() -> void:
	if _ending_shift:
		return
	var next_paused := not get_tree().paused
	if next_paused:
		_refresh_pause_missions()
	get_tree().paused = next_paused
	pause_overlay.visible = next_paused
	SoundManager.play_sfx("tap")


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	_refresh_hud()
	if not GameState.muted:
		SoundManager.play_sfx("tap")


func _on_restart_pressed() -> void:
	get_tree().paused = false
	SoundManager.set_fever_music(false)
	SoundManager.play_sfx("tap")
	GameState.start_new_shift(GameState.active_mode)
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().paused = false
	SoundManager.set_fever_music(false)
	SoundManager.play_sfx("tap")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _trigger_game_over(ended_by_timer: bool) -> void:
	if _ending_shift:
		return
	_ending_shift = true
	rain_particles.emitting = false
	event_tint.visible = false
	SoundManager.set_fever_music(false)
	GameState.finish_shift(rupees, dishes_served, max_combo_reached, wave, perfects_count, ended_by_timer, elapsed_time)
	await get_tree().create_timer(0.75).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
