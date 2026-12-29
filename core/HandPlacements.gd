extends RefCounted

## 官网 L121、L143、L255、L560。手牌规则不占用通常出牌次数。
## 选好材料和战位才支付，结算时以原来的法力石序号、手牌下标或战场实例复核。
const IDS := ["FH-19","SF-02","M8-50","MR-51"]
const R := preload("res://core/EarlyRules.gd")
const A := preload("res://core/M23Actions.gd")
const Rule := preload("res://core/StoneRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func has_fairy(s: GameState,p: int) -> bool:
	for u: UnitInstance in R.Members.all_units(s.boards[p]):
		if A.spirit(u.card_data,"妖精"): return true
	return false

static func _fire_spirit(s: GameState) -> bool:
	for board: BoardState in s.boards:
		for u: UnitInstance in R.Members.all_units(board):
			if u.card_data.card_type == SPIRIT and u.has_element(Enums.Element.FIRE): return true
	return false

static func _ready(s: GameState,p: int,c: CardData,turn: int) -> bool:
	if s.is_game_over or s.current_turn != turn or not s.has_priority(p) or c not in s.hand[p]: return false
	if c.id == "FH-19": return true
	if not s.boards[p].allows_unit(c) or not s.can_enter_from(p,c,"hand"): return false
	match c.id:
		"SF-02": return R.count(s,p,Enums.Element.FIRE,3,3) and _fire_spirit(s)
		"M8-50": return R.count(s,p,Enums.Element.EARTH,2,3)
		"MR-51": return R.count(s,p,Enums.Element.DARK,3,4)
	return false

static func _stone(s: GameState,p: int,c: CardData,serial: int,old: CardData) -> bool:
	var i := s.stone_index(p,serial)
	return i >= 0 and s.stones[p][i] == old and old.card_name != c.card_name and "妖精" in old.subtypes \
			and s.can_target_stone(p,serial,p) and preload("res://core/M23Field.gd").stone_can_move(s,p,p,serial)

static func _swap(s: GameState,p: int,c: CardData,turn: int,serial: int,old: CardData) -> void:
	if not _ready(s,p,c,turn) or not _stone(s,p,c,serial,old): return
	if s.replace_stone(p,serial,c,"hand"): s.rule_action_resolved(p)

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var turn := s.current_turn
	if not _ready(s,p,c,turn): return {}
	var out := {}
	if c.id == "FH-19":
		for i in s.stones[p].size():
			var serial := s.stone_id(p,i)
			var old: CardData = s.stones[p][i]
			if _stone(s,p,c,serial,old):
				out["替换法力石%d · %s" % [i+1,old.card_name]] = R.instant(_swap.bind(s,p,c,turn,serial,old))
		return out
	if c.id == "SF-02": return _slots(s,p,c,turn,{})
	for entry: Dictionary in _materials(s,p,c):
		if not _has_room(s,p,entry): continue
		out[entry.label] = Rule.Command.new(Callable(),_slots.bind(s,p,c,turn,entry)).as_callable()
	return out

static func _materials(s: GameState,p: int,c: CardData) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	if c.id == "M8-50":
		for i in s.hand[p].size():
			var other: CardData = s.hand[p][i]
			if other != c and A.spirit(other,"变形师") and s.hand_total(p,other) <= 7:
				pool.append({"index":i,"card":other,"label":"移出手牌%d · %s，抽一张" % [i+1,other.card_name]})
	elif c.id == "MR-51":
		for u: UnitInstance in R.Members.all_units(s.boards[p]):
			if "梦" in u.card_data.card_name and R.target(s,p,c,u,false,false):
				pool.append({"unit":u,"label":"破坏"+R.label(p,u)})
		for item: Dictionary in Magic.entries(s,p,true,c):
			if "梦" in item.card.card_name and A.magic_valid(s,p,c,p,item):
				pool.append({"magic":item,"label":"破坏"+Magic.target_label(p,p,item)})
	return pool

static func _available(s: GameState,p: int,entry: Dictionary,z: Enums.ZoneType,i: int) -> bool:
	if s.boards[p].is_slot_empty(z,i): return true
	var occupant: UnitInstance = (s.boards[p].attack_slots if z == R.ATK else s.boards[p].defense_slots)[i]
	return occupant != null and entry.get("unit") == occupant

static func _has_room(s: GameState,p: int,entry: Dictionary) -> bool:
	for z: Enums.ZoneType in [R.DEF,R.ATK]:
		for i in 3:
			if _available(s,p,entry,z,i): return true
	return false

static func _slots(s: GameState,p: int,c: CardData,turn: int,entry: Dictionary) -> Dictionary:
	if not _ready(s,p,c,turn) or (not entry.is_empty() and entry not in _materials(s,p,c)): return {}
	var out := {}
	for z: Enums.ZoneType in [R.DEF,R.ATK]:
		for i in 3:
			if _available(s,p,entry,z,i):
				out[PrintDuel.placement_label(c,z,i)] = R.instant(_commit.bind(s,p,c,turn,entry,z,i))
	return out

static func _commit(s: GameState,p: int,c: CardData,turn: int,entry: Dictionary,z: Enums.ZoneType,i: int) -> Dictionary:
	if not _ready(s,p,c,turn) or not _available(s,p,entry,z,i): return {}
	if not entry.is_empty() and entry not in _materials(s,p,c): return {}
	s.rule_action_resolved(p)
	var place := PrintDuel._place_by_effect.bind(s,p,c,s.hand[p],z,i,false,Callable())
	if c.id == "M8-50":
		if not s.move_card_to_removed(p,entry.card,"hand",entry.index): return {}
		return s.draw_then(p,1,place)
	if c.id == "MR-51":
		var finish := _place_dream.bind(s,p,c,z,i,turn)
		if entry.has("magic"):
			Magic.destroy_target(s,p,entry.magic,p,c,false,finish)
		elif R.Members.leave(s,entry.unit,s.graveyard[p],null,true,false,p,false,true,finish):
			# 恶梦骑士自身被破坏后改为移出，仍然支付了破坏代价。
			if s.boards[p].is_slot_empty(z,i): finish.call()
		return {}
	return PrintDuel.resolve(place)

static func _place_dream(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int,turn: int) -> void:
	if s.current_turn != turn: return
	PrintDuel._place_by_effect(s,p,c,s.hand[p],z,i,false,_arm_discard.bind(s,1-p))

static func _arm_discard(s: GameState,p: int) -> void:
	var key := "dream_discard:%d" % p
	s.used[key] = int(s.used.get(key,0))+1

## 延迟效果归属原规则，实际选手牌的一方是离场战魂的控制者。
static func on_leave(s: GameState,u: UnitInstance,zone: String) -> void:
	if u.card_data.card_type != SPIRIT or u.face_down: return
	var p := u.owner_id
	var key := "dream_discard:%d" % p
	if s.used.has(key):
		var count := int(s.used[key])
		s.used.erase(key)
		for i in count:
			s.queue_card_event(p,CardDatabase.get_card("MR-51"),_discard,{"effect_kind":"rule","effect_controller":1-p})
	if zone != "grave" or "英灵" not in u.card_data.subtypes: return
	for magic: CardData in s.boards[p].magic_slots:
		if magic and magic.id == "GT-127" and R.magic_active(s,magic):
			s.queue_card_event(p,magic,_home)

static func _discard(s: GameState,event: Dictionary) -> Dictionary:
	return A.discard(s,event.owner_id)

static func _home(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var out := {}
	for u: UnitInstance in R.field_units(s,p,event.card,[1-p],true):
		out["梦中故乡 · 移回手牌 · "+R.label(p,u)] = R.move.bind(s,p,event.card,u,s.hand[1-p])
	return R.optional(out)
