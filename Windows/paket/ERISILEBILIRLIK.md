# Erişilebilirlik denetimi

Bu dosya Windows paketinin erişilebilirlik kontrol listesidir. macOS hattından
bağımsız olarak `Windows\paket\denetim.cmd -Tur Erisilebilirlik` komutuyla
otomatik rapor üretilir.

## Otomatik denetim ne yapar

- Uygulamayı test köküyle başlatır; kullanıcı notlarına dokunmaz.
- UIAutomation kontrol görünümünde en fazla 600 düğüm gezer.
- Adı boş kalan Button/Hyperlink/Edit/ListItem/MenuItem/TabItem kontrollerini
  raporlar.
- `assets/index.html` içinde `<title>` ve `aria-label`/`title` işaretlerini arar.
- CSS dosyalarında `focus-visible` ve `forced-colors` kurallarını arar.

Rapor: `Windows\paket\cikti\denetim\erisilebilirlik.json`.

## Elle kontrol listesi

| Kontrol | Beklenen |
| --- | --- |
| Tab sırası | Başlık, araç çubuğu, editör, alt bilgi sırayla gezilebilir |
| Ctrl+F | Bul çubuğu açılır, Enter/Shift+Enter sonraki/önceki sonuç |
| Ctrl+K | Seçili metin bağlantıya dönüşür; diyalogdan Esc ile çıkılır |
| Ctrl+B / Ctrl+I / Ctrl+Shift+X | Biçimler uygulanır |
| Ctrl+[ / Ctrl+] | Önceki/sonraki not açılır |
| Ctrl+Shift+H | Ana sayfaya dönüş, bul çubuğu kapanır |
| Sağ tık | Yapıştır/Kes/Kopyala ve Görünüm alt menüsü klavyeyle gezilebilir |
| Ekran okuyucu | Düğmelerin adı duyulur; ikon düğmelerinde `title` veya `aria-label` vardır |
| Yüksek kontrast | Windows Yüksek Kontrast modunda metin ve kenarlıklar görünür |

## Bilinen sınırlar

- UIAutomation yalnızca WebView2'nin sunduğu ağacı görür; tarayıcı içi özel
  canvas içeriği burada görünmeyebilir.
- `forced-colors` için özel CSS kuralı şu an yoktur; otomatik rapor bunu
  eksik olarak işaretler. Yüksek kontrast desteği Windows tema ayarlarına bağlıdır.
- Ağaç ve favors satırlarının tam klavyeyle taşınması için sürükle-bırak
  işlemi fareye bağımlıdır; klavye alternatifi henüz eklenmedi.
- Ekran okuyucu ile uzun oturum testi (Narrator/NVDA) elle yapılmalıdır.

## Önerilen iyileştirmeler

1. `assets/css` altına `@media (forced-colors: active)` kuralı eklemek.
2. İkon düğmelerine görünmez etiket (`aria-label`) eklemek.
3. Ağaç satırları için taşıma kısayolları eklemek.
4. WebView2 ilk boyama süresini ayrı bir performans sayacıyla ölçmek.
