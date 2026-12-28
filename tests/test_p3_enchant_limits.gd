extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const Limits := preload("res://core/P3EnchantLimits.gd")
const Fantasy := preload("res://core/FantasyEvents.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_attack_locks(p)
		_cymbal(p)
		_armor(p)
	print("PASS 结界禁攻、佛光金铙双席限效和回合末破坏、南蛮藤甲伤害")
	quit()

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	return s

func _put(s: GameState,p: int,id: String = "M1-01") -> UnitInstance:
	var host := UnitInstance.new(CardDatabase.get_card(id),p,0,ATK)
	assert(s.boards[p].place_unit(host,ATK,0))
	return host

func _attach(s: GameState,p: int,id: String,host: UnitInstance) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card and s.boards[p].place_magic(card,0),id)
	s.boards[p].shield_targets[0] = host
	return card

func _attack_locks(p: int) -> void:
	for id: String in Limits.ATTACK_LOCKS:
		var s := _state(p)
		var host := _put(s,p)
		var bag := _attach(s,1-p,id,host)
		assert(not host.can_attack(),id)
		assert(s.boards[1-p].remove_magic(0) == bag and host.can_attack())
		bag = _attach(s,1-p,id,host)
		assert(s.leave_field(host,s.hand[p]))
		assert(s.graveyard[1-p] == [bag] and not s.boards[1-p].shield_targets.has(0))

func _cymbal(p: int) -> void:
	var s := _state(p)
	var host := _put(s,p)
	var cymbal := _attach(s,1-p,Limits.CYMBAL,host)
	var other := CardDatabase.get_card("M1-98")
	assert(not host.allows_effect(1-p,other) and host.allows_effect(p,other))
	assert(host.allows_effect(1-p,cymbal) and not host.allows_effect(1-p,null,true))
	Fantasy.end_turn(s)
	var choices := PrintDuel.leave_trigger_options(s)
	assert(choices.size() == 1 and "佛光金铙" in str(choices.keys()))
	PrintDuel.resolve(choices.values()[0])
	assert(s.graveyard[p] == [host.card_data] and s.graveyard[1-p] == [cymbal])
	assert(not s.boards[1-p].shield_targets.has(0))
	host = _put(s,p)
	_attach(s,1-p,Limits.CYMBAL,host)
	Fantasy.end_turn(s)
	choices = PrintDuel.leave_trigger_options(s)
	s.boards[1-p].remove_magic(0)
	_attach(s,1-p,Limits.CYMBAL,host)
	PrintDuel.resolve(choices.values()[0])
	assert(s.boards[p].attack_slots[0] == host and not host.is_destroyed())

func _armor(p: int) -> void:
	var s := _state(p)
	var host := _put(s,p,"P1-06")
	_attach(s,p,"P3-S42",host)
	var combat := DamageResolver.hit(s,host,host.current_dp + 2,null,true)
	assert(combat.amount >= host.current_dp)
	assert(not DamageResolver.apply_hit(s,host,combat) and host.current_dp == -2 and not host.is_destroyed())
	var special := DamageResolver.hit(s,host,1)
	assert(special.amount == 15 and special.unpreventable)
	assert(DamageResolver.apply_hit(s,host,special) and host.is_destroyed())
