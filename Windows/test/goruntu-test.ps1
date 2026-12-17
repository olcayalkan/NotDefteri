param(
  [string]$CiktiKlasoru = (Join-Path $PSScriptRoot 'cikti'),
  [string]$NotKoklu = (Join-Path $PSScriptRoot 'cikti\notlar'),
  [switch]$Release,
  [switch]$DerlemeYok
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$kok = Split-Path $PSScriptRoot -Parent
$profil = if ($Release) { 'release' } else { 'debug' }
$hedef = Join-Path $kok "target\x86_64-pc-windows-gnu\$profil"
$exe = Join-Path $hedef 'notdefteri.exe'
$ekranlar = Join-Path $CiktiKlasoru 'ekranlar'
$adimDosyasi = Join-Path $CiktiKlasoru 'adim.json'
$devamDosyasi = Join-Path $CiktiKlasoru 'devam.txt'
$tamamDosyasi = Join-Path $CiktiKlasoru 'tamam.json'
$rapor = Join-Path $CiktiKlasoru 'rapor.json'
$gunluk = Join-Path $env:APPDATA 'NotDefteri\hata.log'

if (Test-Path $NotKoklu) { Remove-Item -Recurse -Force $NotKoklu }
New-Item -ItemType Directory -Force -Path $CiktiKlasoru, $ekranlar, $NotKoklu | Out-Null
foreach ($d in @($adimDosyasi, $devamDosyasi, $tamamDosyasi, $rapor)) {
  if (Test-Path $d) { Remove-Item -Force $d }
}
Get-ChildItem -Path $ekranlar -Filter '*.png' -ErrorAction SilentlyContinue | Remove-Item -Force
if (Test-Path $gunluk) { Clear-Content $gunluk }

if (-not $DerlemeYok) {
  $mingw = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\BrechtSanders.WinLibs.MCF.UCRT_Microsoft.Winget.Source_8wekyb3d8bbwe\mingw64\bin'
  $env:PATH = "$mingw;$env:PATH"
  Push-Location $kok
  try {
    & cargo +stable-x86_64-pc-windows-gnu build $(if ($Release) { '--release' }) 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Derleme başarısız.' }
  }
  finally { Pop-Location }
}

$loader = Get-ChildItem -Path (Join-Path $kok "target\x86_64-pc-windows-gnu\$profil\build") -Recurse `
  -Filter WebView2Loader.dll -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match '\\x64\\WebView2Loader\.dll$' } | Select-Object -First 1
if ($loader) { Copy-Item -Force $loader.FullName (Join-Path $hedef 'WebView2Loader.dll') }
if (-not (Test-Path $exe)) { throw "$exe bulunamadı." }

Add-Type @'
using System;
using System.Runtime.InteropServices;
public class NdPencere {
  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int n);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
}
'@

$env:NOTDEFTERI_TEST = '1'
$env:NOTDEFTERI_TEST_DIR = $CiktiKlasoru
$env:NOTDEFTERI_KOK = $NotKoklu
Get-Process notdefteri -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 300
$proc = Start-Process -FilePath $exe -PassThru
$sonuclar = [System.Collections.Generic.List[object]]::new()
$baslangic = Get-Date
$sonAdim = ''
$sonIlerleme = Get-Date

while ($true) {
  if ((Get-Date) - $baslangic -gt [TimeSpan]::FromMinutes(5)) {
    Write-Warning 'Zaman aşımı: test 5 dakikada tamamlanmadı.'
    break
  }
  if ($proc.HasExited) {
    Write-Warning "Uygulama beklenmedik şekilde kapandı (kod $($proc.ExitCode))."
    break
  }
  if (Test-Path $tamamDosyasi) { break }
  if (-not (Test-Path $adimDosyasi)) {
    if ((Get-Date) - $sonIlerleme -gt [TimeSpan]::FromSeconds(20)) {
      Write-Warning 'Adım zaman aşımı; devam sinyali gönderildi.'
      Set-Content -Path $devamDosyasi -Value '1' -Encoding ASCII
      Start-Sleep -Milliseconds 300
      Remove-Item -Force $devamDosyasi -ErrorAction SilentlyContinue
      $sonIlerleme = Get-Date
    }
    Start-Sleep -Milliseconds 120
    continue
  }
  $sonIlerleme = Get-Date

  $bilgi = Get-Content $adimDosyasi -Raw -Encoding UTF8 | ConvertFrom-Json
  $ad = $bilgi.ad
  Remove-Item -Force $adimDosyasi
  if ($ad -eq 'TAMAM') {
    Set-Content -Path $devamDosyasi -Value '1' -Encoding ASCII
    break
  }

  $proc.Refresh()
  $hwnd = $proc.MainWindowHandle
  if ($hwnd -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 200; $proc.Refresh(); $hwnd = $proc.MainWindowHandle }
  $dosya = Join-Path $ekranlar ("{0}.png" -f $ad)

  if ($hwnd -ne [IntPtr]::Zero) {
    [NdPencere]::ShowWindow($hwnd, 9) | Out-Null
    [NdPencere]::SetForegroundWindow($hwnd) | Out-Null
    try { (New-Object -ComObject WScript.Shell).AppActivate($proc.Id) | Out-Null } catch {}
    Start-Sleep -Milliseconds 350
    $r = New-Object NdPencere+RECT
    if ([NdPencere]::GetWindowRect($hwnd, [ref]$r)) {
      $w = $r.Right - $r.Left
      $h = $r.Bottom - $r.Top
      if ($w -gt 0 -and $h -gt 0) {
        $bmp = New-Object System.Drawing.Bitmap($w, $h)
        $gfx = [System.Drawing.Graphics]::FromImage($bmp)
        $gfx.CopyFromScreen($r.Left, $r.Top, 0, 0, $bmp.Size)
        $bmp.Save($dosya, [System.Drawing.Imaging.ImageFormat]::Png)
        $gfx.Dispose(); $bmp.Dispose()
      }
    }
  }

  $sonuclar.Add([pscustomobject]@{
    ad = $ad
    aciklama = $bilgi.not
    ekran = (Split-Path $dosya -Leaf)
  }) | Out-Null
  $sonAdim = $ad
  Write-Host ("{0}: {1}" -f $ad, $bilgi.not)
  Set-Content -Path $devamDosyasi -Value '1' -Encoding ASCII
}

Start-Sleep -Milliseconds 400
if (-not $proc.HasExited) {
  try { $proc.CloseMainWindow() | Out-Null } catch {}
  Start-Sleep -Milliseconds 500
  if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
}

$logIcerik = if (Test-Path $gunluk) { Get-Content $gunluk -Encoding UTF8 } else { @() }

# Adım başına görsel denetim sonucunu günlükten eşleştir.
$gorselSonuclar = @{}
foreach ($satir in $logIcerik) {
  if ($satir -match 'GORSEL-(TEMIZ|HATA) \[([^\]]+)\](?:: (.*))?') {
    $gorselSonuclar[$Matches[2]] = [pscustomobject]@{
      durum = $Matches[1].ToLowerInvariant()
      not = $Matches[3]
    }
  }
}
foreach ($sonuc in $sonuclar) {
  $g = $gorselSonuclar[$sonuc.ad]
  $sonuc | Add-Member -NotePropertyName gorsel -NotePropertyValue $(if ($g) { $g.durum } else { 'denetlenmedi' })
  $sonuc | Add-Member -NotePropertyName gorselNot -NotePropertyValue $(if ($g) { $g.not } else { '' })
}

$sorunlar = @($logIcerik | Where-Object {
  $_ -match 'GORSEL-HATA|DENETIM-HATA|— HATA:|promise:|Uncaught|TypeError|ReferenceError|görsel yüklenemedi'
})
$tamamlandi = Test-Path $tamamDosyasi
$raporNesne = [ordered]@{
  tamamlandi = $tamamlandi
  adimSayisi = $sonuclar.Count
  ekranKlasoru = $ekranlar
  sorunSayisi = $sorunlar.Count
  sorunlar = $sorunlar
  adimlar = @($sonuclar)
}
$raporNesne | ConvertTo-Json -Depth 5 | Set-Content -Path $rapor -Encoding UTF8

# İnsan tarafından okunabilir rapor: adım adım durum + bulunan kusurlar.
$md = [System.Text.StringBuilder]::new()
[void]$md.AppendLine('# Windows Görsel Test Raporu')
[void]$md.AppendLine('')
[void]$md.AppendLine(("Çalıştırma: {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
[void]$md.AppendLine(("Tamamlandı: {0} / Adım: {1} / Görsel kusur: {2}" -f $tamamlandi, $sonuclar.Count, $sorunlar.Count))
[void]$md.AppendLine('')
[void]$md.AppendLine('Her adım ayrı bir ekran görüntüsüyle kaydedilir ve DOM ölçümleriyle (taşma, çakışma, boş ikon, yüklenmeyen görsel, düşük kontrast, kırpılan metin) denetlenir.')
[void]$md.AppendLine('')
[void]$md.AppendLine('| # | Adım | Açıklama | Görsel denetim | Ekran |')
[void]$md.AppendLine('| --- | --- | --- | --- | --- |')
for ($i = 0; $i -lt $sonuclar.Count; $i++) {
  $s = $sonuclar[$i]
  $durum = if ($s.gorsel -eq 'temiz') { 'temiz' } elseif ($s.gorselNot) { "**kusur:** $($s.gorselNot)" } else { 'denetlenmedi' }
  [void]$md.AppendLine(("| {0} | {1} | {2} | {3} | [{4}](cikti/ekranlar/{4}) |" -f ($i + 1), $s.ad, $s.aciklama, $durum, $s.ekran))
}
[void]$md.AppendLine('')
if ($sorunlar.Count) {
  [void]$md.AppendLine('## Bulunan kusurlar')
  [void]$md.AppendLine('')
  foreach ($p in $sorunlar) { [void]$md.AppendLine("- $p") }
} else {
  [void]$md.AppendLine('## Bulunan kusurlar')
  [void]$md.AppendLine('')
  [void]$md.AppendLine('Görsel denetimde kusur bulunmadı. Çalışma zamanı hatası kaydedilmedi.')
}
[void]$md.AppendLine('')
[void]$md.AppendLine('## Önceki turlarda bulunup düzeltilen kusurlar')
[void]$md.AppendLine('')
[void]$md.AppendLine('- `nd://dosya/...` görsel alt kaynakları WebView2 tarafından yüklenmiyordu; wry çalışma alanı adresi olan `http://nd.dosya/...` adresine geçirildi.')
[void]$md.AppendLine('- Otomatik testte dışa aktarma dosya diyaloğu bekliyordu; `NOTDEFTERI_TEST` modunda çıktı test köküne yazılıyor.')
[void]$md.AppendLine('- Eşzamanlı IPC çağrıları günlük satırlarını iç içe yazıyordu; günlüğe yazma kilidi eklendi.')
[void]$md.AppendLine('- Çöpten geri yüklenen sayfanın zarfı tam silinmediği için hayalet öğe kalıyordu; `remove_dir_all` kullanıldı.')
[void]$md.AppendLine('- IPC yolları kök dışına çıkabiliyordu; mutlak yol, `..` ve sürücü bileşenleri artık ayıklanıyor.')
[void]$md.AppendLine('- Dış bağlantılar `cmd /C start` ile açılıyordu; URL içindeki kabuk karakterleri komut çalıştırabiliyordu. `explorer` kullanıma geçildi.')
[void]$md.AppendLine('- Tek bir başarısız kayıt kuyruğu kalıcı olarak bozuyordu; kuyruk artık hatadan sonra yeniden çözülüyor.')
[void]$md.AppendLine('- Hızlı kapatma bekleyen kaydı kesiyordu; kapanma isteği kayıt bitene kadar erteleniyor.')
[void]$md.AppendLine('- HTML dışa aktarması uygulamaya özel görsel adresleri içeriyordu; görseller veri adresi olarak gömülüyor.')
[void]$md.AppendLine('- Bul vurguları için CSS kuralı yoktu; vurgular artık görünür.')
[void]$md.AppendLine('- Görsel yüksekliği ve alt metni kaydedilmiyordu; her ikisi de korunuyor.')
[void]$md.AppendLine('- Slash komutu ve sayfa bağlantısı satır içi biçimlendirmeyi siliyordu; biçim korunuyor.')
[void]$md.AppendLine('- Düz metin satır başları yeniden Markdown olarak yorumlanıyordu; kaçış eklendi.')
[void]$md.AppendLine('- Punto ve bölüm katla kısayolları tanıtılıyor ama çalışmıyordu; ikisi de eklendi.')
[void]$md.AppendLine('- macOS deki Markdown olarak kopyala ve Açılışta Ana Sayfa seçenekleri Windows menüsüne eklendi.')
[void]$md.AppendLine('- Tam Ekran komutu vardı ama arayüzden erişilemiyordu; düğme ve Ctrl+Alt+F kısayolu eklendi.')
[void]$md.AppendLine('- Kod blokları düz metin olarak çiziliyordu; macOS 7 token rengi (açık/koyu tema) eklendi ve yazarken korunuyor.')
[void]$md.AppendLine('- HTML uyarı dışa aktarımı ekran tonlarını kullanıyordu; doygun HTML paleti ve .14 dolgu uygulandı.')
[void]$md.AppendLine('- Tablo başlığına CSS yalnızca td seçtiği için renk gelmiyordu; başlık, zebra satırlar ve çizgi macOS metin-rengi alflarına eşitlendi.')
[void]$md.AppendLine('- Bul vurguları düzenlenince görsel olarak kalıyor ama arama durumu sıfırlanıyordu; eşleşmeler yeniden kurulup sonraki/önceki yeniden çalışıyor.')
[void]$md.AppendLine('- macOS / menüsündeki Tablo seçeneği Windows''ta yoktu; satır/sütun sorması, sınır denetimi ve ilk başlık hücresi seçimi eklendi.')
[void]$md.AppendLine('- İçerikte sağ tık yalnızca görsel/uyarı seçeneklerini gösteriyordu; macOS gibi Görünüm alt menüsü (dört tema, küçük yazı, genişlik, punto, tam ekran), hizalama ve düzenleme komutları eklendi.')
[void]$md.AppendLine('- Menüler düz ve temadan kopuktu; temaya uyumlu yarı saydam zemin, yumuşak gölge, alt menü ve ok işaretiyle yeniden biçimlendirildi.')
[void]$md.AppendLine('- Boş satırda Enter görünür boşluk açmıyordu; yeni boş blok ekleniyor ve Markdown içinde tek boşluk olarak saklanıyor.')
[void]$md.AppendLine('- Sağ tık Yapıştır/Kes/Kopyala menü tıklamasıyla odağı kaybettiği için yanlış yere yazıyordu; seçim anında yakalanıp geri kuruluyor.')
[void]$md.AppendLine('- Son açılan kartları, ağaç yaprakları ve araç düğmeleri macOS sembolleriyle uyumlu değildi; doc.text/klasör/kalem/çöp ikonları ve kararlı sayfa renkleri eklendi.')
[void]$md.AppendLine('- Modal düğmeleri hizasız, panel düğmelerindeki simgeler emojiydi; düğmeler sağa hizalandı, tüm simgeler SVG ve ortalandı.')
[void]$md.AppendLine('- "Yazmaya başlayın" ipucu istenmediği için kaldırıldı; editör boş zeminine tıklamak en alta satır açıyor, var olan satıra tıklamak imleci oraya koyuyor.')
[void]$md.AppendLine('- Sürükleyerek seçim yapılırken click olayı boş zemine düştüğü için yeni satır açılıyordu; seçim, sürükleme ve Shift tıklaması artık satır eklemiyor.')
[void]$md.AppendLine('- Düzenlenebilir alanlarda siyah odak çerçevesi görünüyordu; tüm contenteditable alanlarda outline/box-shadow kapatıldı.')
[void]$md.AppendLine('- Blokları sürükleme ve kopyalama için solda üç nokta tutamacı yoktu; tutamak, menü (kopyala/taşı/sil) ve sürükle-sırala eklendi.')
[void]$md.AppendLine('- Başlık çubuğunda çift tık yalnızca küçültüyordu; macOS gibi tam ekran açıyor.')
[void]$md.AppendLine('- Metin içindeki ![alt](yol) görselleri düz bağlantıya dönüşüyordu; ünlem ayırıcı olarak taramaya eklendi.')
[void]$md.AppendLine('- Markdown dışa aktarımında görseller kopyalanmıyordu; macOS gibi .md dosyasının yanındaki Görseller klasörüne yazılıyor.')
[void]$md.AppendLine('- Kayıt kuyruğu sayfa değişince eski durumu yeni sayfaya uyguluyordu; kuyruğa girerken anlık görüntü alınıyor.')
[void]$md.AppendLine('- Ağaçtan adlandırma/taşıma bekleyen kaydı bekliyordu; sıralama güvence altına alındı ve alt sayfa yolları da yenileniyor.')
[void]$md.AppendLine('- Eski Ad.md düzeninde taşıma kardeş notları da sürüklüyordu; yalnızca ilgili dosya ve eki taşınıyor, bağlantılar yeniden yazılıyor.')
[void]$md.AppendLine('- Görsel dosyaları doğrudan yazılıyordu; ikili yazımlar da diske zorlanıp atomik rename ile tamamlanıyor.')
[void]$md.AppendLine('- Bekleyen kaydın otomatik adlandırması sayfa kimliğini değiştirince ağaç işlemleri eski kimliğe gidiyordu; güncel kimlik kullanılıyor.')
[void]$md.AppendLine('- Boşluklu veya kaçışlı görsel yolları Markdown içinde bölünüyor, dışa aktarmada kopyalanmıyordu; yollar kaçışlı yazılıp geri çözülüyor.')
[void]$md.AppendLine('- IPC komut kilidi dosya diyaloğunu da bekletiyordu; kilit yalnızca not kökünü değiştiren komutlarda.')
[void]$md.AppendLine('- Hızlı sayfa geçişinde geç gelen eski yanıt yeni sayfayı geri alıyordu; açılış iptal belirteci eklendi.')
[void]$md.AppendLine('- Arka planda otomatik adlandırılan sayfanın yeni kimliği kayboluyordu; eski->yeni kimlik eşlemesi eklendi.')
[void]$md.AppendLine('- Menüden yeniden adlandırma, görsel ekleme ve sayfa silme işlemleri bekleyen kayıt sırasında yanlış sayfaya uygulanabiliyordu; başlangıç kimliği sabitleniyor.')
[void]$md.AppendLine('- Kayıt promise değeri her zaman boş dönüyordu ve hataları yutuyordu; sonuç kimlik/zaman bilgisi taşıyor, hata durumunda yeniden deneme planlanıyor.')
[void]$md.AppendLine('- Markdown görsel yolu iki kez çözülüyordu; alt metindeki ] ve yoldaki ( ) karakterleri kaçışlanıp geri çözülüyor.')
[void]$md.AppendLine('- Test modunda dışa aktarma dosya adına uzantı iki kez ekleniyordu.')
[void]$md.AppendLine('- Temiz bir notu açmak son açılanlar listesini güncellemiyordu; sayfa komutu listeye ekliyor.')
[void]$md.AppendLine('- Ctrl+K bağlantı penceresi ve sağ tık punto eylemleri seçimi kaybettiği için yanlış yere uygulanıyordu; aralık yakalanıp geri kuruluyor.')
[void]$md.AppendLine('- Saf klasör satırının alt yarısına bırakılan sayfa klasörden önceye gidiyordu; klasör konumu taşıma sırasına işleniyor.')
[void]$md.AppendLine('- Yeniden adlandırma kod blokları ve satır içi code örneklerindeki wiki bağlantılarını da değiştiriyordu; örnekler korunuyor.')
[void]$md.AppendLine('- Ana sayfaya dönünce bul çubuğu açık kalıyordu; kapatılıyor.')
[void]$md.AppendLine('- [[ önerisinden sayfa seçince imleçten sonraki biçimlendirme ve satır kırılmaları düz metne dönüşüyordu; HTML korunuyor.')
[void]$md.AppendLine('- Koyu temada HTML dışa aktarım bağlantıları açık tema rengini kullanıyordu; durum.koyuTema denetleniyor.')
[void]$md.AppendLine('- Modal Katman dış tıklama dinleyicisi her açılışta birikiyordu; kapanışta kaldırılıyor.')
[void]$md.AppendLine('- Kod vurgulayıcı metni hem dogrudan hem token olarak eklediği için kod bloğu DOM icinde iki kez görünüyordu; tek kez ekleniyor.')
[void]$md.AppendLine('- Kod bloku 8 varyasyonda yazma, cok satirli giris, kaydetme ve yeniden acilis asamalarinda birebir denetleniyor; <center> metni ve ic ice cit de dahil.')
[void]$md.AppendLine('- Tema degistirme, dil degistirme, geri al/yinele ve Markdown/HTML ciktilarinda kod iceriginin tekrarlanmadigi denetleniyor.')
[void]$md.AppendLine('- Ortalanmis cok satirli paragraf/alinti/uyari/baslik/madde/gorev yeniden acilista center etiketlerini düz metin olarak gösteriyordu; satir satir sarma ve ortama bayrağı kullanılıyor.')
[void]$md.AppendLine('- Tablo hücresindeki | ayırıcı sanılıp hücre ikiye bölünüyordu; kaçırılmış ayırıcı ve satir içi kod korunuyor.')
[void]$md.AppendLine('- Kod çiti içindeki <center> metni ortalama sarmalayıcısı sanılıyordu; çit içeriği korunuyor.')
[void]$md.AppendLine('- Çift backslash sonrasındaki <center> kaçışlı sanılıyordu; backslash paritesi korunuyor.')
[void]$md.AppendLine('- Satır içi kod ve görsel alt metnindeki <center> sarmalayıcı sanılıyordu; korunuyor.')
[void]$md.AppendLine('- Ham satır ve temizlenmiş satırdaki çit durumu birbirinden ayrılıyordu; tek geçişte çözülüyor.')
[void]$md.AppendLine('- Kapanış çiti uzunluk/info denetimi yapmıyordu; iç çit artık kod verisi olarak kalıyor.')
[void]$md.AppendLine('- Tablo başındaki/sonundaki gerçek boş hücreler atılıyordu; yalnızca yapay parçalar kaldırılıyor.')
[void]$md.AppendLine('- Satır içi kodda backtick kapanışı backslash paritesine takılıyordu; kod içinde parite uygulanmıyor.')
[void]$md.AppendLine('- Satır içi kod sınırlandırıcısı tek/double backtick ile yetersiz kalıyordu; içeriğe göre uzatılıyor.')
[void]$md.AppendLine('- Ortalanmış paragraftaki boş satır blokları ayırıyordu; boş satır korunuyor.')
[void]$md.AppendLine('- </center><br><center> tek satırda satır ayırıcı üretmiyordu; satirlar dizisine yayılıyor.')
[void]$md.AppendLine('- Düz metindeki çıplak https:// bağlantısı tıklanabilir bağlantıya dönüşmüyordu; dönüştürülüyor.')
[void]$md.AppendLine('- Tablo hizalama işaretleri (:---, ---:, :---:) gidiş-dönüşte atılıyordu; korunuyor.')
[void]$md.AppendLine('- Görsel ve tablo bloklarının orta hizası Markdown turunda kayboluyordu; korunuyor.')
[void]$md.AppendLine('- HTML dışa aktarımda görsel, tablo, uyarı, kod ve madde blokları orta hizalamayı yok sayıyordu; uygulanıyor.')
[void]$md.AppendLine('- Düz metindeki çıplak http:// bağlantısı da tıklanabilir bağlantıya dönüştürülüyor.')
[void]$md.AppendLine('- Biçim kısayolları (Ctrl+B/I/E, Ctrl+Alt+H, Ctrl+Shift+X) ve uygulama kısayolları uçtan uca denetleniyor.')
[void]$md.AppendLine('- Dosya adındaki : * ? karakterleri temizleniyor; HTML/Markdown/PDF aktarım yolları denetleniyor.')
[void]$md.AppendLine('- Modal Esc, dış tıklama, ✕ ve üst üste açma davranışları denetleniyor.')
[void]$md.AppendLine('- Görev kutusu ve uyarı rengi menüsü kayıt/yeniden açılışta korunuyor.')
[void]$md.AppendLine('- Türkçe büyük/küçük harf araması, Shift+Enter geri gitmesi ve tema indeksi döngüsü denetleniyor.')
[void]$md.AppendLine('- Markdown gidiş-dönüşü 26 varyasyonda ikinci turda birinciyi değiştiriyordu; çıplak URL dönüşümü bağlantı metninin içinde yeniden çalıştırılmıyor.')
[void]$md.AppendLine('- Breadcrumb açık sayfayı iki kez gösteriyor, son düğme ve ⌂ tıklaması işlevsizdi; sunucu zinciri tek sayfayı taşıyor, ev düğmesi ana sayfaya dönüyor.')
[void]$md.AppendLine('- Aynı adlı sayfalar için "Bağlantıyı kopyala" belirsiz [[ad]] üretiyordu; yol nitelikli bağlantı ve pano hata bildirimi eklendi.')
[void]$md.AppendLine('- Hızlı bulucuda 140 ms gecikme dolmadan Enter/ok tuşları eski sonuçları kullanıyordu; bekleyen arama klavye eylemi öncesi uygulanıyor.')
[void]$md.AppendLine('- Birden fazla görsel yapıştırıldığında ikincisi notun başına gidiyordu; ekleme konumu bir kez alınıp sırayla ilerletiliyor.')
[void]$md.AppendLine('- Görsel olmayan dosya editöre bırakıldığında WebView2 dosyayı açmaya çalışıyordu; drop olayı artık iptal ediliyor.')
[void]$md.AppendLine('- Sayfa değişirken görsel kaydı tamamlanınca "Görsel eklendi" yanlış bildiriliyordu; eklenmediği açıkça bildiriliyor.')
[void]$md.AppendLine('- Kod Kopyala düğmesi pano hatalarını yutuyordu ve navigator.clipboard yoksa sessizce çalışmıyordu; hata bildiriliyor.')
[void]$md.AppendLine('- Geçmişte geciken gecmisOku yanıtları silinmiş sürümü geri getiriyordu; seçim belirteci eski yanıtları iptal ediyor.')
[void]$md.AppendLine('- Farklı klasöre taşınan sayfanın bırakma konumu kayboluyordu; sıra kaydı hedef klasöre yazılıyor, hedef klasör açılıyor.')
[void]$md.AppendLine('')
[void]$md.AppendLine('Günlük: `%APPDATA%\NotDefteri\hata.log` — Ayrıntılı veri: `cikti/rapor.json`')
$mdRapor = Join-Path $PSScriptRoot 'RAPOR.md'
$md.ToString() | Set-Content -Path $mdRapor -Encoding UTF8

Write-Host ("Ekran görüntüsü: {0}" -f $ekranlar)
Write-Host ("Rapor: {0}" -f $rapor)
Write-Host ("Özet rapor: {0}" -f $mdRapor)
Write-Host ("Son adım: {0}" -f $sonAdim)
Write-Host ("Tamamlandı: {0} / Kusur: {1}" -f $tamamlandi, $sorunlar.Count)
