class_name DailyPuzzle
extends RefCounted
## Günün bulmacası: aynı gün herkese aynı bölüm (tarihten seed). Haftanın gününe göre zorluk:
## Pazartesi kolay → Pazar en zor. Seri: her gün çözen oyuncunun sayacı artar, bir gün kaçarsa 1'e döner.
## Durum kayıtta "daily_puzzle": {"day", "level", "done", "stars", "streak", "last_done"}

const UNLOCK_AFTER := 10        # bu kadar bölüm bitince açılır
const BASE_REWARD := 30
const STREAK_BONUS := 5
const STREAK_CAP := 7

## Haftanın günü (0 = Pazar) -> üretim ayarları
const WEEK := {
	1: {"blocked": 0.10, "pois": 0, "move_slack": 5},
	2: {"blocked": 0.14, "pois": 1, "move_slack": 4},
	3: {"blocked": 0.12, "pois": 1, "move_slack": 4, "junction": true},
	4: {"blocked": 0.12, "pois": 1, "move_slack": 3, "dunes": 0.2},
	5: {"blocked": 0.15, "pois": 1, "move_slack": 3, "river": true},
	6: {"blocked": 0.12, "pois": 2, "move_slack": 3, "junction": true, "oases": 1, "dunes": 0.2},
	0: {"blocked": 0.16, "pois": 2, "move_slack": 2, "junction": true, "dunes": 0.25},
}


static func weekday(day: String) -> int:
	var parts := day.split("-")
	if parts.size() != 3:
		return 1
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
			"hour": 12, "minute": 0, "second": 0})
	return int(Time.get_datetime_dict_from_unix_time(unix)["weekday"])


static func yesterday(day: String) -> String:
	var parts := day.split("-")
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
			"hour": 12, "minute": 0, "second": 0})
	return AdPolicy.day_key(unix - 86400)


## Günün bölüm sözlüğü (pişirilmiş). Aynı gün her cihazda aynı sonucu verir.
static func generate(day: String) -> Dictionary:
	var opts: Dictionary = WEEK[weekday(day)].duplicate()
	opts["spare_straight"] = 1
	opts["spare_corner"] = 1
	var base := hash("kervanya-daily-" + day) & 0x3fffffff
	for k in range(30):
		var r := LevelBaker.generate(base + k * 7919, 6, 7, opts)
		if r["ok"] and int(r["data"]["minimum_solution_moves"]) >= 5:
			var d: Dictionary = r["data"]
			d["level_id"] = "daily_" + day.replace("-", "")
			d["template_id"] = "daily"
			d["rhythm"] = "Günün bulmacası"
			d["tutorial_key"] = ""
			d["difficulty_score"] = LevelBaker.difficulty_score(d)
			return d
	return {}


## Bugünün durumunu hazırlar (gerekirse bölümü üretir). true dönerse yeni gün.
static func ensure_day(state: Dictionary, day: String) -> bool:
	if state.get("day", "") == day and typeof(state.get("level")) == TYPE_DICTIONARY and not state["level"].is_empty():
		return false
	state["day"] = day
	state["level"] = generate(day)
	state["done"] = false
	state["stars"] = 0
	# Dün çözülmediyse seri bozulur (bugün çözünce 1'den başlar).
	if state.get("last_done", "") != yesterday(day) and state.get("last_done", "") != day:
		state["streak"] = 0
	return true


## Çözüldüğünde: ödülü döner (ilk çözümde), seriyi ve yıldızı günceller.
static func record_win(state: Dictionary, day: String, stars: int) -> int:
	state["stars"] = maxi(int(state.get("stars", 0)), stars)
	if bool(state.get("done", false)):
		return 0
	state["done"] = true
	var streak := int(state.get("streak", 0))
	streak = streak + 1 if state.get("last_done", "") == yesterday(day) else 1
	state["streak"] = streak
	state["last_done"] = day
	return BASE_REWARD + STREAK_BONUS * mini(streak, STREAK_CAP)
