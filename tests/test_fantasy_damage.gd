extends SceneTree

const Fantasy := preload("res://core/FantasyDamage.gd")
const Damage := preload("res://core/DamageResolver.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const GUARD := Enums.TargetType.DEFENSE_ZONE
const LIGHT := Enums.Element.LIGHT

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	_no_direct_damage()
	_edison()
	_natural_actions()
	_silver()
	_fantasy_restriction()
	_next_combat()
	_david()
	_hannibal()
	_wusong()
	_alexander()
	_white_tiger()
	_napoleon()
	_continuous_stats()
	_war()
	_davinci()
	_readers()
	_xiaoming()
	_prevention()
	_transfers()
	print("PASS 幻典战灵 · 战斗伤害、代受、防止、同名上限与 AI")
	quit()

func _state() -> GameState:
	var s := GameState.new()
	s.current_turn = 8
	s.current_phase = Enums.Phase.ACTION
	s.print_mode = true
	for p in 2:
		s.mana_zone[p] = [LIGHT,LIGHT,0,1]
		s.deck[p] = [CardDatabase.get_card("M1-06"),CardDatabase.get_card("M1-07")]
	return s

func _unit(s: GameState,id: String,p: int = 0,z: Enums.ZoneType = ATK,i: int = 0) -> UnitInstance:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	var u := UnitInstance.new(c,p,i,z)
	assert(s.boards[p].place_unit(u,z,i),id)
	return u

func _fight(s: GameState, u: UnitInstance, target: Enums.TargetType = GUARD) -> Dictionary:
	var state := s.used.duplicate()
	var preview := CombatResolver.preview_attack(s,u,target,0)
	assert(preview.success and s.used == state)
	var result := CombatResolver.resolve_combat(s,u,target,0,null,false)
	assert(result.success)
	for key: String in preview:
		assert(preview[key] == result[key],"%s %s 预览 %s 实际 %s" % [u.card_data.id,key,preview[key],result[key]])
	return result

func _no_direct_damage() -> void:
	for id: String in ["M8-20","M8-40","M9-52","G2-133"]:
		var s := _state()
		var u := _unit(s,id)
		u.temporary_unpreventable = true
		assert(_fight(s,u,PLAYER).damage_dealt == 0 and s.player_hp[1] == 30)
		s = _state()
		s.active_player_id = 1
		_unit(s,id,1)
		BattleAI.take_ai_turn(s,1,2)
		assert(s.player_hp[0] == 30,id)
	var s := _state()
	var gao := _unit(s,"M8-20")
	gao.suppress_effects_this_turn()
	assert(not gao.effects_suppressed_this_turn)
	gao.temporary_piercing = true
	_unit(s,"M1-07",1,DEF)
	var r := _fight(s,gao)
	assert(r.damage_to_defender == 7 and r.counter_damage_to_attacker == 0)
	assert(r.defender_destroyed and r.piercing_damage_dealt == 0 and s.player_hp[1] == 30)

func _edison() -> void:
	var s := _state()
	var u := _unit(s,"M9-52")
	s.mana_zone[0] = [LIGHT,LIGHT,0]
	Damage.deal_natural(s,u,1)
	s.mana_zone[0].append(1)
	Damage.deal(s,u,2)
	Fantasy.protect_next(s,u)
	assert(Damage.adjusted_amount(s,u,2) == 0)
	Damage.deal_natural(s,u,1)
	assert(CombatResolver.preview_attack(s,u,PLAYER,0).damage_dealt == 0)
	Damage.deal_natural(s,u,1)
	assert(u.current_dp == 7 and _fight(s,u,PLAYER).damage_dealt == 15)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(Damage.hit(s,1,15,u,true).amount == 0)
	s = _state()
	u = _unit(s,"M9-52",1,DEF)
	var attacker := _unit(s,"M9-09")
	assert(_fight(s,attacker).counter_damage_to_attacker == 0)
	assert(u.current_dp == 6 and attacker.current_dp == 5)

func _queue(s: GameState,source: UnitInstance,target: UnitInstance) -> void:
	var choices := PrintDuel.activation_options(s,source)
	for label: String in choices:
		if target.card_data.card_name not in label: continue
		assert(s.queue_chain_effect(source.owner_id,source.card_data,"field",label,choices[label],s.effect_chain.is_open,source))
		return
	assert(false,"起动目标不可选 %s %s" % [target.card_data.id,choices.keys()])

func _resolve(s: GameState) -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()

func _natural_actions() -> void:
	var s := _state()
	var tesla := _unit(s,"M9-53")
	var edison := _unit(s,"M9-52",0,DEF)
	s.mana_zone[0] = [0,1]
	assert(PrintDuel.activation_options(s,tesla).is_empty())
	s.mana_zone[0].append_array([LIGHT,LIGHT])
	_queue(s,tesla,edison)
	assert(not edison.strikes_first() and not edison.temporary_attack_from_defense)
	_resolve(s)
	assert(edison.current_dp == 7 and edison.strikes_first() and edison.temporary_piercing)
	assert(edison.temporary_attack_from_defense and edison.temporary_magic_resist == 4)
	var spell := CardData.new()
	spell.card_type = Enums.CardType.SPELL
	spell.total_cost = 4
	assert(s.boards[0].immune_to_opponent_magic_effects(edison,spell))
	spell.total_cost = 5
	assert(not s.boards[0].immune_to_opponent_magic_effects(edison,spell))
	assert(PrintDuel.activation_options(s,tesla).is_empty())
	assert(_fight(s,edison,PLAYER).damage_dealt == 15)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not edison.strikes_first() and not edison.temporary_piercing)
	assert(not edison.temporary_attack_from_defense and edison.temporary_magic_resist == 0)
	s = _state()
	tesla = _unit(s,"M9-53")
	var human := _unit(s,"M10-17",1)
	_queue(s,tesla,human)
	s.mana_zone[0].clear()
	_resolve(s)
	assert(human.current_dp == 1)
	s = _state()
	tesla = _unit(s,"M9-53")
	edison = _unit(s,"M9-52",0,ATK,1)
	Fantasy.protect_next(s,edison)
	_queue(s,tesla,edison)
	_resolve(s)
	assert(not edison.strikes_first() and not edison.temporary_piercing)
	assert(_fight(s,edison,PLAYER).damage_dealt == 0)
	s = _state()
	var dai := _unit(s,"M10-19")
	human = _unit(s,"M10-17",0,ATK,1)
	var kraken := _unit(s,"M1-25",1)
	assert(PrintDuel.activation_options(s,dai).is_empty())
	s.mana_zone[0].append(Enums.Element.WIND)
	_queue(s,dai,human)
	_resolve(s)
	assert(human.current_dp == 5 and human.cannot_be_moved_by_card_effect_this_turn)
	assert(s.begin_priority_window(1))
	for label: String in PrintDuel.activation_options(s,kraken):
		assert(human.card_data.card_name not in label)
	s.finish_chain_resolution()
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not human.cannot_be_moved_by_card_effect_this_turn)
	s = _state()
	dai = _unit(s,"M10-19")
	s.mana_zone[0].append(Enums.Element.WIND)
	human = _unit(s,"M10-17",1)
	_queue(s,dai,human)
	assert(s.leave_field(human,s.hand[1]))
	var replacement := _unit(s,"M10-17",1)
	_resolve(s)
	assert(replacement.current_dp == 7 and not replacement.cannot_be_moved_by_card_effect_this_turn)
	assert(PrintDuel.activation_options(s,dai).is_empty())

