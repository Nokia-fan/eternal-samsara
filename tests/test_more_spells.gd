extends SceneTree

const Spells := preload("res://core/PrintSpells.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	s.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL]
	var vehicle := CardDatabase.get_card("M1-28")
	var carrier := UnitInstance.new(vehicle,0,0,ATK)
	s.boards[0].place_unit(carrier,ATK,0)
	var enemy := UnitInstance.new(CardDatabase.get_card("M1-07"),1,1,DEF)
	s.boards[1].place_unit(enemy,DEF,1)
	var spell110 := CardDatabase.get_card("M1-110")
	s.hand[0] = [spell110]
	s.deck[0] = [CardDatabase.get_card("M1-08")]
	var options := Spells.choices(s,0,spell110)
	assert(options.size()==2)
	PrintDuel.resolve(options["移回手牌 · 爆锤力士 · 对方防守区 2"])
	assert(s.hand[1].has(enemy.card_data) and s.hand[0].has(CardDatabase.get_card("M1-08")))
	assert(s.graveyard[0].has(spell110))

	var s2 := GameState.new()
	s2.print_mode = true
	s2.current_phase = Enums.Phase.ACTION
	s2.active_player_id = 0
	s2.mana_zone[0] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL]
	var carrier2 := UnitInstance.new(vehicle,0,0,ATK)
	s2.boards[0].place_unit(carrier2,ATK,0)
	var victim_card := CardDatabase.get_card("M1-07")
	var victim := UnitInstance.new(victim_card,1,0,ATK)
	s2.boards[1].place_unit(victim,ATK,0)
	var spell111 := CardDatabase.get_card("M1-111")
	s2.hand[0] = [spell111]
	var choices111 := Spells.choices(s2,0,spell111)
	assert(choices111.size()==1)
	PrintDuel.resolve(choices111.values()[0])
	assert(s2.hand[0].has(vehicle) and s2.graveyard[1].has(victim_card) and s2.graveyard[0].has(spell111))

	var s3 := GameState.new()
	s3.print_mode = true
	s3.current_phase = Enums.Phase.ACTION
	s3.active_player_id = 0
	s3.mana_zone[0] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL]
	var target := UnitInstance.new(CardDatabase.get_card("M1-07"),0,0,ATK)
	s3.boards[0].place_unit(target,ATK,0)
	var shield := CardData.new("SHIELD","测试结界",Enums.CardType.CONTINUOUS_SPELL)
	s3.boards[0].place_magic(shield,0)
	s3.boards[0].shield_targets[0] = target
	target.current_ap += 1
	target.current_dp += 1
	target.max_dp += 1
	var enemy_magic := CardData.new("ENEMY-SHIELD","对手结界",Enums.CardType.CONTINUOUS_SPELL)
	s3.boards[1].place_magic(enemy_magic,1)
	var spell117 := CardDatabase.get_card("M1-117")
	s3.hand[0] = [spell117]
	var choices117 := Spells.choices(s3,0,spell117)
	assert(choices117.size()==2)
	PrintDuel.resolve(choices117["移回卡组底 · 己方1 · " + shield.card_name])
	assert(s3.deck[0].back()==shield and s3.boards[0].magic_slots[0]==null)
	assert(target.current_ap==target.card_data.attack_power and target.current_dp==target.card_data.defense_power)
	assert(s3.boards[1].magic_slots[1]==enemy_magic and s3.graveyard[0].has(spell117))
	print("PASS M1-110 bounce and draw, M1-111 return carrier and damage, M1-117 bottom magic with shield cleanup")
	quit()
