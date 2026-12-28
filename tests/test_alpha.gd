extends SceneTree

func _init() -> void:
	CardDatabase.initialize()
	for id: String in ["M2-52","G2-117"]:
		var s := GameState.new()
		s.print_mode = true
		s.current_phase = Enums.Phase.ACTION
		var a := CardDatabase.get_card(id)
		var shield := CardDatabase.get_card("G2-213" if id=="M2-52" else "M2-93")
		var filler := CardDatabase.get_card("M1-01")
		s.graveyard[0].append(filler)
		s.graveyard[1].append(shield)
		s.hand[0].append(a)
		s.deck[0].append(filler)
		s.mana_zone[0] = [4,4,0]
		assert(PrintDuel.deploy(s,0,a,Enums.ZoneType.ATTACK_ZONE,0,true))
		var unit: UnitInstance = s.boards[0].attack_slots[0]
		assert(PrintDuel.entry_options(s,unit).is_empty())
		s.graveyard[0].append(shield)
		var options := PrintDuel.entry_options(s,unit)
		assert(options.size()==2 and str(options.keys()[1]).begins_with("不发动"))
		PrintDuel.resolve(options.values()[1])
		assert(s.hand[0].is_empty() and shield in s.graveyard[0])
		options = PrintDuel.entry_options(s,unit)
		PrintDuel.resolve(options.values()[0])
		assert(s.hand[0]==[shield,filler] and s.graveyard[0]==[filler])
		options = PrintDuel.player_choices(s,0,shield,null)
		assert(options.size()==1)
		PrintDuel.resolve(options.values()[0])
		assert(unit.current_ap==3 and unit.current_dp==5 and unit.max_dp==5)
		assert(s.boards[0].magic_slots[0]==null)
		assert(unit.attached_enchantments.size()==1 and unit.attached_enchantments[0].card==shield)
		s.player_hp[0]=26
		assert(s.leave_field(unit,s.hand[0]))
		# 802.4 基础卡回手时盾一并回手，没有入墓治疗。
		assert(s.boards[0].magic_slots[0]==null and s.player_hp[0]==26)
		assert(s.hand[0].has(shield) and s.hand[0].has(a) and unit.current_ap==2 and unit.current_dp==4)
		assert(not s.graveyard[0].has(shield) and s.pending_leave_triggers.is_empty())
		# 破坏时两者都入墓，触发一次治疗。
		var again := UnitInstance.new(a,0,0,Enums.ZoneType.ATTACK_ZONE)
		s.hand[0].erase(a)
		assert(s.boards[0].place_unit(again,Enums.ZoneType.ATTACK_ZONE,0))
		PrintDuel.resolve(PrintDuel.player_choices(s,0,shield,null).values()[0])
		assert(s.leave_field(again,s.graveyard[0],null,false,true))
		assert(s.graveyard[0].has(shield) and s.graveyard[0].has(a))
		var heal := PrintDuel.leave_trigger_options(s)
		assert(heal.size()==1)
		PrintDuel.resolve(heal.values()[0])
		assert(s.player_hp[0]==29 and s.pending_leave_triggers.is_empty())
	var preset: Dictionary = DeckManager.get_preset_decks()["M1 · 赤炎"]
	var main: Array = preset.main.duplicate()
	for i in 3: main[i] = "G2-117"
	assert(DeckManager.validate_deck(main,preset.extra).is_legal)
	main[3]="M2-52"
	assert(not DeckManager.validate_deck(main,preset.extra).is_legal)
	print("PASS Alpha, recovery, shield, healing and mixed prints")
	quit()
