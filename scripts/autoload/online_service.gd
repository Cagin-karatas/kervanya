extends Node
## Çevrim içi hizmetler (Supabase REST + isteğe bağlı Game Center):
## anonim oturum, bulut kayıt, günün bulmacası sıralaması, arkadaşla yarış.
## Ağ yoksa ya da kapalıysa her çağrı sessizce {ok: false} döner; oyun çevrim dışı tam çalışır.
## Ayar: res://data/online.json (adres ve publishable anahtar; gizli anahtar asla burada olmaz).

signal status_changed(text: String)

const CONFIG_PATH := "res://data/online.json"
const SESSION_PATH := "user://online_session.json"
const TIMEOUT_S := 10.0
const PUSH_INTERVAL_MS := 60000

var url := ""
var key := ""
var leaderboard_id := ""
## Testlerde ağa çıkılmaz (playtest ve birim testleri true yapar).
var offline := false
var session: Dictionary = {}
var last_status := ""

var _last_push_ms := -PUSH_INTERVAL_MS
var _push_pending := false
var _busy_auth := false


func _ready() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH)) if FileAccess.file_exists(CONFIG_PATH) else null
	if cfg is Dictionary:
		url = str(cfg.get("supabase_url", "")).trim_suffix("/")
		key = str(cfg.get("supabase_publishable_key", ""))
		leaderboard_id = str(cfg.get("game_center_daily_leaderboard", ""))
	var s = JSON.parse_string(FileAccess.get_file_as_string(SESSION_PATH)) if FileAccess.file_exists(SESSION_PATH) else null
	if s is Dictionary:
		session = s
	# Testler ve araç betikleri (-s) hiçbir zaman ağa çıkmaz.
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless" or args.has("-s") or args.has("--script"):
		offline = true
	startup_sync.call_deferred()


func available() -> bool:
	return not offline and not url.is_empty() and not key.is_empty()


func cloud_enabled() -> bool:
	return available() and bool(GameState.data.get("settings", {}).get("cloud_save", true))


func user_id() -> String:
	return str(session.get("user_id", ""))


## Oyuncunun lider tablosundaki adı (ilk çağrıda rastgele "Kervancı 1234" atanır).
func player_name() -> String:
	var st: Dictionary = GameState.data.get("settings", {})
	if str(st.get("player_name", "")).is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		GameState.set_setting("player_name", OnlineLogic.default_name(rng))
	return str(GameState.data["settings"]["player_name"])


func _set_status(t: String) -> void:
	last_status = t
	status_changed.emit(t)


# ---------------------------------------------------------------- HTTP

## {ok, code, data} döner. auth=true ise oturum açılır/yenilenir.
func request(method: int, path: String, body = null, auth := true, extra: PackedStringArray = []) -> Dictionary:
	if not available():
		return {"ok": false, "code": 0, "data": null}
	if auth and not await ensure_session():
		return {"ok": false, "code": 401, "data": null}
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_S
	add_child(http)
	var token := str(session.get("access_token", "")) if auth else ""
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(url + path, OnlineLogic.headers(key, token, extra), method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var code: int = res[1]
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if not text.is_empty() else null
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "data": data}


## Geçerli oturum yoksa yeniler ya da anonim kayıt açar.
func ensure_session() -> bool:
	var now := int(Time.get_unix_time_from_system())
	if OnlineLogic.session_valid(session, now):
		return true
	while _busy_auth:
		await get_tree().process_frame
	if OnlineLogic.session_valid(session, now):
		return true
	_busy_auth = true
	var res := {}
	if not str(session.get("refresh_token", "")).is_empty():
		res = await request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token",
				{"refresh_token": session["refresh_token"]}, false)
	if not res.get("ok", false):
		res = await request(HTTPClient.METHOD_POST, "/auth/v1/signup", {"data": {}}, false)
	_busy_auth = false
	if not res.get("ok", false) or not (res["data"] is Dictionary):
		_set_status(tr("ONLINE_OFFLINE"))
		return false
	var d: Dictionary = res["data"]
	session = {
		"access_token": str(d.get("access_token", "")),
		"refresh_token": str(d.get("refresh_token", "")),
		"user_id": str(d.get("user", {}).get("id", session.get("user_id", ""))),
		"expires_at": now + int(d.get("expires_in", 3600)),
	}
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(session))
		f.close()
	return OnlineLogic.session_valid(session, now)


# ---------------------------------------------------------------- bulut kayıt

## Kaydı buluta yazar (en çok dakikada bir; force ile hemen).
func push_save(force := false) -> bool:
	if not cloud_enabled():
		return false
	var now := Time.get_ticks_msec()
	if not force and now - _last_push_ms < PUSH_INTERVAL_MS:
		_push_pending = true
		return false
	_last_push_ms = now
	_push_pending = false
	if not await ensure_session():
		return false
	var payload := OnlineLogic.cloud_payload(GameState.data)
	var res := await request(HTTPClient.METHOD_POST, "/rest/v1/saves", {
		"user_id": user_id(), "data": payload,
		"progress": int(GameState.data.get("last_completed_level", 0)),
		"updated_at": Time.get_datetime_string_from_system(true) + "Z",
	}, true, PackedStringArray(["Prefer: resolution=merge-duplicates,return=minimal"]))
	_set_status(tr("ONLINE_SAVED") if res["ok"] else tr("ONLINE_OFFLINE"))
	return res["ok"]


