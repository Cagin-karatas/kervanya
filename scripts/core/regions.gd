class_name Regions
extends RefCounted
## İpek Yolu bölgeleri: bölüm aralıkları, adları ve görselleri (bölüm numaraları 1'den başlar).

const LIST := [
	{"key": "REGION_STONE", "from": 1, "to": 20, "art": "hubs/village.png"},
	{"key": "REGION_RIVER", "from": 21, "to": 30, "art": "tiles/bridge.png"},
	{"key": "REGION_SAND", "from": 31, "to": 40, "art": "journey/obstacle_sandstorm.png"},
	{"key": "REGION_OASIS", "from": 41, "to": 50, "art": "town/kuyu_3.png"},
	{"key": "REGION_BAZAAR", "from": 51, "to": 60, "art": "hubs/market.png"},
	{"key": "REGION_OLDROAD", "from": 61, "to": 80, "art": "tiles/rock_obj.png"},
]


## Var olan bölüm sayısına göre görünen bölgeler (son bölge eksikse kısaltılır).
static func visible(level_count: int) -> Array:
	var out: Array = []
	for r in LIST:
		if r["from"] > level_count:
			break
		var c: Dictionary = r.duplicate()
		c["to"] = mini(int(r["to"]), level_count)
		out.append(c)
	return out


## 0 tabanlı bölüm indeksinin bölge sırası (Regions.LIST içinde).
static func index_of(i: int) -> int:
	for k in range(LIST.size()):
		if i + 1 >= int(LIST[k]["from"]) and i + 1 <= int(LIST[k]["to"]):
			return k
	return LIST.size() - 1


## 0 tabanlı bölüm indeksinin bölgesi.
static func of_index(i: int) -> Dictionary:
	for r in LIST:
		if i + 1 >= int(r["from"]) and i + 1 <= int(r["to"]):
			return r
	return LIST[LIST.size() - 1]
