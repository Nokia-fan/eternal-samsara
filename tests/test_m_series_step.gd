extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Damage = preload("res://core/DamageResolver.gd")

func _init() -> void:
	_run.call_deferred()

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 2
	s.active_player_id = 0
	return s

func _unit(s: GameState,id: String,p: int,z: Enums.ZoneType,slot: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,slot,z)
	assert(s.boards[p].place_unit(u,z,slot))
	return u

func _run() -> void:
	CardDatabase.initialize()
	_test_m1_01_buff_and_piercing()
	_test_m1_02_entry_damage()
	_test_m1_03_damage_triggers()
	_test_m1_04_to_07()
	_test_m1_11_special_deploy_and_entry_damage()
	_test_m1_12_to_15()
	_test_m1_09_banishment()
	_test_m1_01_ai_activation()
	print("PASS M-series ordered step M1-01/15")
	quit(0)

func _test_m1_01_buff_and_piercing() -> void:
	var s := _state()
	var chief := _unit(s,"M1-01",0,ATK,0)
	_unit(s,"M1-02",0,DEF,0)
	var enemy := _unit(s,"M1-04",1,DEF,0)
	s.hand[0] = [CardDatabase.get_card("M1-02")]
	var options := PrintDuel.activation_options(s,chief)
	assert(options.size() == 1)
	var follow := PrintDuel.resolve(options.values()[0])
	assert(follow.size() == 1 and not chief.temporary_piercing and chief.current_ap == 3)
	follow = PrintDuel.resolve(follow.values()[0])
	assert(chief.current_ap == 6 and chief.temporary_ap_bonus == 3)
	assert(int(s.used.get("M1-01:lion:%d" % chief.get_instance_id(),0)) == 1 and PrintDuel.activation_options(s,chief).is_empty())
	var piercing_labels: Array[String] = []
	for label: String in follow.keys():
		if label.contains("雄狮盟主"): piercing_labels.append(label)
	assert(piercing_labels.size() == 1)
	PrintDuel.resolve(follow[piercing_labels[0]])
	assert(chief.temporary_piercing)
	var preview := CombatResolver.preview_attack(s,chief,Enums.TargetType.DEFENSE_ZONE,enemy.slot_index)
	assert(preview.success and preview.piercing_damage_dealt == 4)
	s.deck[1] = [CardDatabase.get_card("M1-03")]
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(chief.current_ap == chief.card_data.attack_power)
	assert(chief.temporary_ap_bonus == 0 and not chief.temporary_piercing)

func _test_m1_02_entry_damage() -> void:
	var s := _state()
	var monkey := _unit(s,"M1-02",0,ATK,0)
	var durable_enemy := _unit(s,"M1-03",1,DEF,0)
	var fragile_enemy := _unit(s,"M1-04",1,ATK,0)
	var zodiac_guard := _unit(s,"M1-20",1,DEF,1)
	var saka := _unit(s,"M1-149",1,ATK,1)
	var shown := CardDatabase.get_card("M1-01")
	s.hand[0] = [shown]
	var options := PrintDuel.entry_options(s,monkey)
	assert(options.size() == 2 and options.keys()[-1].begins_with("不发动"))
	var follow := PrintDuel.resolve(options.values()[0])
	assert(durable_enemy.current_dp == 1)
	assert(not s.boards[1].attack_slots.has(fragile_enemy))
	assert(zodiac_guard.current_dp == zodiac_guard.card_data.defense_power and saka.current_dp == saka.card_data.defense_power)
	assert(s.graveyard[1].has(fragile_enemy.card_data))
	assert(s.hand[0].has(shown))
	assert(s.player_hp[0] == 29)
	assert(follow.is_empty())

