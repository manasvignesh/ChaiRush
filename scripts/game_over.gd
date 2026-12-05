extends Control
## Shift Complete / Game Over screen with Career Rank, 3-Mission tracker, 6-Upgrade Shop, and Mode Replay.

@onready var title_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/Title
@onready var new_high_badge: Label = $SafeMargin/MainVBox/HeaderCard/VBox/BadgesRow/NewHighBadge
@onready var rank_up_badge: Label = $SafeMargin/MainVBox/HeaderCard/VBox/BadgesRow/RankUpBadge
@onready var earned_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/StatsGrid/EarnedVal
@onready var dishes_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/StatsGrid/DishesVal
@onready var combo_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/StatsGrid/ComboVal
@onready var high_lbl: Label = $SafeMargin/MainVBox/HeaderCard/VBox/StatsGrid/HighLbl
@onready var high_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/StatsGrid/HighVal
@onready var rank_label: Label = $SafeMargin/MainVBox/HeaderCard/VBox/RankRow/RankLabel
@onready var rank_bar: ProgressBar = $SafeMargin/MainVBox/HeaderCard/VBox/RankRow/RankBar
@onready var mission_bonus_lbl: Label = $SafeMargin/MainVBox/HeaderCard/VBox/RankRow/MissionBonusLbl
@onready var missions_row: HBoxContainer = $SafeMargin/MainVBox/MissionsRow
@onready var bank_label: Label = $SafeMargin/MainVBox/ShopHeaderRow/BankValue
@onready var shop_grid: GridContainer = $SafeMargin/MainVBox/ShopGrid
@onready var play_again_btn: Button = $SafeMargin/MainVBox/ActionsRow/PlayAgainBtn
@onready var switch_mode_btn: Button = $SafeMargin/MainVBox/ActionsRow/SwitchModeBtn
@onready var menu_btn: Button = $SafeMargin/MainVBox/ActionsRow/MenuBtn


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	play_again_btn.pressed.connect(_on_play_again)
	switch_mode_btn.pressed.connect(_on_switch_mode)
	menu_btn.pressed.connect(_on_menu)
	_refresh_summary()
	_rebuild_missions()
	_rebuild_shop()


func _refresh_summary() -> void:
	var is_endless := (GameState.active_mode == GameState.GameMode.ENDLESS)
	if is_endless:
		title_label.text = "ENDLESS RUSH OVER!"
		high_lbl.text = "Best Endless:"
		high_label.text = "₹%d" % GameState.endless_high_score
		play_again_btn.text = "ENDLESS AGAIN ∞"
		switch_mode_btn.text = "TRY 90s SHIFT MODE"
	else:
		title_label.text = "SHIFT COMPLETE!" if GameState.shift_ended_by_timer else "STALL CLOSED EARLY!"
		high_lbl.text = "Best Shift:"
		high_label.text = "₹%d" % GameState.high_score
		play_again_btn.text = "OPEN STALL AGAIN!"
		switch_mode_btn.text = "TRY ENDLESS RUSH ∞"

	new_high_badge.visible = GameState.shift_is_new_high
	if not GameState.shift_rank_up_name.is_empty():
		rank_up_badge.text = "★ RANK UP: %s! ★" % GameState.shift_rank_up_name.to_upper()
		rank_up_badge.visible = true
	else:
		rank_up_badge.visible = false

	earned_label.text = "+₹%d" % GameState.shift_rupees
	dishes_label.text = "%d (%d Perfect)" % [GameState.shift_dishes, GameState.shift_perfects]
	combo_label.text = "x%d" % GameState.shift_best_combo
	bank_label.text = "Banked Rupees: ₹%d" % GameState.banked_rupees

	var rk := GameState.get_career_rank()
	rank_label.text = "%s (+%d%% Tips)" % [rk["name"], rk["tip_bonus_pct"]]
	rank_label.add_theme_color_override("font_color", rk["color"])
	rank_bar.value = float(rk["progress_ratio"]) * 100.0

	if GameState.shift_mission_bonus_rupees > 0:
		mission_bonus_lbl.visible = true
		mission_bonus_lbl.text = "Missions: +₹%d (%d Done)" % [GameState.shift_mission_bonus_rupees, GameState.shift_missions_completed.size()]
	else:
		mission_bonus_lbl.visible = false


func _rebuild_missions() -> void:
	for c in missions_row.get_children():
		c.queue_free()

	for m in GameState.get_active_mission_views():
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(246, 52)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)

		var title := Label.new()
		title.text = m["title"]
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
		vb.add_child(title)

		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		vb.add_child(bot)

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(90, 9)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		pb.max_value = float(m["target"])
		pb.value = float(m["progress"])
		bot.add_child(pb)

		var stat := Label.new()
		stat.text = "%d/%d • +₹%d" % [m["progress"], m["target"], m["reward"]]
		stat.add_theme_font_size_override("font_size", 12)
		stat.add_theme_color_override("font_color", Color(0.48, 1.0, 0.62))
		bot.add_child(stat)

		missions_row.add_child(card)


func _rebuild_shop() -> void:
	for c in shop_grid.get_children():
		c.queue_free()

	for key in GameState.UPGRADE_ORDER:
		var def: Dictionary = GameState.UPGRADE_DEFS[key]
		var lv := GameState.get_upgrade_level(key)
		var cost := GameState.get_upgrade_cost(key)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(246, 108)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 7)
		vb.add_child(top)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(def["icon"])
		top.add_child(icon)

		var title_box := VBoxContainer.new()
		title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_box.add_theme_constant_override("separation", 0)
		top.add_child(title_box)

		var title := Label.new()
		title.text = def["title"]
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
		title_box.add_child(title)

		var pips := Label.new()
		var pip_str := ""
		for i in range(GameState.MAX_UPGRADE_LEVEL):
			pip_str += "● " if i < lv else "○ "
		pips.text = "%s (Lv %d/%d)" % [pip_str.strip_edges(), lv, GameState.MAX_UPGRADE_LEVEL]
		pips.add_theme_font_size_override("font_size", 11)
		pips.add_theme_color_override("font_color", Color(0.48, 0.96, 0.86))
		title_box.add_child(pips)

		var desc := Label.new()
		desc.text = def["desc"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", Color(0.96, 0.92, 0.86))
		vb.add_child(desc)

		var buy_btn := Button.new()
		buy_btn.focus_mode = Control.FOCUS_NONE
		buy_btn.add_theme_font_size_override("font_size", 14)
		if cost < 0:
			buy_btn.text = "MAXED OUT!"
			buy_btn.disabled = true
		else:
			buy_btn.text = "BUY ₹%d" % cost
			buy_btn.disabled = not GameState.can_buy_upgrade(key)
			buy_btn.pressed.connect(func() -> void:
				if GameState.buy_upgrade(key):
					SoundManager.play_sfx("upgrade")
					_refresh_summary()
					_rebuild_shop()
			)
		vb.add_child(buy_btn)
		shop_grid.add_child(card)


func _on_play_again() -> void:
	SoundManager.play_sfx("tap")
	GameState.start_new_shift(GameState.active_mode)
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_switch_mode() -> void:
	SoundManager.play_sfx("tap")
	var next_mode := GameState.GameMode.ENDLESS if GameState.active_mode == GameState.GameMode.SHIFT else GameState.GameMode.SHIFT
	GameState.start_new_shift(next_mode)
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_menu() -> void:
	SoundManager.play_sfx("tap")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
