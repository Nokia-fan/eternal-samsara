extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(81)
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	var s := arena.game_state
	s.current_turn = 3
	s.active_player_id = 0
	for i in 6:
		var zone := Enums.ZoneType.DEFENSE_ZONE if i in [1,2] else Enums.ZoneType.ATTACK_ZONE
		var owner := 1 if i < 4 else 0
		var index: int = [0,0,1,2,0,1][i]
		var card := CardDatabase.get_card(["M1-07","M1-14","M1-77","M1-06","M1-77","M1-149"][i])
		s.boards[owner].place_unit(UnitInstance.new(card,owner,index,zone),zone,index)
	arena._refresh_ui()
	var source: BoardSlot = arena.p0_atk_slots[0]
	var guard: BoardSlot = arena.p1_def_slots[0]
	var unit := source.occupying_unit
	var dp := unit.current_dp
	var hp: int = s.player_hp[1]
	var result := CombatResolver.preview_attack(s,unit,Enums.TargetType.DEFENSE_ZONE,0)
	arena._on_slot_clicked(source)
	assert(result.success and not arena.btn_direct_attack.visible)
	arena._on_slot_clicked(arena.p1_atk_slots[0])
	assert(arena.selected_attacker_slot == source and unit.can_attack())
	arena._on_slot_clicked(source)
	assert(arena.selected_attacker_slot == null)
	arena._on_slot_clicked(source)
	assert(dp == unit.current_dp and hp == s.player_hp[1])
	if DisplayServer.get_name() != "headless":
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/attack-preview.png")
	arena._on_slot_clicked(source)
	var saved: Array[UnitInstance] = []
	for i in 2:
		saved.append(s.boards[1].remove_unit(Enums.ZoneType.DEFENSE_ZONE,i))
	arena._refresh_ui()
	arena._on_slot_clicked(source)
	assert(arena.btn_direct_attack.visible and arena.btn_direct_attack.text == "直击 · %d" % unit.current_ap)
	if DisplayServer.get_name() != "headless":
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/direct-preview.png")
	for i in 2:
		s.boards[1].place_unit(saved[i],Enums.ZoneType.DEFENSE_ZONE,i)
	var actual := CombatResolver.resolve_combat(s,unit,Enums.TargetType.DEFENSE_ZONE,0)
	for key: String in result:
		assert(actual[key] == result[key])
	assert(not unit.can_attack())
	print("PASS attack preview, guard, cancellation and combat")
	quit()
