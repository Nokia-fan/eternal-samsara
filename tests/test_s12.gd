extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const S12 := preload("res://core/PrintS12.gd")
const Responses := preload("res://core/PrintResponse.gd")

func _init() -> void:
	run.call_deferred()

func make_state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	return s

func add_unit(s:GameState,p:int,id:String,slot:int=0,zone:Enums.ZoneType=ATK) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func choose(options:Dictionary,contains:String) -> Variant:
	for label:String in options:
		if contains in label: return options[label]
	return null

func run() -> void:
	CardDatabase.initialize()

	# C01's hand effect pays and chooses the board slot in one commit.
	var transform_state := make_state()
	transform_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var c01:CardData = CardDatabase.get_card("S12-C01")
	var c02:CardData = CardDatabase.get_card("S12-C02")
	transform_state.hand[0] = [c01,c02]
	var transform := PrintDuel.zone_activation_options(transform_state,0,c01,"hand")
	assert(transform.size() == 6,"C01 must offer a combined cost and open-slot choice")
	assert(PrintDuel.resolve(choose(transform,"防1")).is_empty())
	assert(c02 in transform_state.removed[0] and c01 not in transform_state.hand[0])
	assert(transform_state.boards[0].defense_slots[0] != null)
	var transformed:UnitInstance = transform_state.boards[0].defense_slots[0]

	# C01 can copy C03's passive immunity/defense and C02's separate activation.
	var c03:CardData = CardDatabase.get_card("S12-C03")
	transform_state.removed[0].append(c03)
	var copy_options := PrintDuel.activation_options(transform_state,transformed)
	assert(choose(copy_options,"获得被移出效果 · "+c03.card_name) != null)
	PrintDuel.resolve(choose(copy_options,"获得被移出效果 · "+c03.card_name))
	assert("S12-C03" in transformed.s12_copied_effects)
	assert(transformed.can_defend() and transformed.immune_to_opponent_battle_spirit_effects())
	transform_state.used.clear()
	var c02_copy := PrintDuel.activation_options(transform_state,transformed)
	assert(choose(c02_copy,"获得被移出效果 · "+c02.card_name) != null,"C02 must be copyable")
	PrintDuel.resolve(choose(c02_copy,"获得被移出效果 · "+c02.card_name))
	transform_state.used.clear()
	var search_cost:CardData = CardDatabase.get_card("M1-90")
	transform_state.hand[0].append(search_cost)
	transform_state.deck[0] = [CardDatabase.get_card("S12-C04"),CardDatabase.get_card("M1-01")]
	var c02_search := PrintDuel.activation_options(transform_state,transformed)
	assert(not c02_search.is_empty())
	var follow := PrintDuel.resolve(choose(c02_search,search_cost.card_name))
	assert(not follow.is_empty())
	PrintDuel.resolve(choose(follow,CardDatabase.get_card("S12-C04").card_name))
	assert(CardDatabase.get_card("S12-C04") in transform_state.hand[0])

	# A no-hit search still pays its card and shuffles; C04's hand-banish rule draws.
	var search_state := make_state()
	search_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK]
	var search_unit := add_unit(search_state,0,"S12-C02")
	var c04:CardData = CardDatabase.get_card("S12-C04")
	var cost:CardData = CardDatabase.get_card("M1-90")
	search_state.hand[0] = [c04,cost]
	search_state.deck[0] = [CardDatabase.get_card("M1-01"),CardDatabase.get_card("M1-02"),CardDatabase.get_card("M1-03")]
	var before_hand := search_state.hand[0].size()
	var no_hit := PrintDuel.activation_options(search_state,search_unit)
	follow = PrintDuel.resolve(choose(no_hit,c04.card_name))
	assert(follow.is_empty() and c04 in search_state.removed[0])
	assert(search_state.pending_leave_triggers.size() == 1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(search_state).values()[0])
	assert(search_state.hand[0].size() == before_hand,"C04's banish draw replaces the exiled card")

	# C04 is usable during the opponent's action priority and deals player damage.
	var response_state := make_state()
	response_state.active_player_id = 1
	response_state.response_player = 0
	var response_c04 := add_unit(response_state,0,"S12-C04")
	var response_actions := Responses.activated_effect_options(response_state,0)
	assert(response_actions.size() == 1,"S12 field activations must appear in response priority")
	assert(not PrintDuel.activation_options(response_state,response_c04).is_empty())
	PrintDuel.resolve(PrintDuel.activation_options(response_state,response_c04).values()[0])
	assert(response_state.player_hp[1] == 28)

	# The AI can copy and use a removed C04 ability in one bounded turn pass.
	var ai_state := make_state()
	ai_state.active_player_id = 1
	ai_state.current_turn = 4
	var ai_c01 := add_unit(ai_state,1,"S12-C01")
	ai_state.removed[1].append(CardDatabase.get_card("S12-C04"))
	var ai_logs:Array[String] = []
	PrintDuel.prepare(ai_state,1,ai_logs,1)
	assert(ai_state.player_hp[0] == 28 and "S12-C04" in ai_c01.s12_copied_effects)
	assert(ai_logs.size() == 2,"the AI should copy, then use, the available S12 ability")

	# C05 exiles a demon spirit and destroys only an opponent's magic card.
	var c05_state := make_state()
	var c05 := add_unit(c05_state,0,"S12-C05")
	var demon:CardData = CardDatabase.get_card("M1-96")
	c05_state.hand[0].append(demon)
	var enemy_magic:CardData = CardDatabase.get_card("M1-103")
	assert(c05_state.boards[1].place_magic(enemy_magic,0))
	var c05_choices := PrintDuel.activation_options(c05_state,c05)
	PrintDuel.resolve(c05_choices.values()[0])
	assert(demon in c05_state.removed[0] and c05_state.boards[1].magic_slots[0] == null)
	assert(enemy_magic in c05_state.graveyard[1])

	# C06 deals damage to every other battle spirit on both sides, never vehicles.
	var c06_state := make_state()
	var c06 := add_unit(c06_state,0,"S12-C06")
	var ally := add_unit(c06_state,0,"M1-07",1)
	var enemy := add_unit(c06_state,1,"M1-07")
	var immune := add_unit(c06_state,1,"S12-C03",1)
	var vehicle_data := CardData.new()
	vehicle_data.card_name = "测试载具"
	vehicle_data.card_type = Enums.CardType.VEHICLE
	vehicle_data.attack_power = 1
	vehicle_data.defense_power = 8
	var vehicle := UnitInstance.new(vehicle_data,1,2,ATK)
	assert(c06_state.boards[1].place_unit(vehicle,ATK,2))
	var ally_dp := ally.current_dp
	var enemy_dp := enemy.current_dp
	var immune_dp := immune.current_dp
	var vehicle_dp := vehicle.current_dp
	var c06_choices := PrintDuel.activation_options(c06_state,c06)
	assert(c06_choices.size() == 1,"C06 is one area effect, not one target per activation")
	PrintDuel.resolve(c06_choices.values()[0])
	assert(ally.current_dp == ally_dp-3 and enemy.current_dp == enemy_dp-3)
	assert(immune.current_dp == immune_dp and vehicle.current_dp == vehicle_dp)

	# C07 offers only spirits; its cost is committed only after a valid target is chosen.
	var c07_state := make_state()
	var c07 := add_unit(c07_state,0,"S12-C07")
	c07_state.hand[0].append(demon)
	var c07_target := add_unit(c07_state,1,"M1-07")
	var c07_vehicle := UnitInstance.new(vehicle_data,1,1,ATK)
	assert(c07_state.boards[1].place_unit(c07_vehicle,ATK,1))
	var c07_choices := PrintDuel.activation_options(c07_state,c07)
	assert(choose(c07_choices,c07_target.card_data.card_name) != null and c07_choices.size() == 2)
	follow = PrintDuel.resolve(choose(c07_choices,c07_target.card_data.card_name))
	assert(demon in c07_state.removed[0] and c07_target.current_dp == c07_target.card_data.defense_power-5)
	assert(c07_vehicle.current_dp == vehicle_dp)

	# C08 can destroy a formation, not just battle units and magic slots.
	var c08_state := make_state()
	for i in 2: c08_state.mana_zone[0].append(Enums.Element.DARK)
	for i in 4: c08_state.mana_zone[0].append(Enums.Element.NEUTRAL)
	var c08 := add_unit(c08_state,0,"S12-C08")
	c08_state.hand[0].append(demon)
	var formation := CardData.new()
	formation.card_name = "测试阵型"
	formation.card_type = Enums.CardType.FORMATION
	c08_state.boards[1].formation_slot = formation
	var c08_choices := PrintDuel.activation_options(c08_state,c08)
	assert(choose(c08_choices,"阵型") != null)
	PrintDuel.resolve(choose(c08_choices,"阵型"))
	# 206.5.f。被效果破坏的阵型改为移出游戏。
	assert(c08_state.boards[1].formation_slot == null and formation in c08_state.removed[1] and formation not in c08_state.graveyard[1])

	# C09 selects all three distinct objects before moving any; M9-64's trigger
	# waits until the full effect has resolved.
	var c09_state := make_state()
	for i in 4: c09_state.mana_zone[0].append(Enums.Element.DARK)
	for i in 3: c09_state.mana_zone[0].append(Enums.Element.NEUTRAL)
	c09_state.mana_zone[1] = [Enums.Element.DARK,Enums.Element.DARK]
	var c09 := add_unit(c09_state,0,"S12-C09")
	add_unit(c09_state,0,"M1-90",1)
	var m9:CardData = CardDatabase.get_card("M9-64")
	add_unit(c09_state,1,"M9-64",0,DEF)
	add_unit(c09_state,1,"M1-90",1)
	var chain := PrintDuel.attack_trigger_options(c09_state,c09)
	chain = PrintDuel.resolve(choose(chain,"时空魔界穿梭叽"))
	assert(not chain.is_empty() and m9 not in c09_state.removed[1])
	chain = PrintDuel.resolve(chain.values()[0])
	assert(not chain.is_empty() and c09_state.removed[0].is_empty() and c09_state.removed[1].is_empty())
	chain = PrintDuel.resolve(chain.values()[0])
	assert(chain.is_empty() and c09_state.pending_leave_triggers.size() == 1)
	assert(c09_state.removed[0].size()+c09_state.removed[1].size() == 3)
	var m9_trigger := PrintDuel.leave_trigger_options(c09_state)
	PrintDuel.resolve(choose(m9_trigger,"移回手牌"))
	assert(m9 in c09_state.hand[1] and m9 not in c09_state.removed[1])

	# Copied C03 rules are instance-local; duplicate learning is refused.
	var duplicate_copy := PrintDuel.activation_options(transform_state,transformed)
	assert(choose(duplicate_copy,"获得被移出效果 · "+c03.card_name) == null)
	assert("S12-C03" in transformed.s12_copied_effects)
	print("PASS S12: C01 atomic transform/copy, C02 search, response priority, C03-C09 effects, M9-64 banish trigger")
	quit()
