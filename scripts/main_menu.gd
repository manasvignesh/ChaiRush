extends Control
## Main Menu screen for Chai Rush Blitz with Career Rank, 3-Mission Tracker, Shift/Endless modes, and 6-card Upgrade Shop.

@onready var rank_label: Label = $SafeMargin/TopBar/RankPill/Row/InfoVBox/RankLabel
@onready var rank_bar: ProgressBar = $SafeMargin/TopBar/RankPill/Row/InfoVBox/ProgRow/RankBar
@onready var next_rank_label: Label = $SafeMargin/TopBar/RankPill/Row/InfoVBox/ProgRow/NextRankLabel
@onready var high_score_label: Label = $SafeMargin/MainVBox/StatsBar/HighScoreBox/HBox/HighScoreValue
@onready var endless_score_label: Label = $SafeMargin/MainVBox/StatsBar/EndlessBox/HBox/EndlessValue
@onready var banked_label: Label = $SafeMargin/MainVBox/StatsBar/BankedBox/HBox/BankedValue
@onready var missions_row: HBoxContainer = $SafeMargin/MainVBox/MissionsPanel/VBox/MissionsRow
@onready var mute_btn: Button = $SafeMargin/TopBar/MuteBtn
@onready var start_btn: Button = $SafeMargin/MainVBox/ButtonsRow/StartBtn
@onready var endless_btn: Button = $SafeMargin/MainVBox/ButtonsRow/EndlessBtn
@onready var shop_btn: Button = $SafeMargin/MainVBox/ButtonsRow/ShopBtn
@onready var title_label: Label = $SafeMargin/MainVBox/TitleCard/TitleVBox/GameTitle
@onready var shop_modal: PanelContainer = $ShopModal
@onready var shop_cards_grid: GridContainer = $ShopModal/ShopVBox/CardsGrid
@onready var shop_banked_label: Label = $ShopModal/ShopVBox/ShopHeader/ShopBankedLabel
@onready var close_shop_btn: Button = $ShopModal/ShopVBox/CloseShopBtn

var _bob_t: float = 0.0


func _ready() -> void:
	PillowfortGamepad.clear_controls()
	GameState.stats_changed.connect(_refresh_stats)
	start_btn.pressed.connect(_on_start_pressed)
	endless_btn.pressed.connect(_on_endless_pressed)
	shop_btn.pressed.connect(_on_shop_pressed)
	close_shop_btn.pressed.connect(_on_close_shop)
	mute_btn.pressed.connect(_on_mute_pressed)

	shop_modal.visible = GameState.open_shop_on_menu
	GameState.open_shop_on_menu = false
	_refresh_stats()
	_rebuild_shop_cards()


func _exit_tree() -> void:
	if GameState.stats_changed.is_connected(_refresh_stats):
		GameState.stats_changed.disconnect(_refresh_stats)


func _process(delta: float) -> void:
	_bob_t += delta
	title_label.position.y = sin(_bob_t * 2.6) * 2.5


func _refresh_stats() -> void:
	high_score_label.text = "₹%d" % GameState.high_score
	endless_score_label.text = "₹%d" % GameState.endless_high_score
	banked_label.text = "₹%d" % GameState.banked_rupees
	shop_banked_label.text = "Bank: ₹%d" % GameState.banked_rupees
	mute_btn.text = "SOUND: OFF" if GameState.muted else "SOUND: ON"

	var rk := GameState.get_career_rank()
	rank_label.text = "%s • +%d%% Tips" % [rk["name"], rk["tip_bonus_pct"]]
	rank_label.add_theme_color_override("font_color", rk["color"])
	rank_bar.value = float(rk["progress_ratio"]) * 100.0
	if bool(rk["is_max"]):
		next_rank_label.text = "MAX RANK! (₹%d)" % GameState.lifetime_rupees
	else:
		next_rank_label.text = "₹%d / ₹%d → %s" % [GameState.lifetime_rupees, int(rk["next_min"]), rk["next_name"]]

	_rebuild_missions()


func _rebuild_missions() -> void:
	for c in missions_row.get_children():
		c.queue_free()

	for m in GameState.get_active_mission_views():
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(228, 66)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.18, 0.08, 0.22, 0.92)
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 2
		st.border_color = Color(0.95, 0.68, 0.24, 0.65)
		st.corner_radius_top_left = 10
		st.corner_radius_top_right = 10
		st.corner_radius_bottom_right = 10
		st.corner_radius_bottom_left = 10
		st.content_margin_left = 10
		st.content_margin_top = 6
		st.content_margin_right = 10
		st.content_margin_bottom = 6
		card.add_theme_stylebox_override("panel", st)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var title := Label.new()
		title.text = m["title"]
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
		vb.add_child(title)

		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		vb.add_child(bot)

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(96, 10)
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


func _on_start_pressed() -> void:
	SoundManager.play_sfx("tap")
	GameState.start_new_shift(GameState.GameMode.SHIFT)
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_endless_pressed() -> void:
	SoundManager.play_sfx("tap")
	GameState.start_new_shift(GameState.GameMode.ENDLESS)
	get_tree().change_scene_to_file("res://scenes/game_world.tscn")


func _on_shop_pressed() -> void:
	SoundManager.play_sfx("tap")
	_rebuild_shop_cards()
	shop_modal.visible = true


func _on_close_shop() -> void:
	SoundManager.play_sfx("tap")
	shop_modal.visible = false


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	if not GameState.muted:
		SoundManager.play_sfx("tap")


func _rebuild_shop_cards() -> void:
	for c in shop_cards_grid.get_children():
		c.queue_free()

	for key in GameState.UPGRADE_ORDER:
		var def: Dictionary = GameState.UPGRADE_DEFS[key]
		var lv := GameState.get_upgrade_level(key)
		var cost := GameState.get_upgrade_cost(key)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(236, 154)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		vb.add_child(top)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(def["icon"])
		top.add_child(icon)

		var title_box := VBoxContainer.new()
		title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_box.add_theme_constant_override("separation", 1)
		top.add_child(title_box)

		var name_lbl := Label.new()
		name_lbl.text = def["title"]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		title_box.add_child(name_lbl)

		var pips := Label.new()
		var pip_str := ""
		for i in range(GameState.MAX_UPGRADE_LEVEL):
			pip_str += "● " if i < lv else "○ "
		pips.text = "%s (Lv %d/%d)" % [pip_str.strip_edges(), lv, GameState.MAX_UPGRADE_LEVEL]
		pips.add_theme_font_size_override("font_size", 12)
		pips.add_theme_color_override("font_color", Color(0.48, 0.96, 0.86))
		title_box.add_child(pips)

		var desc := Label.new()
		desc.text = def["desc"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.95, 0.92, 0.88))
		vb.add_child(desc)

		var buy_btn := Button.new()
		buy_btn.focus_mode = Control.FOCUS_NONE
		buy_btn.add_theme_font_size_override("font_size", 15)
		if cost < 0:
			buy_btn.text = "MAXED OUT!"
			buy_btn.disabled = true
		else:
			buy_btn.text = "UPGRADE ₹%d" % cost
			buy_btn.disabled = not GameState.can_buy_upgrade(key)
			buy_btn.pressed.connect(func() -> void:
				if GameState.buy_upgrade(key):
					SoundManager.play_sfx("upgrade")
					_refresh_stats()
					_rebuild_shop_cards()
			)
		vb.add_child(buy_btn)
		shop_cards_grid.add_child(card)
