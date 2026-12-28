extends RefCounted
## 2026 玩家交流版。编号区分效果来源，同名条件按卡名判断。

const LU_BU := "SP-165"
const HULAO := "SP-166"
const LU_BU_NAME := "天下无双吕布"
const HULAO_NAME := "虎牢关"
const RABBIT_NAME := "赤兔"
const RIDER_SPELL := "人中吕布马中赤兔"
const GATE_SPELL := "一夫当关万夫莫敌"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const NEUTRAL := Enums.Element.NEUTRAL
const Units := preload("res://core/M1Units.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Rules := preload("res://core/EarlyRules.gd")
const Actions := preload("res://core/M23Actions.gd")

static func _name(c: CardData) -> String:
	return c.card_name.replace("—","").replace("－","").replace("-","").replace("·","").replace(" ","") if c else ""

static func _group(s: GameState,u: UnitInstance) -> Array[UnitInstance]:
	if not u or u.face_down: return []
	var board := s.boards[u.owner_id]
	var slots := board.attack_slots if u.current_zone == Enums.ZoneType.ATTACK_ZONE else board.defense_slots
	if u.slot_index < 0 or u.slot_index >= slots.size(): return []
	var host: UnitInstance = slots[u.slot_index]
	if not host or host.face_down: return []
	var members := Units.instances(host)
	return members if u in members else []

static func spirit_immunity(u: UnitInstance) -> bool:
	if not u or u.face_down: return false
	var s := u.duel_state()
	if not s or not s.print_mode: return false
	var has_gate := false
	for c: CardData in s.boards[u.owner_id].magic_slots:
		if _name(c) == HULAO_NAME:
			has_gate = true
			break
	if not has_gate: return false
	# This query is also used while checking loss of effects from a spirit aura.
	# Read each member's local suppression without re-entering that aura query.
	for member: UnitInstance in _group(s,u):
		if member.card_data.id == LU_BU and not member._local_suppression(): return true
	return false

static func entry_options(s: GameState,u: UnitInstance) -> Dictionary:
	if not u or u.card_data.id != LU_BU or not Rules.active(s,u): return {}
	var p := u.owner_id
	for target: UnitInstance in Units.all_units(s.boards[p]):
		if (target != u and target.allows_effect(p,u.card_data)) or not target.attached_arms.is_empty():
			return {
				"吕布 · 破坏我方战区其他卡牌": _sweep.bind(s,u),
				"不发动 · 吕布": _skip,
			}
	return {}

static func _skip() -> void:
	pass

static func _sweep(s: GameState,u: UnitInstance) -> void:
	var p := u.owner_id
	var members := Units.all_units(s.boards[p])
	var destroyed := false
	# Handle arms separately, including arms on the effect's source. Enchantments
	# are magic and leave through the ordinary host cleanup when necessary.
	for target: UnitInstance in members:
		for arm: Dictionary in target.attached_arms.duplicate():
			if not preload("res://core/EarlyTargets.gd").separate(target,arm): continue
			var owner: int = arm.get("owner_id",target.true_owner())
			preload("res://core/PrintArms.gd").leave(s,target,arm.card,u,owner,true)
			destroyed = true
	# Passengers are separate cards. Process them before their base card.
	members.reverse()
	for target: UnitInstance in members:
		if target == u or not target.allows_effect(p,u.card_data): continue
		Units.leave(s,target,s.graveyard[p],u,true,false,p,false,true,_grant_unpreventable.bind(s,u))
	if destroyed: _grant_unpreventable(s,u)
	s.refresh_print_effects()

static func _grant_unpreventable(s: GameState, source: UnitInstance) -> void:
	for member: UnitInstance in _group(s,source.current_target()):
		member.temporary_unpreventable = true

static func activation_options(s: GameState,u: UnitInstance) -> Dictionary:
	if not _can_activate(s,u): return {}
	var key := "diy-lubu:%d" % u.get_instance_id()
	var options := {"吕布 · 每有一张敌方战魂就得到 +3/+3": _boost.bind(s,u,u.owner_id)}
	return preload("res://core/ActivatedEffect.gd").wrap(s,u.owner_id,key,options,1,_can_activate.bind(s,u),Callable(),u)

static func _can_activate(s: GameState,u: UnitInstance) -> bool:
	return u and u.card_data.id == LU_BU and Units.active(s,u) and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u)

