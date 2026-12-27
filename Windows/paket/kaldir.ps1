param([switch]$NotlariSil)

$ErrorActionPreference = 'Stop'

$ayarKlasor = Join-Path $env:APPDATA 'NotDefteri'
$kayitDosyasi = Join-Path $ayarKlasor 'kurulum.json'
$kayit = if (Test-Path $kayitDosyasi) { Get-Content -Raw $kayitDosyasi | ConvertFrom-Json } else { $null }

$exe = if ($kayit -and $kayit.exe) { $kayit.exe } else {
  Join-Path (Split-Path -Parent $PSScriptRoot) 'target\x86_64-pc-windows-gnu\release\notdefteri.exe'
}

$shell = New-Object -ComObject WScript.Shell
$kisayollar = if ($kayit -and $kayit.kisayollar) { @($kayit.kisayollar) } else { @(
  (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Not Defteri.lnk'),
  (Join-Path (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs') 'Not Defteri.lnk')
) }
foreach ($kisaYol in $kisayollar) {
  if (-not (Test-Path $kisaYol)) { continue }
  try {
    $hedef = $shell.CreateShortcut($kisaYol).TargetPath
    if ($hedef -and $hedef -eq $exe) { Remove-Item -Force $kisaYol }
  }
  catch { Write-Warning "Kisayol okunamadi: $kisaYol" }
}

$komutDosyasi = if ($kayit -and $kayit.komut) { $kayit.komut } else {
  Join-Path (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps') 'not.cmd'
}
if (Test-Path $komutDosyasi) {
  $icerik = Get-Content -Raw $komutDosyasi
  if ($icerik -and $icerik.Contains($exe)) { Remove-Item -Force $komutDosyasi }
}

if (Test-Path $kayitDosyasi) { Remove-Item -Force $kayitDosyasi }

if ($NotlariSil) {
  $notKok = if ($kayit -and $kayit.notKoklu) { $kayit.notKoklu } else {
    Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'NotDefteri'
  }
  if (Test-Path $notKok) {
    $yedek = "$notKok-yedek-$(Get-Date -Format yyyyMMdd-HHmmss)"
    Move-Item -Path $notKok -Destination $yedek
    Write-Host "Notlar silinmedi; yedeklendi: $yedek"
  }
}
else {
  Write-Host 'Notlar ve ayarlar korundu. Geri kurmak icin kurulum.ps1 dosyasini calistirin.'
}
Write-Host 'Kaldirma tamam.'
