extends RefCounted

## 206.5 / 302.3 / 303.1.b。宣言时检查条件并从额外卡组取出。
## 进入连锁后不重新支付代价。条件改变只影响场上阵型的效果是否有效。
const M1 := preload("res://core/M1Formation.gd")
const M23 := preload("res://core/M23Formation.gd")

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
	return c and c.card_type == Enums.CardType.FORMATION and (M23.handles(c) or M1.handles(c))

static func eligible(s: GameState,p: int,c: CardData) -> bool:
	if not handles(c): return false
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
	return M23.activation_options(s,p,c) if M23.handles(c) else M1.activation_options(s,p,c)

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
