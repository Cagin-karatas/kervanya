class_name Contracts
extends RefCounted
## Bölüm sözleşmeleri: her bölümde (4. bölümden itibaren) isteğe bağlı iki ek hedef.
## Hedefler bölümün kendi çözümünden türetilir, bu yüzden her biri yapılabilir.
## İlk kez tamamlanan her sözleşme 1 kervan mührü + altın verir. Kayıt: data["contracts"][bölüm no] = [id, ...]
##
## Türler (param):
##   corners  - en fazla N köşe parçası kullan (N = çözümdeki köşe sayısı)
##   spare    - tepside en az N parça bırak (N = havuz − çözüm)
##   oasis    - vahaya uğra (yalnız vahalı bölümde)
##   rotate   - en fazla N döndürme yap (N = çözümü sırayla oynayınca gereken döndürme)
##   no_undo  - geri almadan bitir
##   fast     - N saniyede bitir (N = 15 + 6 × çözüm uzunluğu)

const FIRST_LEVEL := 4
const SEAL_GOLD := 5

const TIER_A := ["corners", "spare", "oasis", "rotate"]
const TIER_B := ["no_undo", "fast"]


## Bölümün sözleşmeleri: [{id, param}] (en çok 2). index: 0 tabanlı bölüm sırası.
static func for_level(level: LevelData, index: int) -> Array:
	if index + 1 < FIRST_LEVEL or level == null or level.solution.is_empty():
		return []
	var a: Array = []
	for id in TIER_A:
		var c := _make(id, level)
		if not c.is_empty():
			a.append(c)
	var out: Array = []
	var h := absi(hash(level.level_id))
	if not a.is_empty():
		out.append(a[h % a.size()])
	var b_id: String = TIER_B[(h / 7) % TIER_B.size()]
	out.append(_make(b_id, level))
	return out


static func _make(id: String, level: LevelData) -> Dictionary:
	var sol := level.solution
	match id:
		"corners":
			var n := 0
			for s in sol:
				if int(s["type"]) == TileDefs.Type.CORNER:
					n += 1
			return {"id": id, "param": n} if n >= 1 else {}
		"spare":
			var pool := 0
			for t in level.tile_pool:
				pool += int(level.tile_pool[t])
			var spare := pool - sol.size()
			return {"id": id, "param": spare} if spare >= 1 else {}
		"oasis":
			return {"id": id, "param": 0} if not level.oasis_cells.is_empty() else {}
		"rotate":
			return {"id": id, "param": solution_rotations(level)}
		"no_undo":
			return {"id": id, "param": 0}
		"fast":
			return {"id": id, "param": 15 + 6 * sol.size()}
	return {}


## Çözümü sırayla oynayınca otomatik yönlendirmeden sonra gereken döndürme sayısı.
static func solution_rotations(level: LevelData) -> int:
	var m := BoardModel.new(level, 999)
	var n := 0
	for p in level.solution:
		m.place_from_tray(p["type"], p["cell"])
		var guard := 0
		while m.cell_mask(p["cell"]) != TileDefs.mask_of(p["type"], p["rot"]) and guard < 4:
			m.rotate_tile(p["cell"])
			n += 1
			guard += 1
	return n


## Oyun durumu: {undos, corners, spare, oasis, rotations, seconds}
static func stats_of(model: BoardModel, seconds: float) -> Dictionary:
	var spare := 0
	for t in model.tray:
		spare += int(model.tray[t])
	return {
		"undos": model.undo_count,
		"corners": model.placed_count(TileDefs.Type.CORNER),
		"spare": spare,
		"oasis": model.oasis_bonus() > 0,
		"rotations": model.rotate_count,
		"seconds": seconds,
	}


## Sözleşme bu durumda sağlanıyor mu? (Bölüm bittiğinde bakılır; oyun sırasında gidişatı gösterir.)
static func met(c: Dictionary, st: Dictionary) -> bool:
	var p := int(c.get("param", 0))
	match str(c["id"]):
		"corners":
			return int(st.get("corners", 0)) <= p
		"spare":
			return int(st.get("spare", 0)) >= p
		"oasis":
			return bool(st.get("oasis", false))
		"rotate":
			return int(st.get("rotations", 0)) <= p
		"no_undo":
			return int(st.get("undos", 0)) == 0
		"fast":
			return float(st.get("seconds", 0.0)) <= float(p)
	return false


## Oyun sırasında gösterilecek kısa ilerleme: "2/3", "45 sn" gibi ("" ise yok).
static func progress_text(c: Dictionary, st: Dictionary) -> String:
	var p := int(c.get("param", 0))
	if p == 0 and str(c["id"]) in ["corners", "rotate"]:
		return ""   # "hiç döndürme" gibi hedeflerde ✓/✗ gösterilir
	match str(c["id"]):
		"corners":
			return "%d/%d" % [int(st.get("corners", 0)), p]
		"spare":
			return "%d/%d" % [int(st.get("spare", 0)), p]
		"rotate":
			return "%d/%d" % [int(st.get("rotations", 0)), p]
		"fast":
			return "%d" % maxi(0, p - int(st.get("seconds", 0.0)))
	return ""


static func text_key(c: Dictionary) -> String:
	if str(c["id"]) == "rotate" and int(c.get("param", 0)) == 0:
		return "CT_ROTATE_NONE"
	return "CT_" + str(c["id"]).to_upper()


## Kayıtta tamamlanmış sözleşmeler (bölüm no: 1 tabanlı).
static func done_ids(save: Dictionary, level_number: int) -> Array:
	if typeof(save.get("contracts")) != TYPE_DICTIONARY:
		save["contracts"] = {}
	return save["contracts"].get(str(level_number), [])


## Kazanılan bölümde sağlanan ve daha önce alınmamış sözleşmeleri kaydeder; yeni kimlikleri döndürür.
static func award(save: Dictionary, level_number: int, list: Array, st: Dictionary) -> Array:
	var have: Array = done_ids(save, level_number).duplicate()
	var fresh: Array = []
	for c in list:
		if met(c, st) and not (c["id"] in have):
			have.append(c["id"])
			fresh.append(c["id"])
	if not fresh.is_empty():
		save["contracts"][str(level_number)] = have
		var cur: Dictionary = save["currencies"]
		cur["caravan_seal"] = int(cur.get("caravan_seal", 0)) + fresh.size()
		cur["gold"] = int(cur.get("gold", 0)) + SEAL_GOLD * fresh.size()
	return fresh
