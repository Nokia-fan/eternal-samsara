extends SceneTree
## 用同一张实卡建立双边局面，经公开选项执行。每个情景自行给出预期及反例。
const Groups := preload("res://core/VehicleGroups.gd")
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const FRONT := Enums.TargetType.ATTACK_ZONE
const GUARD := Enums.TargetType.DEFENSE_ZONE
const FIRE := Enums.Element.FIRE
const WATER := Enums.Element.WATER
const WIND := Enums.Element.WIND
const EARTH := Enums.Element.EARTH
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL
const RESPONSE := preload("res://core/PrintResponse.gd")

func card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c != null,id)
	return c

func state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 4
	s.active_player_id = 0
	return s

func unit(s: GameState, p: int, id: String, slot: int = 0, zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(card(id),p)
	u.entered_turn = 2
	assert(s.boards[p].place_unit(u,zone,slot),"放置失败 "+id)
	return u

func events(s: GameState) -> Dictionary:
	return PrintDuel.leave_trigger_options(s)

func labels(choices: Dictionary, text: String) -> Array[String]:
	var out: Array[String] = []
	for label: String in choices:
		if text.is_empty() or text in label: out.append(label)
	return out

func pick(choices: Dictionary, text: String) -> Dictionary:
	var keys := labels(choices,text)
	assert(not keys.is_empty(),"缺少选项 “%s” · %s" % [text,choices.keys()])
	if keys.is_empty(): return {}
	return PrintDuel.resolve(choices[keys[0]])

func first(choices: Dictionary) -> Dictionary:
	return pick(choices,"")

func take(s: GameState, text: String) -> Dictionary:
	return pick(events(s),text)

func combat(s: GameState, u: UnitInstance, kind: Enums.TargetType, slot: int = 0) -> Dictionary:
	var result := CombatResolver.resolve_combat(s,u,kind,slot,null,false,false)
	assert(result.success,"攻击失败 %s · %s" % [u.card_data.id,result])
	return result

func activate(s: GameState, u: UnitInstance, text: String) -> void:
	var choices := PrintDuel.activation_options(s,u)
	var keys := labels(choices,text)
	assert(not keys.is_empty(),"起动失败 “%s” · %s" % [text,choices.keys()])
	if keys.is_empty(): return
	assert(s.queue_chain_effect(u.owner_id,u.card_data,"field",keys[0],choices[keys[0]],s.effect_chain.is_open,u))

func resolve_top(s: GameState) -> Dictionary:
	if not s.effect_chain.is_resolving:
		assert(not s.pass_response_priority(s.response_player))
		assert(s.pass_response_priority(s.response_player))
	var link := s.pop_chain_effect()
	assert(not link.is_empty())
	var next := PrintDuel.resolve(link.effect)
	if next.is_empty() and s.effect_chain.items.is_empty(): s.finish_chain_resolution()
	return next

func end_turn(s: GameState) -> void:
	s.next_turn()
	assert(s.current_phase == Enums.Phase.END)
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
