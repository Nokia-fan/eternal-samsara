extends SceneTree

func _init() -> void:
	run()

func run() -> void:
	CardDatabase.initialize()
	for id in ["M8-05","M8-06","M8-66","M8-75","M8-81","M8-87"]:
		assert(CardDatabase.get_card(id).deck_trait_restriction == "S·E·R·S")
	var candidates:Array[CardData] = []
	for c:CardData in CardDatabase.get_main_deck_cards():
		if c.card_type == Enums.CardType.BATTLE_SPIRIT and "S·E·R·S" not in c.subtypes and c.id not in ["M8-05","M8-06"]:
			candidates.append(c)
	var ids:Array[String] = ["M8-05"]
	for card:CardData in candidates:
		for copy in 3:
			if ids.size() == 50: break
			ids.append(card.id)
		if ids.size() == 50: break
	assert(ids.size() == 50)
	var validated := DeckManager.validate_deck(ids,[])
	var has_restriction_error := false
	for error:String in validated.errors:
		if "S·E·R·S" in error: has_restriction_error = true
	assert(has_restriction_error, "full S·E·R·S pool (23 spirits across M8-M13) must reject illegal mixing")
	var pure_ids:Array[String] = []
	for c:CardData in CardDatabase.get_main_deck_cards():
		if c.card_type == Enums.CardType.BATTLE_SPIRIT and "S·E·R·S" in c.subtypes:
			for copy in 3:
				if pure_ids.size() < 50:
					pure_ids.append(c.id)
	assert(pure_ids.size() == 50)
	var pure_result := DeckManager.validate_deck(pure_ids,[])
	assert(pure_result.errors.is_empty(), "pure S·E·R·S deck should be legal, got %s" % str(pure_result.errors))
	print("PASS S·E·R·S full-pool deck restriction rejects mixing and accepts pure deck")
	quit()
