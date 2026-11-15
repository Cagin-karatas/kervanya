extends Node
## Uzaktan yapılandırma (plan §9-§10): reklamları ve görevleri güncelleme yayınlamadan
## açıp kapatmak için. Sıra: data/remote_config.json (varsayılan) → cihazdaki son indirilen
## kopya → (ayar varsa) sunucudan taze kopya. Ağ yoksa son bilinen değerlerle çalışır.

const DEFAULTS_PATH := "res://data/remote_config.json"
const CACHE_PATH := "user://remote_config.json"
const URL_SETTING := "kervanya/remote_config_url"

signal updated

var values: Dictionary = {}


func _ready() -> void:
	values = _read(DEFAULTS_PATH)
	_merge(_read(CACHE_PATH))
	var url := str(ProjectSettings.get_setting(URL_SETTING, ""))
	if not url.is_empty() and not OS.has_feature("editor_test"):
		_fetch.call_deferred(url)


func get_value(key: String, fallback = null):
	return values.get(key, fallback)


func get_bool(key: String, fallback := false) -> bool:
	return bool(values.get(key, fallback))


func get_int(key: String, fallback := 0) -> int:
	return int(values.get(key, fallback))


## Testler ve hata ayıklama için değeri geçici olarak değiştirir (kaydedilmez).
func override(key: String, value) -> void:
	values[key] = value
	updated.emit()


func _merge(d: Dictionary) -> void:
	for k in d:
		if k != "comment" and values.has(k):
			values[k] = d[k]


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _fetch(url: String) -> void:
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY:
			return
		_merge(parsed)
		var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(parsed))
		updated.emit())
	if http.request(url) != OK:
		http.queue_free()
