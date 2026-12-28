class_name GameSettings
extends RefCounted

const CONFIG_PATH := "user://settings.cfg"

static var _loaded: bool = false
static var _data: Dictionary = {
	"theme_id": "samsara",
	"lobby_landscape": false,
	"star_dijie": false,
	"star_auto": true,
	"ronia_auto": true,
	"blades_auto": true,
	"ronia_frame": -1,
	"blades_frame": -1,
	"master_volume": 0.85,
	"bgm_volume": 0.70,
	"sfx_volume": 0.85,
	"muted": false,
	"anim_speed": 1.0,
	"auto_pass_empty": true,
	"confirm_play": false,
	"show_combat_preview": true,
	"duel_tilt": false,
	"duel_full_cards": false,
	"reduce_motion": false,
	"default_difficulty": 1,
	"mana_rule_mode": DuelRules.DEFAULT_MODE,
	"active_deck_name": "",
}

static func _settings_path() -> String:
	if OS.has_feature("web"):
		var profile := str(JavaScriptBridge.eval("window.ewProfile || ''")).to_lower()
		if profile.length() == 32 and profile.is_valid_hex_number(false):
			return "user://settings_%s.cfg" % profile
	return CONFIG_PATH

static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(_settings_path()) == OK:
		for key: String in _data.keys():
			if cfg.has_section_key("prefs", key):
				_data[key] = cfg.get_value("prefs", key, _data[key])
		var old_count: Variant = cfg.get_value("prefs","opening_hand_size") if cfg.has_section_key("prefs","opening_hand_size") else null
		_data.mana_rule_mode = DuelRules.from_settings(str(_data.mana_rule_mode),old_count)
		_restore_hall(cfg)
	apply_audio()

static func _restore_hall(cfg: ConfigFile) -> void:
	# The short-lived branch setting only belonged to the active Sanctuary theme.
	# The next regular save drops it. Returning to Sanctuary then always selects Finis.
	if _data.theme_id == "sanctuary" and cfg.has_section_key("prefs", "sanctuary_branch"):
		match cfg.get_value("prefs", "sanctuary_branch"):
			1: _data.theme_id = "ronia"
			2: _data.theme_id = "blades"
	for id: String in ["ronia", "blades"]:
		if not cfg.has_section_key("prefs", id + "_auto") or typeof(_data[id + "_auto"]) != TYPE_BOOL:
			_data[id + "_auto"] = _data.star_auto
		if typeof(_data[id + "_frame"]) != TYPE_INT:
			_data[id + "_frame"] = 0

static func save_settings() -> bool:
	load_settings()
	var cfg := ConfigFile.new()
	for key: String in _data.keys():
		cfg.set_value("prefs", key, _data[key])
	return cfg.save(_settings_path()) == OK

static func get_val(key: String, default_value: Variant = null) -> Variant:
	load_settings()
	return _data.get(key, default_value)

static func set_val(key: String, value: Variant, persist: bool = true) -> void:
	load_settings()
	var old_theme := str(_data.get("theme_id", "samsara"))
	_data[key] = value
	if key in ["master_volume", "bgm_volume", "sfx_volume", "muted"]:
		apply_audio()
	if persist:
		save_settings()
	var bus := _event_bus()
	if bus:
		if key == "theme_id" and str(value) != old_theme:
			bus.theme_changed.emit(str(value))
		bus.settings_changed.emit()

static func get_theme_id() -> String:
	return str(get_val("theme_id", "samsara"))

static func duel_rules() -> DuelRules:
	return DuelRules.new(str(get_val("mana_rule_mode",DuelRules.DEFAULT_MODE)))

static func get_anim_scale() -> float:
	var speed := float(get_val("anim_speed", 1.0))
	return 1.0 / clampf(speed, 0.5, 3.0)

static func apply_audio() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var muted := bool(_data.get("muted", false))
		AudioServer.set_bus_mute(master_idx, muted)
		var vol := clampf(float(_data.get("master_volume", 0.85)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(vol, 0.0001)))
	for pair in [["BGM", "bgm_volume"], ["SFX", "sfx_volume"]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx >= 0:
			var v := clampf(float(_data.get(pair[1], 0.8)), 0.0, 1.0)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))

static func reset_defaults() -> void:
	_loaded = true
	_data = {
		"theme_id": "samsara",
		"lobby_landscape": false,
		"star_dijie": false,
		"star_auto": true,
		"ronia_auto": true,
		"blades_auto": true,
		"ronia_frame": -1,
		"blades_frame": -1,
		"master_volume": 0.85,
		"bgm_volume": 0.70,
		"sfx_volume": 0.85,
		"muted": false,
		"anim_speed": 1.0,
		"auto_pass_empty": true,
		"confirm_play": false,
		"show_combat_preview": true,
		"duel_tilt": false,
		"duel_full_cards": false,
		"reduce_motion": false,
		"default_difficulty": 1,
		"mana_rule_mode": DuelRules.DEFAULT_MODE,
		"active_deck_name": "",
	}
	apply_audio()
	save_settings()
	var bus := _event_bus()
	if bus:
		bus.theme_changed.emit("samsara")
		bus.settings_changed.emit()

static func _event_bus() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		return tree.root.get_node_or_null("EventBus")
	return null
