extends SceneTree
## Otomatik oyun testi: oyunu açılıştan başlatır, telefondaki gibi dokunma olayları
## (InputEventScreenTouch / ScreenDrag -> fare taklidi) gönderir, ekran görüntüsü alır.
##
## Kullanım (görüntü için sanal ekran gerekir):
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 540x960 \
##       -s tools/playtest.gd -- <çıktı_klasörü> <mod>
## Modlar:
##   full     : temiz kayıtla tüm senaryolar (kenar durumları, 10 bölüm, başarısızlık+ipucu, Türkçe)
##   persist  : önceki "full" koşusunun kaydı yeni süreçte korunmuş mu
##   layout   : bu çözünürlükte menü / bölüm 1 / bölüm 10 yerleşim kontrolü
##   demo     : ilk açılış gizlilik, günlük görev, reklamla devam, altın x2, kum/vaha, 31-60 dokunuşla

var out_dir := "user://playtest"
var mode := "full"
var passed := 0
var failed := 0
var notes: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		mode = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	Input.use_accumulated_input = false
	_main.call_deferred()


func _main() -> void:
	await frames(3)
	# Otomatik testte reklam ekranı beklenmez; "demo" dışındaki kiplerde reklam teklifi kapalı.
	root.get_node("AdsService").instant = true
	ProjectSettings.set_setting("kervanya/test_tools", true)   # yayında kapalı; testler gizli raporu da dener
	JourneyModel.events_off = mode != "events"
	root.get_node("GameState").tips_off = mode != "newplayer"
	if mode != "demo":
		root.get_node("RemoteConfig").override("ads_enabled", false)
	else:
		root.get_node("RemoteConfig").override("ads_enabled", true)   # 1.0 reklamsız; demo kipi eski akışı dener
		consent()
	match mode:
		"full":
			await run_full()
		"persist":
			await run_persist()
		"layout":
			await run_layout()
		"editor":
			await run_editor()
		"tutorial":
			await run_tutorial()
		"town":
			await run_town()
		"junction":
			await run_junction()
		"audio":
			await run_audio()
		"bridge":
			await run_bridge()
		"online":
			await run_online()
		"trade":
			await run_trade()
		"boost":
			await run_boost()
		"events":
			await run_events()
		"newplayer":
			await run_newplayer()
		"demo":
			await run_demo()
	print("\nSONUÇ [%s] %d geçti, %d başarısız" % [mode, passed, failed])
	for n in notes:
		print("  not: " + n)
	quit(0 if failed == 0 else 1)


# ------------------------------------------------------------------ yardımcılar

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("  BAŞARISIZ: " + msg)


## Gizlilik seçimi yapılmamışsa "istatistiğe izin ver" seçilmiş say (analitik testleri için).
func consent() -> void:
	if not gs().privacy_decided():
		gs().data["privacy_choices"] = {"analytics": true, "version": 1, "time": 0}


func frames(n: int = 1) -> void:
	for i in range(n):
		await process_frame


func shot(file_name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name + ".png"))


func gs() -> Node:
	return root.get_node("GameState")


