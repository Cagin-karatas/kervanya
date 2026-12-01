extends Node
## Oyunun oturum durumu: bölüm kataloğu, kayıt verisi, seçili bölüm ve son sonuç.

const LEVEL_PATH := "res://levels/level_%03d.json"

var levels: Array[LevelData] = []
var data: Dictionary = {}
var current_level_index: int = 0
var last_result: Dictionary = {}
## Bölüm editöründen "Dene" ile açılan geçici bölüm; doluysa bulmaca ekranı bunu oynar.
var test_level: LevelData = null
## Bölüm editörünün üzerinde çalıştığı taslak (Dene'den dönünce korunur).
var editor_draft: Dictionary = {}
var _fail_counts: Dictionary = {}


func _ready() -> void:
	_apply_theme()
	load_levels()
	data = SaveManager.load_data()
	SaveManager.save_data(data)
	apply_language()


func apply_language() -> void:
	var code := str(data.get("settings", {}).get("language", ""))
	TranslationServer.set_locale(code if not code.is_empty() else OS.get_locale_language())


func set_setting(key: String, value) -> void:
	data["settings"][key] = value
	SaveManager.save_data(data)
	if key == "language":
		apply_language()
	AudioManager.apply_settings()
	if key != "player_name":   # serbest metin analitiğe gitmez
		AnalyticsService.track("settings_changed", {"setting": key, "value": (str(value) if str(value) != "" else "system") if value is String else value})


func load_levels() -> void:
	levels.clear()
	var i := 1
	while FileAccess.file_exists(LEVEL_PATH % i):
		var l := LevelData.load_file(LEVEL_PATH % i)
		if l == null or not l.validate().is_empty():
			push_error("Geçersiz bölüm atlandı: %d" % i)
		else:
			levels.append(l)
		i += 1


func level_count() -> int:
	return levels.size()


func is_unlocked(index: int) -> bool:
	return index <= int(data.get("last_completed_level", 0))


func stars_for_level(index: int) -> int:
	return int(data.get("level_stars", {}).get(str(index + 1), 0))


func fail_count(index: int) -> int:
	return int(_fail_counts.get(index, 0))


## Bölüm ödülü (plan §8): ilk tamamlanma 10 + 2×zorluk, tekrar 3; ilk kez 3 yıldız +5.
static func puzzle_gold(l: LevelData, first_completion: bool, stars: int, previous_stars: int) -> int:
	var gold := (10 + 2 * l.difficulty_score) if first_completion else 3
	if stars == 3 and previous_stars < 3:
		gold += 5
	return gold


func privacy_decided() -> bool:
	var p = data.get("privacy_choices", {})
	return typeof(p) == TYPE_DICTIONARY and p.has("analytics")


## Analitik kaydı yalnız oyuncu izin verdiyse tutulur. Seçim yapılmadan önce de tutulmaz.
func analytics_allowed() -> bool:
	var p = data.get("privacy_choices", {})
	return typeof(p) == TYPE_DICTIONARY and bool(p.get("analytics", false))


func set_privacy(analytics: bool, version: int) -> void:
	var was := analytics_allowed()
	data["privacy_choices"] = {"analytics": analytics, "version": version,
			"time": int(Time.get_unix_time_from_system())}
	SaveManager.save_data(data)
	if analytics or was:
		# İzin kapatılırken son olay olarak kaydedilir; sonrası tutulmaz.
		data["privacy_choices"]["analytics"] = true
		AnalyticsService.track("privacy_choice", {"analytics": analytics})
		data["privacy_choices"]["analytics"] = analytics
	if not analytics:
		AnalyticsService.clear()


## Oyunun yazı tipi (Baloo 2, Türkçe karakterli). Eksik simgeler (★) için Godot'un varsayılanı yedek.
func _apply_theme() -> void:
	var path := "res://assets/fonts/Baloo2-SemiBold.ttf"
	if not ResourceLoader.exists(path):
		return
	var f: FontFile = load(path)
	f.fallbacks = [ThemeDB.fallback_font]
	var th := Theme.new()
	th.default_font = f
	th.default_font_size = 40
	get_tree().root.theme = th


# ---------------------------------------------------------------- istatistik, başarım, koleksiyon

func stats() -> Dictionary:
	if typeof(data.get("stats")) != TYPE_DICTIONARY:
		data["stats"] = {}
	return data["stats"]


func achievements_state() -> Dictionary:
	if typeof(data.get("achievements")) != TYPE_DICTIONARY:
		data["achievements"] = {}
	return data["achievements"]


func stat_add(name: String, n: int = 1) -> void:
	if n != 0:
		stats()[name] = int(stats().get(name, 0)) + n


