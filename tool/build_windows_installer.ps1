param(
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$candidates = @(
  (Get-Command iscc.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source),
  (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
  (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
  (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
)
$iscc = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if (-not $iscc) {
  throw 'Inno Setup 6 not found. Install it with: winget install -e --id JRSoftware.InnoSetup'
}

if (-not $SkipBuild) {
  if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter not found on PATH.'
  }
  Write-Host 'Cleaning previous build...'
  flutter clean
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  flutter pub get
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  Write-Host 'Building Windows release...'
  flutter build windows --release
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host 'Compiling installer...'
& $iscc (Join-Path $root 'installer\NitroTorrent.iss')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$installer = Join-Path $root 'build\installer\NitroTorrent-Setup.exe'
Write-Host "Installer: $installer"
