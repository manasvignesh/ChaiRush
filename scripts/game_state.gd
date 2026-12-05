extends Node
## Global persistent progression, career ranks, missions, upgrades, and active shift stats for Chai Rush Blitz.

signal stats_changed
signal save_loaded
signal mission_completed(title: String, reward: int)

const SAVE_KEY := "chai_rush_save_v1"

enum Dish {
	CHAI = 0,
	SAMOSA = 1,
	PANIPURI = 2,
}

enum GameMode {
	SHIFT = 0,
	ENDLESS = 1,
}

const SHIFT_DURATION := 90.0

const DISH_NAMES := {
	Dish.CHAI: "Masala Chai",
	Dish.SAMOSA: "Samosa",
	Dish.PANIPURI: "Pani Puri",
}

const DISH_BASE_PAY := {
	Dish.CHAI: 25,
	Dish.SAMOSA: 35,
	Dish.PANIPURI: 30,
}

const DISH_TEXTURES := {
	Dish.CHAI: "res://assets/sprites/dish_chai.png",
	Dish.SAMOSA: "res://assets/sprites/dish_samosa.png",
	Dish.PANIPURI: "res://assets/sprites/dish_panipuri.png",
}

const MAX_UPGRADE_LEVEL := 4

const UPGRADE_ORDER := ["kettle", "kadai", "chaat", "tip_jar", "incense", "masala_boost"]

const UPGRADE_DEFS := {
	"kettle": {
		"title": "Turbo Kettle",
		"icon": "res://assets/sprites/dish_chai.png",
		"costs": [80, 170, 300, 480],
		"desc": "Brew Chai faster & widen the Perfect Pour zone!",
	},
	"kadai": {
		"title": "Twin Kadai",
		"icon": "res://assets/sprites/dish_samosa.png",
		"costs": [100, 210, 360, 560],
		"desc": "Slower burn + Lv2+ plates 2 Samosas on Golden Fry!",
	},
	"chaat": {
		"title": "Chaat Express",
		"icon": "res://assets/sprites/dish_panipuri.png",
		"costs": [90, 190, 330, 520],
		"desc": "+₹10 Pani Puri tip/lv + Lv2+ 1-tap craft on x2+ Combo!",
	},
	"tip_jar": {
		"title": "Marigold Tip Jar",
		"icon": "res://assets/sprites/icon_rupee.png",
		"costs": [110, 230, 390, 600],
		"desc": "+20% bigger tips/lv & extra generosity from VIPs!",
	},
	"incense": {
		"title": "Patience Incense",
		"icon": "res://assets/sprites/icon_incense.png",
		"costs": [95, 200, 340, 540],
		"desc": "Slows customer patience drain by 12% per level!",
	},
	"masala_boost": {
		"title": "Fever Extender",
		"icon": "res://assets/sprites/icon_chili.png",
		"costs": [105, 220, 370, 580],
		"desc": "+2.0s Masala Fever duration & +10% Fever charge/lv!",
	},
}

const CAREER_RANKS := [
	{"name": "Street Cart", "min_rupees": 0, "tip_bonus": 0.00, "color": Color(0.88, 0.82, 0.74)},
	{"name": "Chai Corner", "min_rupees": 1500, "tip_bonus": 0.10, "color": Color(0.45, 0.96, 0.85)},
	{"name": "Bazaar Favorite", "min_rupees": 5000, "tip_bonus": 0.20, "color": Color(1.0, 0.86, 0.25)},
	{"name": "Chowk Legend", "min_rupees": 12000, "tip_bonus": 0.35, "color": Color(1.0, 0.56, 0.84)},
	{"name": "Master Chaiwala", "min_rupees": 25000, "tip_bonus": 0.50, "color": Color(1.0, 0.94, 0.42)},
]

const MISSION_POOL := [
	{"id": "perfect_chai_5", "title": "Serve 5 Perfect Chais", "stat": "perfect_chai", "target": 5, "reward": 150, "per_shift": false},
	{"id": "fever_2", "title": "Trigger Masala Fever 2 times", "stat": "fever_triggers", "target": 2, "reward": 180, "per_shift": false},
	{"id": "shift_dishes_20", "title": "Serve 20 dishes in one run", "stat": "shift_dishes", "target": 20, "reward": 200, "per_shift": true},
	{"id": "shift_rupees_3000", "title": "Earn ₹3,000 in one run", "stat": "shift_rupees", "target": 3000, "reward": 260, "per_shift": true},
	{"id": "critic_perfect_3", "title": "Serve 3 Critics Perfect", "stat": "critic_perfect", "target": 3, "reward": 220, "per_shift": false},
	{"id": "commuter_fast_4", "title": "Get 4 Commuter Speed Bonuses", "stat": "commuter_fast", "target": 4, "reward": 170, "per_shift": false},
	{"id": "family_combo_4", "title": "Complete 4 Family Combos", "stat": "family_complete", "target": 4, "reward": 210, "per_shift": false},
	{"id": "combo_x4", "title": "Reach a x4 Combo in a run", "stat": "shift_max_combo", "target": 4, "reward": 160, "per_shift": true},
	{"id": "perfect_samosa_6", "title": "Serve 6 Golden Samosas", "stat": "perfect_samosa", "target": 6, "reward": 165, "per_shift": false},
	{"id": "pani_puri_8", "title": "Serve 8 Pani Puris", "stat": "pani_puri", "target": 8, "reward": 155, "per_shift": false},
]

