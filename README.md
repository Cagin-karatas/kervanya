# Kervanya — Gri prototip (Kapı 1)

Godot 4.7 ile dikey mobil yol bulmacası (iOS, Android, web).

## Durum

| Gün | Çıktı | Durum |
|---|---|---|
| 1 | Proje iskeleti, dikey ekran (1080×1920), sürüm kontrolü, Android export ayarı | ✅ |
| 2 | Izgara veri modeli (`BoardModel`) ve ölçeklenen tahta çizimi | ✅ |
| 3 | Düz ve köşe parça, 90° döndürme; bağlantılar veriden okunur (`TileDefs`) | ✅ |
| 4 | Tek parmak sürükle-bırak, geri alma; parça kaybı/çoğalması fuzz testiyle doğrulandı | ✅ |
| 5 | Rota doğrulayıcı (`RouteSolver`) ve otomatik kazanma kontrolü | ✅ |
| 6 | 3 öğretim bölümü + 7 bölüm daha (toplam 10), sonuç ekranı, yıldız, kayıt | ✅ |
| 7 | En az iki gerçek telefonda test ve hata listesi — [test kiti](docs/gun7-test-kiti.md) | ⏳ senin sıran |

## Oynanış kuralları (prototip)

- Tepsiden parçayı sürükle, boş kareye bırak → **1 hamle**. Parça komşularına bağlanacak yöne kendiliğinden döner.
- Yerleşik parçaya dokun → saat yönünde döner, **1 hamle**.
- Yerleşik parçayı başka kareye sürükle → **1 hamle**; tahta dışına/tepsiye sürükle → tepsiye döner, **0 hamle**.
- **Geri al** son işlemi ve hamlesini iade eder. Hamle biterse bölüm kaybedilir.
- Yeşil köy → kırmızı bayrak. Mavi pazar varsa o da rotada olmalı.
- **Kavşak** (12. bölümde öğretilir) yolu ikiye ayırır: pazarı ve hedefi aynı anda bağlamak için. Köy ve pazarlar da her yöne açıktır, yol onlardan da dallanabilir.
- **Nehir ve köprü** (21. bölümde öğretilir, Fasıl 2 "Nehir Boyu"): mavi nehir kareleri yalnız **köprü** kabul eder,
  köprü de yalnız nehre konur. Köprü düz parça gibi iki karşı kenarı bağlar. Yanlış bırakma hamle harcamaz,
  kırmızı çarpı ve "Nehre yalnız köprü konur" uyarısı çıkar.
- Aynı bölümde 3 başarısızlıktan sonra soluk mavi çözüm yolu (gizli yardım) görünür.

## Kasaba (plan §4.3)

Menüde veya sonuç ekranında **Kasaba**. Bina tablosu `data/buildings.json` (bedel, açılma bölümü, etki):

| Bina | Açılır | Etki |
|---|---|---|
| Kervansaray | baştan | Kasaba seviyesi; diğer binalar bu seviyeyi geçemez |
| Pazar | 5. bölüm | Bulmaca altını +%10 / +%20 / +%30 |
| Kuyu | 8. bölüm | Yolculukta +1 / +1 / +2 çarpma hakkı |

İlk bina (Kervansaray, 20 altın) ilk iki bölümün altınıyla kurulur; reklam/ödeme gerekmez.

## Ses (plan §12)

`AudioManager` (autoload): Music ve SFX kanalları, parça geçişlerinde yumuşak geçiş, uygulama arka plana
geçince müzik durur. **Ayarlar** ekranında müzik, efekt ve titreşim ayrı kapatılır; dil seçilir.
İlk ses paketi kodla sentezlenir (lisans sorunu yok): `python3 tools/gen_audio.py` → `assets/audio/`.
21 efekt, 3 müzik döngüsü (bulmaca: Hicaz, kasaba: D majör pentatonik, yolculuk: düm-tek ritmi).
Varlık/lisans envanteri: [docs/lisanslar.md](docs/lisanslar.md).

## Test kaydı (analitik)

`AnalyticsService` üretim planı §10'daki olayları ortak alanlarıyla (`event_time`, `app_version`, `platform`,
`country`, `session_id`, `local_player_id`, `content_pack_version`, `experiment_group`) cihazda
`user://analytics/events.jsonl` dosyasına yazar. Ağ gönderimi yok; serbest metin ve kişisel veri reddedilir.
Gizli **Test raporu** ekranı: menüde başlığa 3 sn içinde 5 dokunuş (`kervanya/test_tools` ayarı açıkken).
Yayın sürümünde `project.godot` içinde `kervanya/test_tools=false` yapılacak.

