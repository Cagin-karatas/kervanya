class_name Production
extends RefCounted
## Kasaba üretimi ve bulmaca güçlendirmeleri (saf mantık, birim testli).
## Üç bina zamanla bir güçlendirme üretir; depo dolunca üretim durur. Oyuncu kasabada toplar.
##   Atölye → Kazma (bir kayayı kırar)
##   Çeşme  → Su tulumu (+3 hamle)
##   Han    → Pusula (bedava ipucu)
## Ayrıca 3 kervan mührü 1 güçlendirmeyle takas edilir (Han kuruluysa).
## Kayıt: data["production"][bina] = {"since": unix}, data["boosters"][tür] = adet

const PRODUCERS := {"atolye": "pickaxe", "cesme": "waterskin", "han": "compass"}
const KINDS := ["pickaxe", "waterskin", "compass"]
const INTERVAL_H := [0, 8, 6, 4]     # bina seviyesine göre bir birim üretim süresi (saat)
const STORAGE := [0, 2, 3, 4]        # bina deposu
const SEAL_PRICE := 3
const ICONS := {"pickaxe": "ui/b_pickaxe.png", "waterskin": "journey/water.png", "compass": "ui/b_compass.png"}
const WATER_MOVES := 3
## Güçlendirmeler bu bölümden sonra görünür; o an her türden 1 hediye verilir.
const UNLOCK_AFTER := 12


static func boosters(save: Dictionary) -> Dictionary:
	if typeof(save.get("boosters")) != TYPE_DICTIONARY:
		save["boosters"] = {}
	return save["boosters"]


static func count(save: Dictionary, kind: String) -> int:
	return int(boosters(save).get(kind, 0))


static func unlocked(save: Dictionary) -> bool:
	return int(save.get("last_completed_level", 0)) >= UNLOCK_AFTER


## İlk açılışta hediye: her türden 1 (bir kez).
static func grant_starter(save: Dictionary) -> bool:
	if not unlocked(save) or bool(save.get("boosters_gift", false)):
		return false
	for k in KINDS:
		boosters(save)[k] = count(save, k) + 1
	save["boosters_gift"] = true
	return true


static func _state(save: Dictionary, building: String) -> Dictionary:
	if typeof(save.get("production")) != TYPE_DICTIONARY:
		save["production"] = {}
	return save["production"].get(building, {})


static func interval_s(save: Dictionary, building: String) -> int:
	var lv := clampi(TownModel.level_of(save, building), 0, INTERVAL_H.size() - 1)
	return int(INTERVAL_H[lv]) * 3600


static func storage(save: Dictionary, building: String) -> int:
	return int(STORAGE[clampi(TownModel.level_of(save, building), 0, STORAGE.size() - 1)])


## Bina kurulduğunda ya da ilk bakışta sayaç başlar.
static func ensure_started(save: Dictionary, building: String, now: int) -> void:
	if not PRODUCERS.has(building) or TownModel.level_of(save, building) <= 0:
		return
	if _state(save, building).is_empty():
		save["production"][building] = {"since": now}


## Toplanmaya hazır birim sayısı.
static func ready(save: Dictionary, building: String, now: int) -> int:
	var iv := interval_s(save, building)
	var st := _state(save, building)
	if iv <= 0 or st.is_empty():
		return 0
	return mini(storage(save, building), maxi(0, (now - int(st["since"])) / iv))


## Bir sonraki birime kalan saniye (depo doluysa 0).
static func seconds_to_next(save: Dictionary, building: String, now: int) -> int:
	var iv := interval_s(save, building)
	var st := _state(save, building)
	if iv <= 0 or st.is_empty() or ready(save, building, now) >= storage(save, building):
		return 0
	var elapsed := maxi(0, now - int(st["since"]))
	return iv - elapsed % iv


## Hazır birimleri toplar; toplanan adet. Depo doluyken geçen süre boşa gider (sayaç şimdiden başlar).
static func collect(save: Dictionary, building: String, now: int) -> int:
	var n := ready(save, building, now)
	if n <= 0:
		return 0
	var kind: String = PRODUCERS[building]
	boosters(save)[kind] = count(save, kind) + n
	var st := _state(save, building)
	var iv := interval_s(save, building)
	if n >= storage(save, building):
		st["since"] = now
	else:
		st["since"] = int(st["since"]) + n * iv
	save["production"][building] = st
	return n


## 3 mühür → 1 güçlendirme (Han gerekli).
static func trade_seals(save: Dictionary, kind: String) -> bool:
	if not (kind in KINDS) or TownModel.level_of(save, "han") <= 0:
		return false
	var cur: Dictionary = save["currencies"]
	if int(cur.get("caravan_seal", 0)) < SEAL_PRICE:
		return false
	cur["caravan_seal"] = int(cur["caravan_seal"]) - SEAL_PRICE
	boosters(save)[kind] = count(save, kind) + 1
	return true


## Bir güçlendirmeyi harcar.
static func use(save: Dictionary, kind: String) -> bool:
	if count(save, kind) <= 0:
		return false
	boosters(save)[kind] = count(save, kind) - 1
	return true


static func format_time(s: int) -> String:
	var h := s / 3600
	var m := (s % 3600) / 60
	return "%d:%02d" % [h, m]
