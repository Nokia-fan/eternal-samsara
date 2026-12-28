extends RefCounted

## 503.8、800.3、800.8、903.3。只观察实际伤害，不在预估、零伤或单纯的破坏时触发。
## 突袭共享一次伤害结算。不限对象的「造成战斗伤害时」只登记一次，指定玩家、卡牌的分别看实际承受者。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Look := preload("res://core/M23Look.gd")
const Costs := preload("res://core/HandCost.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const DARK := Enums.Element.DARK

static func prevented(s: GameState,u: UnitInstance,combat: bool) -> void:
	if combat and "M2-55" in R.abilities_of(u) and A.triggers(s,u):
		s.queue_card_event(u.owner_id,u.card_data,_received,{"unit":u,"skill":"M2-55"})

static func on_damage(s: GameState,source: UnitInstance,receiver: Variant,amount: int,
		combat: bool,spent: Dictionary) -> void:
	if not s.print_mode or s.is_game_over or amount <= 0: return
	if receiver is UnitInstance and _active_at_hit(s,receiver):
		var u: UnitInstance = receiver
		for id: String in R.abilities_of(u):
			if id == "M3-51" and not combat: continue
			if id not in ["M3-51","M3-58"]: continue
			# 800.3。防御力不随已受伤害降低。
			s.queue_card_event(u.owner_id,u.card_data,_received,{"unit":u,"power":u.max_dp,"skill":id})
	if not source or not _present_at_hit(s,source): return
	var p := source.owner_id
	var marker := "m23_damage:%d"%source.get_instance_id()
	var first := not spent.has(marker)
	spent[marker] = true
	# 官网点名 M2 旧版「触发」。G2-153 实卡印「自动」，不占触发顺序，
	# 连同复制者按实际取得的印次判定。失去全部效果时两版都不治疗。
	var automatic := source.has_skill("G2-153")
	if automatic and receiver is int and not A.Fantasy.non_keyword_suppressed(s,source):
		A.heal(s,p,amount)
	if _active_at_hit(s,source):
		for key: String in R.abilities_of(source):
			var own := false
			match key:
				"M2-15","M2-57","M3-27","M3-35": own = first and combat
				"M2-19","M3-14","M3-24": own = combat and receiver is int
				"M2-67": own = receiver is int and not automatic
				"M3-115": own = first and not combat
				"M3-62": own = first
			if own:
				s.queue_card_event(p,source.card_data,_dealt,{"unit":source,"amount":amount,"skill":key})
	if not combat: return
	if receiver is UnitInstance:
		if washed_away(s,source,receiver): spent["m23_wash:%d"%receiver.get_instance_id()] = true
	if Costs.muted(s): return
	for member: UnitInstance in A.Members.instances(source):
		for entry: Dictionary in member.attached_enchantments:
			var owner: int = entry.owner_id
			match R.sid(entry.card):
				"M2-76":
					if receiver is not int: continue
				"M3-103":
					if receiver is not int or member != source: continue
				"M3-104":
					if not first or member != source or not R.meets(s,owner,{DARK:3}): continue
				_: continue
			s.queue_card_event(owner,entry.card,_enchanted,{"unit":source,"amount":amount})

static func _received(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	match e.skill:
		"M2-55":
			var allowed := func(t: UnitInstance) -> bool: return not s.blocks_effect_move(t,p,e.card)
			return A.optional(A.units(s,p,e.card,[1-p],"防止战斗伤害 · 移回手牌",A.bounce.bind(s,p,e.card),allowed,A.SPIRIT,true))
		"M3-51":
			var hit := func(side: int) -> void: A.hit(s,side,e.power,e.unit,true)
			return A.optional(A.players(s,p,"自然伤害%d"%e.power,hit))
		"M3-58":
			var protect := func(t: UnitInstance) -> void: t.temporary_opponent_immunity = true
			return A.units(s,p,e.card,[p],"免疫对方卡牌效果",protect,Callable(),A.SPIRIT,true)
	return {}

static func _dealt(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	match e.skill:
		"M3-115":
			if A.face_up(s,e.unit.current_target()):
				return {"真理太阳 · 本回合失去所有效果":preload("res://core/M3Angels.gd").lose.bind(s,e.unit)}
		"M2-15": return A.optional(A.decks(s,p,2,true))
		"M2-19":
			var hit := func(t: UnitInstance) -> void: A.hit(s,t,e.amount,e.unit)
			return A.optional(A.units(s,p,e.card,[1-p,p],"物理伤害%d"%e.amount,hit,Callable(),-1,true))
		"M2-57":
			return Look.optional("检视顶四张 · 蛮牙",s,p,4,func(c: CardData) -> bool: return "蛮牙" in c.subtypes,1,1,"top")
		"M2-67": return {"颅 · 治疗我方玩家%d"%e.amount:A.heal.bind(s,p,e.amount)}
		"M3-14":
			if not s.deck[p].is_empty(): return A.optional({"卡组顶放入法力区":_mana.bind(s,p)})
		"M3-24": return A.optional(_release(s,e.unit))
		"M3-27": return A.optional(A.decks(s,p,3))
		"M3-35": return A.optional(_chick(s,p))
		"M3-62":
			if not s.deck[1-p].is_empty(): return {"神落 · 移出对方卡组顶一张":_godfall.bind(s,p,e.unit)}
	return {}

static func _enchanted(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	match R.sid(e.card):
		"M2-76":
			var smash := func(side: int,item: Dictionary) -> void:
				A.Magic.destroy_target(s,side,item,p,e.card,false,_dragonbone_damage.bind(s,p))
			return A.optional(A.magics(s,p,e.card,[1-p,p],"龙骨枪 · 破坏魔法",smash))
		"M3-103": return A.optional({"灰瞳凭依 · 治疗我方玩家%d"%e.amount:s.heal_by_magic.bind(p,e.amount)})
		"M3-104":
			if not s.hand[1-p].is_empty() and not s.player_immune_to(1-p,p):
				return A.optional({"古尔达雷 · 随机移出对方手牌":_random_banish.bind(s,p)})
	return {}

static func _dragonbone_damage(s: GameState,p: int) -> void:
	if not s.player_immune_to(1-p,p): A.hit(s,1-p,3)

## 808.1。由手牌持有者的对方在背面中点选。仅置乱位置映射，保留实际手牌顺序。
static func _random_banish(s: GameState,p: int) -> Dictionary:
	var q := 1-p
	if s.hand[q].is_empty() or s.player_immune_to(q,p): return {}
	var hand := s.hand[q].duplicate()
	var backs := range(hand.size())
	backs.shuffle()
	var choices := {}
	for n in backs.size():
		choices["选一张背面 · 第%d张"%(n+1)] = _back.bind(s,p,hand,backs[n])
	return A.once(choices)

static func _back(s: GameState,p: int,hand: Array,i: int) -> void:
	var q := 1-p
	if hand != s.hand[q] or s.player_immune_to(q,p): return
	s.move_card_to_removed(q,s.hand[q][i],"hand",i)

static func _mana(s: GameState,p: int) -> void:
	if not s.deck[p].is_empty(): s.add_stone(p,s.deck[p].pop_front(),false,false,"deck")

static func _godfall(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	if s.deck[1-p].is_empty(): return {}
	var top: CardData = s.deck[1-p][0]
	if not s.move_card_to_removed(1-p,top,"deck",0) or not A.spirit(top): return {}
	var hit := func(t: UnitInstance) -> void: A.hit(s,t,7,u)
	return A.optional(A.units(s,p,u.card_data,[1-p,p],"神落 · 黑暗伤害7",hit,Callable(),A.SPIRIT,true))

static func _chick(s: GameState,p: int) -> Dictionary:
	var token := CardData.new("TOKEN-BATTLE-CHICK","战斗叽指示物",A.SPIRIT,Enums.Element.WIND,0,4,1)
	token.subtypes.assign(["机械"])
	return PrintDuel.placement_options(s,p,token,[token])

static func _release(s: GameState,u: UnitInstance,again: bool = false) -> Dictionary:
	if not A.face_up(s,u): return {}
	var p := u.owner_id
	var choices := {}
	for i in u.mounted_spirits.size():
		var rider := A.Groups.passenger(u,i)
		if s.blocks_effect_move(rider,p,u.card_data) or not rider.allows_effect(p,u.card_data,false,"trigger"): continue
		if s.boards[p].forbids_unit(rider.card_data): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var label := "解放乘员%d · %s · %s%d"%[i+1,rider.card_data.card_name,"攻" if zone == ATK else "防",slot+1]
				choices[label] = _free.bind(s,u,rider,i,zone,slot)
	if not choices.is_empty() and again: choices["结束解放"] = A.skip
	return A.once(choices)

static func _free(s: GameState,u: UnitInstance,rider: UnitInstance,i: int,zone: Enums.ZoneType,slot: int) -> Dictionary:
	if not A.face_up(s,u) or i >= u.mounted_spirits.size() or A.Groups.passenger(u,i) != rider: return {}
	if not rider.allows_effect(u.owner_id,u.card_data,false,"trigger") or not A.Groups.release(s,u,i,zone,slot): return {}
	return _release(s,u,true)

## 已满足 801.1 的受伤者，移出后也算曾被战斗破坏。余下可承伤量大于零的只移出。
static func washed_away(s: GameState,u: UnitInstance,target: UnitInstance) -> bool:
	if not u or u.card_data.card_type != A.VEHICLE or "黑潮" not in u.card_data.subtypes: return false
	var b := s.boards[u.owner_id]
	for source: UnitInstance in b.attack_slots + b.defense_slots:
		if not source or R.sid(source.card_data) != "M3-28" or not _active_at_hit(s,source): continue
		if not target.allows_effect(u.owner_id,source.card_data,false,"trigger"): continue
		if _present_at_hit(s,target): return true
	return false

static func remove_hit(s: GameState,u: UnitInstance,hit: DamageResolver.Hit) -> UnitInstance:
	if not hit.target is UnitInstance: return null
	var target: UnitInstance = hit.target
	if not hit.spent.has("m23_wash:%d"%target.get_instance_id()) or not _present_at_hit(s,target): return null
	var board := s.boards[target.owner_id]
	if target in board.attack_slots + board.defense_slots:
		if s.leave_field(target,s.removed[target.owner_id],u,false,false,u.owner_id,target.is_destroyed()): return target
	elif A.Members.leave(s,target,s.removed[target.owner_id],u,target.is_destroyed()): return target
	return null

## 801.4。互相击破时仍核对破坏者当时的效果，不因先清理了它的格位漏掉触发。
static func destroyed(s: GameState,victim: UnitInstance,source: UnitInstance) -> void:
	if "M2-05" not in R.abilities_of(source) or not A.spirit(victim.card_data): return
	if source.face_down or preload("res://core/FantasyEvents.gd").triggers_blocked(s,source): return
	s.queue_card_event(source.owner_id,source.card_data,_destroyed)

static func _destroyed(s: GameState,e: Dictionary) -> Dictionary:
	return A.decks(s,e.owner_id,2)


## 801.4。通常的 face_up_units() 仅列存活者，这里还包括已经受致命伤、尚未移出的在场牌。
static func _present_at_hit(s: GameState,u: UnitInstance) -> bool:
	if not u or u.face_down: return false
	var b := s.boards[u.owner_id]
	for host: UnitInstance in b.attack_slots + b.defense_slots:
		if host and (host == u or u in host.mounted_units.values()): return true
	return false

static func _active_at_hit(s: GameState,u: UnitInstance) -> bool:
	return _present_at_hit(s,u) and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,u)


## 503.6、812–813。先锁定实际参加战斗的双方，再登记「发生战斗时」的事件。
## 直接攻击仍进入发生战斗步骤。有「和此卡发生战斗的战魂」要求时才另核被攻击卡。
static func begin(s: GameState,attacker: UnitInstance,defender: UnitInstance) -> bool:
	var before := s.pending_leave_triggers.size()
	for u: UnitInstance in [attacker,defender]:
		if not u or not A.triggers(s,u): continue
		for skill: String in R.abilities_of(u):
			match skill:
				"M2-30":
					if not s.graveyard[u.owner_id].is_empty(): s.queue_card_event(u.owner_id,u.card_data,_fought,{"skill":skill})
				"M2-31":
					if not s.deck[u.owner_id].is_empty(): s.queue_card_event(u.owner_id,u.card_data,_fought,{"skill":skill})
	return s.pending_leave_triggers.size() > before

static func _fought(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if e.skill == "M2-30": return A.optional(A.grave_banish(s,p,[p]))
	var red := func(c: CardData) -> bool: return "嫣红" in c.subtypes
	return Look.optional("展示顶三张 · 选择嫣红",s,p,3,red,1,1,"banish","hand",true)

static func suppresses(s: GameState,u: UnitInstance,target: UnitInstance) -> bool:
	if "M2-56" not in R.abilities_of(u) or not A.triggers(s,u): return false
	return target.allows_effect(u.owner_id,u.card_data,false,"trigger") and A.affects(s,u.owner_id,u.card_data,target,A.SPIRIT,true)


## 碧眼凭依只让与组群交战的战魂失去战斗修正，不影响其效果和指示物本身。
static func strips_stats(s: GameState,host: UnitInstance,opponent: UnitInstance) -> bool:
	if not s.print_mode or not host or host.face_down or not opponent or opponent.face_down: return false
	if not A.spirit(opponent.card_data) or Costs.muted(s): return false
	for member: UnitInstance in A.Members.instances(host):
		for entry: Dictionary in member.attached_enchantments:
			if R.sid(entry.card) == "M2-103" and A.affects(s,entry.owner_id,entry.card,opponent): return true
	return false
