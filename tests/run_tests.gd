extends SceneTree
## Otomatik testler. Kullanım: godot --headless --path . -s tests/run_tests.gd
## Çıkış kodu 0 = tüm testler geçti.

const LEVEL_PATH := "res://levels/level_%03d.json"

var _passed := 0
var _failed := 0
var _current := ""


func _initialize() -> void:
	var tests := [
		"test_tile_rotation",
		"test_levels_schema",
		"test_levels_solvable_and_balanced",
		"test_solver_matches_game_route",
		"test_three_stars_without_ads",
		"test_move_rules_and_undo",
		"test_invalid_drops_do_not_change_state",
		"test_fuzz_no_tile_loss_or_duplication",
		"test_best_rotation_deterministic",
		"test_fail_when_out_of_moves",
		"test_save_roundtrip_and_recovery",
		"test_analytics_log_and_privacy",
		"test_report_builder",
		"test_level_baker",
		"test_generator_deterministic_and_solvable",
		"test_sequence_rules",
		"test_journey_model",
		"test_economy",
		"test_generated_levels_properties",
		"test_town_model",
		"test_fixed_tiles",
		"test_online_logic",
		"test_trade",
		"test_contracts",
		"test_production",
		"test_journey_events",
		"test_junction",
		"test_bridge",
		"test_dune_oasis",
		"test_demo_levels",
		"test_ad_policy",
		"test_daily_quests",
		"test_regions",
		"test_daily_puzzle",
		"test_achievements_collection",
		"test_hint_advisor",
		"test_audio_assets",
	]
	for t in tests:
		_current = t
		var before := _failed
		call(t)
		print(("  OK   " if _failed == before else "  FAIL ") + t)
	print("\n%d kontrol geçti, %d başarısız" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("    [%s] %s" % [_current, msg])


func all_levels() -> Array[LevelData]:
	var out: Array[LevelData] = []
	var i := 1
	while FileAccess.file_exists(LEVEL_PATH % i):
		out.append(LevelData.load_file(LEVEL_PATH % i))
		i += 1
	return out


func simple_level() -> LevelData:
	return LevelData.from_dict({
		"level_id": "test", "grid_width": 5, "grid_height": 5,
		"start_cell": [0, 2], "goal_cell": [4, 2], "blocked_cells": [[2, 0]],
		"points_of_interest": [], "tile_pool": {"straight": 3, "corner": 2},
		"move_limit": 20, "star_thresholds": [4, 6],
	})


# ------------------------------------------------------------------ testler

func test_tile_rotation() -> void:
	var TD := TileDefs
	check(TD.mask_of(TD.Type.STRAIGHT, 0) == TD.N | TD.S, "düz 0")
	check(TD.mask_of(TD.Type.STRAIGHT, 1) == TD.E | TD.W, "düz 1")
	check(TD.mask_of(TD.Type.CORNER, 1) == TD.E | TD.S, "köşe 1")
	check(TD.mask_of(TD.Type.CORNER, 3) == TD.W | TD.N, "köşe 3")
	check(TD.rotate_mask(TD.ALL, 1) == TD.ALL, "tam maske")
	for d in TD.DIRS:
		check(TD.opposite(TD.opposite(d)) == d, "karşı yön")
		check(TD.dir_between(Vector2i(2, 2), Vector2i(2, 2) + TD.dir_offset(d)) == d, "dir_between")
	for t in TD.TYPE_NAMES:
		for r in range(TD.rotation_count(t)):
			var m := TD.mask_of(t, r)
			check(TD.type_for_mask(m, t == TD.Type.BRIDGE) == t, "type_for_mask")
			check(TD.rotation_for_mask(t, m) == r, "rotation_for_mask")


func test_levels_schema() -> void:
	var levels := all_levels()
	check(levels.size() >= 10, "en az 10 bölüm bekleniyor, bulunan %d" % levels.size())
	var ids := {}
	for l in levels:
		check(l != null, "bölüm yüklenemedi")
		if l == null:
			continue
		var errs := l.validate()
		check(errs.is_empty(), "%s şema hataları: %s" % [l.level_id, errs])
		check(not ids.has(l.level_id), "tekrarlı level_id %s" % l.level_id)
		ids[l.level_id] = true


func test_levels_solvable_and_balanced() -> void:
	for l in all_levels():
		var res := RouteSolver.solve(l)
		check(res["solvable"], "%s çözümsüz" % l.level_id)
		if l.oasis_cells.is_empty():
			check(res["min_moves"] == l.minimum_solution_moves,
					"%s min hamle %d, dosyada %d (bake_levels çalıştır)" % [l.level_id, res["min_moves"], l.minimum_solution_moves])
		else:
			# Vahalı bölümde dosyadaki en kısa, vaha bonusu düşülmüş net değerdir.
			check(l.minimum_solution_moves <= res["min_moves"],
					"%s net en kısa %d, ham en kısa %d'den büyük olamaz" % [l.level_id, l.minimum_solution_moves, res["min_moves"]])
		check(res["min_moves"] <= l.move_limit, "%s hamle limiti yetersiz" % l.level_id)


## Plan §4.1: Solver sonucu oyun içi rotayla aynıdır.
func test_solver_matches_game_route() -> void:
	for l in all_levels():
		var m := BoardModel.new(l, 999)
		for p in l.solution:
			check(m.place_from_tray(p["type"], p["cell"]), "%s çözüm parçası yerleşmedi %s" % [l.level_id, p["cell"]])
			var guard := 0
			while m.tiles.has(p["cell"]) and m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4:
				m.rotate_tile(p["cell"])
				guard += 1
		check(m.is_complete(), "%s çözüm oyunda rotayı tamamlamıyor" % l.level_id)


## Plan §16: Reklam olmadan üç yıldız mümkün. Otomatik yönlendirme ile en kötü
## sıralamada gereken hamle sayısı üç yıldız eşiğini aşmamalı.
func test_three_stars_without_ads() -> void:
	for l in all_levels():
		var m := BoardModel.new(l)
		for p in l.solution:
			m.place_from_tray(p["type"], p["cell"])
			var guard := 0
			while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4 and not m.is_finished():
				m.rotate_tile(p["cell"])
				guard += 1
		check(m.is_complete(), "%s hamle limitiyle çözülemedi" % l.level_id)
		check(l.stars_for(m.net_moves()) == 3,
				"%s çözüm sırasıyla net %d hamle, 3 yıldız eşiği %d" % [l.level_id, m.net_moves(), l.star_thresholds[0]])


func test_move_rules_and_undo() -> void:
	var m := BoardModel.new(simple_level())
	var S := TileDefs.Type.STRAIGHT
	check(m.place_from_tray(S, Vector2i(1, 2)), "yerleştir")
	check(m.moves_used == 1 and m.tray_count(S) == 2, "yerleştirme 1 hamle")
	check(m.tiles[Vector2i(1, 2)]["rot"] == 1, "başlangıca bakacak şekilde yatay dönmeli")
	check(m.rotate_tile(Vector2i(1, 2)) and m.moves_used == 2, "döndürme 1 hamle")
	check(m.move_tile(Vector2i(1, 2), Vector2i(1, 3)) and m.moves_used == 3, "taşıma 1 hamle")
	check(m.return_to_tray(Vector2i(1, 3)) and m.moves_used == 3 and m.tray_count(S) == 3, "tepsiye dönüş 0 hamle")
	var sig_before_undos := m.signature()
	check(m.undo() and m.tiles.has(Vector2i(1, 3)), "geri al: tepsiye dönüş")
	check(m.undo() and m.tiles.has(Vector2i(1, 2)) and not m.tiles.has(Vector2i(1, 3)), "geri al: taşıma")
	check(m.undo() and m.tiles[Vector2i(1, 2)]["rot"] == 1, "geri al: döndürme")
	check(m.undo() and m.tiles.is_empty() and m.moves_used == 0 and m.tray_count(S) == 3, "geri al: yerleştirme")
	check(not m.undo(), "boş geçmişte geri alma yok")
	check(sig_before_undos != m.signature(), "imza değişti")
	for x in [1, 2, 3]:
		m.place_from_tray(S, Vector2i(x, 2))
	check(m.is_complete(), "düz rota tamamlanmalı")
	check(not m.place_from_tray(TileDefs.Type.CORNER, Vector2i(0, 0)), "bitmiş bölümde işlem yok")
	check(not m.can_undo(), "bitmiş bölümde geri alma yok")


func test_invalid_drops_do_not_change_state() -> void:
	var m := BoardModel.new(simple_level())
	var S := TileDefs.Type.STRAIGHT
	var sig := m.signature()
	check(not m.place_from_tray(S, Vector2i(2, 0)), "kapalı hücre")
	check(not m.place_from_tray(S, Vector2i(0, 2)), "başlangıç hücresi")
	check(not m.place_from_tray(S, Vector2i(4, 2)), "hedef hücresi")
	check(not m.place_from_tray(S, Vector2i(-1, 0)), "ızgara dışı")
	check(not m.place_from_tray(S, Vector2i(5, 5)), "ızgara dışı 2")
	check(not m.rotate_tile(Vector2i(3, 3)), "boş hücre döndürme")
	check(not m.return_to_tray(Vector2i(3, 3)), "boş hücreyi tepsiye")
	check(m.signature() == sig, "geçersiz işlemler durumu değiştirmemeli")
	m.place_from_tray(S, Vector2i(1, 1))
	sig = m.signature()
	check(not m.place_from_tray(S, Vector2i(1, 1)), "dolu hücre")
	check(not m.move_tile(Vector2i(1, 1), Vector2i(1, 1)), "aynı hücreye taşıma")
	check(not m.move_tile(Vector2i(1, 1), Vector2i(2, 0)), "kapalı hücreye taşıma")
	check(not m.place_from_tray(TileDefs.Type.CORNER, Vector2i(1, 1)), "dolu hücreye köşe")
	check(m.signature() == sig, "geçersiz işlemler durumu değiştirmemeli 2")


## Plan Gün 4: Yanlış dokunuş parça kaybına veya çoğalmasına yol açmaz.
func test_fuzz_no_tile_loss_or_duplication() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260925
	for l in all_levels():
		var m := BoardModel.new(l, 100000)
		var initial := m.signature()
		var ops := 0
		for step in range(1500):
			var c := Vector2i(rng.randi_range(-1, l.grid_width), rng.randi_range(-1, l.grid_height))
			var c2 := Vector2i(rng.randi_range(-1, l.grid_width), rng.randi_range(-1, l.grid_height))
			match rng.randi_range(0, 5):
				0, 1:
					m.place_from_tray(rng.randi_range(0, TileDefs.TYPE_NAMES.size() - 1), c)
				2:
					m.rotate_tile(c)
				3:
					m.move_tile(c, c2)
				4:
					m.return_to_tray(c)
				5:
					m.undo()
			if m.is_complete():
				# Bitmiş bölümde işlem kabul edilmez; yeni tur için sıfırla.
				m.reset()
			ops += 1
			for t in TileDefs.TYPE_NAMES:
				if m.tray_count(t) + m.placed_count(t) != int(l.tile_pool[t]) or m.tray_count(t) < 0:
					check(false, "%s parça sayısı bozuldu adım %d" % [l.level_id, step])
					return
			for tc in m.tiles:
				if not l.in_bounds(tc) or m.is_blocked(tc) or l.is_hub(tc):
					check(false, "%s geçersiz hücrede parça %s" % [l.level_id, tc])
					return
				if (m.tiles[tc]["type"] == TileDefs.Type.BRIDGE) != l.is_river(tc):
					check(false, "%s köprü/nehir kuralı bozuldu %s" % [l.level_id, tc])
					return
			if m.moves_used < 0:
				check(false, "negatif hamle")
				return
		while m.undo():
			pass
		check(m.signature() == initial, "%s tüm geri almalar başlangıca dönmeli" % l.level_id)
		check(ops == 1500, "işlem sayısı")


func test_best_rotation_deterministic() -> void:
	for l in all_levels():
		var a := BoardModel.new(l, 999)
		var b := BoardModel.new(l, 999)
		for p in l.solution:
			a.place_from_tray(p["type"], p["cell"])
			b.place_from_tray(p["type"], p["cell"])
		check(a.signature() == b.signature(), "%s aynı girdi aynı sonucu vermeli" % l.level_id)


func test_fail_when_out_of_moves() -> void:
	var l := simple_level()
	var m := BoardModel.new(l, 2)
	m.place_from_tray(TileDefs.Type.STRAIGHT, Vector2i(1, 2))
	check(not m.is_failed(), "henüz başarısız değil")
	m.rotate_tile(Vector2i(1, 2))
	check(m.moves_left() == 0 and m.is_failed(), "hamle bitince başarısız")
	check(not m.undo(), "başarısız bölümde geri alma yok")
	m.add_moves(3)
	check(not m.is_failed() and m.moves_left() == 3, "ek hamle ile devam")


func test_save_roundtrip_and_recovery() -> void:
	var sm = load("res://scripts/autoload/save_manager.gd").new()
	sm.save_path = "user://test_save.json"
	for p in [sm.save_path, sm.backup_path(), sm.tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var d: Dictionary = sm.load_data()
	check(d["last_completed_level"] == 0, "varsayılan kayıt")
	check(str(d["player_id_local"]).length() == 32, "yerel oyuncu kimliği")
	d["last_completed_level"] = 3
	d["level_stars"] = {"1": 3, "2": 2, "3": 1}
	check(sm.save_data(d), "kayıt yazıldı")
	var r: Dictionary = sm.load_data()
	check(r["last_completed_level"] == 3 and r["level_stars"]["2"] == 2, "kayıt geri okundu")
	check(r["player_id_local"] == d["player_id_local"], "oyuncu kimliği korundu")
	d["last_completed_level"] = 4
	check(sm.save_data(d), "ikinci kayıt")
	check(FileAccess.file_exists(sm.backup_path()), "yedek oluştu")
	# Aktif kaydı boz: yedekten (3) açılmalı.
	var f := FileAccess.open(sm.save_path, FileAccess.WRITE)
	f.store_string("{bozuk")
	f.close()
	check(sm.load_data()["last_completed_level"] == 3, "bozuk kayıtta yedek açıldı")
	# Checksum uyuşmazlığı da bozuk sayılır.
	f = FileAccess.open(sm.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"save_version": 1, "checksum": "x", "payload": "{\"save_version\":1}"}))
	f.close()
	check(sm.load_data()["last_completed_level"] == 3, "checksum hatasında yedek açıldı")
	# Bozuk aktif kayıt üstüne yazılırken sağlam yedek ezilmemeli.
	d["last_completed_level"] = 5
	check(sm.save_data(d), "bozuk kayıt üzerine yazma")
	check(sm.load_data()["last_completed_level"] == 5, "yeni kayıt açılır")
	for p in [sm.save_path, sm.backup_path(), sm.tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	sm.free()


func test_analytics_log_and_privacy() -> void:
	var an = load("res://scripts/autoload/analytics_service.gd").new()
	an.log_path = "user://test_analytics/events.jsonl"
	an.clear()
	check(an.track("level_start", {"level_id": "w1_c1_l001", "level_number": 1}), "geçerli olay")
	check(not an.track("bilinmeyen_olay"), "bilinmeyen olay reddedilir")
	an.track("level_complete", {"level_number": 1, "moves_used": 3, "note": "Ali Veli 0555 123",
			"email": "a@b.com", "nested": {"x": 1}, "Bad Key": 1})
	var evs: Array = an.read_events()
	check(evs.size() == 2, "iki olay kaydedildi (%d)" % evs.size())
	if evs.size() == 2:
		var e: Dictionary = evs[1]
		check(e["event"] == "level_complete" and int(e["moves_used"]) == 3, "olay alanları")
		check(not e.has("note") and not e.has("email") and not e.has("nested") and not e.has("Bad Key"),
				"serbest metin / kişisel veri / iç içe veri kaydedilmez")
		for k in ["event_time", "app_version", "platform", "country", "session_id", "local_player_id",
				"content_pack_version", "experiment_group", "tester"]:
			check(e.has(k), "ortak alan: " + k)
	# Dönüşüm: büyük kayıt eski dosyaya taşınır, okunurken ikisi de gelir.
	var f := FileAccess.open(an.log_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"event": "pad", "pad": "x".repeat(an.MAX_BYTES + 10)}) + "\n")
	f.close()
	an.track("level_start", {"level_number": 2})
	check(FileAccess.file_exists(an.old_log_path()), "büyük kayıt döndürüldü")
	check(an.read_events().size() == 2, "eski ve yeni dosya birlikte okunur")
	an.clear()
	an.free()


