class_name TradeModel
extends RefCounted
## İpek Yolu ticareti (saf mantık, birim testli).
## Kervan bir bölgededir (son oynanan bölümün bölgesi). O bölgenin pazarında mal alınır/satılır:
## bölgenin ürettiği mal ucuz, talep ettiği mallar pahalıdır; fiyatlar her gün dalgalanır.
## Yük: save["cargo"] = {mal: {"qty": int, "cost": int}}  (cost: elde tutulan malların toplam alış bedeli)
## Kapasite Ahır seviyesine bağlıdır. Pazar binası kurulmadan ticaret yapılamaz;
## Pazar 2: diğer bölgelerin fiyatları görünür; Pazar 3: satışta daha az kesinti.

const PATH := "res://data/trade.json"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cfg = d if d is Dictionary else {}
	return _cfg


static func goods() -> Array:
	return cfg().get("goods", [])


static func good(id: String) -> Dictionary:
	for g in goods():
		if g["id"] == id:
			return g
	return {}


static func demands(region: int) -> Array:
	var dm: Array = cfg().get("demand", [])
	return dm[region] if region >= 0 and region < dm.size() else []


## Bu malı hangi bölgeler talep ediyor (bölge sıraları).
static func demanded_in(id: String) -> Array:
	var out: Array = []
	var dm: Array = cfg().get("demand", [])
	for r in range(dm.size()):
		if id in dm[r]:
			out.append(r)
	return out


## Bölgenin bu mala bakışı: "produce" (üretir, ucuz), "demand" (talep, pahalı), "" (normal).
static func role(id: String, region: int) -> String:
	if int(good(id).get("region", -1)) == region:
		return "produce"
	if id in demands(region):
		return "demand"
	return ""


## Günlük dalga: aynı gün, bölge ve mal için her cihazda aynı (−wave..+wave).
static func wave(id: String, region: int, day: String) -> float:
	var h := hash("%s|%d|%s" % [day, region, id])
	var u := float(absi(h) % 10007) / 10006.0
	return (u * 2.0 - 1.0) * float(cfg().get("wave", 0.2))


## Pazarın bu malı sattığı fiyat (oyuncunun alış fiyatı).
static func buy_price(id: String, region: int, day: String) -> int:
	var g := good(id)
	if g.is_empty():
		return 0
	var mult := 1.0
	match role(id, region):
		"produce":
			mult = float(cfg().get("produce_mult", 0.7))
		"demand":
			mult = float(cfg().get("demand_mult", 1.4))
	return maxi(1, int(round(float(g["base"]) * mult * (1.0 + wave(id, region, day)))))


## Pazarın bu malı aldığı fiyat (oyuncunun satış fiyatı): alış fiyatından kesinti düşülür.
static func sell_price(id: String, region: int, day: String, pazar_level: int) -> int:
	var spread: Array = cfg().get("sell_spread", [0.85])
	var s := float(spread[clampi(pazar_level, 0, spread.size() - 1)])
	return maxi(1, int(floor(buy_price(id, region, day) * s)))


## Pazar bu malı satıyor mu? Talep edilen mal burada satılmaz (yalnız alınır).
static func sold_here(id: String, region: int) -> bool:
	return role(id, region) != "demand"


## Oyuncunun ulaştığı bölgelerin malları açık (üretim bölgesi açılmış olmalı).
static func unlocked(id: String, max_region: int) -> bool:
	return int(good(id).get("region", 99)) <= max_region


static func capacity(save: Dictionary) -> int:
	var caps: Array = cfg().get("capacity", [6])
	return int(caps[clampi(TownModel.level_of(save, "ahir"), 0, caps.size() - 1)])


static func cargo(save: Dictionary) -> Dictionary:
	if typeof(save.get("cargo")) != TYPE_DICTIONARY:
		save["cargo"] = {}
	return save["cargo"]


static func qty(save: Dictionary, id: String) -> int:
	return int(cargo(save).get(id, {}).get("qty", 0))


static func load_total(save: Dictionary) -> int:
	var n := 0
	for k in cargo(save):
		n += int(cargo(save)[k].get("qty", 0))
	return n


