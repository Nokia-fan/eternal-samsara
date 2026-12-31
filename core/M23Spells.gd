extends RefCounted
## 303.2 特定数量的目标在施放时选。303.3–4 全体和暗区仅在结算时取样。
const Order := preload("res://core/G2Order.gd")
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const Summon := preload("res://core/M23Summon.gd")
const Removal := preload("res://core/M23Removal.gd")
const Inspect := preload("res://core/M23Inspect.gd")
const Batches := preload("res://core/M23Batches.gd")
const Transfers := preload("res://core/M23Transfers.gd")
const Continuous := preload("res://core/M23Continuous.gd")
const SIMPLE := ["M2-77","M2-80","M2-84","M2-97","M2-98","M2-99","M2-104","M2-110","M3-80","M3-84","M3-90","M3-102","M3-105","KS-86","S11-A19"]

static func handles(c: CardData) -> bool:
	var id := R.sid(c)
	if id in Transfers.IDS or id == "M3-97": return true
	return Order.handles(c) or R.is_enchant(c) or Continuous.handles(c) or id in SIMPLE or id in Summon.IDS or id in Removal.IDS or id in Inspect.IDS or id in Batches.IDS

static func legal(s: GameState,p: int,c: CardData) -> bool:
	return c and PrintDuel.Spells.legal(s,p,c)

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	if not legal(s,p,c): return {}
	if Order.handles(c): return Order.choices(s,p,c)
	if R.is_enchant(c): return Enchants.choices(s,p,c,preferred)
	if Continuous.handles(c): return continuous(s,p,c)
	if R.sid(c) in Summon.IDS: return Summon.choices(s,p,c)
	if R.sid(c) in Removal.IDS: return Removal.choices(s,p,c)
	if R.sid(c) in Inspect.IDS: return Inspect.choices(s,p,c)
	if R.sid(c) in Batches.IDS: return Batches.choices(s,p,c)
	if R.sid(c) in Transfers.IDS: return Transfers.choices(s,p,c)
	match R.sid(c):
		"M2-77": return preload("res://core/M23Delay.gd").step(s,p,c)
		"M3-90","KS-86","S11-A19": return preload("res://core/M23Delay.gd").rampage(s,p,c)
		"M3-97": return preload("res://core/M23Denial.gd").choices(s,p,c)
		"M2-110","M3-80","M3-84": return preload("res://core/M23Protection.gd").choices(s,p,c)
		"M2-80":
			if _seafolk_vehicle(s,p):
				return one_unit(s,p,c,[1-p],"失去效果和战斗修正",_suppress.bind(s,p),-1)
		"M2-84": return {"按我方移出区风属性战魂数量抽牌":_cast.bind(s,p,c,_hunt.bind(s,p))}
		"M2-97": return _judgement(s,p,c)
		"M2-98":
			return {"对方战魂能攻击时必须攻击，禁止主动移动":_cast.bind(s,p,c,_command.bind(s,p,c))}
		"M2-99": return {"所有我方反抗军战魂本回合得到+X/+X":_cast.bind(s,p,c,_rebels.bind(s,p,c))}
		"M2-104":
			var silver := func(t: CardData) -> bool: return A.spirit(t,"银鬃")
			var take := func(t: CardData,_i: int) -> void: A.recover(s,p,t)
			return cast_options(s,p,c,A.pick(s,s.graveyard[p],"移回手牌",take,silver))
		"M3-102":
			return {"结算时对方有两张以上手牌，由对方选弃一张":_opponent_discard.bind(s,p,c)}
		"M3-105": return one_unit(s,p,c,[p,1-p],"本回合+0/+6",_wake)
	return {}

static func _wake(u: UnitInstance) -> void:
	A.boost(u,0,6)

static func _opponent_discard(s: GameState,p: int,c: CardData) -> Dictionary:
	var discard := func() -> Dictionary:
		if s.hand[1-p].size() < 2 or s.player_immune_to(1-p,p): return {}
		return A.discard(s,1-p)
	return s.with_choice_player(1-p,_cast(s,p,c,discard))

static func _hunt(s: GameState,p: int) -> void:
	var n := 0
	for card: CardData in s.removed[p]:
		if A.spirit(card) and card.has_element(Enums.Element.WIND): n += 1
	A.draw(s,p,n)

static func _rebels(s: GameState,p: int,c: CardData) -> void:
	var rebels: Array[UnitInstance] = []
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if A.spirit(u.card_data,"反抗军"): rebels.append(u)
	for u: UnitInstance in rebels:
		if A.affects(s,p,c,u): A.boost(u,rebels.size(),rebels.size())