func _test_m1_03_damage_triggers() -> void:
	var s := _state()
	var guard := _unit(s,"M1-03",0,DEF,0)
	var options := PrintDuel._hit(s,guard,1)
	assert(guard.current_dp == 2 and options.size() == 3)
	var opponent_key := ""
	for label: String in options.keys():
		if label.begins_with("对手玩家"): opponent_key = label
	assert(not opponent_key.is_empty())
	PrintDuel.resolve(options[opponent_key])
	assert(s.player_hp[1] == 29 and s.pending_unit_damage_triggers.is_empty())
	var decline := _state()
	var optional_guard := _unit(decline,"M1-03",0,DEF,0)
	var optional_options := PrintDuel._hit(decline,optional_guard,1)
	for label: String in optional_options.keys():
		if label.begins_with("不发动"): PrintDuel.resolve(optional_options[label])
	assert(decline.player_hp == [30,30] and decline.pending_unit_damage_triggers.is_empty())

	var lethal := _state()
	var doomed := _unit(lethal,"M1-03",0,DEF,0)
	var lethal_options := PrintDuel._hit(lethal,doomed,3)
	assert(not lethal.boards[0].defense_slots.has(doomed))
	assert(lethal.graveyard[0].has(doomed.card_data) and lethal_options.size() == 3)
	var self_key := ""
	for label: String in lethal_options.keys():
		if label.begins_with("己方玩家"): self_key = label
	assert(not self_key.is_empty())
	PrintDuel.resolve(lethal_options[self_key])
	assert(lethal.player_hp[0] == 29)

	var zero := _state()
	var untouched := _unit(zero,"M1-03",0,DEF,0)
	assert(not Damage.deal(zero,untouched,0))
	assert(zero.pending_unit_damage_triggers.is_empty())

	var combat := _state()
	var striker := _unit(combat,"M1-04",0,ATK,0)
	var combat_guard := _unit(combat,"M1-03",1,DEF,0)
	var report := CombatResolver.resolve_combat(combat,striker,Enums.TargetType.DEFENSE_ZONE,0)
	assert(report.success and report.defender_destroyed)
	assert(not combat.boards[1].defense_slots.has(combat_guard))
	PrintDuel.damage_trigger_options(combat,0)
	assert(combat.player_hp[0] == 29 and combat.pending_unit_damage_triggers.is_empty())

	var spell := _state()
	var spell_guard := _unit(spell,"M1-03",0,DEF,0)
	spell.active_player_id = 1
	var lava := CardDatabase.get_card("M1-102")
	spell.hand[1] = [lava]
	spell.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.WATER,Enums.Element.WATER]
	var burn := PrintDuel.player_choices(spell,1,lava,null)
	assert(burn.size() == 1 and "对方防守区" in burn.keys()[0])
	assert(spell.queue_chain_effect(1,lava,"hand",burn.keys()[0],burn.values()[0]))
	assert(not spell.pass_response_priority(0) and spell.pass_response_priority(1))
	PrintDuel.resolve(spell.pop_chain_effect().effect)
	spell.finish_chain_resolution()
	var spell_options := PrintDuel.damage_trigger_options(spell,0)
	assert(spell.hand[1].is_empty() and spell.graveyard[1] == [lava])
	assert(spell.boards[0].defense_slots[0] == null)
	assert(spell.graveyard[0].has(spell_guard.card_data) and spell_options.size() == 3)

func _test_m1_04_to_07() -> void:
	var scout := CardDatabase.get_card("M1-04")
	assert(scout.has_piercing and scout.is_instant and scout.has_flash)
	var s := _state()
	var shaman := _unit(s,"M1-05",0,ATK,0)
	var fire_a := CardDatabase.get_card("M1-01")
	var fire_b := CardDatabase.get_card("M1-02")
	var water := CardDatabase.get_card("M8-72")
	s.deck[0] = [fire_a,water,fire_b]
	var inspect := PrintDuel.entry_options(s,shaman)
	assert(inspect.size() == 2 and inspect.keys()[-1].begins_with("不发动"))
	var search := PrintDuel.resolve(inspect.values()[0])
	assert(search.size() == 2)
	var fire_key := ""
	for label: String in search.keys():
		if label.contains(fire_b.card_name): fire_key = label
	assert(not fire_key.is_empty())
	PrintDuel.resolve(search[fire_key])
	assert(s.graveyard[0].has(fire_b) and not s.deck[0].has(fire_b))
	assert(s.deck[0].has(fire_a) and s.deck[0].has(water))
	var empty_fire := _state()
	var no_fire_shaman := _unit(empty_fire,"M1-05",0,ATK,0)
	empty_fire.deck[0] = [water]
	var no_fire_inspect := PrintDuel.entry_options(empty_fire,no_fire_shaman)
	assert(no_fire_inspect.keys() == inspect.keys())
	assert(PrintDuel.resolve(no_fire_inspect.values()[0]).is_empty() and empty_fire.deck[0] == [water])

	var damage := _state()
	var blade := _unit(damage,"M1-06",0,ATK,0)
	var victim := _unit(damage,"M1-04",1,DEF,0)
	var victims := PrintDuel.entry_options(damage,blade)
	assert(victims.size() == 3 and victims.keys()[-1].begins_with("不发动"))
	for label: String in victims.keys():
		if label.contains(victim.card_data.card_name): PrintDuel.resolve(victims[label])
	assert(damage.graveyard[1].has(victim.card_data))
	var player_burner := _unit(damage,"M1-07",0,ATK,1)
	var player_options := PrintDuel.entry_options(damage,player_burner)
	assert(player_options.size() == 3 and player_options.keys()[-1].begins_with("不发动"))
	for label: String in player_options.keys():
		if label.begins_with("对手"): PrintDuel.resolve(player_options[label])
	assert(damage.player_hp[1] == 27)