func test_report_builder() -> void:
	var t0 := 1000.0
	var evs := [
		{"event": "app_open", "tester": 1, "event_time": t0},
		{"event": "level_start", "tester": 1, "event_time": t0 + 5, "level_number": 1},
		{"event": "tile_placed", "tester": 1, "event_time": t0 + 8, "level_number": 1},
		{"event": "tile_rotated", "tester": 1, "event_time": t0 + 9, "level_number": 1},
		{"event": "level_complete", "tester": 1, "event_time": t0 + 30, "level_number": 1, "moves_used": 4, "stars": 3, "duration_ms": 25000},
		{"event": "level_start", "tester": 1, "event_time": t0 + 35, "level_number": 2},
		{"event": "level_fail", "tester": 1, "event_time": t0 + 60, "level_number": 2, "moves_used": 9},
		{"event": "level_start", "tester": 1, "event_time": t0 + 62, "level_number": 2},
		{"event": "level_complete", "tester": 1, "event_time": t0 + 90, "level_number": 2, "moves_used": 6, "stars": 3, "duration_ms": 28000},
		{"event": "level_start", "tester": 1, "event_time": t0 + 95, "level_number": 3},
		{"event": "tester_start", "tester": 2, "event_time": t0 + 200},
		{"event": "level_start", "tester": 2, "event_time": t0 + 210, "level_number": 1},
		{"event": "level_quit", "tester": 2, "event_time": t0 + 400, "level_number": 1},
	]
	var r := TestReport.build(evs)
	check(r.size() == 2, "iki testçi")
	if r.size() != 2:
		return
	check(r[0]["reached_level3_s"] == 95 and r[0]["furthest"] == 3, "testçi 1: 3. bölüme 95 sn'de ulaştı")
	var l1: Dictionary = r[0]["levels"][1]
	var l2: Dictionary = r[0]["levels"][2]
	check(l1["first_try"] == true and l1["rotations"] == 1 and l1["best_moves"] == 4, "bölüm 1 özeti")
	check(l2["first_try"] == false and l2["attempts"] == 2 and is_equal_approx(l2["first_complete_s"], 28.0), "bölüm 2 özeti")
	check(r[1]["reached_level3_s"] == -1 and r[1]["levels"][1]["first_try"] == false, "testçi 2: çıktı, 3. bölüme ulaşmadı")
	var g := TestReport.gate(r)
	check(g["testers"] == 2 and g["reached_level3"] == 1, "kapı özeti")
	var txt := TestReport.to_text(r)
	check(txt.contains("3. bölüme ulaşan testçi: 1 / 2") and txt.contains("Testçi 2"), "metin rapor")


func test_level_baker() -> void:
	var d := {"level_id": "t", "grid_width": 5, "grid_height": 5, "start_cell": [0, 2], "goal_cell": [4, 2],
			"blocked_cells": [], "points_of_interest": [], "tile_pool": {"straight": 3, "corner": 0}, "move_slack": 4}
	var r := LevelBaker.bake(d)
	check(r["ok"] and r["min_moves"] == 3 and int(r["data"]["move_limit"]) == 7, "düz rota pişirildi")
	check(r["data"]["solution"].size() == 3, "çözüm yazıldı")
	d["tile_pool"] = {"straight": 2, "corner": 0}
	check(not LevelBaker.bake(d)["ok"], "yetersiz havuz çözümsüz")
	d["tile_pool"] = {"straight": 3, "corner": 0}
	d["blocked_cells"] = [[2, 2]]
	check(not LevelBaker.bake(d)["ok"], "kapalı kareyle çözümsüz")
	d["goal_cell"] = [0, 2]
	check(not LevelBaker.bake(d)["ok"], "şema hatası yakalandı")
	# Mevcut bölümler pişirildiği haliyle aynı olmalı (bake_levels çalıştırılmış mı).
	var levels := all_levels()
	for i in range(levels.size()):
		var l := levels[i]
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEVEL_PATH % (i + 1)))
		var again := LevelBaker.bake(raw)
		check(again["ok"] and int(again["data"]["move_limit"]) == l.move_limit, "%s pişirme güncel" % l.level_id)


func test_generator_deterministic_and_solvable() -> void:
	for seed in [1, 7, 42, 1234]:
		var a := LevelBaker.generate(seed, 6, 6, {"blocked": 0.2, "pois": 1})
		var b := LevelBaker.generate(seed, 6, 6, {"blocked": 0.2, "pois": 1})
		check(a["ok"], "seed %d üretildi" % seed)
		if not a["ok"]:
			continue
		check(JSON.stringify(a["data"]) == JSON.stringify(b["data"]), "seed %d deterministik" % seed)
		var l := LevelData.from_dict(a["data"])
		check(l.validate().is_empty(), "seed %d şema geçerli" % seed)
		var m := BoardModel.new(l, 999)
		for p in l.solution:
			m.place_from_tray(p["type"], p["cell"])
			var g := 0
			while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and g < 4:
				m.rotate_tile(p["cell"])
				g += 1
		check(m.is_complete(), "seed %d oyunda çözülüyor" % seed)
	var c := LevelBaker.generate(7, 6, 6, {"blocked": 0.2})
	var e := LevelBaker.generate(8, 6, 6, {"blocked": 0.2})
	check(c["ok"] and e["ok"] and JSON.stringify(c["data"]["blocked_cells"]) != JSON.stringify(e["data"]["blocked_cells"]), "farklı seed farklı tahta")


