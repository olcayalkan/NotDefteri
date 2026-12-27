param(
  [ValidateSet('Performans', 'Erisilebilirlik')]
  [string]$Tur = 'Performans',
  [int]$Saniye = 5,
  [switch]$Release
)

$ErrorActionPreference = 'Stop'

$kok = Split-Path -Parent $PSScriptRoot
$uch = 'x86_64-pc-windows-gnu'
$releaseExe = Join-Path $kok "target\$uch\release\notdefteri.exe"
$debugExe = Join-Path $kok "target\$uch\debug\notdefteri.exe"
$exe = if ($Release) { $releaseExe } elseif (Test-Path $releaseExe) { $releaseExe } else { $debugExe }
if (-not (Test-Path $exe)) { throw "Executable not found: $exe" }

$ciktiKlasor = Join-Path $PSScriptRoot 'cikti\denetim'
New-Item -ItemType Directory -Path $ciktiKlasor -Force | Out-Null
$testKlasor = Join-Path $ciktiKlasor 'calisma'
New-Item -ItemType Directory -Path $testKlasor -Force | Out-Null

$envOnce = @{
  NOTDEFTERI_TEST = $env:NOTDEFTERI_TEST
  NOTDEFTERI_TEST_DIR = $env:NOTDEFTERI_TEST_DIR
  NOTDEFTERI_KOK = $env:NOTDEFTERI_KOK
}
$env:NOTDEFTERI_TEST = '1'
$env:NOTDEFTERI_TEST_DIR = $testKlasor
$env:NOTDEFTERI_KOK = (Join-Path $testKlasor 'notlar')

$Sure = [Diagnostics.Stopwatch]::StartNew()
$islem = $null
$rapor = $null