const DEFAULT_MISSION_IDS := ["perfect_chai_5", "fever_2", "shift_dishes_20"]

var high_score: int = 0
var endless_high_score: int = 0
var banked_rupees: int = 0
var lifetime_rupees: int = 0
var total_dishes_served: int = 0
var shifts_completed: int = 0
var best_combo: int = 1
var muted: bool = false
var upgrades: Dictionary = {
	"kettle": 0,
	"kadai": 0,
	"chaat": 0,
	"tip_jar": 0,
	"incense": 0,
	"masala_boost": 0,
}
var active_missions: Array = []
var missions_completed_total: int = 0

# Active shift state
var active_mode: int = GameMode.SHIFT
var shift_rupees: int = 0
var shift_dishes: int = 0
var shift_best_combo: int = 1
var shift_wave: int = 1
var shift_is_new_high: bool = false
var shift_perfects: int = 0
var shift_ended_by_timer: bool = false
var shift_survival_seconds: float = 0.0
var shift_mission_bonus_rupees: int = 0
var shift_missions_completed: Array = []
var shift_rank_up_name: String = ""
var open_shop_on_menu: bool = false

var _loaded := false
var _unsub_auto_save: Callable


func _ready() -> void:
	_ensure_three_missions()
	_register_auto_save()
	load_save()


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _finite_int(val: Variant, fallback: int, min_val: int = 0) -> int:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return maxi(min_val, int(f))
	return fallback


func _get_mission_def(mission_id: String) -> Dictionary:
	for m in MISSION_POOL:
		if m["id"] == mission_id:
			return m
	return {}


func _ensure_three_missions() -> void:
	var cleaned: Array = []
	var used_ids: Dictionary = {}
	for entry in active_missions:
		if entry is Dictionary:
			var mid := str(entry.get("id", ""))
			var def := _get_mission_def(mid)
			if not def.is_empty() and not used_ids.has(mid):
				var prog := clampi(_finite_int(entry.get("progress"), 0, 0), 0, int(def["target"]) - 1)
				cleaned.append({"id": mid, "progress": prog})
				used_ids[mid] = true
		if cleaned.size() >= 3:
			break

	for fallback_id in DEFAULT_MISSION_IDS:
		if cleaned.size() >= 3:
			break
		if not used_ids.has(fallback_id):
			cleaned.append({"id": fallback_id, "progress": 0})
			used_ids[fallback_id] = true

	for def in MISSION_POOL:
		if cleaned.size() >= 3:
			break
		var mid: String = def["id"]
		if not used_ids.has(mid):
			cleaned.append({"id": mid, "progress": 0})
			used_ids[mid] = true

	active_missions = cleaned


func load_save() -> void:
	if _loaded:
		return
	_loaded = true
	var res: Dictionary = await PillowfortStorage.get_value(SAVE_KEY, null)
	if res.get("ok", false) and res.get("data") is Dictionary:
		var raw: Dictionary = res["data"]
		high_score = _finite_int(raw.get("high_score"), 0, 0)
		endless_high_score = _finite_int(raw.get("endless_high_score"), 0, 0)
		banked_rupees = _finite_int(raw.get("banked_rupees"), 0, 0)
		var fallback_lifetime := maxi(banked_rupees, high_score)
		lifetime_rupees = _finite_int(raw.get("lifetime_rupees"), fallback_lifetime, 0)
		total_dishes_served = _finite_int(raw.get("total_dishes_served"), 0, 0)
		shifts_completed = _finite_int(raw.get("shifts_completed"), 0, 0)
		best_combo = _finite_int(raw.get("best_combo"), 1, 1)
		missions_completed_total = _finite_int(raw.get("missions_completed_total"), 0, 0)
		muted = bool(raw.get("muted", false))
		if raw.get("upgrades") is Dictionary:
			var raw_upg: Dictionary = raw["upgrades"]
			for key in upgrades.keys():
				upgrades[key] = clampi(_finite_int(raw_upg.get(key), 0, 0), 0, MAX_UPGRADE_LEVEL)
		if raw.get("active_missions") is Array:
			active_missions = raw["active_missions"].duplicate(true)
	_ensure_three_missions()
	save_loaded.emit()
	stats_changed.emit()


