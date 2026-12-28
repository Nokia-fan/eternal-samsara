extends "res://tests/test_effect_scroll.gd"

const Magic := preload("res://core/FieldMagic.gd")
## 13 张持续魔法中只放一张圣域。昼、夜和炎狱火海不能同时存在。
const TABLE := ["M1-104","M1-140","M8-79","M8-100","M1-125","M6-92","G1-38","M1-106",
	"M14-70","S11-C07","M8-74","M1-100","S11-C02"]

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	for res: Vector2i in [Vector2i(844,390),Vector2i(640,360),Vector2i(1920,1080)]:
		if DisplayServer.get_name() != "headless":
			root.size = res
			await create_timer(0.25).timeout
		await _browse(res.x)
		if DisplayServer.get_name() == "headless": break
	await _private_sea()
	arena.queue_free()
	await frame()
	print("PASS horizontal spell fan, vertical list, activation, enchantment and privacy")
	quit()

func _browse(width: int) -> void:
	var s := set_state()
	var board := s.boards[0]
	var rival := UnitInstance.new(card("S12-C03"),1,0,DEF)
	assert(s.boards[1].place_unit(rival,DEF,0))
	for id: String in ["M1-140","M1-125","M1-100"]: assert(s.boards[1].add_magic(card(id)))
	for id: String in TABLE: assert(board.add_magic(card(id)),id)
	s.mana_zone[0] = [Enums.Element.LIGHT,Enums.Element.LIGHT,Enums.Element.DARK]
	s.hand[0] = [card("S11-C06")]
	var options := PrintDuel.player_choices(s,0,s.hand[0][0],rival)
	assert(options.size() == 1)
	PrintDuel.resolve(options.values()[0])
	arena._refresh_ui()
	await frame()
	var zone := arena.magic_zones[0]
	assert(zone._cards.size() == TABLE.size() and zone._faces[0].get_meta("slot") == 12)
	var gap1 := zone._faces[1].position.x-zone._faces[0].position.x
	var gap2 := zone._faces[2].position.x-zone._faces[1].position.x
	assert(gap1 > gap2 and gap2 > zone._faces[3].position.x-zone._faces[2].position.x)
	assert(zone.get_global_rect().encloses(zone.title.get_global_rect()))
	await capture("fan-%d" % width)
	var point := zone.get_global_rect().get_center()
	for side: int in [1,-1]:
		var arrow := zone.title.get_global_rect().get_center()+Vector2(side*zone.size.x*0.4,0)
		await _pointer(arrow,true,false)
		await _pointer(arrow,false,false)
		await create_timer(0.22).timeout
		assert(zone._cursor == (1 if side > 0 else 0) and not arena.has_node("PileView"))
	await _pointer(point,true,false)
	await _pointer(point,false,false,true)
	await _drag(point,Vector2(-94,0),false,true)
	await _drag(point,Vector2(0,-84))
	assert(not arena.has_node("PileView") and zone._cursor == 0)
	await _drag(point,Vector2(-154,0))
	await create_timer(0.22).timeout
	var pos := zone._cursor
	assert(pos >= 1 and not arena.has_node("PileView"))
	arena._refresh_wing_panels()
	assert(pos == zone._cursor)
	await _drag(point,Vector2(170,0),true)
	await create_timer(0.22).timeout
	assert(zone._cursor == 0 and not arena.has_node("PileView"))
	for _i in 4:
		await _drag(point,Vector2(-360,0),width==1920)
		await create_timer(0.21).timeout
		if zone._cursor == TABLE.size()-1: break
	assert(zone._cursor == 12 and not arena.has_node("PileView"))
	await press(zone._faces[0],true)
	await create_timer(0.29).timeout
	var layer := arena.get_node("PileView")
	var scroll := layer.find_child("MagicScroll",true,false) as ScrollContainer
	var chosen := layer.find_child("PileCard0",true,false) as Button
	var newest := layer.find_child("PileCard12",true,false) as Button
	var close := layer.find_child("ClosePile",true,false) as Button
	assert(chosen.button_pressed and scroll.scroll_vertical > 0)
	assert(scroll.get_global_rect().grow(2).encloses(chosen.get_global_rect()))
	var origin := close.get_global_rect()
	var area := scroll.get_global_rect()
	var distance := Vector2(0,area.size.y*0.68)
	for i in 14:
		if scroll.scroll_vertical == 0: break
		await _drag(area.get_center()-distance*0.5,distance,width==1920)
		assert(chosen.button_pressed and close.get_global_rect() == origin)
	assert(scroll.scroll_vertical == 0 and newest.is_visible_in_tree())
	await press(newest,true)
	assert(newest.button_pressed and layer.find_child("ActivateMagic",true,false))
	await capture("magic-list-%d" % width)
	var attached := layer.find_child("Enchantment13",true,false) as Button
	for i in 14:
		if area.grow(2).encloses(attached.get_global_rect()): break
		await _drag(area.get_center()+distance*0.5,-distance)
		assert(newest.button_pressed and close.get_global_rect() == origin)
	assert(area.grow(2).encloses(attached.get_global_rect()))
	await press(attached,true)
	assert(attached.button_pressed and not layer.find_child("ActivateMagic",true,false))
	assert(rival.card_data.card_name in attached.accessibility_description)
	await capture("magic-attached-%d" % width)
	await press(close,true)
	assert(board.remove_magic(1) == card("M1-140") and board.add_magic(card("S11-C07")))
	arena._refresh_wing_panels()
	assert(zone._cursor == 0 and zone._faces[0].get_meta("slot") == 1)
	await press(zone._faces[0],true)
	await create_timer(0.29).timeout
	layer = arena.get_node("PileView")
	assert((layer.find_child("PileCard1",true,false) as Button).button_pressed)
	await press(layer.find_child("PileCard12",true,false),true)
	await press(layer.find_child("ActivateMagic",true,false),true)
	await press(button(arena,"对方防1"),true)
	await frame()
	assert(rival.current_ap == 0 and not s.effect_chain.is_open)
	await press(arena.magic_zones[1],true)
	layer = arena.get_node("PileView")
	assert(not layer.find_child("ActivateMagic",true,false))
	await press(layer.find_child("ClosePile",true,false),true)

func _private_sea() -> void:
	var s := set_state()
	s.extra_deck[1] = [card("M11-80")]
	assert(PrintDuel.activate_destiny_sea(s,1))
	var hidden := card("M11-23")
	s.destiny_sea[1] = [hidden]
	arena._refresh_ui()
	await frame()
	var zone := arena.magic_zones[1]
	assert(zone._sea.visible and "命运之海 1" in zone._sea.text)
	assert(hidden.card_name not in zone.tooltip_text and zone.accessibility_description.is_empty())
	assert(Magic.overview(s,1).spells.is_empty())
	for face: TextureRect in zone._faces: assert(not face.visible and not face.texture)
	await press(zone,true)
	var layer := arena.get_node("PileView")
	assert(not layer.find_child("MagicScroll",true,false))
	await press(layer.find_child("ClosePile",true,false),true)
