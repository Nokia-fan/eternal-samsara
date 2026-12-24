extends SceneTree

const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func make_card(id: String,name: String,effect: String = "变幻「Alpha」",unique: bool = false) -> CardData:
	var c := CardData.new(id,name,Enums.CardType.BATTLE_SPIRIT,Enums.Element.DARK,1,2,3)
	c.effect_text = effect
	c.is_unique_on_field = unique
	return c

func _run() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	var old_card := make_card("OLD","旧形态 Alpha")
	var new_card := make_card("NEW","新形态","暗1无1变幻「Alpha」")
	s.hand[0] = [new_card]
	s.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var old := UnitInstance.new(old_card,0,1,DEF)
	old.attacks_performed_this_turn = 1
	old.has_attacked_this_turn = true
	old.current_ap = 4
	old.current_dp = 2
	old.max_dp = 3
	old.is_frozen = true
	assert(s.boards[0].place_unit(old,DEF,1))
	var options := Shift.choices(s,0,new_card)
	assert(options.size()==1)
	var entry := PrintDuel.resolve(options.values()[0])
	var transformed: UnitInstance = s.boards[0].defense_slots[1]
	assert(transformed.card_data == new_card and transformed.current_zone == DEF and transformed.slot_index == 1)
	assert(transformed.attacks_performed_this_turn == 1 and transformed.has_attacked_this_turn)
	assert(transformed.current_ap == 4 and transformed.current_dp == 2 and transformed.max_dp == 3 and transformed.is_frozen)
	assert(s.hand[0] == [old_card] and s.used.has("shift"))
	assert(Shift.choices(s,0,new_card).is_empty())
	assert(entry.is_empty())

	var same := GameState.new()
	same.current_phase = Enums.Phase.ACTION
	same.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var identical := make_card("SAME","同名")
	var identical_hand := make_card("SAME2","同名")
	same.hand[0] = [identical_hand]
	same.boards[0].place_unit(UnitInstance.new(identical,0,0,ATK),ATK,0)
	assert(Shift.choices(same,0,identical_hand).is_empty())

	var unique_state := GameState.new()
	unique_state.current_phase = Enums.Phase.ACTION
	unique_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var unique_old := make_card("UO","Alpha old")
	var unique_new := make_card("UN","Unique new", "暗1无1变幻「Alpha」", true)
	unique_state.hand[0] = [unique_new]
	unique_state.boards[0].place_unit(UnitInstance.new(unique_old,0,0,ATK),ATK,0)
	unique_state.boards[0].place_unit(UnitInstance.new(make_card("OTHER","Unique new"),0,1,ATK),ATK,1)
	assert(Shift.choices(unique_state,0,unique_new).is_empty())

	var no_mana := GameState.new()
	no_mana.current_phase = Enums.Phase.ACTION
	no_mana.hand[0] = [new_card]
	no_mana.boards[0].place_unit(UnitInstance.new(old_card,0,0,ATK),ATK,0)
	assert(Shift.choices(no_mana,0,new_card).is_empty())

	var draw_state := GameState.new()
	draw_state.current_phase = Enums.Phase.ACTION
	var shift_card := CardDatabase.get_card("M1-91")
	var old_wolf := make_card("WOLF","赤月烈爪")
	draw_state.hand[0] = [shift_card]
	draw_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	draw_state.deck[0] = [make_card("DRAW","抽到的牌")]
	draw_state.boards[0].place_unit(UnitInstance.new(old_wolf,0,2,ATK),ATK,2)
	assert(Shift.choices(draw_state,0,shift_card).size()==1)
	PrintDuel.resolve(Shift.choices(draw_state,0,shift_card).values()[0])
	assert(draw_state.boards[0].attack_slots[2].card_data == shift_card)
	assert(draw_state.hand[0].has(old_wolf) and draw_state.hand[0].has(CardDatabase.get_card("M1-91")) == false)
	assert(draw_state.hand[0].size()==2 and draw_state.used.has("shift"))
	print("PASS shift replacement, independent threshold, uniqueness, attack state, one-per-turn, and M1-91 draw")
	quit()
