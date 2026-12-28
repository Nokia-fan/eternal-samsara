extends SceneTree

## 复测仅布置裁判需要的初态。选择、使用、让过、伤害和去向均由正式引擎执行。
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const MAG := Enums.ZoneType.MAGIC_ZONE
const BS := Enums.CardType.BATTLE_SPIRIT
const VE := Enums.CardType.VEHICLE
const SP := Enums.CardType.SPELL
const CS := Enums.CardType.CONTINUOUS_SPELL
const Shift := preload("res://core/PrintShift.gd")
const Responses := preload("res://core/PrintResponse.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Damage := preload("res://core/DamageResolver.gd")
const STONES := ["MS-FIRE","MS-WATER","MS-WIND","MS-EARTH","MS-LIGHT","MS-DARK"]
var cases: Array[Dictionary] = []
var failures := 0

func _init() -> void:
	_start.call_deferred()

func _start() -> void:
	CardDatabase.initialize()
	seed(8172011)
	run()
	var path := OS.get_environment("M1_RESULTS")
	if not path.is_empty():
		var output := FileAccess.open(path,FileAccess.WRITE)
		output.store_string(JSON.stringify(cases,"\t"))
		output.close()
	assert(not cases.is_empty())
	print("%s M1 · %s · %d 条，%d 条不符" % ["FAIL" if failures else "PASS",get_script().resource_path.get_file(),cases.size(),failures])
	quit(1 if failures else 0)

func run() -> void:
	assert(false,"请从具体复测组进入")

func card(code: Variant) -> CardData:
	var name := str(code)
	if code is int: name = "M1-%02d" % code
	var c := CardDatabase.get_card(name)
	assert(c != null,"卡号未入库 "+name)
	return c

func cards(ids: Array) -> Array:
	var result := []
	for id: Variant in ids: result.append(card(id))
	return result

func state(hand: Array = [], mana: String = "", player: int = 0) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 9
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = player
	s.hand[player] = cards(hand)
	s.deck[player] = cards([1,2,3,4,5,6,7,8])
	s.deck[1-player] = cards([23,24,25,26,27,28,29,30])
	stones(s,mana,player)
	return s

func stones(s: GameState, mana: String, player: int = 0) -> void:
	for symbol: String in mana:
		var i := "火水风地光暗".find(symbol)
		assert(i >= 0)
		s.add_stone(player,card(STONES[i]))

func put(s: GameState, code: Variant, slot: int = 0, side: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(card(code),side,slot,zone)
	u.entered_turn = 2
	assert(s.boards[side].place_unit(u,zone,slot))
	return u

func check(code: Variant, aim: String, passed: bool, observed: Variant = "") -> void:
	var id := card(code).id
	if not passed:
		failures += 1
		printerr("%s %s  实际 %s" % [id,aim,str(observed)])
	cases.append({"id":id,"aim":aim,"ok":passed,"observed":str(observed)})

func option(choices: Dictionary, text: String = "") -> Callable:
	for label: String in choices:
		if text.is_empty() or text in label: return choices[label]
	assert(false,"候选缺少「%s」 %s" % [text,str(choices.keys())])
	return Callable()

func choose(choices: Dictionary, text: String = "") -> Dictionary:
	return PrintDuel.resolve(option(choices,text))

func event(s: GameState, text: String = "") -> Dictionary:
	return choose(PrintDuel.leave_trigger_options(s),text)

func queue(s: GameState, c: CardData, choices: Dictionary, text: String = "", p: int = 0, zone: String = "hand", u: UnitInstance = null) -> void:
	var action := option(choices,text)
	assert(s.queue_chain_effect(p,c,zone,text,action,false,u))

func begin_resolution(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var top := s.pop_chain_effect()
	assert(not top.is_empty())
	return PrintDuel.resolve(top.effect)

func play(s: GameState, id: Variant, text: String = "", p: int = 0, target: UnitInstance = null) -> Dictionary:
	var c := card(id)
	queue(s,c,PrintDuel.player_choices(s,p,c,target),text,p)
	var next := begin_resolution(s)
	if next.is_empty(): s.finish_chain_resolution()
	return next

func consume(s: GameState, next: Dictionary, text: String = "") -> Dictionary:
	var follow := choose(next,text)
	if follow.is_empty() and s.effect_chain.is_resolving: s.finish_chain_resolution()
	return follow

func activate(s: GameState, u: UnitInstance, text: String = "") -> Dictionary:
	queue(s,u.card_data,PrintDuel.activation_options(s,u),text,u.owner_id,"field",u)
	var next := begin_resolution(s)
	if next.is_empty(): s.finish_chain_resolution()
	return next

func end(s: GameState) -> void:
	s.next_turn()
	assert(s.current_phase == Enums.Phase.END)
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)

func fight(s: GameState, u: UnitInstance, target: UnitInstance = null) -> Dictionary:
	var kind := Enums.TargetType.PLAYER
	if target: kind = Enums.TargetType.ATTACK_ZONE if target.current_zone == ATK else Enums.TargetType.DEFENSE_ZONE
	var result := CombatResolver.resolve_combat(s,u,kind,target.slot_index if target else 0,null,false)
	assert(result.success,str(result))
	return result
