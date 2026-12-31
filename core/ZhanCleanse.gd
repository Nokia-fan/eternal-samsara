extends RefCounted

static func clear(s: GameState,p: int,u: UnitInstance) -> void:
	if not u or u.owner_id != p: return
	var opponent := 1-p
	_cancel_returns(s,u,"bowl_returns",p)
	_cancel_returns(s,u,"m23_return_%d" % opponent)
	for prefix: String in preload("res://core/FieldDelays.gd").FIELD_MARKS:
		var key := prefix + str(u.get_instance_id())
		var controller: Variant = s.used.get(key)
		if controller is int and controller == opponent: s.used.erase(key)
	u.clearing_effects = true
	for flag: StringName in u.effect_flag_sources.keys():
		var sources: Dictionary = u.effect_flag_sources[flag]
		if sources.erase(opponent) and sources.is_empty():
			u.set(flag,false)
			u.effect_flag_sources.erase(flag)
	var ap := _remove_stat(u,&"temporary_ap_bonus",opponent)
	var dp := _remove_stat(u,&"temporary_dp_bonus",opponent)
	u.temporary_ap_bonus -= ap
	u.temporary_dp_bonus -= dp
	if ap:
		u._raw_ap -= ap
		u._attack_changed()
	u._raw_max_dp -= dp
	u._raw_dp -= dp
	u.clearing_effects = false
	s.refresh_print_effects()

static func _remove_stat(u: UnitInstance,stat: StringName,opponent: int) -> int:
	var sources: Dictionary = u.effect_stat_sources.get(stat,{})
	var amount := int(sources.get(opponent,0))
	sources.erase(opponent)
	return amount

static func _cancel_returns(s: GameState,u: UnitInstance,key: String,prior_owner: int = -1) -> void:
	var entries: Array = s.used.get(key,[])
	for i in range(entries.size()-1,-1,-1):
		var entry: Dictionary = entries[i]
		var target: UnitInstance = entry.get("unit",entry.get("target"))
		if target and target.current_target() == u and (prior_owner < 0 or entry.get("owner") == prior_owner):
			entries.remove_at(i)
	if entries.is_empty(): s.used.erase(key)
