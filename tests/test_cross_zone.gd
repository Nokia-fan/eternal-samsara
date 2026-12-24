extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE

func _init() -> void:
	run()

func run() -> void:
	CardDatabase.initialize()
	var discard_state := GameState.new()
	discard_state.print_mode = true
	discard_state.mana_zone[0] = [Enums.Element.LIGHT,Enums.Element.NEUTRAL]
	var builder:CardData = CardDatabase.get_card("M1-84")
	discard_state.hand[0].append(builder)
	assert(discard_state.discard_card(0,builder))
	assert(discard_state.pending_leave_triggers.size() == 1)
	var choices := PrintDuel.leave_trigger_options(discard_state)
	assert(not choices.is_empty())
	PrintDuel.resolve(choices.values()[0])
	assert(builder not in discard_state.graveyard[0])
	assert(discard_state.boards[0].get_attack_units().size()+discard_state.boards[0].get_guard_units().size()==1)
	var ai_discard := GameState.new()
	ai_discard.print_mode = true
	ai_discard.mana_zone[1] = [Enums.Element.LIGHT,Enums.Element.NEUTRAL]
	ai_discard.hand[1].append(builder)
	assert(ai_discard.discard_card(1,builder))
	PrintDuel.resolve_ai_leave_triggers(ai_discard,0)
	assert(ai_discard.boards[1].get_attack_units().size()+ai_discard.boards[1].get_guard_units().size()==1)

	var no_threshold := GameState.new()
	no_threshold.print_mode = true
	no_threshold.hand[0].append(builder)
	assert(no_threshold.discard_card(0,builder))
	assert(PrintDuel.leave_trigger_options(no_threshold).is_empty())

	var destroyed := GameState.new()
	destroyed.print_mode = true
	var nightmare := UnitInstance.new(CardDatabase.get_card("M1-96"),0,0,ATK)
	assert(destroyed.boards[0].place_unit(nightmare,ATK,0))
	PrintDuel._hit(destroyed,nightmare,3)
	assert(nightmare.card_data in destroyed.removed[0])

	var reanimate := GameState.new()
	reanimate.print_mode = true
	reanimate.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var from_grave:CardData = CardDatabase.get_card("M1-96")
	reanimate.graveyard[0].append(from_grave)
	var dream_spell:CardData = CardDatabase.get_card("M1-143")
	var trigger := PrintDuel.resolution_trigger_options(reanimate,0,dream_spell)
	assert(not trigger.is_empty())
	PrintDuel.resolve(trigger.values()[0])
	assert(from_grave not in reanimate.graveyard[0])
	assert(reanimate.boards[0].get_attack_units().size()+reanimate.boards[0].get_guard_units().size()==1)
	print("PASS M1-84 discard and M1-96 effect-destroy/reanimation triggers")
	quit()
