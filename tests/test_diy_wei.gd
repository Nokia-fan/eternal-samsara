extends SceneTree

const DEF := Enums.ZoneType.DEFENSE_ZONE
const FIRE := Enums.Element.FIRE
const DARK := Enums.Element.DARK
const Magic := preload("res://core/FieldMagic.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_check(p)
	print("PASS SP-164 both seats")
	quit()

func _check(p: int) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.current_turn = 3
	var c := CardDatabase.get_card("SP-164")
	var cavalry := CardDatabase.get_card("P1-15")
	var wei := UnitInstance.new(CardDatabase.get_card("SP-162"),p,0,DEF)
	var lu := UnitInstance.new(CardDatabase.get_card("SP-165"),p,1,DEF)
	assert(s.boards[p].place_unit(wei,DEF,0))
	assert(s.boards[p].place_unit(lu,DEF,1))
	s.hand[p].append_array([c,cavalry])
	s.mana_zone[p].append_array([FIRE,FIRE])
	assert(PrintDuel.zone_activation_options(s,p,c,"hand").is_empty())
	assert(PrintDuel.player_choices(s,p,c,lu).is_empty())
	var opts := PrintDuel.player_choices(s,p,c,wei)
	assert(opts.size() == 1)
	PrintDuel.resolve(opts.values()[0])
	assert(c not in s.hand[p] and s.boards[p].has_sanctuary())
	assert(wei.current_ap == 3 and ActionValidator.has_advance(s,wei))
	assert(not wei.can_lose_effects() and s.blocks_effect_move(wei,1-p))
	assert(not s.blocks_effect_move(wei,p))
	assert(not s.free_deployment(cavalry,p))
	s.mana_zone[p].append_array([DARK,DARK])
	s.refresh_print_effects()
	s.refresh_print_effects()
	assert(wei.current_ap == 5 and wei.max_dp == 5 and lu.current_ap == 6)
	assert(s.free_deployment(cavalry,p) and not s.free_deployment(cavalry,1-p))
	assert(not s.boards[p].add_magic(CardDatabase.get_card("SP-166")))
	var item := Magic.entries(s,p,false)[0]
	assert(Magic.destroy(s,p,item))
	s.refresh_print_effects()
	assert(wei.current_ap == 3 and not wei.wei_protected and not s.free_deployment(cavalry,p))
	s.hand[p].append(c)
	s.mana_zone[p].assign([DARK,DARK,DARK])
	var rules := PrintDuel.zone_activation_options(s,p,c,"hand")
	assert(rules.size() == 2)
	for label: String in rules:
		if "吕布" in label: PrintDuel.resolve(rules[label])
	assert(lu.wei_protected and c not in s.hand[p] and not wei.wei_protected)