func _war() -> void:
	var s := _state()
	var war := _unit(s,"G2-133")
	var low := _unit(s,"M1-07",1,DEF)
	var high := _unit(s,"M10-17",1)
	high.face_down = true
	assert(CombatResolver.preview_attack(s,war,GUARD,0).damage_to_defender == 0)
	assert(not Damage.deal(s,low,3,war) and low.current_dp == 3)
	high.face_down = false
	s.mana_zone[0] = [LIGHT]
	assert(CombatResolver.preview_attack(s,war,GUARD,0).piercing_damage_dealt == 0)
	s.mana_zone[0].append(LIGHT)
	var r := _fight(s,war)
	assert(r.damage_to_defender == 13 and r.piercing_damage_dealt == 10 and s.player_hp[1] == 20)
	s = _state()
	war = _unit(s,"G2-133",0,DEF)
	s.boards[1].magic_slots[0] = CardData.new()
	s.boards[1].magic_slots[0].total_cost = 5
	assert(_fight(s,war,PLAYER).damage_dealt == 13)
	s = _state()
	_unit(s,"G2-133",1,DEF)
	assert(_fight(s,_unit(s,"M1-06")).counter_damage_to_attacker == 0)

func _silver() -> void:
	var s := _state()
	var silver := _unit(s,"6TH-02")
	var target := _unit(s,"M9-09",1,DEF)
	s.active_player_id = 1
	assert(s.begin_priority_window(0))
	assert(PrintDuel.activation_options(s,silver).is_empty())
	s.finish_chain_resolution()
	s.active_player_id = 0
	_queue(s,silver,target)
	assert(silver.current_ap == 8 and target.current_ap == 3)
	_resolve(s)
	assert(silver.current_ap == 8 and target.current_ap == -7 and target.effects_suppressed_this_turn)
	assert(s.player_hp[1] == 30 and PrintDuel.activation_options(s,silver).is_empty())
	var r := _fight(s,silver)
	assert(r.defender_destroyed and r.piercing_damage_dealt == 3)
	assert(r.damage_to_defending_player == 13 and s.player_hp[1] == 17)
	s = _state()
	silver = _unit(s,"6TH-02")
	target = _unit(s,"M9-09",1,DEF)
	var other := _unit(s,"M10-17",0,ATK,1)
	_queue(s,silver,target)
	_resolve(s)
	assert(_fight(s,other).defender_destroyed and s.player_hp[1] == 30)
	_unit(s,"M9-09",1,DEF)
	assert(_fight(s,silver).damage_to_defending_player == 3 and s.player_hp[1] == 27)
	s = _state()
	silver = _unit(s,"6TH-02")
	target = _unit(s,"M9-09",1,DEF)
	_queue(s,silver,target)
	_resolve(s)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not target.effects_suppressed_this_turn and target.current_ap == 3)
	assert(Fantasy.destruction_damage(s,silver,target) == 0)

