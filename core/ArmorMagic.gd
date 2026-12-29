extends RefCounted

const ID := "ST2-30"
const TRAIT := "魔装"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const Field := preload("res://core/M23Field.gd")
const Batches := preload("res://core/M23Batches.gd")
const Activation := preload("res://core/ActivatedEffect.gd")
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice

static func identity(u: UnitInstance) -> int:
	return int(u.get_meta("armor_magic_identity",u.get_instance_id()))

static func arm_identity(arm: Dictionary) -> int:
	if arm.has("armor_magic_identity"): return int(arm.armor_magic_identity)
	if not arm.has("identity"): arm.identity = RefCounted.new()
	return arm.identity.get_instance_id()

static func options(s: GameState,host: UnitInstance) -> Dictionary:
	var out := {}
	var members := Units.instances(host)
	for i in members.size():
		var member: UnitInstance = members[i]
		var group_label := "" if i == 0 else "乘员%d · " % i
		if member.card_data.id == ID:
			out.merge(_options_for(s,member,member.card_data,{},group_label+"铠魔 · "))
		for slot in member.attached_arms.size():
			var arm: Dictionary = member.attached_arms[slot]
			if arm.card.id == ID:
				out.merge(_options_for(s,member,arm.card,arm,group_label+"铠魔武装%d · " % (slot+1)))
	return out

static func _options_for(s: GameState,u: UnitInstance,c: CardData,arm: Dictionary,prefix: String) -> Dictionary:
	var p := u.owner_id
	var ready := _present.bind(s,u,c,arm)
	if not ready.call(): return {}
	var source_id := identity(u) if arm.is_empty() else arm_identity(arm)
	var key := "armor_magic:%d:" % source_id
	var actions := {}
	if not _summon_hand(s,p,4,false).is_empty():
		var first := {prefix+"放置四费以下魔装战魂":_summon_hand.bind(s,p,4,true)}
		actions.merge(EffectChain.ActivatedModel.wrap(s,p,key+"hand",first,2,ready,Callable(),u))
	var pool := _returnable(s,p,c)
	if pool.size() >= 3 and not _select_source(s,p,c,pool).is_empty():
		var select := Batches.pick.bind(pool,3,_after_field_selection.bind(s,p,c))
		var second := {prefix+"选择三张魔装回手，再放置战魂":EffectChain.preselect(select)}
		actions.merge(EffectChain.ActivatedModel.wrap(s,p,key+"return",second,1,ready,Callable(),u))
	if not arm.is_empty():
		for command: Callable in actions.values():
			var activation := command.get_object() as EffectChain.ActivatedModel
			activation.arm_source = c
	return actions

static func _present(s: GameState,u: UnitInstance,c: CardData,arm: Dictionary) -> bool:
	if arm.is_empty():
		return Units.active(s,u) and u.card_data == c and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u)
	if not Actions.face_up(s,u): return false
	for item: Dictionary in u.attached_arms:
		if is_same(item,arm): return true
	return false

static func _spirit(c: CardData,limit: int = -1) -> bool:
	return c.card_type == SPIRIT and TRAIT in c.subtypes and (limit < 0 or (not c.variable_cost and c.total_cost <= limit))

static func _summon_hand(s: GameState,p: int,limit: int,damage_on_placement: bool) -> Dictionary:
	var damage := _damage.bind(s,p) if damage_on_placement else Callable()
	return Actions.once(Actions.place_from(s,p,[s.hand[p]],_spirit.bind(limit),damage))

static func _damage(s: GameState,p: int) -> void:
	s.apply_damage_to_player(p,1,false,p)

static func _can_open_slot(board: BoardState,selected: Array) -> bool:
	if null in board.attack_slots or null in board.defense_slots: return true
	return selected.any(func(e: Dictionary) -> bool: return e.kind == "unit" and e.unit in board.face_up_units())

static func _returnable(s: GameState,p: int,c: CardData) -> Array[Dictionary]:
	return Field.entries(s,p,c,[p]).filter(func(e: Dictionary) -> bool: return _valid_return(s,p,c,e))

static func _valid_return(s: GameState,p: int,c: CardData,e: Dictionary) -> bool:
	# 404.2。法力石已失去当前特征，印刷魔装不算公开对象。
	if e.kind == "stone": return false
	var card: CardData = e.unit.current_target().card_data if e.kind == "unit" else e.card
	return TRAIT in card.subtypes and Field._target(s,p,c,e,"field",-1,true,false)