func test_sequence_rules() -> void:
	var levels := all_levels()
	check(LevelBaker.check_sequence(levels).is_empty(), "mevcut bölümler tekrar kurallarına uyuyor: %s" % LevelBaker.check_sequence(levels))
	var dup: Array = [levels[0], levels[1], levels[0]]
	var w := LevelBaker.check_sequence(dup)
	check(" ".join(w).contains("birebir aynı") and " ".join(w).contains("şablon"), "tekrar eden tahta ve şablon yakalandı")
	var hard_a := LevelData.from_dict({"level_id": "a", "difficulty_score": 8, "start_cell": [0, 0], "goal_cell": [4, 4], "template_id": "x"})
	var hard_b := LevelData.from_dict({"level_id": "b", "difficulty_score": 9, "start_cell": [0, 1], "goal_cell": [4, 3], "template_id": "y"})
	check(" ".join(LevelBaker.check_sequence([hard_a, hard_b])).contains("iki zor"), "arka arkaya zor bölüm yakalandı")


func test_journey_model() -> void:
	var a := JourneyModel.new(123, 8, "medium")
	var b := JourneyModel.new(123, 8, "medium")
	check(JSON.stringify(a.items) == JSON.stringify(b.items), "aynı seed aynı harita")
	check(JSON.stringify(a.items) != JSON.stringify(JourneyModel.new(124, 8, "medium").items), "farklı seed farklı harita")
	check(JourneyModel.new(1, 100).height == 3600.0 and JourneyModel.new(1, 0).height == 2600.0, "harita boyu sınırları")
	var oases := 0
	for it in a.items:
		if it["kind"] == "oasis":
			oases += 1
		check(it["pos"].y > JourneyModel.GATE_Y and it["pos"].y < a.height, "nesne harita içinde")
		check(it["pos"].distance_to(a.pos) > 200.0, "başlangıçta nesne yok")
	check(oases == 1, "haritada bir vaha")
	# Parmağı izler: sağa hedef verilince sağa gider
	var m := JourneyModel.new(5, 8)
	var x0 := m.pos.x
	m.set_target(m.pos + Vector2(400, -50))
	for i in range(30):
		m.step(1.0 / 60.0)
	check(m.pos.x > x0 + 60.0, "kervan hedefe döner (%0.1f)" % (m.pos.x - x0))
	# Parmak kalkınca yavaşlar ama durmaz
	m.release()
	var y0 := m.pos.y
	for i in range(30):
		m.step(1.0 / 60.0)
	check(m.pos.y < y0 - 40.0 and m.current_speed() < m.speed, "parmak kalkınca yavaşça kapıya doğru")
	# Toplama: altın, mal (+1 deve), su
	var c := JourneyModel.new(5, 8)
	c.items.clear()
	c.items.append({"kind": "coin", "pos": c.pos + Vector2(0, -60), "done": false})
	c.items.append({"kind": "goods", "pos": c.pos + Vector2(0, -160), "done": false})
	c.water = 10.0
	c.items.append({"kind": "water", "pos": c.pos + Vector2(0, -260), "done": false})
	c.set_target(c.pos + Vector2(0, -2000))
	for i in range(90):
		c.step(1.0 / 60.0)
	check(c.bonuses == 1 and c.rare == 1 and c.camels == JourneyModel.START_CAMELS + 1, "altın ve mal toplandı, deve eklendi")
	check(c.water > 30.0, "su tulumu suyu artırdı")
	# Çarpma: kayaya girince deve kaybı, kısa dokunulmazlık, kaya içinden geçilmez
	var h := JourneyModel.new(5, 8)
	h.items.clear()
	var rock := h.pos + Vector2(0, -150)
	h.items.append({"kind": "rock", "pos": rock, "done": false})
	h.set_target(h.pos + Vector2(0, -2000))
	for i in range(60):
		h.step(1.0 / 60.0)
		check(h.pos.distance_to(rock) >= JourneyModel.RADIUS["rock"] + JourneyModel.HEAD_R * 0.8 - 0.5, "kaya içine girilmez")
		if h.hits > 0:
			break
	check(h.hits == 1 and h.camels == JourneyModel.START_CAMELS - 1 and h.invulnerable(), "çarpma: deve kaybı ve dokunulmazlık")
	# Su biter, vaha doldurur
	var w := JourneyModel.new(5, 8)
	w.items.clear()
	w.water = 0.0
	check(w.current_speed() < w.speed * JourneyModel.IDLE_FACTOR + 0.1, "susuz kervan yavaş")
	w.items.append({"kind": "oasis", "pos": w.pos, "done": false})
	w.step(1.0 / 60.0)
	check(w.water >= w.water_max - 1.0 and w.drinks == 1, "vaha suyu doldurur")
	# Kuyu toleransı: daha çok su ve çarpma hakkı
	var k := JourneyModel.new(5, 8, "easy", 2)
	check(k.max_hits == JourneyModel.MAX_HITS + 2 and k.water_max > JourneyModel.WATER_BASE, "kuyu toleransı")
	# Otomatik pilot her zorlukta kapıya varır (harita geçilebilir)
	for diff in ["easy", "medium", "hard"]:
		for seed in [3, 42, 777]:
			var ap := JourneyModel.new(seed, 10, diff)
			var guard := 0
			while not ap.finished and guard < 60 * 80:
				ap.set_target(autopilot(ap))
				ap.step(1.0 / 60.0)
				guard += 1
			check(ap.reached_gate and ap.result()["completed"], "%s/%d: otomatik pilot kapıya vardı (çarpma %d, süre %.1f)" % [diff, seed, ap.hits, ap.t])
			check(ap.hits <= 1, "%s/%d: engeller kaçılabilir (çarpma %d)" % [diff, seed, ap.hits])
	# Deve dizisi baştan geriye sıralı
	var d := JourneyModel.new(5, 8)
	d.set_target(d.pos + Vector2(0, -2000))
	for i in range(60):
		d.step(1.0 / 60.0)
	check(d.camel_at(1)["pos"].y > d.camel_at(0)["pos"].y, "ikinci deve başın arkasında")
	# Atlama ve ödül
	var sk := JourneyModel.new(5, 10, "easy")
	sk.skip()
	var r := sk.result()
	check(r["skipped"] and not r["completed"] and r["gold"] == 0, "atlama bonus vermez")
	var gm := JourneyModel.new(5, 10, "easy")
	gm.bonuses = 3
	gm.hits = 5
	check(gm.result()["gold"] == 0, "altın negatife düşmez")
	var hard_level := LevelData.from_dict({"level_id": "h", "difficulty_score": 8})
	check(JourneyModel.difficulty_for(hard_level, 50, "hard") == "medium", "zor bulmacada yolculuk en fazla orta")
	check(JourneyModel.difficulty_for(hard_level, 5) == "easy" and JourneyModel.difficulty_for(hard_level, 15) == "medium", "varsayılan yolculuk zorluğu")


## Basit otomatik pilot: kervandan hedefe giden doğru parçası engellere en uzak olan x'i seçer.
static func autopilot(m: JourneyModel) -> Vector2:
	var best_t := Vector2(m.pos.x, m.pos.y - 240.0)
	var best := -1e9
	var x := 70.0
	while x <= JourneyModel.WIDTH - 70.0:
		var tgt := Vector2(x, m.pos.y - 240.0)
		var score := -absf(x - m.pos.x) * 0.12
		for it in m.items:
			if it["done"] and it["kind"] != "oasis":
				continue
			var dy: float = m.pos.y - it["pos"].y
			if dy < -60.0 or dy > 460.0:
				continue
			var kind: String = it["kind"]
			var pts: Array = [it["pos"]]
			if kind == "whirl":
				pts = []
				var k := -1.0
				while k <= 1.0:
					pts.append(Vector2(float(it["x0"]) + k * float(it["range"]), it["pos"].y))
					k += 0.25
			for p in pts:
				var d := Geometry2D.get_closest_point_to_segment(p, m.pos, tgt).distance_to(p)
				if kind in ["rock", "cactus", "whirl"]:
					var clear: float = JourneyModel.RADIUS[kind] + JourneyModel.HEAD_R + 40.0
					if d < clear:
						score -= 800.0 * (1.0 - d / clear) + 200.0
				elif kind in ["coin", "goods", "water"] and d < 50.0:
					score += 20.0
		if score > best:
			best = score
			best_t = tgt
		x += 20.0
	return best_t


func test_economy() -> void:
	var l := LevelData.from_dict({"level_id": "e", "difficulty_score": 3})
	check(GameState_puzzle_gold(l, true, 3, 0) == 21, "ilk tamamlanma + 3 yıldız: 10+6+5")
	check(GameState_puzzle_gold(l, false, 3, 3) == 3, "tekrar oynama 3 altın")
	check(GameState_puzzle_gold(l, false, 3, 2) == 8, "sonradan 3 yıldız +5")
	check(GameState_puzzle_gold(l, true, 2, 0) == 16, "ilk tamamlanma 2 yıldız")


func GameState_puzzle_gold(l: LevelData, first: bool, stars: int, prev: int) -> int:
	return load("res://scripts/autoload/game_state.gd").puzzle_gold(l, first, stars, prev)


func test_generated_levels_properties() -> void:
	var levels := all_levels()
	check(levels.size() >= 20, "en az 20 bölüm (%d)" % levels.size())
	for i in range(10, mini(20, levels.size())):
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEVEL_PATH % (i + 1)))
		check(raw.has("seed"), "bölüm %d seed kaydı var" % (i + 1))
		check(int(raw["difficulty_score"]) == LevelBaker.difficulty_score(raw), "bölüm %d zorluk puanı güncel" % (i + 1))
		if raw.get("rhythm", "") in ["Alternatif çözüm", "Zor bölüm", "Fasıl finali"]:
			check(LevelBaker.has_alternative(raw), "bölüm %d en az iki çözüm" % (i + 1))
		var regen := LevelBaker.generate(int(raw["seed"]), int(raw["grid_width"]), int(raw["grid_height"]), {
			"blocked": 0.0, "pois": 0})
		check(regen["ok"], "bölüm %d seed yeniden üretilebilir" % (i + 1))


