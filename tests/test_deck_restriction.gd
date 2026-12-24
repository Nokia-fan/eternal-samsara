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
	var sparse := DeckManager.validate_deck(ids,[])
	assert(sparse.errors.is_empty())
	var has_warning := false
	for warning:String in sparse.warnings:
		if "S·E·R·S限定" in warning: has_warning = true
	assert(has_warning)
	var expanded := 0
	for card:CardData in candidates:
		if card.id in ids: continue
		card.subtypes.append("S·E·R·S")
		expanded += 1
		if expanded == 17: break
	assert(expanded == 17)
	var complete := DeckManager.validate_deck(ids,[])
	var has_restriction_error := false
	for error:String in complete.errors:
		if "S·E·R·S" in error: has_restriction_error = true
	assert(has_restriction_error)
	print("PASS S·E·R·S deck restriction warning and full-pool rejection")
	quit()
