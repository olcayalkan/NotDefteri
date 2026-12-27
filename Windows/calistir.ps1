param(
  [switch]$Release,
  [switch]$DerlemeYok,
  [string]$NotKoklu
)

$ErrorActionPreference = 'Stop'
$kok = $PSScriptRoot
$uch = 'x86_64-pc-windows-gnu'
$profil = if ($Release) { 'release' } else { 'debug' }
$hedef = Join-Path $kok "target\$uch\$profil"

# MinGW bağlayıcısını PATH'e ekle (WinLibs kurulumu).
$mingwKok = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
$gcc = Get-ChildItem -Path $mingwKok -Recurse -Filter gcc.exe -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match 'mingw64\\bin\\gcc\.exe$' } |
  Select-Object -First 1
if ($gcc) {
  $env:PATH = "$(Split-Path $gcc.FullName -Parent);$env:PATH"
}

if ($NotKoklu) {
  $env:NOTDEFTERI_KOK = $NotKoklu
}

if (-not $DerlemeYok) {
  $zincir = '+stable-' + $uch
  $argumanlar = @($zincir, 'build')
  if ($Release) { $argumanlar += '--release' }
  Push-Location $kok
  try {
    & cargo @argumanlar
    if ($LASTEXITCODE -ne 0) { throw "Derleme başarısız (kod $LASTEXITCODE)." }
  }
  finally { Pop-Location }
}

# wry, WebView2Loader.dll'i kendi OUT_DIR'ine koyar; exe'nin yanına kopyala.
$loader = Get-ChildItem -Path (Join-Path $kok "target\$uch\$profil\build") -Recurse `
  -Filter WebView2Loader.dll -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -match '\\x64\\WebView2Loader\.dll$' } |
  Select-Object -First 1
if (-not $loader) { throw 'WebView2Loader.dll bulunamadı.' }
Copy-Item -Force $loader.FullName (Join-Path $hedef 'WebView2Loader.dll')

$exe = Join-Path $hedef 'notdefteri.exe'
if (-not (Test-Path $exe)) { throw "$exe bulunamadı." }
& $exe