func _fantasy_restriction() -> void:
	var s := _state()
	s.extra_deck[0] = [CardDatabase.get_card("SP-105")]
	var tesla := _unit(s,"M9-53")
	var ally := _unit(s,"M9-52",0,ATK,1)
	var enemy := _unit(s,"M10-17",1)
	_queue(s,tesla,ally)
	_resolve(s)
	assert(not ally.strikes_first() and CombatResolver.preview_attack(s,ally,PLAYER,0).damage_dealt == 0)
	assert(not Damage.deal(s,ally,6,tesla) and ally.current_dp == 7)
	assert(not Damage.deal(s,enemy,3,tesla) and enemy.current_dp == 4)
	assert(not Damage.deal(s,ally,4,enemy) and ally.current_dp == 5)

func _next_combat() -> void:
	var s := _state()
	var u := _unit(s,"M9-14")
	s.used["M9-14:bonus:%d" % u.get_instance_id()] = true
	u.temporary_max_attacks_per_turn = 2
	_unit(s,"M9-09",1,DEF)
	var r := _fight(s,u)
	assert(r.damage_to_defender == 20 and r.piercing_damage_dealt == 15 and s.player_hp[1] == 15)
	assert(_fight(s,u,PLAYER).damage_dealt == 10 and s.player_hp[1] == 5)
	s = _state()
	u = _unit(s,"M9-14",1,DEF)
	s.used["M9-14:bonus:%d" % u.get_instance_id()] = true
	assert(_fight(s,_unit(s,"M9-09")).counter_damage_to_attacker == 20)
	assert(not s.used.has("M9-14:bonus:%d" % u.get_instance_id()))

func _davinci() -> void:
	var s := _state()
	var davinci := _unit(s,"M8-60")
	_unit(s,"M10-17",1,DEF)
	var r := _fight(s,davinci)
	assert(r.damage_to_defender == 14 and r.piercing_damage_dealt == 7 and r.counter_damage_to_attacker == 0)
	s = _state()
	var human := _unit(s,"M10-17")
	_unit(s,"M8-60",1,DEF)
	assert(_fight(s,human).counter_damage_to_attacker == 14)
	s = _state()
	davinci = _unit(s,"M8-60")
	_unit(s,"M9-09",1,DEF)
	assert(_fight(s,davinci).damage_to_defender == 4)

