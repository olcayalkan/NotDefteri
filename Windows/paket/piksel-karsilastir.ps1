param(
  [Parameter(Mandatory = $true)][string]$Referans,
  [Parameter(Mandatory = $true)][string]$Aday,
  [int]$Esik = 8,
  [double]$Oran = 0.01,
  [string]$Cikti
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $Referans)) { throw "Reference path not found: $Referans" }
if (-not (Test-Path $Aday)) { throw "Candidate path not found: $Aday" }

$refKok = (Resolve-Path $Referans).Path.TrimEnd('\', '/')
$adayKok = (Resolve-Path $Aday).Path.TrimEnd('\', '/')
$ciktiKlasor = if ($Cikti) { $Cikti } else { Join-Path $PSScriptRoot 'cikti\piksel' }
New-Item -ItemType Directory -Path $ciktiKlasor -Force | Out-Null

$uygun = @('.png', '.jpg', '.jpeg', '.bmp')
$refDosyalari = Get-ChildItem -Path $refKok -Recurse -File | Where-Object { $uygun -contains $_.Extension.ToLowerInvariant() }
$sonuclar = @()
$karsilastirilan = 0
$kusurlu = 0

foreach ($ref in $refDosyalari) {
  $goreli = $ref.FullName.Substring($refKok.Length).TrimStart('\', '/')
  $adayDosya = Join-Path $adayKok $goreli
  if (-not (Test-Path $adayDosya)) {
    $bulunan = Get-ChildItem -Path $adayKok -Recurse -File -Filter $ref.Name | Select-Object -First 1
    if ($bulunan) { $adayDosya = $bulunan.FullName }
  }
  if (-not (Test-Path $adayDosya)) {
    $sonuclar += [pscustomobject]@{
      dosya = $goreli
      durum = 'Eksik'
      farkliPiksel = 0
      farkOrani = 1
      ortalamaFark = 0
      enBuyukFark = 0
    }
    $kusurlu++
    continue
  }

  $bmp1 = $null
  $bmp2 = $null
  try {
    $bmp1 = [Drawing.Bitmap]::FromFile($ref.FullName)
    $bmp2 = [Drawing.Bitmap]::FromFile($adayDosya)
    if ($bmp1.Width -ne $bmp2.Width -or $bmp1.Height -ne $bmp2.Height) {
      $sonuclar += [pscustomobject]@{
        dosya = $goreli
        durum = 'Boyut farkli'
        farkliPiksel = [math]::Max($bmp1.Width, $bmp2.Width) * [math]::Max($bmp1.Height, $bmp2.Height)
        farkOrani = 1
        ortalamaFark = 0
        enBuyukFark = 0
      }
      $kusurlu++
      continue
    }

    $karsilastirilan++
    $toplam = 0.0
    $farkli = 0
    $enBuyuk = 0
    $pikselSayisi = $bmp1.Width * $bmp1.Height
    for ($y = 0; $y -lt $bmp1.Height; $y++) {
      for ($x = 0; $x -lt $bmp1.Width; $x++) {
        $p1 = $bmp1.GetPixel($x, $y)
        $p2 = $bmp2.GetPixel($x, $y)
        $f = [math]::Max(
          [math]::Abs([int]$p1.R - [int]$p2.R),
          [math]::Max([math]::Abs([int]$p1.G - [int]$p2.G), [math]::Abs([int]$p1.B - [int]$p2.B)))
        if ($f -gt $Esik) { $farkli++ }
        if ($f -gt $enBuyuk) { $enBuyuk = $f }
        $toplam += $f
      }
    }
    $oranFark = if ($pikselSayisi) { $farkli / [double]$pikselSayisi } else { 0 }
    $durum = if ($oranFark -le $Oran) { 'Tamam' } else { 'Fark' }
    if ($durum -ne 'Tamam') { $kusurlu++ }
    $sonuclar += [pscustomobject]@{
      dosya = $goreli
      durum = $durum
      farkliPiksel = $farkli
      farkOrani = [math]::Round($oranFark, 5)
      ortalamaFark = [math]::Round($toplam / [math]::Max(1, $pikselSayisi), 3)
      enBuyukFark = $enBuyuk
    }
  }
  finally {
    if ($bmp1) { $bmp1.Dispose() }
    if ($bmp2) { $bmp2.Dispose() }
  }
}

$ozet = [ordered]@{
  referans = $refKok
  aday = $adayKok
  esik = $Esik
  izinVerilenOran = $Oran
  karsilastirilan = $karsilastirilan
  kusurlu = $kusurlu
  sonuclar = $sonuclar
}
$json = Join-Path $ciktiKlasor 'rapor.json'
$ozet | ConvertTo-Json -Depth 6 | Set-Content -Path $json -Encoding UTF8

$md = Join-Path $ciktiKlasor 'rapor.md'
$satirlar = @('# Piksel karsilastirma', '', "- Referans: $refKok", "- Aday: $adayKok", "- Esik: $Esik", "- IzVerilen oran: $Oran", "- Karsilastirilan: $karsilastirilan", "- Kusurlu: $kusurlu", '', '| Dosya | Durum | Fark orani | Ortalama | En buyuk |', '| --- | --- | ---: | ---: | ---: |')
foreach ($s in $sonuclar) {
  $satirlar += "| $($s.dosya) | $($s.durum) | $($s.farkOrani) | $($s.ortalamaFark) | $($s.enBuyukFark) |"
}
$satirlar | Set-Content -Path $md -Encoding UTF8

Write-Host "Piksel raporu: $md"
Write-Host "Karsilastirilan: $karsilastirilan, kusurlu: $kusurlu"
