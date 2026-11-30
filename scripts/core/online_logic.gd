class_name OnlineLogic
extends RefCounted
## Çevrim içi özelliklerin ağdan bağımsız kuralları (birim testli):
## yarış kodu, oyuncu adı, bulut kaydında hangi tarafın seçileceği, istek başlıkları.

const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # karışan 0/O, 1/I yok
const CODE_LEN := 6
const NAME_MAX := 20
const DEFAULT_NAME := "Kervancı"
## Cihaza özgü kayıt alanları: buluta gitmez, buluttan gelince yerel değer korunur.
const DEVICE_KEYS := ["settings", "ads", "privacy_choices", "player_id_local", "test_tester", "online"]


static func race_code(rng: RandomNumberGenerator) -> String:
	var s := ""
	for i in range(CODE_LEN):
		s += CODE_CHARS[rng.randi_range(0, CODE_CHARS.length() - 1)]
	return s


## Kullanıcının yazdığı kodu düzeltir: büyük harf, boşluk yok; geçersizse "".
static func normalize_code(text: String) -> String:
	var t := text.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if t.length() != CODE_LEN:
		return ""
	for ch in t:
		if not CODE_CHARS.contains(ch):
			return ""
	return t


## Lider tablosunda görünen ad: harf, rakam, boşluk ve - _ . dışındakiler atılır, 1-20 karakter.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		var ok := ch == " " or ch == "-" or ch == "_" or ch == "." or ch.to_upper() != ch.to_lower() \
				or (ch >= "0" and ch <= "9")
		if ok:
			out += ch
	out = out.strip_edges()
	if out.is_empty():
		return DEFAULT_NAME
	return out.substr(0, NAME_MAX)


## Yeni oyuncuya kısa, kimliği açığa vurmayan bir ad: "Kervancı 4821".
static func default_name(rng: RandomNumberGenerator) -> String:
	return "%s %04d" % [DEFAULT_NAME, rng.randi_range(0, 9999)]


## Kayıttaki ilerleme ölçüsü: tamamlanan bölüm, sonra toplam yıldız.
static func progress_of(save: Dictionary) -> Vector2i:
	var stars := 0
	var ls = save.get("level_stars", {})
	if ls is Dictionary:
		for k in ls:
			stars += int(ls[k])
	return Vector2i(int(save.get("last_completed_level", 0)), stars)


## Bulut kaydı mı yerel kayıt mı kullanılmalı? "remote" yalnız bulut açıkça ilerideyse.
## Eşitlikte yerel kalır (oyuncunun elindeki cihaz önceliklidir).
static func pick_save(local: Dictionary, remote: Dictionary) -> String:
	if remote.is_empty():
		return "local"
	var a := progress_of(local)
	var b := progress_of(remote)
	if b.x > a.x or (b.x == a.x and b.y > a.y):
		return "remote"
	return "local"


## Buluta gidecek kayıt: cihaza özgü alanlar (ayarlar, reklam sayaçları, analitik izni) çıkarılır.
static func cloud_payload(save: Dictionary) -> Dictionary:
	var d := save.duplicate(true)
	for k in DEVICE_KEYS:
		d.erase(k)
	return d


## Buluttan gelen kaydı yerele uygular: cihaza özgü alanlar yerelden korunur.
static func apply_remote(local: Dictionary, remote: Dictionary) -> Dictionary:
	var d := remote.duplicate(true)
	for k in DEVICE_KEYS:
		if local.has(k):
			d[k] = local[k]
	return d


## Supabase REST başlıkları.
static func headers(key: String, token: String = "", extra: PackedStringArray = []) -> PackedStringArray:
	var h := PackedStringArray(["apikey: " + key, "Content-Type: application/json"])
	h.append("Authorization: Bearer " + (token if not token.is_empty() else key))
	h.append_array(extra)
	return h


## Oturum süresi dolmak üzere mi (60 sn pay)?
static func session_valid(session: Dictionary, now_unix: int) -> bool:
	return not str(session.get("access_token", "")).is_empty() and int(session.get("expires_at", 0)) - 60 > now_unix


## Yarış sonucu: oyuncunun sırası (az hamle iyi; eşitte daha çok yıldız, sonra önce gelen).
static func race_rank(entries: Array, user_id: String) -> int:
	var sorted := entries.duplicate()
	sorted.sort_custom(func(a, b) -> bool:
		if int(a["moves"]) != int(b["moves"]):
			return int(a["moves"]) < int(b["moves"])
		if int(a.get("stars", 0)) != int(b.get("stars", 0)):
			return int(a.get("stars", 0)) > int(b.get("stars", 0))
		return str(a.get("created_at", "")) < str(b.get("created_at", "")))
	for i in range(sorted.size()):
		if str(sorted[i].get("user_id", "")) == user_id:
			return i + 1
	return 0