func stat_max(name: String, v: int) -> void:
	stats()[name] = maxi(int(stats().get(name, 0)), v)


## Bölüm yıldızlarından türeyen istatistikler ve yeni başarımlar. Yeni açılanları döner.
func check_achievements() -> Array:
	var ls: Dictionary = data.get("level_stars", {})
	var three := 0
	var won := 0
	for k in ls:
		if int(ls[k]) > 0:
			won += 1
		if int(ls[k]) == 3:
			three += 1
	stats()["levels_won"] = won
	stats()["stars3"] = three
	var fresh := Achievements.check(stats(), achievements_state())
	for id in fresh:
		AnalyticsService.track("achievement_unlock", {"achievement": id})
	return fresh


func claim_achievement(id: String) -> int:
	var gold := Achievements.claim(achievements_state(), id)
	if gold > 0:
		_add_currency("gold", gold)
		SaveManager.save_data(data)
	return gold


func inventory() -> Dictionary:
	if typeof(data.get("inventory")) != TYPE_DICTIONARY:
		data["inventory"] = {}
	return data["inventory"]


func sets_done() -> Array:
	if typeof(data.get("sets_done")) != TYPE_ARRAY:
		data["sets_done"] = []
	return data["sets_done"]


## Yolculukta toplanan nadir malları koleksiyona çevirir. [{item, set_complete}] döner.
func _collect_items(count: int, level_index: int) -> Array:
	var out: Array = []
	if count <= 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d-%d-%d" % [level_index, int(stats().get("items_found", 0)), int(Time.get_unix_time_from_system())])
	var region := Regions.index_of(maxi(level_index, 0))
	for i in range(count):
		var item := Collection.pick(rng, inventory(), region)
		var done := Collection.add(inventory(), sets_done(), item)
		stat_add("items_found")
		if not done.is_empty():
			stat_add("sets_complete")
			_add_currency("gold", Collection.SET_BONUS)
		out.append({"item": item, "set_complete": done})
	return out


## Günün bulmacası: kilidi açık mı?
func daily_unlocked() -> bool:
	return int(data.get("last_completed_level", 0)) >= DailyPuzzle.UNLOCK_AFTER


func today() -> String:
	return AdPolicy.day_key(int(Time.get_unix_time_from_system()))


func daily_state() -> Dictionary:
	if typeof(data.get("daily_puzzle")) != TYPE_DICTIONARY:
		data["daily_puzzle"] = {}
	var st: Dictionary = data["daily_puzzle"]
	if DailyPuzzle.ensure_day(st, today()):
		SaveManager.save_data(data)
	return st


## Bulmaca ekranı bu bölümü açar (null değilse günün bulmacası kipindedir).
var daily_level: LevelData = null
## Arkadaşla yarış kipi: {code, level_index, entries} (boşsa normal oyun).
var race: Dictionary = {}


func start_daily() -> void:
	var st := daily_state()
	daily_level = LevelData.from_dict(st["level"])
	SceneRouter.goto_daily()


func record_daily_win(stars: int, moves: int) -> void:
	var st := daily_state()
	var gold := DailyPuzzle.record_win(st, today(), stars)
	_add_currency("gold", gold)
	stat_max("daily_streak_max", int(st.get("streak", 0)))
	var fresh := check_achievements()
	quest_event("win")
	if stars == 3:
		quest_event("stars3")
	quest_event("earn_gold", gold)
	SaveManager.save_data(data)
	last_result = {"level_index": -1, "daily": true, "won": true, "stars": stars, "moves_used": moves,
			"move_limit": daily_level.move_limit if daily_level != null else 0, "gold_puzzle": gold,
			"gold_bonus_pct": 0, "streak": int(st["streak"]), "achievements": fresh}


## Günlük görev durumu (bugünün görevleri garanti edilir).
func quests() -> Dictionary:
	if typeof(data.get("daily_task_state")) != TYPE_DICTIONARY:
		data["daily_task_state"] = {}
	var st: Dictionary = data["daily_task_state"]
	DailyQuests.ensure_day(st, AdPolicy.day_key(int(Time.get_unix_time_from_system())))
	return st


func quests_enabled() -> bool:
	return RemoteConfig.get_bool("daily_quests_enabled", true)


## Oyun olayını günlük görevlere işler; tamamlanan görevleri analitiğe yazar.
func quest_event(type: String, amount: int = 1) -> void:
	if not quests_enabled():
		return
	var st := quests()
	for i in DailyQuests.progress(st, type, amount):
		AnalyticsService.track("quest_complete", {"quest": type, "target": int(st["quests"][i]["target"])})