func test_town_model() -> void:
	var save := {"last_completed_level": 0, "currencies": {"gold": 0, "trade_goods": 0}, "building_levels": {}}
	check(TownModel.defs().size() == 7, "yedi bina tanımlı")
	for b in TownModel.defs():
		check(b["cost"].size() == int(b["max_level"]), "%s: her seviye için bedel" % b["id"])
	check(TownModel.is_unlocked(save, "kervansaray"), "kervansaray ilk oturumda açık")
	check(TownModel.block_reason(save, "kervansaray") == "gold", "altın yoksa kurulamaz")
	check(TownModel.block_reason(save, "pazar") == "locked", "pazar 5. bölüme kadar kilitli")
	# İlk anlamlı yükseltme yalnız bulmaca altınıyla: 2 bölüm (ilk tamamlanma) yetmeli
	var l1 := LevelData.from_dict({"level_id": "a", "difficulty_score": 1})
	var two_levels: int = 2 * load("res://scripts/autoload/game_state.gd").puzzle_gold(l1, true, 2, 0)
	check(two_levels >= int(TownModel.next_cost(save, "kervansaray")["gold"]), "ilk bina 2 bölüm altınıyla kurulur (%d)" % two_levels)
	save["currencies"]["gold"] = 1000
	save["currencies"]["trade_goods"] = 10
	check(TownModel.upgrade(save, "kervansaray") and TownModel.level_of(save, "kervansaray") == 1, "kervansaray kuruldu")
	check(int(save["currencies"]["gold"]) == 985, "bedel düşüldü")
	save["last_completed_level"] = 8
	check(TownModel.upgrade(save, "pazar"), "pazar kuruldu")
	check(TownModel.block_reason(save, "pazar") == "town_level", "pazar kervansaray seviyesini geçemez")
	check(TownModel.gold_bonus_percent(save) == 10, "pazar 1: +%10")
	check(TownModel.upgrade(save, "kuyu") and TownModel.journey_tolerance(save) == 1, "kuyu 1: +1 çarpma hakkı")
	var before := JSON.stringify(save)
	save["currencies"]["trade_goods"] = 0
	check(TownModel.block_reason(save, "kervansaray") == "trade_goods" and not TownModel.upgrade(save, "kervansaray"), "ticaret malı yetmezse yükseltme yok")
	save["currencies"]["trade_goods"] = 10
	for i in range(5):
		TownModel.upgrade(save, "kervansaray")
	check(TownModel.level_of(save, "kervansaray") == 3 and TownModel.block_reason(save, "kervansaray") == "max", "en fazla 3. seviye")
	save["currencies"]["gold"] = int(save["currencies"]["gold"]) + 1000
	check(TownModel.upgrade(save, "pazar") and TownModel.upgrade(save, "pazar") and TownModel.gold_bonus_percent(save) == 30, "pazar 3: +%30")
	check(int(save["currencies"]["gold"]) >= 0 and int(save["currencies"]["trade_goods"]) >= 0, "para birimi eksiye düşmez")
	# Yolculuk toleransı modele geçer
	var jm := JourneyModel.new(1, 8, "easy", TownModel.journey_tolerance(save))
	check(jm.max_hits == JourneyModel.MAX_HITS + TownModel.journey_tolerance(save), "kuyu toleransı yolculukta")
	# Yeni binalar: kilit seviyeleri ve etkiler
	check(TownModel.block_reason(save, "han") == "locked" and TownModel.block_reason(save, "atolye") == "locked", "han ve atölye kilitli")
	save["last_completed_level"] = 40
	save["currencies"]["gold"] = 5000
	save["currencies"]["trade_goods"] = 50
	for id in ["ahir", "han", "cesme", "atolye"]:
		check(TownModel.upgrade(save, id), "%s kuruldu" % id)
	check(TownModel.extra_camels(save) == 1, "ahır 1: +1 deve")
	check(TownModel.quest_bonus_percent(save) == 25, "han 1: +%25 görev")
	check(TownModel.water_bonus_percent(save) == 20, "çeşme 1: +%20 su")
	check(TownModel.hint_discount(save) == 5, "atölye 1: ipucu −5")
	var jm2 := JourneyModel.new(1, 8, "easy", 0, TownModel.extra_camels(save), TownModel.water_bonus_percent(save))
	check(jm2.camels == JourneyModel.START_CAMELS + 1, "ahır devesi yolculukta")
	check(is_equal_approx(jm2.water_max, JourneyModel.WATER_BASE * 1.2) and jm2.water == jm2.water_max, "çeşme suyu yolculukta")
	var jm3 := JourneyModel.new(1, 8, "easy", 0, 99, 0)
	check(jm3.camels == JourneyModel.MAX_CAMELS, "deve sayısı sınırı aşmaz")
	for id in ["ahir", "han", "cesme", "atolye"]:
		TownModel.upgrade(save, id)
		TownModel.upgrade(save, id)
	check(TownModel.level_of(save, "atolye") == 3 and TownModel.hint_discount(save) == 15, "atölye 3: ipucu −15")
	check(TownModel.hint_discount(save) < 20, "ipucu bedava olmaz")


func test_fixed_tiles() -> void:
	# El yapımı küçük tahta: köy (0,1) -> sabit düz (1,1) -> boş (2,1) -> hedef (3,1)
	var d := {"level_id": "fx", "grid_width": 4, "grid_height": 3, "start_cell": [0, 1], "goal_cell": [3, 1],
		"tile_pool": {"straight": 1, "corner": 1}, "move_limit": 5, "star_thresholds": [3, 4],
		"fixed_tiles": [{"cell": [1, 1], "type": "straight", "rot": 1}]}
	var l := LevelData.from_dict(d)
	check(l.validate().is_empty(), "sabit parçalı bölüm geçerli: %s" % [l.validate()])
	check(l.is_fixed(Vector2i(1, 1)) and l.fixed_mask(Vector2i(1, 1)) == TileDefs.E | TileDefs.W, "sabit parça yatay")
	var res := RouteSolver.solve(l)
	check(res["solvable"] and res["min_moves"] == 1, "çözücü sabit parçayı bedelsiz kullanır (min %d)" % res["min_moves"])
	for p in res["placements"]:
		check(p["cell"] != Vector2i(1, 1), "çözüm sabit kareye parça koymaz")
	var m := BoardModel.new(l)
	check(m.has_tile(Vector2i(1, 1)) and m.tray_count(TileDefs.Type.STRAIGHT) == 1, "sabit parça baştan tahtada, tepsi ayrı")
	check(not m.rotate_tile(Vector2i(1, 1)), "sabit parça döndürülemez")
	check(not m.move_tile(Vector2i(1, 1), Vector2i(1, 0)), "sabit parça taşınamaz")
	check(not m.return_to_tray(Vector2i(1, 1)), "sabit parça tepsiye alınamaz")
	check(m.moves_used == 0, "reddedilen işlem hamle yemez")
	check(m.place_from_tray(TileDefs.Type.CORNER, Vector2i(2, 0)) and m.undo() and m.has_tile(Vector2i(1, 1)), "geri alma sabit parçayı silmez")
	check(m.place_from_tray(TileDefs.Type.STRAIGHT, Vector2i(2, 1)) and m.is_complete(), "tek parçayla bağlanır")
	m.reset()
	check(m.has_tile(Vector2i(1, 1)) and m.moves_used == 0, "baştan başlayınca sabit parça yerinde")
	check(HintAdvisor.next_action(m, l.solution)["kind"] != "remove", "ipucu sabit parçayı kaldırmaya çalışmaz")
	# Yanlış yönde sabit parça: rota etrafından dolaşmalı
	d["fixed_tiles"] = [{"cell": [1, 1], "type": "straight", "rot": 0}]
	d["tile_pool"] = {"straight": 4, "corner": 4}
	var l2 := LevelData.from_dict(d)
	var r2 := RouteSolver.solve(l2)
	check(r2["solvable"] and r2["min_moves"] > 1, "dikey sabit parça yolu kapatır, rota dolaşır (min %d)" % r2["min_moves"])
	# Nehre köprü dışı sabit parça geçersiz
	d["river_cells"] = [[1, 0], [1, 1], [1, 2]]
	check(not LevelData.from_dict(d).validate().is_empty(), "nehirde düz sabit parça geçersiz")
	# Eski Yol bölgesi: her bölümde sabit parça var, en az ikisi rotada; öğretim bölümü ilk bölümde
	var first := LevelData.load_file("res://levels/level_061.json")
	check(first.tutorial_key == "TUT_FIXED" and not first.fixed_tiles.is_empty(), "61. bölüm eski yol öğretimi")
	for i in range(61, 81):
		var path := "res://levels/level_%03d.json" % i
		var dd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(dd.get("fixed_tiles", []).size() >= 2, "%d: sabit parça var" % i)
		check(LevelBaker.fixed_on_route(dd) >= 2, "%d: en az iki sabit parça rotada" % i)
	check(Regions.of_index(70)["key"] == "REGION_OLDROAD", "71. bölüm Eski Yol bölgesinde")


func test_online_logic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in range(200):
		var c := OnlineLogic.race_code(rng)
		check(c.length() == 6 and OnlineLogic.normalize_code(c) == c, "yarış kodu 6 geçerli karakter: %s" % c)
		seen[c] = true
	check(seen.size() > 195, "yarış kodları çakışmıyor")
	check(OnlineLogic.normalize_code(" abc-234 ") == "ABC234", "kod büyük harfe, boşluksuz")
	check(OnlineLogic.normalize_code("ABC10O") == "", "karışan 0/O/1 kabul edilmez")
	check(OnlineLogic.normalize_code("ABC23") == "", "eksik kod geçersiz")
	check(OnlineLogic.clean_name("  Çağın <script>  ") == "Çağın script", "ad temizlenir: %s" % OnlineLogic.clean_name("  Çağın <script>  "))
	check(OnlineLogic.clean_name("   ") == OnlineLogic.DEFAULT_NAME, "boş ad varsayılana döner")
	check(OnlineLogic.clean_name("x".repeat(40)).length() == OnlineLogic.NAME_MAX, "ad en çok 20 karakter")
	check(OnlineLogic.default_name(rng).begins_with(OnlineLogic.DEFAULT_NAME), "varsayılan ad")
	# Bulut kaydı seçimi
	var local := {"last_completed_level": 10, "level_stars": {"1": 3, "2": 2}, "settings": {"music": false}, "ads": {"x": 1}}
	var ahead := {"last_completed_level": 12, "level_stars": {}, "settings": {"music": true}}
	var behind := {"last_completed_level": 8, "level_stars": {}}
	var same_more_stars := {"last_completed_level": 10, "level_stars": {"1": 3, "2": 3}}
	check(OnlineLogic.pick_save(local, {}) == "local", "bulut boşsa yerel")
	check(OnlineLogic.pick_save(local, ahead) == "remote", "bulut ilerideyse bulut")
	check(OnlineLogic.pick_save(local, behind) == "local", "bulut gerideyse yerel")
	check(OnlineLogic.pick_save(local, same_more_stars) == "remote", "aynı bölümde daha çok yıldız bulutta")
	check(OnlineLogic.pick_save(local, local.duplicate(true)) == "local", "eşitlikte yerel")
	var payload := OnlineLogic.cloud_payload(local)
	check(not payload.has("settings") and not payload.has("ads") and payload.has("level_stars"), "cihaz ayarları buluta gitmez")
	check(local.has("settings"), "yerel kayıt değişmez")
	var merged := OnlineLogic.apply_remote(local, ahead)
	check(int(merged["last_completed_level"]) == 12 and merged["settings"]["music"] == false, "buluttan yüklerken cihaz ayarı korunur")
	# Oturum ve başlıklar
	check(not OnlineLogic.session_valid({}, 1000), "boş oturum geçersiz")
	check(OnlineLogic.session_valid({"access_token": "t", "expires_at": 2000}, 1000), "süresi dolmamış oturum")
	check(not OnlineLogic.session_valid({"access_token": "t", "expires_at": 1030}, 1000), "60 sn içinde dolacak oturum yenilenir")
	var h := OnlineLogic.headers("k", "tok")
	check(h.has("apikey: k") and h.has("Authorization: Bearer tok"), "başlıklar")
	check(OnlineLogic.headers("k").has("Authorization: Bearer k"), "oturumsuz istekte anahtar")
	# Yarış sırası
	var entries := [{"user_id": "a", "moves": 12, "stars": 2, "created_at": "1"},
		{"user_id": "b", "moves": 10, "stars": 3, "created_at": "2"},
		{"user_id": "c", "moves": 10, "stars": 3, "created_at": "3"},
		{"user_id": "d", "moves": 10, "stars": 2, "created_at": "0"}]
	check(OnlineLogic.race_rank(entries, "b") == 1 and OnlineLogic.race_rank(entries, "c") == 2, "az hamle, sonra erken gelen önde")
	check(OnlineLogic.race_rank(entries, "d") == 3 and OnlineLogic.race_rank(entries, "a") == 4, "eşit hamlede çok yıldız önde")
	check(OnlineLogic.race_rank(entries, "z") == 0, "yarışta olmayan 0")
	# Ayar dosyası: gizli anahtar asla yok
	var cfg_text := FileAccess.get_file_as_string("res://data/online.json")
	check(cfg_text.contains("sb_publishable_") and not cfg_text.contains("sb_secret_") and not cfg_text.contains("service_role"),
			"online.json yalnız herkese açık anahtar içerir")
	# Testte ağa çıkılmaz
	var svc = load("res://scripts/autoload/online_service.gd").new()
	svc._ready()
	check(svc.offline, "test/araç betiğinde OnlineService çevrim dışı")
	check(svc.url.begins_with("https://") and svc.key.begins_with("sb_publishable_"), "ayar dosyası okunuyor")
	svc.free()


