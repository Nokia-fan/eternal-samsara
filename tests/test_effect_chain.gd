extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE

var effect_order:Array[int] = []

func _init() -> void:
	run.call_deferred()

func _record(value:int) -> void:
	effect_order.append(value)

func run() -> void:
	CardDatabase.initialize()
	var state := GameState.new()
	state.print_mode = true
	state.current_phase = Enums.Phase.ACTION
	state.active_player_id = 0
	assert(state.begin_priority_window(0))
	assert(state.queue_chain_effect(0,CardDatabase.get_card("M1-01"),"field","P0 起动",Callable(self,"_record").bind(1),false))
	assert(state.has_priority(1) and not state.has_priority(0))
	state.hand[1] = [CardDatabase.get_card("M1-04")]
	state.mana_zone[1] = [0,0,0]
	assert(state.queue_chain_effect(1,CardDatabase.get_card("M1-04"),"hand","P1 瞬间",Callable(self,"_record").bind(2),true))
	assert(state.hand[1].is_empty())
	assert(state.has_priority(0) and state.effect_chain.items.size()==2)
	assert(not state.pass_response_priority(0))
	assert(state.response_player==1)
	assert(state.pass_response_priority(1))
	assert(state.effect_chain.is_resolving and not state.has_priority(0) and not state.has_priority(1))
	assert(not state.queue_chain_effect(0,CardDatabase.get_card("M1-02"),"hand","不可插入",Callable(self,"_record").bind(3),true))
	var top := state.pop_chain_effect()
	assert(int(top.controller)==1 and state.can_resolve_effect_for(1) and not state.can_resolve_effect_for(0))
	assert(state.permits_card(1,CardDatabase.get_card("M1-04")))
	PrintDuel.resolve(top.effect)
	top = state.pop_chain_effect()
	assert(int(top.controller)==0 and state.can_resolve_effect_for(0))
	PrintDuel.resolve(top.effect)
	assert(effect_order==[2,1],"links must resolve in LIFO order")
	assert(state.graveyard[1] == [CardDatabase.get_card("M1-04")],"unplaced card goes to the graveyard once")
	state.finish_chain_resolution()
	assert(state.response_player==-1 and state.effect_chain.items.is_empty())

	# An AI-controlled C04 field ability responds to a player's pending action.
	var duel := GameState.new()
	duel.print_mode = true
	duel.current_phase = Enums.Phase.ACTION
	duel.active_player_id = 0
	var c04:CardData = CardDatabase.get_card("S12-C04")
	var c04_unit := UnitInstance.new(c04,1,0,ATK)
	assert(duel.boards[1].place_unit(c04_unit,ATK,0))
	assert(duel.begin_priority_window(0))
	assert(duel.queue_chain_effect(0,CardDatabase.get_card("M1-01"),"field","测试基础效果",duel.apply_damage_to_player.bind(1,1),false))
	var ai_choice := BattleAI.choose_response(duel,1,2)
	assert(not ai_choice.is_empty() and ai_choice.card.id=="S12-C04","AI should choose the legal C04 response")
	assert(duel.queue_chain_effect(1,ai_choice.card,str(ai_choice.source),str(ai_choice.label),ai_choice.effect,true))
	assert(not duel.pass_response_priority(0))
	var resolve_now := BattleAI.choose_response(duel,1,2).is_empty()
	assert(resolve_now and duel.pass_response_priority(1))
	top = duel.pop_chain_effect()
	assert(top.card.id=="S12-C04")
	PrintDuel.resolve(top.effect)
	top = duel.pop_chain_effect()
	assert(top.card.id=="M1-01")
	PrintDuel.resolve(top.effect)
	assert(duel.player_hp[0]==28 and duel.player_hp[1]==29,"AI response must resolve first, then the original action")
	duel.finish_chain_resolution()
	print("PASS priority handoff, LIFO resolution, resolution ownership, and AI C04 response")
	quit()
