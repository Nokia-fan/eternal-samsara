extends RefCounted
## 群友三国 DIY。选项构造不改变手牌、卡组或对局状态。
const SCHOLAR := "SP-162"
const WARLORD := "SP-163"
const A := preload("res://core/M23Actions.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const R := preload("res://core/M23Effects.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const Shift := preload("res://core/PrintShift.gd")
const Rule := preload("res://core/StoneRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const Events := preload("res://core/FantasyEvents.gd")
const Silo := preload("res://core/G2Silo.gd")
const FIRE := Enums.Element.FIRE

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	if not s.print_mode or not A.active(s,u) or not s.has_priority(u.owner_id): return options
	var p := u.owner_id
	if u.has_skill(SCHOLAR):
		var search := {"起动1 · 检视卡组顶十张":_search.bind(s,p)}
		if not s.deck[p].is_empty() and not s.deck_immune_to_activation(p):
			options.merge(Act.wrap(s,p,_use_key(u,"search"),search,1,A.active.bind(s,u),Callable(),u))
		if _can_replace(s,u):
			for c: CardData in s.hand[p]:
				if not _replacement(s,u,c): continue
				var action := _replace.bind(s,u,c,s.current_turn)
				options["规则 · 火2无2 · 与%s替换 [%s]" % [c.card_name,c.id]] = Rule.Command.new(action).as_callable()
	if u.has_skill(WARLORD) and not _models(s,u).is_empty():
		var copy := {"起动1 · 展示手牌或墓地的火属性三国战魂":_choose_model.bind(s,u)}
		options.merge(Act.wrap(s,p,_use_key(u,"copy"),copy,1,A.active.bind(s,u),Callable(),u))
	return options

static func _use_key(u: UnitInstance, effect: String) -> String:
	return "diy_cao:%s:%d" % [effect,u.get_instance_id()]

static func _can_replace(s: GameState, u: UnitInstance) -> bool:
	var p := u.owner_id
	return (s.has_priority(p) and A.active(s,u) and u.has_skill(SCHOLAR)
		and R.meets(s,p,{FIRE:2,Enums.Element.NEUTRAL:2})
		and int(s.used.get("diy_cao:swap:%d" % p,0)) < 2)

static func _replacement(s: GameState, u: UnitInstance, c: CardData) -> bool:
	var p := u.owner_id
	return (A.spirit(c,"三国") and c.defense_power > 0 and c in s.hand[p]
		and not s.boards[p].forbids_unit(c) and s.can_enter_from(p,c,"hand")
		and Shift._legal_pair(s,p,c,u,u.card_data.card_name))

static func _replace(s: GameState, u: UnitInstance, c: CardData, turn: int) -> Dictionary:
	if s.current_turn != turn or not _can_replace(s,u) or not _replacement(s,u,c): return {}
	var p := u.owner_id
	var result := Shift.replace_unit(s,p,c,u,"hand",false)
	if u.current_target() != u:
		var key := "diy_cao:swap:%d" % p
		s.used[key] = int(s.used.get(key,0)) + 1
		s.rule_action_resolved(p)
	return result

static func _search(s: GameState, p: int) -> Dictionary:
	if s.deck_immune_to_activation(p): return {}
	return _search_choices(s,p,s.deck[p].slice(0,10),2)

static func _search_choices(s: GameState, p: int, seen: Array, remaining: int) -> Dictionary:
	if s.deck[p].slice(0,seen.size()) != seen: return {}
	var options := {}
	if remaining > 0:
		for i in seen.size():
			var c: CardData = seen[i]
			if not A.spirit(c) or not ["曹","夏侯","虎"].any(func(text: String) -> bool: return text in c.card_name): continue
			options["第%d张 · 展示并加入手牌：%s [%s]" % [i+1,c.card_name,c.id]] = _search_pick.bind(s,p,seen,i,remaining)
	if options.is_empty():
		s.deck[p].shuffle()
		return {}
	options["完成选择 · 洗牌"] = _finish_search.bind(s,p,seen)
	return A.once(options)

static func _search_pick(s: GameState, p: int, seen: Array, i: int, remaining: int) -> Dictionary:
	if s.deck[p].slice(0,seen.size()) != seen: return {}
	var c: CardData = s.deck[p].pop_at(i)
	seen.remove_at(i)
	s.hand[p].append(c)
	A.revealed(s,p,c)
	return _search_choices(s,p,seen,remaining-1)

static func _finish_search(s: GameState, p: int, seen: Array) -> void:
	if s.deck[p].slice(0,seen.size()) == seen: s.deck[p].shuffle()

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not s.print_mode or not A.triggers(s,u) or not u.has_skill(SCHOLAR): return {}
	var p := u.owner_id
	if not R.meets(s,p,{FIRE:1}): return {}
	if not s.deck[p].any(func(c: CardData) -> bool: return _can_enchant(s,u,c)): return {}
	return A.once(A.optional({"火1 · 检视卡组并选择结界":_choose_enchant.bind(s,u)}))

static func _can_enchant(s: GameState, u: UnitInstance, c: CardData) -> bool:
	var p := u.owner_id
	return (A.spell(c,"结界") and s.can_enter_from(p,c,"deck") and Enchants.fits(s,p,c,u)
		and (not c.is_sanctuary or s.boards[p].sanctuary_available()))

static func _choose_enchant(s: GameState, u: UnitInstance) -> Dictionary:
	if not A.face_up(s,u) or s.mana_count(u.owner_id,FIRE) < 1: return {}
	var p := u.owner_id
	var options := {}
	for c: CardData in s.deck[p]:
		if not _can_enchant(s,u,c): continue
		options["结界 · %s [%s]" % [c.card_name,c.id]] = _attach_enchant.bind(s,u,c)
	if options.is_empty():
		s.deck[p].shuffle()
	else:
		options["不选择 · 洗牌"] = func() -> void: s.deck[p].shuffle()
	return A.once(options)

static func _attach_enchant(s: GameState, source: UnitInstance, c: CardData) -> void:
	var u := source.current_target()
	var p := u.owner_id
	if c in s.deck[p] and _can_enchant(s,u,c):
		s.deck[p].erase(c)
		Enchants.attach(s,p,c,u)
	s.deck[p].shuffle()

static func _models(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	var p := u.owner_id
	for pile: Array in [s.hand[p], s.graveyard[p]]:
		var label := "手牌" if is_same(pile,s.hand[p]) else "墓地"
		if label == "墓地" and R.grave_muted(s): continue
		for c: CardData in pile:
			if not A.spirit(c,"三国") or c.primary_element != FIRE or not _new_effect(u,c): continue
			options["展示%s · %s [%s]" % [label,c.card_name,c.id]] = _copy.bind(s,u,pile,c)
	return options

static func _new_effect(u: UnitInstance, c: CardData) -> bool:
	var key := R.effect_key(c)
	if R.effect_key(u.card_data) == key: return false
	return not u.acquired_effects.any(func(model: CardData) -> bool: return R.effect_key(model) == key)

static func _choose_model(s: GameState, source: UnitInstance) -> Dictionary:
	var u := source.current_target()
	return A.once(_models(s,u)) if A.face_up(s,u) else {}

static func _copy(s: GameState, source: UnitInstance, pile: Array, c: CardData) -> void:
	var u := source.current_target()
	if not A.face_up(s,u) or c not in pile or not _new_effect(u,c): return
	if is_same(pile,s.graveyard[u.owner_id]) and R.grave_muted(s): return
	A.revealed(s,u.owner_id,c)
	u.acquired_effects.append(c)
	s.refresh_print_effects()

## 登记实际承受的战斗伤害，曹操随后破坏也保留此触发。
static func received(s: GameState, u: UnitInstance, amount: int, combat: bool) -> void:
	if not s.print_mode or amount <= 0 or u.face_down or Events.triggers_blocked(s,u): return
	if u.has_skill(WARLORD) and u.has_skill("P1-04") and not u.is_destroyed():
		u.temporary_opponent_immunity = true
		PrintDuel._more_attacks(s,u,true)
	if not combat or not u.has_skill(WARLORD): return
	s.pending_leave_triggers.append({
		"kind":"diy_cao_reflect", "owner_id":u.owner_id, "card":u.card_data,
		"unit":u, "amount":amount, "in_battle":true,
	})

static func reflect_options(s: GameState, event: Dictionary) -> Dictionary:
	var amount: int = event.amount
	return A.once(A.optional({"对方玩家与其所有战魂各受到%d点伤害" % amount:_reflect.bind(s,event)}))

static func _reflect(s: GameState, event: Dictionary) -> void:
	var p: int = event.owner_id
	var enemy := 1-p
	var source: UnitInstance = event.unit
	var hit: int = event.amount
	# 同一效果涵盖玩家和所有对方战魂。记录目标后，再处理破坏。
	var player_hit: DamageResolver.Hit
	if DamageResolver.player_target(s,enemy,source):
		player_hit = DamageResolver.hit(s,enemy,hit,source,false,true)
	var defeated: Array[UnitInstance] = []
	for target: UnitInstance in A.Members.all_units(s.boards[enemy]):
		if not A.affects(s,p,event.card,target,A.SPIRIT,true): continue
		if DamageResolver.deal(s,target,hit,source): defeated.append(target)
	for target: UnitInstance in defeated:
		A.Members.leave(s,target,s.graveyard[enemy],source,true)
	if player_hit:
		DamageResolver.apply_hit(s,enemy,player_hit,source)

static func save_options(s: GameState, event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.unit
	var options := {}
	if not _can_save(s,u): return options
	var p := u.owner_id
	for target: UnitInstance in A.Members.all_units(s.boards[p]):
		if target == u or target.face_down or target.is_destroyed() or "三国" not in target.card_data.subtypes: continue
		if not target.allows_effect(p,u.card_data,false,"automatic"): continue
		options["曹操 · 破坏%s代替，抽一张" % A.place_label(p,target,s)] = _save_unit.bind(s,event,target)
	for item: Dictionary in Magic.entries(s,p,true,u.card_data):
		if "三国" not in item.card.subtypes or not A.magic_valid(s,p,u.card_data,p,item): continue
		options["曹操 · 破坏%s代替，抽一张" % item.label] = _save_magic.bind(s,event,item)
	# 致死后仍在战区的曹操不在存活列表中，所属结界仍可代为破坏。
	if u.is_destroyed():
		for entry: Dictionary in u.attached_enchantments:
			var c: CardData = entry.card
			if entry.owner_id != p or not A.spell(c,"三国") or Silo.attachment_protected(s,entry): continue
			var item := {"zone":"enchant","host":u,"attachment":entry,"card":c}
			options["曹操 · 破坏自身结界 %s · %d 代替，抽一张" % [c.card_name,entry.serial]] = _save_magic.bind(s,event,item)
	return options

static func _can_save(s: GameState, u: UnitInstance) -> bool:
	return (s.print_mode and u and u.card_data and not u.face_down and u.max_dp > 0
		and u in s.boards[u.owner_id].attack_slots + s.boards[u.owner_id].defense_slots
		and u.has_skill(WARLORD) and not Fantasy.non_keyword_suppressed(s,u)
		and int(s.used.get("diy_cao:save:%d" % u.owner_id,0)) < 2)

static func _save_unit(s: GameState, event: Dictionary, original: UnitInstance) -> void:
	var u: UnitInstance = event.unit
	var target := original.current_target()
	var p := u.owner_id
	if _can_save(s,u) and target != u and target.owner_id == p and A.face_up(s,target) 		and "三国" in target.card_data.subtypes and target.allows_effect(p,u.card_data,false,"automatic"):
		if A.Members.leave(s,target,s.graveyard[p],u,true,false,p,false,false):
			_save(s,u)
			return
	preload("res://core/PrintDestruction.gd").confirm(s,event)

static func _save_magic(s: GameState, event: Dictionary, item: Dictionary) -> void:
	var u: UnitInstance = event.unit
	var p := u.owner_id
	if _can_save(s,u):
		# 恢复防御后再摘除结界，避免减去结界修正时误结算原破坏。
		var previous_dp := u.current_dp
		u.current_dp = u.max_dp
		if A.magic_valid(s,p,u.card_data,p,item) and Magic.destroy(s,p,item,false,p,false):
			_save(s,u)
			return
		u.current_dp = previous_dp
	preload("res://core/PrintDestruction.gd").confirm(s,event)

static func _save(s: GameState, u: UnitInstance) -> void:
	var key := "diy_cao:save:%d" % u.owner_id
	s.used[key] = int(s.used.get(key,0)) + 1
	u.current_dp = u.max_dp
	s.draw_card(u.owner_id)
