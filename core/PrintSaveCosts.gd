extends RefCounted
## 先按来源区列出实际能支付的牌。放弃、费用不足或重放旧回调均不能领收益。
const Magic := preload("res://core/FieldMagic.gd")
const Damage := preload("res://core/DamageResolver.gd")
const Groups := preload("res://core/VehicleGroups.gd")

static func options(s: GameState,event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.unit
	var p := u.owner_id
	var out := {}
	var host: UnitInstance = event.get("mounted_host",u)
	_release_options(s,event,host,out)
	if host != u: return out
	if not u.effects_suppressed_this_turn:
		var id := u.card_data.id
		match id:
			"P3-X23":
				if s.mana_count(p,Enums.Element.LIGHT) >= 2 and not s.used.has("protect:%d:P3-X23" % p):
					_discard_options(s,event,id,"西游",out)
			"M12-81":
				_discard_options(s,event,id,"帝魂",out)
			"M12-33":
				if u.is_destroyed() and s.mana_count(p,Enums.Element.LIGHT) >= 2: _pay_options(s,event,id,out)
			"M13-15":
				if s.mana_count(p,Enums.Element.FIRE) >= 2: _pay_options(s,event,id,out)
			"M14-12":
				if event.enemy and u.is_destroyed(): _pay_options(s,event,id,out)
	if "封魔猎手" in u.card_data.subtypes:
		for magic: CardData in s.boards[p].magic_slots:
			if magic and magic.id == "M12-55" and u.allows_effect(p,magic):
				_discard_options(s,event,magic.id,"",out)
	if u.card_data.card_name == "地劫" and s.mana_count(p,Enums.Element.DARK) >= 1:
		_pay_options(s,event,"SP-128",out)
		for other: UnitInstance in s.boards[p].face_up_units():
			if other.card_data.id == "SP-128" and not other.effects_suppressed_this_turn and not other.blocks_effect_move():
				out["移出场上阎沙华 · 无效破坏"] = _pay.bind(s,event,"SP-128",other.card_data,"field",other)
	_group_options(s,event,out)
	return out

static func _group_options(s: GameState,event: Dictionary,out: Dictionary) -> void:
	var u: UnitInstance = event.unit
	var p := u.owner_id
	var b := s.boards[p]
	var attack := Enums.ZoneType.ATTACK_ZONE
	if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or u.blocks_effect_move(): return
	var earth := s.mana_count(p,Enums.Element.EARTH)
	if earth > 0 and u.current_zone != attack:
		for entry: Dictionary in u.attached_enchantments:
			if entry.card.id != "M12-69" or entry.owner_id != p or not u.allows_effect(p,entry.card): continue
			for slot in 3:
				if b.is_slot_empty(attack,slot):
					out["特勒骠 · 移到攻击区%d并无效破坏" % (slot+1)] = _move.bind(b,u,slot)
	if earth < 2 or s.mana_count(p) < 3 or "亡灵" not in u.card_data.subtypes: return
	for i in s.stones[p].size():
		var c: CardData = s.stones[p][i]
		if not c or c.id != "M12-31" or not b.allows_unit(c) or not u.allows_effect(p,c,true): continue
		for zone: Enums.ZoneType in [attack,Enums.ZoneType.DEFENSE_ZONE]:
			for slot in 3:
				if b.is_slot_empty(zone,slot):
					out["法力石%d · %s" % [i+1,PrintDuel.placement_label(c,zone,slot)]] = _scorpion.bind(s,event,s.stone_id(p,i),zone,slot)

static func _release_options(s: GameState,event: Dictionary,host: UnitInstance,out: Dictionary) -> void:
	if host.card_data.id != "SP-144" or host.effects_suppressed_this_turn: return
	var target: UnitInstance = event.unit
	var p := host.owner_id
	if target != host and not target.allows_effect(p,host.card_data,false,"automatic"): return
	var board := s.boards[p]
	for i in host.mounted_spirits.size():
		var rider := Groups.passenger(host,i)
		if not rider or board.forbids_unit(rider.card_data) or s.blocks_effect_move(rider,p): continue
		for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
			for slot in 3:
				if not board.is_slot_empty(zone,slot): continue
				out["解放%d · %s" % [i+1,PrintDuel.placement_label(rider.card_data,zone,slot)]] = _release.bind(s,event,host,i,zone,slot)

static func _release(s: GameState,event: Dictionary,host: UnitInstance,i: int,zone: Enums.ZoneType,slot: int) -> void:
	var u: UnitInstance = event.unit
	var previous_dp := u.current_dp
	# 致死但仍在战位的要塞须先恢复防御，才能按普通解放校验通过；失败则照常破坏。
	u.current_dp = u.max_dp
	if Groups.release(s,host,i,zone,slot): return
	u.current_dp = previous_dp
	preload("res://core/PrintDestruction.gd").confirm(s,event)

static func _move(b: BoardState,u: UnitInstance,slot: int) -> void:
	if b.move_between_zones(u,Enums.ZoneType.ATTACK_ZONE,slot): u.current_dp = u.max_dp

static func _scorpion(s: GameState,event: Dictionary,serial: int,zone: Enums.ZoneType,slot: int) -> void:
	var u: UnitInstance = event.unit
	var p := u.owner_id
	var b := s.boards[p]
	var i := s.stone_index(p,serial)
	if u not in b.attack_slots + b.defense_slots: return
	if i < 0 or not b.allows_unit(s.stones[p][i]) or not b.is_slot_empty(zone,slot):
		preload("res://core/PrintDestruction.gd").confirm(s,event)
		return
	var vehicle := UnitInstance.new(s.stones[p][i],p,slot,zone)
	if not Groups.matches(vehicle,u.card_data) or not b.place_unit(vehicle,zone,slot):
		preload("res://core/PrintDestruction.gd").confirm(s,event)
		return
	var previous_dp := u.current_dp
	u.current_dp = u.max_dp
	if not Groups.attach(s,vehicle,u.card_data,u):
		u.current_dp = previous_dp
		b.remove_unit(zone,slot)
		preload("res://core/PrintDestruction.gd").confirm(s,event)
		return
	s.take_stone(p,i,vehicle)
	s.clear_damage_transfer(u)
	PrintDuel.queue_placement_entry(s,vehicle)
	if not s.deck[p].is_empty(): s.add_stone(p,s.deck[p].pop_front())

static func _discard_options(s: GameState,event: Dictionary,id: String,tag: String,out: Dictionary) -> void:
	for c: CardData in s.hand[event.owner_id]:
		if not tag.is_empty() and tag not in c.subtypes: continue
		if id == "M12-81" and not Magic.is_spell(c): continue
		out["舍弃%s · 无效破坏" % c.card_name] = _pay.bind(s,event,id,c,"discard",null)

static func _pay_options(s: GameState,event: Dictionary,id: String,out: Dictionary) -> void:
	var p: int = event.owner_id
	for zone: String in ["hand","graveyard"]:
		if zone == "graveyard" and not s.can_exile_grave(p): continue
		if id == "M14-12" and zone != "graveyard": continue
		var pile := s.hand[p] if zone == "hand" else s.graveyard[p]
		for c: CardData in pile:
			if id == "SP-128":
				if c.id != id: continue
			elif not Magic.is_spell(c): continue
			if id == "M13-15" and "超能力" not in c.subtypes: continue
			if id == "M14-12" and c.primary_element != Enums.Element.FIRE: continue
			var title := "移出%s的%s · 无效破坏" % ["手牌" if zone == "hand" else "墓地",c.card_name]
			out[title] = _pay.bind(s,event,id,c,zone,null)

static func _pay(s: GameState,event: Dictionary,id: String,c: CardData,zone: String,ally: UnitInstance) -> Dictionary:
	var u: UnitInstance = event.unit
	var p := u.owner_id
	if u not in s.boards[p].attack_slots + s.boards[p].defense_slots: return {}
	var paid := false
	if zone == "discard": paid = s.discard_card(p,c)
	elif zone == "field": paid = s.leave_field(ally,s.removed[p])
	else: paid = s.move_card_to_removed(p,c,zone)
	if not paid:
		if u.is_destroyed() or event.by_effect or event.combat_destroyed:
			preload("res://core/PrintDestruction.gd").confirm(s,event)
		return {}
	u.current_dp = u.max_dp
	match id:
		"P3-X23": s.used["protect:%d:P3-X23" % p] = true
		"M12-81","SP-128":
			if s.draw_card(p): s.draw_card(p)
			if id == "SP-128" and not s.is_game_over and not s.hand[1-p].is_empty():
				s.discard_card(1-p,s.hand[1-p].pick_random())
		"M13-15":
			if s.draw_card(p):
				return {"不发动追加伤害":_done,"对方受到3点火焰伤害":s.apply_damage_to_player.bind(1-p,3,false,p)}
		"M14-12":
			var source: UnitInstance = event.source
			if source and source in s.boards[1-p].face_up_units() and source.allows_effect(p,u.card_data):
				var choices := {"不发动追加伤害":_done}
				for amount in range(1,9):
					choices["对伤害来源造成%d点火焰伤害" % amount] = _retaliate.bind(s,u,source,amount)
				return choices
		"M12-33":
			var more := {"完成移出":_done}
			_pay_options(s,event,id,more)
			if more.size() > 1: return more
	return {}

static func _retaliate(s: GameState,u: UnitInstance,source: UnitInstance,amount: int) -> void:
	if source in s.boards[source.owner_id].face_up_units() and Damage.deal(s,source,amount,u):
		s.leave_field(source,s.graveyard[source.owner_id],u,false,true)

static func _done() -> void:
	pass
