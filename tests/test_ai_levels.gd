extends SceneTree

func _init() -> void:
	CardDatabase.initialize()
	var decks := DeckManager.get_preset_decks()
	for level in 3:
		var games := 0
		var wins := 0
		var turns := 0
		for preset: String in decks:
			if not preset.begins_with("M"):
				continue
			for n in 8:
				seed(381+n)
				var s := GameState.new()
				PrintDuel.start(s,decks[preset].main)
				for player in 2:
					s.choose_opening_hand(player,BattleAI.wants_opening_redraw(s.hand[player]))
				TurnSteps.pass_start(s)
				while not s.is_game_over and s.current_turn<140:
					var p := s.active_player_id
					BattleAI.take_ai_turn(s,p,level if p==0 else 1)
					while s.hand[p].size()>7:
						s.graveyard[p].append(s.hand[p].pop_back())
					for side in 2:
						var board: BoardState = s.boards[side]
						var total: int = s.hand[side].size()+s.deck[side].size()+s.graveyard[side].size()+s.removed[side].size()+s.stones[side].size()+board.get_guard_units().size()+board.get_attack_units().size()+board.magic_slots.size()-board.magic_slots.count(null)
						assert(total==51 and s.stones[side].size()==s.mana_zone[side].size())
					if not s.is_game_over:
						s.next_turn()
						TurnSteps.pass_start(s)
				assert(s.is_game_over)
				wins += int(s.winner_id==0)
				games += 1
				turns += s.current_turn
		print("level ",level," games ",games," wins ",wins," turns ",turns)
	print("PASS AI levels")
	quit()