func _serialize_save() -> Dictionary:
	return {
		"schemaVersion": 2,
		"high_score": high_score,
		"endless_high_score": endless_high_score,
		"banked_rupees": banked_rupees,
		"lifetime_rupees": lifetime_rupees,
		"total_dishes_served": total_dishes_served,
		"shifts_completed": shifts_completed,
		"best_combo": best_combo,
		"missions_completed_total": missions_completed_total,
		"muted": muted,
		"upgrades": upgrades.duplicate(),
		"active_missions": active_missions.duplicate(true),
	}


func save_all() -> void:
	PillowfortStorage.set_value(SAVE_KEY, _serialize_save())


func _register_auto_save() -> void:
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {SAVE_KEY: _serialize_save()}
	, {"intervalMs": 10000})


func start_new_shift(mode: int = GameMode.SHIFT) -> void:
	active_mode = mode
	shift_rupees = 0
	shift_dishes = 0
	shift_best_combo = 1
	shift_wave = 1
	shift_is_new_high = false
	shift_perfects = 0
	shift_ended_by_timer = false
	shift_survival_seconds = 0.0
	shift_mission_bonus_rupees = 0
	shift_missions_completed.clear()
	shift_rank_up_name = ""

	# Reset per-shift mission counters so single-run challenges start fresh
	for m in active_missions:
		var def := _get_mission_def(str(m.get("id", "")))
		if not def.is_empty() and bool(def.get("per_shift", false)):
			m["progress"] = 0
	stats_changed.emit()


func finish_shift(rupees_earned: int, dishes_count: int, max_combo: int, wave_reached: int, perfects: int, ended_by_timer: bool = false, survival_secs: float = 0.0) -> void:
	var prev_rank_idx: int = int(get_career_rank()["index"])
	shift_rupees = maxi(0, rupees_earned)
	shift_dishes = maxi(0, dishes_count)
	shift_best_combo = maxi(1, max_combo)
	shift_wave = maxi(1, wave_reached)
	shift_perfects = maxi(0, perfects)
	shift_ended_by_timer = ended_by_timer
	shift_survival_seconds = maxf(0.0, survival_secs)

	if active_mode == GameMode.ENDLESS:
		shift_is_new_high = shift_rupees > endless_high_score and shift_rupees > 0
		if shift_rupees > endless_high_score:
			endless_high_score = shift_rupees
	else:
		shift_is_new_high = shift_rupees > high_score and shift_rupees > 0
		if shift_rupees > high_score:
			high_score = shift_rupees
		if ended_by_timer:
			shifts_completed += 1

	banked_rupees += shift_rupees
	lifetime_rupees += shift_rupees
	total_dishes_served += shift_dishes
	best_combo = maxi(best_combo, shift_best_combo)

	var new_rank := get_career_rank()
	if int(new_rank["index"]) > prev_rank_idx:
		shift_rank_up_name = str(new_rank["name"])

	save_all()
	stats_changed.emit()


# --- Career Rank Helpers ---
func get_career_rank() -> Dictionary:
	var idx := 0
	for i in range(CAREER_RANKS.size()):
		if lifetime_rupees >= int(CAREER_RANKS[i]["min_rupees"]):
			idx = i
	var current: Dictionary = CAREER_RANKS[idx]
	var is_max := idx >= CAREER_RANKS.size() - 1
	var cur_min := int(current["min_rupees"])
	var next_min := cur_min if is_max else int(CAREER_RANKS[idx + 1]["min_rupees"])
	var next_name := "" if is_max else str(CAREER_RANKS[idx + 1]["name"])
	var ratio := 1.0
	if not is_max and next_min > cur_min:
		ratio = clampf(float(lifetime_rupees - cur_min) / float(next_min - cur_min), 0.0, 1.0)
	return {
		"index": idx,
		"name": current["name"],
		"tip_bonus": float(current["tip_bonus"]),
		"tip_bonus_pct": int(round(float(current["tip_bonus"]) * 100.0)),
		"color": current["color"],
		"next_name": next_name,
		"next_min": next_min,
		"current_min": cur_min,
		"progress_ratio": ratio,
		"is_max": is_max,
	}


func get_rank_tip_mult() -> float:
	return 1.0 + float(get_career_rank()["tip_bonus"])


# --- 3-Mission Tracker Helpers ---
func get_active_mission_views() -> Array[Dictionary]:
	_ensure_three_missions()
	var views: Array[Dictionary] = []
	for m in active_missions:
		var def := _get_mission_def(str(m.get("id", "")))
		if def.is_empty():
			continue
		views.append({
			"id": def["id"],
			"title": def["title"],
			"stat": def["stat"],
			"progress": int(m.get("progress", 0)),
			"target": int(def["target"]),
			"reward": int(def["reward"]),
			"per_shift": bool(def.get("per_shift", false)),
		})
	return views


