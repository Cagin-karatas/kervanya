# Lisans ve varlık envanteri (plan §11 "Telif/lisans kaydı", §17 "Lisans envanteri")

| Varlık | Kaynak | Lisans / hak |
|---|---|---|
| Kod (`scripts/`, `tests/`, `tools/`) | Proje içinde yazıldı | Proje sahibinin |
| Görseller `assets/art/` | Proje sahibinin AI araçlarıyla ürettiği PNG'ler, `tools/import_art.py` ile işlendi | Proje sahibinin; kullanılan AI aracının ticari kullanım şartları geçerli |
| Ses efektleri `assets/audio/sfx/*.wav` (21) | `tools/gen_audio.py` ile sentezlendi; örnek/kayıt kullanılmadı | Proje sahibinin |
| Müzik `assets/audio/music/*.ogg` (3 döngü) | `tools/gen_audio.py` ile sentezlendi (Hicaz, D majör pentatonik) | Proje sahibinin |
| Yazı tipi `assets/fonts/Baloo2-*.ttf` | Baloo 2 (Ek Type), Google Fonts | SIL Open Font License 1.1 (`assets/fonts/OFL-Baloo2.txt`); ticari kullanım serbest, yazı tipi tek başına satılamaz |
| Yedek yazı tipi (★ gibi simgeler) | Godot varsayılan yazı tipi | Godot ile birlikte (OFL) |
| Godot Engine 4.7 | godotengine.org | MIT — "Godot Engine" lisans metni oyunda/ mağaza sayfasında anılmalı |

Ses paketi yeniden üretimi: `python3 tools/gen_audio.py` (ffmpeg gerekir). Aynı komut aynı dosyaları üretir.
Gerçek ses tasarımcısı / sanatçı varlıkları geldiğinde bu tabloya kaynak ve lisans satırı eklenmeli.