static func free_space(save: Dictionary) -> int:
	return maxi(0, capacity(save) - load_total(save))


## Ortalama alış bedeli (kâr hesabı için).
static func avg_cost(save: Dictionary, id: String) -> float:
	var e: Dictionary = cargo(save).get(id, {})
	var q := int(e.get("qty", 0))
	return float(e.get("cost", 0)) / q if q > 0 else 0.0


## Ticaret yapılabilir mi? "" ya da nedeni: no_market, locked, not_sold, no_space, no_gold, no_stock
static func buy_block(save: Dictionary, id: String, region: int, day: String, max_region: int, n := 1) -> String:
	if TownModel.level_of(save, "pazar") <= 0:
		return "no_market"
	if not unlocked(id, max_region):
		return "locked"
	if not sold_here(id, region):
		return "not_sold"
	if free_space(save) < n:
		return "no_space"
	if int(save["currencies"].get("gold", 0)) < buy_price(id, region, day) * n:
		return "no_gold"
	return ""


static func buy(save: Dictionary, id: String, region: int, day: String, max_region: int, n := 1) -> bool:
	if n <= 0 or buy_block(save, id, region, day, max_region, n) != "":
		return false
	var cost := buy_price(id, region, day) * n
	save["currencies"]["gold"] = int(save["currencies"]["gold"]) - cost
	var e: Dictionary = cargo(save).get(id, {"qty": 0, "cost": 0})
	e["qty"] = int(e["qty"]) + n
	e["cost"] = int(e["cost"]) + cost
	cargo(save)[id] = e
	return true


## Satar; {ok, revenue, profit} döner.
static func sell(save: Dictionary, id: String, region: int, day: String, n := 1) -> Dictionary:
	if TownModel.level_of(save, "pazar") <= 0 or n <= 0 or qty(save, id) < n:
		return {"ok": false, "revenue": 0, "profit": 0}
	var price := sell_price(id, region, day, TownModel.level_of(save, "pazar"))
	var revenue := price * n
	var e: Dictionary = cargo(save)[id]
	var basis := int(round(avg_cost(save, id) * n))
	e["qty"] = int(e["qty"]) - n
	e["cost"] = maxi(0, int(e["cost"]) - basis)
	if int(e["qty"]) <= 0:
		cargo(save).erase(id)
	save["currencies"]["gold"] = int(save["currencies"].get("gold", 0)) + revenue
	return {"ok": true, "revenue": revenue, "profit": revenue - basis}


## Yolculukta bulunan yük (bedava): yer varsa bölgenin malından 1 birim. Eklenen mal kimliği ya da "".
static func add_found(save: Dictionary, region: int, max_region: int) -> String:
	for g in goods():
		if int(g["region"]) == region and unlocked(g["id"], max_region) and free_space(save) > 0:
			var e: Dictionary = cargo(save).get(g["id"], {"qty": 0, "cost": 0})
			e["qty"] = int(e["qty"]) + 1
			cargo(save)[g["id"]] = e
			return g["id"]
	return ""


## Yolculukta çarpma: yükten 1 birim düşer (rastgele mal). Düşen mal kimliği ya da "".
static func lose_one(save: Dictionary, rng: RandomNumberGenerator) -> String:
	var ids: Array = []
	for k in cargo(save):
		if int(cargo(save)[k].get("qty", 0)) > 0:
			ids.append(k)
	if ids.is_empty():
		return ""
	ids.sort()
	var id: String = ids[rng.randi_range(0, ids.size() - 1)]
	var e: Dictionary = cargo(save)[id]
	var basis := int(round(avg_cost(save, id)))
	e["qty"] = int(e["qty"]) - 1
	e["cost"] = maxi(0, int(e["cost"]) - basis)
	if int(e["qty"]) <= 0:
		cargo(save).erase(id)
	return id


## Bir malın en iyi satılacağı bilinen bölge (talep edenlerin ilki, açık olanlardan). -1 yoksa.
static func best_market(id: String, max_region: int) -> int:
	for r in demanded_in(id):
		if r <= max_region:
			return r
	return -1
