extends RefCounted

const Magic := preload("res://core/FieldMagic.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const PLACED := ["M8-100","S11-C02","S11-C07","M6-92"]
const ATTACHED := ["S11-C03","S11-C06","M12-69"]
const ACTIVATED := ["M8-100","S11-C02"]
const SUPPORT := {
	"M8-100":"魔法区 · 每回合一次，展示一张手牌符文放回卡组底，再抽一张",
	"S11-C02":"魔法区 · 先放置，起动时再选对方战魂",
	"S11-C03":"瞬间结界 · 选择任一方战魂，造成战斗伤害时治疗我方2点",
	"S11-C06":"结界 · 选择任一方战魂，防止它受到的特殊伤害",
	"S11-C07":"魔法区 · 可空场放置，我方战魂各获得护盾（1）",
	"M6-92":"魔法区 · 被起动式效果破坏时指定一张我方战魂获得保护",
	"M2-54":"起动 · 选择我方战魂和一位玩家，按护盾总数造成神圣伤害"
}

## 起动1在宣言时占次数。入链后即使来源离场，仍按原对象结算（209.3、305.8）。
class Activation extends RefCounted:
	var state: GameState
	var player: int
	var card: CardData
	var key: String
	var turn: int
	var source: UnitInstance
	var valid: Callable
	var action: Callable
	var zone_override := ""
	var pay_cost: Callable
	var declared := false
	var finished := false

	func _init(s: GameState, p: int, c: CardData, use_key: String, ready: Callable, effect: Callable, unit: UnitInstance = null) -> void:
		state = s
		player = p
		card = c
		key = use_key
		turn = s.current_turn
		valid = ready
		action = effect
		source = unit

	func command() -> Callable:
		return execute.bind(self)

	func declare(p: int, c: CardData, zone: String, unit: UnitInstance) -> bool:
		if p != player or c != card or zone != (zone_override if zone_override else ("field" if source else "magic")) or (unit and source != unit): return false
		if declared or state.current_turn != turn or state.used.has(key) or not state.has_priority(p) or not valid.call(): return false
		# 302.4 箭头前代价只在连锁允许入链、来源和对象均有效时支付一次。
		if pay_cost.is_valid() and not pay_cost.call(): return false
		declared = true
		state.used[key] = true
		return true

	func execute(_keep: RefCounted) -> Dictionary:
		if finished or state.current_turn != turn or not state.can_resolve_effect_for(player): return {}
		if not declared and not declare(player,card,"field" if source else "magic",source): return {}
		finished = true
		return PrintDuel.resolve(action)

static func _position(u: UnitInstance) -> String:
	return "%s%d · %s" % ["攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]

static func _spell_target(s: GameState, p: int, c: CardData, u: UnitInstance) -> bool:
	var b := s.boards[u.owner_id]
	if u not in b.face_up_units() or u.card_data.card_type != SPIRIT or not u.allows_effect(p,c): return false
	return p == u.owner_id or not b.immune_to_opponent_magic_effects(u,c)

static func can_attach(s: GameState, p: int, c: CardData, u: UnitInstance) -> bool:
	if c.id == "M12-69":
		if u.owner_id != p or (u.card_data.card_name != "紫微" and "机械" not in u.card_data.subtypes): return false
		for item: Dictionary in Magic.entries(s,p,false):
			if "帝魂" in item.card.card_name: return false
	return _spell_target(s,p,c,u) and u.allows_enchant(p,c)

static func enchant_choices(s: GameState, p: int, c: CardData, preferred: UnitInstance = null) -> Dictionary:
	var out := {}
	if not PrintDuel.Spells.legal(s,p,c) or c.card_name in s.boards[p].forbidden_names: return out
	if c.is_unique_on_field and Magic.has_named(s,p,c.card_name): return out
	for side: int in [p,1-p]:
		for u: UnitInstance in s.boards[side].face_up_units(true):
			if preferred and preferred != u: continue
			if not can_attach(s,p,c,u): continue
			out["结界于%s%s" % ["我方" if side == p else "对方",_position(u)]] = _attach.bind(s,p,c,u)
	return out

static func _attach(s: GameState, p: int, c: CardData, u: UnitInstance) -> void:
	u = u.current_target()
	if enchant_choices(s,p,c,u).is_empty(): return
	s.consume_play_source(p,c)
	u.attached_enchantments.append({"owner_id":p,"card":c})

static func _in_slot(s: GameState, p: int, slot: int, c: CardData, generation: int) -> bool:
	var b := s.boards[p]
	return b.magic_slots[slot] == c and b.magic_generation[slot] == generation

static func _charm_target(s: GameState, p: int, c: CardData, u: UnitInstance) -> bool:
	return u.owner_id != p and _spell_target(s,p,c,u) and u.can_receive_stat_modifiers()

static func _charm(s: GameState, p: int, c: CardData, u: UnitInstance) -> void:
	u = u.current_target()
	if not _charm_target(s,p,c,u): return
	u.current_ap -= 3
	u.temporary_ap_bonus -= 3

static func _has_rune(s: GameState, p: int) -> bool:
	for card: CardData in s.hand[p]:
		if "符文" in card.subtypes: return true
	return false

## 303.4.b 展示哪张手牌在效果结算时决定，不能在响应期间把同一张移走两次。
static func _recycle_choices(s: GameState, p: int) -> Dictionary:
	var out := {}
	var spent := {} # 同一次起动的选项共享一次选择，不能再次点击同一选项或改选。
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		if "符文" in c.subtypes:
			out["展示手牌%d · %s 回卡组底，抽1张" % [i+1,c.card_name]] = _recycle.bind(s,p,c,i,spent)
	return out

static func _recycle(s: GameState, p: int, c: CardData, i: int, spent: Dictionary) -> void:
	if spent.has("done") or i < 0 or i >= s.hand[p].size() or s.hand[p][i] != c: return
	spent["done"] = true
	s.card_revealed.emit(p,c)
	s.hand[p].remove_at(i)
	s.deck[p].append(c)
	s.draw_card(p)

static func magic_options(s: GameState, p: int, slot: int, c: CardData, check_priority: bool = true) -> Dictionary:
	if (check_priority and not s.has_priority(p)) or slot < 0 or slot >= s.boards[p].magic_slots.size(): return {}
	if s.boards[p].magic_slots[slot] != c or c.id not in ACTIVATED: return {}
	var generation := s.boards[p].magic_generation[slot]
	var key := "rune:%d:%d:%d" % [p,slot,generation]
	if s.used.has(key): return {}
	var out := {}
	if c.id == "M8-100":
		if _has_rune(s,p):
			var valid := func() -> bool: return _in_slot(s,p,slot,c,generation) and _has_rune(s,p)
			out["展示一张手牌符文回卡组底，再抽一张"] = Activation.new(s,p,c,key,valid,_recycle_choices.bind(s,p)).command()
	else:
		for u: UnitInstance in s.boards[1-p].face_up_units(true):
			if not _charm_target(s,p,c,u): continue
			var valid := func() -> bool: return _in_slot(s,p,slot,c,generation) and _charm_target(s,p,c,u)
			out["对方%s · 本回合 -3/+0" % _position(u)] = Activation.new(s,p,c,key,valid,_charm.bind(s,p,c,u)).command()
	return out

static func _sacrifice_target(s: GameState, source: UnitInstance, u: UnitInstance) -> bool:
	var p := source.owner_id
	return u.owner_id == p and preload("res://core/M23Actions.gd").affects(s,p,source.card_data,u)

static func cruel_choices(s: GameState, source: UnitInstance) -> Dictionary:
	var p := source.owner_id
	var out := {}
	var members := preload("res://core/M1Units.gd")
	if not preload("res://core/M23Actions.gd").active(s,source): return {}
	for u: UnitInstance in members.all_units(s.boards[p],true):
		if not _sacrifice_target(s,source,u): continue
		var place := _position(u) if u in s.boards[p].face_up_units() else preload("res://core/M23Actions.gd").place_label(p,u,s)
		for recipient: int in [1-p,p]:
			if s.player_immune_to(recipient,p): continue
			var label := "破坏%s · %s玩家受神圣伤害（当前护盾%d）" % [place,"对方" if recipient != p else "我方",s.boards[p].shield_value_for(u)]
			out[label] = _sacrifice.bind(s,source,u,recipient)
	return preload("res://core/ActivatedEffect.gd").wrap(s,p,"cruel:%d" % source.get_instance_id(),out,1,
		preload("res://core/M23Actions.gd").active.bind(s,source),Callable(),source)

static func _sacrifice(s: GameState, source: UnitInstance, u: UnitInstance, recipient: int) -> void:
	u = u.current_target()
	if not _sacrifice_target(s,source,u): return
	var value := s.boards[u.owner_id].shield_value_for(u)
	var followup := s.apply_damage_to_player.bind(recipient,value,false,source.owner_id,false,true)
	preload("res://core/M1Units.gd").leave(s,u,s.graveyard[u.owner_id],source,true,false,source.owner_id,false,true,followup)

static func broken_choices(s: GameState, p: int, c: CardData) -> Dictionary:
	var out := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if _spell_target(s,p,c,u):
			out[_position(u)+" · 本回合免疫对方战魂效果"] = _protect.bind(s,p,c,u)
	return out

static func _protect(s: GameState, p: int, c: CardData, u: UnitInstance) -> void:
	u = u.current_target()
	if _spell_target(s,p,c,u): u.temporary_enemy_spirit_immunity = true

## 交战自由时机开始前没有优先权，预查时只看实卡和合法对象。
static func has_combat_action(s: GameState, p: int) -> bool:
	var b := s.boards[p]
	for i in b.magic_slots.size():
		var spell: CardData = b.magic_slots[i]
		if spell and not magic_options(s,p,i,spell,false).is_empty(): return true
	for u: UnitInstance in b.face_up_units():
		if u.card_data.id in ["M2-54","G2-127"] and not u.effects_suppressed_this_turn and not cruel_choices(s,u).is_empty(): return true
	for c: CardData in s.extra_deck[p]:
		if c.id in PrintDuel.Angels.IDS and PrintDuel.Angels.available(s,p,c,false): return true
	return false

## 同次交战中的贯穿伤害与打卡共用 spent。治疗归结界的控制者。
static func combat_damage(s: GameState, u: UnitInstance, spent: Dictionary) -> void:
	if u.attached_enchantments.is_empty(): return
	var key := "absorb:%d" % u.get_instance_id()
	if spent.has(key): return
	spent[key] = true
	for entry: Dictionary in u.attached_enchantments:
		if entry.card.id == "S11-C03": s.heal_by_magic(entry.owner_id,2)

static func activation_hint(s: GameState, p: int, c: CardData, slot: int) -> String:
	if c.id not in ACTIVATED or slot < 0: return ""
	if not s.has_priority(p): return "获得优先权时可起动"
	if s.used.has("rune:%d:%d:%d" % [p,slot,s.boards[p].magic_generation[slot]]): return "本回合已起动"
	if c.id == "M8-100" and not _has_rune(s,p): return "手牌中需要一张符文"
	if c.id == "S11-C02": return "对方没有可指定的战魂"
	return ""
