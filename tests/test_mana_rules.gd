extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()

	# 1. CLASSIC mode: hand only
	var s_std := GameState.new()
	s_std.rules = DuelRules.new(DuelRules.CLASSIC)
	s_std.print_mode = true
	s_std.current_phase = Enums.Phase.ACTION
	assert(not s_std.allow_free_mana and not s_std.can_use_free_mana(0))
	var c1 := CardDatabase.get_card("G1-07")
	s_std.hand[0] = [c1]
	assert(s_std.place_card_as_mana(0, c1))
	assert(s_std.hand[0].is_empty() and s_std.stones[0].size() == 1 and s_std.mana_zone[0].size() == 1 and s_std.free_mana_count[0] == 0)
	print("  OK STANDARD mode keeps hand-to-stone conservation")

	# 2. FREE_MANA mode: pick element directly without consuming hand
	var s_free := GameState.new()
	s_free.print_mode = true
	s_free.rules = DuelRules.new(DuelRules.PRACTICE)
	s_free.current_phase = Enums.Phase.ACTION
	assert(s_free.can_use_free_mana(0))
	var c2 := CardDatabase.get_card("G1-07")
	s_free.hand[0] = [c2]
	assert(s_free.place_mana(0, Enums.Element.WATER))
	assert(s_free.hand[0].size() == 1 and s_free.stones[0].is_empty() and s_free.mana_zone[0] == [Enums.Element.WATER] and s_free.free_mana_count[0] == 1)
	# Shared 1/turn cap: cannot ALSO put a hand card as mana this turn
	assert(not s_free.can_use_free_mana(0))
	assert(not s_free.place_card_as_mana(0, c2))
	print("  OK FREE_MANA direct pick preserves hand & shares 1/turn cap")

	# 3. FREE_MANA mode: next turn player can choose hand-as-stone instead!
	var d_card := CardDatabase.get_card("G1-01")
	s_free.deck[0] = [d_card, d_card]
	s_free.deck[1] = [d_card, d_card]
	TurnSteps.end_turn(s_free)
	TurnSteps.pass_start(s_free)
	TurnSteps.end_turn(s_free)
	TurnSteps.pass_start(s_free)
	assert(s_free.active_player_id == 0 and s_free.can_use_free_mana(0))
	assert(s_free.place_card_as_mana(0, c2))
	assert(not s_free.hand[0].has(c2) and s_free.stones[0].size() == 1 and s_free.mana_zone[0].size() == 2 and s_free.free_mana_count[0] == 1)
	assert(not s_free.place_mana(0, Enums.Element.FIRE))
	print("  OK FREE_MANA hand-as-stone still works & blocks second mana action")

	# 4. AI in FREE_MANA mode picks direct element and preserves hand cards
	var s_ai := GameState.new()
	s_ai.print_mode = true
	s_ai.rules = DuelRules.new(DuelRules.PRACTICE)
	s_ai.current_phase = Enums.Phase.ACTION
	s_ai.hand[0] = [CardDatabase.get_card("M1-01"), CardDatabase.get_card("M1-02")]
	var logs: Array[String] = []
	PrintDuel.prepare(s_ai, 0, logs, 1)
	assert(s_ai.free_mana_count[0] == 1 and s_ai.stones[0].is_empty() and s_ai.mana_zone[0].size() == 1)
	print("  OK AI uses direct free mana in FREE_MANA mode")

	print("PASS test_mana_rules")
	quit()