func claim_quest(i: int) -> int:
	var gold := DailyQuests.claim(quests(), i)
	if gold > 0:
		gold += int(round(gold * TownModel.quest_bonus_percent(data) / 100.0))
	if gold > 0:
		_add_currency("gold", gold)
		SaveManager.save_data(data)
		AnalyticsService.track("quest_claim", {"quest": str(quests()["quests"][i]["type"]), "gold": gold})
	return gold


func record_win(index: int, moves_used: int, undos: int = 0, info: Dictionary = {}) -> void:
	var l := levels[index]
	var stars := l.stars_for(moves_used)
	var key := str(index + 1)
	var level_stars: Dictionary = data["level_stars"]
	var previous := int(level_stars.get(key, 0))
	var base_gold := puzzle_gold(l, index + 1 > int(data["last_completed_level"]), stars, previous)
	var bonus_pct := TownModel.gold_bonus_percent(data)
	var gold := base_gold + int(round(base_gold * bonus_pct / 100.0))
	_add_currency("gold", gold)
	level_stars[key] = maxi(previous, stars)
	data["last_completed_level"] = maxi(int(data["last_completed_level"]), index + 1)
	# Kervan bu bölümün bölgesine varır (pazar fiyatları buna göre).
	var region := Regions.index_of(index)
	var arrived := region != caravan_region()
	data["caravan_region"] = region
	_fail_counts[index] = 0
	quest_event("win")
	if stars == 3:
		quest_event("stars3")
	if undos == 0:
		quest_event("no_undo")
		stat_add("no_undo_wins")
	quest_event("earn_gold", gold)
	stat_add("bridges", int(info.get("bridges", 0)))
	stat_add("junctions", int(info.get("junctions", 0)))
	stat_add("oases", int(info.get("oases", 0)))
	var fresh := check_achievements()
	SaveManager.save_data(data)
	last_result = {
		"level_index": index, "won": true, "stars": stars,
		"moves_used": moves_used, "move_limit": l.move_limit, "gold_puzzle": gold,
		"gold_bonus_pct": bonus_pct, "achievements": fresh,
		"arrived_region": region if arrived else -1,
	}


func record_journey(r: Dictionary) -> void:
	_add_currency("gold", int(r.get("gold", 0)))
	_add_currency("trade_goods", int(r.get("trade_goods", 0)))
	quest_event("journey_coins", int(r.get("bonuses", 0)))
	quest_event("earn_gold", int(r.get("gold", 0)))
	stat_add("journey_coins", int(r.get("bonuses", 0)))
	if bool(r.get("completed", false)) and int(r.get("hits", 1)) == 0:
		stat_add("perfect_journeys")
	stat_max("camels_max", int(r.get("camels", 0)))
	var items := _collect_items(int(r.get("rare", 0)), int(last_result.get("level_index", 0)))
	# Ticaret yükü: bulunan mal sandıkları yüke eklenir; her çarpmada yükten bir birim düşer.
	var found: Array = []
	var lost: Array = []
	if TownModel.level_of(data, "pazar") > 0:
		for i in range(int(r.get("rare", 0))):
			var g := TradeModel.add_found(data, caravan_region(), max_region())
			if g != "":
				found.append(g)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(Time.get_ticks_usec()))
		for i in range(int(r.get("hits", 0))):
			var g2 := TradeModel.lose_one(data, rng)
			if g2 != "":
				lost.append(g2)
	last_result["cargo_found"] = found
	last_result["cargo_lost"] = lost
	var fresh := check_achievements()
	SaveManager.save_data(data)
	last_result["journey"] = r
	last_result["items"] = items
	var all: Array = last_result.get("achievements", [])
	last_result["achievements"] = all + fresh


# ---------------------------------------------------------------- ilk kez ipuçları

## Testlerde ipucu pencereleri açılmaz.
var tips_off := false


## Bu ipucu daha önce gösterilmediyse true döner ve gösterildi olarak işaretler.
func tip_once(key: String) -> bool:
	if tips_off:
		return false
	if typeof(data.get("tips_seen")) != TYPE_DICTIONARY:
		data["tips_seen"] = {}
	if data["tips_seen"].has(key):
		return false
	data["tips_seen"][key] = true
	SaveManager.save_data(data)
	return true


# ---------------------------------------------------------------- üretim ve güçlendirmeler

func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


## Üretim sayaçlarını başlatır, ilk hediyeyi verir (menü ve kasaba açılışında çağrılır).
func tick_production() -> void:
	var changed := Production.grant_starter(data)
	for b in Production.PRODUCERS:
		var had: bool = typeof(data.get("production")) == TYPE_DICTIONARY and data["production"].has(b)
		Production.ensure_started(data, b, now_unix())
		changed = changed or (not had and typeof(data.get("production")) == TYPE_DICTIONARY and data["production"].has(b))
	if changed:
		SaveManager.save_data(data)


