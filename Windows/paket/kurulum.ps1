param(
  [switch]$Release,
  [switch]$DerlemeYok,
  [string]$NotKoklu,
  [string]$KisaYolAdi = 'Not Defteri'
)

$ErrorActionPreference = 'Stop'

$kok = Split-Path -Parent $PSScriptRoot
$uch = 'x86_64-pc-windows-gnu'
$profil = if ($Release) { 'release' } else { 'debug' }
$hedef = Join-Path $kok "target\$uch\$profil"
$exe = Join-Path $hedef 'notdefteri.exe'

$mingwKok = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
$gcc = Get-ChildItem -Path $mingwKok -Recurse -Filter gcc.exe -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match 'mingw64\\bin\\gcc\.exe$' } |
  Select-Object -First 1
if ($gcc) {
  $env:PATH = "$(Split-Path $gcc.FullName -Parent);$env:PATH"
}

if (-not $DerlemeYok) {
  $zincir = '+stable-' + $uch
  $argumanlar = @($zincir, 'build')
  if ($Release) { $argumanlar += '--release' }
  Push-Location $kok
  try {
    & cargo @argumanlar
    if ($LASTEXITCODE -ne 0) { throw "Derleme basarisiz (kod $LASTEXITCODE)." }
  }
  finally { Pop-Location }
}

if (-not (Test-Path $exe)) { throw "$exe bulunamadi. Once derleme calistirin." }

$loader = Get-ChildItem -Path (Join-Path $kok "target\$uch\$profil\build") -Recurse `
  -Filter WebView2Loader.dll -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match '\\x64\\WebView2Loader\.dll$' } |
  Select-Object -First 1
if (-not $loader) { throw 'WebView2Loader.dll bulunamadi.' }
Copy-Item -Force $loader.FullName (Join-Path $hedef 'WebView2Loader.dll')

$webview = $false
$clientId = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
foreach ($kokKayit in @(
  'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients',
  'HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients',
  'HKCU:\SOFTWARE\Microsoft\EdgeUpdate\Clients'
)) {
  if (Test-Path (Join-Path $kokKayit $clientId)) { $webview = $true; break }
}
if (-not $webview) {
  Write-Warning 'WebView2 calisma zamani bulunamadi. https://developer.microsoft.com/microsoft-edge/webview2/ adresinden yukleyin.'
}

$masaustu = [Environment]::GetFolderPath('Desktop')
$baslat = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$shortcutYollari = @(
  (Join-Path $masaustu "$KisaYolAdi.lnk"),
  (Join-Path $baslat "$KisaYolAdi.lnk")
)
$shell = New-Object -ComObject WScript.Shell
foreach ($kisaYol in $shortcutYollari) {
  $k = $shell.CreateShortcut($kisaYol)
  $k.TargetPath = $exe
  $k.WorkingDirectory = $hedef
  $k.IconLocation = "$exe,0"
  $k.Description = 'Not Defteri (Windows)'
  $k.Save()
}

$komutKlasor = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps'
New-Item -ItemType Directory -Path $komutKlasor -Force | Out-Null
$komutDosyasi = Join-Path $komutKlasor 'not.cmd'
$icerik = "@echo off`r`n`"$exe`" %*`r`n"
[IO.File]::WriteAllText($komutDosyasi, $icerik, (New-Object Text.UTF8Encoding($false)))

$ayarKlasor = Join-Path $env:APPDATA 'NotDefteri'
New-Item -ItemType Directory -Path $ayarKlasor -Force | Out-Null
$kayit = [ordered]@{
  exe = $exe
  profil = $profil
  webview = $webview
  kisayollar = $shortcutYollari
  komut = $komutDosyasi
  notKoklu = if ($NotKoklu) { $NotKoklu } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'NotDefteri' }
  tarih = (Get-Date).ToString('o')
}
$kayit | ConvertTo-Json -Depth 4 | Set-Content -Path (Join-Path $ayarKlasor 'kurulum.json') -Encoding UTF8

if ($NotKoklu) {
  [Environment]::SetEnvironmentVariable('NOTDEFTERI_KOK', $NotKoklu, 'User')
}

Write-Host "Kurulum tamam: $exe"
Write-Host "Kisayollar: $($shortcutYollari -join '; ')"
Write-Host "Komut: $komutDosyasi"
