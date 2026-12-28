extends RefCounted

const TEMPLE := "M12-84"
const IDS := ["M10-98","M9-71","M9-98","SP-64","M10-93",TEMPLE]
const Magic := preload("res://core/FieldMagic.gd")
const Command := preload("res://core/StoneRules.gd").Command
const DARK := Enums.Element.DARK

static func _ready_to_place(s: GameState,p: int,c: CardData) -> bool:
	if not s.has_priority(p) or c not in s.extra_deck[p] or not s.can_enter_from(p,c,"extra"): return false
	var b := s.boards[p]
	if b.sea_replaces_magic or (c.is_unique_on_field and b.has_magic_named(c.card_name)): return false
	match c.id:
		"M10-93":
			if s.mana_count(p) < 4 or s.mana_count(p,Enums.Element.LIGHT) < 2 or s.used.has("eden:%d" % p): return false
			for item: Dictionary in Magic.entries(s,p,false):
				if "神键召唤" in item.card.card_name: return false
			return true
		"M10-98": return s.mana_count(p) >= 4 and s.mana_count(p,DARK) >= 2
		"M9-71":
			if s.mana_count(p,Enums.Element.FIRE) < 2: return false
			for u: UnitInstance in b.face_up_units():
				if u.card_data.card_name == "歌巫伎后—出云阿国": return true
		"M9-98": return s.can_exile_grave(p,p)
		"SP-64":
			if s.extra_deck[p].count(CardDatabase.get_card("M9-69")) < 3: return false
			for u: UnitInstance in b.face_up_units():
				if u.card_data.card_name != "天魁": continue
				for entry: Dictionary in u.attached_enchantments:
					if entry.card.card_name == "星武拟态·雅典娜": return true
	return false

static func options(s: GameState,p: int,c: CardData) -> Dictionary:
	if c.id == TEMPLE: return _temple_options(s,p,c)
	if not _ready_to_place(s,p,c): return {}
	var out := {}
	if c.id == "M10-93":
		for key: CardData in s.extra_deck[p]:
			if not Magic.is_spell(key) or "神键召唤" not in key.card_name or not s.can_enter_from(p,key,"extra"): continue
			for host: UnitInstance in s.boards[p].face_up_units():
				if not _eden_host(p,key,host): continue
				var row := "攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
				var label := "%s → %s%d · %s" % [key.card_name,row,host.slot_index+1,host.card_data.card_name]
				out[label] = Command.new(_bind_key.bind(s,p,c,key,host)).as_callable()
	elif c.id == "M10-98":
		for zone: String in ["手牌","墓地"]:
			var pile := s.hand[p] if zone == "手牌" else s.graveyard[p]
			for hero: CardData in pile:
				if hero.card_type != Enums.CardType.BATTLE_SPIRIT or "汉尼拔" not in hero.card_name: continue
				var moves := PrintDuel.placement_options(s,p,hero,pile,false,_finish.bind(s,p,c))
				for label: String in moves:
					out[zone+" · "+label+" → 突袭罗马帝国"] = Command.new(_place_hero.bind(s,p,c,zone,pile,moves[label])).as_callable()
	elif c.id == "M9-98":
		var dark: Array[CardData] = []
		var other: Array[CardData] = []
		for spell: CardData in s.graveyard[p]:
			if not Magic.is_spell(spell) or "元素" not in spell.subtypes or not s.can_move_grave(p,spell): continue
			if spell.primary_element == DARK: dark.append(spell)
			else: other.append(spell)
		for i in dark.size():
			for j in range(i+1,dark.size()):
				for third: CardData in other:
					var label := "移出 %s、%s、%s → 放置进魔法区" % [dark[i].card_name,dark[j].card_name,third.card_name]
					out[label] = Command.new(_elements.bind(s,p,c,[dark[i],dark[j],third])).as_callable()
	else:
		var label := "移出三张神威天拒 → 放置进魔法区" if c.id == "SP-64" else "规则 · 放置幻霞樱舞阵"
		out[label] = Command.new(_direct.bind(s,p,c)).as_callable()
	return out

static func _temple_ready(s: GameState,p: int,c: CardData) -> bool:
	return s.has_priority(p) and c in s.extra_deck[p] and s.mana_count(p) >= 4 and not s.used.has("temple:%d" % p)

static func _temple_payment(s: GameState,p: int,c: CardData,unit: UnitInstance) -> bool:
	return unit in s.boards[p].face_up_units() and unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
		and unit.current_ap == 5 and not s.blocks_effect_move(unit,p,c) and unit.allows_effect(p,c,false,"rule")

