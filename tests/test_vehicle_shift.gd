extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Shift := preload("res://core/PrintShift.gd")
const VEHICLE := "M1-29"
const REPLACEMENT := "M2-19"
const RIDER := "G1-13"
const GODDESS := "M12-32"

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_target_replaced(p)
		_source_replaced(p)
		_rewrite_replaced(p,false)
		_rewrite_replaced(p,true)
		_open_empty_chain(p)
	if not failed: print("PASS 搭载与变幻 · 起动来源、响应对象、维尔丹蒂预改写和入链改写、空连锁")
	quit(int(failed))

func _check(valid: bool, message: String) -> bool:
	if not valid:
		failed = true
		push_error(message)
	return valid

func _state(p: int) -> GameState:
	var state := GameState.new()
	state.print_mode = true
	state.active_player_id = p
	state.current_phase = Enums.Phase.ACTION
	state.current_turn = 3 + p
	for id: String in ["MS-WATER","MS-WATER","MS-WIND","MS-WIND","MS-FIRE"]:
		state.add_stone(p,CardDatabase.get_card(id))
	return state

func _place(state: GameState, p: int, id: String, zone: Enums.ZoneType, slot: int) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	_check(state.boards[p].place_unit(unit,zone,slot),"战区放置 " + id)
	return unit

func _find(options: Dictionary, label: String) -> Callable:
	for key: String in options:
		if label in key: return options[key]
	return Callable()

func _queue(state: GameState, unit: UnitInstance, label: String) -> bool:
	var action := _find(PrintDuel.activation_options(state,unit),label)
	return _check(action.is_valid() and state.queue_chain_effect(unit.owner_id,unit.card_data,"field",label,action,false,unit),"起动 " + label)

func _shift(state: GameState, p: int, id: String) -> bool:
	var card := CardDatabase.get_card(id)
	state.hand[p].append(card)
	var action := _find(Shift.choices(state,p,card),"变幻")
	if not _check(action.is_valid(),"可选变幻 " + id): return false
	PrintDuel.resolve(action)
	return _check(card not in state.hand[p] and state.has_priority(p),"变幻立即结算并保留优先权 " + id)

func _settle(state: GameState) -> void:
	var p := state.response_player
	if not state.pass_response_priority(p):
		if not _check(state.pass_response_priority(1-p),"双方让过后结算连锁"): return
	while not state.effect_chain.items.is_empty():
		PrintDuel.resolve(state.pop_chain_effect().effect)
	state.finish_chain_resolution()

func _target_replaced(p: int) -> void:
	var state := _state(p)
	var vehicle := _place(state,p,VEHICLE,ATK,0)
	_place(state,p,"M1-32",DEF,0)
	if not _queue(state,vehicle,"搭载战魂"): return
	state.pass_response_priority(1-p)
	if not _shift(state,p,"M2-16"): return
	_settle(state)
	_check(vehicle.mounted_spirits == [CardDatabase.get_card("M2-16")],"804.5 · 继承对象以新战魂结算")

func _source_replaced(p: int) -> void:
	var state := _state(p)
	var vehicle := _place(state,p,VEHICLE,ATK,0)
	var rider := _place(state,p,RIDER,DEF,0)
	if not _queue(state,vehicle,"搭载战魂"): return
	state.pass_response_priority(1-p)
	if not _shift(state,p,REPLACEMENT): return
	_settle(state)
	var next := vehicle.current_target()
	_check(next.mounted_spirits.is_empty() and rider in state.boards[p].face_up_units(),"209.3.f · 原搭载无法作用在已离场的来源")

func _rewrite_replaced(p: int, pending: bool) -> void:
	var state := _state(p)
	var vehicle := _place(state,p,VEHICLE,ATK,0)
	var unaffected := _place(state,p,VEHICLE,ATK,1)
	var rider := _place(state,p,RIDER,DEF,0)
	var opponent := 1-p
	var goddess := CardDatabase.get_card(GODDESS)
	state.hand[opponent].append(goddess)
	state.destiny_sea[opponent].append(CardDatabase.get_card("M11-49"))
	if pending:
		if not _queue(state,vehicle,"搭载战魂"): return
	elif not _check(state.begin_priority_window(opponent),"对方取得行动阶段优先权"): return
	var place := _find(PrintDuel.zone_activation_options(state,opponent,goddess,"hand"),"防守区")
	if not _check(place.is_valid(),"维尔丹蒂从手牌规则放置"): return
	var rewrites: Dictionary = PrintDuel.resolve(place)
	var prefix := "改写已起动的" if pending else "改写"
	var rewrite := _find(rewrites,prefix+vehicle.card_data.card_name+"的搭载 · 攻区1")
	if not _check(rewrite.is_valid(),"维尔丹蒂可改写指定载具"): return
	PrintDuel.resolve(rewrite)
	state.pass_response_priority(opponent)
	if not _shift(state,p,REPLACEMENT): return
	var next := vehicle.current_target()
	if pending:
		_settle(state)
	else:
		state.pass_response_priority(p)
		state.pass_response_priority(opponent)
		if not _check(not _find(PrintDuel.activation_options(state,next),"搭载战魂").is_valid(),"804.4 · 普通搭载已经被改写"): return
		if not _queue(state,next,"搭载已改写"): return
		_settle(state)
	_check(state.player_hp[opponent] == 29 and state.player_hp[p] == 30,"改写由原起动方对其对方造成1点伤害")
	_check(next.mounted_spirits.is_empty() and rider in state.boards[p].face_up_units(),"改写搭载不移动战魂")
	var other := PrintDuel.activation_options(state,unaffected)
	_check(_find(other,"搭载战魂").is_valid() and not _find(other,"搭载已改写").is_valid(),"同号另一辆载具不受改写影响")

func _open_empty_chain(p: int) -> void:
	var state := _state(p)
	var vehicle := _place(state,p,VEHICLE,ATK,0)
	var other := _place(state,p,VEHICLE,ATK,1)
	var rider := _place(state,p,RIDER,DEF,0)
	if not _check(state.begin_priority_window(1-p),"开启无连锁项目的优先权窗口"): return
	_check(PrintDuel.activation_options(state,vehicle).is_empty(),"无优先权不能搭载")
	state.pass_response_priority(1-p)
	if not _queue(state,vehicle,"搭载战魂"): return
	state.pass_response_priority(1-p)
	_check(PrintDuel.activation_options(state,other).is_empty(),"存在未结算项时不能再起动搭载")
	_settle(state)
	_check(vehicle.mounted_spirits == [rider.card_data],"空链搭载最终结算")
