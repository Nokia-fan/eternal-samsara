extends SceneTree

const Diy := preload("res://core/DiyLuBu.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const DARK := Enums.Element.DARK
var passed := 0

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	assert(_card(Diy.LU_BU).attack_power == 6 and _card(Diy.LU_BU).defense_power == 6)
	assert(_card(Diy.HULAO).is_sanctuary)
	_sweep_and_immunity()
	_mounted_immunity()
	_boost_in_chain()
	_gate_search_and_rule()
	if passed == 4:
		print("PASS SP-165 吕布、SP-166 虎牢关")
	quit(0 if passed == 4 else 1)

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 5
	return s

func _card(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card != null,"缺少卡牌 " + id)
	return card

func _unit(s: GameState,id: String,p: int,zone: Enums.ZoneType,slot: int,hidden: bool = false) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,slot,zone)
	u.face_down = hidden
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func _choose(options: Dictionary,part: String) -> Callable:
	for label: String in options:
		if part in label: return options[label]
	assert(false,"缺少选项 %s，收到 %s" % [part,options.keys()])
	return Callable()

func _end_effects(s: GameState) -> void:
	s.pending_leave_triggers.clear()
	s.current_phase = Enums.Phase.END_EFFECTS
	s.complete_end_effects()

func _sweep_and_immunity() -> void:
	var s := _state()
	var lu := _unit(s,Diy.LU_BU,0,ATK,0)
	var ally := _unit(s,"M1-07",0,DEF,0)
	var enemy := _unit(s,"M1-04",1,ATK,0)
	var hidden := _unit(s,"M1-02",0,DEF,1,true)
	assert(not lu.immune_to_opponent_battle_spirit_effects())
	assert(s.boards[0].add_magic(_card("P1-97")))
	assert(lu.immune_to_opponent_battle_spirit_effects())
	assert(not lu.allows_effect(1,enemy.card_data))
	assert(lu.allows_effect(1,_card("P1-98")))
	assert(s.boards[0].remove_magic(0) != null)
	assert(not lu.immune_to_opponent_battle_spirit_effects())
	assert(s.boards[1].add_magic(_card("P1-97")))
	assert(not lu.immune_to_opponent_battle_spirit_effects())
	assert(s.boards[0].add_magic(_card(Diy.HULAO)))
	assert(lu.immune_to_opponent_battle_spirit_effects())
	# Queue a normal placement trigger instead of calling only the module.
	s.pending_leave_triggers.clear()
	PrintDuel.queue_placement_entry(s,lu)
	PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"破坏我方战区"))
	assert(ally.card_data in s.graveyard[0] and enemy in s.boards[1].attack_slots)
	assert(hidden in s.boards[0].defense_slots and s.boards[0].magic_slots[0] == _card(Diy.HULAO))
	assert(lu.temporary_unpreventable)
	assert(preload("res://core/DamageResolver.gd").hit(s,enemy,1,lu,true).unpreventable)
	_end_effects(s)
	assert(not lu.temporary_unpreventable)
	passed += 1

func _mounted_immunity() -> void:
	var s := _state()
	var c := CardData.new()
	c.card_type = Enums.CardType.VEHICLE
	c.card_name = "测试载具"
	c.boarding_capacity = 2
	c.defense_power = 5
	var host := UnitInstance.new(c,0,0,ATK)
	assert(s.boards[0].place_unit(host,ATK,0))
	assert(Groups.attach(s,host,_card(Diy.LU_BU)))
	assert(Groups.attach(s,host,_card("M1-04")))
	var lu := Groups.passenger(host,0)
	var rider := Groups.passenger(host,1)
	assert(not host.immune_to_opponent_battle_spirit_effects())
	assert(s.boards[0].add_magic(_card(Diy.HULAO)))
	assert(lu.immune_to_opponent_battle_spirit_effects())
	assert(host.immune_to_opponent_battle_spirit_effects())
	assert(rider.immune_to_opponent_battle_spirit_effects())
	lu.effects_suppressed_this_turn = true
	assert(not host.immune_to_opponent_battle_spirit_effects())
	assert(not rider.immune_to_opponent_battle_spirit_effects())
	passed += 1

