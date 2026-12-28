extends SceneTree

const Groups := preload("res://core/VehicleGroups.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	CardDatabase.initialize()
	var a := GameState.new()
	var b := GameState.new()
	var host := UnitInstance.new(CardDatabase.get_card("G2-50"))
	var rider_card := CardDatabase.get_card("G2-09")
	assert(host.duel_state() == null)
	assert(a.boards[0].place_unit(host,ATK,1))
	assert(host.duel_state() == a)
	assert(Groups.attach(a,host,rider_card))
	var rider := Groups.passenger(host,0)
	assert(rider.duel_state() == a)
	host.mounted_spirits.append(CardDatabase.get_card("G2-15"))
	var restored := Groups.passenger(host,1)
	assert(restored.duel_state() == a)
	assert(a.boards[0].move_between_zones(host,DEF,0))
	assert(restored.current_zone == DEF and rider.duel_state() == a)
	var other := UnitInstance.new(rider_card)
	assert(b.boards[0].place_unit(other,ATK,1))
	assert(not b.boards[0].place_unit(host,ATK,1))
	assert(host.duel_state() == a and other.duel_state() == b)
	a.boards[0].remove_unit(DEF,0)
	assert(b.boards[0].place_unit(host,DEF,0))
	assert(host.duel_state() == b and rider.duel_state() == b and restored.duel_state() == b)
	b.boards[0].bind_duel(a)
	assert(host.duel_state() == a and rider.duel_state() == a and restored.duel_state() == a)
	b.boards[0].bind_duel(b)
	assert(other.duel_state() == b)
	var c := GameState.new()
	c.current_phase = Enums.Phase.ACTION
	c.mana_zone[0] = [Enums.Element.DARK,Enums.Element.NEUTRAL]
	var revised := CardDatabase.get_card("G2-142")
	var old := CardData.new("WOLF","赤月烈爪",Enums.CardType.BATTLE_SPIRIT,Enums.Element.DARK,1,2,3)
	var wolf := UnitInstance.new(old)
	assert(c.boards[0].place_unit(wolf,DEF,2))
	c.hand[0] = [revised]
	c.deck[0] = [rider_card]
	var choices := Shift.choices(c,0,revised)
	assert(choices.size() == 1)
	PrintDuel.resolve(choices.values()[0])
	assert(wolf.replaced_by and wolf.replaced_by.duel_state() == c and c.hand[0].has(rider_card))
	var b_weak: WeakRef = weakref(b)
	b = null
	assert(b_weak.get_ref() == null and not host.duel_state() and not rider.duel_state())
	print("G2_CONTEXT_OK")
	quit()
