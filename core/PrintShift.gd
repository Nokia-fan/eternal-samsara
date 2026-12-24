extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")

static func choices(s: GameState, p: int, c: CardData) -> Dictionary:
	if s.response_player >= 0 or s.is_game_over or s.current_phase != Enums.Phase.ACTION or s.active_player_id != p:
		return {}
	if not s.hand[p].has(c) or c.card_type != Enums.CardType.BATTLE_SPIRIT:
		return {}
	if s.used.has("shift") or not _shift_threshold(c,s.mana_zone[p]):
		return {}
	var marker := _marker(c.effect_text)
	if marker.is_empty(): return {}
	var options := {}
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
				if other != u and other.card_data.unique_group == c.unique_group: group_conflict = true
			if group_conflict: continue
		var zone := "攻击" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
		options["变幻 · %s区 %d · %s → %s" % [zone,u.slot_index+1,u.card_data.card_name,c.card_name]] = _shift.bind(s,p,c,u)
	return options

static func _marker(text: String) -> String:
	text = text.get_slice("\n",0)
	var start := text.find("变幻「")
	if start < 0: return ""
	start += "变幻「".length()
	var end := text.find("」",start)
	return text.substr(start,end-start) if end > start else ""

static func _shift_threshold(c: CardData,mana: Array) -> bool:
	var shift_word := c.effect_text.find("变幻")
	if shift_word < 0: return false
	var prefix := c.effect_text.substr(0,shift_word).strip_edges().split(" ")[-1]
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

static func _shift(s: GameState,p: int,c: CardData,old: UnitInstance) -> Dictionary:
	if choices(s,p,c).is_empty(): return {}
	if old not in s.boards[p].get_attack_units()+s.boards[p].get_guard_units(): return {}
	if old.card_data.card_name == c.card_name or not old.card_data.card_name.contains(_marker(c.effect_text)): return {}
	var zone := old.current_zone
	var slot := old.slot_index
	if c.is_unique_on_field:
		for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if other != old and other.card_data.card_name == c.card_name: return {}
	if not c.unique_group.is_empty():
		for other: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
			if other != old and other.card_data.unique_group == c.unique_group: return {}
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