func test_trade() -> void:
	var T := TradeModel
	check(T.goods().size() == 6 and T.cfg()["demand"].size() == Regions.LIST.size(), "6 mal, her bölgenin talep listesi var")
	for g in T.goods():
		check(Art.tex(str(g["icon"])) != null, "%s simgesi var" % g["id"])
		check(not T.demanded_in(g["id"]).is_empty(), "%s bir yerde aranıyor" % g["id"])
		check(not (g["id"] in T.demands(int(g["region"]))), "%s kendi bölgesinde aranmıyor" % g["id"])
		check(TranslationServer.translate("GOOD_" + str(g["id"]).to_upper()) != "GOOD_" + str(g["id"]).to_upper(), "%s çevirisi" % g["id"])
	# İlk iki bölge arasında kârlı bir döngü var (erken oyunda ticaret anlamlı)
	var day := "2026-12-01"
	check(T.role("tuz", 0) == "produce" and T.role("tuz", 1) == "demand", "tuz: Taş Vadi üretir, Nehir Boyu arar")
	var profit_days := 0
	for k in range(30):
		var dd := "2026-12-%02d" % (k % 28 + 1)
		if T.sell_price("tuz", 1, dd, 1) > T.buy_price("tuz", 0, dd):
			profit_days += 1
	check(profit_days == 30, "tuz Taş Vadi'den alınıp Nehir Boyu'nda her gün kârla satılır")
	check(T.buy_price("tuz", 0, day) == T.buy_price("tuz", 0, day), "fiyat aynı gün aynı")
	var w_seen := {}
	for k in range(1, 29):
		w_seen[T.buy_price("ipek", 4, "2026-12-%02d" % k)] = true
	check(w_seen.size() >= 4, "fiyatlar günden güne değişir (%d farklı)" % w_seen.size())
	for k in range(1, 29):
		var w := T.wave("baharat", 2, "2026-11-%02d" % k)
		check(absf(w) <= 0.2001, "dalga ±%%20 içinde")
	check(T.sell_price("ipek", 4, day, 3) >= T.sell_price("ipek", 4, day, 1), "Pazar 3'te satış kesintisi az")
	check(T.sell_price("ipek", 4, day, 1) < T.buy_price("ipek", 4, day), "aynı pazarda al-sat zarar (kesinti)")
	check(not T.sold_here("cay", 0) and T.sold_here("tuz", 0), "aranan mal burada satılmaz")
	# Alım/satım kuralları
	var save := {"currencies": {"gold": 100}, "building_levels": {}}
	check(T.buy_block(save, "tuz", 0, day, 0) == "no_market", "Pazar kurulmadan ticaret yok")
	save["building_levels"]["pazar"] = 1
	check(T.capacity(save) == 6, "ahırsız kapasite 6")
	check(T.buy_block(save, "baharat", 0, day, 0) == "locked", "Kum Denizi'ne varmadan baharat kilitli")
	check(T.buy_block(save, "cay", 0, day, 1) == "not_sold", "çay Taş Vadi'de satılmaz (aranıyor)")
	var p0 := T.buy_price("tuz", 0, day)
	check(T.buy(save, "tuz", 0, day, 0, 3) and T.qty(save, "tuz") == 3 and int(save["currencies"]["gold"]) == 100 - 3 * p0, "3 tuz alındı")
	check(is_equal_approx(T.avg_cost(save, "tuz"), float(p0)), "ortalama alış")
	check(T.load_total(save) == 3 and T.free_space(save) == 3, "yük 3/6")
	check(not T.buy(save, "tuz", 0, day, 0, 4), "kapasite aşılmaz")
	save["currencies"]["gold"] = 0
	check(T.buy_block(save, "tuz", 0, day, 0) == "no_gold", "altın yetmezse alınmaz")
	var sp := T.sell_price("tuz", 1, day, 1)
	var r := T.sell(save, "tuz", 1, day, 2)
	check(r["ok"] and r["revenue"] == 2 * sp and r["profit"] == 2 * sp - 2 * p0, "satış: gelir ve kâr (%s)" % [r])
	check(T.qty(save, "tuz") == 1 and int(save["currencies"]["gold"]) == 2 * sp, "satıştan sonra yük ve altın")
	check(not T.sell(save, "tuz", 1, day, 5)["ok"], "eldekinden fazla satılmaz")
	check(T.sell(save, "tuz", 1, day, 1)["ok"] and not save["cargo"].has("tuz"), "son birim satılınca kayıt silinir")
	# Ahır kapasitesi, yolculukta bulunan ve düşen yük
	save["building_levels"]["ahir"] = 3
	check(T.capacity(save) == 16, "Ahır 3: kapasite 16")
	check(T.add_found(save, 1, 1) == "cay" and T.qty(save, "cay") == 1, "Nehir Boyu yolculuğunda çay bulundu")
	check(T.avg_cost(save, "cay") == 0.0, "bulunan yük bedava")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check(T.lose_one(save, rng) == "cay" and T.load_total(save) == 0, "çarpmada yük düştü")
	check(T.lose_one(save, rng) == "", "yük yokken düşen yok")
	check(T.best_market("tuz", 5) == 1 and T.best_market("cini", 2) == -1, "en iyi pazar açık bölgelerden")


func test_contracts() -> void:
	var all := all_levels()
	check(Contracts.for_level(all[0], 0).is_empty() and Contracts.for_level(all[2], 2).is_empty(), "ilk 3 bölümde sözleşme yok")
	var kinds := {}
	for i in range(3, all.size()):
		var l: LevelData = all[i]
		var list := Contracts.for_level(l, i)
		check(list.size() == 2, "bölüm %d: iki sözleşme" % (i + 1))
		check(Contracts.for_level(l, i) == list, "bölüm %d: sözleşmeler sabit" % (i + 1))
		for c in list:
			kinds[c["id"]] = true
			check(TranslationServer.translate(Contracts.text_key(c)) != Contracts.text_key(c), "%s çevirisi" % c["id"])
		# Çözümü sırayla, geri almadan, hızlıca oynamak her iki sözleşmeyi de sağlar
		var m := BoardModel.new(l)
		for p in l.solution:
			if m.is_complete():
				break
			m.place_from_tray(p["type"], p["cell"])
			var g := 0
			while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and g < 4 and not m.is_finished():
				m.rotate_tile(p["cell"])
				g += 1
		var st := Contracts.stats_of(m, 1.0)
		for c in list:
			if c["id"] == "oasis" and not st["oasis"]:
				continue   # çözüm vahaya uğramıyorsa oyuncu kendisi bağlamalı
			check(Contracts.met(c, st), "bölüm %d: çözüm '%s' sözleşmesini sağlar (%s)" % [i + 1, c["id"], st])
	check(kinds.size() >= 5, "en az 5 farklı sözleşme türü kullanılıyor (%s)" % [kinds.keys()])
	# Ödül: ilk seferde mühür ve altın, ikinci seferde yok
	var save := {"currencies": {"gold": 0}}
	var l4: LevelData = all[3]
	var list4 := Contracts.for_level(l4, 3)
	var good := {"undos": 0, "corners": 0, "spare": 99, "oasis": true, "rotations": 0, "seconds": 1.0}
	var fresh := Contracts.award(save, 4, list4, good)
	check(fresh.size() == 2 and int(save["currencies"]["caravan_seal"]) == 2 and int(save["currencies"]["gold"]) == 2 * Contracts.SEAL_GOLD, "iki mühür ve altın")
	check(Contracts.award(save, 4, list4, good).is_empty() and int(save["currencies"]["caravan_seal"]) == 2, "aynı sözleşme ikinci kez ödül vermez")
	var bad := {"undos": 3, "corners": 99, "spare": 0, "oasis": false, "rotations": 99, "seconds": 9999.0}
	var save2 := {"currencies": {"gold": 0}}
	check(Contracts.award(save2, 4, list4, bad).is_empty(), "sağlanmayan sözleşme ödül vermez")
	# Döndürme sayacı geri almayla düşer
	var lm := BoardModel.new(all[5])
	var p0: Dictionary = all[5].solution[0]
	lm.place_from_tray(p0["type"], p0["cell"])
	lm.rotate_tile(p0["cell"])
	check(lm.rotate_count == 1, "döndürme sayıldı")
	lm.undo()
	check(lm.rotate_count == 0, "geri alınca döndürme sayısı düştü")


