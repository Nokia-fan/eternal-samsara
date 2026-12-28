extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

func _initialize() -> void:
	CardDatabase.initialize()
	_types()
	_hand_entry()
	_placed_entry()
	print("PASS 安桃丝实卡、九张普通魔法与传说启航牌类、手牌使用进场及效果放置")
	quit()

func _card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func _types() -> void:
	var c := _card("M4-53")
	assert(c.card_name == "榛树精灵—安桃丝")
	assert(c.card_type == SPIRIT and not c.is_enchant and c.has_flash and c.is_unique_on_field)
	assert(c.total_cost == 1 and c.element_cost.is_empty() and c.attack_power == 0 and c.defense_power == 3)
	for id: String in ["S8-45","S9-46","S7-58","WD-92","S9-90","P1-94","QX-90","MR-74","SP-82"]:
		c = _card(id)
		assert(c.card_type == Enums.CardType.SPELL and not c.is_enchant,id)
	c = _card("FH-91")
	assert(c.card_type == Enums.CardType.CONTINUOUS_SPELL and not c.is_enchant)

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.mana_zone[0] = [Enums.Element.FIRE]
	return s

func _place(s: GameState,p: int,id: String,slot: int) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,slot,ATK)
	assert(s.boards[p].place_unit(u,ATK,slot))
	return u

func _choose(choices: Dictionary, clue: String) -> Callable:
	for label: String in choices:
		if clue in label: return choices[label]
	assert(false,clue+" · "+str(choices.keys()))
	return Callable()

func _hand_entry() -> void:
	var s := _state()
	var hazel := _card("M4-53")
	var root_spell := _card("M1-126")
	var own_spell := _card("M1-121")
	var host := _place(s,1,"M4-52",0)
	_place(s,1,"M1-01",1)
	s.hand[0] = [hazel]
	s.graveyard[0] = [root_spell,own_spell]
	var options: Dictionary = Responses.options(s,0,true)[hazel]
	assert(s.queue_chain_effect(0,hazel,"hand","攻击区 1",options["攻击区 1"]))
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	var enter := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(s.boards[0].attack_slots[0].card_data == hazel)
	assert(enter.size() == 4,str(enter.keys()))
	assert(not "凝云盾 · 结界于对方" in str(enter.keys()))
	PrintDuel.resolve(_choose(enter,"禁锢根须 · 结界于对方"))
	assert(host.attached_enchantments.size() == 1 and host.attached_enchantments[0].card == root_spell)
	assert(host.attached_enchantments[0].owner_id == 0 and s.graveyard[0] == [own_spell])
	assert(host.rooted_by_magic and host.current_dp == host.card_data.defense_power+3)
	s.finish_chain_resolution()

func _placed_entry() -> void:
	var s := _state()
	var hazel := _card("M4-53")
	var sword := _card("M12-63")
	var blocker := _card("M1-01")
	s.hand[0] = [hazel]
	s.graveyard[0] = [sword,blocker,sword]
	var placement := PrintDuel.placement_options(s,0,hazel,s.hand[0])
	PrintDuel.resolve(_choose(placement,"攻击区1"))
	var enter := PrintDuel.leave_trigger_options(s)
	assert(enter.size() == 3,str(enter.keys()))
	var host: UnitInstance = s.boards[0].attack_slots[0]
	var stale := _choose(enter,"墓地1")
	host.current_ap = 1
	PrintDuel.resolve(stale)
	assert(s.graveyard[0] == [sword,blocker,sword] and s.boards[0].magic_count() == 0)
	host.current_ap = 0
	var refreshed := PrintDuel.entry_options(s,host,false)
	PrintDuel.resolve(_choose(refreshed,"墓地3"))
	assert(s.graveyard[0] == [sword,blocker])
	assert(s.boards[0].magic_slots[0] == sword and s.boards[0].shield_targets[0] == host)
