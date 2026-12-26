extends SceneTree

const Responses = preload("res://core/PrintResponse.gd")
const Ambush = preload("res://core/PrintAmbush.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const GUARD := Enums.TargetType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const OKAY := Enums.ActionResult.SUCCESS

func _init() -> void:
	run.call_deferred()

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	for p in 2:
		s.deck[p] = [CardDatabase.get_card("M1-07"),CardDatabase.get_card("M1-03")]
	return s

func plant(s: GameState, id: String, slot: int = 0) -> UnitInstance:
	var c := CardDatabase.get_card(id)
	s.hand[0].append(c)
	assert(PrintDuel.deploy(s,0,c,DEF,slot,true,[],true))
	return s.boards[0].defense_slots[slot]

func pass_both(s: GameState) -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))

func run() -> void:
	CardDatabase.initialize()
	var count := 0
	for card: CardData in CardDatabase.get_all_cards():
		if not card.has_ambush: continue
		assert(card.card_type == Enums.CardType.BATTLE_SPIRIT)
		var s := state()
		s.hand[0] = [card]
		s.mana_zone[0].resize(card.total_cost)
		s.mana_zone[0].fill(Enums.Element.NEUTRAL)
		assert(ActionValidator.can_play_card(s,0,card,ATK,1,true) == OKAY,card.id)
		if not card.element_cost.is_empty():
			assert(ActionValidator.can_play_card(s,0,card,ATK,1) == Enums.ActionResult.FAIL_MANA_INSUFFICIENT,card.id)
		s.mana_zone[0].pop_back()
		assert(ActionValidator.can_play_card(s,0,card,ATK,1,true) == Enums.ActionResult.FAIL_MANA_INSUFFICIENT)
		count += 1
	assert(count >= 29)
	print("PASS total-only placement on %d ambush cards, face-up checks preserved" % count)
	test_guard_and_immunity()
	test_flip_chain()
	test_instant()
	test_combat()
	test_recover()
	test_ai()
	test_generals()
	test_hidden_search()
	test_flip_damage()
	print("PASS ambush, priority, hidden previews, protection, combat and flip gates")
	quit()

func test_guard_and_immunity() -> void:
	var s := state()
	var c := CardDatabase.get_card("P3-S33")
	var ordinary := CardDatabase.get_card("M1-07")
	s.mana_zone[0] = [0,0]
	s.hand[0] = [ordinary,c]
	assert(not PrintDuel.deploy(s,0,ordinary,DEF,2,true,[],true))
	assert(not PrintDuel.deploy(s,0,c,DEF,2))
	var u := plant(s,"P3-S33")
	assert(u.face_down and s.has_summoned_spirit_this_turn and s.mana_zone[0] == [0,0])
	assert(not u.can_attack() and not u.can_defend() and not u.can_receive_stat_modifiers())
	assert(PrintDuel.activation_options(s,u).is_empty() and PrintDuel.entry_options(s,u).is_empty())
	assert(s.boards[0].has_guard_units() and s.boards[0].face_up_units().is_empty())
	assert(not s.boards[0].has_unit_named(c.card_name))
	assert(not s.move_unit(u,ATK,0) and not s.leave_field(u,s.graveyard[0]))
	assert(not DamageResolver.deal(s,u,10) and u.current_dp == c.defense_power)
	assert(PrintDuel.damage_options(s,1,4,false,true,true).is_empty())
	assert(not PrintDuel.deploy(s,0,c,ATK,1,false,[],true))
	s.has_summoned_spirit_this_turn = false
	s.mana_zone[0] = [5,5]
	assert(ActionValidator.can_play_card(s,0,c,DEF,0,true) == Enums.ActionResult.FAIL_ZONE_FULL)
	assert(PrintDuel.deploy(s,0,c,ATK,0))
	s.hand[0].append(c)
	s.has_summoned_spirit_this_turn = false
	assert(not PrintDuel.deploy(s,0,c,ATK,1))
	assert(PrintDuel.deploy(s,0,c,ATK,1,false,[],true))
	s.active_player_id = 1
	s.mana_zone[1] = [0,0,0]
	var spell := CardDatabase.get_card("M1-98")
	s.hand[1] = [spell]
	assert(not PrintDuel.cast(s,1,spell,u) and spell in s.hand[1])
	var attacker := UnitInstance.new(ordinary,1,0,ATK)
	s.boards[1].place_unit(attacker,ATK,0)
	assert(ActionValidator.can_declare_attack(s,attacker,PLAYER,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	assert(ActionValidator.can_declare_attack(s,attacker,Enums.TargetType.ATTACK_ZONE,0) == Enums.ActionResult.FAIL_GUARD_BLOCKED)
	var forecast := CombatResolver.preview_attack(s,attacker,GUARD,0)
	assert(forecast.success and forecast.defender_hidden and not forecast.has("damage_to_defender") and not forecast.has("target_unit"))
	assert(not BattleAI.choose_attack(s,1,2).is_empty() and u.face_down)

func test_flip_chain() -> void:
	var s := state()
	s.mana_zone[0] = [0,0]
	var u := plant(s,"P3-S33")
	assert(not Ambush.can_flip(s,u))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not Ambush.can_flip(s,u))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(Ambush.can_flip(s,u))
	assert(s.begin_priority_window(0))
	assert(not Ambush.can_flip(s,u))
	s.finish_chain_resolution()
	var options := PrintDuel.activation_options(s,u)
	assert(options.has("翻开埋伏"))
	assert(s.queue_chain_effect(0,u.card_data,"field","翻开埋伏",options.values()[0]))
	var response := CardDatabase.get_card("G1-10")
	s.hand[1].append(response)
	s.mana_zone[1] = [0,0,0]
	var actions := PrintDuel.player_choices(s,1,response,null)
	assert(s.queue_chain_effect(1,response,"hand","响应",actions.values()[0],true))
	pass_both(s)
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(u.face_down and s.player_hp[0] == 29)
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(not u.face_down and s.pending_leave_triggers.size() == 1)
	s.finish_chain_resolution()
	var choice: Callable = PrintDuel.leave_trigger_options(s).values()[0]
	var before := s.hand[0].size()
	PrintDuel.resolve(choice)
	PrintDuel.resolve(choice)
	assert(s.hand[0].size() == before + 1 and s.pending_leave_triggers.is_empty())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(u.card_data in s.hand[0])

func test_instant() -> void:
	var s := state()
	s.active_player_id = 1
	s.mana_zone[0] = [1,1,1]
	var c := CardDatabase.get_card("P3-S05")
	s.hand[0] = [c]
	assert(s.begin_priority_window(0))
	var choices: Dictionary = Responses.options(s,0)[c]
	assert(choices.size() == 6)
	var label := str(choices.keys()[0])
	assert(label.begins_with("埋伏盖放") and not EffectChain.public_name(c,label).contains(c.card_name))
	assert(s.queue_chain_effect(0,c,"hand",label,choices[label],true))
	pass_both(s)
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.boards[0].defense_slots[0].face_down and s.spirit_used(0) and not s.spirit_used(1))