try {
  $islem = Start-Process -FilePath $exe -PassThru
  if ($Tur -eq 'Performans') {
    while (-not $islem.Responding -and $Sure.Elapsed.TotalSeconds -lt 10) {
      Start-Sleep -Milliseconds 100
      $islem.Refresh()
    }
    $acilisMs = [math]::Round($Sure.Elapsed.TotalMilliseconds, 1)

    $ornekler = @()
    $adet = [math]::Max(1, $Saniye * 5)
    for ($i = 0; $i -lt $adet; $i++) {
      Start-Sleep -Milliseconds 200
      if ($islem.HasExited) { break }
      $islem.Refresh()
      $ornekler += [pscustomobject]@{
        anMs = [math]::Round($Sure.Elapsed.TotalMilliseconds, 0)
        calismaSetiMB = [math]::Round($islem.WorkingSet64 / 1MB, 2)
        ozelMB = [math]::Round($islem.PrivateMemorySize64 / 1MB, 2)
        cpuMs = [math]::Round($islem.TotalProcessorTime.TotalMilliseconds, 1)
      }
    }
    $rapor = [ordered]@{
      tur = 'Performans'
      exe = $exe
      acilisMs = $acilisMs
      ornekSayisi = $ornekler.Count
      ortalamaCalismaSetiMB = if ($ornekler.Count) { [math]::Round(($ornekler | Measure-Object calismaSetiMB -Average).Average, 2) } else { 0 }
      enYuksekCalismaSetiMB = if ($ornekler.Count) { [math]::Round(($ornekler | Measure-Object calismaSetiMB -Maximum).Maximum, 2) } else { 0 }
      ortalamaOzelMB = if ($ornekler.Count) { [math]::Round(($ornekler | Measure-Object ozelMB -Average).Average, 2) } else { 0 }
      cpuMs = if ($ornekler.Count) { $ornekler[-1].cpuMs } else { 0 }
      not = 'Bu olcum process yanit suresidir; WebView2 ilk boyama suresini icermez.'
      ornekler = $ornekler
    }
  }
  else {
    Start-Sleep -Milliseconds 800
    $uyari = @()
    $dugumSayisi = 0
    $isimsiz = @()
    try {
      Add-Type -AssemblyName UIAutomationClient -ErrorAction Stop
      Add-Type -AssemblyName UIAutomationTypes -ErrorAction Stop
      $kokAga = [System.Windows.Automation.AutomationElement]::RootElement
      $kosul = New-Object System.Windows.Automation.PropertyCondition(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty, $islem.Id)
      $pencere = $kokAga.FindFirst([System.Windows.Automation.TreeScope]::Children, $kosul)
      if (-not $pencere) {
        $uyari += 'UIAutomation ana pencereyi bulamadi; statik denetime dusuldu.'
      }
      else {
        $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
        $kuyruk = New-Object 'System.Collections.Generic.Queue[object]'
        $kuyruk.Enqueue($pencere)
        $adlandirilmasiGereken = @('Button', 'Hyperlink', 'Edit', 'ListItem', 'MenuItem', 'TabItem')
        while ($kuyruk.Count -gt 0 -and $dugumSayisi -lt 600) {
          $dugum = $kuyruk.Dequeue()
          $dugumSayisi++
          $bilgi = $dugum.Current
          $turAdi = $bilgi.ControlType.ProgrammaticName
          $kisaTuru = if ($turAdi -match 'ControlType\.(\w+)') { $Matches[1] } else { $turAdi }
          if ($adlandirilmasiGereken -contains $kisaTuru -and [string]::IsNullOrWhiteSpace($bilgi.Name)) {
            $isimsiz += "$kisaTuru : $($bilgi.AutomationId)"
          }
          try {
            $child = $walker.GetFirstChild($dugum)
            while ($child) {
              $kuyruk.Enqueue($child)
              $child = $walker.GetNextSibling($child)
            }
          }
          catch { $uyari += 'UIAutomation agac gezinmesi kismen kesildi.' }
        }
      }
    }
    catch {
      $uyari += "UIAutomation kullanilamadi: $($_.Exception.Message)"
    }

    $statik = @()
    $index = Join-Path $kok 'assets\index.html'
    $cssKlasor = Join-Path $kok 'assets\css'
    $cssDosyalari = Get-ChildItem -LiteralPath $cssKlasor -Recurse -File -Filter *.css -ErrorAction SilentlyContinue
    $statik += [pscustomobject]@{ kontrol = 'HTML title'; tamam = [bool](Select-String -LiteralPath $index -Pattern '<title>' -Quiet) }
    $statik += [pscustomobject]@{ kontrol = 'Focus-visible CSS'; tamam = [bool]($cssDosyalari | Select-String -Pattern 'focus-visible' -Quiet) }
    $statik += [pscustomobject]@{ kontrol = 'Forced-colors CSS'; tamam = [bool]($cssDosyalari | Select-String -Pattern 'forced-colors' -Quiet) }
    $statik += [pscustomobject]@{ kontrol = 'ARIA label or title in markup'; tamam = [bool](Select-String -LiteralPath $index -Pattern 'aria-label|title=' -Quiet) }

    $rapor = [ordered]@{
      tur = 'Erisilebilirlik'
      exe = $exe
      uiAutomationDugumSayisi = $dugumSayisi
      isimsizKontroller = $isimsiz
      statikKontroller = $statik
      uyari = $uyari
      not = 'Ekran okuyucu ile elle denetim hala gereklidir; bu rapor yalnizca UIA ve statik isaretleri kontrol eder.'
    }
  }
}
finally {
  if ($islem -and -not $islem.HasExited) { Stop-Process -Id $islem.Id -Force -ErrorAction SilentlyContinue }
  foreach ($anahtar in $envOnce.Keys) {
    $deger = $envOnce[$anahtar]
    if ($null -eq $deger) { Remove-Item "env:$anahtar" -ErrorAction SilentlyContinue }
    else { Set-Item "env:$anahtar" $deger }
  }
}

if (-not $rapor) { throw 'Rapor olusturulamadi.' }
$dosyaAdi = if ($Tur -eq 'Performans') { 'performans.json' } else { 'erisilebilirlik.json' }
$dosya = Join-Path $ciktiKlasor $dosyaAdi
$rapor | ConvertTo-Json -Depth 6 | Set-Content -Path $dosya -Encoding UTF8
Write-Host "Denetim raporu: $dosya"
if ($Tur -eq 'Performans') {
  Write-Host "Acilis: $($rapor.acilisMs) ms, ortalama bellek: $($rapor.ortalamaCalismaSetiMB) MB"
}
else {
  Write-Host "UIA dugum: $($rapor.uiAutomationDugumSayisi), isimsiz kontrol: $($rapor.isimsizKontroller.Count)"
}
