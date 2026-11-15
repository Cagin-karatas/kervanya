class_name DailyQuests
extends RefCounted
## Günlük görevler (plan §4.4): her gün herkese aynı 3 görev (tarihten seed), ilerleme ve ödül.
## Saf mantık; durum kayıttaki "daily_task_state" sözlüğünde tutulur:
## {"day": "YYYY-MM-DD", "quests": [{"type", "target", "progress", "reward", "claimed"}]}

const PER_DAY := 3
const TYPES := {
	"win": {"targets": [3, 4, 5], "reward": 20},
	"stars3": {"targets": [2, 3], "reward": 25},
	"journey_coins": {"targets": [5, 8, 12], "reward": 20},
	"earn_gold": {"targets": [60, 100, 150], "reward": 25},
	"no_undo": {"targets": [1, 2], "reward": 15},
}
const ORDER := ["win", "stars3", "journey_coins", "earn_gold", "no_undo"]


static func generate(day: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kervanya-quests-" + day)
	var pool: Array = ORDER.duplicate()
	var out: Array = []
	for i in range(PER_DAY):
		var t: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var info: Dictionary = TYPES[t]
		var targets: Array = info["targets"]
		var target: int = targets[rng.randi_range(0, targets.size() - 1)]
		out.append({"type": t, "target": target, "progress": 0, "reward": int(info["reward"]), "claimed": false})
	return out


## Gün değiştiyse görevleri yeniler. true dönerse yeni gün başlamıştır.
static func ensure_day(state: Dictionary, day: String) -> bool:
	if state.get("day", "") == day and typeof(state.get("quests")) == TYPE_ARRAY:
		return false
	state["day"] = day
	state["quests"] = generate(day)
	return true


## İlerleme ekler; bu olayla yeni tamamlanan görevlerin indekslerini döner.
static func progress(state: Dictionary, type: String, amount: int) -> Array:
	var done: Array = []
	if amount <= 0:
		return done
	var quests: Array = state.get("quests", [])
	for i in range(quests.size()):
		var q: Dictionary = quests[i]
		if q["type"] != type or int(q["progress"]) >= int(q["target"]):
			continue
		q["progress"] = mini(int(q["progress"]) + amount, int(q["target"]))
		if int(q["progress"]) >= int(q["target"]):
			done.append(i)
	return done


static func is_complete(q: Dictionary) -> bool:
	return int(q["progress"]) >= int(q["target"])


## Ödülü alınabilir görev sayısı (menüdeki "!" işareti için).
static func claimable(state: Dictionary) -> int:
	var n := 0
	for q in state.get("quests", []):
		if is_complete(q) and not bool(q["claimed"]):
			n += 1
	return n


## Ödülü işaretler ve altın miktarını döner (alınamıyorsa 0).
static func claim(state: Dictionary, i: int) -> int:
	var quests: Array = state.get("quests", [])
	if i < 0 or i >= quests.size():
		return 0
	var q: Dictionary = quests[i]
	if not is_complete(q) or bool(q["claimed"]):
		return 0
	q["claimed"] = true
	return int(q["reward"])
