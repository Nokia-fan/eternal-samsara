extends SceneTree

const Duel := preload("res://tools/wheel/engine/Match.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _initialize() -> void:
	CardDatabase.initialize()
	for seat in 2:
		_arrows(seat)
		_regular(seat)
		_blade(seat, true)
		_blade(seat, false)
		_declaration(seat)
	print("ONLINE TIMING PASS")
	quit()

func _fresh(seat: int) -> Duel:
	var duel := Duel.new()
	duel.s.current_phase = Enums.Phase.ACTION
	duel.s.active_player_id = seat
	duel.s.current_turn = 3
	duel.s.print_mode = true
	duel.s.manual_damage_queue = true
	return duel

func _unit(duel: Duel, seat: int, id: String, zone: Enums.ZoneType, slot: int = 0) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id), seat, slot, zone)
	duel.s.boards[seat].place_unit(unit, zone, slot)
	return unit

func _find(duel: Duel, kind: String, fragment: String = "") -> int:
	for index in duel.actions.size():
		var action := duel.actions[index]
		if action.kind == kind and (fragment.is_empty() or fragment in str(action.text)):
			return index
	return -1

func _play(duel: Duel, kind: String, fragment: String = "") -> void:
	var index := _find(duel, kind, fragment)
	assert(index >= 0, "%s %s %s" % [duel.prompt, kind, duel.actions])
	assert(duel.view(1 - duel.actor).actions.is_empty() and duel.view(-1).actions.is_empty())
	assert(duel.play(duel.actor, duel.step, index).is_empty())

func _regular(seat: int) -> void:
	var duel := _fresh(seat)
	var other := 1 - seat
	var attacker := _unit(duel, seat, "M1-02", ATK)
	var guard := _unit(duel, other, "M1-03", ATK)
	var instant := CardDatabase.get_card("M1-04")
	duel.s.hand[seat].append(instant)
	for player in 2:
		duel.s.hand[player].append(CardDatabase.get_card("M1-04"))
		for count in 3:
			duel.s.add_stone(player, CardDatabase.get_card("MS-FIRE"))
	duel.advance()
	_play(duel, "attack", "对方玩家")
	assert("即将进入战斗阶段" in duel.prompt and duel.actor == seat)
	assert(_find(duel, "defend") < 0 and _find(duel, "play") >= 0)
	_play(duel, "play", "攻击区 2")
	assert(duel.view(-1).chain.size() == 1)
	_play(duel, "pass")
	_play(duel, "pass")
	assert(duel.s.boards[seat].attack_slots[1].card_data == instant)
	assert(duel.prompt == "行动阶段" and duel.actor == seat)
	assert(duel.s.current_phase == Enums.Phase.ACTION and duel.s.pending_combat.is_empty())
	assert(duel.s.response_player == -1 and not duel.s.effect_chain.is_open)
	assert(not attacker.has_attacked_this_turn and attacker.attacks_performed_this_turn == 0)
	assert(duel.s.player_hp[other] == 30)
	_play(duel, "attack", "对方玩家")
	assert(duel.s.pending_combat.stage == "before" and duel.actor == seat)
	_play(duel, "pass")
	assert(duel.actor == other and _find(duel, "defend") < 0 and _find(duel, "play") >= 0)
	_play(duel, "pass")
	assert(duel.s.pending_combat.stage == "first")
	if duel.actor == seat:
		_play(duel, "pass")
	assert(duel.actor == other and _find(duel, "play") >= 0)
	_play(duel, "defend")
	assert(duel.actor == seat and _find(duel, "defend") < 0)
	while duel.s.pending_combat.get("stage") == "first":
		_play(duel, "pass")
	assert(duel.s.pending_combat.stage == "second")
	assert(duel.s.player_hp[other] == 30)
	for index in 2:
		assert(_find(duel, "defend") < 0 and _find(duel, "play") >= 0)
		_play(duel, "pass")
	while _find(duel, "choose") >= 0:
		_play(duel, "choose")
	assert(duel.s.player_hp[other] == 30 and duel.s.pending_combat.is_empty())
	assert(attacker.has_attacked_this_turn and guard.has_defended_this_turn)
	duel.dispose()

func _blade(seat: int, blade_attacks: bool) -> void:
	var duel := _fresh(seat)
	_unit(duel, seat, "M14-28" if blade_attacks else "M1-04", ATK)
	_unit(duel, 1 - seat, "M1-04" if blade_attacks else "M14-28", DEF)
	duel.advance()
	_play(duel, "attack", "防守区")
	assert(duel.s.pending_combat.stage == "before")
	_play(duel, "pass")
	assert(duel.s.pending_combat.stage == "before")
	_play(duel, "pass")
	assert(duel.s.pending_combat.is_empty())
	if blade_attacks:
		assert(duel.s.graveyard[1 - seat].has(CardDatabase.get_card("M1-04")))
	duel.dispose()

func _declaration(seat: int) -> void:
	var duel := _fresh(seat)
	var other := 1 - seat
	_unit(duel, seat, "S12-C09", ATK)
	_unit(duel, seat, "M1-02", ATK, 1)
	_unit(duel, other, "M1-04", ATK)
	_unit(duel, other, "M1-90", ATK, 1)
	for count in 4:
		duel.s.mana_zone[seat].append(Enums.Element.DARK)
	for count in 3:
		duel.s.mana_zone[seat].append(Enums.Element.NEUTRAL)
	duel.advance()
	_play(duel, "attack", "对方玩家")
	assert(_find(duel, "choose") < 0)
	_play(duel, "pass")
	assert(_find(duel, "choose") < 0)
	_play(duel, "pass")
	assert(duel.prompt == "攻击宣言效果" and duel.actor == seat)
	for name: String in ["猕猴棍帝", "炎马斥候", "沉寂噬咬"]:
		_play(duel, "choose", name)
	assert(duel.s.removed[seat].size() == 1 and duel.s.removed[other].size() == 2)
	assert(duel.s.pending_combat.stage == "first")
	duel.dispose()

func _arrows(seat: int) -> void:
	var duel := _fresh(seat)
	var other := 1-seat
	_unit(duel,other,"P3-S14",DEF)
	duel.s.player_hp[other] = 20
	duel.s.hand[seat] = [CardDatabase.get_card("M1-103")]
	duel.s.hand[other] = [CardDatabase.get_card("P3-S37")]
	for player in 2:
		for stone: String in ["MS-WATER","MS-WIND","MS-FIRE"]:
			for i in 3: duel.s.add_stone(player,CardDatabase.get_card(stone))
	duel.advance()
	_play(duel,"play","禁用魔法")
	assert(duel.actor == other)
	_play(duel,"play","连锁 1 · 魔导射击·冰澈弹")
	assert(duel.s.player_hp[other] == 26 and not duel.s.used.has("silence%d" % other))
	assert(duel.s.effect_chain.items.is_empty())
