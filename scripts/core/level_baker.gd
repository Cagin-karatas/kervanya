class_name LevelBaker
extends RefCounted
## İçerik fabrikası çekirdeği (plan §6): bölüm verisini çöz, hamle/yıldız dengesini yaz,
## rastgele seed'den bölüm üret ve bölüm dizisini tekrar kurallarına göre denetle.

const HARD_DIFFICULTY := 7


## Bölüm sözlüğünü çözer ve şu alanları yazar: minimum_solution_moves, move_limit,
## star_thresholds, solution. Dönüş: {ok, data, errors, min_moves, practical, nodes}
static func bake(d: Dictionary) -> Dictionary:
	var src := d.duplicate(true)
	src["move_limit"] = 999
	src["minimum_solution_moves"] = 0
	src["star_thresholds"] = [999, 999]
	var level := LevelData.from_dict(src)
	var errs := level.validate()
	if not errs.is_empty():
		return {"ok": false, "data": d, "errors": errs}
	var res := RouteSolver.solve(level)
	if not res["solvable"]:
		return {"ok": false, "data": d, "errors": PackedStringArray(["Çözüm yok: parça havuzu veya kapalı kareler rotaya izin vermiyor"])}
	var min_moves: int = res["min_moves"]
	# Pratik minimum: çözüm sırasıyla oynandığında otomatik yönlendirme sonrası gereken
	# döndürmeler dahil hamle sayısı. Üç yıldız bununla garanti edilir.
	var practical := practical_moves(level, res["placements"])
	var via_oasis := false
	# Vahalı bölümde vahadan geçen rota da denenir; bonus sayesinde net olarak daha ucuzsa limit ona göre kurulur.
	if not level.oasis_cells.is_empty():
		var via := src.duplicate(true)
		for o in level.oasis_cells:
			via["points_of_interest"].append([o.x, o.y])
		via["oasis_cells"] = []
		var vres := RouteSolver.solve(LevelData.from_dict(via))
		if vres["solvable"]:
			var p2 := practical_moves(level, vres["placements"])
			if p2 < practical:
				via_oasis = true
				practical = p2
				res = vres
				# Net en kısa: vaha bonusu düşülmüş bedel (doğrulama ve zorluk net hamleyle çalışır).
				min_moves = maxi(1, int(vres["min_moves"]) - LevelData.OASIS_BONUS * level.oasis_cells.size())
	# Rota vahaya kendiliğinden değiyorsa bonus pratik hamleyi düşürür; en kısa da net olarak verilir.
	min_moves = mini(min_moves, practical)
	var slack: int = int(d.get("move_slack", 4))
	var out := d.duplicate(true)
	out["minimum_solution_moves"] = min_moves
	var limit := practical + slack
	# Vahalı rotada bonus vahaya varınca gelir; o ana kadar hamle yetmeli. Gerekirse limit artırılır.
	while limit < practical + slack + 6 and not _plays_within(level, res["placements"], limit):
		limit += 1
	out["move_limit"] = limit
	out["star_thresholds"] = [practical + ceili(slack * 0.4), practical + ceili(slack * 0.75)]
	var sol := []
	for p in res["placements"]:
		sol.append({"cell": [p["cell"].x, p["cell"].y], "type": TileDefs.TYPE_NAMES[p["type"]], "rot": p["rot"]})
	if via_oasis:
		out["oasis_route"] = true
	else:
		out.erase("oasis_route")
	out["solution"] = sol
	return {"ok": true, "data": out, "errors": PackedStringArray(), "min_moves": min_moves,
			"practical": practical, "nodes": res["nodes"]}


static func _plays_within(level: LevelData, placements: Array, limit: int) -> bool:
	var m := BoardModel.new(level, limit)
	for p in placements:
		if m.is_complete():
			return true
		if not m.place_from_tray(p["type"], p["cell"]):
			return false
		var guard := 0
		while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4:
			if not m.rotate_tile(p["cell"]):
				return false
			guard += 1
	return m.is_complete()


## Çözüm oynandığında rotaya bağlanan sabit (eski yol) parça sayısı.
static func fixed_on_route(d: Dictionary) -> int:
	var level := LevelData.from_dict(d)
	var m := BoardModel.new(level, 999)
	for p in level.solution:
		m.place_from_tray(p["type"], p["cell"])
		var guard := 0
		while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4:
			m.rotate_tile(p["cell"])
			guard += 1
	var r := m.reachable()
	var n := 0
	for c in level.fixed_tiles:
		if r.has(c):
			n += 1
	return n