func test_combat() -> void:
	for with_earth: bool in [false,true]:
		var s := state()
		s.mana_zone[0] = [0,1,3 if with_earth else 0]
		var target := plant(s,"P3-S29")
		s.active_player_id = 1
		var attacker := UnitInstance.new(CardDatabase.get_card("M1-07"),1,0,ATK)
		s.boards[1].place_unit(attacker,ATK,0)
		var report := CombatResolver.resolve_combat(s,attacker,GUARD,0)
		assert(report.success and not target.face_down and report.counter_damage_to_attacker == 5)
		assert(report.attacker_destroyed and report.defender_destroyed)
		assert(target.card_data in s.graveyard[0] and attacker.card_data in s.graveyard[1])
		var choices := PrintDuel.leave_trigger_options(s)
		if with_earth:
			assert(choices.has("对手 · 6 点伤害"))
			PrintDuel.resolve(choices["对手 · 6 点伤害"])
			assert(s.player_hp[1] == 24)
		else:
			assert(choices.is_empty())

func test_recover() -> void:
	var s := state()
	s.mana_zone[0] = [3,3,3,0,0]
	var u := plant(s,"P3-S28")
	s.current_turn += 2
	Ambush.flip(s,u)
	assert(not u.face_down)
	var shield := CardDatabase.get_card("M2-93")
	s.boards[0].place_magic(shield,0)
	s.boards[0].shield_targets[0] = u
	u.temporary_ap_bonus = 5
	u.current_ap += 5
	u.current_dp -= 4
	u.temporary_piercing = true
	PrintDuel.resolve(PrintDuel.activation_options(s,u).values()[0])
	assert(u.face_down and not Ambush.can_flip(s,u))
	assert(s.boards[0].magic_slots[0] == null and shield in s.graveyard[0])
	assert(not u.temporary_piercing and u.current_ap == u.card_data.attack_power and u.current_dp == u.card_data.defense_power)

func test_ai() -> void:
	var s := state()
	s.mana_zone[0] = [0,0]
	s.has_placed_mana_this_turn = true
	var c := CardDatabase.get_card("P3-S33")
	s.hand[0] = [c]
	var logs: Array[String] = []
	PrintDuel.prepare(s,0,logs,2)
	assert(s.boards[0].defense_slots[0].face_down and c.card_name not in "".join(logs))