func to_window(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func touch(p: Vector2, pressed: bool, index: int = 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = to_window(p)
	ev.pressed = pressed
	Input.parse_input_event(ev)
	await frames(2)


func drag_path(a: Vector2, b: Vector2, release := true, steps := 8) -> void:
	await touch(a, true)
	var prev := a
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var ev := InputEventScreenDrag.new()
		ev.index = 0
		ev.position = to_window(p)
		ev.relative = to_window(p) - to_window(prev)
		Input.parse_input_event(ev)
		prev = p
		await frames(1)
	if release:
		await touch(b, false)


func tap(p: Vector2, jitter := Vector2.ZERO) -> void:
	await touch(p, true)
	if jitter != Vector2.ZERO:
		var ev := InputEventScreenDrag.new()
		ev.index = 0
		ev.position = to_window(p + jitter)
		ev.relative = to_window(p + jitter) - to_window(p)
		Input.parse_input_event(ev)
		await frames(1)
	await touch(p + jitter, false)


func find_button(text: String) -> Button:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func tap_button(text: String) -> bool:
	var b := find_button(text)
	if b == null:
		check(false, "buton bulunamadı: " + text)
		return false
	await tap(b.get_global_rect().get_center())
	return true


func wait_scene(scene_name: String, max_frames := 240) -> bool:
	for i in range(max_frames):
		if current_scene != null and current_scene.name == scene_name:
			await frames(2)
			return true
		await process_frame
	check(false, "sahne açılmadı: " + scene_name + " (şu an: %s)" % (current_scene.name if current_scene else "yok"))
	return false


func t(key: String) -> String:
	return TranslationServer.translate(key)


# Tuval içi noktaları kök görünüm koordinatına çevir.
func slot_pos(canvas: PuzzleCanvas, type: int) -> Vector2:
	return canvas.get_global_transform() * canvas._slot_rects[type].get_center()


func cell_pos(canvas: PuzzleCanvas, c: Vector2i) -> Vector2:
	return canvas.get_global_transform() * canvas.cell_rect(c).get_center()


## Parmağın bırakılacağı nokta: sürüklenen parça parmağın üstünde durduğu için
## oyuncu gölgeyi kareye hizalar, parmak karenin biraz altında kalır.
func drop_pos(canvas: PuzzleCanvas, c: Vector2i) -> Vector2:
	return canvas.get_global_transform() * (canvas.cell_rect(c).get_center() - canvas.ghost_offset())


func open_level_from_menu(n: int) -> bool:
	if not await wait_scene("LevelSelect"):
		return false
	await frames(3)
	var b := find_button(str(n))
	if b != null and current_scene.get("scroll") != null:
		# Gerçek oyuncu gibi listeyi parmakla kaydır, sonra dokun.
		var sc: ScrollContainer = current_scene.scroll
		var area := sc.get_global_rect()
		var guard := 0
		while not area.encloses(b.get_global_rect()) and guard < 120:
			var up := b.get_global_rect().position.y < area.position.y
			var a := area.get_center() + Vector2(0, -area.size.y * 0.3 if up else area.size.y * 0.3)
			var before := sc.scroll_vertical
			await drag_path(a, a + Vector2(0, area.size.y * (0.5 if up else -0.5)), true, 12)
			await frames(3)
			if sc.scroll_vertical == before:
				check(false, "parmakla kaydırma listeyi hareket ettirmedi")
				break
			guard += 1
		check(area.encloses(b.get_global_rect()), "bölüm %d butonu kaydırarak görünür oldu" % n)
		check(current_scene.name == "LevelSelect", "kaydırma bölüm açmadı")
	await tap_button(str(n))
	return await wait_scene("PuzzleBoard")


## Bölümü kayıtlı çözümle, gerçek dokunuşlarla oynar.
func play_solution(board: Node) -> void:
	var canvas: PuzzleCanvas = board.canvas
	for p in board.level.solution:
		await drag_path(slot_pos(canvas, p["type"]), drop_pos(canvas, p["cell"]))
		var guard := 0
		while board.model.has_tile(p["cell"]) and board.model.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4 and not board.model.is_finished():
			await tap(cell_pos(canvas, p["cell"]))
			guard += 1


# ------------------------------------------------------------------ senaryolar

func run_full() -> void:
	var sm = root.get_node("SaveManager")
	for p in [sm.save_path, sm.backup_path(), sm.tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	gs().data = sm.load_data()
	consent()
	root.get_node("AnalyticsService").clear()
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await shot("01_menu_temiz")
	check(find_button("1") != null and not find_button("1").disabled, "bölüm 1 açık")
	check(find_button("2") != null and find_button("2").disabled, "bölüm 2 kilitli")

	# --- Kenar durumları (bölüm 1)
	await open_level_from_menu(1)
	var board: Node = current_scene
	var canvas: PuzzleCanvas = board.canvas
	var m: BoardModel = board.model
	var S := TileDefs.Type.STRAIGHT
	var lvl: LevelData = board.level

	await drag_path(slot_pos(canvas, S), drop_pos(canvas, lvl.start_cell))
	check(m.tray_count(S) == 3 and m.moves_used == 0, "başlangıç köyüne bırakma reddedilir")
	await drag_path(slot_pos(canvas, S), canvas.get_global_transform() * canvas._tray_rect.get_center() + Vector2(0, 60))
	check(m.tray_count(S) == 3 and m.moves_used == 0, "tepsiye geri bırakma değişiklik yapmaz")
	await drag_path(slot_pos(canvas, S), drop_pos(canvas, Vector2i(1, 1)))
	check(m.has_tile(Vector2i(1, 1)) and m.tray_count(S) == 2 and m.moves_used == 1, "tepsiden yerleştirme")
	var rot_before: int = m.tiles[Vector2i(1, 1)]["rot"] if m.has_tile(Vector2i(1, 1)) else -1
	await tap(cell_pos(canvas, Vector2i(1, 1)), Vector2(6, 4))
	check(m.has_tile(Vector2i(1, 1)) and m.tiles[Vector2i(1, 1)]["rot"] != rot_before and m.moves_used == 2,
			"titrek dokunuş taşıma değil döndürme sayılır")
	await drag_path(cell_pos(canvas, Vector2i(1, 1)), drop_pos(canvas, Vector2i(3, 3)))
	check(m.has_tile(Vector2i(3, 3)) and not m.has_tile(Vector2i(1, 1)) and m.moves_used == 3, "parça taşıma")
	await drag_path(cell_pos(canvas, Vector2i(3, 3)), slot_pos(canvas, S))
	check(not m.has_tile(Vector2i(3, 3)) and m.tray_count(S) == 3 and m.moves_used == 3, "tepsiye geri sürükleme")
	await tap_button(t("UNDO"))
	check(m.has_tile(Vector2i(3, 3)) and m.tray_count(S) == 2, "geri al butonu")
	# Sürükleme sırasında uygulama arka plana geçer.
	await drag_path(slot_pos(canvas, S), drop_pos(canvas, Vector2i(2, 4)), false)
	canvas.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await touch(drop_pos(canvas, Vector2i(2, 4)), false)
	check(not m.has_tile(Vector2i(2, 4)) and m.tray_count(S) == 2, "arka plana geçişte sürükleme iptal, parça kaybı yok")
	# Sürüklerken ikinci parmak.
	await drag_path(slot_pos(canvas, S), drop_pos(canvas, Vector2i(2, 4)), false)
	await touch(cell_pos(canvas, Vector2i(0, 0)), true, 1)
	await touch(cell_pos(canvas, Vector2i(0, 0)), false, 1)
	await touch(drop_pos(canvas, Vector2i(2, 4)), false)
	check(m.tray_count(S) + m.placed_count(S) == 3, "ikinci parmak parça sayısını bozmaz")
	notes.append("ikinci parmakla sürükleme sonucu: kare (2,4) %s" % ("dolu" if m.has_tile(Vector2i(2, 4)) else "boş"))
	# Hızlı art arda dokunuşlar.
	var before := m.signature()
	for i in range(2):
		await touch(cell_pos(canvas, Vector2i(3, 3)), true)
		await touch(cell_pos(canvas, Vector2i(3, 3)), false)
	check(m.tray_count(S) + m.placed_count(S) == 3 and m.has_tile(Vector2i(3, 3)), "hızlı dokunuşlar parça kaybettirmez")
	check(m.signature() != before, "hızlı dokunuşlar döndürme olarak işlendi")
	await shot("02_bolum1_kenar_durumlari")
	await tap_button(t("RESTART"))
	check(m.moves_used == 0 and m.tiles.is_empty() and m.tray_count(S) == 3, "baştan butonu")
	board.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(await wait_scene("LevelSelect"), "geri tuşu menüye döner")

	# --- 10 bölümü baştan sona oyna
	await open_level_from_menu(1)
	var n_levels: int = gs().level_count()
	for i in range(n_levels):
		board = current_scene
		var t0 := Time.get_ticks_msec()
		await play_solution(board)
		var used: int = board.model.moves_used
		var limit: int = board.level.move_limit
		check(board.model.is_complete(), "bölüm %d dokunuşlarla tamamlandı" % (i + 1))
		if i == 0 or i == 7:
			await shot("03_bolum%d_tamam" % (i + 1))
		if not await through_journey(i == 0):
			return
		var r: Dictionary = gs().last_result
		check(r.get("won", false) and r.get("stars", 0) == 3, "bölüm %d: kazanıldı, 3 yıldız (yıldız=%s, hamle=%d)" % [i + 1, r.get("stars"), used])
		notes.append("bölüm %d: %d hamle / limit %d, %d yıldız, %d ms" % [i + 1, used, limit, r.get("stars", 0), Time.get_ticks_msec() - t0])
		if i == 0:
			await shot("04_sonuc_bolum1")
		if i < n_levels - 1:
			await tap_button(t("NEXT"))
			await wait_scene("PuzzleBoard")
	check(find_button(t("NEXT")) == null, "son bölümde 'sonraki' yok")
	await shot("05_sonuc_son_bolum")
	check(int(gs().data["last_completed_level"]) == n_levels, "kayıtta tüm bölümler bitti")
	var gold := int(gs().data["currencies"].get("gold", 0))
	notes.append("toplam altın: %d, ticaret malı: %d" % [gold, int(gs().data["currencies"].get("trade_goods", 0))])
	check(gold >= n_levels * 15, "bölüm ödülleri altına eklendi (%d)" % gold)
	await tap_button(t("MENU"))
	await wait_scene("LevelSelect")
	var all_open := true
	for i in range(n_levels):
		var b := find_button(str(i + 1))
		all_open = all_open and b != null and not b.disabled
	check(all_open, "tüm bölümler açıldı")
	await shot("06_menu_hepsi_acik")

	# --- Hamle bitimi, 3 başarısızlık ve ipucu (bölüm 5)
	await open_level_from_menu(5)
	for attempt in range(3):
		board = current_scene
		canvas = board.canvas
		m = board.model
		var c: Vector2i = board.level.solution[0]["cell"]
		await drag_path(slot_pos(canvas, board.level.solution[0]["type"]), drop_pos(canvas, c))
		var guard := 0
		while not m.is_finished() and guard < 30:
			await tap(cell_pos(canvas, c))
			guard += 1
		check(m.is_failed(), "deneme %d: hamle bitince başarısız" % (attempt + 1))
		await wait_scene("ResultScreen")
		check(not gs().last_result.get("won", true), "başarısız sonuç ekranı")
		if attempt == 0:
			await shot("07_hamle_bitti")
		await tap_button(t("RETRY"))
		await wait_scene("PuzzleBoard")
	board = current_scene
	check(board.canvas.show_hint, "3 başarısızlık sonrası ipucu görünür")
	await shot("08_ipucu")
	await play_solution(board)
	check(board.model.is_complete(), "ipucuyla bölüm 5 tamamlandı")
	await through_journey(false)

	# --- Türkçe
	await tap_button(t("MENU"))
	TranslationServer.set_locale("tr")
	await open_level_from_menu(8)
	board = current_scene
	check(find_button("Geri al") != null and find_button("Baştan") != null, "Türkçe butonlar")
	# Sürükleme anında ekran görüntüsü + kaba performans ölçümü
	canvas = board.canvas
	var sol0: Dictionary = board.level.solution[0]
	await drag_path(slot_pos(canvas, sol0["type"]), drop_pos(canvas, sol0["cell"]), false)
	await shot("09_turkce_surukleme")
	var t_start := Time.get_ticks_usec()
	for i in range(120):
		var ev := InputEventScreenDrag.new()
		ev.index = 0
		ev.position = to_window(drop_pos(canvas, sol0["cell"]) + Vector2(sin(i * 0.2) * 150.0, 0))
		Input.parse_input_event(ev)
		await process_frame
	var avg_ms := (Time.get_ticks_usec() - t_start) / 120.0 / 1000.0
	notes.append("sürükleme sırasında ortalama kare süresi (sanal ekran, yazılımsal GL): %.2f ms" % avg_ms)
	await touch(drop_pos(canvas, sol0["cell"]), false)

	# --- Analitik kaydı ve gizli test raporu
	current_scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_scene("LevelSelect")
	var evs: Array = root.get_node("AnalyticsService").read_events()
	var counts := {}
	for e in evs:
		counts[e["event"]] = int(counts.get(e["event"], 0)) + 1
	notes.append("kaydedilen olaylar: %s" % JSON.stringify(counts))
	check(int(counts.get("level_complete", 0)) == gs().level_count() + 1, "tüm bölümler + bölüm 5 tekrarı kadar level_complete")
	check(int(counts.get("journey_complete", 0)) == int(counts.get("level_complete", 0)), "her kazanılan bölümden sonra yolculuk")
	check(int(counts.get("level_fail", 0)) == 3, "3 level_fail")
	check(counts.has("tile_placed") and counts.has("tile_rotated") and counts.has("tile_undo") and counts.has("level_restart") and counts.has("level_quit") and counts.has("assist_triggered") and counts.has("tutorial_complete"), "beklenen olay türleri kaydedildi")
	var title: Control = null
	for l in current_scene.find_children("*", "Label", true, false):
		if l.text == "KERVANYA":
			title = l
	for i in range(5):
		await tap(title.get_global_rect().get_center())
	check(await wait_scene("TestReport"), "başlığa 5 dokunuş test raporunu açar")
	await shot("11_test_raporu")
	var testers := TestReport.build(root.get_node("AnalyticsService").read_events())
	check(testers.size() == 1 and testers[0]["reached_level3_s"] >= 0, "rapor: testçi 1 3. bölüme ulaştı")
	await tap_button("Yeni testçi")
	check(current_scene.name == "TestReport", "ilk dokunuş sadece onay ister")
	await tap_button("Emin misin?")
	check(await wait_scene("LevelSelect"), "yeni testçi menüye döner")
	check(int(gs().data["test_tester"]) == 2 and int(gs().data["last_completed_level"]) == 0, "testçi 2, ilerleme sıfır")
	check(find_button("2") != null and find_button("2").disabled, "yeni testçide bölüm 2 kilitli")


## "full" senaryosundan sonra çalışır: o senaryo sonunda yeni testçi başlatıp ilerlemeyi sıfırlar,
## altın ve analitik ise kalır. Yeniden açılışta bu durum aynen geri gelmeli.
func run_persist() -> void:
	var d: Dictionary = gs().data
	check(int(d["test_tester"]) == 2, "yeniden açılışta testçi numarası korundu (%s)" % d["test_tester"])
	check(int(d["last_completed_level"]) == 0, "yeni testçinin sıfır ilerlemesi korundu (%s)" % d["last_completed_level"])
	var evs: Array = root.get_node("AnalyticsService").read_events()
	var done := 0
	for e in evs:
		if e["event"] == "level_complete":
			done += 1
	check(done == gs().level_count() + 1, "analitik kaydı yeniden açılışta duruyor (%d level_complete)" % done)
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await shot("10_yeniden_acilis_menu")


func run_layout() -> void:
	var vp := root.get_visible_rect()
	var tag := "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]
	notes.append("pencere %s -> mantıksal görünüm %dx%d" % [tag, vp.size.x, vp.size.y])
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	_check_controls_inside(vp, "menü")
	await shot("layout_%s_menu" % tag)
	for n in [1, 10]:
		gs().current_level_index = n - 1
		change_scene_to_file("res://scenes/puzzle_board.tscn")
		await wait_scene("PuzzleBoard")
		var canvas: PuzzleCanvas = current_scene.canvas
		var lvl: LevelData = current_scene.level
		var board_rect := Rect2(canvas._origin, Vector2(lvl.grid_width, lvl.grid_height) * canvas._cell)
		var local := Rect2(Vector2.ZERO, canvas.size)
		check(local.encloses(board_rect), "%s bölüm %d: tahta tuvalin içinde" % [tag, n])
		for s in canvas._slot_rects.values():
			check(local.encloses(s), "%s bölüm %d: tepsi tuvalin içinde" % [tag, n])
		check(not board_rect.intersects(canvas._tray_rect), "%s bölüm %d: tahta ve tepsi çakışmıyor" % [tag, n])
		_check_controls_inside(vp, "bölüm %d" % n)
		var cell_px: float = canvas._cell * root.get_final_transform().get_scale().x
		notes.append("%s bölüm %d: kare %.0f mantıksal birim = %.0f ekran pikseli" % [tag, n, canvas._cell, cell_px])
		check(canvas._cell >= 110.0, "%s bölüm %d: kare dokunma için yeterince büyük (%.0f)" % [tag, n, canvas._cell])
		await shot("layout_%s_bolum%d" % [tag, n])


func _check_controls_inside(vp: Rect2, where: String) -> void:
	for c in current_scene.find_children("*", "Control", true, false):
		if c is Button or c is Label:
			if _inside_scroll(c):
				continue
			if c.is_visible_in_tree() and not vp.grow(1.0).encloses(c.get_global_rect()):
				check(false, "%s: '%s' ekran dışına taşıyor %s" % [where, c.get("text"), c.get_global_rect()])
				return
	check(true, where)


## Kaydırılan listedeki öğeler ekran dışında olabilir; kaydırma kutusunun kendisi denetlenir.
func _inside_scroll(c: Node) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func run_editor() -> void:
	var an = root.get_node("AnalyticsService")
	var events_before: int = an.read_events().size()
	change_scene_to_file("res://scenes/level_editor.tscn")
	await wait_scene("LevelEditor")
	var ed: Node = current_scene
	var g: EditorGrid = ed.grid
	await shot("e1_editor_bos")
	# Kapalı kare boya: (2,1),(2,2),(2,3) sürükleyerek
	var gt := g.get_global_transform()
	g._layout()
	var p := func(c: Vector2i) -> Vector2: return gt * g._rect(c).get_center()
	await drag_path(p.call(Vector2i(2, 1)), p.call(Vector2i(2, 3)), true, 12)
	check(g.data["blocked_cells"].size() == 3, "sürükleyerek 3 kapalı kare boyandı (%d)" % g.data["blocked_cells"].size())
	await tap_button("Çöz")
	check(ed.status.text.begins_with("Çözülebilir"), "çöz: %s" % ed.status.text)
	check(g.solution.size() > 0, "çözüm önizlemesi çizildi")
	await shot("e2_editor_cozum")
	# Çözümsüz durum: tüm sütunu kapat
	await drag_path(p.call(Vector2i(2, 0)), p.call(Vector2i(2, 4)), true, 12)
	await tap_button("Çöz")
	check(ed.status.text.begins_with("Sorun"), "kapalı sütunla çözümsüz: %s" % ed.status.text)
	# Rastgele üretim
	ed.spins["w"].value = 6
	ed.spins["h"].value = 6
	ed.spins["pois"].value = 1
	ed.spins["seed"].value = 42
	await tap_button("Rastgele")
	check(ed.status.text.contains("Seed 42 üretildi") and ed.status.text.contains("Çözülebilir"), "rastgele: %s" % ed.status.text)
	var draft_json := JSON.stringify(gs().editor_draft)
	await shot("e3_editor_rastgele")
	# Dene: bölümü oyna ve editöre dön
	await tap_button("Dene")
	check(await wait_scene("PuzzleBoard"), "Dene bulmaca ekranını açar")
	await play_solution(current_scene)
	check(current_scene.model.is_complete(), "editör bölümü dokunuşlarla çözüldü")
	await shot("e4_editor_dene")
	check(await wait_scene("LevelEditor", 400), "Dene bitince editöre döner")
	check(gs().test_level == null, "test bölümü temizlendi")
	check(JSON.stringify(gs().editor_draft) == draft_json, "taslak korundu")
	check(an.read_events().size() == events_before, "editör testi analitiğe yazılmadı")
	# Kaydet: yeni numaraya yaz, sonra geri al
	ed = current_scene
	var n: int = gs().level_count() + 1
	ed.number_spin.value = n
	await tap_button("Kaydet")
	var path := "res://levels/level_%03d.json" % n
	check(FileAccess.file_exists(path) and gs().level_count() == n, "bölüm %d kaydedildi ve kataloğa eklendi" % n)
	if FileAccess.file_exists(path):
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved["level_id"] == "w%d_c%d_l%03d" % [(n - 1) / 100 + 1, ((n - 1) % 100) / 20 + 1, n] and saved.has("solution"), "kayıtlı bölüm kimliği ve çözümü")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		gs().load_levels()
	# Yükle
	ed.number_spin.value = 8
	await tap_button("Yükle")
	check(ed.status.text.begins_with("Bölüm 8 yüklendi") and gs().editor_draft["level_id"] == "w1_c1_l008", "bölüm 8 yüklendi")
	await shot("e5_editor_yukle")


func run_tutorial() -> void:
	gs().current_level_index = 0
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	var board: Node = current_scene
	var canvas: PuzzleCanvas = board.canvas
	check(canvas.tutorial_mode == "drag" and canvas._drag_hint_active(), "bölüm 1: sürükleme ipucu açık")
	await create_timer(0.7).timeout
	await shot("t1_surukleme_ipucu")
	# Tepsiye sadece dokunma
	await tap(slot_pos(canvas, TileDefs.Type.STRAIGHT))
	check(board.info_label.text == t("TAP_TRAY"), "tepsiye dokununca yönlendirme: %s" % board.info_label.text)
	check(board.model.tiles.is_empty(), "dokunma parça yerleştirmedi")
	var p0: Dictionary = board.level.solution[0]
	await drag_path(slot_pos(canvas, p0["type"]), drop_pos(canvas, p0["cell"]))
	check(not board.model.tiles.is_empty() and not canvas._drag_hint_active(), "ilk yerleştirmeden sonra ipucu kapanır")
	# Bölüm 2: döndürme ipucu
	gs().current_level_index = 1
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await frames(2)
	await wait_scene("PuzzleBoard")
	board = current_scene
	canvas = board.canvas
	check(canvas.tutorial_mode == "rotate" and canvas._rotate_hint_cell().x < 0, "bölüm 2: yanlış parça yokken döndürme ipucu yok")
	var corner: Dictionary = {}
	for h in board.level.solution:
		if h["type"] == TileDefs.Type.CORNER:
			corner = h
	await drag_path(slot_pos(canvas, corner["type"]), drop_pos(canvas, corner["cell"]))
	var c: Vector2i = corner["cell"]
	board.model.tiles[c]["rot"] = (int(corner["rot"]) + 1) % 4  # testte yanlış yöne çevir
	await frames(2)
	check(canvas._rotate_hint_cell() == c, "yanlış yöndeki parçada döndürme ipucu")
	await shot("t2_dondurme_ipucu")
	await tap(cell_pos(canvas, c))
	check(canvas._rotate_hint_cell().x < 0, "ilk döndürmeden sonra ipucu kapanır")
	# Geçersiz kare işareti
	await drag_path(slot_pos(canvas, TileDefs.Type.STRAIGHT), drop_pos(canvas, board.level.start_cell), false)
	await shot("t3_gecersiz_kare")
	await touch(drop_pos(canvas, board.level.start_cell), false)


## Bulmaca kazanılınca açılan yolculuğu geçer: play=true ise gerçek kaydırmalarla taşlardan
## kaçarak oynar, değilse "Atla" butonuna dokunur. Sonuç ekranını bekler.
func through_journey(play: bool) -> bool:
	if not await wait_scene("Journey"):
		return false
	var j: Node = current_scene
	if play:
		# Parmak basılı tutulup kervan otomatik pilotun seçtiği noktaya sürüklenir (gerçek dokunma olayları).
		var pilot = load("res://tests/run_tests.gd")
		var shot_taken := false
		var guard := 0
		var view: Control = j.view
		var held := false
		while is_instance_valid(j) and current_scene == j and not j.model.finished and guard < 6000:
			var m: JourneyModel = j.model
			var sp: Vector2 = view.get_global_transform() * view.to_screen(pilot.autopilot(m))
			if not held:
				await touch(sp, true)
				held = true
			else:
				var ev := InputEventScreenDrag.new()
				ev.index = 0
				ev.position = to_window(sp)
				Input.parse_input_event(ev)
			if not shot_taken and is_instance_valid(j) and j.model.progress() > 0.35:
				await shot("12_yolculuk")
				shot_taken = true
			await process_frame
			guard += 1
		if held:
			await touch(Vector2(10, 10), false)
		var res: Dictionary = gs().last_result.get("journey", {})
		notes.append("yolculuk: %s" % JSON.stringify(res))
		check(res.get("completed", false) and int(res.get("hits", 99)) <= 2, "yolculuk parmakla sürülerek kapıya varıldı")
	else:
		await tap_button(t("SKIP"))
	return await wait_scene("ResultScreen", 400)


func run_town() -> void:
	var d: Dictionary = gs().data
	d["currencies"] = {"gold": 25, "trade_goods": 0}
	d["building_levels"] = {}
	d["last_completed_level"] = 2
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	check(find_button(t("TOWN") + "  !") != null, "menüde kasaba butonu, yükseltme işaretiyle")
	await tap_button(t("TOWN") + "  !")
	check(await wait_scene("Town"), "kasaba açıldı")
	await shot("k1_kasaba_bos")
	var town: Node = current_scene
	# Meydanda binaya dokun → alttaki kart o binayı gösterir
	await tap(town.scene.button_for("pazar").get_global_rect().get_center())
	check(town.selected == "pazar" and town.upgrade_button.disabled, "pazar seçildi, kilitli")
	await tap(town.scene.button_for("kervansaray").get_global_rect().get_center())
	check(town.selected == "kervansaray", "kervansaray seçildi")
	await tap(town.upgrade_button.get_global_rect().get_center())
	check(TownModel.level_of(d, "kervansaray") == 1 and int(d["currencies"]["gold"]) == 10, "dokunarak kervansaray kuruldu, 15 altın düştü")
	check(town.upgrade_button.disabled, "altın bitince geliştir kapalı")
	# Kayıt kalıcı mı
	var saved: Dictionary = root.get_node("SaveManager").load_data()
	check(int(saved["building_levels"].get("kervansaray", 0)) == 1, "bina seviyesi kaydedildi")
	# Zengin oyuncu: pazar ve kuyu açılır
	d["currencies"] = {"gold": 900, "trade_goods": 5}
	d["last_completed_level"] = 10
	change_scene_to_file("res://scenes/town.tscn")
	await frames(2)
	await wait_scene("Town")
	town = current_scene
	for id in ["pazar", "kuyu", "kervansaray", "pazar"]:
		await tap(town.scene.button_for(id).get_global_rect().get_center())
		await tap(town.upgrade_button.get_global_rect().get_center())
	check(TownModel.level_of(d, "pazar") == 2 and TownModel.level_of(d, "kuyu") == 1 and TownModel.level_of(d, "kervansaray") == 2, "pazar 2, kuyu 1, kervansaray 2")
	await create_timer(0.6).timeout
	await shot("k2_kasaba_gelisti")
	# Etkiler oyunda: bölüm 1'i oyna, pazar bonusu ve kuyu toleransı
	var gold_before := int(d["currencies"]["gold"])
	gs().current_level_index = 0
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await play_solution(current_scene)
	check(await wait_scene("Journey"), "yolculuk açıldı")
	check(current_scene.model.max_hits == JourneyModel.MAX_HITS + 1, "kuyu: yolculukta +1 çarpma hakkı")
	await tap_button(t("SKIP"))
	await wait_scene("ResultScreen")
	var r: Dictionary = gs().last_result
	check(int(r.get("gold_bonus_pct", 0)) == 20, "pazar 2: +%20 bulmaca altını")
	notes.append("bölüm 1 tekrar: %d altın (önce %d, sonra %d)" % [r.get("gold_puzzle", 0), gold_before, int(d["currencies"]["gold"])])
	await shot("k3_sonuc_bonus")
	check(find_button(t("TOWN")) != null or find_button(t("TOWN") + "  !") != null, "sonuç ekranında kasaba butonu")


func run_junction() -> void:
	var idx := -1
	for i in range(gs().level_count()):
		if gs().levels[i].tutorial_key == "TUT_JUNCTION":
			idx = i
	check(idx >= 0, "kavşak öğretim bölümü bulundu")
	gs().current_level_index = idx
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	var board: Node = current_scene
	var canvas: PuzzleCanvas = board.canvas
	check(canvas.tutorial_mode == "junction" and canvas._drag_hint_active(), "kavşak ipucu açık")
	check(canvas._slot_rects.has(TileDefs.Type.JUNCTION), "tepside kavşak var")
	await create_timer(0.8).timeout
	await shot("j1_kavsak_ipucu")
	await play_solution(board)
	check(board.model.is_complete(), "bölüm %d (kavşak) dokunuşlarla çözüldü" % (idx + 1))
	check(board.model.placed_count(TileDefs.Type.JUNCTION) >= 1, "kavşak yerleştirildi")
	await shot("j2_kavsak_cozuldu")
	# Kavşaksız bölümde tepside kavşak yuvası görünmez
	gs().current_level_index = 0
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await frames(2)
	await wait_scene("PuzzleBoard")
	check(current_scene.canvas._slot_rects.size() == 1, "bölüm 1 tepsisinde yalnız düz parça")


## Çevrim içi ekranlar ağ olmadan: menü kısayolları, yarış kodu, sıralama, ayarlar; hiçbiri çökmez.
func run_online() -> void:
	var online: Node = root.get_node("OnlineService")
	check(online.offline, "oyun testinde ağa çıkılmıyor")
	gs().data["last_completed_level"] = 12
	gs().data["settings"].erase("player_name")
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await frames(3)
	await shot("o1_menu")
	check(find_button(t("RACE_TITLE")) != null, "menüde yarış kısayolu")
	check(current_scene.find_child("SettingsButton", true, false) != null, "başlıkta ayarlar dişlisi")
	await tap_button(t("RACE_TITLE"))
	check(await wait_scene("Race"), "yarış ekranı açıldı")
	var race: Node = current_scene
	check(race.join_button.disabled and race.status.text == t("ONLINE_OFFLINE"), "çevrim dışıyken katıl kapalı, açıklama var")
	race.code_edit.text = "ab"
	race._join()
	check(race.status.text == t("RACE_BAD_CODE"), "hatalı kod uyarısı")
	await shot("o2_yaris")
	SceneRouter_goto("goto_leaderboard")
	check(await wait_scene("Leaderboard"), "sıralama ekranı açıldı")
	await frames(3)
	check(current_scene.status.text == t("ONLINE_OFFLINE"), "sıralama çevrim dışı mesajı")
	await shot("o3_siralama")
	SceneRouter_goto("goto_settings")
	check(await wait_scene("Settings"), "ayarlar açıldı")
	await frames(3)
	var st: Node = current_scene
	check(st.name_edit != null and st.name_edit.text.begins_with("Kervancı"), "varsayılan takma ad")
	st.name_edit.text = "  Çağın<>  "
	st._save_name()
	check(str(gs().data["settings"]["player_name"]) == "Çağın", "takma ad temizlenip kaydedildi")
	check(st._toggles.has("cloud_save"), "bulut yedeği anahtarı")
	await shot("o4_ayarlar")
	# Yarış kipinde bulmaca: açıklama şeridi yarışı gösterir
	gs().race = {"code": "ABC234", "level_index": 0, "entries": [{"user_id": "x", "name": "Ali", "moves": 5, "stars": 3}]}
	gs().current_level_index = 0
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await frames(3)
	check(current_scene.info_label.text == t("RACE_INFO") % ["ABC234", 5], "bulmacada yarış bilgisi")
	await shot("o5_yaris_bolum")
	gs().race = {}


## Ticaret: kasabadan pazara git, Taş Vadi'de tuz al, Nehir Boyu'nda kârla sat; yolculukta yük kazan/kaybet.
func run_trade() -> void:
	var d: Dictionary = gs().data
	d["currencies"] = {"gold": 200, "trade_goods": 0}
	d["building_levels"] = {"kervansaray": 1, "pazar": 1}
	d["last_completed_level"] = 22
	d["caravan_region"] = 0
	d["cargo"] = {}
	change_scene_to_file("res://scenes/town.tscn")
	await wait_scene("Town")
	await frames(2)
	var town: Node = current_scene
	await tap(town.scene.button_for("pazar").get_global_rect().get_center())
	check(town.market_button.visible, "pazar kartında 'Pazara git'")
	await tap(town.market_button.get_global_rect().get_center())
	check(await wait_scene("Market"), "pazar ekranı açıldı")
	await frames(3)
	var m: Node = current_scene
	check(m._rows["cay"]["buy"].visible == false, "Taş Vadi'de çay satılmıyor (aranıyor)")
	check(not m._rows["baharat"]["card"].visible and m._locked_label.visible, "Kum Denizi malı kilitli, özet satırda")
	var gold0 := int(d["currencies"]["gold"])
	for i in range(3):
		await tap(m._rows["tuz"]["buy"].get_global_rect().get_center())
	check(TradeModel.qty(d, "tuz") == 3, "dokunarak 3 tuz alındı")
	check(int(d["currencies"]["gold"]) < gold0, "altın düştü")
	await shot("t1_pazar_tas_vadi")
	# Kervan Nehir Boyu'na varır (bölüm 21 kazanılmış gibi), orada sat
	gs().record_win(20, gs().levels[20].star_thresholds[0])
	check(gs().caravan_region() == 1 and int(gs().last_result.get("arrived_region", -1)) == 1, "kervan Nehir Boyu'na vardı")
	var before := int(d["currencies"]["gold"])
	change_scene_to_file("res://scenes/market.tscn")
	await wait_scene("Market")
	await frames(3)
	m = current_scene
	for i in range(3):
		await tap(m._rows["tuz"]["sell"].get_global_rect().get_center())
	check(TradeModel.qty(d, "tuz") == 0 and int(d["currencies"]["gold"]) > before, "tuz Nehir Boyu'nda satıldı")
	check(int(gs().stats().get("trade_profit", 0)) > 0, "kâr istatistiğe yazıldı (%d)" % int(gs().stats().get("trade_profit", 0)))
	await shot("t2_pazar_nehir")
	# Yolculuk: 2 sandık bulundu, 1 çarpma
	gs().last_result = {"level_index": 20, "won": true}
	gs().record_journey({"gold": 4, "bonuses": 2, "hits": 1, "rare": 2, "completed": true})
	var lr: Dictionary = gs().last_result
	check(lr["cargo_found"].size() == 2 and lr["cargo_lost"].size() == 1, "yolculukta 2 yük bulundu, 1 düştü")
	check(TradeModel.qty(d, "cay") == 1, "net 1 çay kaldı")
	change_scene_to_file("res://scenes/result_screen.tscn")
	await wait_scene("ResultScreen")
	await frames(3)
	check(find_button(t("MARKET_TITLE")) != null, "sonuç ekranında pazar düğmesi")
	await shot("t3_sonuc_yuk")


## Güçlendirmeler: hediye, kazma ile kaya kırma, su tulumu, pusula; kasabada üretimi toplama ve mühür takası.
func run_boost() -> void:
	var d: Dictionary = gs().data
	d["last_completed_level"] = 14
	d.erase("boosters")
	d.erase("boosters_gift")
	d["building_levels"] = {"kervansaray": 2, "atolye": 1, "han": 1}
	d["currencies"]["caravan_seal"] = 3
	# Kayalı bir bölüm seç
	var idx := 4
	for i in range(4, 14):
		if not gs().levels[i].blocked_cells.is_empty():
			idx = i
			break
	gs().current_level_index = idx
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await frames(3)
	var b: Node = current_scene
	check(b.booster_buttons.size() == 3 and b.info_label.text == t("BOOSTERS_GIFT"), "güçlendirme çubuğu ve hediye mesajı")
	check(Production.count(d, "pickaxe") == 1, "hediye kazma")
	await shot("b1_guclendirme")
	var rock: Vector2i = b.level.blocked_cells[0]
	await tap(b.booster_buttons["pickaxe"].get_global_rect().get_center())
	check(b.canvas.pick_rock, "kazma seçildi, kaya bekleniyor")
	await tap(b.canvas.get_global_transform() * b.canvas.cell_rect(rock).get_center())
	await frames(2)
	check(not b.model.is_blocked(rock) and Production.count(d, "pickaxe") == 0, "dokunulan kaya kırıldı")
	var left: int = b.model.moves_left()
	await tap(b.booster_buttons["waterskin"].get_global_rect().get_center())
	check(b.model.moves_left() == left + Production.WATER_MOVES, "su tulumu +3 hamle")
	await tap(b.booster_buttons["compass"].get_global_rect().get_center())
	check(b.info_label.text == t("BOOST_COMPASS_DONE") and Production.count(d, "compass") == 0, "pusula ipucu gösterdi")
	await tap(b.booster_buttons["compass"].get_global_rect().get_center())
	check(b.info_label.text == t("BOOST_NONE"), "kalmayınca uyarı")
	await shot("b2_kaya_kirildi")
	# Kasaba: Atölye üretimi (saati ileri al) ve Han'da mühür takası
	d["production"] = {"atolye": {"since": gs().now_unix() - 20 * 3600}}
	change_scene_to_file("res://scenes/town.tscn")
	await wait_scene("Town")
	await frames(3)
	var town: Node = current_scene
	await tap(town.scene.button_for("atolye").get_global_rect().get_center())
	check(town.collect_button.visible and not town.collect_button.disabled, "Atölye'de toplanacak kazma var")
	await shot("b3_kasaba_uretim")
	await tap(town.collect_button.get_global_rect().get_center())
	check(Production.count(d, "pickaxe") == 2, "2 kazma toplandı")
	await tap(town.scene.button_for("han").get_global_rect().get_center())
	check(town._trade_row.visible, "Han'da mühür takası")
	await tap(town._trade_buttons["compass"].get_global_rect().get_center())
	check(Production.count(d, "compass") == 1 and gs().seals() == 0, "3 mühür → pusula")


## Yol olayları: bölüm 25 yolculuğunda iki işaret; kervanı sür, kartta seçim yap, sonucu doğrula.
func run_events() -> void:
	gs().last_result = {"level_index": 24, "won": true}
	gs().current_level_index = 24
	change_scene_to_file("res://scenes/journey.tscn")
	check(await wait_scene("Journey"), "yolculuk açıldı")
	var j: Node = current_scene
	check(j.model.events.size() == 2, "bölüm 25'te iki yol olayı (%d)" % j.model.events.size())
	j._countdown = 0.0
	var seen := 0
	var frames_left := 2400
	while frames_left > 0 and not j.model.finished:
		frames_left -= 1
		if j._event_open:
			await shot("e%d_olay_%s" % [seen + 1, j.model.pending.get("kind", "")])
			var dlg := j.get_node_or_null("AskDialog")
			check(dlg != null, "olay kartı açık")
			var kind: String = j.model.pending.get("kind", "")
			await tap_button(t("EV_" + kind.to_upper() + "_A"))
			await frames(2)
			check(j.model.pending.is_empty() and not j._event_open, "olay çözüldü (%s)" % kind)
			seen += 1
		else:
			# Parmağı kervanın biraz önüne koy, düz yukarı sür
			var vp: Vector2 = j.view.to_screen(j.model.pos + Vector2(0, -260))
			j.model.set_target(j.model.pos + Vector2(0, -260))
			await process_frame
	check(seen == 2, "iki olay da karşılandı (%d)" % seen)
	check(j.model.result()["events"].size() == 2, "olaylar sonuca yazıldı")


## Açık bir ipucu kartı varsa görüntüsünü alıp "Anladım" ile kapatır.
func dismiss_tip(shot_name: String) -> void:
	await frames(3)
	if current_scene != null and current_scene.find_child("TipDialog", true, false) != null:
		await shot(shot_name)
		await tap_button(t("TIP_OK"))
		await frames(2)


## Yeni oyuncu turu: temiz kayıtla ilk açılıştan başlayıp her ekranın görüntüsünü alır (görsel QA).
func run_newplayer() -> void:
	JourneyModel.events_off = false
	var sm = root.get_node("SaveManager")
	for p in [sm.save_path, sm.backup_path(), sm.tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	gs().data = sm.load_data()
	gs().set_setting("language", "tr")
	change_scene_to_file("res://scenes/boot.tscn")
	await frames(4)
	await create_timer(0.6).timeout
	await shot("n01_ilk_acilis")
	if current_scene.name == "Privacy":
		await tap_button(t("PRIVACY_ACCEPT"))
	await wait_scene("LevelSelect")
	await create_timer(0.5).timeout
	await shot("n02_menu_ilk")
	await tap_button(t("PLAY_LEVEL") % 1)
	await wait_scene("PuzzleBoard")
	await create_timer(1.2).timeout
	await shot("n03_bolum1_ilk_bakis")
	await play_solution(current_scene)
	await create_timer(0.3).timeout
	await shot("n04_bolum1_bitti")
	if await wait_scene("Journey"):
		await create_timer(0.4).timeout
		await dismiss_tip("n05a_ipucu_yolculuk")
		await shot("n05_yolculuk_geri_sayim")
		current_scene._countdown = 0.0
		await create_timer(1.5).timeout
		await shot("n06_yolculuk")
		await tap_button(t("SKIP"))
	await wait_scene("ResultScreen")
	await create_timer(1.2).timeout
	await shot("n07_sonuc_ilk")
	await tap_button(t("NEXT"))
	await wait_scene("PuzzleBoard")
	await create_timer(1.0).timeout
	await shot("n08_bolum2")
	# Bölüm 4: sözleşmeler ilk kez
	gs().data["last_completed_level"] = 3
	gs().current_level_index = 3
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await create_timer(0.8).timeout
	await dismiss_tip("n09a_ipucu_sozlesme")
	await shot("n09_bolum4_sozlesmeler")
	# Kasaba ilk ziyaret (bölüm 2 sonrası altınla)
	change_scene_to_file("res://scenes/town.tscn")
	await wait_scene("Town")
	await create_timer(0.6).timeout
	await dismiss_tip("n10a_ipucu_kasaba")
	await shot("n10_kasaba_ilk")
	# Bölüm 7 yolculuğu: ilk yol olayı
	gs().data["last_completed_level"] = 7
	gs().last_result = {"level_index": 6, "won": true}
	gs().current_level_index = 6
	change_scene_to_file("res://scenes/journey.tscn")
	await wait_scene("Journey")
	var j: Node = current_scene
	await dismiss_tip("n11a_ipucu_yolculuk2")
	j._countdown = 0.0
	for i in range(1500):
		if j._event_open or j.model.finished:
			break
		j.model.set_target(j.model.pos + Vector2(0, -260))
		await process_frame
	await create_timer(0.4).timeout
	await shot("n11_ilk_yol_olayi")
	if j._event_open:
		await tap_button(t("EV_" + str(j.model.pending.get("kind", "")).to_upper() + "_A"))
	# Bölüm 12 sonrası: güçlendirme hediyesi
	gs().data["last_completed_level"] = 12
	gs().data["building_levels"] = {"kervansaray": 1, "pazar": 1}
	gs().current_level_index = 12
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await create_timer(0.8).timeout
	await shot("n12_guclendirme_hediye")
	change_scene_to_file("res://scenes/market.tscn")
	await wait_scene("Market")
	await create_timer(0.5).timeout
	await dismiss_tip("n13a_ipucu_pazar")
	await shot("n13_pazar_ilk")
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await create_timer(0.5).timeout
	await shot("n14_menu_sonra")
	gs().start_daily()
	await wait_scene("PuzzleBoard")
	await create_timer(0.8).timeout
	await dismiss_tip("n15a_ipucu_gunluk")
	await shot("n15_gunun_bulmacasi")
	SceneRouter_goto("goto_quests")
	await wait_scene("Quests")
	await create_timer(0.4).timeout
	await shot("n16_gorevler")
	SceneRouter_goto("goto_collection")
	await wait_scene("Collection")
	await create_timer(0.4).timeout
	await shot("n17_koleksiyon")


func SceneRouter_goto(method: String) -> void:
	root.get_node("SceneRouter").call(method)


func run_bridge() -> void:
	var idx := -1
	for i in range(gs().level_count()):
		if gs().levels[i].tutorial_key == "TUT_BRIDGE":
			idx = i
	check(idx >= 0, "köprü öğretim bölümü bulundu")
	gs().current_level_index = idx
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	var board: Node = current_scene
	var canvas: PuzzleCanvas = board.canvas
	var m: BoardModel = board.model
	check(canvas.tutorial_mode == "bridge" and canvas._drag_hint_active(), "köprü ipucu açık")
	check(canvas._slot_rects.has(TileDefs.Type.BRIDGE), "tepside köprü var")
	await create_timer(0.8).timeout
	await shot("b1_kopru_ipucu")
	# Yanlış bırakmalar: düz parça nehre, köprü karaya. Hamle harcanmaz, uyarı çıkar.
	var river_cell: Vector2i = board.level.river_cells[0]
	for rc in board.level.river_cells:
		if not board.level.is_hub(rc):
			river_cell = rc
			break
	var land := Vector2i(-1, -1)
	for y in range(board.level.grid_height):
		for x in range(board.level.grid_width):
			var c := Vector2i(x, y)
			if land.x < 0 and m.can_place(c, TileDefs.Type.STRAIGHT):
				land = c
	var before := m.signature()
	await drag_path(slot_pos(canvas, TileDefs.Type.STRAIGHT), drop_pos(canvas, river_cell), false)
	await frames(2)
	await shot("b2_nehre_duz_parca")
	await touch(drop_pos(canvas, river_cell), false)
	await frames(2)
	check(m.signature() == before, "nehre düz parça bırakılamadı")
	check(board.info_label.text == t("RIVER_NEEDS_BRIDGE"), "nehir uyarısı gösterildi")
	await drag_path(slot_pos(canvas, TileDefs.Type.BRIDGE), drop_pos(canvas, land))
	await frames(2)
	check(m.signature() == before, "karaya köprü bırakılamadı")
	check(board.info_label.text == t("BRIDGE_ON_RIVER"), "köprü uyarısı gösterildi")
	await play_solution(board)
	check(m.is_complete(), "bölüm %d (köprü) dokunuşlarla çözüldü" % (idx + 1))
	check(m.placed_count(TileDefs.Type.BRIDGE) >= 1, "köprü yerleştirildi")
	await shot("b3_kopru_cozuldu")
	# Tüm nehirli bölümler oynanarak çözülür.
	for i in range(gs().level_count()):
		if gs().levels[i].river_cells.is_empty() or i == idx:
			continue
		gs().current_level_index = i
		change_scene_to_file("res://scenes/puzzle_board.tscn")
		await frames(2)
		await wait_scene("PuzzleBoard")
		await play_solution(current_scene)
		check(current_scene.model.is_complete(), "bölüm %d dokunuşlarla çözüldü" % (i + 1))
		if i == gs().level_count() - 1:
			await shot("b4_bolum_%d" % (i + 1))


func run_demo() -> void:
	var sm = root.get_node("SaveManager")
	for p in [sm.save_path, sm.backup_path(), sm.tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	gs().data = sm.load_data()
	gs().data["settings"]["language"] = "tr"
	gs().apply_language()
	var ads = root.get_node("AdsService")
	# 1) İlk açılış: gizlilik ekranı, seçim yapılmadan analitik tutulmaz
	change_scene_to_file("res://scenes/boot.tscn")
	check(await wait_scene("Privacy"), "ilk açılışta gizlilik ekranı")
	check(not root.get_node("AnalyticsService").track("app_open"), "seçimden önce analitik tutulmaz")
	await shot("d1_gizlilik")
	await tap_button(t("PRIVACY_ACCEPT"))
	check(await wait_scene("LevelSelect"), "izin sonrası menü")
	check(gs().analytics_allowed(), "istatistik izni kaydedildi")
	await shot("d2_menu_bolgeler")
	# 2) Günlük görevler ekranı
	await tap_button(t("QUESTS_TITLE") + "  0/3")
	check(await wait_scene("Quests"), "görevler ekranı açıldı")
	await shot("d3_gorevler")
	var st: Dictionary = gs().quests()
	check(st["quests"].size() == 3, "bugün 3 görev")
	# Görevi tamamlanmış yap, ödülü dokunarak al
	var q0: Dictionary = st["quests"][0]
	q0["progress"] = q0["target"]
	change_scene_to_file("res://scenes/quests.tscn")
	await wait_scene("Quests")
	await frames(3)
	var gold0 := int(gs().data["currencies"]["gold"])
	await tap_button(t("QUEST_CLAIM") % int(q0["reward"]))
	check(int(gs().data["currencies"]["gold"]) == gold0 + int(q0["reward"]) and q0["claimed"], "görev ödülü alındı")
	await shot("d4_gorev_alindi")
	# 2b) Günün bulmacası: kilit, açma, dokunuşla çözme, seri ve ödül
	gs().data["last_completed_level"] = 60
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await frames(3)
	var gold_d := int(gs().data["currencies"]["gold"])
	await tap_button(t("DAILY_TITLE"))
	check(await wait_scene("PuzzleBoard"), "günün bulmacası açıldı")
	await shot("d4b_gunun_bulmacasi")
	await play_solution(current_scene)
	check(await wait_scene("ResultScreen", 400), "günün bulmacası sonuç ekranı")
	check(int(gs().daily_state()["streak"]) == 1 and gs().daily_state()["done"], "seri 1, bugün çözüldü")
	check(int(gs().data["currencies"]["gold"]) > gold_d, "günün bulmacası altın verdi")
	await create_timer(1.2).timeout
	await shot("d4c_gunun_sonuc")
	# 3) Reklamla devam: bölüm 2'de hamleleri bitir, teklifi kabul et (+3)
	gs().data["last_completed_level"] = 60
	gs().current_level_index = 1
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	var board: Node = current_scene
	var canvas: PuzzleCanvas = board.canvas
	var m: BoardModel = board.model
	var c: Vector2i = board.level.solution[0]["cell"]
	await drag_path(slot_pos(canvas, board.level.solution[0]["type"]), drop_pos(canvas, c))
	var guard := 0
	while m.moves_left() > 0 and guard < 40:
		await tap(cell_pos(canvas, c))
		guard += 1
	await frames(4)
	check(board.find_child("AskDialog", true, false) != null, "hamle bitince reklam teklifi çıktı")
	await shot("d5_reklam_teklifi")
	var limit_before: int = m.move_limit
	await tap_button(t("AD_WATCH") % ads.extra_moves())
	await frames(6)
	check(m.move_limit == limit_before + ads.extra_moves() and not m.is_failed(), "reklamla +3 hamle, oyun sürüyor")
	check(current_scene == board, "bulmaca ekranında kalındı")
	# Hamle tekrar biterse ikinci teklif yok (deneme başına 1)
	guard = 0
	while m.moves_left() > 0 and guard < 40:
		await tap(cell_pos(canvas, c))
		guard += 1
	check(await wait_scene("ResultScreen"), "ikinci kez bitince sonuç ekranı")
	# 3b) İpucu düğmesi: bölüm 12'de altınla ipucu (20), adım gösterilir
	gs().data["currencies"]["gold"] = 100
	gs().daily_level = null
	gs().current_level_index = 11
	change_scene_to_file("res://scenes/puzzle_board.tscn")
	await wait_scene("PuzzleBoard")
	await frames(3)
	await tap_button(t("HINT_COST") % 20)
	await frames(3)
	check(int(gs().data["currencies"]["gold"]) == 80, "ipucu 20 altın düştü")
	check(current_scene.canvas._advice_active() and current_scene.canvas._advice["kind"] == "place", "ipucu adımı gösteriliyor")
	await create_timer(0.5).timeout
	await shot("d5b_ipucu")
	# 4) Kum ve vaha öğretimleri ve 31-60 bölümleri dokunuşla
	for key in ["TUT_DUNE", "TUT_OASIS"]:
		var idx := -1
		for i in range(gs().level_count()):
			if gs().levels[i].tutorial_key == key:
				idx = i
		check(idx >= 0, "%s bölümü var" % key)
		gs().current_level_index = idx
		change_scene_to_file("res://scenes/puzzle_board.tscn")
		await wait_scene("PuzzleBoard")
		await create_timer(0.5).timeout
		await shot("d6_%s" % key.to_lower())
	var solved := 0
	for i in range(30, gs().level_count()):
		gs().current_level_index = i
		change_scene_to_file("res://scenes/puzzle_board.tscn")
		await frames(2)
		await wait_scene("PuzzleBoard")
		var b: Node = current_scene
		if i == 60:
			# Eski yol: sabit parçaya dokunmak reddedilir, açıklama görünür
			await create_timer(0.4).timeout
			await shot("d7_bolum_61_eski_yol")
			var fc: Vector2i = b.level.fixed_tiles.keys()[0]
			var before: String = b.model.signature()
			await tap(b.canvas.get_global_transform() * b.canvas.cell_rect(fc).get_center())
			await frames(3)
			check(b.model.signature() == before, "sabit parçaya dokunmak tahtayı değiştirmez")
			check(b.info_label.text == t("FIXED_TILE"), "sabit parça açıklaması görünüyor")
		await play_solution(b)
		var ok: bool = b.model.is_complete()
		check(ok, "bölüm %d dokunuşla çözüldü" % (i + 1))
		if ok:
			check(b.level.stars_for(b.model.net_moves()) == 3, "bölüm %d çözümle 3 yıldız" % (i + 1))
			solved += 1
		if i == 34 or i == 59 or i == 79:
			await shot("d7_bolum_%d" % (i + 1))
	notes.append("31-%d arası %d bölüm dokunuşla çözüldü" % [gs().level_count(), solved])
	# 5) Yolculuk altını x2 (sonuç ekranında reklam)
	ads._state().clear()
	gs().last_result = {"level_index": 0, "won": true, "stars": 3, "moves_used": 5, "move_limit": 9,
			"gold_puzzle": 10, "gold_bonus_pct": 0, "journey": {"gold": 6, "bonuses": 3, "hits": 0}}
	change_scene_to_file("res://scenes/result_screen.tscn")
	await wait_scene("ResultScreen")
	await frames(3)
	var g1 := int(gs().data["currencies"]["gold"])
	await shot("d8_sonuc_x2")
	await tap_button(t("AD_DOUBLE") % 6)
	await frames(4)
	check(int(gs().data["currencies"]["gold"]) == g1 + 6, "yolculuk altını ikiye katlandı")
	# 5b) Başarımlar ve koleksiyon (bölüm 1 kazanımı kayda geçer: ilk rota başarımı)
	gs().record_win(0, gs().levels[0].star_thresholds[0])
	check(gs().achievements_state().get("first_route", "") == "done", "ilk rota başarımı açıldı")
	gs().last_result = {"level_index": 0, "won": true}
	gs().record_journey({"gold": 4, "bonuses": 2, "hits": 0, "completed": true, "rare": 3, "camels": 5})
	check(gs().sets_done().has("anatolia"), "3 nadir mal: Anadolu seti tamamlandı")
	check(gs().last_result.get("items", []).size() == 3, "sonuçta 3 yeni bulgu")
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await frames(3)
	await tap_button(t("ACHIEVEMENTS_TITLE") + "  !")
	check(await wait_scene("Achievements"), "başarımlar ekranı açıldı")
	await frames(3)
	var g2 := int(gs().data["currencies"]["gold"])
	await tap_button(t("QUEST_CLAIM") % 10)
	check(int(gs().data["currencies"]["gold"]) == g2 + 10 and gs().achievements_state()["first_route"] == "claimed", "ilk rota ödülü alındı")
	await shot("d9_basarimlar")
	change_scene_to_file("res://scenes/collection.tscn")
	check(await wait_scene("Collection"), "koleksiyon ekranı açıldı")
	await frames(3)
	await shot("d10_koleksiyon")
	# 6) Kapatma anahtarı: reklam kapalıyken teklif yok
	root.get_node("RemoteConfig").override("ads_enabled", false)
	check(not ads.can_offer("continue"), "uzaktan kapatınca reklam teklifi yok")


func run_audio() -> void:
	var am: Node = root.get_node("AudioManager")
	gs().data["settings"] = {"music": true, "sfx": true, "vibration": true, "language": "tr"}
	gs().apply_language()
	am.apply_settings()
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await frames(10)
	check(am.current_music == "town" and am.is_music_playing(), "menüde kasaba müziği çalıyor")
	am.played_log.clear()
	await open_level_from_menu(1)
	await frames(5)
	check(am.played_log.has("ui_tap"), "butona dokununca tık sesi")
	check(am.current_music == "puzzle_world1", "bulmacada fasıl müziği")
	var board: Node = current_scene
	am.played_log.clear()
	await play_solution(board)
	await create_timer(0.3).timeout
	for n in ["tile_pick", "tile_place", "level_win"]:
		check(am.played_log.has(n), "bölüm oynanırken '%s' çaldı" % n)
	notes.append("bölüm 1 sesleri: %s" % ", ".join(am.played_log))
	check(await wait_scene("Journey"), "yolculuk")
	await frames(5)
	check(am.current_music == "journey", "yolculuk müziği")
	var c: Vector2 = current_scene.view.get_global_transform() * (current_scene.view.size / 2.0)
	await drag_path(c, c + Vector2(220, -200), false, 4)
	check(current_scene.model.has_target(), "parmak basılıyken kervanın hedefi var")
	await touch(c + Vector2(220, -200), false)
	check(not current_scene.model.has_target(), "parmak kalkınca hedef bırakıldı")
	await tap_button(t("SKIP"))
	await wait_scene("ResultScreen")
	await create_timer(1.0).timeout
	check(am.played_log.has("star_1") and am.played_log.has("star_3"), "sonuçta yıldız sesleri")
	# Ayarlar: müziği ve efektleri kapat, kanal susmalı ve kayıtta kalmalı
	change_scene_to_file("res://scenes/settings.tscn")
	await wait_scene("Settings")
	await shot("a1_ayarlar_tr")
	var st: Node = current_scene
	await tap(st._toggles["music"].get_global_rect().get_center())
	await tap(st._toggles["sfx"].get_global_rect().get_center())
	check(not gs().data["settings"]["music"] and not gs().data["settings"]["sfx"], "ayarlar kapandı")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Music ve SFX kanalları sustu")
	var saved: Dictionary = root.get_node("SaveManager").load_data()
	check(not saved["settings"]["music"] and not saved["settings"]["sfx"], "ses ayarları kaydedildi")
	# Dil: İngilizce
	await tap(st._lang_buttons["en"].get_global_rect().get_center())
	await create_timer(0.5).timeout   # ekran geçişi (kararma) bitsin
	await wait_scene("Settings")
	await frames(3)
	check(find_button("Menu") != null and TranslationServer.get_locale().begins_with("en"), "dil İngilizce'ye geçti")
	await shot("a2_ayarlar_en")
	st = current_scene
	await tap(st._toggles["music"].get_global_rect().get_center())
	await tap(st._toggles["sfx"].get_global_rect().get_center())
	await tap(st._lang_buttons["tr"].get_global_rect().get_center())
	await create_timer(0.5).timeout
	await wait_scene("Settings")
	await frames(3)
	check(find_button("Menü") != null and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Türkçe'ye dönüldü, müzik açıldı")
	# Arka plana geçiş: müzik durur, dönünce devam eder
	change_scene_to_file("res://scenes/level_select.tscn")
	await wait_scene("LevelSelect")
	await create_timer(1.0).timeout
	am.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not am.is_music_playing(), "arka planda müzik durdu")
	am.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(am.is_music_playing(), "öne gelince müzik devam etti")
	await shot("a3_menu")