static func practical_moves(level: LevelData, placements: Array) -> int:
	var m := BoardModel.new(level, 999)
	for p in placements:
		m.place_from_tray(p["type"], p["cell"])
		var guard := 0
		while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4:
			m.rotate_tile(p["cell"])
			guard += 1
	return m.net_moves()


## Aynı seed ve ayarlar her cihazda aynı bölümü üretir.
## opts: blocked (0-0.4 kapalı kare oranı), pois (pazar sayısı), spare_straight, spare_corner, move_slack,
##       junction (kavşak kullanılabilir), spare_junction,
##       river (tahtayı kesen nehir), river_meander (0-1 kıvrım olasılığı), spare_bridge,
##       dunes (0-0.5 derin kum oranı), oases (vaha sayısı),
##       fixed (çözümden sabitlenen eski yol parçası sayısı), fixed_decoys (rotada olmayan sabit parça sayısı)
static func generate(seed: int, w: int, h: int, opts: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var density := clampf(float(opts.get("blocked", 0.15)), 0.0, 0.4)
	var n_pois := int(opts.get("pois", 0))
	var use_river: bool = opts.get("river", false)
	for attempt in range(60):
		var river := {}
		var horizontal := false
		if use_river:
			horizontal = rng.randf() < 0.5
			for c in river_path(rng, w, h, horizontal, float(opts.get("river_meander", 0.3))):
				river[c] = true
		var start := _edge_cell(rng, w, h)
		var goal := _edge_cell(rng, w, h)
		if river.has(start) or river.has(goal):
			continue
		if absi(start.x - goal.x) + absi(start.y - goal.y) < (w + h) / 2:
			continue
		# Nehirli bölümde köy ve hedef nehrin karşı yakalarında olmalı.
		if use_river and river_side(river, start, horizontal) == river_side(river, goal, horizontal):
			continue
		var taken := {start: true, goal: true}
		var pois := []
		for i in range(n_pois):
			# Nehirli tahtada pazar suya veya başka hedefe denk gelirse yeniden çekilir
			# (nehirsiz üretimin sırası eski bölümlerle aynı kalsın diye yalnız nehirde).
			for k in range(8 if use_river else 1):
				var c := Vector2i(rng.randi_range(1, w - 2), rng.randi_range(1, h - 2))
				if not taken.has(c) and not river.has(c):
					taken[c] = true
					pois.append([c.x, c.y])
					break
		var oases := []
		for i in range(int(opts.get("oases", 0))):
			for k in range(8):
				var c := Vector2i(rng.randi_range(1, w - 2), rng.randi_range(1, h - 2))
				if not taken.has(c) and not river.has(c):
					taken[c] = true
					oases.append([c.x, c.y])
					break
		var blocked := []
		for y in range(h):
			for x in range(w):
				var c := Vector2i(x, y)
				if not taken.has(c) and not river.has(c) and rng.randf() < density:
					blocked.append([x, y])
					taken[c] = true
		# Derin kum: eski bölümlerin seed sırası bozulmasın diye yalnız istenince çekilir.
		var dunes := []
		var dune_p := clampf(float(opts.get("dunes", 0.0)), 0.0, 0.5)
		if dune_p > 0.0:
			for y in range(h):
				for x in range(w):
					var c := Vector2i(x, y)
					if not taken.has(c) and not river.has(c) and rng.randf() < dune_p:
						dunes.append([x, y])
		var river_list := []
		for c in river:
			river_list.append([c.x, c.y])
		var d := {
			"level_id": "gen_%d" % seed, "content_version": 1, "world_id": 1, "chapter_id": 1,
			"grid_width": w, "grid_height": h, "start_cell": [start.x, start.y], "goal_cell": [goal.x, goal.y],
			"blocked_cells": blocked, "points_of_interest": pois,
			"tile_pool": {"straight": w * h, "corner": w * h, "junction": (w * h if opts.get("junction", false) else 0),
					"bridge": (w * h if use_river else 0)},
			"move_slack": int(opts.get("move_slack", 4)), "difficulty_score": 3,
			"rhythm": "", "template_id": "gen", "tutorial_key": "", "assist_after_fail_count": 3,
			"seed": seed,
		}
		if use_river:
			d["river_cells"] = river_list
		if not dunes.is_empty():
			d["dune_cells"] = dunes
		if not oases.is_empty():
			d["oasis_cells"] = oases
		var first := bake(d)
		if not first["ok"]:
			continue
		var counts := {"straight": 0, "corner": 0, "junction": 0, "bridge": 0}
		for p in first["data"]["solution"]:
			counts[p["type"]] += 1
		d["tile_pool"] = {
			"straight": counts["straight"] + int(opts.get("spare_straight", 1)),
			"corner": counts["corner"] + int(opts.get("spare_corner", 1)),
		}
		if counts["junction"] > 0:
			d["tile_pool"]["junction"] = counts["junction"] + int(opts.get("spare_junction", 0))
		if counts["bridge"] > 0:
			d["tile_pool"]["bridge"] = counts["bridge"] + int(opts.get("spare_bridge", 0))
		# Eski yol: çözümdeki bazı parçalar baştan sabit konur (havuzdan düşer); istenirse
		# rotada olmayan yanıltıcı sabit parçalar da eklenir. Seed sırası yalnız istenince değişir.
		var n_fixed := int(opts.get("fixed", 0))
		var n_decoy := int(opts.get("fixed_decoys", 0))
		if n_fixed > 0 or n_decoy > 0:
			var fixed := []
			var used := {}
			var sol: Array = first["data"]["solution"].duplicate()
			var cand := sol.filter(func(p) -> bool: return p["type"] in ["straight", "corner"])
			for k in range(mini(n_fixed, cand.size())):
				var p: Dictionary = cand.pop_at(rng.randi_range(0, cand.size() - 1))
				fixed.append(p.duplicate())
				used[Vector2i(p["cell"][0], p["cell"][1])] = true
				d["tile_pool"][p["type"]] = int(d["tile_pool"][p["type"]]) - 1
			var on_route := {}
			for p in sol:
				on_route[Vector2i(p["cell"][0], p["cell"][1])] = true
			for k in range(n_decoy):
				for tries in range(20):
					var c := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
					if taken.has(c) or river.has(c) or on_route.has(c) or used.has(c) or dunes.has([c.x, c.y]):
						continue
					var ty := "straight" if rng.randf() < 0.5 else "corner"
					fixed.append({"cell": [c.x, c.y], "type": ty, "rot": rng.randi_range(0, 3 if ty == "corner" else 1)})
					used[c] = true
					break
			d["fixed_tiles"] = fixed
		var final := bake(d)
		if final["ok"]:
			return final
	return {"ok": false, "data": {}, "errors": PackedStringArray(["Bu ayarlarla çözülebilir bölüm üretilemedi"])}


## Tahtayı bir kenardan karşı kenara kesen, kıvrılabilen nehir.
## horizontal=false: yukarıdan aşağı akar (her satırda en az bir kare); true: soldan sağa.
static func river_path(rng: RandomNumberGenerator, w: int, h: int, horizontal: bool, meander: float) -> Array[Vector2i]:
	var along := w if horizontal else h
	var across := h if horizontal else w
	var out: Array[Vector2i] = []
	var pos := rng.randi_range(maxi(1, across / 2 - 1), mini(across - 2, across / 2 + 1))
	for i in range(along):
		out.append(Vector2i(i, pos) if horizontal else Vector2i(pos, i))
		if i < along - 1 and rng.randf() < meander:
			var np := clampi(pos + (1 if rng.randf() < 0.5 else -1), 1, across - 2)
			if np != pos:
				# Kıvrım: aynı sırada yan kareye geçer, nehir kesintisiz kalır.
				pos = np
				out.append(Vector2i(i, pos) if horizontal else Vector2i(pos, i))
	return out


## Hücre nehrin hangi yakasında: -1 (sol/üst), 1 (sağ/alt), 0 (nehirde).
static func river_side(river: Dictionary, c: Vector2i, horizontal: bool) -> int:
	if river.has(c):
		return 0
	var i := c.x if horizontal else c.y
	var p := c.y if horizontal else c.x
	var lo := 1000
	for r in river:
		if (r.x if horizontal else r.y) == i:
			lo = mini(lo, r.y if horizontal else r.x)
	return -1 if p < lo else 1


## JSON okunurken tüm sayılar float olur; dosyaya yazmadan önce tam sayıları int'e çevirir
## (bölüm dosyaları "6.0" yerine "6" içersin, diff'ler gürültüsüz kalsın).
static func clean_numbers(v):
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if is_equal_approx(v, roundf(v)) else v
		TYPE_ARRAY:
			var a := []
			for x in v:
				a.append(clean_numbers(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = clean_numbers(v[k])
			return d
	return v


static func _edge_cell(rng: RandomNumberGenerator, w: int, h: int) -> Vector2i:
	match rng.randi_range(0, 3):
		0:
			return Vector2i(rng.randi_range(0, w - 1), 0)
		1:
			return Vector2i(rng.randi_range(0, w - 1), h - 1)
		2:
			return Vector2i(0, rng.randi_range(0, h - 1))
	return Vector2i(w - 1, rng.randi_range(0, h - 1))


## Plan §6 "Tekrar önleme" kurallarından veriyle denetlenebilenler. Uyarı listesi döner.
static func check_sequence(levels: Array) -> PackedStringArray:
	var warns := PackedStringArray()
	for i in range(levels.size()):
		var l: LevelData = levels[i]
		var n := i + 1
		for j in range(maxi(0, i - 10), i):
			var p: LevelData = levels[j]
			if not l.template_id.is_empty() and l.template_id == p.template_id:
				warns.append("Bölüm %d: şablon '%s' son 10 bölümde (bölüm %d) kullanıldı" % [n, l.template_id, j + 1])
		for j in range(maxi(0, i - 5), i):
			var p: LevelData = levels[j]
			if l.start_cell == p.start_cell and l.goal_cell == p.goal_cell:
				warns.append("Bölüm %d: başlangıç/bitiş bölüm %d ile aynı (son 5 bölüm kuralı)" % [n, j + 1])
		if i > 0 and l.difficulty_score >= HARD_DIFFICULTY and levels[i - 1].difficulty_score >= HARD_DIFFICULTY:
			warns.append("Bölüm %d: iki zor bölüm arka arkaya" % n)
		for j in range(i):
			if board_key(l) == board_key(levels[j]):
				warns.append("Bölüm %d: tahta bölüm %d ile birebir aynı" % [n, j + 1])
	return warns


static func board_key(l: LevelData) -> String:
	var b := l.blocked_cells.duplicate()
	b.sort()
	var p := l.points_of_interest.duplicate()
	p.sort()
	var r := l.river_cells.duplicate()
	r.sort()
	var du := l.dune_cells.duplicate()
	du.sort()
	return "%dx%d|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [l.grid_width, l.grid_height, l.start_cell, l.goal_cell, b, p, r, l.tile_pool, du, l.oasis_cells, l.fixed_tiles]


## Plan §7 zorluk bileşenleri (her biri 0-2): rota, hamle, tahta, hedef, mekanik (parça havuzu darlığı).
static func difficulty_components(d: Dictionary) -> Dictionary:
	var w := int(d.get("grid_width", 5))
	var h := int(d.get("grid_height", 5))
	var min_moves := int(d.get("minimum_solution_moves", 0))
	var slack := int(d.get("move_slack", 4))
	# Nehir kareleri yalnız köprüye açık olduğundan tahtayı yarım kapalı kare kadar daraltır.
	var density: float = (float(d.get("blocked_cells", []).size()) + 0.5 * float(d.get("river_cells", []).size())
			+ 0.3 * float(d.get("dune_cells", []).size())) / float(w * h)
	var pois: int = d.get("points_of_interest", []).size()
	var pool := 0
	for k in d.get("tile_pool", {}):
		pool += int(d["tile_pool"][k])
	var spare := pool - min_moves
	return {
		"route": 0 if min_moves <= 6 else (1 if min_moves <= 10 else 2),
		"moves": 0 if slack >= 5 else (1 if slack >= 3 else 2),
		"board": 0 if density < 0.1 else (1 if density < 0.2 else 2),
		"goals": mini(pois, 2),
		"mechanic": 0 if spare >= 3 else (1 if spare >= 1 else 2),
	}


static func difficulty_score(d: Dictionary) -> int:
	var total := 0
	var comps := difficulty_components(d)
	for k in comps:
		total += int(comps[k])
	return clampi(total, 1, 10)


## Pişirilmiş bölümde en kısa rotadan farklı ikinci bir geçerli rota var mı?
## Yöntem: çözümdeki her kareyi sırayla kapatıp hamle limiti içinde yeniden çöz.
static func has_alternative(d: Dictionary) -> bool:
	for p in d.get("solution", []):
		var alt := d.duplicate(true)
		alt["blocked_cells"].append(p["cell"])
		var l := LevelData.from_dict(alt)
		var res := RouteSolver.solve(l, int(d.get("move_limit", 40)))
		if res["solvable"]:
			return true
	return false
