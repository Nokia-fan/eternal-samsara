extends SceneTree
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func add(s: GameState,p: int,id: String,z: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func _init() -> void:
	CardDatabase.initialize()
	for name: String in DeckManager.get_preset_decks():
		if not name.begins_with("M"): continue
		var d: Dictionary = DeckManager.get_preset_decks()[name]
		var check := DeckManager.validate_deck(d.main,d.extra)
		if not check.is_legal: print(name,check)
		assert(check.is_legal)
	var s := GameState.new()
	s.current_phase = Enums.Phase.ACTION
	s.print_mode = true
	s.current_turn = 3
	var original := add(s,0,"M1-20",ATK,0)
	var castor := CardDatabase.get_card("M2-13")
	s.hand[0] = [castor]
	s.mana_zone[0] = [0,0]
	assert(Shift.choices(s,0,castor).is_empty())
	s.mana_zone[0].append(0)
	var castor_options := Shift.choices(s,0,castor)
	assert(castor_options.size()==1)
	PrintDuel.resolve(castor_options.values()[0])
	assert(s.hand[0].has(original.card_data))
	s.used.clear()
	var a: UnitInstance = s.boards[0].attack_slots[0]
	assert(a.card_data == castor)
	var t := add(s,1,"M1-07",DEF,0)
	var next := CardDatabase.get_card("M2-66")
	s.hand[0]=[next]
	s.mana_zone[0]=[1,1]
	assert(Shift.choices(s,0,next).is_empty())
	s.mana_zone[0].append(1)
	PrintDuel.resolve(Shift.choices(s,0,next).values()[0])
	assert(s.hand[0].has(a.card_data) and s.boards[0].attack_slots[0].card_data == next)
	var opts := PrintDuel.activation_options(s,s.boards[0].attack_slots[0])
	assert(opts.size()==1)
	PrintDuel.resolve(opts.values()[0])
	assert(s.removed[0].has(next) and s.removed[1].has(t.card_data))
	var heal := add(s,0,"G2-42",DEF,2)
	s.player_hp[0]=26
	PrintDuel.resolve(PrintDuel.entry_options(s,heal).values()[0])
	assert(s.player_hp[0]==29)
	var host := add(s,0,"M2-52",ATK,0)
	var spear := CardDatabase.get_card("M2-94")
	s.hand[0].append(spear)
	s.mana_zone[0].append(4)
	PrintDuel.resolve(PrintDuel.player_choices(s,0,spear,null).values()[0])
	assert(host.current_ap==3 and host.current_dp==5)
	var enemy := add(s,1,"M1-01",ATK,0)
	enemy.current_dp=1
	# 503.4.c 我方防区有单位而对方防区为空，不能选对方攻击区。
	assert(ActionValidator.can_declare_attack(s,host,Enums.TargetType.ATTACK_ZONE,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	assert(s.move_unit(heal,ATK,1))
	var report := CombatResolver.resolve_combat(s,host,Enums.TargetType.ATTACK_ZONE,0)
	assert(report.success and report.piercing_damage_dealt==2 and s.player_hp[1]==28)
	s.deck[0]=[next]
	s.leave_field(host,s.graveyard[0])
	var draw := PrintDuel.leave_trigger_options(s)
	assert(draw.size()==1 and s.hand[0].has(next)==false)
	PrintDuel.resolve(draw.values()[0])
	assert(s.pending_leave_triggers.is_empty())
	assert(s.hand[0].has(next) and s.graveyard[0].has(spear) and s.player_hp[0]==29)
	print("PASS all presets, zodiac, spear draw and piercing")
	quit()
