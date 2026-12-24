extends SceneTree

# tests/test_arena_scene.gd
# 验证 DuelArena 场景实例化与节点树完整性

func _init() -> void:
	print("\n[UI 场景实例化验证] 检验 DuelArena.tscn 与背景绘制...")
	var scene: PackedScene = load("res://scenes/DuelArena.tscn")
	if scene == null:
		print("❌ 无法加载 res://scenes/DuelArena.tscn")
		quit(1)
		return
	
	var arena = scene.instantiate()
	root.add_child(arena)
	
	assert(arena.get_node("Background") != null, "Background 节点存在")
	assert(arena.get_node("BottomArea/HandScroll/HandContainer") != null, "HandContainer 节点存在")
	assert(arena.get_node("ActionControls/BottomActions/BtnStoryDemo") != null, "BtnStoryDemo 节点存在")
	assert(arena.get_node("StoryBanner") != null, "StoryBanner 节点存在")
	assert(arena.get_node("DragOverlay") != null, "DragOverlay 节点存在")
	
	print("✔ [PASS] DuelArena 场景与所有核心组件及背景挂载正常！")
	arena.queue_free()
	
	print("\n[UI 场景实例化验证] 检验 DeckBuilder.tscn 卡组构筑器...")
	var builder_scene: PackedScene = load("res://scenes/DeckBuilder.tscn")
	if builder_scene == null:
		print("❌ 无法加载 res://scenes/DeckBuilder.tscn")
		quit(1)
		return
	
	var builder = builder_scene.instantiate()
	root.add_child(builder)
	
	assert(builder.get_node("Background") != null, "DeckBuilder Background 存在")
	assert(builder.get_node("TopBar/BtnBackToArena") != null, "BtnBackToArena 存在")
	assert(builder.get_node("TopBar/BtnStartDuel") != null, "BtnStartDuel 存在")
	assert(builder.get_node("MainLayout/LeftCol/CatalogScroll/CatalogGrid") != null, "CatalogGrid 存在")
	assert(builder.get_node("MainLayout/MiddleCol/DeckTabs/主卡组/MainScroll/MainDeckContainer") != null, "MainDeckContainer 存在")
	assert(builder.get_node("MainLayout/RightCol/InspectorPanel/VBox/InspName") != null, "Inspector 存在")
	assert(builder.get_node("ImportDialog") != null, "ImportDialog 存在")
	
	print("✔ [PASS] DeckBuilder.tscn 构筑器与所有核心筛选/列表/检视器挂载正常！")
	builder.queue_free()
	quit(0)