func _boost_in_chain() -> void:
	var s := _state()
	var lu := _unit(s,Diy.LU_BU,0,ATK,0)
	var ship := _unit(s,"M1-23",1,ATK,0)
	assert(Groups.attach(s,ship,_card("M1-27")))
	_unit(s,"M1-04",1,DEF,0)
	_unit(s,"M1-02",1,DEF,1,true)
	var options := PrintDuel.activation_options(s,lu)
	var title := "吕布起动1"
	var effect := _choose(options,"吕布")
	assert(s.queue_chain_effect(0,lu.card_data,"field",title,effect,false,lu))
	assert(lu.current_ap == 6 and s.has_priority(1))
	assert(not s.pass_response_priority(1))
	assert(s.pass_response_priority(0))
	var link := s.pop_chain_effect()
	PrintDuel.resolve(link.effect)
	assert(lu.current_ap == 12 and lu.max_dp == 12)
	s.finish_chain_resolution()
	assert(PrintDuel.activation_options(s,lu).is_empty())
	_end_effects(s)
	assert(lu.current_ap == 6 and lu.max_dp == 6)
	passed += 1

func _gate_search_and_rule() -> void:
	var s := _state()
	var gate := _card(Diy.HULAO)
	var lu := _card(Diy.LU_BU)
	var rider_spell := _card("P1-96")
	var gate_spell := _card("P1-98")
	var old_lu := _card("P1-63")
	var rabbit := _card("P1-65")
	s.hand[0] = [gate,lu,old_lu,rabbit]
	s.mana_zone[0] = [DARK,DARK]
	s.deck[0] = [rider_spell,gate_spell,_card("M1-04"),_card("M1-07")]
	assert(s.hand_total(0,lu) == 7)
	PrintDuel.resolve(_choose(PrintDuel.player_choices(s,0,gate,null),"部署虎牢关"))
	assert(gate not in s.hand[0] and s.boards[0].magic_slots[0] == gate)
	assert(not s.boards[0].add_magic(_card("P1-97")))
	assert(s.hand_total(0,lu) == 4 and s.hand_total(0,old_lu) == 4)
	var choice := PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"检视卡组"))
	assert(choice.size() == 2)
	PrintDuel.resolve(_choose(choice,rider_spell.card_name))
	assert(rider_spell in s.hand[0] and rider_spell not in s.deck[0] and gate_spell in s.deck[0])
	assert(s.hand_total(0,rider_spell) == 4)
	assert(s.begin_priority_window(0))
	var options := Runtime.magic_activation_options(s,0,0,gate)
	var stale := _choose(options,Diy.LU_BU)
	assert(s.boards[0].remove_magic(0) == gate and s.boards[0].add_magic(gate))
	assert(PrintDuel.resolve(stale).is_empty() and not s.used.has("diy-hulao-recycle:0"))
	# The second entry can be declined without touching the deck.
	var before := s.deck[0].duplicate()
	PrintDuel.resolve(_choose(PrintDuel.leave_trigger_options(s),"不发动"))
	assert(s.deck[0] == before)
	options = Runtime.magic_activation_options(s,0,0,gate)
	var use_lu := _choose(options,Diy.LU_BU)
	assert(EffectChain.is_immediate_rule(use_lu))
	var top: CardData = s.deck[0].front()
	PrintDuel.resolve(use_lu)
	assert(s.has_priority(0) and s.effect_chain.items.is_empty())
	assert(s.deck[0].back() == lu and top in s.hand[0] and lu not in s.hand[0])
	PrintDuel.resolve(_choose(Runtime.magic_activation_options(s,0,0,gate),"赤兔"))
	assert(Runtime.magic_activation_options(s,0,0,gate).is_empty())
	assert(s.boards[0].remove_magic(0) == gate and s.boards[0].add_magic(gate))
	assert(Runtime.magic_activation_options(s,0,0,gate).is_empty())
	assert(s.boards[0].remove_magic(0) == gate and s.hand_total(0,rider_spell) == 7)
	# The limit is shared across copies but clears at the actual turn boundary.
	_end_effects(s)
	assert(not s.used.has("diy-hulao-recycle:0"))
	passed += 1
