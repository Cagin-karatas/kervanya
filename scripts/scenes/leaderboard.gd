extends Control
## Günün bulmacası sıralaması: bugünün en az hamleyle bitiren 20 oyuncusu (Supabase).
## Çevrim dışıysa açıklama gösterir.

var list: VBoxContainer
var status: Label


func _ready() -> void:
	var box := UiKit.build_screen(self, 16)
	box.add_child(UiKit.header(tr("LEADERBOARD_TITLE"), tr("MENU"), SceneRouter.goto_menu))
	status = UiKit.label(tr("ONLINE_LOADING"), 34, Color("#e9d8b8"))
	box.add_child(status)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style("paper", 26))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	box.add_child(UiKit.button(tr("DAILY_TITLE"), GameState.start_daily, 112, "gold"))
	_load()


func _load() -> void:
	if not OnlineService.available():
		status.text = tr("ONLINE_OFFLINE")
		return
	var rows: Array = await OnlineService.top_daily(GameState.today(), 20)
	if not is_inside_tree():
		return
	if rows.is_empty():
		status.text = tr("LEADERBOARD_EMPTY")
		return
	status.text = tr("LEADERBOARD_TODAY") % GameState.today()
	for i in range(rows.size()):
		list.add_child(_row(i + 1, rows[i]))


func _row(rank: int, r: Dictionary) -> Control:
	var me: bool = str(r.get("user_id", "")) == OnlineService.user_id()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var rk := UiKit.label(str(rank), 40, Color("#b04a28") if rank <= 3 else UiKit.INK_MUTED)
	rk.custom_minimum_size.x = 80
	h.add_child(rk)
	var nm := UiKit.label(str(r.get("name", "")) + ("  ←" if me else ""), 38,
			Color("#2f7a52") if me else UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.clip_text = true
	h.add_child(nm)
	h.add_child(UiKit.label(tr("MOVES_N") % int(r.get("moves", 0)), 36, UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT))
	return h


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneRouter.goto_menu()
