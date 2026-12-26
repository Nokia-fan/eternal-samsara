class_name TurnSteps
extends RefCounted

## 固定场景和批量对局在抽牌前选择双方让过，仍然走实际优先权逻辑。
static func pass_start(s: GameState) -> void:
	while not s.pending_turn_start.is_empty() and not s.is_game_over:
		BattleAI.resolve_turn_start_effect(s)
	if s.is_game_over: return
	assert(s.current_phase == Enums.Phase.TURN_START and s.effect_chain.items.is_empty())
	s.pass_response_priority(s.active_player_id)
	s.pass_response_priority(1-s.active_player_id)
	assert(s.is_game_over or s.current_phase == Enums.Phase.ACTION)

static func pass_start_ui(arena: DuelArena) -> void:
	for i in 2:
		if arena.game_state.current_phase != Enums.Phase.TURN_START: break
		var panel := arena.get_node("InstantResponse")
		var button := panel.find_child("PassPriority",true,false) as Button
		assert(button and button.is_visible_in_tree())
		button.pressed.emit()
	assert(arena.game_state.is_game_over or arena.game_state.current_phase == Enums.Phase.ACTION)

static func keep_opening(arena: DuelArena) -> void:
	arena.opening_panel.decided.emit(0, false)
	pass_start_ui(arena)

## 等待声明的连锁开始结算，将后续选项留给具体测试。
static func pass_link_ui(arena: DuelArena) -> void:
	assert(not arena.game_state.effect_chain.items.is_empty())
	for frame in 24:
		await arena.get_tree().process_frame
		var panel := arena.get_node_or_null("InstantResponse") as Control
		if panel and panel.is_visible_in_tree():
			(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
		if arena.game_state.effect_chain.items.is_empty():
			await arena.get_tree().process_frame
			return
	assert(false,"Waiting for responses to a declared effect")
