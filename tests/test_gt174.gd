extends SceneTree

const Shift := preload("res://core/PrintShift.gd")
const Damage := preload("res://core/FantasyDamage.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const L := Enums.Element.LIGHT
const F := Enums.Element.FIRE

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2: _case(p)
	print("PASS GT-174 双席变幻、防守能力加攻及突袭抑制")
	quit()

func _put(s: GameState,p: int,id: String,slot: int,zone: Enums.ZoneType) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	assert(s.boards[p].place_unit(unit,zone,slot))
	return unit

func _case(p: int) -> void:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	s.current_turn = 5
	var old := _put(s,p,"AS-29",0,ATK)
	var defending := _put(s,p,"M1-03",1,ATK)
	var plain := _put(s,p,"M1-01",0,DEF)
	var enemy := _put(s,1-p,"M1-01",0,ATK)
	var guna := CardDatabase.get_card("GT-174")
	s.hand[p] = [guna]
	s.mana_zone[p] = [L,F,F,F]
	assert(Shift.choices(s,p,guna).is_empty())
	s.mana_zone[p] = [L,L,F,F]
	var opts := Shift.choices(s,p,guna)
	assert(opts.size() == 1)
	PrintDuel.resolve(opts.values()[0])
	assert(old.card_data in s.hand[p])
	var new := old.current_target()
	assert(new.card_data == guna and new.current_ap == 4)
	assert(defending.current_ap == 3 and plain.current_ap == 3)
	assert(Damage.has_piercing(s,plain) and not Damage.has_piercing(s,enemy))
	s.active_player_id = 1-p
	enemy.current_ap = 10
	var preview := CombatResolver.preview_attack(s,enemy,Enums.TargetType.DEFENSE_ZONE,0)
	assert(preview.success and preview.piercing_damage_dealt == 0)
	new.effects_suppressed_this_turn = true
	s.refresh_print_effects()
	assert(defending.current_ap == 1 and Damage.has_piercing(s,enemy))
	preview = CombatResolver.preview_attack(s,enemy,Enums.TargetType.DEFENSE_ZONE,0)
	assert(preview.success and preview.piercing_damage_dealt == 7)
	new.effects_suppressed_this_turn = false
	s.refresh_print_effects()
	assert(defending.current_ap == 3)
	s.leave_field(new,s.graveyard[p])
	assert(defending.current_ap == 1 and Damage.has_piercing(s,enemy))
