extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		if not _check(p):
			quit(1)
			return
	print("PASS 翼甲辉风 · 双席动态门槛、飞翔目标、跨回合先攻和结界移除")
	quit()

func _put(s: GameState,p: int,id: String,zone: Enums.ZoneType) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,0,zone)
	assert(s.boards[p].place_unit(u,zone,0))
	return u

func _check(p: int) -> bool:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 4
	s.active_player_id = p
	var q := 1-p
	var host := _put(s,p,"M1-65",ATK)
	_put(s,q,"M1-04",DEF)
	_put(s,q,"M1-04",ATK)
	var armor := CardDatabase.get_card("SP-146")
	s.hand[p] = [armor]
	s.mana_zone[p] = [WIND,WIND,FIRE,FIRE]
	var choices := PrintDuel.player_choices(s,p,armor,host)
	assert(choices.size() == 1)
	PrintDuel.resolve(choices.values()[0])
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
	assert(s.boards[p].remove_magic(0) == armor and host.strikes_first())
	host.temporary_first_strike = false
	assert(not host.flies() and not host.strikes_first() and host.current_ap == 1 and host.current_dp == 3)
	assert(ActionValidator.can_declare_attack(s,host,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	return true
