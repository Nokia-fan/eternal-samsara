extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Magic := preload("res://core/FieldMagic.gd")

func put(s: GameState,p: int,id: String,z: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		var s := GameState.new()
		s.print_mode = true
		s.current_turn = 3
		s.active_player_id = p
		s.current_phase = Enums.Phase.ACTION
		var lance := CardDatabase.get_card("S11-A03")
		s.hand[p] = [lance]
		s.mana_zone[p] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.FIRE]
		var host := put(s,p,"S11-A04",ATK,0)
		var other := put(s,p,"S11-A04",DEF,1)
		var enemy := put(s,1-p,"S11-A04",ATK,0)
		var normal := put(s,p,"M1-04",DEF,0)
		other.current_dp -= 1
		var opts := PrintDuel.player_choices(s,p,lance,host)
		assert(opts.size()==1)
		assert(s.queue_chain_effect(p,lance,"hand",opts.keys()[0],opts.values()[0]))
		assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(host.current_ap==7 and host.current_dp==6 and other.current_ap==7 and other.current_dp==5)
		assert(enemy.current_ap==6 and normal.current_ap==normal.card_data.attack_power)
		var late := put(s,p,"S11-A07",ATK,2)
		s.refresh_print_effects()
		s.refresh_print_effects()
		assert(late.current_ap==late.card_data.attack_power+1 and other.current_dp==5)
		s.graveyard[p].append(lance)
		if p==0: s.leave_field(host,s.hand[p])
		else: assert(Magic.destroy(s,p,Magic.entries(s,p)[0]))
		assert(other.current_ap==6 and other.current_dp==4 and late.current_ap==late.card_data.attack_power)
		var choices := PrintDuel.leave_trigger_options(s)
		assert(choices.size()==2)
		for label: String in choices:
			if label.begins_with("移回手牌" if p==0 else "不发动"): PrintDuel.resolve(choices[label])
		assert(s.pending_leave_triggers.is_empty() and s.graveyard[p].size()==1+p)
		assert(s.graveyard[p][0]==lance)
		if p==0: assert(s.hand[p].back().id==lance.id)
	print("PASS 精灵之枪 · 双席、全体飞马、后进场、保留伤害、离场与回收")
	quit()
