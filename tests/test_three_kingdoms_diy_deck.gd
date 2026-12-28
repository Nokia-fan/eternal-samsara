extends SceneTree

const IDs := ["SP-162", "SP-163", "SP-164", "SP-165", "SP-166"]
const Builder := preload("res://scenes/DeckBuilder.tscn")
const Index := preload("res://scenes/PrintIndex.gd")
const Match := preload("res://tools/wheel/engine/Match.gd")
const View := preload("res://tools/wheel/engine/Projection.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	Index.setup()
	for id: String in IDs:
		var card := CardDatabase.get_card(id)
		assert(card in CardDatabase.get_all_cards())
		assert(card.series_code == CardDatabase.DIY_SERIES)
		assert(DeckManager.card_zone_permission(card, []).can_main)
		assert(Index.rows[id].series == CardDatabase.DIY_SERIES)
		assert("王小刚教了一个神" in Index.rows[id].terms)
		assert(View.card(card).diyCredit == CardDatabase.DIY_CREDIT)
		assert(CardDatabase.get_art_texture(card).get_height() >= 1200)
	assert(not View.card(CardDatabase.get_card("P1-01")).has("diyCredit"))
	var cao := CardDatabase.get_card("SP-162")
	assert(cao.unique_group == "曹操" and cao.total_cost == 3 and not cao.is_enchant)
	assert(CardDatabase.get_card("SP-163").unique_group == "曹操")
	var wei := CardDatabase.get_card("SP-164")
	assert(wei.is_sanctuary and wei.is_enchant and wei.has_advance and wei.deck_trait_restriction == "三国")
	assert(CardDatabase.get_card("SP-166").is_sanctuary)

	var main := IDs.duplicate()
	var names := {}
	for id: String in main:
		names[DeckManager.copy_name(CardDatabase.get_card(id))] = true
	for card: CardData in CardDatabase.get_main_deck_cards():
		if main.size() == DeckManager.MIN_MAIN_DECK_SIZE:
			break
		var card_name := DeckManager.copy_name(card)
		if card.series_code != "P1" or card.card_type != Enums.CardType.BATTLE_SPIRIT:
			continue
		if not "三国" in card.subtypes or not card.deck_trait_restriction.is_empty() or names.has(card_name):
			continue
		if card.effect_text.contains("卡组") or card.is_deck_unique: continue
		names[card_name] = true
		for copy in mini(3, DeckManager.MIN_MAIN_DECK_SIZE - main.size()):
			main.append(card.id)
	assert(main.size() == 50)
	var code := DeckManager.export_deck_to_code("三国 DIY 测试", main, [])
	var draft := DeckManager.import_deck_from_code(code)
	assert(draft.main == main)
	var verdict := DeckManager.validate_deck(draft.main, draft.extra)
	assert(verdict.is_legal, str(verdict.errors))
	assert(Match.validate(draft).is_empty())
	var duel := Match.new()
	duel.start([draft, draft], {"opening": 5, "limit": 8, "draw": true, "extra": true})
	for player in 2:
		var drawn_pool: Array = duel.s.deck[player] + duel.s.hand[player]
		assert(drawn_pool.size() == 50)
		for id: String in IDs:
			assert(CardDatabase.get_card(id) in drawn_pool)
	duel.dispose()
	var limited := main.duplicate()
	limited[49] = "M1-01"
	var rejected := DeckManager.validate_deck(limited, [])
	assert(rejected.errors.any(func(message: String) -> bool: return "魏武之强" in message))
	var duplicated := main.duplicate()
	duplicated[47] = "P1-01"
	duplicated[48] = "QX-05"
	duplicated[49] = "SP-163"
	var copies := DeckManager.validate_deck(duplicated, [])
	assert(not copies.is_legal and copies.errors.any(func(message: String) -> bool: return "乱世奸雄" in message and "合计最多 3 张" in message))

	var builder := Builder.instantiate() as DeckBuilder
	root.add_child(builder)
	await process_frame
	builder.series.select(builder.indexed.find(CardDatabase.DIY_SERIES))
	builder._refresh_catalog()
	assert(not builder._archive_mode and builder._active_cards.size() == 5)
	builder._inspect_card(wei)
	assert("王小刚教了一个神" in builder.insp_type_rarity.text)
	assert(builder.preview.texture != null and not builder.btn_add_main.disabled)
	builder.btn_add_main.pressed.emit()
	assert("SP-164" in builder.main_deck_ids)
	builder.queue_free()
	await process_frame
	print("PASS DIY card registry, deck filter, normal add, restrictions, export and referee")
	quit()
