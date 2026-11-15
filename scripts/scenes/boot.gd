extends Control
## Açılış: autoload'lar (kayıt, bölüm kataloğu) hazır olduktan sonra menüye geçer.


func _ready() -> void:
	UiKit.build_screen(self)
	# İlk açılışta önce gizlilik seçimi (plan §11).
	if GameState.privacy_decided():
		SceneRouter.goto_menu()
	else:
		SceneRouter.goto_privacy()