func test_production() -> void:
	var P := Production
	var save := {"currencies": {"gold": 0, "caravan_seal": 0}, "building_levels": {}, "last_completed_level": 5}
	check(not P.grant_starter(save) and P.count(save, "pickaxe") == 0, "bölüm 12'den önce hediye yok")
	save["last_completed_level"] = 12
	check(P.grant_starter(save) and P.count(save, "pickaxe") == 1 and P.count(save, "compass") == 1, "ilk hediye: her türden 1")
	check(not P.grant_starter(save) and P.count(save, "pickaxe") == 1, "hediye bir kez")
	var t0 := 1_000_000
	P.ensure_started(save, "atolye", t0)
	check(P.ready(save, "atolye", t0 + 99999) == 0, "kurulmamış bina üretmez")
	save["building_levels"]["atolye"] = 1
	P.ensure_started(save, "atolye", t0)
	check(P.ready(save, "atolye", t0 + 8 * 3600 - 1) == 0 and P.ready(save, "atolye", t0 + 8 * 3600) == 1, "Atölye 1: 8 saatte 1 kazma")
	check(P.seconds_to_next(save, "atolye", t0 + 3600) == 7 * 3600, "sonraki üretime kalan süre")
	check(P.ready(save, "atolye", t0 + 100 * 3600) == 2, "depo 2'de durur")
	check(P.collect(save, "atolye", t0 + 100 * 3600) == 2 and P.count(save, "pickaxe") == 3, "2 kazma toplandı")
	check(P.ready(save, "atolye", t0 + 100 * 3600 + 10) == 0, "depo dolu toplanınca sayaç sıfırdan başlar")
	# Kısmi toplama: artan süre korunur
	P.ensure_started(save, "cesme", t0)
	save["building_levels"]["cesme"] = 3
	P.ensure_started(save, "cesme", t0)
	check(P.collect(save, "cesme", t0 + 9 * 3600) == 2, "Çeşme 3: 4 saatte bir, 9 saatte 2")
	check(P.seconds_to_next(save, "cesme", t0 + 9 * 3600) == 3 * 3600, "kalan 1 saat korunur, sonraki 3 saat")
	# Mühür takası
	check(not P.trade_seals(save, "compass"), "Han yokken takas yok")
	save["building_levels"]["han"] = 1
	check(not P.trade_seals(save, "compass"), "mühür yetmezse takas yok")
	save["currencies"]["caravan_seal"] = 7
	check(P.trade_seals(save, "compass") and P.count(save, "compass") == 2 and int(save["currencies"]["caravan_seal"]) == 4, "3 mühür → 1 pusula")
	check(not P.trade_seals(save, "x"), "bilinmeyen tür takas edilmez")
	check(P.use(save, "compass") and P.count(save, "compass") == 1, "pusula kullanıldı")
	save["boosters"]["waterskin"] = 0
	check(not P.use(save, "waterskin"), "kalmayan kullanılamaz")
	for k in P.KINDS:
		check(Art.tex(P.ICONS[k]) != null, "%s simgesi" % k)
	# Kazma: kaya kırılır, baştan başlamada açık kalır
	var lv: LevelData = null
	for l in all_levels():
		if not l.blocked_cells.is_empty():
			lv = l
			break
	var m := BoardModel.new(lv)
	var rock: Vector2i = lv.blocked_cells[0]
	check(m.remove_blocked(rock) and not m.is_blocked(rock) and m.moves_used == 0, "kaya kırıldı, hamle yemedi")
	m.reset()
	check(not m.is_blocked(rock), "baştan başlayınca kırılan kaya geri gelmez")
	check(not m.remove_blocked(Vector2i(-5, -5)), "kaya olmayan kare kırılmaz")


func test_journey_events() -> void:
	var jm := JourneyModel.new(42, 10, "medium")
	jm.add_events(2)
	check(jm.events.size() == 2 and jm.events[0]["kind"] != jm.events[1]["kind"], "iki farklı olay")
	check(float(jm.events[0]["y"]) > float(jm.events[1]["y"]), "olaylar yol boyunca sıralı")
	var jm2 := JourneyModel.new(42, 10, "medium")
	jm2.add_events(2)
	check(jm2.events[0]["kind"] == jm.events[0]["kind"], "aynı seed aynı olay")
	# Kervanı düz yukarı sür: ilk olayda durur
	var hit_event := false
	for i in range(4000):
		jm.set_target(jm.pos + Vector2(0, -300))
		for e in jm.step(0.02):
			if e["type"] == "event":
				hit_event = true
		if hit_event:
			break
	check(hit_event and not jm.pending.is_empty(), "olay çizgisinde durdu")
	var y0 := jm.pos.y
	jm.step(0.5)
	check(jm.pos.y == y0, "olay beklerken zaman durur")
	check(jm.resolve(0) != "" and jm.pending.is_empty() and jm.events_log.size() == 1, "olay çözüldü")
	# Her olay türünün iki seçeneği de çalışır
	for kind in JourneyModel.EVENT_KINDS:
		for choice in [0, 1]:
			var m := JourneyModel.new(7, 10, "medium")
			m.bonuses = 5
			m.water = m.water_max * 0.5
			var before := {"camels": m.camels, "bonuses": m.bonuses, "water": m.water, "items": m.items.size(), "y": m.pos.y}
			m.pending = {"kind": kind}
			var out := m.resolve(choice)
			check(out != "" and TranslationServer.translate(out) != out, "%s/%d sonucu çevrilmiş" % [kind, choice])
			for key in ["_TITLE", "_BODY", "_A", "_B"]:
				var k2: String = "EV_" + kind.to_upper() + key
				check(TranslationServer.translate(k2) != k2, "%s çevirisi" % k2)
			var changed: bool = m.camels != before["camels"] or m.bonuses != before["bonuses"] or m.water != before["water"] \
					or m.items.size() != before["items"] or m.pos.y != before["y"]
			if not (kind == "merchant" and choice == 1):   # "yoluna devam" bilerek etkisiz
				check(changed, "%s/%d bir etki yaptı" % [kind, choice])
	var m3 := JourneyModel.new(1, 10, "easy")
	JourneyModel.events_off = true
	m3.add_events(2)
	check(m3.events.is_empty(), "olaylar kapatılabilir")
	JourneyModel.events_off = false


func test_junction() -> void:
	var TD := TileDefs
	check(TD.mask_of(TD.Type.JUNCTION, 0) == TD.N | TD.E | TD.S, "kavşak 0: K-D-G")
	check(TD.mask_of(TD.Type.JUNCTION, 1) == TD.E | TD.S | TD.W, "kavşak 1")
	for r in range(4):
		check(TD.type_for_mask(TD.mask_of(TD.Type.JUNCTION, r)) == TD.Type.JUNCTION, "kavşak maskesi tanınır %d" % r)
	var base := {"level_id": "j", "grid_width": 5, "grid_height": 5, "start_cell": [0, 2], "goal_cell": [4, 2],
			"points_of_interest": [[2, 0]], "blocked_cells": [], "move_limit": 99, "star_thresholds": [99, 99]}
	var no_j := base.duplicate(true)
	no_j["tile_pool"] = {"straight": 10, "corner": 10}
	var with_j := base.duplicate(true)
	with_j["tile_pool"] = {"straight": 10, "corner": 10, "junction": 1}
	var a := RouteSolver.solve(LevelData.from_dict(no_j))
	var b := RouteSolver.solve(LevelData.from_dict(with_j))
	check(a["solvable"] and a["min_moves"] == 6, "kavşaksız en az 6 parça (%d)" % a["min_moves"])
	check(b["solvable"] and b["min_moves"] == 4, "kavşakla 4 parça (%d)" % b["min_moves"])
	var used_j := false
	for p in b["placements"]:
		used_j = used_j or p["type"] == TD.Type.JUNCTION
	check(used_j, "çözüm kavşak kullanıyor")
	# Oyunda: kavşaklı çözüm iki hedefi de bağlar
	var l := LevelData.from_dict(with_j)
	var m := BoardModel.new(l, 999)
	for p in b["placements"]:
		check(m.place_from_tray(p["type"], p["cell"]), "yerleşti %s" % p["cell"])
		var g := 0
		while m.cell_mask(p["cell"]) != TD.mask_of(p["type"], p["rot"]) and g < 4:
			m.rotate_tile(p["cell"])
			g += 1
	check(m.is_complete(), "kavşaklı rota oyunda tamam")
	check(m.tray_count(TD.Type.JUNCTION) == 0, "kavşak tepsiden düştü")
	# Hub'dan dallanma: başlangıç iki yöne ayrılabilir (kavşak gerekmez)
	var hub := {"level_id": "h", "grid_width": 5, "grid_height": 5, "start_cell": [2, 2], "goal_cell": [4, 2],
			"points_of_interest": [[0, 2]], "blocked_cells": [], "tile_pool": {"straight": 4, "corner": 0},
			"move_limit": 99, "star_thresholds": [99, 99]}
	var h := RouteSolver.solve(LevelData.from_dict(hub))
	check(h["solvable"] and h["min_moves"] == 2, "başlangıçtan iki yöne dallanma: 2 parça (%d)" % h["min_moves"])
	# Seviye dosyalarında en az bir kavşak öğretim bölümü
	var found := false
	for lv in all_levels():
		if lv.tutorial_key == "TUT_JUNCTION":
			found = int(lv.tile_pool.get(TD.Type.JUNCTION, 0)) > 0
	check(found, "kavşak öğretim bölümü var ve kavşak içeriyor")


func test_bridge() -> void:
	var TD := TileDefs
	check(TD.rotation_count(TD.Type.BRIDGE) == 2, "köprünün iki yönü var")
	check(TD.type_for_mask(TD.N | TD.S, true) == TD.Type.BRIDGE, "nehirde düz maske köprüdür")
	check(TD.type_for_mask(TD.N | TD.E, true) == -1, "nehirde köşe olmaz")
	check(TD.type_for_mask(TD.N | TD.S) == TD.Type.STRAIGHT, "karada düz maske düz parçadır")
	# Dikey nehir x=2; köy solda, hedef sağda.
	var base := {"level_id": "b", "grid_width": 5, "grid_height": 5, "start_cell": [0, 2], "goal_cell": [4, 2],
			"blocked_cells": [], "points_of_interest": [], "river_cells": [[2, 0], [2, 1], [2, 2], [2, 3], [2, 4]],
			"move_limit": 99, "star_thresholds": [99, 99]}
	var no_b := base.duplicate(true)
	no_b["tile_pool"] = {"straight": 10, "corner": 10}
	check(LevelData.from_dict(no_b).validate().is_empty(), "nehirli bölüm şeması geçerli")
	check(not RouteSolver.solve(LevelData.from_dict(no_b))["solvable"], "köprüsüz nehir geçilemez")
	var with_b := base.duplicate(true)
	with_b["tile_pool"] = {"straight": 10, "corner": 10, "bridge": 1}
	var res := RouteSolver.solve(LevelData.from_dict(with_b))
	check(res["solvable"] and res["min_moves"] == 3, "köprüyle 3 parça (%d)" % res["min_moves"])
	var bridges := 0
	for p in res["placements"]:
		if p["type"] == TD.Type.BRIDGE:
			bridges += 1
			check(p["cell"].x == 2, "köprü nehirde")
	check(bridges == 1, "çözümde bir köprü")
	# Oyun kuralları
	var l := LevelData.from_dict(with_b)
	var m := BoardModel.new(l, 999)
	check(not m.place_from_tray(TD.Type.STRAIGHT, Vector2i(2, 2)), "nehre düz parça konmaz")
	check(not m.place_from_tray(TD.Type.BRIDGE, Vector2i(1, 2)), "karaya köprü konmaz")
	check(m.moves_used == 0, "reddedilen bırakma hamle harcamaz")
	check(m.place_from_tray(TD.Type.STRAIGHT, Vector2i(1, 2)), "karaya düz parça")
	check(not m.move_tile(Vector2i(1, 2), Vector2i(2, 1)), "düz parça nehre taşınamaz")
	check(m.place_from_tray(TD.Type.BRIDGE, Vector2i(2, 1)), "köprü nehre")
	check(m.move_tile(Vector2i(2, 1), Vector2i(2, 2)), "köprü nehirde taşınır")
	check(not m.move_tile(Vector2i(2, 2), Vector2i(3, 3)), "köprü karaya taşınamaz")
	check(m.cell_mask(Vector2i(2, 2)) == TD.W | TD.E, "köprü komşulara göre yatay döner")
	check(m.place_from_tray(TD.Type.STRAIGHT, Vector2i(3, 2)), "karşı yakaya düz parça")
	check(m.is_complete(), "köprüyle rota tamam")
	# Nehir şema kuralları
	var bad := with_b.duplicate(true)
	bad["blocked_cells"] = [[2, 0]]
	check(not LevelData.from_dict(bad).validate().is_empty(), "kapalı kare nehirle çakışamaz")
	bad = with_b.duplicate(true)
	bad["river_cells"].append([0, 2])
	check(not LevelData.from_dict(bad).validate().is_empty(), "nehir köyle çakışamaz")
	# Üretici: nehir karşı kenarlara uzanır, köy ve hedef karşı yakalarda, çözüm köprü kullanır.
	for seed in [3, 11, 99, 500]:
		var a := LevelBaker.generate(seed, 6, 6, {"blocked": 0.1, "river": true})
		var b := LevelBaker.generate(seed, 6, 6, {"blocked": 0.1, "river": true})
		check(a["ok"], "nehirli seed %d üretildi" % seed)
		if not a["ok"]:
			continue
		check(JSON.stringify(a["data"]) == JSON.stringify(b["data"]), "nehirli seed %d deterministik" % seed)
		var gl := LevelData.from_dict(a["data"])
		check(gl.validate().is_empty(), "nehirli seed %d şema" % seed)
		check(int(gl.tile_pool[TD.Type.BRIDGE]) >= 1, "nehirli seed %d köprü havuzu" % seed)
		var rows := {}
		var cols := {}
		for c in gl.river_cells:
			rows[c.y] = true
			cols[c.x] = true
		check(rows.size() == 6 or cols.size() == 6, "nehir tahtayı boydan boya keser (seed %d)" % seed)
		var gm := BoardModel.new(gl, 999)
		for p in gl.solution:
			check(gm.place_from_tray(p["type"], p["cell"]), "seed %d çözüm yerleşir %s" % [seed, p["cell"]])
			var g := 0
			while gm.cell_mask(p["cell"]) != TD.mask_of(p["type"], p["rot"]) and g < 4:
				gm.rotate_tile(p["cell"])
				g += 1
		check(gm.is_complete(), "nehirli seed %d oyunda çözülüyor" % seed)
	# Nehirsiz üretim eski bölümleri değiştirmez (aynı seed, aynı tahta)
	var plain := LevelBaker.generate(42, 6, 6, {"blocked": 0.2, "pois": 1})
	check(not plain["data"].has("river_cells"), "nehirsiz üretimde nehir alanı yok")