func _test_m1_09_banishment() -> void:
	var s := _state()
	var red_beast := _unit(s,"M1-09",0,ATK,0)
	var spirit := _unit(s,"M1-04",1,DEF,0)
	var report := CombatResolver.resolve_combat(s,red_beast,Enums.TargetType.DEFENSE_ZONE,0)
	assert(report.success and report.defender_destroyed and report.attacker_destroyed)
	assert(s.removed[1].has(spirit.card_data) and not s.graveyard[1].has(spirit.card_data))
	assert(s.graveyard[0].has(red_beast.card_data))

	var vehicle_test := _state()
	var second_beast := _unit(vehicle_test,"M1-09",0,ATK,0)
	var vehicle := _unit(vehicle_test,"M1-23",1,DEF,0)
	var vehicle_report := CombatResolver.resolve_combat(vehicle_test,second_beast,Enums.TargetType.DEFENSE_ZONE,0)
	assert(vehicle_report.success and vehicle_report.defender_destroyed)
	assert(vehicle_test.graveyard[1].has(vehicle.card_data) and not vehicle_test.removed[1].has(vehicle.card_data))

func _test_m1_11_special_deploy_and_entry_damage() -> void:
	var unresolved := _state()
	var giant := CardDatabase.get_card("M1-10")
	unresolved.hand[0] = [giant]
	unresolved.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	assert(giant != null and giant.card_type == Enums.CardType.VEHICLE and giant.boarding_trait == "燧族")
	assert(giant.boarding_capacity == 1 and "组群本回合 +2/+2" in PrintDuel.support(giant))
	assert(ActionValidator.can_play_card(unresolved,0,giant,ATK,0) == Enums.ActionResult.SUCCESS)
	assert(ActionValidator.can_play_card(unresolved,0,giant,ATK,0,true) == Enums.ActionResult.FAIL_INVALID_TARGET)

	var s := _state()
	var general := CardDatabase.get_card("M1-11")
	var redflame_ids := ["M1-03","M1-04","M1-05","M1-06"]
	for id: String in redflame_ids: s.graveyard[0].append(CardDatabase.get_card(id))
	s.hand[0] = [general]
	s.has_summoned_spirit_this_turn = true
	assert(ActionValidator.can_play_card(s,0,general,ATK,0) == Enums.ActionResult.SUCCESS)
	var enemy := _unit(s,"M1-04",1,DEF,0)
	var ally := _unit(s,"M1-02",0,DEF,0)
	assert(PrintDuel.deploy(s,0,general,ATK,0,true))
	var general_unit: UnitInstance = s.boards[0].attack_slots[0]
	var options := PrintDuel.entry_options(s,general_unit)
	assert(options.size() == 4 and options.keys()[-1].begins_with("不发动"))
	var enemy_target := ""
	var ally_target := ""
	for label: String in options:
		if label.begins_with("敌方"): enemy_target = label
		if label.contains(ally.card_data.card_name): ally_target = label
	assert(not enemy_target.is_empty() and not ally_target.is_empty())
	PrintDuel.resolve(options[enemy_target])
	assert(not s.boards[1].defense_slots.has(enemy) and s.graveyard[1].has(enemy.card_data))
	PrintDuel.resolve(options[ally_target])
	assert(not s.boards[0].defense_slots.has(ally) and s.graveyard[0].has(ally.card_data))

	var limited := _state()
	limited.hand[0] = [general]
	limited.has_summoned_spirit_this_turn = true
	limited.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	for id: String in redflame_ids.slice(0,3): limited.graveyard[0].append(CardDatabase.get_card(id))
	assert(ActionValidator.can_play_card(limited,0,general,ATK,0) == Enums.ActionResult.FAIL_LIMIT_REACHED)
	limited.has_summoned_spirit_this_turn = false
	assert(ActionValidator.can_play_card(limited,0,general,ATK,0) == Enums.ActionResult.FAIL_MANA_INSUFFICIENT)

	var extra_deploy := _state()
	extra_deploy.hand[0] = [general,CardDatabase.get_card("M1-01")]
	for id: String in redflame_ids: extra_deploy.graveyard[0].append(CardDatabase.get_card(id))
	extra_deploy.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	assert(PrintDuel.deploy(extra_deploy,0,general,ATK,0))
	assert(not extra_deploy.has_summoned_spirit_this_turn)
	assert(PrintDuel.deploy(extra_deploy,0,CardDatabase.get_card("M1-01"),DEF,0))
	assert(extra_deploy.has_summoned_spirit_this_turn)

	var ai := _state()
	ai.active_player_id = 1
	ai.graveyard[1] = [CardDatabase.get_card("M1-03"),CardDatabase.get_card("M1-04"),CardDatabase.get_card("M1-05"),CardDatabase.get_card("M1-06")]
	ai.hand[1] = [general]
	var ai_logs: Array[String] = []
	PrintDuel.prepare(ai,1,ai_logs,1)
	assert(ai.boards[1].attack_slots[0] != null and ai.boards[1].attack_slots[0].card_data == general)
	assert(ai.stones[1].is_empty() and ai.mana_zone[1].is_empty())
	assert(not ai.has_summoned_spirit_this_turn)

