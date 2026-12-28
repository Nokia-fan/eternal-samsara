extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(2030)
	CardDatabase.initialize()

	# 1. Excel date recovery verified on M4-49 雷神之锤—Mjolnir (5/2/3/2)
	var mjolnir := CardDatabase.get_card("M4-49")
	assert(mjolnir != null and mjolnir.has_soul_arm)
	assert(mjolnir.attack_power == 5 and mjolnir.defense_power == 3, "M4-49 spirit must be 5/3, got %d/%d" % [mjolnir.attack_power, mjolnir.defense_power])
	assert(mjolnir.arm_ap_bonus == 2 and mjolnir.arm_dp_bonus == 2, "M4-49 arm bonus must be +2/+2, got +%d/+%d" % [mjolnir.arm_ap_bonus, mjolnir.arm_dp_bonus])
	for c: CardData in CardDatabase.get_all_cards():
		assert(c.attack_power < 100 and c.defense_power < 100, "corrupted stat still present on %s: %d/%d" % [c.id, c.attack_power, c.defense_power])
	print("  OK Excel-date recovery: 0 corrupted stats left, M4-49 == 5/3 (+2/+2)")

	# 2. Vehicle boarding (919 / 842) + M1-28 bounce rider on leave
	var s_v := GameState.new()
	s_v.print_mode = true
	s_v.current_phase = Enums.Phase.ACTION
	var v_card := CardDatabase.get_card("M1-28")
	assert(v_card != null and v_card.boarding_capacity == 1 and v_card.boarding_trait == "海底人")
	var rider_c: CardData = null
	for c: CardData in CardDatabase.get_all_cards():
		if c.card_type == Enums.CardType.BATTLE_SPIRIT and "海底人" in c.subtypes:
			rider_c = c
			break
	assert(rider_c != null, "need a 海底人 spirit")
	var v_u := UnitInstance.new(v_card, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	var r_u := UnitInstance.new(rider_c, 0, 1, Enums.ZoneType.ATTACK_ZONE)
	s_v.boards[0].place_unit(v_u, Enums.ZoneType.ATTACK_ZONE, 0)
	s_v.boards[0].place_unit(r_u, Enums.ZoneType.ATTACK_ZONE, 1)
	var v_opts := PrintDuel.activation_options(s_v, v_u)
	var mount_key := ""
	for k: String in v_opts:
		if k.begins_with("搭载战魂"): mount_key = k
	assert(not mount_key.is_empty(), "M1-28 must offer boarding for 海底人")
	PrintDuel.resolve(v_opts[mount_key])
	assert(v_u.mounted_spirits.size() == 1 and s_v.boards[0].attack_slots[1] == null)
	s_v.deck[0] = [CardDatabase.get_card("G1-07")]
	s_v.leave_field(v_u, s_v.graveyard[0])
	assert(s_v.graveyard[0].has(rider_c) and s_v.hand[0].is_empty() and s_v.deck[0].size() == 1)
	assert(s_v.pending_leave_triggers.is_empty(), "没有破坏的送墓不触发蓝海豚")
	var ship := UnitInstance.new(v_card,0,0,Enums.ZoneType.ATTACK_ZONE)
	s_v.boards[0].place_unit(ship,Enums.ZoneType.ATTACK_ZONE,0)
	assert(PrintDuel.Groups.attach(s_v,ship,rider_c))
	s_v.graveyard[0].erase(rider_c)
	s_v.leave_field(ship,s_v.graveyard[0],null,false,true)
	var rescue := PrintDuel.leave_trigger_options(s_v)
	assert(rescue.size() == 2 and str(rescue.keys()[0]).contains("移回手牌"))
	PrintDuel.resolve(rescue.values()[0])
	assert(s_v.hand[0] == [rider_c,CardDatabase.get_card("G1-07")] and s_v.deck[0].is_empty())
	print("  OK Vehicle boarding (919/842) + M1-28 destruction, optional rider bounce & draw")

	# 3. Soul Arm (830): equip from field -> liberate -> max 2 limit
	var s_sa := GameState.new()
	s_sa.print_mode = true
	s_sa.current_phase = Enums.Phase.ACTION
	var host_c := CardDatabase.get_card("G1-07")
	var host_u := UnitInstance.new(host_c, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	var arm_u := UnitInstance.new(mjolnir, 0, 1, Enums.ZoneType.ATTACK_ZONE)
	s_sa.boards[0].place_unit(host_u, Enums.ZoneType.ATTACK_ZONE, 0)
	s_sa.boards[0].place_unit(arm_u, Enums.ZoneType.ATTACK_ZONE, 1)
	var base_ap := host_u.current_ap
	var base_dp := host_u.current_dp
	var sa_opts := PrintDuel.activation_options(s_sa, arm_u)
	var eq_key := ""
	for k: String in sa_opts:
		if k.begins_with("灵魂武装结界"): eq_key = k
	assert(not eq_key.is_empty())
	PrintDuel.resolve(sa_opts[eq_key])
	assert(host_u.attached_arms.size() == 1 and host_u.current_ap == base_ap + 2 and host_u.current_dp == base_dp + 2)
	assert(s_sa.boards[0].attack_slots[1] == null)
	# Shared 1/turn cap blocks second arm action same turn
	assert(s_sa.used.has("soul_arm_0"))
	s_sa.used.erase("soul_arm_0")
	var lib_opts := PrintDuel.activation_options(s_sa, host_u)
	var lib_key := ""
	for k: String in lib_opts:
		if k.begins_with("解放武装"): lib_key = k
	assert(not lib_key.is_empty())
	PrintDuel.resolve(lib_opts[lib_key])
	assert(host_u.attached_arms.is_empty() and host_u.current_ap == base_ap and host_u.current_dp == base_dp)
	print("  OK Soul Arm (830) equip (+2/+2) & liberate & 1/turn cap")

	# 4. Destiny Sea (840): M11-80 extra construct + flip on player damage + 840.3 bounce-back when unique conflict
	var s_ds := GameState.new()
	s_ds.print_mode = true
	s_ds.extra_deck[0] = [CardDatabase.get_card("M11-80")]
	assert(PrintDuel.activate_destiny_sea(s_ds, 0) and s_ds.destiny_sea_active[0])
	var unique_sp := CardDatabase.get_card("M13-20")
	s_ds.destiny_sea[0] = [unique_sp]
	# Already have same unique card on field -> 840.3 must restore face-down!
	s_ds.boards[0].place_unit(UnitInstance.new(unique_sp, 0, 0, Enums.ZoneType.ATTACK_ZONE), Enums.ZoneType.ATTACK_ZONE, 0)
	s_ds.apply_damage_to_player(0,1,false,1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s_ds).values()[0])
	assert(PrintDuel.leave_trigger_options(s_ds).is_empty())
	PrintDuel.resolve_ai_leave_triggers(s_ds,1)
	assert(s_ds.pending_leave_triggers.is_empty())
	assert(s_ds.destiny_sea[0].size() == 1, "840.3 must keep card face-down when blocked by unique")
	# Confirm the reveal, then choose a slot.
	s_ds.boards[0].remove_unit(Enums.ZoneType.ATTACK_ZONE, 0)
	s_ds.apply_damage_to_player(0,1,false,1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s_ds).values()[0])
	assert(PrintDuel.leave_trigger_options(s_ds).size() == 6 and s_ds.destiny_sea[0] == [unique_sp])
	PrintDuel.resolve(PrintDuel.leave_trigger_options(s_ds).values()[-1])
	assert(s_ds.destiny_sea[0].is_empty() and s_ds.boards[0].has_unit_named(unique_sp.card_name))
	print("  OK Destiny Sea (840) M11-80 + damage flip + 840.3 restore")

	var sea := GameState.new()
	sea.print_mode = true
	sea.current_phase = Enums.Phase.ACTION
	sea.current_turn = 5
	sea.extra_deck[0] = [CardDatabase.get_card("M11-80")]
	assert(PrintDuel.activate_destiny_sea(sea,0))
	assert(not sea.boards[0].place_magic(CardDatabase.get_card("M1-140"),0))
	assert(sea.boards[0].magic_slots.count(null) == 3)
	var goddess := UnitInstance.new(CardDatabase.get_card("M11-49"),0,0,Enums.ZoneType.ATTACK_ZONE)
	assert(sea.boards[0].place_unit(goddess,Enums.ZoneType.ATTACK_ZONE,0))
	for id: String in ["M13-20","M13-20","M13-27","M14-39","M1-01","M1-07"]:
		sea.deck[0].append(CardDatabase.get_card(id))
	var picks := PrintDuel.entry_options(sea,goddess)
	for i in 4:
		assert(not picks.is_empty())
		picks = PrintDuel.resolve(picks.values()[0])
	assert(sea.destiny_sea[0].size() == 3 and sea.deck[0].size() == 3)
	assert(sea.destiny_sea[0].count(CardDatabase.get_card("M13-20")) == 1)
	sea.destiny_sea[0] = [CardDatabase.get_card("M14-39")]
	sea.apply_damage_to_player(0,1,false,0)
	assert(sea.pending_leave_triggers.is_empty())
	sea.apply_damage_to_player(0,1,false,1)
	picks = PrintDuel.leave_trigger_options(sea)
	assert(picks.size() == 2)
	PrintDuel.resolve(picks.values()[1])
	assert(sea.destiny_sea[0].size() == 1)
	sea.apply_damage_to_player(0,1,false,1)
	PrintDuel.resolve(PrintDuel.leave_trigger_options(sea).values()[0])
	picks = PrintDuel.leave_trigger_options(sea)
	assert(picks.size() == 5 and sea.hand[0].is_empty())
	PrintDuel.resolve(picks.values()[0])
	assert(sea.destiny_sea[0].is_empty())
	PrintDuel.resolve(PrintDuel.leave_trigger_options(sea).values()[0])
	assert(sea.hand[0].size() == 2)
	var crossing := CardDatabase.get_card("M11-81")
	sea.hand[0] = [crossing,CardDatabase.get_card("M13-20"),CardDatabase.get_card("M13-27")]
	sea.mana_zone[0] = [0,0,1,1,2,2,3,3,4,4,5,5]
	sea.deck[0] = [unique_sp,unique_sp,unique_sp,unique_sp]
	var plays := PrintDuel.player_choices(sea,0,crossing,null)
	assert(plays.size() == 3)
	PrintDuel.resolve(plays.values()[-1])
	assert(sea.hand[0].size() == 4 and sea.destiny_sea[0].size() == 2)
	print("PASS test_vehicle_arm_destiny")
	quit()