static func _temple_legend(s: GameState,p: int,unit: UnitInstance,legend: CardData) -> bool:
	if legend not in s.extra_deck[p] or "传说" not in legend.subtypes: return false
	if not s.boards[p].allows_unit(legend) or not s.can_enter_from(p,legend,"extra"): return false
	for trait_name: String in unit.card_data.subtypes:
		if trait_name in legend.subtypes: return true
	return false

static func _temple_options(s: GameState,p: int,c: CardData) -> Dictionary:
	var choices := {}
	if not _temple_ready(s,p,c): return choices
	var board := s.boards[p]
	for unit: UnitInstance in board.face_up_units():
		if not _temple_payment(s,p,c,unit): continue
		var row := "攻" if unit.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
		for legend: CardData in s.extra_deck[p]:
			if not _temple_legend(s,p,unit,legend): continue
			for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
				for slot in 3:
					if not board.is_slot_empty(zone,slot) and (zone != unit.current_zone or slot != unit.slot_index): continue
					var label := "移出%s%d %s · %s" % [row,unit.slot_index+1,unit.card_data.card_name,PrintDuel.placement_label(legend,zone,slot)]
					choices[label] = Command.new(_temple_exchange.bind(s,p,c,unit,legend,zone,slot,s.current_turn)).as_callable()
	return choices

static func _temple_exchange(s: GameState,p: int,c: CardData,unit: UnitInstance,legend: CardData,zone: Enums.ZoneType,slot: int,turn: int) -> void:
	if s.current_turn != turn or not _temple_ready(s,p,c) or not _temple_payment(s,p,c,unit): return
	if not _temple_legend(s,p,unit,legend): return
	if not s.boards[p].is_slot_empty(zone,slot) and (zone != unit.current_zone or slot != unit.slot_index): return
	if not s.leave_field(unit,s.removed[p],null,false,false,p): return
	s.used["temple:%d" % p] = true
	PrintDuel._place_by_effect(s,p,legend,s.extra_deck[p],zone,slot,false,Callable())
	s.rule_action_resolved(p)

static func _eden_host(p: int,key: CardData,host: UnitInstance) -> bool:
	return host.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "神眷" in host.card_data.subtypes and host.allows_enchant(p,key)

static func _bind_key(s: GameState,p: int,c: CardData,key: CardData,host: UnitInstance) -> void:
	if not _ready_to_place(s,p,c) or key not in s.extra_deck[p] or not s.can_enter_from(p,key,"extra"): return
	if host not in s.boards[p].face_up_units() or not _eden_host(p,key,host): return
	s.used["eden:%d" % p] = true
	s.extra_deck[p].erase(key)
	preload("res://core/M23Enchants.gd").attach(s,p,key,host)
	s.rule_action_resolved(p)

static func end_turn(s: GameState,p: int) -> void:
	if CardDatabase.get_card("M10-93") not in s.extra_deck[p]: return
	for item: Dictionary in Magic.entries(s,p,false):
		if "神键召唤" in item.card.card_name and Magic._detach(s,p,item):
			s.extra_deck[p].append(item.card)

static func _place_hero(s: GameState,p: int,c: CardData,zone: String,pile: Array,move: Callable) -> void:
	if not is_same(pile,s.hand[p] if zone == "手牌" else s.graveyard[p]): return
	if _ready_to_place(s,p,c): PrintDuel.resolve(move)

static func _elements(s: GameState,p: int,c: CardData,costs: Array) -> void:
	if not _ready_to_place(s,p,c): return
	for spell: CardData in costs:
		if s.graveyard[p].count(spell) < costs.count(spell) or not s.can_move_grave(p,spell): return
	for spell: CardData in costs:
		if not s.move_card_to_removed(p,spell,"graveyard"): return
	_finish(s,p,c)

static func _direct(s: GameState,p: int,c: CardData) -> void:
	if not _ready_to_place(s,p,c): return
	if c.id == "SP-64":
		for i in 3:
			if not s.move_card_to_removed(p,CardDatabase.get_card("M9-69"),"extra"): return
	_finish(s,p,c)

static func _finish(s: GameState,p: int,c: CardData) -> void:
	if c in s.extra_deck[p] and s.boards[p].add_magic(c):
		s.extra_deck[p].erase(c)
		s.rule_action_resolved(p)
		s.refresh_print_effects()
