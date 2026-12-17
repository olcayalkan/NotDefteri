param(
  [switch]$Release,
  [switch]$DerlemeYok,
  [string]$Cikti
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
    if ($LASTEXITCODE -ne 0) { throw "Build failed (code $LASTEXITCODE)." }
  }
  finally { Pop-Location }
}

if (-not (Test-Path $exe)) { throw "Missing executable: $exe" }

$loader = Get-ChildItem -Path (Join-Path $kok "target\$uch\$profil\build") -Recurse `
  -Filter WebView2Loader.dll -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match '\\x64\\WebView2Loader\.dll$' } |
  Select-Object -First 1
if (-not $loader) { throw 'WebView2Loader.dll not found.' }

$ciktiKlasor = if ($Cikti) { $Cikti } else { Join-Path $PSScriptRoot 'cikti' }
New-Item -ItemType Directory -Path $ciktiKlasor -Force | Out-Null
$staging = Join-Path $ciktiKlasor 'staging-NotDefteri-Windows'
if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
New-Item -ItemType Directory -Path $staging -Force | Out-Null

Copy-Item -Force $exe (Join-Path $staging 'notdefteri.exe')
Copy-Item -Force $loader.FullName (Join-Path $staging 'WebView2Loader.dll')
Copy-Item -Recurse -Force (Join-Path $kok 'assets') (Join-Path $staging 'assets')

$baslatici = "@echo off`r`nsetlocal`r`n`"%~dp0notdefteri.exe`" %*`r`nendlocal`r`n"
[IO.File]::WriteAllText((Join-Path $staging 'calistir.cmd'), $baslatici, (New-Object Text.UTF8Encoding($false)))

$kullanici = @"
# Not Defteri - Tasinabilir Windows Paketi

1. `calistir.cmd` dosyasina cift tiklayin veya komut satirinda `calistir.cmd` yazin.
2. WebView2 calisma zamani yoksa https://developer.microsoft.com/microsoft-edge/webview2/ adresinden yukleyin.
3. Notlar varsayilan olarak `%USERPROFILE%\Documents\NotDefteri` altinda tutulur.
4. Farkli bir not koku icin `NOTDEFTERI_KOK` ortam degiskenini ayarlayin.

Bu paket macOS uretim hattindan bagimsizdir; `Sources/` klasorlerini icermez.
"@
[IO.File]::WriteAllText((Join-Path $staging 'KULLANIM.md'), $kullanici, (New-Object Text.UTF8Encoding($false)))

$zip = Join-Path $ciktiKlasor 'NotDefteri-Windows.zip'
if (Test-Path $zip) { Remove-Item -Force $zip }
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zip -CompressionLevel Optimal
Remove-Item -Recurse -Force $staging

$boyut = [math]::Round((Get-Item $zip).Length / 1MB, 2)
Write-Host "Paket hazir: $zip ($boyut MB)"
Write-Host "Icerik: notdefteri.exe, WebView2Loader.dll, assets/, calistir.cmd, KULLANIM.md"
