extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const GUARD := Enums.TargetType.DEFENSE_ZONE
const L := Enums.Element.LIGHT
const D := Enums.Element.DARK
const N := Enums.Element.NEUTRAL

## 反馈原牌表。卡组码与实战共用相同编号和数量，不新建玩家存档。
static func example() -> Dictionary:
	var main := []
	var extra := []
	for id: String in ["M8-100","G1-77","M3-96","S11-C03","S11-C06","S12-C03","G1-52","G1-78",
		"S11-C00","M6-92","S11-C02","S11-C07","M2-54","QX-47","FH-104","S9-111","S12-C04","S12-C05"]:
		for i in int({"M6-92":2,"QX-47":2,"FH-104":1}.get(id,3)): main.append(id)
	for id: String in ["MS-DARK","MS-LIGHT","SP-47","SP-48"]:
		for i in 3: extra.append(id)
	return {"main":main,"extra":extra}

func _initialize() -> void:
	CardDatabase.initialize()
	_deck()
	_runes()
	_unlimited_magic()
	_magic_actions()
	_omni_single_choice()
	_shift_forbidden_name()
	_extra_demons()
	_extra_spells()
	_battle()
	_draw_and_search()
	_axe()
	_pending_targets()
	_practice()
	_cross_zone()
	print("PASS rune deck (50+12), placements, materials, combat, chains and searches")
	quit()

func card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c,id)
	return c

func state(mana: Array = [L,L,L,D,D,D]) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	for p in 2:
		s.mana_zone[p] = mana.duplicate()
		for id: String in ["G1-52","M8-100","S11-C02","S11-C03","S11-C06","S11-C07"]: s.deck[p].append(card(id))
	return s

