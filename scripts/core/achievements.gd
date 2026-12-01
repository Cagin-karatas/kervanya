class_name Achievements
extends RefCounted
## Başarımlar: kayıttaki istatistiklere ("stats") bakan hedefler. Tamamlanan başarımın altın
## ödülü başarımlar ekranından alınır. Durum: data["achievements"] = {id: "done" | "claimed"}

## {id, stat, target, reward}. Ad ve açıklama çevirileri: ACH_<ID> / ACH_<ID>_DESC.
const LIST := [
	{"id": "first_route", "stat": "levels_won", "target": 1, "reward": 10},
	{"id": "levels_10", "stat": "levels_won", "target": 10, "reward": 30},
	{"id": "levels_30", "stat": "levels_won", "target": 30, "reward": 60},
	{"id": "levels_60", "stat": "levels_won", "target": 60, "reward": 120},
	{"id": "stars_10", "stat": "stars3", "target": 10, "reward": 30},
	{"id": "stars_40", "stat": "stars3", "target": 40, "reward": 80},
	{"id": "bridges_20", "stat": "bridges", "target": 20, "reward": 40},
	{"id": "junctions_20", "stat": "junctions", "target": 20, "reward": 40},
	{"id": "oases_10", "stat": "oases", "target": 10, "reward": 40},
	{"id": "no_undo_10", "stat": "no_undo_wins", "target": 10, "reward": 40},
	{"id": "journeys_perfect_5", "stat": "perfect_journeys", "target": 5, "reward": 40},
	{"id": "coins_100", "stat": "journey_coins", "target": 100, "reward": 50},
	{"id": "caravan_5", "stat": "camels_max", "target": 5, "reward": 40},
	{"id": "streak_3", "stat": "daily_streak_max", "target": 3, "reward": 40},
	{"id": "streak_7", "stat": "daily_streak_max", "target": 7, "reward": 100},
	{"id": "builder_5", "stat": "upgrades", "target": 5, "reward": 50},
	{"id": "collector_set", "stat": "sets_complete", "target": 1, "reward": 60},
	{"id": "trader_sales", "stat": "trade_sales", "target": 20, "reward": 50},
	{"id": "contracts_10", "stat": "contracts", "target": 10, "reward": 40},
	{"id": "contracts_50", "stat": "contracts", "target": 50, "reward": 120},
	{"id": "trader_profit", "stat": "trade_profit", "target": 300, "reward": 100},
]


static func progress(stats: Dictionary, a: Dictionary) -> int:
	return mini(int(stats.get(a["stat"], 0)), int(a["target"]))


## İstatistiklere göre yeni tamamlananları "done" yapar ve kimliklerini döner.
static func check(stats: Dictionary, state: Dictionary) -> Array:
	var out: Array = []
	for a in LIST:
		if state.has(a["id"]):
			continue
		if int(stats.get(a["stat"], 0)) >= int(a["target"]):
			state[a["id"]] = "done"
			out.append(a["id"])
	return out


static func find(id: String) -> Dictionary:
	for a in LIST:
		if a["id"] == id:
			return a
	return {}


## Ödülü işaretler ve altın miktarını döner (alınamıyorsa 0).
static func claim(state: Dictionary, id: String) -> int:
	if state.get(id, "") != "done":
		return 0
	state[id] = "claimed"
	return int(find(id).get("reward", 0))


static func claimable(state: Dictionary) -> int:
	var n := 0
	for id in state:
		if state[id] == "done":
			n += 1
	return n
