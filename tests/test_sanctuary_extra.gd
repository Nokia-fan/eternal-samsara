extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const WATER := Enums.Element.WATER
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK

func _init() -> void:
	CardDatabase.initialize()
	_check("SP-116",[WATER,WATER,WATER],[WATER,WATER,WATER,WATER])
	_check("SP-78",[DARK,DARK,WATER],[DARK,DARK,DARK])
	_check("M9-94",[LIGHT,WATER,WATER,WATER],[LIGHT,LIGHT,WATER,WATER])
	_check("M14-74",[WATER,WATER],[WATER,WATER,WATER])
	_check("G2-232",[WATER,WATER],[WATER,WATER,WATER])
	print("PASS 额外圣域规则放置 · 五张实卡、法力门槛、优先权、圣域互斥、封印、命运之海")
	quit()

func _check(id: String, insufficient: Array, sufficient: Array) -> void:
	var card := CardDatabase.get_card(id)
	assert(card != null and card.is_sanctuary and card.is_extra_deck,id)
	var state := GameState.new()
	state.print_mode = true
	state.current_phase = Enums.Phase.ACTION
	var board := state.boards[0]
	state.extra_deck[0] = [card]
	state.mana_zone[0] = insufficient
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)
	state.mana_zone[0] = sufficient
	var action := _option(state,card,true)
	var other := CardDatabase.get_card("G2-200")
	assert(board.add_magic(other),id)
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)
	PrintDuel.resolve(action)
	assert(state.extra_deck[0] == [card] and board.magic_count() == 1,id)
	board.remove_magic(0)
	board.sea_replaces_magic = true
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)
	board.sea_replaces_magic = false
	state.used["g2_seal_iii_0"] = true
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)
	state.used.erase("g2_seal_iii_0")

	assert(state.boards[1].add_magic(other),id)
	state.active_player_id = 1
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)
	assert(state.begin_priority_window(0),id)
	action = _option(state,card,false)
	var before := state.mana_zone[0].duplicate()
	PrintDuel.resolve(action)
	assert(board.magic_slots[0] == card and state.extra_deck[0].is_empty(),id)
	assert(state.boards[1].magic_slots[0] == other and state.mana_zone[0] == before,id)
	assert(state.has_priority(0) and state.effect_chain.items.is_empty(),id)
	assert(PrintDuel.zone_activation_options(state,0,card,"extra").is_empty(),id)

func _option(state: GameState, card: CardData, ordinary: bool) -> Callable:
	for offer: Dictionary in Responses.activated_effect_options(state,0,ordinary):
		if offer.card != card or offer.source != "extra": continue
		assert(offer.get("immediate",false),card.id)
		var action: Callable = offer.options.values()[0]
		assert(EffectChain.is_immediate_rule(action),card.id)
		return action
	assert(false,"未出现在优先权菜单：" + card.id)
	return Callable()
