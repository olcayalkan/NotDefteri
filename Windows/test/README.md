# Windows görsel test paketi

Uygulamanın her özelliğini tek tek gezdirir, her adımda uygulama penceresinin ekran görüntüsünü alır ve DOM ölçümleriyle görsel kusurları denetler.

## Çalıştırma

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File goruntu-test.ps1 -Release
```

Derlemeyi atlamak için `-DerlemeYok` ekleyin. Varsayılan debug sürümü için `-Release` kullanmayın.

Koşucu şunları yapar:

- `NOTDEFTERI_TEST=1`, `NOTDEFTERI_TEST_DIR=test\cikti` ve izole `NOTDEFTERI_KOK` ile uygulamayı başlatır.
- Her adımın `adim.json` işaretini okur, `cikti\ekranlar\<ad>.png` görüntüsünü kaydeder ve `devam.txt` ile testi sürdürür.
- `tamam.json` gelince `cikti\rapor.json` ve `RAPOR.md` dosyalarını üretir.

## Denetlenenler

58 adım: ana sayfa, kılavuz, yeni sayfa, tüm blok türleri, görsel, biçim çubuğu, bul, içindekiler, `/` menüsü, `[[` bağlantıları, sayfa seçenekleri, ağaç/favoriler, arama, hızlı bulucu, geçmiş, çöp kutusu, dört tema, tam genişlik/küçük yazı, uygulama menüsü, şablon, yeniden adlandırma, kısayollar, panel genişletme/gizleme, dolu ana sayfa ve Markdown dışa aktarma. Ek 37 adım işlev sonuçlarını doğrular: kayıt/adlandırma/görsel yol haritası, taşıma temizliği, Markdown görsel kopyalama, otomatik adlandırma sonrası kimlik güncelleme, boşluklu/özel karakterli görsel yolları, kayıt dönüş değeri, test modu uzantısı, son açılanlar, bul çubuğunu kapatma, kod içi bağlantı koruma, wiki bağlantısı sonrası HTML koruma, koyu tema HTML bağlantı rengi, modal dinleyici temizliği, kod bloğu DOM tekrarı matrisi, yeniden çizim/geri-al/yinele turu, çıktı tekrarı denetimi, satır içi kod matrisi, ortalanmış çok satırlı blok gidiş-dönüşü, tablo hücresi `|` varyasyonları, Markdown kaçış/bağlantı/punto matrisi, çit uzunluğu ve `<center>` sarmalayıcı turu, tablo hizalaması ve boş hücreler, görsel/tablo orta hizası, biçim ve uygulama kısayolları, aktarım adları ve PDF yolu, modal kapatma davranışları, görev kutusu ve uyarı rengi menüsü, Türkçe arama ve tema döngüsü, Markdown gidiş-dönüş idempotence matrisi, breadcrumb tekliği ve ev düğmesi, aynı adlı sayfalar için yol nitelikli bağlantı, hızlı bulucuda bekleyen aramanın klavye ile uygulanması, çoklu görsel yapıştırma ve görsel olmayan dosya bırakma, farklı klasöre taşımada sıra ve hedef klasör görünümü. Toplam 95 adım.

Görsel denetim şunları arar: yatay/dikey taşma, panel/içerik çakışması, ekran dışı başlık, boş ikon, yüklenmeyen görsel, sıfır genişlikte blok, çok küçük buton, kırpılan metin, düşük kontrast ve 9 px altı yazı.

## Çıktılar

- `RAPOR.md` — adım adım sonuçlar ve kusur listesi.
- `cikti\rapor.json` — makine tarafından okunabilir ayrıntı.
- `cikti\ekranlar\*.png` — 95 ekran görüntüsü.
- `cikti\notlar` — izole not kökü ve dışa aktarılan dosya.
