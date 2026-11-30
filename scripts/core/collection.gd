class_name Collection
extends RefCounted
## Ticaret malı koleksiyonu: yolculukta toplanan her nadir mal, bölgesinin setinden bir parça olur.
## 4 set x 3 parça. Bir set tamamlanınca bir kez bonus altın. Durum: data["inventory"] = {item_id: adet},
## data["sets_done"] = [set_id].

const SET_BONUS := 50
const SETS := [
	{"id": "anatolia", "items": ["kilim", "tile", "copper"], "color": Color("#c8653a")},
	{"id": "river", "items": ["silk", "tea", "porcelain"], "color": Color("#4a90d9")},
	{"id": "desert", "items": ["saffron", "salt", "amber"], "color": Color("#e0a93b")},
	{"id": "bazaar", "items": ["spice", "lapis", "silver"], "color": Color("#2fa39a")},
]


static func set_of(item: String) -> Dictionary:
	for s in SETS:
		if s["items"].has(item):
			return s
	return {}


## Bölge (Regions.LIST sırası) -> set: Taş Vadi anatolia, Nehir Boyu river, Kum Denizi ve Vaha Yolu desert,
## Büyük Çarşı bazaar.
const REGION_SET := [0, 1, 2, 2, 3, 1]


static func set_for_region(region_index: int) -> Dictionary:
	return SETS[REGION_SET[clampi(region_index, 0, REGION_SET.size() - 1)]]


## Hangi parçanın düşeceği: önce setteki eksik parçalar, hepsi varsa rastgele biri.
static func pick(rng: RandomNumberGenerator, inventory: Dictionary, region_index: int) -> String:
	var s := set_for_region(region_index)
	var missing: Array = []
	for it in s["items"]:
		if int(inventory.get(it, 0)) == 0:
			missing.append(it)
	var pool: Array = missing if not missing.is_empty() else s["items"]
	return pool[rng.randi_range(0, pool.size() - 1)]


## Parçayı ekler; bu ekleme bir seti tamamladıysa set kimliğini döner (yoksa "").
static func add(inventory: Dictionary, sets_done: Array, item: String) -> String:
	inventory[item] = int(inventory.get(item, 0)) + 1
	var s := set_of(item)
	if s.is_empty() or sets_done.has(s["id"]):
		return ""
	for it in s["items"]:
		if int(inventory.get(it, 0)) == 0:
			return ""
	sets_done.append(s["id"])
	return s["id"]
