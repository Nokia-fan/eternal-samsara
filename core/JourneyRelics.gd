extends RefCounted

const R := preload("res://core/EarlyRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Counters := preload("res://core/FieldCounters.gd")
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const Damage := preload("res://core/DamageResolver.gd")
const ATTACHED := ["P2-82","P2-91","P2-93"]
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func attached(s: GameState,p: int,c: CardData,item: Dictionary) -> Dictionary:
	var out := {}
	match c.id:
		"P2-82":
			for target: UnitInstance in R.field_units(s,p,c,[p]):
				if "二郎神" in target.card_data.card_name:
					out["移出组群魔法 · "+R.label(p,target)] = _trident.bind(s,p,c,item,target)
		"P2-91":
			for side: int in [1-p,p]:
				for target: UnitInstance in s.boards[side].face_up_units():
					if not R.target(s,p,c,target,true): continue
					var zone := Enums.ZoneType.DEFENSE_ZONE if target.current_zone == Enums.ZoneType.ATTACK_ZONE else Enums.ZoneType.ATTACK_ZONE
					for i in 3:
						if s.boards[side].is_slot_empty(zone,i):
							var label := "移动 · %s · %s%d" % [R.label(p,target),"攻击区" if zone == Enums.ZoneType.ATTACK_ZONE else "防守区",i+1]
							out[label] = _ring.bind(s,p,c,item,target,zone,i)
		"P2-93":
			for side: int in [1-p,p]:
				if not s.player_immune_to(side,p):
					out["2点物理伤害 · %s玩家" % ("我方" if side == p else "对方")] = _brick.bind(s,p,c,item,side)
			for target: UnitInstance in R.field_units(s,p,c,[1-p,p]):
				out["2点物理伤害 · "+R.label(p,target)] = _brick.bind(s,p,c,item,target)
	return R.activated(s,p,c,null,item,out)

static func _trident(s: GameState,p: int,c: CardData,item: Dictionary,target: UnitInstance) -> void:
	target = target.current_target()
	if not Magic.present(s,p,item) or not R.target(s,p,c,target) or target.owner_id != p: return
	var base := preload("res://core/EarlyAuras.gd").base_of(s,item.host)
	for side in 2:
		for entry: Dictionary in Magic.entries(s,side,false):
			var host: UnitInstance = entry.host if entry.zone == "enchant" else s.boards[side].shield_targets.get(entry.index)
			if host and preload("res://core/EarlyAuras.gd").base_of(s,host) == base:
				if not Magic.banish(s,side,entry): return
	R.buff(s,target,3,3)

static func _ring(s: GameState,p: int,c: CardData,item: Dictionary,target: UnitInstance,zone: Enums.ZoneType,i: int) -> void:
	target = target.current_target()
	if not Magic.present(s,p,item) or not R.target(s,p,c,target,true): return
	if s.move_unit(target,zone,i): target.temporary_move_prohibition = true

static func _brick(s: GameState,p: int,c: CardData,item: Dictionary,target: Variant) -> void:
	if target is UnitInstance:
		target = target.current_target()
		if not R.target(s,p,c,target): return
	elif s.player_immune_to(target,p): return
	if Magic.banish(s,p,item): _damage(s,p,target,2,true,true)

static func _damage(s: GameState,p: int,target: Variant,amount: int,unpreventable: bool = false,brick_hit: bool = false) -> void:
	var hit := Damage.hit(s,target,amount,null,false,true,unpreventable,{},true,false,{},p)
	Damage.apply_hit(s,target,hit,null,false,p,_damage_done.bind(s,p,target,hit,brick_hit))

static func _damage_done(destroyed: bool,s: GameState,p: int,target: Variant,hit: Damage.Hit,brick_hit: bool) -> void:
	if brick_hit and hit.applied > 0: s.used[prevention_key(hit.target)] = true
	if destroyed and target is UnitInstance: Units.leave(s,target,s.graveyard[target.owner_id],null,true,false,p)

static func furnace(s: GameState,p: int,c: CardData,slot: int) -> Dictionary:
	var out := {}
	if _counters(s,p,c,Callable()).size() < 2: return out
	for target: UnitInstance in R.field_units(s,p,c,[1-p]):
		out["移出两个指示物 · 5点火焰伤害 · "+R.label(p,target)] = _first.bind(s,p,c,_bolt.bind(s,p,c,target))
	return R.activated(s,p,c,null,{"zone":"magic","index":slot,"generation":s.boards[p].magic_generation[slot],"card":c},out)

static func bracelet(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.has_priority(p) or c not in s.graveyard[p] or not s.can_move_grave(p,c,"hand",p): return {}
	if _counters(s,p,c,Callable()).size() < 2: return {}
	return {"移除两个指示物 · 回收"+c.card_name:R.instant(_first.bind(s,p,c,_recover.bind(s,p,c)))}

static func _recover(s: GameState,p: int,c: CardData) -> void:
	if c in s.graveyard[p] and s.can_move_grave(p,c,"hand",p): Actions.recover(s,p,c)

static func _bolt(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	target = target.current_target()
	if R.target(s,p,c,target) and target.owner_id != p: _damage(s,p,target,5)

static func _counters(s: GameState,p: int,c: CardData,callback: Callable) -> Dictionary:
	return Counters.options(s,p,c,[p],"选择指示物",callback if callback.is_valid() else func(_entry: Dictionary,_mark: Dictionary) -> void: pass)

static func _first(s: GameState,p: int,c: CardData,after: Callable) -> Dictionary:
	return _counters(s,p,c,_second.bind(s,p,c,after))

static func _second(entry: Dictionary,mark: Dictionary,s: GameState,p: int,c: CardData,after: Callable) -> Dictionary:
	var out := _counters(s,p,c,_spend.bind(s,p,c,after,entry,mark))
	for label: String in out.keys():
		var args: Array = (out[label] as Callable).get_bound_arguments()
		if args[0] == entry and args[1] == mark: out.erase(label)
	return out

static func _spend(other: Dictionary,second: Dictionary,s: GameState,p: int,c: CardData,after: Callable,entry: Dictionary,mark: Dictionary) -> Dictionary:
	if Counters.locate(s,p,c,entry,mark).is_empty() or Counters.locate(s,p,c,other,second).is_empty(): return {}
	if not Counters.remove(s,p,c,entry,mark) or not Counters.remove(s,p,c,other,second): return {}
	return PrintDuel.resolve(after)

static func bread(s: GameState,p: int,c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	if not Units.all_units(s.boards[p]).any(func(u: UnitInstance) -> bool: return "白骨精" in u.card_data.card_name): return {}
	var out := {}
	var q := 1-p
	for i in s.stones[q].size():
		var stone: CardData = s.stones[q][i]
		var serial := s.stone_id(q,i)
		if not _bread_stone(s,p,stone,serial): continue
		out["移出法力石%d · %s" % [i+1,stone.card_name]] = _bread_cast.bind(s,p,c,stone,serial)
	return out

static func _bread_stone(s: GameState,p: int,stone: CardData,serial: int) -> bool:
	var q := 1-p
	var i := s.stone_index(q,serial)
	return i >= 0 and s.stones[q][i] == stone and stone.total_cost <= 5 and s.can_target_stone(q,serial,p) and preload("res://core/M23Field.gd").stone_can_move(s,p,q,serial)

static func _bread_cast(s: GameState,p: int,c: CardData,stone: CardData,serial: int) -> void:
	if not PrintDuel.Spells.legal(s,p,c): return
	s.consume_play_source(p,c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	var q := 1-p
	if _bread_stone(s,p,stone,serial) and s.move_stone_out(q,s.stone_index(q,serial),"removed"):
		s.add_stone(q,c,false,false,"hand",p)
	else:
		s.send_spell_to_grave(p,c)


static func prevention_key(target: Variant) -> String:
	return "p2_brick_player:%d" % target if target is int else "p2_brick_unit:%d" % target.get_instance_id()

static func slot(s: GameState,p: int,c: CardData,index: int) -> Dictionary:
	var host: UnitInstance = s.boards[p].shield_targets.get(index)
	if not host or not R.magic_active(s,c): return {}
	var item := {"zone":"magic","index":index,"generation":s.boards[p].magic_generation[index],"card":c,"host":host}
	return attached(s,p,c,item)

static func monkey(s: GameState,p: int,c: CardData) -> Dictionary:
	if s.mana_count(p,Enums.Element.FIRE) < 3: return {}
	var out := {}
	for i in s.hand[p].size():
		var card: CardData = s.hand[p][i]
		if card.card_type != SPIRIT or card.total_cost > s.stones[p].size(): continue
		if not ("兽人" in card.subtypes or "五百年前" in card.subtypes): continue
		var choices := PrintDuel.placement_options(s,p,card,s.hand[p],false,s.draw_batch.bind(p,1),i)
		for name: String in choices:
			out["手牌%d · %s" % [i+1,name]] = _monkey_place.bind(s,c,choices[name])
	return Actions.optional(out)

static func _monkey_place(s: GameState,c: CardData,place: Callable) -> Dictionary:
	if s.pending_leave_triggers.is_empty() or s.pending_leave_triggers[0].card != c: return {}
	s.pending_leave_triggers.pop_front()
	return PrintDuel.resolve(place)

static func end_turn(s: GameState) -> void:
	for p: int in [s.active_player_id,1-s.active_player_id]:
		var tower := CardDatabase.get_card("P2-88")
		if tower in s.graveyard[p] or Magic.entries(s,p,false).any(func(e: Dictionary) -> bool: return e.card == tower):
			s.queue_card_event(p,tower,_tower_options,{"effect_kind":"rule"})

static func _tower_options(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var lix := CardDatabase.get_card("P2-49")
	var tower: CardData = e.card
	if lix not in s.graveyard[p] or not s.can_move_grave(p,lix,"hand",p): return {}
	var out := {}
	if tower in s.graveyard[p] and s.can_move_grave(p,tower,"hand",p):
		out["李靖、宝塔回手 · 墓地"] = _tower_recover.bind(s,p,lix,tower,{})
	for item: Dictionary in Magic.entries(s,p,false):
		if item.card == tower and Magic.can_move(s,p,item,p):
			out["李靖、宝塔回手 · "+item.label] = _tower_recover.bind(s,p,lix,tower,item)
	return Actions.optional(out)

static func _tower_recover(s: GameState,p: int,lix: CardData,tower: CardData,item: Dictionary) -> void:
	if lix not in s.graveyard[p] or not s.can_move_grave(p,lix,"hand",p): return
	var count := s.hand[p].count(lix)
	Actions.recover(s,p,lix)
	if s.hand[p].count(lix) <= count: return
	if not item.is_empty(): Magic.return_to_hand(s,p,item,p,tower)
	elif tower in s.graveyard[p] and s.can_move_grave(p,tower,"hand",p): Actions.recover(s,p,tower)

static func combat_hit(s: GameState,source: UnitInstance,target: UnitInstance) -> void:
	if not source or s.is_game_over: return
	var p := source.owner_id
	for item: Dictionary in Magic.entries(s,p,false):
		if item.card.id != "P2-90" or not R.magic_active(s,item.card): continue
		var host: UnitInstance = item.host if item.zone == "enchant" else s.boards[p].shield_targets.get(item.index)
		if host != source: continue
		s.queue_card_event(p,item.card,_spear_choices,{"target":target,"effect_kind":"trigger"})

static func _spear_choices(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var target: UnitInstance = e.target.current_target()
	if not R.target(s,p,e.card,target,false,false): return {}
	return Actions.optional({"破坏 · "+R.label(p,target):_spear_destroy.bind(s,p,e.card,target)})

static func _spear_destroy(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	if not R.target(s,p,c,target,false,false) or s.deck[p].is_empty(): return
	Units.leave(s,target,s.graveyard[target.owner_id],null,true,false,p,false,true,_spear_discard.bind(s,p))

static func _spear_discard(s: GameState,p: int) -> void:
	if s.deck[p].is_empty(): return
	var top: CardData = s.deck[p][0]
	if s.discard_card(p,top,"deck",0): _damage(s,p,1-p,top.total_cost)
