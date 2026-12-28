extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2: _check(p)
	print("PASS GT-153 双席 · 精灵对象、破坏后抽牌、本回合次数")
	quit()

func _check(p: int) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	var spell := CardDatabase.get_card("GT-153")
	var draw := CardDatabase.get_card("M1-01")
	assert(s.boards[p].add_magic(spell))
	s.deck[p] = [draw,draw]
	var elf := UnitInstance.new(CardDatabase.get_card("M3-113"),p,0,ATK)
	var other := UnitInstance.new(draw,p,1,ATK)
	assert(s.boards[p].place_unit(other,ATK,1))
	assert(CardEffectRuntime.magic_activation_options(s,p,0,spell).is_empty())
	assert(s.boards[p].place_unit(elf,ATK,0))
	var options := CardEffectRuntime.magic_activation_options(s,p,0,spell)
	assert(options.size() == 1)
	assert(s.queue_chain_effect(p,spell,"magic",options.keys()[0],options.values()[0],false,null,0))
	assert(s.boards[p].attack_slots[0] == elf and s.hand[p].is_empty())
	s.pass_response_priority(1-p)
	assert(s.pass_response_priority(p))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(s.graveyard[p] == [elf.card_data] and s.hand[p] == [draw] and s.deck[p] == [draw])
	assert(s.boards[p].place_unit(UnitInstance.new(elf.card_data,p,0,ATK),ATK,0))
	assert(CardEffectRuntime.magic_activation_options(s,p,0,spell).is_empty())
