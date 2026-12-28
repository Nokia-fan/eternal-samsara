extends RefCounted

## 206.5、302.3。出场和起动都进连锁。失去阵型条件只会暂时失去效果。
const Runes := preload("res://core/PrintRunes.gd")
const SHOT := ["M1-145","G2-257","WD-96"]
const SUPPLY := ["M2-115","G2-261"]
const IDS := SHOT + SUPPLY + ["WD-104","P1-99","MR-107","QX-110"]
const Magic := preload("res://core/FieldMagic.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func qualified(s: GameState,p: int,c: CardData) -> bool:
	var b := s.boards[p]
	if b.sea_replaces_magic: return false
	var attack := 0
	var guard := 0
	var count := 0
	for u: UnitInstance in b.face_up_units():
		var traits := u.card_data.subtypes
		if c.id == "MR-107" and "雷" in traits: count += 1
		if c.id in SUPPLY and "海盗" in traits: count += 1
		if u.card_data.card_type != SPIRIT: continue
		if c.id == "P1-99" and "武将" in traits: count += 1
		if c.id == "QX-110" and ("豪杰" in traits or "铠战士" in traits):
			if u.current_zone == ATK: attack += 1
			if u.current_zone == DEF: guard += 1
		if c.id in SHOT and "机械" in traits:
			if u.current_zone == ATK and u.current_dp >= 4: attack += 1
			if u.current_zone == DEF and "远程" in traits: guard += 1
		if c.id == "WD-104" and "远程" in traits: count += 1
	if c.id == "MR-107":
		for entry: Dictionary in Magic.entries(s,p,false):
			if "雷" in entry.card.subtypes: count += 1
		return count >= 3
	if c.id == "P1-99": return count >= 1
	if c.id == "QX-110": return attack >= 2 and guard >= 2
	if c.id in SHOT: return attack >= 1 and guard >= 1
	if c.id in SUPPLY: return count >= 3
	return c.id == "WD-104" and count >= 2

static func _can_play(s: GameState,p: int,c: CardData) -> bool:
	return c.id in IDS and c in s.extra_deck[p] and s.current_phase == Enums.Phase.ACTION \
		and s.active_player_id == p and s.effect_chain.items.is_empty() and qualified(s,p,c)

static func play(s: GameState,p: int,c: CardData) -> Dictionary:
	var key := "play_formation:%d" % p
	if not s.has_priority(p) or s.used.has(key) or not _can_play(s,p,c): return {}
	var command := Runes.Activation.new(s,p,c,key,_can_play.bind(s,p,c),s.resolve_formation.bind(p,c))
	command.zone_override = "extra_formation"
	return {"使用阵型 · "+c.card_name:command.command()}

static func _ready(s: GameState,p: int,c: CardData,serial: int) -> bool:
	var b := s.boards[p]
	if c.id == "P1-99" and s.mana_zone[p].size() < 6: return false
	return s.active_player_id == p and b.formation_slot == c and b.formation_generation == serial and qualified(s,p,c)

static func actions(s: GameState,p: int,c: CardData) -> Dictionary:
	var serial := s.boards[p].formation_generation
	if not c or not s.has_priority(p) or not _ready(s,p,c,serial): return {}
	var key := "formation:%d:%d" % [p,serial]
	if c.id in SUPPLY and s.used.has(key): key += ":2"
	if s.used.has(key): return {}
	var out := {}
	if c.id in SHOT:
		for owner in 2:
			for target: UnitInstance in s.boards[owner].face_up_units():
				if not _target(s,p,c,target): continue
				var label := "移出阵型 · 5点神圣伤害 · "+("我方" if owner == p else "对方")+PrintDuel.TurnUnits.name_at(target)
				out[label] = _shoot.bind(s,p,c,serial,target)
	if c.id in SUPPLY: out["抽一张，再舍弃一张手牌"] = _supply.bind(s,p)
	if c.id == "P1-99": out = _duels(s,p,c)
	if c.id == "MR-107": out = _thunder(s,p,c)
	if c.id == "QX-110": out = _exchanges(s,p,c)
	if c.id == "WD-104": out["对方所有战魂各受1点物理伤害"] = _volley.bind(s,p,c)
	for title: String in out:
		var command := Runes.Activation.new(s,p,c,key,_ready.bind(s,p,c,serial),out[title])
		command.zone_override = "formation"
		out[title] = command.command()
	return out

static func _target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u in s.boards[u.owner_id].face_up_units() and u.card_data.card_type == SPIRIT and u.allows_effect(p,c)

static func _shoot(s: GameState,p: int,c: CardData,serial: int,u: UnitInstance) -> void:
	var b := s.boards[p]
	var victim := u.current_target()
	if b.formation_slot != c or b.formation_generation != serial or not _target(s,p,c,victim): return
	s.removed[p].append(b.remove_formation())
	s.queue_banish_trigger(p,c,"field")
	var result := DamageResolver.hit(s,victim,5,null,false,true,true)
	if DamageResolver.apply_hit(s,victim,result): s.leave_field(victim,s.graveyard[victim.owner_id],null,false,true)

static func _supply(s: GameState,p: int) -> Dictionary:
	var out := {}
	if not s.draw_card(p): return out
	for card: CardData in s.hand[p]:
		out["舍弃 · "+card.card_name+" · "+card.id] = s.discard_card.bind(p,card)
	return out

static func _volley(s: GameState,p: int,c: CardData) -> void:
	var fallen: Array[UnitInstance] = []
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if _target(s,p,c,target) and DamageResolver.deal(s,target,1): fallen.append(target)
	for target: UnitInstance in fallen: s.leave_field(target,s.graveyard[1-p],null,false,true)

static func _duels(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for ally: UnitInstance in s.boards[p].face_up_units():
		if not _target(s,p,c,ally): continue
		for foe: UnitInstance in s.boards[1-p].face_up_units():
			if not _target(s,p,c,foe): continue
			var label := "单挑 · "+PrintDuel.TurnUnits.name_at(ally)+" → "+PrintDuel.TurnUnits.name_at(foe)
			out[label] = _mark.bind(s,p,c,ally,foe)
	return out

static func _mark(s: GameState,p: int,c: CardData,ally: UnitInstance,foe: UnitInstance) -> void:
	ally = ally.current_target()
	foe = foe.current_target()
	if ally.owner_id != p or foe.owner_id == p or not _target(s,p,c,ally) or not _target(s,p,c,foe): return
	s.used["showdown:%d" % p] = [ally,foe]

static func on_destroy(s: GameState,source: UnitInstance,victim: UnitInstance) -> void:
	for p in 2:
		var key := "showdown:%d" % p
		if not s.used.has(key): continue
		var pair: Array = s.used[key]
		if pair[0].current_target() == source and pair[1].current_target() == victim:
			s.used.erase(key)
			if not s.player_immune_to(1-p,p): s.apply_damage_to_player(1-p,10,false,p)

static func _thunder(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	var costs := Magic.entries(s,p)
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.allows_effect(p,c):
			costs.append({"unit":u,"card":u.card_data,"label":PrintDuel.TurnUnits.name_at(u)})
	for cost: Dictionary in costs:
		if "雷" not in cost.card.subtypes: continue
		for foe: UnitInstance in s.boards[1-p].face_up_units():
			if _target(s,p,c,foe) and foe.card_data.total_cost < cost.card.total_cost:
				out["破坏%s → %s" % [cost.label,PrintDuel.TurnUnits.name_at(foe)]] = _strike.bind(s,p,c,cost,foe)
	return out

static func _strike(s: GameState,p: int,c: CardData,cost: Dictionary,foe: UnitInstance) -> void:
	var amount: int = cost.card.total_cost
	if cost.has("unit"):
		var u: UnitInstance = cost.unit.current_target()
		if u not in s.boards[p].face_up_units() or not u.allows_effect(p,c) or "雷" not in u.card_data.subtypes: return
		amount = u.card_data.total_cost
		if not s.leave_field(u,s.graveyard[p],null,false,true):
			# 无效破坏的询问结束后，只有实际破坏了作为前段对象的战魂才继续。
			for event: Dictionary in s.pending_leave_triggers:
				if event.get("kind") == preload("res://core/PrintDestruction.gd").EVENT and event.unit == u:
					event.after_destroy = _strike_enemy.bind(s,p,c,amount,foe)
					break
			return
	elif not Magic.destroy(s,p,cost,true,p): return
	_strike_enemy(s,p,c,amount,foe)

static func _strike_enemy(s: GameState,p: int,c: CardData,amount: int,foe: UnitInstance) -> void:
	foe = foe.current_target()
	if foe.owner_id != p and _target(s,p,c,foe) and foe.card_data.total_cost < amount:
		s.leave_field(foe,s.graveyard[1-p],null,false,true)

static func _movable(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.owner_id == p and _target(s,p,c,u) and not s.blocks_effect_move(u,p)

static func _exchanges(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	var attacks := s.boards[p].get_attack_units(false)
	var guards := s.boards[p].get_guard_units(false)
	for first: UnitInstance in attacks:
		for second: UnitInstance in attacks:
			if first.slot_index >= second.slot_index: continue
			for left: UnitInstance in guards:
				for right: UnitInstance in guards:
					if left == right: continue
					var group := [first,second,left,right]
					if not group.all(func(u: UnitInstance) -> bool: return _movable(s,p,c,u)): continue
					var label := "攻%d ↔ 防%d，攻%d ↔ 防%d" % [first.slot_index+1,left.slot_index+1,second.slot_index+1,right.slot_index+1]
					out[label] = _swap.bind(s,p,c,group)
	return out

static func _swap(s: GameState,p: int,c: CardData,group: Array) -> void:
	# 先验证四个对象，再同时互换。战区已满时也不需要临时空位。
	var cards: Array[UnitInstance] = []
	for old: UnitInstance in group:
		var u := old.current_target()
		if not _movable(s,p,c,u) or u.current_zone != (ATK if cards.size() < 2 else DEF): return
		cards.append(u)
	for i in 2:
		var a := cards[i]
		var d := cards[i+2]
		var slot := a.slot_index
		s.boards[p].attack_slots[slot] = d
		s.boards[p].defense_slots[d.slot_index] = a
		a.slot_index = d.slot_index
		d.slot_index = slot
		a.current_zone = DEF
		d.current_zone = ATK
	for u in cards: s.zone_moved(u,ATK if u.current_zone == DEF else DEF)
