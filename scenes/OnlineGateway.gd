extends RefCounted
## Web 版使用浏览器的中文输入、软键盘和系统字体。密语和 Cookie 不经过场景。
static func available() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.get_interface("ewOnline") != null

static func invited() -> bool:
	return bool(JavaScriptBridge.get_interface("ewOnline").invited())

static func open(home: Control, page: String, preferred: String, motion: bool) -> void:
	if home.has_meta(&"online_return"): return
	var decks: Array[Dictionary] = []
	if page == "lobby":
		for key: String in DeckManager.list_saved_decks():
			var info := DeckManager.load_deck_from_file(key)
			if not DeckManager.is_playable_save(info) or not CardData.is_print_id(info.main[0]): continue
			var title := str(info.get("deck_name", key))
			decks.append({"name":title, "saved":true, "selected":preferred in [key,title],
				"main":info.main, "extra":info.extra, "side":info.get("side",[])})
		var presets := DeckManager.get_preset_decks()
		for title: String in presets:
			var deck: Dictionary = presets[title]
			if not CardData.is_print_id(deck.main[0]): continue
			if not DeckManager.validate_deck(deck.main,deck.extra,deck.get("side",[])).is_legal: continue
			decks.append({"name":title, "main":deck.main, "extra":deck.extra, "side":deck.get("side",[])})
	# 多人界面完全遮住主菜单。暂停后台绘制，关闭时恢复轮播和主菜单触控。
	var drawing := RenderingServer.render_loop_enabled
	var tree := home.get_tree()
	var paused := tree.paused
	var resume := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		RenderingServer.render_loop_enabled = drawing
		tree.paused = paused
		if is_instance_valid(home):
			home.remove_meta.call_deferred(&"online_return")
	)
	if JavaScriptBridge.get_interface("ewOnline").open(page, JSON.stringify(decks), motion, resume):
		home.set_meta(&"online_return", resume)
		tree.paused = true
		if page == "lobby":
			RenderingServer.render_loop_enabled = false
