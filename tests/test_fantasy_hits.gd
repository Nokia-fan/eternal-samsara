extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const GUARD := Enums.TargetType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_death()
	_charlemagne()
	_beast()
	_darkness()
	print("PASS 幻典战灵 · 死亡、查理曼、比斯特、鬼谷子·阴的伤害触发")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 8
	s.current_phase = Enums.Phase.ACTION
	for p in 2:
		s.mana_zone[p] = [Enums.Element.LIGHT,Enums.Element.LIGHT,Enums.Element.EARTH,Enums.Element.DARK,Enums.Element.DARK]
		s.deck[p] = [CardDatabase.get_card("M1-03"),CardDatabase.get_card("M1-07")]
	return s

func _place(s: GameState,id: String,p: int = 0,z: Enums.ZoneType = ATK,idx: int = 0) -> UnitInstance:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	var u := UnitInstance.new(c,p,idx,z)
	assert(s.boards[p].place_unit(u,z,idx))
	return u

func _pick(options: Dictionary,needle: String) -> Dictionary:
	for label: String in options:
		if needle in label: return PrintDuel.resolve(options[label])
	assert(false,"未找到 %s，选项 %s" % [needle,options.keys()])
	return {}

func _death() -> void:
	var s := _state()
	var death := _place(s,"G2-135")
	var one := _place(s,"M11-01",1)
	var four := _place(s,"M10-17",1,ATK,1)
	var five := _place(s,"M10-12",1,ATK,2)
	assert(CombatResolver.preview_attack(s,death,PLAYER,0).damage_dealt == 5)
	assert(s.pending_leave_triggers.is_empty())
	assert(CombatResolver.resolve_combat(s,death,PLAYER,0,null,false).damage_dealt == 5)
	var options := _pick(PrintDuel.leave_trigger_options(s),one.card_data.card_name)
	for label: String in options: assert(five.card_data.card_name not in label)
	options = _pick(options,four.card_data.card_name)
	assert(s.graveyard[1].is_empty())
	_pick(options,"确认破坏2张")
	assert(s.graveyard[1] == [one.card_data,four.card_data] and s.boards[1].face_up_units() == [five])
	s = _state()
	death = _place(s,"G2-135")
	_place(s,"M1-04",1,DEF)
	one = _place(s,"M11-01",1)
	assert(CombatResolver.resolve_combat(s,death,GUARD,0,null,false).piercing_damage_dealt == 3)
	assert(s.pending_leave_triggers.size() == 1)
	_pick(PrintDuel.leave_trigger_options(s),"不发动")
	assert(s.pending_leave_triggers.is_empty() and one in s.boards[1].face_up_units())
	s = _state()
	death = _place(s,"G2-135")
	_place(s,"M11-01",1)
	s.mana_zone[0] = [Enums.Element.LIGHT]
	CombatResolver.resolve_combat(s,death,PLAYER,0,null,false)
	assert(s.pending_leave_triggers.is_empty())
	s = _state()
	death = _place(s,"G2-135")
	_place(s,"M10-17",1)
	_place(s,"M11-01",1,ATK,1)
	CombatResolver.resolve_combat(s,death,PLAYER,0,null,false)
	PrintDuel.resolve_ai_leave_triggers(s,1)
	assert(s.graveyard[1].size() == 2)
	s = _state()
	death = _place(s,"G2-135",1,DEF)
	var attacker := _place(s,"M10-17")
	assert(not DamageResolver.deal(s,attacker,1,death) and s.pending_leave_triggers.is_empty())
	var r := CombatResolver.resolve_combat(s,attacker,GUARD,0,null,false)
	assert(r.counter_damage_to_attacker == 5 and attacker.current_dp == 1)
	options = _pick(PrintDuel.leave_trigger_options(s),attacker.card_data.card_name)
	_pick(options,"确认破坏1张")
	assert(attacker.card_data in s.graveyard[0])

func _charlemagne() -> void:
	for i in 3:
		var s := _state()
		var u := _place(s,"M9-26")
		if i == 1: s.mana_zone[0].clear()
		if i == 2: s.used["prevent_player_dmg1"] = true
		assert(CombatResolver.preview_attack(s,u,PLAYER,0).success and s.hand[0].is_empty())
		assert(CombatResolver.resolve_combat(s,u,PLAYER,0,null,false).success)
		assert(s.hand[0].size() == int(i == 0) and s.deck[0].size() == 2-int(i == 0))
	var state := _state()
	var charlemagne := _place(state,"M9-26")
	_place(state,"M10-17",1,DEF)
	CombatResolver.resolve_combat(state,charlemagne,GUARD,0,null,false)
	assert(state.hand[0].is_empty())

func _beast() -> void:
	var s := _state()
	var beast := _place(s,"SP-97")
	var enemy := _place(s,"M1-07",1)
	assert(not DamageResolver.deal(s,beast,2,enemy))
	assert(beast.current_dp == 9 and enemy.current_dp == 3)
	_pick(PrintDuel.leave_trigger_options(s),"返还2点")
	assert(enemy.current_dp == 1)
	DamageResolver.deal(s,beast,2,enemy)
	_pick(PrintDuel.leave_trigger_options(s),"不发动")
	assert(enemy.current_dp == 1)
	DamageResolver.deal(s,beast,2,enemy)
	s.leave_field(enemy,s.hand[1])
	var replacement := _place(s,"M1-07",1)
	_pick(PrintDuel.leave_trigger_options(s),"不发动")
	assert(replacement.current_dp == 3)
	DamageResolver.deal(s,beast,1)
	assert(s.pending_leave_triggers.is_empty())
	preload("res://core/FantasyDamage.gd").protect_next(s,beast)
	DamageResolver.deal(s,beast,2,replacement)
	assert(s.pending_leave_triggers.is_empty())

func _darkness() -> void:
	var s := _state()
	var yin := _place(s,"M11-52",1,DEF)
	var attacker := _place(s,"M10-11")
	var ally := _place(s,"M1-04",0,ATK,1)
	var vehicle := _place(s,"M8-57",0,ATK,2)
	assert(not DamageResolver.deal(s,yin,1,attacker) and s.pending_leave_triggers.is_empty())
	assert(CombatResolver.resolve_combat(s,attacker,GUARD,0,null,false).success)
	assert(yin.current_dp == 4 and s.player_hp[0] == 30)
	_pick(PrintDuel.leave_trigger_options(s),"鬼谷子·阴 · 对方")
	assert(s.player_hp[0] == 25 and vehicle.current_dp == 7)
	assert(ally.card_data in s.graveyard[0] and attacker.card_data in s.graveyard[0])
	s = _state()
	s.mana_zone[1] = [Enums.Element.DARK]
	_place(s,"M11-52",1,DEF)
	CombatResolver.resolve_combat(s,_place(s,"M1-04"),GUARD,0,null,false)
	assert(s.pending_leave_triggers.is_empty())
