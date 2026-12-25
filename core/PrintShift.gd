extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")

static func choices(s: GameState, p: int, c: CardData) -> Dictionary:
	if s.response_player >= 0 or s.is_game_over or s.current_phase != Enums.Phase.ACTION or s.active_player_id != p:
		return {}
	if not s.hand[p].has(c) or c.card_type != Enums.CardType.BATTLE_SPIRIT:
		return {}
	if s.used.has("shift"):
		return {}
	var entries := _shift_entries(c.effect_text)
	if entries.is_empty(): return {}
	var options := {}
	for entry: Dictionary in entries:
		var marker: String = entry.marker
		var cost_text: String = entry.cost
		if not _cost_text_met(cost_text, s.mana_zone[p]):
			continue
		for u: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			if u.card_data.card_name == c.card_name or not u.card_data.card_name.contains(marker): continue
			if c.is_unique_on_field:
				var duplicate := false
				for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
					if other != u and other.card_data.card_name == c.card_name: duplicate = true
				if duplicate: continue
			if not c.unique_group.is_empty():
				var group_conflict := false
				for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
					if other != u and other.card_data.card_name.contains(c.unique_group): group_conflict = true
				if group_conflict: continue
			if c.is_round_unique and s.used.has("ru_%d_%s" % [p, c.card_name]): continue
			if c.is_sanctuary:
				var sanc_conflict := false
				for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
					if other != u and other.card_data.is_sanctuary: sanc_conflict = true
				for m: CardData in s.boards[p].magic_slots:
					if m != null and m.is_sanctuary: sanc_conflict = true
				if sanc_conflict: continue
			var zone := "攻击" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
			var label := "变幻 · %s区 %d · %s → %s" % [zone,u.slot_index+1,u.card_data.card_name,c.card_name]
			if not options.has(label):
				options[label] = _shift.bind(s,p,c,u,marker)
	return options

static func _marker(text: String) -> String:
	var entries := _shift_entries(text)
	return str(entries[0].marker) if not entries.is_empty() else ""

static func _shift_entries(text: String) -> Array[Dictionary]:
	var header := text.get_slice("\n", 0)
	var result: Array[Dictionary] = []
	var regex := RegEx.new()
	regex.compile("((?:\\[[火水风地光暗无]\\d+\\]|[火水风地光暗无]\\d+)+)变幻[「『]([^」』]+)[」』]")
	for m: RegExMatch in regex.search_all(header):
		result.append({"cost": m.get_string(1), "marker": m.get_string(2)})
	return result

static func _shift_threshold(c: CardData, mana: Array) -> bool:
	var entries := _shift_entries(c.effect_text)
	for entry: Dictionary in entries:
		if _cost_text_met(str(entry.cost), mana):
			return true
	return false

static func _cost_text_met(prefix: String, mana: Array) -> bool:
	var required := {"火":0,"水":0,"风":0,"地":0,"光":0,"暗":0,"无":0}
	var regex := RegEx.new()
	regex.compile("([火水风地光暗无])([0-9]+)")
	for match: RegExMatch in regex.search_all(prefix):
		required[match.get_string(1)] += int(match.get_string(2))
	var enum_map := {"火":Enums.Element.FIRE,"水":Enums.Element.WATER,"风":Enums.Element.WIND,"地":Enums.Element.EARTH,"光":Enums.Element.LIGHT,"暗":Enums.Element.DARK,"无":Enums.Element.NEUTRAL}
	var total := 0
	for key: String in required: total += required[key]
	if total == 0 or mana.size() < total: return false
	for key: String in required:
		if key == "无": continue
		if mana.count(enum_map[key]) < required[key]: return false
	return true

static func _shift(s: GameState,p: int,c: CardData,old: UnitInstance,marker: String = "") -> Dictionary:
	if choices(s,p,c).is_empty(): return {}
	if old not in s.boards[p].get_attack_units()+s.boards[p].get_guard_units(): return {}
	var target_marker := marker if not marker.is_empty() else _marker(c.effect_text)
	if old.card_data.card_name == c.card_name or not old.card_data.card_name.contains(target_marker): return {}
	var zone := old.current_zone
	var slot := old.slot_index
	if c.is_unique_on_field:
		for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if other != old and other.card_data.card_name == c.card_name: return {}
	if not c.unique_group.is_empty():
		for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if other != old and other.card_data.card_name.contains(c.unique_group): return {}
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p, c.card_name]): return {}
	if c.is_sanctuary:
		for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if other != old and other.card_data.is_sanctuary: return {}
		for m: CardData in s.boards[p].magic_slots:
			if m != null and m.is_sanctuary: return {}
	if c.is_round_unique:
		s.used["ru_%d_%s" % [p, c.card_name]] = true
	var replacement := UnitInstance.new(c,p,slot,zone)
	replacement.attacks_performed_this_turn = old.attacks_performed_this_turn
	replacement.has_attacked_this_turn = old.has_attacked_this_turn
	s.leave_field(old,s.hand[p])
	replacement.current_ap += old.current_ap-old.card_data.attack_power
	replacement.current_dp += old.current_dp-old.card_data.defense_power
	replacement.max_dp += old.max_dp-old.card_data.defense_power
	replacement.is_frozen = old.is_frozen
	replacement.temporary_first_strike = old.temporary_first_strike
	replacement.temporary_ap_bonus = old.temporary_ap_bonus
	replacement.temporary_piercing = old.temporary_piercing
	if not s.boards[p].place_unit(replacement,zone,slot):
		return {}
	s.hand[p].erase(c)
	s.used["shift"] = true
	if replacement.is_destroyed():
		s.leave_field(replacement,s.graveyard[p])
		return {}
	if c.id in ["M1-91","G2-142"]:
		s.draw_card(p)
	return Duel.entry_options(s,replacement)
