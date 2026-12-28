extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const MAGIC := Enums.ZoneType.MAGIC_ZONE
const Spells := preload("res://core/PrintSpells.gd")

func _init() -> void:
	run.call_deferred()

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 2
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	return s

func unit(s: GameState,p: int,id: String,zone: Enums.ZoneType,slot: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func find_key(options: Dictionary,needle: String) -> String:
	for key: String in options:
		if needle in key: return key
	return ""

func run() -> void:
	CardDatabase.initialize()
	var day := CardDatabase.get_card("M8-69")
	var night := CardDatabase.get_card("M8-72")
	var device := CardDatabase.get_card("M8-07")
	var chef := CardDatabase.get_card("M8-08")
	assert(device.attack_power == 4 and device.defense_power == 6)
	assert("昼夜行者" in device.subtypes and "昼夜行者" in chef.subtypes)
	assert(chef.deck_trait_restriction == "昼夜行者")
	assert(day.deck_trait_restriction == "昼夜行者" and night.deck_trait_restriction == "昼夜行者")

	var bad_deck := DeckManager.validate_deck(["M8-08","M1-07"],[])
	var restriction_enforced := false
	for message: String in bad_deck.errors:
		if "昼夜行者" in message: restriction_enforced = true
	assert(restriction_enforced, "full 昼夜行者 pool (24 spirits across M7-M9) must reject illegal mixing")

	var s := state()
	s.hand[0] = [day]
	s.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.WATER]
	var legal_magic := ActionValidator.can_play_card(s,0,day,MAGIC,0)
	assert(legal_magic == Enums.ActionResult.SUCCESS)
	s.deck[0] = [night,CardDatabase.get_card("M1-01")]
	var day_choices: Dictionary = Spells.choices(s,0,day)
	assert(day_choices.size() == 1 and find_key(day_choices,"部署持续魔法") != "")
	var search := PrintDuel.resolve(day_choices.values()[0])
	assert(s.boards[0].magic_slots[0] == day and not s.hand[0].has(day))
	assert(s.deck[0].has(night) and search.size() == 1)
	PrintDuel.resolve(search.values()[0])
	assert(s.hand[0].has(night) and not s.deck[0].has(night))
	s.deck[0].append(day)

	var shift_choices: Dictionary = Spells.choices(s,0,night)
	assert(find_key(shift_choices,"变幻") != "")
	var shift_search := PrintDuel.resolve(shift_choices[find_key(shift_choices,"变幻")])
	assert(s.boards[0].magic_slots[0] == night and s.hand[0].has(day))
	assert(s.shift_used(0) and shift_search.is_empty() and day in s.deck[0])
	assert(find_key(Spells.choices(s,0,day),"变幻") == "")

	var cook := state()
	cook.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.NEUTRAL]
	cook.mana_zone[1] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.WATER,Enums.Element.WATER]
	cook.hand[0] = [chef,device]
	cook.deck[0] = [CardDatabase.get_card("M1-01"),CardDatabase.get_card("M1-02"),CardDatabase.get_card("M1-03")]
	assert(PrintDuel.deploy(cook,0,chef,ATK,0,true))
	var cook_options := PrintDuel.entry_options(cook,cook.boards[0].attack_slots[0])
	var place_label := find_key(cook_options,"放置进防守区 1")
	assert(place_label != "")
	PrintDuel.resolve(cook_options[place_label])
	assert(cook.boards[0].defense_slots[0].card_data == device)
	assert(not cook.hand[0].has(device) and cook.hand[0].size() == 3 and cook.deck[0].is_empty())

	var no_discount := state()
	no_discount.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.NEUTRAL]
	no_discount.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	no_discount.hand[0] = [chef]
	assert(PrintDuel.deploy(no_discount,0,chef,ATK,0,true))
	assert(PrintDuel.entry_options(no_discount,no_discount.boards[0].attack_slots[0]).is_empty())

	var duel := state()
	var ice := unit(duel,0,"M8-07",ATK,0)
	var target := unit(duel,1,"M1-07",ATK,0)
	# 911.2 同一方不能同时维持两张圣域。通过一次变幻分别起动。
	assert(duel.boards[0].place_magic(day,0) and not duel.boards[0].place_magic(night,1))
	var abilities := PrintDuel.activation_options(duel,ice)
	var day_key := find_key(abilities,"昼 · 对手")
	var night_key := find_key(abilities,"夜 · 敌方")
	assert(day_key != "" and night_key == "")
	PrintDuel.resolve(abilities[day_key])
	assert(duel.player_hp[1] == 25)
	assert(PrintDuel.activation_options(duel,ice).is_empty())
	_to_night(duel,ice.owner_id)
	abilities = PrintDuel.activation_options(duel,ice)
	assert(find_key(abilities,"昼 ·") == "" and find_key(abilities,"夜 ·") != "")
	var hp_before := target.current_dp
	PrintDuel.resolve(abilities[find_key(abilities,"夜 · 敌方")])
	assert(target.is_frozen and target.current_dp == hp_before-2)
	assert(PrintDuel.activation_options(duel,ice).is_empty())
	duel.deck[0] = [CardDatabase.get_card("M1-01")]
	duel.deck[1] = [CardDatabase.get_card("M1-01")]
	TurnSteps.end_turn(duel)
	TurnSteps.pass_start(duel)
	assert(target.is_frozen)
	TurnSteps.end_turn(duel)
	TurnSteps.pass_start(duel)
	assert(not target.is_frozen)

	var ai := state()
	ai.active_player_id = 1
	var ai_ice := unit(ai,1,"M8-07",ATK,0)
	var ai_target := unit(ai,0,"M1-07",ATK,0)
	assert(ai.boards[1].place_magic(day,0))
	ai.deck[1] = [CardDatabase.get_card("M1-01")]
	var logs: Array[String] = []
	PrintDuel.prepare(ai,1,logs,1)
	assert(ai.player_hp[0] == 25 and not ai_target.is_frozen)
	_to_night(ai,ai_ice.owner_id)
	PrintDuel.prepare(ai,1,logs,1)
	assert(ai.player_hp[0] == 25 and ai_target.is_frozen)
	assert(not logs.is_empty() and ai_ice in ai.boards[1].attack_slots)

	print("PASS M8 day/night spells, shift, deck restriction, cooker trigger and AI")
	quit()

func _to_night(s: GameState,p: int) -> void:
	var night := CardDatabase.get_card("M8-72")
	s.hand[p].append(night)
	s.mana_zone[p] = [Enums.Element.FIRE,Enums.Element.WATER]
	var options: Dictionary = Spells.choices(s,p,night)
	var label := find_key(options,"变幻")
	assert(not label.is_empty())
	PrintDuel.resolve(options[label])
	assert(s.boards[p].magic_slots[0] == night and s.hand[p].has(CardDatabase.get_card("M8-69")))