## Buluttaki kaydı getirir ({} yoksa).
func fetch_save() -> Dictionary:
	if not cloud_enabled() or not await ensure_session():
		return {}
	var res := await request(HTTPClient.METHOD_GET, "/rest/v1/saves?select=data,progress,updated_at&user_id=eq." + user_id())
	if res["ok"] and res["data"] is Array and not res["data"].is_empty():
		return res["data"][0]
	return {}


func mark_dirty() -> void:
	_push_pending = true


## Açılışta bir kez: buluttaki kayıt yereldekinden ilerideyse oyuncuya sorup yükler.
func startup_sync() -> void:
	if not cloud_enabled():
		return
	var remote := await fetch_save()
	if remote.is_empty():
		push_save(true)   # ilk kez: yereli yedekle
		return
	var rdata = remote.get("data", {})
	if not (rdata is Dictionary) or OnlineLogic.pick_save(GameState.data, rdata) != "remote":
		return
	var local_p := OnlineLogic.progress_of(GameState.data)
	var apply := local_p.x == 0
	if not apply:
		var scene := get_tree().current_scene
		if scene == null:
			return
		apply = await UiKit.ask(scene, tr("CLOUD_FOUND_TITLE"),
				tr("CLOUD_FOUND_BODY") % [int(rdata.get("last_completed_level", 0)), local_p.x],
				tr("CLOUD_LOAD"), tr("CLOUD_KEEP"))
	if apply:
		GameState.data = OnlineLogic.apply_remote(GameState.data, rdata)
		SaveManager.save_data(GameState.data)
		_set_status(tr("ONLINE_LOADED"))
		SceneRouter.goto_menu()


func _process(_delta: float) -> void:
	if _push_pending and Time.get_ticks_msec() - _last_push_ms >= PUSH_INTERVAL_MS:
		push_save()


func _notification(what: int) -> void:
	# Uygulama arka plana geçerken kaydı hemen gönder.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _push_pending:
			push_save(true)


# ---------------------------------------------------------------- günün bulmacası

## Skoru gönderir; {ok, rank, total, best}. Game Center varsa oraya da gider.
func submit_daily(day: String, moves: int) -> Dictionary:
	_game_center_submit(moves)
	var res := await request(HTTPClient.METHOD_POST, "/rest/v1/rpc/submit_daily",
			{"p_day": day, "p_moves": moves, "p_name": OnlineLogic.clean_name(player_name())})
	if res["ok"] and res["data"] is Array and not res["data"].is_empty():
		var row: Dictionary = res["data"][0]
		return {"ok": true, "rank": int(row["rank"]), "total": int(row["total"]), "best": int(row["best"])}
	return {"ok": false}


## Günün ilk N oyuncusu: [{name, moves, user_id}]
func top_daily(day: String, limit := 20) -> Array:
	var res := await request(HTTPClient.METHOD_GET,
			"/rest/v1/daily_scores?select=name,moves,user_id&day=eq.%s&order=moves.asc,created_at.asc&limit=%d" % [day, limit])
	return res["data"] if res["ok"] and res["data"] is Array else []


func _game_center_submit(moves: int) -> void:
	# iOS Game Center eklentisi projeye eklendiğinde kullanılır; yoksa sessizce geçilir.
	if leaderboard_id.is_empty() or not Engine.has_singleton("GameCenter"):
		return
	var gc = Engine.get_singleton("GameCenter")
	if gc.has_method("post_score"):
		gc.post_score({"score": moves, "category": leaderboard_id})


# ---------------------------------------------------------------- arkadaşla yarış

## Yeni yarış açar, kodu döndürür ("" başarısız).
func create_race(level_index: int, moves: int, stars: int, actions: Array) -> String:
	if not await ensure_session():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for attempt in range(4):
		var code := OnlineLogic.race_code(rng)
		var res := await request(HTTPClient.METHOD_POST, "/rest/v1/races",
				{"code": code, "creator": user_id(), "level_index": level_index},
				true, PackedStringArray(["Prefer: return=minimal"]))
		if res["ok"]:
			await submit_race(code, moves, stars, actions)
			return code
	return ""


## Yarışı getirir: {ok, level_index, entries:[{user_id,name,moves,stars,created_at}]}
func get_race(code: String) -> Dictionary:
	var r := await request(HTTPClient.METHOD_GET, "/rest/v1/races?select=code,level_index,creator&code=eq." + code)
	if not r["ok"] or not (r["data"] is Array) or r["data"].is_empty():
		return {"ok": false}
	var e := await request(HTTPClient.METHOD_GET,
			"/rest/v1/race_entries?select=user_id,name,moves,stars,created_at&code=eq.%s&order=moves.asc,created_at.asc&limit=50" % code)
	return {"ok": true, "code": code, "level_index": int(r["data"][0]["level_index"]),
			"entries": e["data"] if e["ok"] and e["data"] is Array else []}


func submit_race(code: String, moves: int, stars: int, actions: Array) -> bool:
	var res := await request(HTTPClient.METHOD_POST, "/rest/v1/race_entries", {
		"code": code, "user_id": user_id(), "name": OnlineLogic.clean_name(player_name()),
		"moves": clampi(moves, 1, 200), "stars": clampi(stars, 0, 3), "actions": actions,
	}, true, PackedStringArray(["Prefer: resolution=merge-duplicates,return=minimal"]))
	return res["ok"]
