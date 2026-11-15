class_name AdPolicy
extends RefCounted
## Ödüllü reklam kuralları (plan §9): kapatma anahtarı, günlük sınır, iki reklam arası süre.
## Saf mantık: yapılandırma, kayıttaki reklam durumu ve "şimdi" (unix saniye) verilir.
## state: {"day": "YYYY-MM-DD", "count": int, "last": int}


static func day_key(now_unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(now_unix)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


## Gösterilebiliyorsa "", değilse nedeni: disabled / cap / interval.
static func block_reason(cfg: Dictionary, state: Dictionary, now_unix: int) -> String:
	if not bool(cfg.get("ads_enabled", true)):
		return "disabled"
	var today := day_key(now_unix)
	var count := int(state.get("count", 0)) if state.get("day", "") == today else 0
	if count >= int(cfg.get("ad_daily_cap", 12)):
		return "cap"
	if now_unix - int(state.get("last", 0)) < int(cfg.get("ad_min_interval_s", 45)):
		return "interval"
	return ""


## Ödül verildikten sonra çağrılır: günün sayacını ve son reklam zamanını günceller.
static func record(state: Dictionary, now_unix: int) -> void:
	var today := day_key(now_unix)
	if state.get("day", "") != today:
		state["day"] = today
		state["count"] = 0
	state["count"] = int(state.get("count", 0)) + 1
	state["last"] = now_unix