static func _after_field_selection(chosen: Array,s: GameState,p: int,c: CardData) -> Callable:
	return EffectChain.preselect(_select_source.bind(s,p,c,chosen))

static func _select_source(s: GameState,p: int,c: CardData,chosen: Array) -> Dictionary:
	var out := {}
	var board := s.boards[p]
	if not _can_open_slot(board,chosen): return out
	var into_hand: Array = s.hand[p].duplicate()
	for e: Dictionary in chosen:
		if _owner(e) == p and not e.card.is_extra_deck: into_hand.append(e.card)
		if e.kind == "unit":
			for arm: Dictionary in e.unit.attached_arms:
				if arm.get("owner_id",p) == p and not arm.card.is_extra_deck: into_hand.append(arm.card)
	if into_hand.any(func(card: CardData) -> bool: return _spirit(card) and board.allows_unit(card)):
		out["从手牌放置 · 结算时选牌"] = _resolve_return.bind(s,p,c,chosen,null)
	for i in s.graveyard[p].size():
		var candidate: CardData = s.graveyard[p][i]
		if not _spirit(candidate) or not board.allows_unit(candidate) or not s.can_move_grave(p,candidate,"field",p): continue
		var target := GraveChoice.new()
		target.owner = p
		target.index = i
		target.card = candidate
		var declaration := Activation.Declaration.new()
		declaration.validate = target.present.bind(s)
		declaration.prepare = target.declare.bind(s)
		declaration.action = _resolve_return.bind(s,p,c,chosen,target)
		out["从墓地%d放置 · %s" % [i+1,candidate.card_name]] = declaration.perform.bind(declaration)
	return out

static func _owner(e: Dictionary) -> int:
	if e.kind == "unit": return e.unit.current_target().true_owner()
	if e.kind == "arm": return e.arm.get("owner_id",e.side)
	return e.side

static func _resolve_return(s: GameState,p: int,c: CardData,chosen: Array,grave: GraveChoice) -> Dictionary:
	var required := [{},{}]
	var valid := chosen.filter(func(e: Dictionary) -> bool: return _valid_return(s,p,c,e))
	for e: Dictionary in valid:
		var owner := _owner(e)
		var card: CardData = e.unit.current_target().card_data if e.kind == "unit" else e.card
		var before: int = required[owner].get(card,s.hand[owner].count(card))
		required[owner][card] = before+1
	# 802.4。先移基础卡，再处理未随基础卡回手的独立对象。
	for kind in ["unit","arm","magic","formation"]:
		for e: Dictionary in valid:
			if e.kind != kind or not _valid_return(s,p,c,e): continue
			match kind:
				"unit": Units.leave(s,e.unit.current_target(),s.hand[p],null,false,false,p)
				"arm":
					var dest: Array = s.removed[p] if e.card.is_extra_deck else s.hand[p]
					if Field.remove_arm(s,e.unit.current_target(),e.arm,dest) and e.card.is_extra_deck:
						s.queue_banish_trigger(_owner(e),e.card,"arm")
				"magic": Field.Magic.return_to_hand(s,p,e.item,p,c)
				"formation": Field.Formations.move_by_effect(s,p,p)
	if valid.size() != chosen.size(): return {}
	for owner in 2:
		for card: CardData in required[owner]:
			if s.hand[owner].count(card) < required[owner][card]: return {}
	var placement := _summon_hand(s,p,-1,false) if not grave else _summon_grave(s,p,grave)
	# 官网第二段在「然后」后并列放置与伤害。三个回手都成功后，失去放置对象也要结算伤害。
	if placement.is_empty():
		_damage(s,p)
		return {}
	for label: String in placement.keys():
		placement[label] = _finish.bind(s,p,placement[label])
	return Actions.once(placement)

static func _summon_grave(s: GameState,p: int,grave: GraveChoice) -> Dictionary:
	var pile := s.graveyard[p]
	var card := grave.reference if grave.reference else grave.card
	var i := pile.find(card) if grave.reference else (grave.index if grave.present(s) else -1)
	if i < 0: return {}
	return PrintDuel.placement_options(s,p,card,pile,false,Callable(),i)

static func _finish(s: GameState,p: int,placement: Callable) -> void:
	PrintDuel.resolve(placement)
	_damage(s,p)