func _test_m1_12_to_15() -> void:
	var s := _state()
	var dragon := _unit(s,"M1-12",0,ATK,0)
	var discarded := CardDatabase.get_card("M1-01")
	s.hand[0] = [discarded]
	var player_options := PrintDuel.entry_options(s,dragon)
	assert(player_options.size() == 3 and player_options.keys()[-1].begins_with("不发动"))
	var discard_options := {}
	for label: String in player_options:
		if label.begins_with("对手"): discard_options = PrintDuel.resolve(player_options[label])
	assert(discard_options.size() == 1)
	assert(s.hand[0] == [discarded] and s.player_hp[1] == 30)
	PrintDuel.resolve(discard_options.values()[0])
	assert(s.hand[0].is_empty() and s.graveyard[0].has(discarded))
	assert(s.player_hp[1] == 26)

	var promoted := _state()
	var ascended_dragon := _unit(promoted,"M1-13",0,ATK,0)
	var own_magic := CardDatabase.get_card("M1-100")
	var enemy_magic := CardDatabase.get_card("M1-102")
	promoted.graveyard[0] = [own_magic]
	promoted.graveyard[1] = [enemy_magic]
	var target := _unit(promoted,"M1-04",1,DEF,0)
	var immune := _unit(promoted,"M1-20",1,DEF,1)
	var ally_target := _unit(promoted,"M1-02",0,DEF,0)
	var activation := PrintDuel.activation_options(promoted,ascended_dragon)
	assert(activation.size() == 2)
	var remove_enemy_magic := ""
	for label: String in activation:
		if label.contains(enemy_magic.card_name): remove_enemy_magic = label
	assert(not remove_enemy_magic.is_empty())
	var battle_targets := PrintDuel.resolve(activation[remove_enemy_magic])
	assert(promoted.graveyard[1].has(enemy_magic) and promoted.removed[1].is_empty())
	assert(battle_targets.size() == 3)
	var damage_enemy := ""
	for label: String in battle_targets:
		if label.contains(target.card_data.card_name): damage_enemy = label
		assert(not label.contains(immune.card_data.card_name))
	assert(not damage_enemy.is_empty() and battle_targets.keys().any(func(label: String) -> bool: return label.contains(ally_target.card_data.card_name)))
	PrintDuel.resolve(battle_targets[damage_enemy])
	assert(not promoted.boards[1].defense_slots.has(target) and promoted.removed[1].has(enemy_magic))
	assert(promoted.graveyard[0].has(own_magic) and int(promoted.used.get("M1-13:dragon:%d" % ascended_dragon.get_instance_id(),0)) == 1)
	assert(PrintDuel.activation_options(promoted,ascended_dragon).is_empty())

	var swordsman_state := _state()
	var swordsman := _unit(swordsman_state,"M1-15",0,ATK,0)
	var own_spell := CardDatabase.get_card("M1-100")
	var enemy_spell := CardDatabase.get_card("M1-102")
	swordsman_state.graveyard[0] = [own_spell]
	swordsman_state.graveyard[1] = [enemy_spell]
	var own_unit := _unit(swordsman_state,"M1-02",0,DEF,0)
	var enemy_unit := _unit(swordsman_state,"M1-04",1,DEF,0)
	var immune_unit := _unit(swordsman_state,"M1-20",1,DEF,1)
	swordsman_state.response_player = 1
	assert(PrintDuel.activation_options(swordsman_state,swordsman).is_empty())
	swordsman_state.response_player = -1
	var return_activation := PrintDuel.activation_options(swordsman_state,swordsman)
	assert(return_activation.size() == 1)
	var return_targets := PrintDuel.resolve(return_activation.values()[0])
	assert(return_targets.size() == 3)
	var return_enemy := ""
	for label: String in return_targets:
		if label.contains(enemy_unit.card_data.card_name): return_enemy = label
		assert(not label.contains(immune_unit.card_data.card_name))
	assert(not return_enemy.is_empty() and return_targets.keys().any(func(label: String) -> bool: return label.contains(own_unit.card_data.card_name)))
	PrintDuel.resolve(return_targets[return_enemy])
	assert(swordsman_state.hand[1].has(enemy_unit.card_data))
	assert(swordsman_state.removed[0].has(own_spell) and swordsman_state.graveyard[1].has(enemy_spell))
	assert(int(swordsman_state.used.get("M1-15:dragon:%d" % swordsman.get_instance_id(),0)) == 1)

	var instant := _state()
	var low_sword := _unit(instant,"M1-14",0,ATK,0)
	assert(low_sword.card_data.is_instant)
	var single_player_target := PrintDuel.entry_options(instant,low_sword)
	assert(single_player_target.size() == 3 and single_player_target.keys()[-1].begins_with("不发动"))
	for label: String in single_player_target:
		if label.begins_with("对手"): PrintDuel.resolve(single_player_target[label])
	assert(instant.player_hp[1] == 29)

	var ai_entry := _state()
	ai_entry.active_player_id = 1
	ai_entry.has_placed_mana_this_turn = true
	ai_entry.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	ai_entry.hand[1] = [CardDatabase.get_card("M1-12"),CardDatabase.get_card("M1-01")]
	var ai_entry_logs: Array[String] = []
	PrintDuel.prepare(ai_entry,1,ai_entry_logs,1)
	assert(ai_entry.player_hp[0] == 26 and ai_entry.graveyard[1].has(CardDatabase.get_card("M1-01")))

	var ai_activation := _state()
	ai_activation.active_player_id = 1
	var ai_dragon := _unit(ai_activation,"M1-13",1,ATK,0)
	var ai_spell := CardDatabase.get_card("M1-100")
	ai_activation.graveyard[1] = [ai_spell]
	var ai_victim := _unit(ai_activation,"M1-04",0,DEF,0)
	var ai_activation_logs: Array[String] = []
	PrintDuel.prepare(ai_activation,1,ai_activation_logs,1)
	assert(ai_activation.graveyard[1].is_empty() and ai_activation.removed[1].has(ai_spell))
	assert(not ai_activation.boards[0].defense_slots.has(ai_victim))

	var ai_return := _state()
	ai_return.active_player_id = 1
	_unit(ai_return,"M1-15",1,ATK,0)
	var ai_return_spell := CardDatabase.get_card("M1-100")
	ai_return.graveyard[1] = [ai_return_spell]
	var ai_return_target := _unit(ai_return,"M1-04",0,DEF,0)
	var ai_return_logs: Array[String] = []
	PrintDuel.prepare(ai_return,1,ai_return_logs,1)
	assert(ai_return.hand[0].has(ai_return_target.card_data) and ai_return.removed[1].has(ai_return_spell))

func _test_m1_01_ai_activation() -> void:
	var s := _state()
	var chief := _unit(s,"M1-01",0,ATK,0)
	_unit(s,"M1-02",0,DEF,0)
	_unit(s,"M1-04",1,DEF,0)
	s.hand[0] = [CardDatabase.get_card("M1-02")]
	s.has_placed_mana_this_turn = true
	s.has_summoned_spirit_this_turn = true
	var logs: Array[String] = []
	PrintDuel.prepare(s,0,logs,1)
	assert(chief.current_ap == 6 and chief.temporary_piercing)
	assert(not logs.is_empty())
