extends RefCounted

## 206.5 / 302.3 / 303.1.b。宣言时检查条件并从额外卡组取出。
## 进入连锁后不重新支付代价。条件改变只影响场上阵型的效果是否有效。
const M1 := preload("res://core/M1Formation.gd")
const M23 := preload("res://core/M23Formation.gd")
const BIRDS := ["KS-109","M7-89","GT-171"]
const GALE := ["ST1-60","WD-98"]

class Declaration extends RefCounted:
	var state: GameState
	var player: int
	var card: CardData
	var turn: int
	var declared := false
	var resolved := false

	func valid(s: GameState,p: int,c: CardData,zone: String) -> bool:
		return not declared and s == state and p == player and turn == s.current_turn and c == card \
				and zone in ["extra","extra_deck"]

	func reserve() -> void:
		if declared: return
		state.extra_deck[player].erase(card)
		declared = true

	func resolve(_keep: RefCounted) -> void:
		if resolved or not declared or state.is_game_over: return
		if not state.effect_chain.is_resolving or state.effect_chain.current_controller != player or state.effect_chain.current_card != card: return
		resolved = true
		var board := state.boards[player]
		if board.sea_replaces_magic:
			state.removed[player].append(card)
			state.queue_banish_trigger(player,card,"chain")
			return
		var previous := board.deploy_formation(card)
		if previous: state.extra_deck[player].append(previous)
		state.used["formation:%d" % player] = true
		state.refresh_print_effects()
		GameState.Packs.used(state,player,card,card.total_cost)

static func handles(c: CardData) -> bool:
	return c and c.card_type == Enums.CardType.FORMATION and (c.id in BIRDS or c.id in GALE or M23.handles(c) or M1.handles(c))

static func _bird(c: CardData) -> bool:
	return c.card_type == Enums.CardType.BATTLE_SPIRIT and ("鸟" in c.subtypes or "翼人" in c.subtypes)

static func eligible(s: GameState,p: int,c: CardData) -> bool:
	if not handles(c): return false
	if c.id in BIRDS or c.id in GALE:
		var count := 0
		for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
			if c.id in BIRDS:
				if _bird(u.card_data): count += 1
			elif u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and u.has_element(Enums.Element.WATER) and u.field_total_cost() >= 4:
				count += 1
		return count >= (3 if c.id == "KS-109" else 2)
	return M23.eligible(s,p,c) if M23.handles(c) else M1.eligible(s,p,c)

static func active(s: GameState,p: int) -> bool:
	return eligible(s,p,s.boards[p].formation_slot)

static func unavailable_reason(s: GameState,p: int,c: CardData) -> String:
	if not handles(c): return "此阵型暂未接入"
	if not s.print_mode or s.is_game_over or p not in [0,1] or c not in s.extra_deck[p]: return "此阵型已不在额外卡组"
	if s.boards[p].sea_replaces_magic: return "命运之海替代了魔法区"
	if s.used.has("formation:%d" % p): return "本回合已使用阵型"
	for link: Dictionary in s.effect_chain.items:
		if link.controller == p and link.effect.get_object() is Declaration: return "本回合已有使用中的阵型"
	if not s.has_priority(p) or not s.permits_card(p,c):
		return "等待己方优先权" if c.is_instant else "仅限我方行动阶段且连锁为空"
	if not eligible(s,p,c): return "尚未满足阵型条件"
	return ""

static func available(s: GameState,p: int,c: CardData) -> bool:
	return unavailable_reason(s,p,c).is_empty()

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not available(s,p,c): return {}
	var use := Declaration.new()
	use.state = s
	use.player = p
	use.card = c
	use.turn = s.current_turn
	return {"使用阵型 · "+c.card_name:use.resolve.bind(use)}

static func activation_options(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.has_priority(p) or s.boards[p].formation_slot != c or not eligible(s,p,c): return {}
	if c.id in GALE: return {}
	if c.id in BIRDS:
		var serial := s.boards[p].formation_generation
		var valid := func() -> bool: return s.boards[p].formation_generation == serial and eligible(s,p,c)
		var key := "birds:%d:%d" % [p,serial]
		return preload("res://core/ActivatedEffect.gd").wrap(s,p,key,{
			"鸟与翼人本回合免疫对方卡牌效果":_protect_birds.bind(s,p,c)
		},1,valid)
	return M23.activation_options(s,p,c) if M23.handles(c) else M1.activation_options(s,p,c)

static func _protect_birds(s: GameState,p: int,c: CardData) -> void:
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if _bird(u.card_data) and u.allows_effect(p,c): u.temporary_opponent_immunity = true

static func grants_piercing(s: GameState,u: UnitInstance) -> bool:
	var c := s.boards[u.owner_id].formation_slot
	return c and c.id in GALE and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
			and "水族" in u.card_data.subtypes and eligible(s,u.owner_id,c) and u.allows_effect(u.owner_id,c,false,"automatic")

static func allows_destruction(s: GameState,p: int,controller: int) -> bool:
	if preload("res://core/G2Silo.gd").formation_protected(s,p): return false
	return controller != 1-p or not M23.active(s,p,"M2-114")

## 206.5.f。效果破坏、回手或移回牌库均改为移出；仅由另一张阵型替换时回额外卡组。
static func move_by_effect(s: GameState,p: int,controller: int,destroyed: bool = false) -> bool:
	if preload("res://core/G2Silo.gd").formation_protected(s,p): return false
	if not destroyed and not preload("res://core/M23Field.gd").formation_can_move(s,controller,p): return false
	if not s.boards[p].formation_slot or (destroyed and not allows_destruction(s,p,controller)): return false
	var card := s.boards[p].remove_formation()
	s.removed[p].append(card)
	s.queue_banish_trigger(p,card,"formation")
	s.refresh_print_effects()
	return true