func test_dune_oasis() -> void:
	var TD := TileDefs
	# Derin kum: 5x3, köy (0,1) -> hedef (4,1); orta sıra kum, üst sıra serbest.
	var base := {"level_id": "d", "grid_width": 5, "grid_height": 3, "start_cell": [0, 1], "goal_cell": [4, 1],
			"blocked_cells": [[0, 2], [1, 2], [2, 2], [3, 2], [4, 2]], "points_of_interest": [],
			"dune_cells": [[1, 1], [2, 1], [3, 1]], "tile_pool": {"straight": 6, "corner": 6},
			"move_limit": 99, "star_thresholds": [99, 99]}
	var l := LevelData.from_dict(base)
	check(l.validate().is_empty(), "kumlu bölüm şeması geçerli")
	var res := RouteSolver.solve(l)
	# Kumdan düz: 3 parça x 2 = 6; üstten dolaşma: 5 parça (köşe x4 + düz) = 5 -> çözücü 5 seçmeli
	check(res["solvable"] and res["min_moves"] == 5, "kum pahalı, üstten dolaşma seçilir (%d)" % res["min_moves"])
	var m := BoardModel.new(l, 99)
	check(m.place_from_tray(TD.Type.STRAIGHT, Vector2i(1, 1)) and m.moves_used == 2, "kuma koymak 2 hamle")
	check(m.undo() and m.moves_used == 0, "geri alma 2 hamleyi iade eder")
	var tight := BoardModel.new(l, 1)
	check(not tight.place_from_tray(TD.Type.STRAIGHT, Vector2i(1, 1)), "1 hamle kalınca kuma konamaz")
	check(tight.place_from_tray(TD.Type.STRAIGHT, Vector2i(1, 0)), "1 hamleyle normal kareye konur")
	# Vaha: bağlanınca +3, bağlantı kopsa da kalır, bonusu getiren işlem geri alınınca gider.
	var ob := {"level_id": "o", "grid_width": 5, "grid_height": 3, "start_cell": [0, 1], "goal_cell": [4, 1],
			"blocked_cells": [], "points_of_interest": [], "oasis_cells": [[1, 0]],
			"tile_pool": {"straight": 6, "corner": 6}, "move_limit": 10, "star_thresholds": [10, 10]}
	var ol := LevelData.from_dict(ob)
	check(ol.validate().is_empty(), "vahalı bölüm şeması geçerli")
	check(ol.is_hub(Vector2i(1, 0)), "vaha bir duraktır")
	var om := BoardModel.new(ol, 10)
	check(not om.can_place(Vector2i(1, 0)), "vahaya parça konmaz")
	check(om.place_from_tray(TD.Type.STRAIGHT, Vector2i(1, 1)), "köyün yanına düz")
	check(om.oasis_bonus() == 0, "vaha henüz bağlı değil")
	# (1,1) düz yatay; vahaya bağlamak için (1,1)'i dikey yap: köy (0,1) kopar ama vaha-(1,1)-? bağlantısı köye gerekmez
	var placed := om.place_from_tray(TD.Type.CORNER, Vector2i(0, 0))
	check(placed, "köşe (0,0)")
	var g := 0
	while om.cell_mask(Vector2i(0, 0)) != (TD.S | TD.E) and g < 4:
		om.rotate_tile(Vector2i(0, 0))
		g += 1
	check(om.oasis_bonus() == LevelData.OASIS_BONUS, "vaha bağlandı: +3 (%d)" % om.oasis_bonus())
	var left_before := om.moves_left()
	check(om.return_to_tray(Vector2i(0, 0)), "bağlantıyı kopar")
	check(om.oasis_bonus() == LevelData.OASIS_BONUS and om.moves_left() == left_before, "bonus bağlantı kopsa da kalır")
	check(om.undo(), "tepsiye geri koymayı geri al")
	while om.oasis_bonus() > 0 and om.undo():
		pass
	check(om.oasis_bonus() == 0, "bonusu getiren işlem geri alınınca bonus gider")
	check(om.net_moves() == om.moves_used, "bonus yokken net = harcanan")
	# Üretici: kum ve vaha ile deterministik, çözülebilir, limit içinde oynanabilir
	for seed in [5, 77, 300]:
		var a := LevelBaker.generate(seed, 7, 7, {"blocked": 0.08, "dunes": 0.25, "oases": 1, "move_slack": 2})
		var b := LevelBaker.generate(seed, 7, 7, {"blocked": 0.08, "dunes": 0.25, "oases": 1, "move_slack": 2})
		check(a["ok"], "kumlu/vahalı seed %d üretildi" % seed)
		if not a["ok"]:
			continue
		check(JSON.stringify(a["data"]) == JSON.stringify(b["data"]), "seed %d deterministik" % seed)
		var gl := LevelData.from_dict(a["data"])
		check(gl.validate().is_empty(), "seed %d şema" % seed)
		var gm := BoardModel.new(gl)
		for p in gl.solution:
			check(gm.place_from_tray(p["type"], p["cell"]), "seed %d çözüm limit içinde yerleşir %s" % [seed, p["cell"]])
			var k := 0
			while gm.cell_mask(p["cell"]) != TD.mask_of(p["type"], p["rot"]) and k < 4:
				gm.rotate_tile(p["cell"])
				k += 1
		check(gm.is_complete(), "seed %d hamle limiti içinde çözülüyor" % seed)
		check(gl.stars_for(gm.net_moves()) == 3, "seed %d çözümle 3 yıldız (net %d)" % [seed, gm.net_moves()])


func test_demo_levels() -> void:
	var levels := all_levels()
	check(levels.size() == 80, "demo 80 bölüm (%d)" % levels.size())
	var dune_tut := false
	var oasis_tut := false
	for l in levels:
		if l.tutorial_key == "TUT_DUNE":
			dune_tut = not l.dune_cells.is_empty()
		if l.tutorial_key == "TUT_OASIS":
			oasis_tut = not l.oasis_cells.is_empty()
	check(dune_tut, "kum öğretim bölümü kum içeriyor")
	check(oasis_tut, "vaha öğretim bölümü vaha içeriyor")
	var warns := LevelBaker.check_sequence(levels)
	check(warns.is_empty(), "bölümlerde tekrar kuralı uyarısı yok: %s" % [warns])
	# Her bölüm çözümüyle hamle limiti içinde ve 3 yıldızla bitiyor
	for l in levels:
		var m := BoardModel.new(l)
		for p in l.solution:
			if m.is_complete():
				break
			m.place_from_tray(p["type"], p["cell"])
			var g := 0
			while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and g < 4 and not m.is_finished():
				m.rotate_tile(p["cell"])
				g += 1
		if not m.is_complete() or l.stars_for(m.net_moves()) != 3:
			check(false, "%s çözüm limit içinde 3 yıldız değil (net %d, limit %d)" % [l.level_id, m.net_moves(), l.move_limit])


func test_ad_policy() -> void:
	var cfg := {"ads_enabled": true, "ad_daily_cap": 2, "ad_min_interval_s": 30}
	var st := {}
	var t0 := 1_800_000_000
	check(AdPolicy.block_reason(cfg, st, t0) == "", "ilk reklam serbest")
	AdPolicy.record(st, t0)
	check(AdPolicy.block_reason(cfg, st, t0 + 10) == "interval", "30 sn dolmadan ikinci reklam yok")
	check(AdPolicy.block_reason(cfg, st, t0 + 31) == "", "süre dolunca serbest")
	AdPolicy.record(st, t0 + 31)
	check(AdPolicy.block_reason(cfg, st, t0 + 100) == "cap", "günlük sınır 2")
	check(AdPolicy.block_reason(cfg, st, t0 + 86400 * 2) == "", "ertesi gün sayaç sıfır")
	var off := cfg.duplicate()
	off["ads_enabled"] = false
	check(AdPolicy.block_reason(off, {}, t0) == "disabled", "uzaktan kapatma anahtarı")
	var defaults = JSON.parse_string(FileAccess.get_file_as_string("res://data/remote_config.json"))
	check(typeof(defaults) == TYPE_DICTIONARY and defaults.has("ads_enabled") and int(defaults["ad_extra_moves"]) == 3,
			"remote_config varsayılanları okunur")


