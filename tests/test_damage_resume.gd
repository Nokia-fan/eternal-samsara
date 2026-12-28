extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const WATER := Enums.Element.WATER
const G1G2 := preload("res://core/PrintG1G2.gd")
const Removal := preload("res://core/M23Removal.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		_scorch(p)
		_player_damage(p)
		_unit_damage(p)
	print("PASS 伤害恢复：保留暴怒龙卷击破去向及伤害后抽牌顺序")
	quit()

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	return s

func _place(s: GameState,p: int,id: String,slot: int,covered: bool = false) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,ATK)
	unit.face_down = covered
	assert(s.boards[p].place_unit(unit,ATK,slot),id)
	return unit

func _guard(s: GameState,p: int) -> UnitInstance:
	s.mana_zone[p].append(WATER)
	return _place(s,p,"M14-18",2,true)

func _choose(s: GameState,p: int,prefix: String) -> void:
	assert(s.pending_leave_triggers[0].owner_id == p)
	var options := PrintDuel.leave_trigger_options(s)
	for label: String in options:
		if label.begins_with(prefix):
			var command: Callable = options[label]
			PrintDuel.resolve(command)
			PrintDuel.resolve(command)
			return
	assert(false,str(options.keys()))

func _scorch(p: int) -> void:
	var q := 1-p
	for prevent: bool in [false,true]:
		var s := _state(p)
		var guard := _guard(s,q)
		var enemy := _place(s,q,"M1-03",0)
		Removal._scorch(enemy,s,p)
		assert(s.boards[q].attack_slots[0] == enemy and s.removed[q].is_empty())
		_choose(s,q,"翻开" if prevent else "不发动")
		assert(guard.face_down != prevent)
		assert((enemy.card_data in s.removed[q]) != prevent)
		assert(enemy.card_data not in s.graveyard[q])

func _player_damage(p: int) -> void:
	var q := 1-p
	for prevent: bool in [false,true]:
		var s := _state(p)
		_guard(s,q)
		s.player_hp[q] = 1
		G1G2._damage_player_and_draw(s,q,1,p,1)
		assert(not s.is_game_over and s.player_hp[q] == 1 and s.deck[p].is_empty())
		_choose(s,q,"翻开" if prevent else "不发动")
		assert(s.is_game_over and s.winner_id == (q if prevent else p))

func _unit_damage(p: int) -> void:
	var q := 1-p
	var s := _state(p)
	_guard(s,q)
	var target := _place(s,q,"M1-03",0)
	var draw := CardDatabase.get_card("M1-01")
	s.deck[p] = [draw]
	G1G2._damage_unit_and_draw(s,target,3,p,1)
	assert(s.deck[p] == [draw] and s.hand[p].is_empty() and s.graveyard[q].is_empty())
	_choose(s,q,"不发动")
	assert(target.card_data in s.graveyard[q] and s.deck[p].is_empty() and s.hand[p] == [draw])
