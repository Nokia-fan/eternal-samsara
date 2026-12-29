extends RefCounted

## G2-09、15、16、34。事件只保存当时的来源和已达成的条件，公开对象结算时复检。
const Targets := preload("res://core/G2Targets.gd")
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Costs := preload("res://core/M23Effects.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WIND := Enums.Element.WIND
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH

static func destroyed(s: GameState, u: UnitInstance, source: UnitInstance, combat_destroyed: bool) -> void:
	if u.card_data.card_type != SPIRIT: return
	if u.has_skill("G2-09"):
		var colors: Array[int] = []
		for color: int in [WIND,WATER,EARTH]:
			if Costs.meets(s,u.owner_id,{color:1}): colors.append(color)
		if not colors.is_empty(): s.queue_card_event(u.owner_id,u.card_data,_phoenix,{"unit":u,"colors":colors})
	# 801.4。破坏时本身仍在场上。双方同时击破时也要看见本次战斗中的另一张。
	var fire := u.has_element(Enums.Element.FIRE)
	var killers: Array[UnitInstance] = []
	if source and source.has_skill("G2-16") and (combat_destroyed or Targets.present(s,source,true)):
		killers.append(source)
	var observers := killers.duplicate()
	if fire:
		if u.has_skill("G2-16") and u not in observers: observers.append(u)
		for board: BoardState in s.boards:
			for host: UnitInstance in board.attack_slots + board.defense_slots:
				if not host or host.face_down: continue
				for other: UnitInstance in Units.instances(host):
					if other.has_skill("G2-16") and other not in observers: observers.append(other)
	for observer: UnitInstance in observers:
		s.queue_card_event(observer.owner_id,observer.card_data,_emperor,
			{"unit":observer,"splash":observer in killers,"fire":fire})

static func _phoenix(s: GameState, event: Dictionary) -> Dictionary:
	if s.is_game_over: return {}
	var p: int = event.owner_id
	var colors: Array[int] = event.colors
	var out := {}
	if WATER in colors:
		for q: int in [1-p,p]:
			for item: Dictionary in Magic.entries(s,q,true,event.card,q != p):
				out["火凤 · 水 · 破坏"+Magic.target_label(p,q,item,"己方","敌方")] = _phoenix_step.bind(s,event,WATER,item,q)
	if EARTH in colors:
		for u: UnitInstance in Targets.units(s,p,event.card):
			out["火凤 · 地 · 破坏"+Targets.label(s,p,u)] = _phoenix_step.bind(s,event,EARTH,u,-1)
	if WIND in colors:
		out["火凤 · 风 · 抽一张牌"] = _phoenix_step.bind(s,event,WIND,null,-1)
	elif not out.is_empty():
		out["不发动 · 火凤剩余效果"] = Targets.no
	return out

static func _phoenix_step(s: GameState, event: Dictionary, color: int, target: Variant, q: int) -> Dictionary:
	if color not in event.colors or s.is_game_over: return {}
	event.colors.erase(color)
	var p: int = event.owner_id
	match color:
		WIND: s.draw_card(p)
		WATER:
			if Magic.present(s,q,target,event.card,q != p): Magic.destroy(s,q,target)
		EARTH:
			Targets.destroy(s,p,event.card,target,event.unit)
	return _phoenix(s,event)

static func _emperor(s: GameState, event: Dictionary) -> Dictionary:
	if s.is_game_over: return {}
	var p: int = event.owner_id
	var out := {}
	if event.splash:
		for u: UnitInstance in Targets.units(s,p,event.card):
			if s.boards[u.owner_id].prevents_special_damage(u): continue
			out["沉寂怒帝 · 5点火焰伤害 · "+Targets.label(s,p,u)] = _scorch.bind(s,event,u)
	if event.fire:
		for q: int in [1-p,p]:
			if s.player_immune_to(q,p): continue
			out["沉寂怒帝 · 1点火焰伤害 · %s玩家" % ("对方" if q != p else "我方")] = _scorch.bind(s,event,q)
	if not out.is_empty(): out["不发动 · 沉寂怒帝剩余效果"] = Targets.no
	return out

static func _scorch(s: GameState, event: Dictionary, target: Variant) -> Dictionary:
	if target is int and event.fire:
		event.fire = false
		Targets.player_damage(s,event.owner_id,target,1,event.unit)
	elif target is UnitInstance and event.splash:
		event.splash = false
		Targets.special(s,event.owner_id,event.card,target,5,event.unit)
	return _emperor(s,event)

static func combat_hit(s: GameState, source: UnitInstance, receiver: Variant) -> void:
	var p := source.owner_id
	if receiver is int and receiver == 1-p and source.has_skill("G2-15") and not s.deck[receiver].is_empty():
		s.queue_card_event(p,source.card_data,_rage,{"unit":source})
	if receiver is UnitInstance and source.has_skill("G2-34") and Units.targetable(s,p,source.card_data,receiver):
		s.queue_card_event(p,source.card_data,_citadel,{"unit":source,"citadel_target":receiver})

static func _rage(s: GameState, event: Dictionary) -> Dictionary:
	if s.deck[1-event.owner_id].is_empty() or s.deck_immune_to_effect(1-event.owner_id): return {}
	return {"杀意怒帝 · 舍弃对方卡组顶四张牌":_mill.bind(s,event),"不发动 · 杀意怒帝":Targets.no}

## 825.1。只统计真正从卡组舍弃的牌，载具和阵型都不产生奖励。
static func _mill(s: GameState, event: Dictionary) -> Dictionary:
	var q: int = 1-event.owner_id
	event.spirits = 0
	event.magic = 0
	for i in 4:
		if s.deck[q].is_empty(): break
		var c: CardData = s.deck[q][0]
		if not s.discard_card(q,c,"deck"): break
		if c.card_type == SPIRIT: event.spirits += 1
		if Magic.is_spell(c): event.magic += 1
	return _milled_choices(s,event)

static func _milled_choices(s: GameState, event: Dictionary) -> Dictionary:
	if s.is_game_over: return {}
	var p: int = event.owner_id
	var out := {}
	if event.spirits > 0:
		for u: UnitInstance in Targets.units(s,p,event.card,1-p):
			out["杀意怒帝 · 破坏%s · 剩%d次" % [Targets.label(s,p,u),event.spirits]] = _reward.bind(s,event,u)
	if event.magic > 0 and not s.hand[1-p].is_empty():
		out["杀意怒帝 · 随机移出对方一张手牌 · 剩%d次" % event.magic] = _reward.bind(s,event,null)
	if not out.is_empty(): out["不发动 · 杀意怒帝剩余效果"] = Targets.no
	return out

static func _reward(s: GameState, event: Dictionary, u: UnitInstance) -> Dictionary:
	var p: int = event.owner_id
	if u and event.spirits > 0:
		event.spirits -= 1
		Targets.destroy(s,p,event.card,u,event.unit)
	elif not u and event.magic > 0 and not s.hand[1-p].is_empty():
		event.magic -= 1
		var index := randi_range(0,s.hand[1-p].size()-1)
		s.move_card_to_removed(1-p,s.hand[1-p][index],"hand",index)
	return _milled_choices(s,event)

## 503.8.a、801.4–6。先结算「造成伤害时」，即使为致死伤害也能选择该卡。
## 只延后本次战斗击破的送墓。若放弃或失去合法性，仍须执行原来的击破。
static func defer_destroy(s: GameState, receiver: UnitInstance, source: UnitInstance) -> bool:
	if not source or not receiver.is_destroyed(): return false
	for event: Dictionary in s.pending_leave_triggers:
		if event.get("citadel_target") == receiver and event.unit == source:
			event.lethal = true
			return true
	return false

static func pending_destruction(s: GameState,u: UnitInstance) -> Dictionary:
	for event: Dictionary in s.pending_leave_triggers:
		if event.get("citadel_target") == u and event.get("lethal",false): return event
	return {}

static func _citadel(s: GameState, event: Dictionary) -> Dictionary:
	var out := {}
	var u: UnitInstance = event.citadel_target
	if Targets.present(s,u,true) and Units.targetable(s,event.owner_id,event.card,u):
		out["毒浪 · 移出%s · 治疗%d点" % [u.card_data.card_name,u.card_data.total_cost]] = _remove_and_heal.bind(s,event,true)
	if not out.is_empty() or event.get("lethal",false): out["不发动 · 毒浪"] = _remove_and_heal.bind(s,event,false)
	return out

static func _remove_and_heal(s: GameState, event: Dictionary, take: bool) -> void:
	var u: UnitInstance = event.citadel_target
	if not Targets.present(s,u,true): return
	var p: int = event.owner_id
	var lethal: bool = event.get("lethal",false)
	var after_save: Callable = event.get("after_save",Callable())
	if take and Units.targetable(s,p,event.card,u):
		var heal := _heal_after_banish.bind(s,p,u.card_data.total_cost)
		if _depart(s,u,s.removed[u.owner_id],event.unit,lethal,after_save,heal): return
	if lethal and Targets.present(s,u,true):
		_depart(s,u,s.graveyard[u.owner_id],event.unit,true,after_save)

static func _heal_after_banish(s: GameState,p: int,amount: int) -> void:
	s.player_hp[p] = mini(30,s.player_hp[p]+amount)

static func _depart(s: GameState, u: UnitInstance, destination: Array, source: UnitInstance, lethal: bool, after_save: Callable, after_banish: Callable = Callable()) -> bool:
	var board := s.boards[u.owner_id]
	var size_before := destination.size()
	if u in board.attack_slots + board.defense_slots:
		var departed := s.leave_field(u,destination,source,false,false,source.owner_id,lethal,true,after_banish)
		if departed: return true
		if destination.size() > size_before:
			if after_banish.is_valid(): after_banish.call()
			return true
		return lethal and preload("res://core/PrintDestruction.gd").on_saved(s,u,after_save)
	else:
		if Units.leave(s,u,destination,source,lethal,false,source.owner_id,lethal,true,after_banish): return true
		return lethal and preload("res://core/PrintDestruction.gd").on_saved(s,u,after_save)
