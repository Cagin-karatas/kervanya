class_name JourneyModel
extends RefCounted
## Yolculuk (plan §4.2), serbest harita sürümü: kervan parmağı izleyerek açık çölde ilerler,
## altın / ticaret malı / su toplar, kayalardan ve kum hortumlarından kaçar, şehir kapısına varınca biter.
## Saf mantık; birimler dünya pikseli (harita genişliği WIDTH). Aynı seed her cihazda aynı harita.
## Yolculuk hatası bulmaca kazanımını silmez; yalnız bonusu azaltır.

const WIDTH := 1000.0
const GATE_Y := 170.0            # bu çizginin üstüne varınca yolculuk biter
const HEAD_R := 36.0
const SPACING := 78.0            # deve dizisinde iki deve arası yol uzunluğu
const MAX_CAMELS := 7            # baş deve dahil
const START_CAMELS := 2
const TURN_RATE := 7.0           # rad/sn
const IDLE_FACTOR := 0.55        # parmak kalkınca hız oranı
const INVULNERABLE := 1.2
const MAX_HITS := 3              # temel tolerans
const TIME_LIMIT := 75.0
const WATER_BASE := 100.0
const WATER_PER_TOL := 25.0
const WATER_DRAIN := 3.0         # sn başına
const DRY_FACTOR := 0.55         # su bitince hız oranı

const RADIUS := {"rock": 52.0, "cactus": 44.0, "whirl": 46.0, "coin": 38.0, "goods": 40.0, "water": 40.0, "oasis": 80.0}

const DIFFICULTY := {
	"easy": {"speed": 330.0, "rock": 0.32, "whirl": 0.0, "row": 190.0},
	"medium": {"speed": 380.0, "rock": 0.38, "whirl": 0.08, "row": 175.0},
	"hard": {"speed": 430.0, "rock": 0.44, "whirl": 0.15, "row": 160.0},
}

var difficulty := "easy"
var height := 2800.0
var speed := 330.0
var max_hits := MAX_HITS
var water_max := WATER_BASE
var water := WATER_BASE
var t := 0.0
var pos := Vector2.ZERO
var heading := -PI / 2.0         # yukarı
var camels := START_CAMELS
var hits := 0
var bonuses := 0
var rare := 0
var drinks := 0
var finished := false
var skipped := false
var reached_gate := false
## {kind, pos: Vector2, done: bool, vx (yalnız whirl), x0, range}
var items: Array[Dictionary] = []

var _target := Vector2.ZERO
var _has_target := false
var _invuln_until := -1.0
var _trail: Array[Vector2] = []   # baştan geriye doğru yol noktaları


## route_tiles: bulmacadaki rota uzunluğu (harita boyu buna bağlı).
## extra_camels: Ahır; water_bonus_pct: Çeşme.
func _init(seed: int, route_tiles: int, p_difficulty: String = "easy", extra_tolerance: int = 0,
		extra_camels: int = 0, water_bonus_pct: int = 0) -> void:
	var tol := maxi(0, extra_tolerance)
	max_hits = MAX_HITS + tol
	water_max = (WATER_BASE + WATER_PER_TOL * tol) * (1.0 + maxi(0, water_bonus_pct) / 100.0)
	camels = mini(START_CAMELS + maxi(0, extra_camels), MAX_CAMELS)
	water = water_max
	difficulty = p_difficulty if DIFFICULTY.has(p_difficulty) else "easy"
	var p: Dictionary = DIFFICULTY[difficulty]
	speed = p["speed"]
	height = clampf(2400.0 + route_tiles * 60.0, 2600.0, 3600.0)
	pos = Vector2(WIDTH / 2.0, height - 160.0)
	_trail = [pos, pos + Vector2(0, SPACING * MAX_CAMELS)]
	_generate(seed, p)


