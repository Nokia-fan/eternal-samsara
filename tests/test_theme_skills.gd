extends SceneTree

func _init() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.current_phase = Enums.Phase.ACTION
	s.print_mode = true
	var red := CardDatabase.get_card("M11-01")
	var guard := CardDatabase.get_card("M2-13")
	var a := UnitInstance.new(red,0,0,Enums.ZoneType.ATTACK_ZONE)
	var b := UnitInstance.new(guard,1,0,Enums.ZoneType.DEFENSE_ZONE)
	var c := UnitInstance.new(red,1,1,Enums.ZoneType.DEFENSE_ZONE)
	assert(s.boards[0].place_unit(a,a.current_zone,0))
	assert(s.boards[1].place_unit(b,b.current_zone,0))
	assert(s.boards[1].place_unit(c,c.current_zone,1))
	assert(PrintDuel.entry_options(s,a).is_empty())
	s.mana_zone[0] = [0,0,2]
	var options := PrintDuel.entry_options(s,a)
	assert(options.size()==2)
	PrintDuel.resolve(options.values()[0])
	assert(b.current_dp==5)
	PrintDuel.resolve(options.values()[1])
	assert(s.graveyard[1].has(red))
	b.take_damage(2)
	assert(b.current_dp==3)
	print("PASS special damage, fire threshold and guard targets")
	quit()
