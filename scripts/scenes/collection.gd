extends Control
## Koleksiyon (ticaret sandığı): yolculukta bulunan nadir mallar, 4 set x 3 parça.


func _ready() -> void:
	var box := UiKit.build_screen(self, 18)
	var top := HBoxContainer.new()
	var title := UiKit.label(tr("COLLECTION_TITLE"), 60, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var back := UiKit.button(tr("MENU"), SceneRouter.goto_menu, 100)
	back.size_flags_horizontal = Control.SIZE_FILL
	back.custom_minimum_size.x = 220
	top.add_child(back)
	box.add_child(top)
	box.add_child(UiKit.label(tr("COLLECTION_HELP") % Collection.SET_BONUS, 30, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 22)
	scroll.add_child(list)
	var inv := GameState.inventory()
	for s in Collection.SETS:
		var done: bool = GameState.sets_done().has(s["id"])
		var head := UiKit.label(tr("SET_" + str(s["id"]).to_upper()) + ("  ✓" if done else ""), 44,
				s["color"].lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT)
		list.add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		list.add_child(row)
		for it in s["items"]:
			row.add_child(ItemCard.new(it, int(inv.get(it, 0)), s["color"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
