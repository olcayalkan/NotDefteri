# Not Defteri — Windows

macOS sürümündeki ekranların ve işlevlerin aynısı, Rust + WebView2 ile Windows üzerinde çalışır.
`Sources/NotDefteriLinux` kullanılmamıştır.

## Çalıştırma

Çift tıkla:

```
calistir.cmd
```

Yayın (release) sürümü için:

```
calistir.cmd -Release
```

`calistir.ps1` doğrudan da kullanılabilir; sistemde PowerShell execution policy kapalıysa
`.cmd` sarmalayıcısı bunu atlar. İlk çalıştırmada MinGW bağlayıcısı PATH'e eklenir,
`WebView2Loader.dll` exe'nin yanına kopyalanır ve proje derlenir.

Notlar varsayılan olarak `%USERPROFILE%\Documents\NotDefteri` altındadır.
Farklı bir kök için:

```
calistir.cmd -NotKoklu "D:\Notlarım"
```

`NOTDEFTERI_KOK` ortam değişkeni de aynı işi görür.

## Yapı

- `src/main.rs` — tao penceresi, wry WebView2, `nd://` protokolü (görseller için `http://nd.dosya` çalışma alanı adresi), IPC ve pencere komutları
- `src/komut.rs` — WebView ↔ Rust komut köprüsü
- `src/depo/` — sayfa, ağaç, sıralama, arama, çöp kutusu, geçmiş ve ayarlar
- `assets/index.html` — uygulama kabuğu
- `assets/style.css` — macOS'taki temaları, başlık çubuğunu ve panelleri taklit eden stiller
- `assets/js/01-cekirdek.js` — IPC, tema, Markdown ↔ blok çevirici
- `assets/js/02-editor.js` — blok editörü, otomatik kayıt, biçimlendirme, bul, içindekiler
- `assets/js/03-arayuz.js` — ağaç, menüler, modallar, ana sayfa
- `assets/js/04-uygulama.js` — sayfa yaşam döngüsü, kısayollar, çöp/geçmiş, başlangıç

HTML dışa aktarımı görselleri veri adresi olarak gömer; Markdown dışa aktarımı görselleri `.md` dosyasının yanındaki `Görseller/` klasörüne kopyalar (macOS davranışı). Pencere kapanırken bekleyen kayıt tamamlanır.
Kod bloklarında macOS paletiyle 7 token türü renklendirilir; uyarı, tablo ve tema renkleri macOS referans değerleriyle ölçülür.
Bul vurguları düzenleme sırasında yenilenir; `/` menüsündeki **Tablo** seçeneği macOS gibi satır/sütun sormasıyla tablo ekler.
İçeriğe sağ tıklayınca tema dahil **Görünüm** seçenekleri, hizalama, kopyala/yapıştır, geri al/yinele menüsü açılır; menüler temaya uyumlu, yumuşak geçişli çizilir. Boş satırda Enter yeni bir satır açar, sağ tık yapıştırması imleç konumunu korur. Editörün boş zeminine tıklamak en alta yeni satır açar; var olan satıra tıklamak imleci oraya koyar, yeni satır açmaz. İpucu katmanı ve odak çerçevesi yoktur. Her bloğun solundaki üç nokta tutamacıyla blok sürüklenir, kopyalanır, taşınır veya silinir. Başlık çubuğuna çift tıklamak tam ekranı açar.

## Kısayollar

| Tuş | İşlev |
| --- | --- |
| Ctrl+N | Yeni not |
| Ctrl+S | Kaydet |
| Ctrl+Shift+H | Ana sayfa |
| Ctrl+P | Hızlı Sayfa Bulucu |
| Ctrl+F | Not içinde bul |
| Ctrl+K | Seçili metne bağlantı ekle |
| Ctrl+[ / ] | Önceki / sonraki not |
| Ctrl+Alt+Y | Sayfa geçmişi |
| Ctrl+Alt+S | Kenar paneli |
| Ctrl+Alt+F | Tam Ekran |
| Ctrl+Alt+[ / ] | Bölümü katla / aç |
| Ctrl+Shift+T | Tema değiştir |
| Ctrl+Shift+E | PDF dışa aktar |
| Ctrl+/ | Kısayol listesi |

## Geliştirme notları

`NOTDEFTERI_TEST=1` ile açılışta tüm özellikleri tek tek gezen görsel test sürücüsü
(`assets/js/05-test.js`) etkinleşir. 95 adımın ekran görüntüleri, DOM denetimi ve
kusur raporu için `test\goruntu-test.ps1` dosyasını çalıştırın; ayrıntılar
`test\README.md` ve `test\RAPOR.md` içindedir. çalışma zamanı günlüğü
`%APPDATA%\NotDefteri\hata.log` dosyasındadır.