func collect_production(building: String) -> int:
	var n := Production.collect(data, building, now_unix())
	if n > 0:
		stat_add("collected", n)
		SaveManager.save_data(data)
	return n


func trade_seals_for(kind: String) -> bool:
	if not Production.trade_seals(data, kind):
		return false
	SaveManager.save_data(data)
	return true


func use_booster(kind: String) -> bool:
	if not Production.use(data, kind):
		return false
	stat_add("boosters_used")
	SaveManager.save_data(data)
	AnalyticsService.track("booster_used", {"kind": kind})
	return true


# ---------------------------------------------------------------- sözleşmeler

## Kazanılan bölümün sözleşmelerini değerlendirir; yeni mühürleri last_result["contracts"]'a yazar.
func record_contracts(index: int, st: Dictionary) -> Array:
	var list := Contracts.for_level(levels[index], index)
	var fresh := Contracts.award(data, index + 1, list, st)
	if not fresh.is_empty():
		stat_add("contracts", fresh.size())
		var ach := check_achievements()
		var all: Array = last_result.get("achievements", [])
		last_result["achievements"] = all + ach
		SaveManager.save_data(data)
	last_result["contracts"] = fresh
	return fresh


func seals() -> int:
	return int(data["currencies"].get("caravan_seal", 0))


# ---------------------------------------------------------------- ticaret

## Kervanın bulunduğu bölge (son kazanılan bölümün bölgesi).
func caravan_region() -> int:
	return clampi(int(data.get("caravan_region", 0)), 0, Regions.LIST.size() - 1)


## Oyuncunun ulaştığı en ileri bölge (sıradaki bölümün bölgesi).
func max_region() -> int:
	return Regions.index_of(mini(int(data.get("last_completed_level", 0)), level_count() - 1))


func buy_good(id: String, n := 1) -> bool:
	if not TradeModel.buy(data, id, caravan_region(), today(), max_region(), n):
		return false
	stat_add("trade_buys", n)
	SaveManager.save_data(data)
	AnalyticsService.track("trade_buy", {"good": id, "qty": n, "region": caravan_region()})
	return true


## Satar; kazanç (kâr) istatistiğe ve görev/başarımlara yansır. {ok, revenue, profit}
func sell_good(id: String, n := 1) -> Dictionary:
	var r := TradeModel.sell(data, id, caravan_region(), today(), n)
	if not r["ok"]:
		return r
	stat_add("trade_sales", n)
	if int(r["profit"]) > 0:
		stat_add("trade_profit", int(r["profit"]))
	quest_event("earn_gold", int(r["revenue"]))
	check_achievements()
	SaveManager.save_data(data)
	AnalyticsService.track("trade_sell", {"good": id, "qty": n, "region": caravan_region(), "profit": int(r["profit"])})
	return r


func upgrade_building(id: String) -> bool:
	var from := TownModel.level_of(data, id)
	if not TownModel.upgrade(data, id):
		return false
	Production.ensure_started(data, id, now_unix())
	stat_add("upgrades")
	check_achievements()
	SaveManager.save_data(data)
	AnalyticsService.track("building_upgrade", {"building": id, "level": from + 1,
			"town_level": TownModel.town_level(data)})
	return true


## Altın harcar (yetmezse false, hiçbir şey değişmez).
func spend_gold(amount: int) -> bool:
	var c: Dictionary = data["currencies"]
	if int(c.get("gold", 0)) < amount:
		return false
	c["gold"] = int(c["gold"]) - amount
	SaveManager.save_data(data)
	return true


## Reklam/görev ödülü gibi bölüm dışı altın kazanımı; hemen kaydedilir.
func add_gold(amount: int) -> void:
	_add_currency("gold", amount)
	quest_event("earn_gold", amount)
	SaveManager.save_data(data)


func _add_currency(key: String, amount: int) -> void:
	var c: Dictionary = data["currencies"]
	c[key] = int(c.get(key, 0)) + amount


## Test oturumları: aynı telefonda sıradaki testçiye geçerken ilerlemeyi sıfırlar.
func start_new_tester() -> void:
	data["test_tester"] = int(data.get("test_tester", 1)) + 1
	data["last_completed_level"] = 0
	data["level_stars"] = {}
	_fail_counts.clear()
	SaveManager.save_data(data)
	AnalyticsService.track("tester_start")


func record_fail(index: int, moves_used: int) -> void:
	_fail_counts[index] = fail_count(index) + 1
	last_result = {
		"level_index": index, "won": false, "stars": 0,
		"moves_used": moves_used, "move_limit": levels[index].move_limit,
	}
