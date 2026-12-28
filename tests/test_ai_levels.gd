extends SceneTree

const Inventory := preload("res://tests/PrintInventory.gd")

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
				var rival := PrintDuel.start(s,decks[preset].main)
				var initial := Inventory.capture(s)
				for owner in 2:
					var expected: Array = (decks[preset].main if owner == 0 else decks[rival].main).duplicate()
					assert(expected.size() == 51)
					if owner == 1: expected.append_array(decks[rival].extra)
					var physical := {}
					for id: String in expected: physical[id] = int(physical.get(id,0))+1
					assert(physical == initial[owner],Inventory.difference(physical,initial[owner]))
				for player in 2:
					s.choose_opening_hand(player,BattleAI.wants_opening_redraw(s.hand[player]))
				TurnSteps.pass_start(s)
				while not s.is_game_over and s.current_turn<140:
					var p := s.active_player_id
					BattleAI.take_ai_turn(s,p,level if p==0 else 1)
					var now := Inventory.capture(s)
					for side in 2:
						assert(now[side] == initial[side],"%s 对局%d 回合%d %s" % [preset,n,s.current_turn,Inventory.difference(initial[side],now[side])])
						assert(s.stones[side].size()+s.free_mana_count[side] == s.mana_zone[side].size())

					if not s.is_game_over:
						TurnSteps.end_turn(s)
						TurnSteps.pass_start(s)
				assert(s.is_game_over)
				wins += int(s.winner_id==0)
				games += 1
				turns += s.current_turn
		print("level ",level," games ",games," wins ",wins," turns ",turns)
	print("PASS AI levels")
	quit()