func record_mission_event(stat_name: String, amount: int = 1, is_high_water: bool = false) -> void:
	if amount <= 0:
		return
	_ensure_three_missions()
	var any_changed := false
	var completed_indices: Array[int] = []

	for i in range(active_missions.size()):
		var m: Dictionary = active_missions[i]
		var def := _get_mission_def(str(m.get("id", "")))
		if def.is_empty() or str(def["stat"]) != stat_name:
			continue
		var target := int(def["target"])
		var prev_prog := int(m.get("progress", 0))
		var next_prog := maxi(prev_prog, amount) if is_high_water else (prev_prog + amount)
		next_prog = mini(target, next_prog)
		if next_prog != prev_prog:
			m["progress"] = next_prog
			any_changed = true
		if next_prog >= target:
			completed_indices.append(i)

	if not completed_indices.is_empty():
		for idx in completed_indices:
			var finished_m: Dictionary = active_missions[idx]
			var def := _get_mission_def(str(finished_m["id"]))
			var reward := int(def["reward"])
			var title := str(def["title"])
			banked_rupees += reward
			lifetime_rupees += reward
			shift_mission_bonus_rupees += reward
			missions_completed_total += 1
			shift_missions_completed.append({"title": title, "reward": reward})
			var next_id := _pick_replacement_mission_id(str(finished_m["id"]))
			active_missions[idx] = {"id": next_id, "progress": 0}
			mission_completed.emit(title, reward)
		save_all()
		stats_changed.emit()
	elif any_changed:
		stats_changed.emit()


func _pick_replacement_mission_id(exclude_id: String) -> String:
	var active_ids: Dictionary = {}
	for m in active_missions:
		active_ids[str(m.get("id", ""))] = true
	var candidates: Array[String] = []
	for def in MISSION_POOL:
		var mid: String = def["id"]
		if mid != exclude_id and not active_ids.has(mid):
			candidates.append(mid)
	if candidates.is_empty():
		return MISSION_POOL[randi() % MISSION_POOL.size()]["id"]
	return candidates[randi() % candidates.size()]


# --- Upgrades ---
func get_upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))


func get_upgrade_cost(key: String) -> int:
	var lv := get_upgrade_level(key)
	if lv >= MAX_UPGRADE_LEVEL:
		return -1
	var costs: Array = UPGRADE_DEFS[key]["costs"]
	return int(costs[lv])


func can_buy_upgrade(key: String) -> bool:
	var cost := get_upgrade_cost(key)
	return cost > 0 and banked_rupees >= cost


func buy_upgrade(key: String) -> bool:
	if not can_buy_upgrade(key):
		return false
	var cost := get_upgrade_cost(key)
	banked_rupees -= cost
	upgrades[key] = get_upgrade_level(key) + 1
	save_all()
	stats_changed.emit()
	return true


func toggle_mute() -> bool:
	muted = not muted
	save_all()
	stats_changed.emit()
	return muted


# --- Gameplay upgrade multipliers ---
func get_chai_speed_mult() -> float:
	return 1.0 + 0.20 * float(get_upgrade_level("kettle"))


func get_chai_sweet_half_width() -> float:
	return 0.13 + 0.025 * float(get_upgrade_level("kettle"))


func get_kadai_burn_slowdown() -> float:
	return 1.0 + 0.28 * float(get_upgrade_level("kadai"))


func get_kadai_double_chance() -> float:
	var lv := get_upgrade_level("kadai")
	if lv <= 1:
		return 0.0
	if lv == 2:
		return 0.35
	if lv == 3:
		return 0.65
	return 1.0


func get_panipuri_bonus_pay() -> int:
	return 10 * get_upgrade_level("chaat")


func has_panipuri_express(combo_mult: int) -> bool:
	var lv := get_upgrade_level("chaat")
	if lv >= 4:
		return true
	if lv >= 2 and combo_mult >= 2:
		return true
	return false


func get_patience_mult() -> float:
	# Tip Jar still grants a subtle +6%/lv welcome cushion, while Incense slows drain directly
	return 1.0 + 0.06 * float(get_upgrade_level("tip_jar"))


func get_patience_decay_mult() -> float:
	return maxf(0.48, 1.0 - 0.12 * float(get_upgrade_level("incense")))


func get_tip_mult() -> float:
	return 1.0 + 0.20 * float(get_upgrade_level("tip_jar"))


func get_total_tip_mult() -> float:
	return get_tip_mult() * get_rank_tip_mult()


func get_fever_duration() -> float:
	return 10.0 + 2.0 * float(get_upgrade_level("masala_boost"))


func get_fever_charge_mult() -> float:
	return 1.0 + 0.10 * float(get_upgrade_level("masala_boost"))
