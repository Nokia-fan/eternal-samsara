extends RefCounted

## 209.5、503.6–7、813.1。手牌与额外卡组的条件在实伤或离场发生后检查。
const Units := preload("res://core/M1Units.gd")
const Targets := preload("res://core/G2Targets.gd")
const Field := preload("res://core/M23Field.gd")
const Fantasy := preload("res://core/FantasyEvents.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	if not u.has_skill("G2-106"): return {}
	var t := _opponent(s,u)
	if not t: return {}
	var title := "超极飞断 · 移出交战战魂 · "+Targets.label(s,u.owner_id,t)
	return Units.activation(s,u,"超极飞断",{title:_exile.bind(s,u,t)})

## 303.5。发生战斗的是这两张卡，载具的其他乘员不自动成为候选。
static func _opponent(s: GameState, u: UnitInstance) -> UnitInstance:
	if not s.has_valid_combat_target() or not u: return null
	var t: UnitInstance
	if u == s.battle_attacker: t = s.battle_defender
	elif u == s.battle_defender: t = s.battle_attacker
	if not t or t.owner_id == u.owner_id or t.card_data.card_type != SPIRIT: return null
	if not Targets.present(s,t) or not Units.targetable(s,u.owner_id,u.card_data,t,true): return null
	return t

static func _exile(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	var t := target.current_target()
	u = u.current_target()
	if t and t == _opponent(s,u):
		Units.leave(s,t,s.removed[t.owner_id],u,false,false,u.owner_id)

## 突袭会分别向卡牌和玩家记实伤，同一次攻击只询问一次。
static func dealt(s: GameState, source: UnitInstance, spent: Dictionary) -> void:
	if source.card_data.card_type != SPIRIT or "超圣骸" not in source.card_data.subtypes: return
	var key := "g2_relic:%d" % source.get_instance_id()
	if spent.has(key): return
	spent[key] = true
	player_hit(s,source.owner_id)

static func player_hit(s: GameState, p: int) -> void:
	var blade: CardData
	var reveal := false
	for c: CardData in s.hand[p]:
		if c.id == "G2-106": blade = c
		if "圣骸" in c.subtypes: reveal = true
	if blade and reveal:
		s.queue_card_event(p,blade,_blade,{"effect_kind":"rule"})

static func _blade(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	if PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty(): return {}
	var out := {}
	for i in s.hand[p].size():
		var other: CardData = s.hand[p][i]
		if "圣骸" not in other.subtypes: continue
		var title := "展示%s和手牌%d · %s" % [c.card_name,i+1,other.card_name]
		out[title] = _show.bind(s,p,c,i,other)
	if not out.is_empty(): out["不发动 · 保留超极飞断"] = Targets.no
	return out

static func _show(s: GameState, p: int, c: CardData, i: int, other: CardData) -> Dictionary:
	if i >= s.hand[p].size() or s.hand[p][i] != other: return {}
	return PrintDuel.placement_options(s,p,c,s.hand[p])

## 超·神落可以由战斗、对方效果或规则离场引出。法力区不属于离场。
static func leave(s: GameState, u: UnitInstance, by: int, combat: bool) -> void:
	var p := u.owner_id
	if u.card_data.card_name != "神落" or (not combat and by == p): return
	for c: CardData in s.extra_deck[p]:
		if c.id == "G2-113" and not PrintDuel.placement_options(s,p,c,s.extra_deck[p]).is_empty():
			s.queue_card_event(p,c,_fall,{"effect_kind":"rule"})
			return

static func _fall(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var out := PrintDuel.placement_options(s,p,event.card,s.extra_deck[p])
	if not out.is_empty(): out["不发动 · 保留额外卡组中的超·神落"] = Targets.no
	return out

## 303.2.b、303.6、826.3。破坏对象先指定，成功移出自身才执行后半段。
static func end_turn(s: GameState) -> void:
	for p in 2:
		for u: UnitInstance in Units.all_units(s.boards[p]):
			if u.has_skill("G2-113") and not Fantasy.triggers_blocked(s,u):
				s.queue_card_event(p,u.card_data,_doomsday,{"unit":u})

static func _doomsday(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	if not Targets.present(s,u) or u.owner_id != p: return {}
	return Field.options(s,p,event.card,[1-p],"超·神落 · 移出此卡，然后破坏",
			_finish.bind(s,p,u),"field",-1,false)

static func _finish(entry: Dictionary, s: GameState, p: int, u: UnitInstance) -> void:
	if not Targets.present(s,u) or u.owner_id != p: return
	if Units.leave(s,u,s.removed[p],u,false,false,p):
		Targets._destroy_one(entry,s,p,u)