func _david() -> void:
	var s := _state()
	var war := _unit(s,"G2-133",0,DEF)
	var david := _unit(s,"M9-25",1)
	war.temporary_attack_from_defense = true
	assert(not CombatResolver.preview_attack(s,war,PLAYER,0).success)
	david.face_down = true
	assert(CombatResolver.preview_attack(s,war,PLAYER,0).success)
	david.face_down = false
	david.suppress_effects_this_turn()
	assert(CombatResolver.preview_attack(s,war,PLAYER,0).success)
	s = _state()
	war = _unit(s,"G2-133")
	_unit(s,"M9-25",1)
	_unit(s,"M1-04",1,DEF)
	war.temporary_piercing = true
	war.temporary_first_strike = true
	var r := _fight(s,war)
	assert(r.damage_to_defender == 13 and r.counter_damage_to_attacker == 3)
	assert(r.piercing_damage_dealt == 0 and s.player_hp[1] == 30)
	s = _state()
	var gao := _unit(s,"M8-20")
	_unit(s,"M9-25",1)
	_unit(s,"M1-04",1,DEF)
	assert(_fight(s,gao).counter_damage_to_attacker == 0)

func _hannibal() -> void:
	var s := _state()
	var dark := Enums.Element.DARK
	var hannibal := _unit(s,"M10-54")
	var hero := _unit(s,"M10-11",0,DEF)
	_unit(s,"M10-17",1,DEF)
	s.mana_zone[0] = [dark]
	assert(not CombatResolver.preview_attack(s,hero,GUARD,0).success)
	assert(Damage.adjusted_amount(s,hannibal,4,null,true) == 4)
	s.mana_zone[0].append(dark)
	var war := _unit(s,"G2-133",0,DEF,1)
	assert(not ActionValidator.has_advance(s,war))
	s.mana_zone[0].append_array([LIGHT,LIGHT])
	assert(ActionValidator.has_advance(s,war))
	assert(not CombatResolver.preview_attack(s,hero,PLAYER,0).success)
	assert(Damage.adjusted_amount(s,hannibal,4,null,true) == 0)
	assert(Damage.adjusted_amount(s,hannibal,4) == 4)
	assert(_fight(s,hero).counter_damage_to_attacker == 0 and hero.current_dp == 6)
	var valkyrie := _unit(s,"M3-59",0,ATK,1)
	assert(Damage.adjusted_amount(s,valkyrie,3,null,true) == 0)
	s.active_player_id = 1
	assert(Damage.adjusted_amount(s,hero,3,null,true) == 3)
	s = _state()
	s.mana_zone[0] = [dark,dark]
	hannibal = _unit(s,"M10-54")
	var ally := _unit(s,"M1-06",0,ATK,1)
	_unit(s,"M1-04",1,DEF)
	assert(_fight(s,ally).counter_damage_to_attacker == 0)
	s = _state()
	var enemy := _unit(s,"M1-04")
	hannibal = _unit(s,"M10-54",1)
	hero = _unit(s,"M10-11",1,ATK,1)
	assert(hero not in CombatResolver.defense_candidates(s,enemy,PLAYER,0))
	s.mana_zone[1] = [dark,dark]
	assert(hero in CombatResolver.defense_candidates(s,enemy,PLAYER,0))
	hannibal.suppress_effects_this_turn()
	assert(hero not in CombatResolver.defense_candidates(s,enemy,PLAYER,0))
	s = _state()
	s.mana_zone[1] = [dark,dark]
	enemy = _unit(s,"M1-04")
	_unit(s,"M10-54",1)
	hero = _unit(s,"M10-11",1,ATK,1)
	var r := CombatResolver.resolve_combat(s,enemy,PLAYER,0,hero,false)
	assert(r.success and r.target_unit == hero and hero.has_defended_this_turn and hero.current_dp == 3)

