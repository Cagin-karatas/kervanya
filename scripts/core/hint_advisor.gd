class_name HintAdvisor
extends RefCounted
## İpucu: tahtanın şimdiki hâline göre çözüme götüren bir sonraki adım.
## Dönüş: {"kind": "remove"|"rotate"|"place"|"none", "cell", "type", "rot"}
## Önce çözümde olmayan / yanlış türdeki parçalar kaldırılır, sonra çözüm sırasıyla
## yanlış yöndeki parça döndürülür ya da eksik parça yerleştirilir.


static func next_action(model: BoardModel, solution: Array) -> Dictionary:
	var want := {}
	for s in solution:
		want[s["cell"]] = s
	for c in model.tiles:
		if model.is_fixed(c):
			continue
		if not want.has(c) or int(model.tiles[c]["type"]) != int(want[c]["type"]):
			return {"kind": "remove", "cell": c, "type": int(model.tiles[c]["type"]), "rot": int(model.tiles[c]["rot"])}
	for s in solution:
		var c: Vector2i = s["cell"]
		var target := TileDefs.mask_of(s["type"], s["rot"])
		if model.has_tile(c):
			if model.cell_mask(c) != target:
				return {"kind": "rotate", "cell": c, "type": s["type"], "rot": s["rot"]}
		elif model.tray_count(s["type"]) > 0:
			return {"kind": "place", "cell": c, "type": s["type"], "rot": s["rot"]}
	return {"kind": "none"}