static func _boost(s: GameState, source: UnitInstance, owner: int) -> void:
	var u := source.current_target()
	if u.owner_id != owner: return
	var amount := 0
	for enemy: UnitInstance in Units.all_units(s.boards[1-owner]):
		if enemy.card_data.card_type == SPIRIT: amount += 3
	if amount == 0: return
	for member: UnitInstance in _group(s,u):
		Actions.boost(member,amount,amount)

static func modify_hand_cost(s: GameState,p: int,c: CardData,cost: Dictionary) -> void:
	if _name(c) not in [LU_BU_NAME,RIDER_SPELL]: return
	for magic: CardData in s.boards[p].magic_slots:
		if magic and magic.id == HULAO and Rules.magic_active(s,magic):
			cost[NEUTRAL] = int(cost.get(NEUTRAL,0)) - 3
			return

static func cast_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not c or c.id != HULAO or not PrintDuel.Spells.legal(s,p,c): return {}
	var zone := Enums.ZoneType.MAGIC_ZONE
	var slot := s.boards[p].next_magic_slot()
	if ActionValidator.can_play_card(s,p,c,zone,slot) != Enums.ActionResult.SUCCESS: return {}
	return {"部署虎牢关 · 魔法区":PrintDuel.Spells._place_continuous.bind(s,p,c,slot)}

static func queue_magic_entry(s: GameState,p: int,c: CardData) -> void:
	if p not in [0,1] or not c or c.id != HULAO or not Rules.magic_active(s,c): return
	s.queue_card_event(p,c,_search_choices)

static func _search_choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if preload("res://core/PrintStoneEntry.gd").deck_immune_to_magic_and_stones(s,p): return {}
	return {
		"虎牢关 · 检视卡组": preload("res://core/M23Look.gd").begin.bind(s,p,-1,_searchable),
		"不发动 · 虎牢关": _skip,
	}

static func _searchable(c: CardData) -> bool:
	return _name(c) in [RIDER_SPELL,GATE_SPELL]

static func _recycle_key(p: int) -> String:
	return "diy-hulao-recycle:%d" % p

static func _can_recycle(s: GameState,p: int,slot: int,c: CardData,generation: int,turn: int) -> bool:
	return (
		c and c.id == HULAO and s.has_priority(p) and turn == s.current_turn
		and int(s.used.get(_recycle_key(p),0)) < 2
		and s.boards[p].matches_magic(slot,c,generation) and Rules.magic_active(s,c)
	)

static func magic_options(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	if not c or c.id != HULAO or slot < 0 or slot >= s.boards[p].magic_slots.size(): return {}
	var turn := s.current_turn
	var generation: int = s.boards[p].magic_generation[slot]
	if not _can_recycle(s,p,slot,c,generation,turn): return {}
	var choices := {}
	for shown: CardData in s.hand[p]:
		if _name(shown) not in [LU_BU_NAME,RABBIT_NAME]: continue
		var label := "展示并放回卡组底 · %s（%s） · 抽一张牌" % [shown.card_name,shown.id]
		var action := _recycle.bind(s,p,slot,c,generation,turn,shown)
		choices[label] = preload("res://core/StoneRules.gd").Command.new(action).as_callable()
	return choices

static func _recycle(s: GameState,p: int,slot: int,c: CardData,generation: int,turn: int,shown: CardData) -> Dictionary:
	if not _can_recycle(s,p,slot,c,generation,turn) or shown not in s.hand[p]: return {}
	s.rule_action_resolved(p)
	var key := _recycle_key(p)
	s.used[key] = int(s.used.get(key,0)) + 1
	s.hand[p].erase(shown)
	s.deck[p].append(shown)
	Actions.revealed(s,p,shown)
	return s.draw_then(p,1)