func unit(s: GameState, p: int, id: String, i: int = 0, z: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(card(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func pick(options: Dictionary, text: String = "") -> Callable:
	for label: String in options:
		if text.is_empty() or text in label: return options[label]
	assert(false,"%s missing from %s" % [text,options.keys()])
	return Callable()

func step(options: Dictionary, text: String = "") -> Dictionary:
	return PrintDuel.resolve(pick(options,text))

func hand(s: GameState, id: String, p: int = 0) -> Dictionary:
	var c := card(id)
	s.hand[p].append(c)
	return PrintDuel.player_choices(s,p,c,null)

func extra(s: GameState, id: String, p: int = 0) -> Dictionary:
	return PrintDuel.zone_activation_options(s,p,card(id),"extra")

func cast(s: GameState, id: String, label: String = "") -> Dictionary:
	return step(hand(s,id),label)

func resolve_link(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	return PrintDuel.resolve(s.pop_chain_effect().effect)

func _deck() -> void:
	var data := example()
	assert(data.main.size() == 50 and data.extra.size() == 12)
	var validation := DeckManager.validate_deck(data.main,data.extra)
	assert(validation.is_legal,str(validation.errors))
	var saved := DeckManager.import_deck_from_code(DeckManager.export_deck_to_code("符文与堕天使",data.main,data.extra))
	assert(saved.success and saved.main == data.main and saved.extra == data.extra)
	var a := card("SP-47")
	var b := card("SP-48")
	assert(a.total_cost == 5 and a.attack_power == 4 and a.defense_power == 6 and a.has_piercing and a.primary_element == D)
	assert(b.total_cost == 7 and b.attack_power == 0 and b.defense_power == 8 and b.first_strike and b.magic_resist == 3 and b.primary_element == L)
	for c: CardData in [a,b]:
		assert(c.is_extra_deck and c.is_unique_on_field and "堕天使" in c.subtypes and "天使" not in c.subtypes)
		assert(not CardEffectRuntime.has_card_rules(c))
	for id: String in data.main:
		if Magic.is_spell(card(id)): assert(PrintDuel.has_menu(card(id)),id)

func _runes() -> void:
	var s := state()
	var b := s.boards[0]
	var shield := card("S11-C07")
	assert(hand(s,"S11-C07").size() == 1)
	assert(s.queue_chain_effect(0,shield,"hand","天极星",pick(PrintDuel.player_choices(s,0,shield,null),"部署")))
	assert(b.magic_count() == 0 and s.hand[0].is_empty())
	resolve_link(s)
	assert(s.complete_chain_card() == shield)
	s.finish_chain_resolution()
	assert(b.magic_slots[0] == shield)
	cast(s,"S11-C07")
	cast(s,"S11-C02")
	assert(hand(s,"S11-C02").is_empty())
	assert(hand(s,"S11-C03").is_empty() and hand(s,"S11-C06").is_empty())
	var u := unit(s,0,"M2-54")
	var opponent := unit(s,1,"S12-C03")
	var vehicle := unit(s,0,"M1-10",1)
	assert(b.shield_value_for(u) == 5 and b.shield_value_for(vehicle) == 0)
	assert(s.boards[1].shield_value_for(opponent) == 0)
	var attach := PrintDuel.player_choices(s,0,card("S11-C06"),null)
	assert(attach.size() == 2)
	step(attach,"对方")
	assert(Magic.entries(s,0).size() == 4 and opponent.attached_enchantments.size() == 1)
	assert(hand(s,"S11-C06").is_empty())
	assert(DamageResolver.adjusted_amount(s,opponent,4) == 0)
	assert(DamageResolver.adjusted_amount(s,opponent,4,null,true) == 4)
	assert(DamageResolver.hit(s,opponent,4,null,false,false,true).amount == 4)
	assert(DamageResolver.adjusted_amount(s,u,6) == 1)
	b.remove_magic(0)
	assert(b.shield_value_for(u) == 4)
	s.leave_field(opponent,s.graveyard[1])
	assert(card("S11-C06") in s.graveyard[0] and opponent.attached_enchantments.is_empty())
	var resistant := unit(s,1,"SP-48")
	assert(not PrintDuel.player_choices(s,0,card("S11-C03"),resistant).size())
	s = state([D,D,D])
	assert(hand(s,"S11-C07").is_empty() and hand(s,"S11-C02").size() == 1)
	cast(s,"S11-C02")
	assert(PrintDuel.player_choices(s,0,card("S11-C02"),null).is_empty())

func _unlimited_magic() -> void:
	var s := state()
	var b := s.boards[0]
	for i in 3: cast(s,"S11-C07")
	var count := b.magic_slots.size()
	var charm := card("S11-C02")
	s.hand[0] = [charm,card("M6-92")]
	for i in 8:
		assert(PrintDuel.player_choices(s,0,charm,null).size() == 1)
		assert(b.magic_slots.size() == count and b.magic_generation.size() == count)
	# 第四和第五张在同一条连锁中宣言，后入链者先放置。
	var first := PrintDuel.player_choices(s,0,charm,null)
	assert(s.queue_chain_effect(0,charm,"hand","魅惑",pick(first)))
	assert(not s.pass_response_priority(1))
	var instant := card("M6-92")
	var reply: Dictionary = Responses.options(s,0)[instant]
	assert(s.queue_chain_effect(0,instant,"hand","铁骨",pick(reply),true))
	assert(b.magic_count() == 3 and s.hand[0].is_empty())
	resolve_link(s)
	assert(s.complete_chain_card() == instant and b.magic_slots[3] == instant)
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(s.complete_chain_card() == charm and b.magic_slots[4] == charm)
	s.finish_chain_resolution()
	assert(hand(s,"S11-C02").is_empty() and b.magic_count() == 5)
	var host := unit(s,0,"M2-54")
	var rival := unit(s,1,"S12-C03")
	assert(b.shield_value_for(host) == 6)
	assert(not PrintDuel.zone_activation_options(s,0,charm,"field").is_empty())
	var generation := b.magic_generation[4]
	assert(b.remove_magic(1) == card("S11-C07") and b.shield_value_for(host) == 5)
	cast(s,"M8-100")
	assert(b.matches_magic(4,charm,generation) and b.magic_slots[1] == card("M8-100"))
	assert(Magic.overview(s,0).spells[0].index == 1)
	cast(s,"S11-C03","对方")
	var view := Magic.overview(s,0)
	assert(view.spells.size() == 5 and view.attached.size() == 1)
	assert(rival.card_data.card_name in view.attached[0].binding and Magic.overview(s,1).attached.is_empty())
	assert(b.add_magic(card("M14-70")) and b.magic_effect_target(5) == null)
	assert(Magic.overview(s,0).spells[0].card.id == "M14-70")
	s.mana_zone[0] = [Enums.Element.WIND,Enums.Element.WIND,N,N]
	var back := hand(s,"M1-117")
	# 五张可指定的独立魔法，加己方挂在对方身上的结界。圣域仍不能选。
	assert(back.size() == 6)
	assert(pick(back,"己方结界于对方攻1").is_valid())
	for title: String in back:
		assert(card("M14-70").card_name not in title)
	var stale := pick(back,"己方5")
	assert(b.remove_magic(4) == charm and b.add_magic(charm))
	PrintDuel.resolve(stale)
	assert(b.magic_slots[4] == charm and not b.matches_magic(4,charm,generation))
	cast(s,"M1-117","己方5")
	assert(b.magic_slots[4] == null and s.deck[0].back() == charm and b.magic_count() == 5)
	# 魔法区可继续增长，攻防位置和命运之海的限制不变。
	s = state()
	b = s.boards[0]
	for i in 80: assert(b.add_magic(card("M6-92")))
	assert(b.magic_count() == 80 and Magic.overview(s,0).spells[79].index == 0)
	assert(not b.is_slot_empty(ATK,3) and not b.is_slot_empty(DEF,3))
	s.extra_deck[0] = [card("M11-80")]
	assert(extra(s,"M11-80").is_empty() and not PrintDuel.activate_destiny_sea(s,0))
	for i in 80: assert(b.remove_magic(i) == card("M6-92"))
	assert(extra(s,"M11-80").size() == 1 and PrintDuel.activate_destiny_sea(s,0))
	assert(not b.add_magic(charm) and hand(s,"S11-C07").is_empty())

func _magic_actions() -> void:
	var s := state()
	cast(s,"S11-C02")
	cast(s,"M8-100")
	assert(s.begin_priority_window(0))
	assert(Responses.activated_effect_options(s,0).is_empty())
	var first := unit(s,1,"S12-C03")
	var second := unit(s,1,"S12-C04",1)
	var opts := CardEffectRuntime.magic_activation_options(s,0,0,card("S11-C02"))
	assert(opts.size() == 2)
	assert(s.queue_chain_effect(0,card("S11-C02"),"magic","魅惑",pick(opts,"攻2")))
	s.boards[0].remove_magic(0)
	resolve_link(s)
	s.finish_chain_resolution()
	assert(first.current_ap == 3 and second.current_ap == 1 and second.temporary_ap_bonus == -3)
	cast(s,"S11-C02")
	opts = CardEffectRuntime.magic_activation_options(s,0,0,card("S11-C02"))
	assert(s.queue_chain_effect(0,card("S11-C02"),"magic","魅惑",pick(opts,"攻2")))
	s.leave_field(second,s.graveyard[1])
	resolve_link(s)
	s.finish_chain_resolution()
	assert(first.current_ap == 3 and CardEffectRuntime.magic_activation_options(s,0,0,card("S11-C02")).is_empty())
	s.hand[0] = [card("S11-C03"),card("S11-C06"),card("S12-C04")]
	opts = CardEffectRuntime.magic_activation_options(s,0,1,card("M8-100"))
	assert(opts.size() == 1 and s.queue_chain_effect(0,card("M8-100"),"magic","全能",pick(opts)))
	s.hand[0].erase(card("S11-C03"))
	var follow := resolve_link(s)
	assert(follow.size() == 1)
	step(follow,"星空圣盾")
	s.finish_chain_resolution()
	assert(s.hand[0] == [card("S12-C04"),card("G1-52")] and s.deck[0].back() == card("S11-C06"))
	assert(CardEffectRuntime.magic_activation_options(s,0,1,card("M8-100")).is_empty())
	var cruel := unit(s,0,"M2-54")
	cast(s,"S11-C07")
	step(PrintDuel.activation_options(s,cruel),"对方玩家")
	assert(s.player_hp == [30,26] and cruel.card_data in s.graveyard[0])

func _omni_single_choice() -> void:
	var omni := card("M8-100")
	var absorb := card("S11-C03")
	var aegis := card("S11-C06")
	var d1 := card("G1-52")
	var d2 := card("G1-78")
	for pair: Array in [[absorb, absorb, "手牌1", absorb], [absorb, aegis, "手牌2", aegis]]:
		var s := state()
		cast(s, "M8-100")
		s.deck[0] = [d1, d2]
		s.hand[0] = [pair[0], pair[1]]
		var opts := CardEffectRuntime.magic_activation_options(s, 0, 0, omni)
		assert(s.queue_chain_effect(0, omni, "magic", "全能单选", pick(opts, "回卡组底")))
		var choices := resolve_link(s)
		assert(choices.size() == 2)
		var first_key := str(pair[2])
		var chosen := pick(choices, first_key)
		var sibling := pick(choices, "手牌2" if first_key == "手牌1" else "手牌1")
		PrintDuel.resolve(chosen)
		PrintDuel.resolve(chosen)
		PrintDuel.resolve(sibling)
		s.finish_chain_resolution()
		assert(s.hand[0] == [absorb, d1] and s.deck[0] == [d2, pair[3]])

func _shift_forbidden_name() -> void:
	var c4 := card("S12-C04")
	var axe := card("QX-47")
	var absorb := card("S11-C03")
	var s := state()
	var host := unit(s, 0, "S12-C03", 0, ATK)
	PrintDuel.attach_arm(host, axe)
	s.active_player_id = 1
	step(hand(s, "S11-C03", 1), "对方攻1")
	s.active_player_id = 0
	s.hand[0] = [c4]
	# 禁名在选项产生后生效，取消变幻并保留双方所有牌。
	var cached := Shift.choices(s, 0, c4)
	assert(cached.size() == 1)
	s.boards[0].forbidden_names[c4.card_name] = true
	assert(step(cached).is_empty())
	assert(s.boards[0].attack_slots[0] == host and s.hand[0] == [c4] and not s.shift_used(0))
	assert(host.attached_arms.size() == 1 and host.attached_arms[0].card == axe)
	assert(host.attached_enchantments.size() == 1 and host.attached_enchantments[0].card == absorb)
	assert(s.graveyard[0].is_empty() and s.graveyard[1].is_empty())
	# 封锁期间无选项，解除后正常继承武装与结界。
	assert(Shift.choices(s, 0, c4).is_empty())
	s.boards[0].forbidden_names.erase(c4.card_name)
	step(Shift.choices(s, 0, c4))
	var changed: UnitInstance = s.boards[0].attack_slots[0]
	assert(changed != host and changed.card_data == c4 and s.hand[0] == [card("S12-C03")])
	assert(changed.attached_arms.size() == 1 and changed.attached_enchantments.size() == 1)

func _extra_demons() -> void:
	var s := state([D,D,L,N])
	var a := card("SP-47")
	var demon := card("S12-C03")
	s.extra_deck[0] = [a,a]
	s.hand[0] = [demon,card("G1-78"),demon,demon]
	assert(not ActionValidator.check_mana_threshold(a,s.mana_zone[0]))
	assert(s.begin_priority_window(1) and not s.pass_response_priority(1))
	var possible := Responses.activated_effect_options(s,0)
	assert(possible.filter(func(e: Dictionary) -> bool: return e.card == a).size() == 1)
	var first := extra(s,"SP-47")
	assert(first.size() == 3)
	assert(not s.queue_chain_effect(0,a,"extra","非法入链",pick(first)))
	var second := step(first,"手牌3")
	assert(second.size() == 2 and s.hand[0].size() == 4)
	var slots := step(step(second,"手牌4"))
	assert(slots.size() == 6 and s.removed[0].is_empty() and s.effect_chain.consecutive_passes == 1)
	var finish := pick(slots,"防守区3")
	s.mana_zone[0] = [D,L,L,L]
	PrintDuel.resolve(finish)
	assert(s.hand[0].size() == 4 and s.removed[0].is_empty())
	s.mana_zone[0] = [D,D,L,N]
	finish = pick(step(step(step(extra(s,"SP-47")))),"防守区3")
	PrintDuel.resolve(finish)
	PrintDuel.resolve(finish)
	assert(s.boards[0].defense_slots[2].card_data == a and s.extra_deck[0] == [a])
	assert(s.hand[0] == [card("G1-78")] and s.removed[0] == [demon,demon,demon])
	assert(s.pending_leave_triggers.size() == 3 and s.mana_zone[0] == [D,D,L,N] and not s.spirit_used(0))
	assert(s.has_priority(0) and s.effect_chain.consecutive_passes == 0 and s.effect_chain.items.is_empty())
	for i in 3: step(PrintDuel.leave_trigger_options(s),"抽2")
	assert(s.hand[0].size() == 7 and s.deck[0].is_empty())
	s.hand[0] = [demon,demon,demon]
	assert(extra(s,"SP-47").is_empty())
	s = state([D,D,L,N])
	s.extra_deck[0] = [a]
	s.hand[0] = [demon,demon]
	s.graveyard[0] = [card("S12-C05")]
	for i in 3:
		unit(s,0,"M1-01",i,ATK)
		unit(s,0,"S12-C04" if i == 1 else "M1-01",i,DEF)
	s.has_summoned_spirit_this_turn = true
	var last := step(step(extra(s,"SP-47"),"墓地"),"手牌")
	assert(last.size() == 1)
	slots = step(last,"防守区2")
	assert(slots.size() == 1)
	step(slots,"防守区2")
	assert(s.boards[0].defense_slots[1].card_data == a and s.spirit_used(0))
	assert(s.pending_leave_triggers.size() == 1 and s.removed[0].size() == 3)

func _extra_spells() -> void:
	var s := state([L,L,D])
	var a := card("SP-48")
	s.extra_deck[0] = [a]
	assert(not ActionValidator.check_mana_threshold(a,s.mana_zone[0]))
	cast(s,"S11-C07")
	cast(s,"M8-100")
	assert(extra(s,"SP-48").is_empty())
	var host := unit(s,1,"S12-C03")
	cast(s,"S11-C03","对方")
	cast(s,"S11-C03","对方")
	assert(host.attached_enchantments.size() == 2 and extra(s,"SP-48").size() == 4)
	var places := step(step(step(extra(s,"SP-48"),"结界1"),"结界2"),"魔法区2")
	assert(s.graveyard[0].is_empty())
	var b := s.boards[0]
	var old := b.remove_magic(1)
	b.place_magic(old,1)
	step(places,"攻击区1")
	assert(s.graveyard[0].is_empty() and s.extra_deck[0] == [a])
	s.mana_zone[0] = [L,D,D]
	assert(extra(s,"SP-48").is_empty())
	s.mana_zone[0] = [L,L,D]
	places = step(step(step(extra(s,"SP-48"),"结界2"),"魔法区2"),"结界1")
	step(places,"攻击区1")
	var angel: UnitInstance = b.attack_slots[0]
	assert(angel.card_data == a and not s.spirit_used(0) and s.mana_zone[0] == [L,L,D])
	assert(host.attached_enchantments.is_empty() and s.graveyard[0].size() == 3 and host in s.boards[1].face_up_units())
	assert(PrintDuel.FantasyDamage.combat_stats(s,angel).x == 0)
	s.mana_zone[0].append(N)
	assert(PrintDuel.FantasyDamage.combat_stats(s,angel).x == 4)
	PrintDuel.FantasyDamage.sync_stats(s,angel)
	s.graveyard[0].pop_front()
	assert(PrintDuel.FantasyDamage.combat_stats(s,angel).x == 3)
	s.leave_field(angel,s.hand[0])
	assert(a in s.removed[0] and a not in s.hand[0])

func _battle() -> void:
	var s := state()
	var a := unit(s,0,"SP-47")
	unit(s,1,"S12-C04",0,DEF)
	unit(s,1,"M2-54",1,DEF)
	var protected := unit(s,1,"S12-C03",2,DEF)
	s.player_hp[0] = 18
	cast(s,"S11-C03","我方")
	var hit := CombatResolver.resolve_combat(s,a,GUARD,1,null,false)
	assert(hit.success and hit.piercing_damage_dealt == 0)
	assert(s.player_hp[0] == 20 and a.current_dp == 3)
	assert(s.pending_leave_triggers.size() == 1)
	var destroy := PrintDuel.leave_trigger_options(s)
	assert(destroy.size() == 2)
	step(destroy,"防1")
	assert(protected in s.boards[1].face_up_units() and card("S12-C04") in s.graveyard[1])
	s = state()
	a = unit(s,0,"SP-47")
	s.player_hp[1] = 22
	s.hand[1] = [card("S11-C03")]
	var pending := CombatResolver.resolve_combat(s,a,PLAYER,0,null,false,true)
	assert(pending.get("awaiting_response",false))
	assert(not s.pass_response_priority(0))
	var absorb := card("S11-C03")
	var actions := Responses.options(s,1)
	assert(actions.has(absorb))
	assert(s.queue_chain_effect(1,absorb,"hand","精气吸取",pick(actions[absorb],"对方"),true))
	resolve_link(s)
	assert(s.complete_chain_card() == absorb)
	s.finish_chain_resolution()
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
	assert(CombatResolver.resume_combat(s).success)
	assert(s.player_hp[1] == 20 and s.pending_leave_triggers.is_empty())
	s = state()
	a = unit(s,0,"SP-47")
	unit(s,1,"M1-01",0,DEF).current_dp = 1
	s.player_hp[0] = 15
	cast(s,"S11-C03","我方")
	cast(s,"S11-C03","我方")
	hit = CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
	assert(hit.piercing_damage_dealt == 3 and s.player_hp[0] == 19)
	s = state()
	a = unit(s,0,"SP-47")
	var defender := unit(s,1,"M2-54",0,DEF)
	s.player_hp[0] = 19
	s.boards[1].place_magic(card("S11-C07"),0)
	cast(s,"S11-C03","我方")
	hit = CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
	assert(hit.damage_to_defender == 0 and s.pending_leave_triggers.is_empty() and s.player_hp[0] == 19)
	assert(not defender.is_destroyed())
	s = state()
	a = unit(s,0,"S12-C04")
	var angel := unit(s,1,"SP-47",0,DEF)
	s.player_hp[0] = 22
	cast(s,"S11-C03","对方")
	hit = CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
	assert(hit.counter_damage_to_attacker == 4 and s.player_hp[0] == 24)
	assert(s.pending_leave_triggers[0].source == angel)
	step(PrintDuel.leave_trigger_options(s),"不发动")

func _draw_and_search() -> void:
	var s := state()
	var graduate := card("S11-C00")
	var counter := card("G1-55")
	s.hand[1] = [counter]
	s.mana_zone[1] = [L,L,N]
	assert(s.queue_chain_effect(0,card("M3-96"),"hand","虚幻",pick(hand(s,"M3-96"))))
	assert(Responses.options(s,1).has(counter))
	assert(resolve_link(s).is_empty())
	s.complete_chain_card()
	s.finish_chain_resolution()
	s = state()
	s.hand[1] = [counter]
	s.mana_zone[1] = [L,L,N]
	s.deck[0].append(card("M8-100"))
	assert(s.queue_chain_effect(0,graduate,"hand","毕业演出",pick(hand(s,"S11-C00"))))
	assert(not Responses.options(s,1).has(counter))
	var pick_four := resolve_link(s)
	assert(pick_four.size() == 5)
	var stale := pick(pick_four,"全能")
	pick_four = PrintDuel.resolve(stale)
	assert(PrintDuel.resolve(stale).is_empty() and pick_four.size() == 4)
	for id: String in ["S11-C03","S11-C02","S11-C07"]: pick_four = step(pick_four,id)
	assert(pick_four.is_empty() and s.hand[0].size() == 4 and s.deck[0].size() == 3)
	assert(s.complete_chain_card() == graduate and s.graveyard[0] == [graduate])
	s.finish_chain_resolution()
	s = state()
	s.deck[0] = [card("S11-C02"),card("S11-C02"),card("G1-52")]
	assert(step(cast(s,"S11-C00")).is_empty() and s.hand[0] == [card("S11-C02")])
	s = state()
	var top := s.deck[0].duplicate()
	var view := cast(s,"G1-52")
	assert(view.size() == 3 and s.hand[0].is_empty() and s.graveyard[0].is_empty())
	var order := step(view,"第2")
	assert(order.size() == 2 and s.hand[0] == [top[1]])
	PrintDuel.resolve(order.values()[1])
	assert(s.deck[0] == [top[3],top[4],top[5],top[2],top[0]] and s.graveyard[0] == [card("G1-52")])
	assert("魅惑" not in EffectChain.public_label(order.keys()[1]))
	s = state()
	cast(s,"G1-78")
	assert(s.hand[0] == [top[2]] and s.graveyard[0] == [top[0],top[1],card("G1-78")])
	cast(s,"G1-77")
	assert(s.player_hp == [27,30] and s.hand[0].size() == 3)
	s = state()
	cast(s,"M3-96")
	assert(s.hand[0].size() == 2)
	cast(s,"M3-96")
	assert(s.hand[0].size() == 3)
	s = state()
	s.deck[0] = [card("M8-100")]
	cast(s,"G1-78")
	assert(not s.is_game_over and s.hand[0].is_empty() and s.deck[0].is_empty())
	s = state()
	s.deck[0] = [card("M8-100"),card("M8-100")]
	cast(s,"G1-78")
	assert(s.is_game_over and s.hand[0].is_empty())
	s = state()
	var expensive := card("S9-111")
	# 826.4：宣言时不要求提前满足「然后」前的 2 张手牌；结算时不足 2 张则不舍弃、不检索直接送墓。
	assert(not hand(s,"S9-111").is_empty())
	s = state()
	cast(s,"S9-111")
	assert(s.hand[0].is_empty() and s.graveyard[0] == [expensive])
	s = state()
	s.hand[0] = [card("S11-C06")]
	cast(s,"S9-111")
	assert(s.hand[0] == [card("S11-C06")] and s.graveyard[0] == [expensive])
	s = state()
	s.hand[0] = [expensive,card("S11-C06"),card("S11-C07")]
	var choose := step(PrintDuel.player_choices(s,0,expensive,null))
	assert(choose.size() == 6 and s.hand[0].is_empty() and s.graveyard[0].size() == 2)
	step(choose,"魅惑")
	assert(s.hand[0] == [card("S11-C02")] and s.graveyard[0].back() == expensive)
	s = state()
	unit(s,0,"SP-48")
	assert(hand(s,"FH-104").is_empty())
	unit(s,0,"M2-54",1)
	unit(s,0,"M2-54",2)
	var grace := step(PrintDuel.player_choices(s,0,card("FH-104"),null))
	assert(grace.size() == 2)
	var discard := step(grace,"抽2")
	step(discard,"未来")
	assert(s.hand[0] == [card("M8-100")] and hand(s,"FH-104").is_empty())

	s = state()
	var angel := unit(s,0,"M2-54")
	var blessing := card("FH-104")
	var play := pick(hand(s,"FH-104"))
	s.hand[0].append(blessing)
	assert(s.queue_chain_effect(0,blessing,"hand","庇护",play))
	assert(not s.pass_response_priority(1))
	assert(not Responses.options(s,0).has(blessing) and not s.queue_chain_effect(0,blessing,"hand","庇护",play,true))
	s.leave_field(angel,s.graveyard[0])
	assert(s.pass_response_priority(0))
	assert(PrintDuel.resolve(s.pop_chain_effect().effect).is_empty() and s.hand[0] == [blessing])
	s.complete_chain_card()
	s.finish_chain_resolution()
	s = state()
	s.player_hp[0] = 3
	cast(s,"G1-77")
	assert(s.is_game_over and s.hand[0].is_empty())

func _axe() -> void:
	var s := state()
	var axe := card("QX-47")
	var a := unit(s,0,"QX-47")
	unit(s,1,"M2-54",0,DEF)
	cast(s,"S11-C07")
	s.boards[1].place_magic(card("S11-C07"),0)
	var hit := CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
	assert(hit.damage_to_defender == 4 and hit.piercing_damage_dealt == 3)
	assert(hit.attacker_destroyed and hit.defender_destroyed and axe in s.graveyard[0])
	assert(s.pending_leave_triggers.is_empty())
	s.graveyard[1].append(axe)
	s.next_turn()
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	assert(s.current_phase == Enums.Phase.END_EFFECTS)
	var back := PrintDuel.leave_trigger_options(s)
	assert(back.size() == 3)
	step(back,"对方墓地")
	assert(s.deck[1].front() == axe and axe in s.graveyard[0] and axe not in s.graveyard[1])
	s.complete_end_effects()
	s = state()
	var host := unit(s,0,"S12-C04")
	a = unit(s,0,"QX-47",1)
	unit(s,1,"M2-54",0,DEF)
	cast(s,"S11-C06","攻2")
	step(PrintDuel.activation_options(s,a),"灵魂武装结界")
	assert(s.graveyard[0] == [card("S11-C06")] and s.boards[0].has_unit_named(axe.card_name))
	assert(not s.boards[0].allows_unit(axe))
	hit = CombatResolver.resolve_combat(s,host,GUARD,0,null,false)
	assert(hit.damage_to_defender == host.card_data.attack_power+2 and hit.piercing_damage_dealt == hit.damage_to_defender-1)
	for own: bool in [true,false]:
		s = state()
		host = unit(s,0,"QX-46")
		s.hand[0] = [axe]
		step(PrintDuel.zone_activation_options(s,0,axe,"hand"),"专用")
		s.graveyard[0].append(axe)
		var source := unit(s,0 if own else 1,"M2-54",1)
		assert(s.leave_field(host,s.graveyard[0],source,false,true))
		if own:
			assert(s.pending_leave_triggers.is_empty() and s.graveyard[0].count(axe) == 2)
		else:
			step(PrintDuel.leave_trigger_options(s),"移回手牌")
			assert(s.hand[0].size() == 1 and s.hand[0][0].id == axe.id and s.graveyard[0][0] == axe)

func _practice() -> void:
	const Check := preload("res://tests/test_precons.gd")
	var data := example()
	for mode: String in [DuelRules.MODERN,DuelRules.CLASSIC]:
		seed(2627)
		var s := GameState.new()
		s.rules = DuelRules.new(mode)
		for id: String in data.extra: s.extra_deck[0].append(card(id))
		PrintDuel.start(s,data.main)
		var initial := Check.inventory(s,0)
		assert(initial.size() == 22)
		for p in 2: s.choose_opening_hand(p,false)
		TurnSteps.pass_start(s)
		while not s.is_game_over and s.current_turn < 100:
			BattleAI.take_ai_turn(s,s.active_player_id)
			assert(Check.inventory(s,0) == initial,"牌表不守恒 %s 第%d回合" % [mode,s.current_turn])
			TurnSteps.end_turn(s)
			TurnSteps.pass_start(s)
		assert(s.is_game_over and s.winner_id in [0,1] and Check.inventory(s,0) == initial)

func _pending_targets() -> void:
	var s := state()
	var c := card("S11-C02")
	cast(s,c.id)
	var enemy := unit(s,1,"S12-C03")
	var axe := card("QX-47")
	PrintDuel.attach_arm(enemy,axe)
	var choices := CardEffectRuntime.magic_activation_options(s,0,0,c)
	assert(s.queue_chain_effect(0,c,"magic","魅惑",pick(choices)))
	s.hand[1] = [card("S12-C04")]
	step(Shift.choices(s,1,card("S12-C04")))
	var changed: UnitInstance = s.boards[1].attack_slots[0]
	assert(changed != enemy and changed.attached_arms.size() == 1 and s.graveyard[1].is_empty())
	resolve_link(s)
	s.finish_chain_resolution()
	assert(changed.current_ap == changed.card_data.attack_power+2-3)
	s = state()
	enemy = unit(s,1,"S12-C03")
	var rune := card("S11-C03")
	assert(s.queue_chain_effect(0,rune,"hand","结界",pick(hand(s,rune.id))))
	s.hand[1] = [card("S12-C04")]
	step(Shift.choices(s,1,card("S12-C04")))
	changed = s.boards[1].attack_slots[0]
	resolve_link(s)
	s.complete_chain_card()
	s.finish_chain_resolution()
	assert(changed != enemy and changed.attached_enchantments[0].card == rune and s.graveyard[0].is_empty())
	s.active_player_id = 1
	var collapse := card("G1-09")
	s.hand[1].append(collapse)
	step(PrintDuel.player_choices(s,1,collapse,null),"精气吸取")
	assert(changed.attached_enchantments.is_empty() and s.graveyard[0] == [rune] and s.hand[1].back() == card("G1-52"))
	s = state()
	unit(s,0,"M2-54")
	cast(s,"M6-92")
	var ops := [{"op":"DESTROY_MAGIC","scope":"ENEMY"}]
	CardEffectRuntime._apply_ops(s,1,null,null,CardEffectRuntime._activation_ops(ops))
	assert(not ops[0].has("by_activation") and s.pending_leave_triggers.size() == 1)
	step(PrintDuel.leave_trigger_options(s),"攻1")
	cast(s,"M6-92")
	CardEffectRuntime._apply_ops(s,1,null,null,ops)
	assert(s.pending_leave_triggers.is_empty() and s.graveyard[0].size() == 2)

func _cross_zone() -> void:
	var s := state()
	var target := unit(s,0,"S12-C03")
	cast(s,"S11-C06")
	s.hand[0].append(card("S12-C04"))
	step(Shift.choices(s,0,card("S12-C04")))
	var replacement: UnitInstance = s.boards[0].attack_slots[0]
	assert(replacement != target and replacement.attached_enchantments.size() == 1)
	assert(DamageResolver.adjusted_amount(s,replacement,3) == 0)
	var rival := unit(s,1,"S12-C05")
	s.hand[1] = [card("S12-C04")]
	assert(s.begin_priority_window(1))
	var choices := PrintDuel.activation_options(s,rival)
	step(choices,"星空圣盾")
	assert(replacement.attached_enchantments.is_empty() and replacement in s.boards[0].face_up_units())
	assert(card("S11-C06") in s.graveyard[0] and s.removed[1] == [card("S12-C04")])
	s = state()
	target = unit(s,0,"S12-C04")
	cast(s,"M6-92")
	cast(s,"M8-100")
	cast(s,"S11-C07")
	s.extra_deck[0] = [card("SP-48")]
	step(step(step(step(extra(s,"SP-48")))),"防守区2")
	# 官网 M6-92 勘误。规则放置不触发。起动式破坏才保护，免疫仅针对对方战魂效果。
	assert(s.pending_leave_triggers.is_empty() and not target.temporary_enemy_spirit_immunity)
	cast(s,"M6-92")
	rival = unit(s,1,"S12-C05")
	s.hand[1] = [card("S12-C03")]
	assert(s.begin_priority_window(1))
	step(PrintDuel.activation_options(s,rival),"猛牛")
	assert(s.pending_leave_triggers.size() == 2)
	step(PrintDuel.leave_trigger_options(s),"抽2")
	step(PrintDuel.leave_trigger_options(s),"攻1")
	assert(target.immune_to_opponent_battle_spirit_effects() and target.allows_effect(1,card("S11-C02")))
