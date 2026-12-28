extends SceneTree

const Cao := preload("res://core/DiyCao.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
var _failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(value: bool, reason: String) -> void:
	if value: return
	_failures += 1
	push_error(reason)

func _card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	_check(c != null,"missing card " + id)
	return c

func _board(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	return s

func _place(s: GameState,p: int,id: String,index: int, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,index,zone)
	_check(s.boards[p].place_unit(u,zone,index),"place " + id)
	return u

func _action(options: Dictionary, fragment: String) -> Dictionary:
	for label: String in options:
		if fragment in label: return PrintDuel.resolve(options[label])
	_check(false,"cannot choose %s from %s" % [fragment,options.keys()])
	return {}

func _search_and_enchant(p: int) -> void:
	var s := _board(p)
	var u := _place(s,p,Cao.SCHOLAR,0)
	var enchant := _card("SP-164")
	s.deck[p] = [enchant,_card("P1-06"),_card("P1-05"),_card("P1-15")]
	for i in 8: s.deck[p].append(_card("M1-07"))
	s.deck[p].append(_card("P1-16"))
	_check(PrintDuel.entry_options(s,u,false).is_empty(),"enchants require fire")
	s.add_stone(p,_card("MS-FIRE"),false)
	var pick := _action(PrintDuel.entry_options(s,u,false),"检视卡组")
	_action(pick,"SP-164")
	_check(enchant not in s.deck[p] and u.attached_enchantments[0].card == enchant,"enchant from deck")
	s.deck[p] = [_card("P1-06"),_card("P1-05"),_card("P1-15")]
	for i in 7: s.deck[p].append(_card("M1-07"))
	s.deck[p].append(_card("P1-16"))
	pick = _action(PrintDuel.activation_options(s,u),"检视卡组顶十张")
	_check(pick.size() == 4 and "P1-16" not in str(pick.keys()),"top ten only")
	pick = _action(pick,"P1-06")
	pick = _action(pick,"P1-05")
	_check(pick.is_empty() and s.hand[p] == [_card("P1-06"),_card("P1-05")],"search caps at two")
	_check("检视卡组顶十张" not in str(PrintDuel.activation_options(s,u).keys()),"search once")

func _replace_and_shift(p: int) -> void:
	var s := _board(p)
	var scholar := _place(s,p,Cao.SCHOLAR,0)
	var warlord := _card(Cao.WARLORD)
	s.hand[p] = [warlord,_card("M1-07")]
	scholar.attacks_performed_this_turn = 1
	for id: String in ["MS-FIRE","MS-FIRE","MS-WIND"]:
		s.add_stone(p,_card(id),false)
	_check(Shift.choices(s,p,warlord).is_empty(),"warlord shift needs four")
	_check("替换" not in str(PrintDuel.activation_options(s,scholar).keys()),"rule needs four")
	s.add_stone(p,_card("MS-WIND"),false)
	var choices := PrintDuel.activation_options(s,scholar)
	_check("M1-07" not in str(choices.keys()),"cannot replace with other traits")
	_action(choices,"SP-163")
	var u := scholar.current_target()
	_check(u.card_data == warlord and u.slot_index == 0 and u.attacks_performed_this_turn == 1,"rule replaces in place")
	_check(not s.shift_used(p) and scholar.card_data in s.hand[p],"rule does not consume shift")
	_action(Shift.choices(s,p,scholar.card_data),"变幻")
	_check(s.shift_used(p) and u.current_target().card_data == scholar.card_data,"scholar shift succeeds")
	u = u.current_target()
	_action(PrintDuel.activation_options(s,u),"SP-163")
	_check(int(s.used.get("diy_cao:swap:%d" % p,0)) == 2,"rule count survives shape changes")
	var blocked := _board(p)
	var new_scholar := _place(blocked,p,Cao.SCHOLAR,0)
	blocked.hand[p] = [warlord]
	for id: String in ["MS-FIRE","MS-FIRE","MS-WIND","MS-WIND"]: blocked.add_stone(p,_card(id),false)
	blocked.used["diy_cao:swap:%d" % p] = 2
	_check("替换" not in str(PrintDuel.activation_options(blocked,new_scholar).keys()),"third rule use blocked")
	_action(Shift.choices(blocked,p,warlord),"变幻")
	_check(blocked.shift_used(p) and new_scholar.current_target().card_data == warlord,"warlord shift succeeds")

func _copy_and_damage(p: int) -> void:
	var s := _board(p)
	var u := _place(s,p,Cao.WARLORD,0)
	var model := _card("P1-04")
	s.hand[p] = [_card("M1-07"),_card(Cao.WARLORD)]
	s.graveyard[p] = [model]
	var selection := _action(PrintDuel.activation_options(s,u),"展示手牌或墓地")
	_check(selection.size() == 1 and "P1-04" in str(selection.keys()),"copy only a new fire Three Kingdoms spirit")
	_action(selection,"墓地")
	_check(u.acquired_effects == [model] and model in s.graveyard[p],"learn without moving model")
	_check(PrintDuel.activation_options(s,u).is_empty(),"copy once")
	var enemy := _place(s,1-p,"M1-07",0)
	var before := s.player_hp[1-p]
	var related := s.pending_leave_triggers.size()
	DamageResolver.deal(s,u,1,enemy,false)
	_check(u.temporary_opponent_immunity,"copied Cao general damage trigger")
	_check(s.pending_leave_triggers.size() == related,"ordinary damage does not queue Warlord reflection")
	DamageResolver.deal(s,u,2,enemy,false,true)
	_check(not s.pending_leave_triggers.is_empty(),"combat damage queues reflection")
	_action(PrintDuel.leave_trigger_options(s),"各受到")
	_check(s.player_hp[1-p] == before-2,"damage also affects opposing player")
	_check(enemy.current_dp == enemy.max_dp-2 or enemy.card_data in s.graveyard[1-p],"damage affects opposing spirit")
	s.current_phase = Enums.Phase.END_EFFECTS
	s.pending_leave_triggers.clear()
	s.complete_end_effects()
	_check(u.acquired_effects.is_empty(),"copied effects clear at end of turn")

func _destruction(p: int) -> void:
	var s := _board(p)
	var u := _place(s,p,Cao.WARLORD,0)
	var opponent := _place(s,1-p,"M1-01",0)
	for i in 3: s.deck[p].append(_card("M1-07"))
	for i in 3:
		var substitute := _place(s,p,"P1-15",1,DEF)
		u.current_dp = 0
		s.leave_field(u,s.graveyard[p],opponent,false,true,1-p,true)
		if i < 2:
			_action(PrintDuel.leave_trigger_options(s),"代替")
			_check(s.boards[p].attack_slots[0] == u and u.current_dp == u.max_dp,"save Warlord")
			_check(substitute.card_data in s.graveyard[p] and s.hand[p].size() == i+1,"destroy substitute and draw")
		else:
			_check(u.card_data in s.graveyard[p] and s.boards[p].defense_slots[1] == substitute,"third destruction is not replaced")

func _lethal_and_decline(p: int) -> void:
	var s := _board(p)
	var u := _place(s,p,Cao.WARLORD,0)
	var attacker := _place(s,1-p,"M1-01",0)
	var hp := s.player_hp[1-p]
	_check(DamageResolver.deal(s,u,4,attacker,false,true),"lethal combat hit")
	s.leave_field(u,s.graveyard[p],attacker,false,false,1-p,true)
	_action(PrintDuel.leave_trigger_options(s),"不发动")
	_check(u.card_data in s.graveyard[p] and s.player_hp[1-p] == hp,"lethal hit still offers optional trigger")

func _enchant_substitute(p: int) -> void:
	var s := _board(p)
	var u := _place(s,p,Cao.WARLORD,0)
	var enchant := _card("SP-164")
	preload("res://core/M23Enchants.gd").attach(s,p,enchant,u)
	s.deck[p].append(_card("M1-07"))
	u.current_dp = 0
	s.leave_field(u,s.graveyard[p],null,false,true,1-p)
	_action(PrintDuel.leave_trigger_options(s),"自身结界")
	_check(u.attached_enchantments.is_empty() and enchant in s.graveyard[p],"own enchantment can take the destruction")
	_check(s.boards[p].attack_slots[0] == u and u.current_dp == u.max_dp and s.hand[p].size() == 1,"enchantment replacement saves and draws")

func _run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_search_and_enchant(p)
		_replace_and_shift(p)
		_copy_and_damage(p)
		_destruction(p)
		_lethal_and_decline(p)
		_enchant_substitute(p)
	if _failures == 0: print("PASS SP-162 and SP-163 on both sides")
	quit(1 if _failures else 0)