func _generate(seed: int, p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Yolun ortasına bir vaha: suyu doldurur.
	var oasis_y := height * 0.5 + rng.randf_range(-150.0, 150.0)
	var oasis := Vector2(rng.randf_range(220.0, WIDTH - 220.0), oasis_y)
	items.append({"kind": "oasis", "pos": oasis, "done": false})
	var y := pos.y - 330.0
	while y > GATE_Y + 220.0:
		var placed: Array[Vector2] = []
		var n := rng.randi_range(1, 3)
		for i in range(n):
			var x := rng.randf_range(90.0, WIDTH - 90.0)
			var c := Vector2(x, y + rng.randf_range(-40.0, 40.0))
			var free := c.distance_to(oasis) > 210.0
			for q in placed:
				free = free and c.distance_to(q) > 170.0
			if not free:
				continue
			placed.append(c)
			var r := rng.randf()
			var kind := "coin"
			if r < p["whirl"]:
				kind = "whirl"
			elif r < p["whirl"] + p["rock"]:
				kind = "rock" if rng.randf() < 0.7 else "cactus"
			else:
				var r2 := rng.randf()
				kind = "goods" if r2 < 0.1 else ("water" if r2 < 0.2 else "coin")
			var it := {"kind": kind, "pos": c, "done": false}
			if kind == "whirl":
				it["x0"] = c.x
				it["range"] = rng.randf_range(100.0, 200.0)
				it["phase"] = rng.randf_range(0.0, TAU)
			items.append(it)
		# Her sırada en az bir geçit: üç nesne de engelse birini altına çevir.
		var blocking := 0
		for it in items.slice(items.size() - placed.size()):
			if it["kind"] in ["rock", "cactus", "whirl"]:
				blocking += 1
		if blocking >= 3:
			items[items.size() - 1]["kind"] = "coin"
		y -= p["row"] * rng.randf_range(0.85, 1.15)


## Plan kuralı: bulmaca zorluğu 7+ ise yolculuk en fazla orta olur.
static func difficulty_for(level: LevelData, level_number: int, explicit: String = "") -> String:
	var d := explicit
	if d.is_empty():
		d = "easy" if level_number <= 10 else "medium"
	if level.difficulty_score >= 7 and d == "hard":
		d = "medium"
	return d


## Parmağın dünya konumu; kervan oraya döner ve tam hızla gider.
func set_target(world: Vector2) -> void:
	_target = world
	_has_target = true


## Parmak kalktı: kervan aynı yönde yavaşça devam eder.
func release() -> void:
	_has_target = false


func has_target() -> bool:
	return _has_target


func skip() -> void:
	skipped = true
	finished = true


func current_speed() -> float:
	var s := speed * (1.0 if _has_target else IDLE_FACTOR)
	if water <= 0.0:
		s *= DRY_FACTOR
	return s


func invulnerable() -> bool:
	return t < _invuln_until


## Zamanı ilerletir; olayları döndürür: [{type: coin|goods|water|oasis|hit|gate, pos}]
func step(dt: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if finished:
		return events
	t += dt
	# Yön: hedefe doğru, dönüş hızı sınırlı. Hedef yokken hafifçe yukarıya (kapıya) döner.
	var want := heading
	if _has_target and _target.distance_to(pos) > 12.0:
		want = (_target - pos).angle()
	elif not _has_target:
		want = lerp_angle(heading, -PI / 2.0, 0.15)
	var diff := wrapf(want - heading, -PI, PI)
	heading += clampf(diff, -TURN_RATE * dt, TURN_RATE * dt)
	var moving := not (_has_target and _target.distance_to(pos) <= 12.0)
	if moving:
		pos += Vector2.from_angle(heading) * current_speed() * dt
	pos.x = clampf(pos.x, HEAD_R, WIDTH - HEAD_R)
	pos.y = clampf(pos.y, HEAD_R, height - HEAD_R)
	_push_trail()
	water = maxf(0.0, water - WATER_DRAIN * dt * (1.0 if moving else 0.3))
	# Kum hortumları sağa sola gezer.
	for it in items:
		if it["kind"] == "whirl":
			var wp: Vector2 = it["pos"]
			wp.x = clampf(float(it["x0"]) + sin(t * 0.9 + float(it["phase"])) * float(it["range"]), 60.0, WIDTH - 60.0)
			it["pos"] = wp
	for it in items:
		if it["done"] and it["kind"] != "oasis":
			continue
		var r: float = RADIUS[it["kind"]]
		if pos.distance_to(it["pos"]) > r + HEAD_R * 0.8:
			continue
		match it["kind"]:
			"coin":
				it["done"] = true
				bonuses += 1
				events.append({"type": "coin", "pos": it["pos"]})
			"goods":
				it["done"] = true
				rare += 1
				camels = mini(camels + 1, MAX_CAMELS)
				events.append({"type": "goods", "pos": it["pos"]})
			"water":
				it["done"] = true
				water = minf(water_max, water + 35.0)
				events.append({"type": "water", "pos": it["pos"]})
			"oasis":
				if water < water_max - 1.0:
					water = water_max
					drinks += 1
					events.append({"type": "oasis", "pos": it["pos"]})
			"rock", "cactus", "whirl":
				# Kaya içine giremez: dışarı itilir. Çarpma bekleme süresi dışında sayılır.
				var away: Vector2 = pos - it["pos"]
				if away.length() < 0.01:
					away = Vector2.DOWN
				pos = it["pos"] + away.normalized() * (r + HEAD_R * 0.8 + 1.0)
				if not invulnerable():
					hits += 1
					camels = maxi(1, camels - 1)
					_invuln_until = t + INVULNERABLE
					events.append({"type": "hit", "pos": pos})
	if pos.y <= GATE_Y:
		reached_gate = true
		finished = true
		events.append({"type": "gate", "pos": pos})
	elif hits >= max_hits or t >= TIME_LIMIT:
		finished = true
	return events


func _push_trail() -> void:
	if _trail.is_empty() or _trail[0].distance_to(pos) >= 6.0:
		_trail.push_front(pos)
		var need := SPACING * (MAX_CAMELS + 1)
		var acc := 0.0
		for i in range(1, _trail.size()):
			acc += _trail[i - 1].distance_to(_trail[i])
			if acc > need:
				_trail.resize(i + 1)
				break


## Dizideki i. devenin (0 = baş) konumu ve yönü: {pos, angle}.
func camel_at(i: int) -> Dictionary:
	if i == 0:
		return {"pos": pos, "angle": heading}
	var want := SPACING * i
	var acc := 0.0
	for k in range(1, _trail.size()):
		var a: Vector2 = _trail[k - 1]
		var b: Vector2 = _trail[k]
		var seg := a.distance_to(b)
		if acc + seg >= want:
			var p := a.lerp(b, (want - acc) / maxf(seg, 0.001))
			return {"pos": p, "angle": (a - b).angle()}
		acc += seg
	var last: Vector2 = _trail[_trail.size() - 1]
	return {"pos": last, "angle": heading}


func progress() -> float:
	var start := height - 160.0
	return clampf((start - pos.y) / (start - GATE_Y), 0.0, 1.0)


## Ödül: her altın 2, her çarpma −2 (en az 0); ticaret malı ayrıca sayılır.
func result() -> Dictionary:
	return {
		"hits": hits, "bonuses": bonuses, "rare": rare,
		"completed": reached_gate and not skipped, "skipped": skipped,
		"gold": maxi(0, bonuses * 2 - hits * 2), "trade_goods": rare,
		"difficulty": difficulty, "camels": camels, "drinks": drinks,
	}