func test_daily_quests() -> void:
	var a := DailyQuests.generate("2026-11-20")
	var b := DailyQuests.generate("2026-11-20")
	check(JSON.stringify(a) == JSON.stringify(b), "aynı gün aynı görevler")
	check(a.size() == 3, "günde 3 görev")
	var types := {}
	for q in a:
		types[q["type"]] = true
		check(DailyQuests.TYPES.has(q["type"]), "bilinen görev türü")
	check(types.size() == 3, "görevler farklı türde")
	var differs := false
	for d in ["2026-11-21", "2026-11-22", "2026-11-23"]:
		differs = differs or JSON.stringify(DailyQuests.generate(d)) != JSON.stringify(a)
	check(differs, "günler arasında görevler değişir")
	var st := {}
	check(DailyQuests.ensure_day(st, "2026-11-20"), "yeni gün görev üretir")
	check(not DailyQuests.ensure_day(st, "2026-11-20"), "aynı gün yeniden üretmez")
	var q: Dictionary = st["quests"][0]
	check(DailyQuests.claim(st, 0) == 0, "bitmemiş görevin ödülü alınamaz")
	var done := DailyQuests.progress(st, q["type"], int(q["target"]) + 5)
	check(done.has(0) and int(q["progress"]) == int(q["target"]), "ilerleme hedefte durur")
	check(DailyQuests.claimable(st) >= 1, "alınabilir görev var")
	check(DailyQuests.claim(st, 0) == int(q["reward"]), "ödül alınır")
	check(DailyQuests.claim(st, 0) == 0, "ödül iki kez alınmaz")
	check(DailyQuests.ensure_day(st, "2026-11-21") and not st["quests"][0]["claimed"], "ertesi gün sıfırlanır")


func test_regions() -> void:
	var v := Regions.visible(60)
	check(v.size() == 5, "60 bölümde 5 bölge")
	var expect := 1
	for r in v:
		check(int(r["from"]) == expect, "bölgeler boşluksuz: %s" % r["key"])
		expect = int(r["to"]) + 1
	check(expect == 61, "bölgeler 60'a kadar")
	check(Regions.visible(25).size() == 2 and int(Regions.visible(25)[1]["to"]) == 25, "eksik bölge kısaltılır")
	check(Regions.of_index(34)["key"] == "REGION_SAND", "bölüm 35 Kum Denizi'nde")
	for r in Regions.LIST:
		check(ResourceLoader.exists("res://assets/art/" + r["art"]), "bölge görseli var: %s" % r["art"])


func test_daily_puzzle() -> void:
	check(DailyPuzzle.weekday("2026-11-16") == 1, "16 Kasım 2026 pazartesi")
	check(DailyPuzzle.weekday("2026-11-22") == 0, "22 Kasım 2026 pazar")
	check(DailyPuzzle.yesterday("2026-03-01") == "2026-02-28", "dün hesabı ay başında")
	var t0 := Time.get_ticks_msec()
	var a := DailyPuzzle.generate("2026-11-16")
	var ms := Time.get_ticks_msec() - t0
	check(not a.is_empty(), "günün bulmacası üretildi (%d ms)" % ms)
	print("    günün bulmacası üretim süresi: %d ms" % ms)
	check(JSON.stringify(a) == JSON.stringify(DailyPuzzle.generate("2026-11-16")), "aynı gün aynı bulmaca")
	check(JSON.stringify(a) != JSON.stringify(DailyPuzzle.generate("2026-11-17")), "ertesi gün farklı bulmaca")
	for day in ["2026-11-16", "2026-11-18", "2026-11-20", "2026-11-21", "2026-11-22"]:
		var d := DailyPuzzle.generate(day)
		check(not d.is_empty(), "%s üretildi" % day)
		if d.is_empty():
			continue
		var l := LevelData.from_dict(d)
		check(l.validate().is_empty(), "%s şema" % day)
		var m := BoardModel.new(l)
		for p in l.solution:
			if m.is_complete():
				break
			m.place_from_tray(p["type"], p["cell"])
			var g := 0
			while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and g < 4 and not m.is_finished():
				m.rotate_tile(p["cell"])
				g += 1
		check(m.is_complete() and l.stars_for(m.net_moves()) == 3, "%s çözümle 3 yıldız" % day)
	# Seri
	var st := {}
	DailyPuzzle.ensure_day(st, "2026-11-16")
	check(DailyPuzzle.record_win(st, "2026-11-16", 3) == DailyPuzzle.BASE_REWARD + DailyPuzzle.STREAK_BONUS, "ilk gün ödül + seri 1")
	check(DailyPuzzle.record_win(st, "2026-11-16", 2) == 0 and int(st["stars"]) == 3, "aynı gün ikinci ödül yok, en iyi yıldız kalır")
	DailyPuzzle.ensure_day(st, "2026-11-17")
	DailyPuzzle.record_win(st, "2026-11-17", 1)
	check(int(st["streak"]) == 2, "üst üste iki gün: seri 2")
	DailyPuzzle.ensure_day(st, "2026-11-19")
	check(int(st["streak"]) == 0, "bir gün kaçınca seri sıfır")
	DailyPuzzle.record_win(st, "2026-11-19", 3)
	check(int(st["streak"]) == 1, "yeniden başlayınca seri 1")


func test_achievements_collection() -> void:
	var ids := {}
	for a in Achievements.LIST:
		check(not ids.has(a["id"]), "başarım kimliği tekil: %s" % a["id"])
		ids[a["id"]] = true
		check(int(a["target"]) > 0 and int(a["reward"]) > 0, "%s hedef ve ödül pozitif" % a["id"])
	var stats := {"levels_won": 1}
	var st := {}
	var fresh := Achievements.check(stats, st)
	check(fresh == ["first_route"], "ilk rota başarımı açıldı: %s" % [fresh])
	check(Achievements.check(stats, st).is_empty(), "aynı başarım iki kez açılmaz")
	check(Achievements.claimable(st) == 1, "alınabilir 1")
	check(Achievements.claim(st, "first_route") == 10 and Achievements.claim(st, "first_route") == 0, "ödül bir kez alınır")
	check(Achievements.claim(st, "levels_60") == 0, "açılmamış başarımın ödülü alınmaz")
	stats["levels_won"] = 60
	check(Achievements.check(stats, st).size() == 3, "60 bölümde üç bölüm başarımı birden")
	# Koleksiyon: önce eksik parçalar düşer, set tamamlanınca bir kez bonus
	var inv := {}
	var done: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var got := {}
	var completed := ""
	for i in range(3):
		var it := Collection.pick(rng, inv, 0)
		got[it] = true
		var c := Collection.add(inv, done, it)
		if not c.is_empty():
			completed = c
	check(got.size() == 3, "ilk üç bulgu setin üç farklı parçası")
	check(completed == "anatolia" and done == ["anatolia"], "set tamamlandı")
	check(Collection.add(inv, done, "kilim").is_empty(), "tamam set ikinci kez bonus vermez")
	var all_items := {}
	for s in Collection.SETS:
		for it in s["items"]:
			check(not all_items.has(it), "parça tek sette: %s" % it)
			all_items[it] = true
	check(all_items.size() == 12, "12 parça")
	check(Collection.set_for_region(1)["id"] == "river" and Collection.set_for_region(4)["id"] == "bazaar", "bölge-set eşleşmesi")
	check(Regions.index_of(25) == 1 and Regions.index_of(59) == 4, "bölge sırası")


## İpucu adımlarını izleyen oyuncu, tahtayı karıştırmış olsa bile her bölümü bitirir.
func test_hint_advisor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var solved := 0
	for l in all_levels():
		var m := BoardModel.new(l, 999)
		# Rastgele birkaç yanlış hamle
		for k in range(4):
			var c := Vector2i(rng.randi_range(0, l.grid_width - 1), rng.randi_range(0, l.grid_height - 1))
			m.place_from_tray(rng.randi_range(0, 1), c)
		var guard := 0
		while not m.is_complete() and guard < 200:
			var a := HintAdvisor.next_action(m, l.solution)
			match a["kind"]:
				"remove":
					m.return_to_tray(a["cell"])
				"rotate":
					m.rotate_tile(a["cell"])
				"place":
					m.place_from_tray(a["type"], a["cell"])
				"none":
					break
			guard += 1
		if m.is_complete():
			solved += 1
		else:
			check(false, "%s ipuçlarıyla bitmedi" % l.level_id)
	check(solved == all_levels().size(), "ipuçlarını izleyen her bölümü bitirir (%d)" % solved)
	# İlk öneri: boş tahtada yerleştir; yanlış parça varsa önce kaldır
	var l1 := all_levels()[0]
	var m1 := BoardModel.new(l1, 99)
	check(HintAdvisor.next_action(m1, l1.solution)["kind"] == "place", "boş tahtada yerleştir")
	var wrong := Vector2i(-1, -1)
	for y in range(l1.grid_height):
		for x in range(l1.grid_width):
			var c := Vector2i(x, y)
			var in_sol := false
			for p in l1.solution:
				in_sol = in_sol or p["cell"] == c
			if wrong.x < 0 and not in_sol and m1.can_place(c, TileDefs.Type.STRAIGHT):
				wrong = c
	m1.place_from_tray(TileDefs.Type.STRAIGHT, wrong)
	var a1 := HintAdvisor.next_action(m1, l1.solution)
	check(a1["kind"] == "remove" and a1["cell"] == wrong, "yanlış yerdeki parça için kaldır önerisi")


func test_audio_assets() -> void:
	var am = load("res://scripts/autoload/audio_manager.gd")
	for n in am.SFX_NAMES:
		check(ResourceLoader.exists(am.SFX_PATH % n), "efekt dosyası var: %s" % n)
	for n in am.MUSIC_NAMES:
		check(ResourceLoader.exists(am.MUSIC_PATH % n), "müzik dosyası var: %s" % n)
	# Koddaki her play_sfx / play_music çağrısı tanımlı bir sese gitmeli.
	var re := RegEx.create_from_string("play_(sfx|music)\\(\"([a-z0-9_]+)\"")
	var re_bind := RegEx.create_from_string("play_sfx\\.bind\\(\"([a-z0-9_]+)\"")
	var files := ["res://scripts/scenes/puzzle_board.gd", "res://scripts/scenes/journey.gd", "res://scripts/scenes/town.gd",
			"res://scripts/scenes/result_screen.gd", "res://scripts/scenes/level_select.gd", "res://scripts/ui/ui_kit.gd"]
	var seen := 0
	for f in files:
		var src := FileAccess.get_file_as_string(f)
		for m in re.search_all(src):
			seen += 1
			var list: Array = am.SFX_NAMES if m.get_string(1) == "sfx" else am.MUSIC_NAMES
			check(list.has(m.get_string(2)), "%s: tanımsız ses '%s'" % [f.get_file(), m.get_string(2)])
		for m in re_bind.search_all(src):
			seen += 1
			check(am.SFX_NAMES.has(m.get_string(1)), "%s: tanımsız ses '%s'" % [f.get_file(), m.get_string(1)])
	check(seen >= 10, "koddaki ses çağrıları bulundu (%d)" % seen)
	for k in am.SFX_DB:
		check(am.SFX_NAMES.has(k), "ses düzeyi tablosunda bilinmeyen efekt: %s" % k)
	check(FileAccess.file_exists("res://docs/lisanslar.md"), "lisans envanteri var")
