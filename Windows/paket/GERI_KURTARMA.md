# Geri kurtarma

Windows paketi notları ham Markdown olarak saklar. Kurtarma için özel bir veritabanı
veya sunucu gerekmez.

## Nerede ne var

| İçerik | Konum |
| --- | --- |
| Notlar | `%USERPROFILE%\Documents\NotDefteri` (veya `NOTDEFTERI_KOK`) |
| Sayfa gövdesi | `<not-kok>/<klasor>/<sayfa>/index.md` veya eski düzen `<ad>.md` |
| Görseller | Sayfa klasöründeki görseller ve `Görseller/` alt klasörü |
| Sürüm geçmişi | `<sayfa klasörü>/.gecmis/YYYY-MM-DD_HH-mm-ss.md` |
| Ayarlar | `%APPDATA%\NotDefteri\ayarlar.json` |
| Hata günlüğü | `%APPDATA%\NotDefteri\hata.log` |
| Kurulum kaydı | `%APPDATA%\NotDefteri\kurulum.json` |

## Yazım güvenliği

Her kayıt geçici bir dosyaya yazılır, `sync_all()` ile diske zorlanır, eski dosya
`.bak` adına taşınır ve geçici dosya tek `rename` ile hedefe geçer. Yeniden adlandırma
başarısız olursa `.bak` geri getirilir.

Kesinti/normal kapanma sonrası sayfa klasöründe şu kalıntılar görülebilir:

- `.nd-<pid>-<zaman>-<n>.tmp` — yarım kalmış yazım; uygulama bunu okumaz.
- `.nd-<pid>-<zaman>-<n>.bak` — yazımdan önceki dosyanın yedeği.

Bu dosyalar elle silinebilir; uygulama onları kullanmaz. Silmeden önce gerçek
`index.md` ile karşılaştırın.

## Uygulama içinden kurtarma

1. Notu açın.
2. Üstteki **Geçmiş** düğmesiyle sürümleri listeleyin.
3. İstenen sürümü seçip içeriği kopyalayın veya geri yükleyin.

Geçmiş, içerik değiştiyse ve son sürümden en az 10 dakika geçtiyse oluşturulur;
sayfa başına en fazla 50 sürüm tutulur. Aynı içerik tekrar sürüm oluşturmaz.

## Elle kurtarma

1. Uygulamayı kapatın ki arka plandaki kayıt kuyruğu dosyayı yeniden yazmasın.
2. Sayfa klasörünü açın; geçerli `index.md` dosyasını güvenli bir yere kopyalayın.
3. `.gecmis` altındaki en uygun `.md` dosyasını açın.
4. İçeriği `index.md` üzerine kopyalayın (veya yedeği `index.md` olarak kaydedin).
5. Uygulamayı başlatıp notu açın; ardından `Windows\test\goruntu-test.ps1` ile
   işlev denetimini çalıştırın.

Yalnızca `.tmp` dosyası kaldıysa ve `index.md` eksikse, `.tmp` dosyasını metin
düzenleyiciyle açıp içeriği kontrol edin; eksiksizse `index.md` olarak yeniden
adlandırın.

## Çöp kutusu

Silinen sayfalar uygulama içindeki **Çöp kutusu** panelinden geri yüklenebilir.
 `copBosalt` sonrası geri dönüş yoktur; elinizdeki yedek veya `.gecmis` kopyası
son çaredir.

## Kurulumu geri alma

`Windows\paket\kaldir.ps1` yalnızca bu paketin oluşturduğu kısayolları ve
`not.cmd` dosyasını kaldırır. Notları varsayılan olarak korur; `-NotlariSil`
ise notları silmek yerine zaman damgalı bir yedek klasöre taşır.