func _wusong() -> void:
	for id: String in ["M1-01","M10-12","M1-04"]:
		var s := _state()
		var wu := _unit(s,"M10-03")
		_unit(s,id,1,DEF)
		s.mana_zone[0].clear()
		assert(CombatResolver.preview_attack(s,wu,GUARD,0).damage_to_defender == 5)
		s.mana_zone[0].append(Enums.Element.FIRE)
		var power := 5 if id == "M1-04" else 10
		assert(CombatResolver.preview_attack(s,wu,GUARD,0).damage_to_defender == power)
		assert(wu.current_ap == 5 and wu.current_dp == 5)
		assert(_fight(s,wu).damage_to_defender == power)
		assert(wu.current_ap == power and wu.max_dp == power and wu.current_dp == power)
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
		assert(wu.current_ap == 5 and wu.current_dp == 5)
	var s := _state()
	var wu := _unit(s,"M10-03",1,DEF)
	var r := _fight(s,_unit(s,"M10-12"))
	assert(not r.defender_destroyed and wu.current_dp == 5 and r.counter_damage_to_attacker == 10)

func _readers() -> void:
	for id: String in ["M8-18","M8-34","M8-56","M9-05","M9-24","M9-51","M10-16","M10-53",
			"M11-27","M11-50","M12-17","M12-34","M13-01","M13-36","G2-131","NOID-04","NOID-05"]:
		var s := _state()
		var fr := _unit(s,id,1,DEF)
		assert(fr.current_dp == 6,id)
		var u := _unit(s,"M1-06")
		u.current_ap = 10
		var r := _fight(s,u)
		assert(r.damage_to_defender == 0 and not r.defender_destroyed and fr.current_dp == 6,id)
		assert(r.damage_to_defending_player == 10 and r.piercing_damage_dealt == 0 and s.player_hp[1] == 20,id)
	var s := _state()
	var fr := _unit(s,"M8-18")
	_unit(s,"M9-09",1,DEF)
	assert(_fight(s,fr).damage_to_attacking_player == 3 and s.player_hp[0] == 27 and fr.current_dp == 6)
	s = _state()
	_unit(s,"M8-18",1,DEF)
	assert(_fight(s,_unit(s,"M8-20")).damage_to_defending_player == 0)

func _napoleon() -> void:
	var s := _state()
	s.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER]
	var napoleon := _unit(s,"M10-11")
	var victim := _unit(s,"M1-79",1,DEF)
	assert(CombatResolver.preview_attack(s,napoleon,GUARD,0).damage_to_defender == 3)
	assert(not Fantasy.is_human(s,victim))
	_fight(s,napoleon)
	assert(victim.current_dp == 2 and Fantasy.non_keyword_suppressed(s,victim))
	assert(Fantasy.is_human(s,victim) and "人类" not in victim.card_data.subtypes)
	assert(s.begin_priority_window(1))
	assert(PrintDuel.activation_options(s,victim).is_empty())
	s.finish_chain_resolution()
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not Fantasy.is_human(s,victim) and not Fantasy.non_keyword_suppressed(s,victim))
	assert(not PrintDuel.activation_options(s,victim).is_empty())
	s = _state()
	s.mana_zone[0] = [Enums.Element.WATER]
	_unit(s,"M10-11")
	var davinci := _unit(s,"M8-60",0,ATK,1)
	victim = _unit(s,"M9-09",1,DEF)
	assert(CombatResolver.preview_attack(s,davinci,GUARD,0).damage_to_defender == 4)
	s.mana_zone[0].append(Enums.Element.WATER)
	assert(_fight(s,davinci).damage_to_defender == 14)
	s = _state()
	s.mana_zone[1] = [Enums.Element.WATER,Enums.Element.WATER]
	_unit(s,"M10-11",1,DEF)
	var knight := _unit(s,"M9-30")
	assert(_fight(s,knight).damage_to_defender == 4)
	assert(knight.strikes_first() and Fantasy.is_human(s,knight) and not knight.effects_suppressed_this_turn)