## Klasör yapısı

```
scenes/            boot, level_select, puzzle_board, result_screen (.tscn)
scripts/core/      TileDefs, LevelData, BoardModel, RouteSolver  (saf mantık, test edilir)
scripts/autoload/  SaveManager, GameState, SceneRouter
scripts/scenes/    ekran scriptleri
scripts/ui/        PuzzleCanvas (çizim + giriş), UiKit, StarRow
levels/            level_001.json … level_010.json
localization/      strings.csv (tr / en)
tests/             run_tests.gd  (otomatik testler)
tools/             bake_levels.gd (solver ile hamle dengesi), screenshot_tour.gd
```

## Çalıştırma

1. Godot 4.7+ kur (https://godotengine.org/download).
2. Godot → **Import** → bu klasördeki `project.godot`.
3. **F5** ile çalıştır. Masaüstünde fare, telefonu taklit eder.

## Testler

```bash
godot --headless --path . --import          # ilk seferde
godot --headless --path . -s tests/run_tests.gd
```
23 test grubu / 1.000+ kontrol; ilk gruplar: parça döndürme, bölüm şeması, çözülebilirlik, solver = oyun rotası,
reklamsız 3 yıldız, hamle ve geri alma kuralları, geçersiz bırakmalar, 1.500 adımlık rastgele fuzz
(parça kaybı/çoğalması yok), determinizm, hamle bitişi, kayıt + bozuk kayıttan kurtarma.

## Otomatik oyun testi

Oyunu gerçek dokunma olaylarıyla oynar ve ekran görüntüsü alır (sanal ekran gerekir):

```bash
godot --path . --resolution 540x960 -s tools/playtest.gd -- /tmp/kervanya-shots full     # 10 bölüm + kenar durumları
godot --path . --resolution 540x960 -s tools/playtest.gd -- /tmp/kervanya-shots persist  # kayıt korunuyor mu
godot --path . --resolution 540x1200 -s tools/playtest.gd -- /tmp/kervanya-shots layout  # ekran oranı
# diğer kipler: editor, tutorial, town, junction, audio, bridge (köprü kuralları + tüm nehirli bölümler)
```

## Yeni bölüm ekleme: Bölüm editörü

1. Godot'da `scenes/level_editor.tscn` sahnesini aç ve **F6** (bu sahneyi çalıştır). Ya da oyunda:
   menü → başlığa 5 dokunuş → Test raporu → **Bölüm editörü**.
2. Araç seç (Boş / Kapalı / Nehir / Köy / Hedef / Pazar) ve tahtaya dokun ya da sürükle.
   Genişlik, yükseklik, düz/köşe/kavşak/köprü parça sayısı, hamle payı ve zorluğu alttan ayarla.
   Köprü sayısı 0'dan büyükken **Rastgele** tahtayı kesen bir nehir de üretir.
3. **Çöz**: çözücü rotayı bulur, en kısa rotayı ve hamle limitini yazar; çözüm yoksa nedenini söyler.
   **Rastgele**: seed'den çözülebilir bölüm üretir (aynı seed hep aynı bölüm). **Dene**: bölümü oynat.
4. **Kaydet**: bölüm numarasını seç (en fazla son bölüm + 1). Godot içinden çalışırken
   `levels/level_NNN.json` yazılır ve oyuna eklenir; tekrar kurallarına uymayan durumlar uyarı olarak çıkar.
5. `godot --headless --path . -s tests/run_tests.gd` ile testleri çalıştır, sonra commit + push.

Toplu yeniden pişirme ve tekrar kuralı denetimi: `godot --headless --path . -s tools/bake_levels.gd`

Toplu üretim (içerik fabrikası): `godot --headless --path . -s tools/make_levels.gd -- levels/specs/w1_c2_21-30.json`
(spesifikasyonda `river`, `river_meander`, `bridges` [en az, en çok], `spare_bridge` alanları nehirli bölümler içindir).

## Telefonda oynama: web sürümü

Her `main` push'unda GitHub Actions testleri çalıştırır, web sürümünü derler ve yayınlar:
**https://cagin-karatas.github.io/kervanya/** (iPhone Safari dahil her telefonda çalışır).

Tek seferlik ayar: GitHub'da repo → **Settings → Pages → Source: GitHub Actions**.
Yerelde denemek için: Project → Export → **Web** → `build/web/index.html`, sonra
`cd build/web && python3 -m http.server` ve tarayıcıda `localhost:8000`.

## Demo içeriği (v0.3.0, plan Kapı 3)

- **60 bölüm, 5 bölge:** Taş Vadi (1-20), Nehir Boyu (21-30), Kum Denizi (31-40), Vaha Yolu (41-50), Büyük Çarşı (51-60, 7×8).
- **Derin kum** (31'de öğretilir): kuma parça koymak/taşımak 2 hamle; köşedeki "2" rozeti bunu gösterir.
- **Vaha** (35'te öğretilir): isteğe bağlı durak; rotaya ilk bağlandığında +3 hamle. Bağlantı sonradan kopsa da bonus kalır; bonusu getiren hamle geri alınırsa gider. Yıldızlar net hamleyle (harcanan − vaha bonusu) hesaplanır.
- **Günlük görevler:** her gün herkese aynı 3 görev (tarihten), ödül altın. Menüdeki "Günlük görevler" düğmesi.
- **Ödüllü reklam (test kipi):** hamle bitince "reklam izle, +3 hamle" (deneme başına 1); sonuç ekranında "yolculuk altını ×2". Gerçek reklam yok, 3 saniyelik test ekranı açılır. Günlük sınır, iki reklam arası süre ve kapatma anahtarı `data/remote_config.json`'da; `kervanya/remote_config_url` ayarına bir JSON adresi yazılırsa oradan güncellenir.
- **Gizlilik:** ilk açılışta seçim ekranı; izin yoksa hiçbir analitik olay tutulmaz. Ayarlar > Gizlilik'ten değiştirilir. Mağaza için metin: `docs/gizlilik-politikasi.md`.

## Görseller

Oyun görselleri `assets/art/` altında. AI ile üretilen ham PNG'ler (macenta arka planlı)
`assets/incoming/` klasörüne konur (git'e girmez), sonra:

```bash
python3 tools/import_art.py assets/incoming    # Pillow + numpy gerekir
```

Betik macentayı saydam yapar, kırpar, küçültür; yol ve nehir için "yarım şerit + orta disk"
parçaları üretir. Oyun bu parçaları döndürerek her yol/nehir şeklini tutarlı çizer.
Görsel üretim promptları: Proje dokümanı `kervanya-gorsel-prompt.md`.

## iPhone'da deneme: TestFlight

Export ayarı (`iOS`) hazır: paket `com.caginkaratas.kervanya`, yalnız iPhone, dikey, otomatik imza,
ikon `assets/icons/app_icon_1024.png` (saydamlıksız). Şifreleme sorusu Info.plist'te "yok" olarak işaretli.

1. Godot → Project → Export → **iOS** → `App Store Team ID` alanına Team ID'ni yaz (developer.apple.com → Membership).
2. Her yeni yüklemede `Version`'ı (build numarası) 1 artır; sürüm değişince `Short Version`'ı da güncelle.
3. **Export Project** → `build/ios/Kervanya.xcodeproj` → Xcode'da aç.
4. Xcode: cihaz olarak **Any iOS Device (arm64)** → Product → **Archive** → Distribute App → **App Store Connect** → Upload.
5. App Store Connect → TestFlight → Internal Testing grubuna build'i ekle → iPhone'da TestFlight'tan kur.

## Android'de deneme (Gün 7)

Hazır debug APK sohbette ek olarak paylaşıldı (git'e girmez). Kurulum ve test adımları: **[docs/gun7-test-kiti.md](docs/gun7-test-kiti.md)**.

Kendin derlemek istersen:


1. Godot → Editor → **Manage Export Templates** → indir.
2. Editor Settings → Export → Android: Java SDK ve Android SDK yolunu ver (Android Studio ile gelir).
3. Project → Export → **Android** (hazır ön ayar, `com.caginkaratas.kervanya`) → debug APK üret veya
   telefon USB ile bağlıyken üstteki Android simgesiyle doğrudan çalıştır.
4. Paket adı ve isim kontrolü: [docs/isim-ve-paket.md](docs/isim-ve-paket.md).

iOS için Xcode + Apple Developer hesabı gerekir; TestFlight yapısı planın 5. görevidir.

## Kapı 1 kontrol listesi (Gün 7)

- [ ] Beş testçiden en az dördü açıklama almadan 3. bölüme ulaşıyor
- [ ] Gerçek telefonda dokunma sorunu yok
- [ ] Geri alma parça çoğaltmıyor (otomatik test ✅, elle de dene)
- [ ] İlerleme uygulama kapatılıp açılınca korunuyor
