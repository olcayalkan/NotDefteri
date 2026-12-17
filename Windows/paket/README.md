# Not Defteri — Windows paketi

Bu klasör, macOS üretim hattından bağımsız olarak Windows sürümünü kurmak,
paketlemek ve doğrulamak için gereken dosyaları içerir. macOS/Linux kaynakları
(`Sources/` veya `Sources/NotDefteriLinux`) kullanılmaz; her şey `Windows/`
ağacının içinde kalır.

## Dosyalar

| Dosya | İşlev |
| --- | --- |
| `kurulum.cmd` / `kurulum.ps1` | Release derlemesi, WebView2 kontrolü, masaüstü/Başlat kısayolu ve `not.cmd` kurulumu |
| `kaldir.cmd` / `kaldir.ps1` | Yalnızca bu paketin oluşturduğu kısayolları ve `not.cmd` dosyasını kaldırır; notlara dokunmaz |
| `paketle.cmd` / `paketle.ps1` | Taşınabilir `NotDefteri-Windows.zip` üretir |
| `denetim.cmd` / `denetim.ps1` | Açılış süresi/bellek örneklemesi ve erişilebilirlik ağacı denetimi |
| `piksel-karsilastir.cmd` / `piksel-karsilastir.ps1` | macOS referans ekran görüntüleriyle Windows ekran görüntülerini piksel piksel karşılaştırır |
| `GERI_KURTARMA.md` | Atomik kayıt, geçmiş ve elle kurtarma yolları |
| `ERISILEBILIRLIK.md` | Klavye/ekran okuyucu kontrol listesi ve bilinen sınırlar |
| `cikti/` | Üretilen zip, denetim raporları ve karşılaştırma sonuçları |

## Hızlı başlangıç

Windows klasöründe komut satırını açın. `.cmd` sarmalayıcıları execution policy
ayarından bağımsız çalışır:

```cmd
paket\kurulum.cmd -Release
```

Kurulum yalnızca kısayolları ve komut sarmalayıcısını oluşturur; uygulamayı
başlatmaz. Çalıştırmak için masaüstündeki **Not Defteri** kısayolunu kullanın
veya `not <dosya>` yazın.

Paketi taşımak için:

```cmd
paket\paketle.cmd -Release
```

Ortaya çıkan zip, `Windows\paket\cikti\NotDefteri-Windows.zip` dosyasıdır.
İçindeki `calistir.cmd` dosyası exe'nin yanında `WebView2Loader.dll` ve
`assets/` klasörünü bekler.

## Doğrulama

```cmd
paket\denetim.cmd -Tur Performans
paket\denetim.cmd -Tur Erisilebilirlik
paket\piksel-karsilastir.cmd -Referans "C:\Ref\macOS" -Aday "Windows\test\cikti\ekranlar"
```

Ayrıntılı işlev/görsel testi için `Windows\test\goruntu-test.ps1` dosyasını
çalıştırmaya devam edin. Paket betikleri o testin yerine geçmez; onu tamamlar.

## Notlar

- Varsayılan not kökü `%USERPROFILE%\Documents\NotDefteri` dizinidir.
- Ayarlar `%APPDATA%\NotDefteri\ayarlar.json`, hata günlüğü
  `%APPDATA%\NotDefteri\hata.log`, kurulum kaydı
  `%APPDATA%\NotDefteri\kurulum.json` içindedir.
- `not.cmd`, `%LOCALAPPDATA%\Microsoft\WindowsApps` klasöründedir ve yalnızca
  bu paketin exe'sini çağırır. Kaldırma betiği imzayı kontrol ederek sadece
  kendi dosyasını siler.