func _continuous_stats() -> void:
	var s := _state()
	var knight := _unit(s,"M9-30")
	var rider := _unit(s,"M9-31",0,DEF)
	assert(Fantasy.combat_stats(s,knight) == Vector2i(6,4))
	rider.face_down = true
	assert(Fantasy.combat_stats(s,knight) == Vector2i(5,4))
	rider.face_down = false
	assert(_fight(s,knight,PLAYER).damage_dealt == 6)
	assert(s.leave_field(rider,s.graveyard[0]))
	Fantasy.sync_stats(s,knight)
	assert(knight.current_ap == 5)
	s = _state()
	s.mana_zone[0] = [Enums.Element.EARTH,Enums.Element.EARTH,0]
	s.mana_zone[1] = [Enums.Element.EARTH,LIGHT,0]
	var caesar := _unit(s,"M9-32")
	assert(Fantasy.combat_stats(s,caesar) == Vector2i(4,4))
	s.mana_zone[0].append(1)
	assert(CombatResolver.preview_attack(s,caesar,PLAYER,0).damage_dealt == 8)
	assert(caesar.current_ap == 4 and caesar.max_dp == 4)
	_unit(s,"M10-17",1,DEF)
	var r := _fight(s,caesar)
	assert(r.damage_to_defender == 8 and r.piercing_damage_dealt == 1)
	assert(not r.attacker_destroyed and caesar.current_dp == 3 and caesar.max_dp == 8)
	s.mana_zone[1].append(LIGHT)
	Fantasy.sync_stats(s,caesar)
	assert(caesar.current_dp == 5 and caesar.max_dp == 10 and caesar.current_ap == 10)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(Fantasy.combat_stats(s,caesar) == Vector2i(10,10))
	s = _state()
	var luban := _unit(s,"M8-38")
	var tesla := _unit(s,"M9-53",0,ATK,1)
	s.mana_zone[0] = [Enums.Element.WIND,Enums.Element.WIND,0,1]
	assert(Fantasy.combat_stats(s,luban) == Vector2i(3,6))
	s.mana_zone[0].append(0)
	assert(_fight(s,luban,PLAYER).damage_dealt == 10)
	assert(luban.current_dp == 10 and Fantasy.combat_stats(s,tesla) == Vector2i(10,10))
	assert(not Damage.deal(s,tesla,9) and tesla.current_dp == 1)
	Fantasy.sync_stats(s,tesla)
	assert(tesla.current_dp == 1 and tesla.max_dp == 10)

func _alexander() -> void:
	var s := _state()
	var dark := Enums.Element.DARK
	var guard := _unit(s,"M9-29",0,DEF)
	var ally := _unit(s,"M1-07")
	var foe := _unit(s,"M10-17",1,DEF)
	s.mana_zone[0] = [dark,dark]
	assert(Damage.adjusted_amount(s,ally,3) == 3)
	s.mana_zone[0] = [dark,0,1]
	assert(Damage.adjusted_amount(s,ally,3) == 3)
	s.mana_zone[0] = [dark,dark,0]
	assert(Damage.adjusted_amount(s,guard,3) == 3)
	guard.face_down = true
	assert(Damage.adjusted_amount(s,ally,3) == 3)
	guard.face_down = false
	assert(Damage.adjusted_amount(s,ally,3) == 0)
	assert(_fight(s,ally).counter_damage_to_attacker == 0 and ally.current_dp == 3)
	s.active_player_id = 1
	s.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE]
	var fireball := CardDatabase.get_card("M1-98")
	s.hand[1] = [fireball]
	assert(PrintDuel.cast(s,1,fireball,ally) and ally.current_dp == 3 and s.graveyard[0].is_empty())
	foe.temporary_unpreventable = true
	assert(Damage.adjusted_amount(s,ally,3,foe) == 3)
	guard.suppress_effects_this_turn()
	assert(Damage.adjusted_amount(s,ally,3) == 3)

func _white_tiger() -> void:
	for restricted: bool in [false,true]:
		var s := _state()
		s.player_hp[0] = 12
		if restricted: s.extra_deck[0] = [CardDatabase.get_card("SP-105")]
		var tiger := _unit(s,"SP-76")
		var victim := _unit(s,"M1-03",1,DEF)
		assert(_fight(s,tiger).defender_destroyed)
		assert(s.removed[1] == [victim.card_data] and s.graveyard[1].is_empty())
		assert(s.player_hp[0] == (12 if restricted else 14))
	var s := _state()
	s.player_hp[1] = 29
	var attacker := _unit(s,"M9-09")
	_unit(s,"SP-76",1,DEF)
	assert(_fight(s,attacker).attacker_destroyed)
	assert(s.removed[0] == [attacker.card_data] and s.player_hp[1] == 30)
	s = _state()
	s.player_hp[0] = 12
	var tiger := _unit(s,"SP-76")
	var vehicle := _unit(s,"M1-25",1,DEF)
	assert(_fight(s,tiger).defender_destroyed)
	assert(s.removed[1].is_empty() and s.graveyard[1] == [vehicle.card_data] and s.player_hp[0] == 12)
	s = _state()
	tiger = _unit(s,"SP-76")
	tiger.suppress_effects_this_turn()
	var victim := _unit(s,"M1-03",1,DEF)
	assert(_fight(s,tiger).defender_destroyed)
	assert(s.removed[1].is_empty() and s.graveyard[1] == [victim.card_data])

