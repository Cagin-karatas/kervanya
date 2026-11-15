extends Node
## Ödüllü reklam servisi. Demo sürümünde gerçek reklam SDK'sı yok: "test reklamı" ekranı
## birkaç saniye gösterilir, sonra ödül verilir. Gerçek SDK (AdMob vb.) bağlanınca yalnız
## _present() değişir; kurallar (AdPolicy) ve oyun içi akış aynı kalır.
## Yerleşimler: "continue" (hamle bitince +N hamle), "journey_double" (yolculuk altını x2).

signal finished(placement: String, rewarded: bool)

const TEST_AD_SECONDS := 3.0

## Otomatik testlerde reklam ekranı beklemeden sonuç döner.
var instant := false
var instant_result := true
var _showing := false


func _state() -> Dictionary:
	var data: Dictionary = GameState.data
	if typeof(data.get("ads")) != TYPE_DICTIONARY:
		data["ads"] = {}
	return data["ads"]


func _now() -> int:
	return int(Time.get_unix_time_from_system())


## Reklam şu an önerilebilir mi? Yerleşime özel ek koşullar uzaktan yapılandırmadan gelir.
func can_offer(placement: String) -> bool:
	if _showing:
		return false
	if placement == "journey_double" and not RemoteConfig.get_bool("ad_journey_double", true):
		return false
	return AdPolicy.block_reason(RemoteConfig.values, _state(), _now()) == ""


func extra_moves() -> int:
	return RemoteConfig.get_int("ad_extra_moves", 3)


## Reklamı gösterir; ödül hak edildiyse true döner. await ile kullanılır.
func show_rewarded(placement: String) -> bool:
	if not can_offer(placement):
		return false
	_showing = true
	AnalyticsService.track("ad_start", {"placement": placement})
	var rewarded: bool = instant_result if instant else await _present(placement)
	_showing = false
	if rewarded:
		AdPolicy.record(_state(), _now())
		SaveManager.save_data(GameState.data)
		AnalyticsService.track("ad_reward", {"placement": placement})
	else:
		AnalyticsService.track("ad_skip", {"placement": placement})
	finished.emit(placement, rewarded)
	return rewarded


## Test reklamı: karartılmış ekranda geri sayım; süre dolunca "Ödülü al", her an "Kapat".
func _present(placement: String) -> bool:
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(820, 0)
	box.position = Vector2(-410, -330)
	box.add_theme_constant_override("separation", 30)
	root.add_child(box)
	var logo := UiKit.icon("ui/ad.png", 200)
	if logo != null:
		box.add_child(logo)
	box.add_child(UiKit.label(tr("AD_TEST_TITLE"), 56, UiKit.ACCENT))
	box.add_child(UiKit.label(tr("AD_TEST_BODY"), 34, UiKit.TEXT))
	var count := UiKit.label("", 48, UiKit.MUTED)
	box.add_child(count)
	var done := {"value": false, "rewarded": false}
	var claim := UiKit.button(tr("AD_CLAIM"), func() -> void:
		done["value"] = true
		done["rewarded"] = true, 120)
	claim.disabled = true
	box.add_child(claim)
	var close := UiKit.button(tr("AD_CLOSE"), func() -> void:
		done["value"] = true, 100)
	box.add_child(close)
	var left := TEST_AD_SECONDS
	while not done["value"]:
		count.text = tr("AD_SECONDS") % ceili(left) if left > 0.0 else ""
		claim.disabled = left > 0.0
		await get_tree().process_frame
		left -= get_process_delta_time()
	layer.queue_free()
	return done["rewarded"]
