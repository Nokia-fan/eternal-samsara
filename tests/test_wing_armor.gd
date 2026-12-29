extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE
const Magic := preload("res://core/FieldMagic.gd")
const Responses := preload("res://core/PrintResponse.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		for sea in [false,true]:
			if not _check(p,sea):
				quit(1)
				return
		_response(p)
	print("PASS 翼甲辉风 · 双席普通场地与命运之海、瞬间响应、动态门槛、飞翔、跨回合先攻和结界移除")
	quit()

func _put(s: GameState,p: int,id: String,zone: Enums.ZoneType) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,0,zone)
	assert(s.boards[p].place_unit(u,zone,0))
	return u

func _sea(s: GameState,p: int) -> void:
	s.extra_deck[p] = [CardDatabase.get_card("M11-80")]
	assert(PrintDuel.activate_destiny_sea(s,p))
	s.destiny_sea[p].append(CardDatabase.get_card("M1-04"))

func _check(p: int,sea: bool) -> bool:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 4
	s.active_player_id = p
	var q := 1-p
	if sea: _sea(s,p)
	var host := _put(s,p,"M1-65",ATK)
	var enemy := _put(s,q,"M1-04",DEF)
	_put(s,q,"M1-04",ATK)
	var armor := CardDatabase.get_card("SP-146")
	s.hand[p] = [armor]
	s.mana_zone[p] = [WIND,FIRE,FIRE,FIRE]
	assert(PrintDuel.player_choices(s,p,armor,host).is_empty())
	s.mana_zone[p][1] = WIND
	assert(PrintDuel.player_choices(s,p,armor,enemy).is_empty())
	host.face_down = true
	assert(PrintDuel.player_choices(s,p,armor,null).is_empty())
	host.face_down = false
	var choices: Dictionary = Responses.options(s,p,true).get(armor,{})
	assert(choices.size() == 1)
	assert(s.queue_chain_effect(p,armor,"hand",choices.keys()[0],choices.values()[0]))
	_resolve(s,p)
	assert(s.hand[p].is_empty() and s.boards[p].magic_count() == 0)
	var entries := Magic.entries(s,p)
	assert(entries.size() == 1 and entries[0].zone == "enchant" and entries[0].card == armor and entries[0].host == host)
	s.hand[p].append(armor)
	assert(PrintDuel.player_choices(s,p,armor,null).is_empty())
	s.hand[p].clear()
	assert(Vector2i(host.current_ap,host.current_dp) == Vector2i(3,5))
	assert(host.flies() and host.strikes_first())
	assert(ActionValidator.can_declare_attack(s,host,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.SUCCESS)
	assert(ActionValidator.can_declare_attack(s,host,Enums.TargetType.ATTACK_ZONE,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	for i in 2:
		s.mana_zone[p][i] = FIRE
		s.refresh_print_effects()
		assert(host.current_ap == (3 if i == 0 else 1))
	assert(host.current_dp == 3 and host.flies() and host.strikes_first())
	s.mana_zone[p][1] = WIND
	for i in 3: s.refresh_print_effects()
	assert(Vector2i(host.current_ap,host.current_dp) == Vector2i(3,5))
	host.temporary_first_strike = true
	s.deck[q].append(armor)
	s.current_phase = Enums.Phase.END_EFFECTS
	s.complete_end_effects()
	assert(s.current_turn == 5 and not host.temporary_first_strike)
	assert(host.strikes_first())
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	var preview := CombatResolver.preview_attack(s,host,Enums.TargetType.DEFENSE_ZONE,0)
	assert(preview.defender_destroyed and preview.counter_damage_to_attacker == 0)
	host.temporary_first_strike = true
	assert(Magic.destroy(s,p,entries[0]) and host.strikes_first())
	assert(host.attached_enchantments.is_empty() and s.graveyard[p].count(armor) == 1)
	if sea: assert(s.destiny_sea[p] == [CardDatabase.get_card("M1-04")] and s.boards[p].next_magic_slot() == -1)
	host.temporary_first_strike = false
	assert(not host.flies() and not host.strikes_first() and host.current_ap == 1 and host.current_dp == 3)
	assert(ActionValidator.can_declare_attack(s,host,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	return true

func _resolve(s: GameState,p: int) -> void:
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()

func _response(p: int) -> void:
	for removed in [false,true]:
		var s := GameState.new()
		s.print_mode = true
		s.current_phase = Enums.Phase.ACTION
		s.active_player_id = 1-p
		_sea(s,p)
		var host := _put(s,p,"M1-65",DEF)
		var armor := CardDatabase.get_card("SP-146")
		s.hand[p] = [armor]
		s.mana_zone[p] = [WIND,WIND,FIRE,FIRE]
		assert(s.begin_priority_window(p))
		var opts: Dictionary = Responses.options(s,p).get(armor,{})
		assert(opts.size() == 1)
		assert(s.queue_chain_effect(p,armor,"hand",opts.keys()[0],opts.values()[0]))
		if removed:
			s.leave_field(host,s.graveyard[p])
			host = _put(s,p,"M1-65",DEF)
		_resolve(s,p)
		assert(host.flies() == (not removed) and host.strikes_first() == (not removed))
		if not removed: s.leave_field(host,s.graveyard[p])
		assert(s.graveyard[p].count(armor) == 1 and Magic.entries(s,p).is_empty())