func _xiaoming() -> void:
	var s := _state()
	var x := _unit(s,"M13-37")
	x.current_ap = 22
	assert(CombatResolver.preview_attack(s,x,PLAYER,0).damage_dealt == 22)
	Fantasy.limit_xiaoming(s,0)
	x.current_ap = 12
	assert(_fight(s,x,PLAYER).damage_dealt == 12)
	s.leave_field(x,s.graveyard[0])
	x = _unit(s,"M13-37")
	x.current_ap = 10
	Fantasy.limit_xiaoming(s,0)
	_unit(s,"M1-07",1,DEF)
	s.mana_zone[0] = [LIGHT,LIGHT]
	assert(CombatResolver.preview_attack(s,x,GUARD,0).piercing_damage_dealt == 0)
	s.mana_zone[0].append_array([0,0])
	var r := _fight(s,x)
	assert(r.damage_to_defender == 10 and r.piercing_damage_dealt == 3 and s.player_hp[1] == 15)
	assert(Damage.hit(s,1,8,x,true).amount == 0)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(Damage.hit(s,1,20,x,true).amount == 20)

func _prevention() -> void:
	var s := _state()
	var odin := _unit(s,"M12-35")
	var zhao := _unit(s,"M10-17",0,ATK,1)
	_unit(s,"M9-09",1,DEF)
	assert(_fight(s,zhao).counter_damage_to_attacker == 0 and zhao.current_dp == 7)
	assert(Damage.adjusted_amount(s,odin,3,null,true) == 0 and Damage.adjusted_amount(s,odin,3) == 3)
	odin.current_ap = 4
	assert(Damage.adjusted_amount(s,odin,3,null,true) == 3)
	s.active_player_id = 1
	assert(Damage.adjusted_amount(s,zhao,3,null,true) == 3)
	s = _state()
	var she := _unit(s,"SP-29")
	var source := _unit(s,"M9-09",1,DEF)
	assert(_fight(s,she).counter_damage_to_attacker == 0)
	assert(not Damage.deal(s,she,9,source) and she.current_dp == 5)
	source.temporary_unpreventable = true
	assert(not Damage.deal(s,she,2,source) and she.current_dp == 3)
	s = _state()
	she = _unit(s,"SP-29",0,DEF)
	assert(not Damage.deal(s,she,2) and she.current_dp == 3)

func _transfers() -> void:
	var s := _state()
	var receiver := _unit(s,"M10-17",1)
	Fantasy.redirect(s,0,receiver)
	s.apply_damage_to_player(0,2)
	s.apply_damage_to_player(0,3)
	assert(receiver.current_dp == 2 and s.player_hp[0] == 30)
	s.apply_damage_to_player(0,2)
	assert(s.graveyard[1].has(receiver.card_data))
	s.apply_damage_to_player(0,1)
	assert(s.player_hp[0] == 29)
	s = _state()
	var attacker := _unit(s,"M9-09")
	var guard := _unit(s,"M10-17",1,DEF)
	receiver = _unit(s,"M12-35",0,ATK,1)
	Fantasy.redirect(s,guard,receiver)
	assert(_fight(s,attacker).damage_to_defender == 0 and guard.current_dp == 7)
	assert(receiver.current_dp == 8)
	Damage.deal(s,guard,3)
	assert(receiver.current_dp == 5)
	Fantasy.redirect(s,receiver,guard)
	Damage.deal(s,guard,2)
	assert(guard.current_dp == 5 and receiver.current_dp == 5)
	s = _state()
	attacker = _unit(s,"M10-17")
	guard = _unit(s,"M9-09",1,DEF)
	Fantasy.redirect(s,guard,attacker)
	Fantasy.protect_next(s,attacker)
	var r := _fight(s,attacker)
	assert(r.damage_to_defender == 0 and r.counter_damage_to_attacker == 3 and attacker.current_dp == 4)
	assert(guard.current_dp == 5)