func choose(options: Dictionary, text: String) -> Dictionary:
	for label: String in options:
		if text in label: return PrintDuel.resolve(options[label])
	assert(false,"缺少 %s，实际选项 %s" % [text,options.keys()])
	return {}

func reveal(id: String, s: GameState) -> Dictionary:
	s.mana_zone[0] = [0,0,1,1,2,2,3,3,4,4]
	var u := plant(s,id)
	s.current_turn += 2
	Ambush.flip(s,u)
	assert(not u.face_down and s.pending_leave_triggers.size() == 1)
	return PrintDuel.leave_trigger_options(s)

func test_hidden_search() -> void:
	var s := state()
	var a := CardDatabase.get_card("P3-X06")
	var b := CardDatabase.get_card("P3-X07")
	s.deck[0] = [a,b]
	for i in 8: s.deck[0].append(CardDatabase.get_card("M1-01"))
	var outside := CardDatabase.get_card("P3-X18")
	s.deck[0].append(outside)
	var opts := choose(reveal("P3-X16",s),"检视牌库顶十张")
	assert(not opts.has("结束检视并洗牌"))
	opts = choose(opts,a.card_name)
	for label: String in opts:
		assert(outside.card_name not in label and b.card_name not in EffectChain.public_label(label))
	choose(opts,"结束检视并洗牌")
	assert(a not in s.deck[0] and b in s.deck[0] and outside in s.deck[0])
	assert(s.boards[0].face_up_units().size() == 1 and s.pending_leave_triggers.is_empty())
	print("PASS 西游检视至少盖放一张，保密并限于原十张")

func test_generals() -> void:
	var guan := CardDatabase.get_card("P1-21")
	var second := CardDatabase.get_card("P1-20")
	var foe := CardDatabase.get_card("M1-07")
	var spell := CardDatabase.get_card("M2-93")
	var ship := CardDatabase.get_card("P1-31")
	for id: String in ["P3-S01","P3-S13"]:
		var s := state()
		var board := s.boards[1]
		var enemy := UnitInstance.new(foe,1,0,ATK)
		var covered := UnitInstance.new(CardDatabase.get_card("P3-S33"),1,0,DEF)
		covered.face_down = true
		board.place_unit(enemy,ATK,0)
		board.place_unit(covered,DEF,0)
		board.place_magic(spell,0)
		s.graveyard[1] = [foe,ship]
		s.hand[0] = [guan,second,ship]
		var choices := reveal(id,s)
		assert(choices.size() == 11,"只允许两张属性符合的三国战魂")
		choices = choose(choices,guan.card_name)
		assert(choices.size() == 5)
		choices = choose(choices,"结束放置")
		if id == "P3-S01":
			choose(choices,"移出对方")
			assert(s.removed[1] == [spell,foe] and s.graveyard[1] == [ship])
		else:
			choose(choices,"破坏对方")
			assert(board.attack_slots[0] == null and s.graveyard[1].count(foe) == 2)
		assert(board.defense_slots[0] == covered and covered.face_down)
	var fleet := state()
	fleet.hand[0] = [ship]
	fleet.deck[0] = [guan,spell,spell,spell,spell,spell,spell,spell,spell,spell,second]
	var riders := choose(reveal("P3-S07",fleet),"攻击区1")
	assert(not str(riders.keys()).contains(second.card_name))
	assert(choose(riders,"搭载至").is_empty())
	assert(fleet.boards[0].attack_slots[0].mounted_spirits == [guan])
	assert(fleet.deck[0].size() == 10 and second in fleet.deck[0])
	print("PASS 司马懿、诸葛亮最多两次放置及周瑜固定顶十检视")

func test_flip_damage() -> void:
	var s := state()
	var ship := UnitInstance.new(CardDatabase.get_card("P1-31"),1,0,ATK)
	s.boards[1].place_unit(ship,ATK,0)
	var spirit := CardDatabase.get_card("M1-07")
	var spell := CardDatabase.get_card("M1-98")
	s.deck[1] = [spirit,spell,spirit,spell]
	var options := choose(reveal("P3-S08",s),"舍弃")
	assert(s.deck[1] == [spell] and s.graveyard[1] == [spirit,spell,spirit])
	options = choose(options,"火焰伤害")
	assert(ship.current_dp == 1)
	choose(options,"火焰伤害")
	assert(s.graveyard[1].back() == ship.card_data)
	var matching := state()
	matching.hand[1] = [spell]
	matching.boards[1].place_magic(CardDatabase.get_card("M2-93"),0)
	options = choose(reveal("M13-31",matching),"随机舍弃")
	assert(matching.hand[1].is_empty() and matching.graveyard[1] == [spell])
	choose(options,"魔法")
	assert(matching.boards[1].magic_slots[0] == null)
	print("PASS 陆逊按战魂张数逐次伤害，楼都望按弃牌种类选择")