static func _cast(s: GameState,p: int,c: CardData,effect: Callable) -> Dictionary:
	if not legal(s,p,c): return {}
	s.consume_play_source(p,c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	return PrintDuel.Spells.Draw._finish(s,p,c,PrintDuel.resolve(effect))

static func _command(s: GameState,p: int,c: CardData) -> void:
	var marked: Array = s.used.get("m23_attack_order",[])
	for u: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if A.affects(s,p,c,u) and u not in marked: marked.append(u)
	s.used.m23_attack_order = marked

## 已结算的命令按 804.4 继承。重新进场的是另一实例。
static func marked(s: GameState,u: UnitInstance) -> bool:
	for target: UnitInstance in s.used.get("m23_attack_order",[]):
		if target.current_target() == u: return true
	return false

## 菲莎是持续的自动式效果，只在来源有效且目标能受影响时约束。
static func required_attack(s: GameState) -> Dictionary:
	if not s.print_mode or s.is_game_over or s.current_phase != Enums.Phase.ACTION: return {}
	var p := s.active_player_id
	var source: UnitInstance = null
	for candidate: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if R.has_ability(candidate,"M3-58") and A.active(s,candidate):
			source = candidate
			break
	if not source and not s.used.has("m23_attack_order"): return {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if not marked(s,u) and not (source and A.affects(s,1-p,source.card_data,u,-1)): continue
		for i in 7:
			var kind := Enums.TargetType.PLAYER if i == 0 else Enums.TargetType.DEFENSE_ZONE if i <= 3 else Enums.TargetType.ATTACK_ZONE
			var slot := maxi(0,i-1)%3
			if ActionValidator.can_declare_attack(s,u,kind,slot) == Enums.ActionResult.SUCCESS:
				return {"unit":u,"kind":kind,"slot":slot}
	return {}

static func cast_options(s: GameState,p: int,c: CardData,options: Dictionary) -> Dictionary:
	var out := {}
	for label: String in options:
		out[label] = _cast.bind(s,p,c,options[label])
	return out

## 303.2、303.4、812、813、826.3。公开的战斗对象在入链前指定，检视牌在结算中选择。
## M2 仅写「攻击中」，G2 同名牌改作「战斗中」。
static func _combat_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not s.has_attacking_unit() or not A.movable(s,p,c,u): return false
	if u == s.pending_combat.attacker: return true
	return c.id == "G2-218" and u == s.pending_combat.defender and s.has_valid_combat_target()

static func _judgement(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	var title := "罪害裁决 · "+("战斗中" if c.id == "G2-218" else "攻击中")+"移回手牌"
	if not s.has_attacking_unit(): return {}
	for u: UnitInstance in [s.pending_combat.attacker,s.pending_combat.defender]:
		if not u or not _combat_target(s,p,c,u) or not A.affects(s,p,c,u,-1): continue
		options[title+" · "+A.place_label(p,u,s)] = _judge.bind(s,p,c,u)
	return cast_options(s,p,c,options)

static func _judge(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	# 303.4–5。原战斗对象失效，不影响作为独立对象的我方卡组。
	var bounce := func() -> void:
		var t := u.current_target()
		if _combat_target(s,p,c,t) and A.affects(s,p,c,t,-1): A.bounce(t,s,p,c)
	var character := func(item: CardData) -> bool: return "虚华" in item.subtypes
	return preload("res://core/M23Look.gd").begin(s,p,6,character,1,1,"bottom","show",false,bounce)


## 303.5。单独的公开单位失去合法性时，保留给公共连锁的失败处理。
static func one_unit(s: GameState,p: int,c: CardData,sides: Array,title: String,action: Callable,
		kind: int = A.SPIRIT,filter: Callable = Callable()) -> Dictionary:
	var resolved := func(u: UnitInstance) -> Dictionary: return _cast(s,p,c,action.bind(u))
	return A.units(s,p,c,sides,title,resolved,filter,kind)

static func _seafolk_vehicle(s: GameState,p: int) -> bool:
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == A.VEHICLE and "海底人" in u.card_data.subtypes: return true
	return false

static func _suppress(u: UnitInstance,s: GameState,p: int) -> void:
	u.suppress_effects_this_turn(true)
	if u.effects_suppressed_this_turn and u.stats_suppressed_this_turn: A.draw(s,p)


static func continuous(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	for slot in s.boards[p].magic_destinations():
		if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) == Enums.ActionResult.SUCCESS:
			options["部署%s · 魔法区%d"%[c.card_name,slot+1]] = PrintDuel.Spells._place_continuous.bind(s,p,c,slot)
	return options
