extends RefCounted

## 测试专用。只布置回合初态，不调用入场、起动或攻击，为效果保留独立的触发时点。
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const STONES := ["MS-FIRE","MS-WATER","MS-WIND","MS-EARTH","MS-LIGHT","MS-DARK"]
const Stats := preload("res://core/FantasyDamage.gd")
const TOP := "07,24,13,34,06,49,11,30,33,18,79,32"
const BASE := "res://tests/g1_review/"

static func data(code: String) -> CardData:
	var c := CardDatabase.get_card(code if not code.left(1).is_valid_int() else "G1-"+code)
	assert(c != null,"未入库的复测素材 "+code)
	return c

static func cards(list: String) -> Array:
	var result := []
	for code: String in list.split(",",false):
		result.append(data(code))
	return result

static func ids(list: Array) -> Array:
	var out := []
	for x: Variant in list:
		if x is Dictionary:
			x = x.card
		if x:
			out.append(x.id)
	return out

static func rows(filename: String) -> Array[PackedStringArray]:
	var result: Array[PackedStringArray] = []
	var file := FileAccess.open(BASE+filename+".psv",FileAccess.READ)
	assert(file != null)
	var columns := file.get_line().split("|").size()
	while not file.eof_reached():
		var line := file.get_line()
		if line.is_empty() or line.begins_with("#"): continue
		var row := line.split("|")
		assert(row.size() == columns,filename+" 列数错误 "+line)
		result.append(row)
	return result

static func place(s: GameState, code: String, p: int = 0, z: Enums.ZoneType = ATK, i: int = 0) -> UnitInstance:
	var unit := UnitInstance.new(data(code),p,i,z)
	unit.entered_turn = 1
	var placed := s.boards[p].place_unit(unit,z,i)
	assert(placed,code+" 无法设置战位")
	return unit

static func scene(code: String, setup: String) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 7
	var values := {"t": TOP, "T": "07,13,24,32,18,34", "f":"", "F":"-"}
	for pair: String in setup.replace("*",code).split(" ",false):
		var parts := pair.split("=")
		assert(parts.size() == 2)
		values[parts[0]] = parts[1]
	if values.f == "":
		# 默认取当前手牌第一张的刚好费用。对零费用、变幻、减费场景显式指定。
		if values.has("h"):
			var c := data(values.h.get_slice(",",0))
			for color: int in c.element_cost:
				values.f += str(color).repeat(c.element_cost[color])
			values.f += "0".repeat(maxi(0,c.total_cost-values.f.length()))
	for key: String in values:
		var p := 0 if key == key.to_lower() else 1
		var v: String = values[key]
		match key.to_lower():
			"h": s.hand[p] = cards(v)
			"t": s.deck[p] = cards(v)
			"g": s.graveyard[p] = cards(v)
			"e": s.extra_deck[p] = cards(v)
			"l": s.player_hp[p] = int(v)
			"s":
				for c: CardData in cards(v): s.add_stone(p,c,false,true)
			"f":
				if v == "-": continue
				for i: String in v:
					assert(i.is_valid_int() and int(i) < 6)
					s.add_stone(p,data(STONES[int(i)]),false,true)
			"a","d","m":
				var slot := 0
				for item: String in v.split(","):
					if item != "-":
						if key.to_lower() == "m":
							var placed := s.boards[p].place_magic(data(item),slot)
							assert(placed)
						else:
							place(s,item,p,ATK if key.to_lower() == "a" else DEF,slot)
					slot += 1
			_: assert(false,"未知配置 "+key)
	return s

static func unit_state(s: GameState, u: UnitInstance) -> Dictionary:
	var stats := Stats.combat_stats(s,u)
	return {
		"id":u.card_data.id, "name":u.card_data.card_name,
		"ap":stats.x, "dp":stats.y, "raw":[u.current_ap,u.current_dp], "max_dp":u.max_dp,
		"zone":("攻" if u.current_zone == ATK else "防")+str(u.slot_index+1),
		"attacks":u.attacks_performed_this_turn, "can_attack":u.can_attack(),
		"first":u.strikes_first(), "stealth":u.has_stealth, "resist":maxi(u.card_data.magic_resist,u.temporary_magic_resist),
		"unpreventable":u.temporary_unpreventable or u.card_data.damage_unpreventable,
		"traits":u.card_data.subtypes.duplicate(), "element":u.card_data.primary_element,
		"immune":u.immune_to_opponent_effects(), "mount":ids(u.mounted_spirits),
		"arms":ids(u.attached_arms), "enchant":ids(u.attached_enchantments)
	}

static func state(s: GameState) -> Dictionary:
	var players := []
	for p in 2:
		var units := []
		for u: UnitInstance in s.boards[p].face_up_units(true):
			units.append(unit_state(s,u))
		players.append({"hp":s.player_hp[p], "units":units, "magic":ids(s.boards[p].magic_slots),
			"stone":ids(s.stones[p]), "mana":s.mana_zone[p].duplicate(),
			"hand":ids(s.hand[p]), "deck":ids(s.deck[p]), "grave":ids(s.graveyard[p]),
			"removed":ids(s.removed[p]), "extra":ids(s.extra_deck[p])})
	return {"sides":players, "turn":s.current_turn, "active":s.active_player_id,
		"over":s.is_game_over,"winner":s.winner_id,"reason":s.game_over_reason,
		"phase":Enums.Phase.find_key(s.current_phase), "priority":s.response_player,
		"chain":s.effect_chain.items.size(), "pending":s.pending_leave_triggers.size()}

static func dump(filename: String, result: Variant) -> void:
	var path := OS.get_environment("G1_OUT").path_join(filename+".json")
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file != null,"不能写入报告 "+path)
	file.store_line(JSON.stringify(result))
	file.close()
