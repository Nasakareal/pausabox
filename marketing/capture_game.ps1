[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9_-]+$')][string]$Name,
    [ValidateRange(5, 180)][int]$Seconds = 30,
    [string]$Serial = 'emulator-5554'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sdkLine = Get-Content (Join-Path $root 'android/local.properties') |
    Where-Object { $_ -match '^sdk.dir=' } | Select-Object -First 1
$sdk = ($sdkLine -replace '^sdk.dir=', '') -replace '\\\\', '\'
$adb = Join-Path $sdk 'platform-tools/adb.exe'
$env:ADB_VENDOR_KEYS = Join-Path $env:USERPROFILE '.android'
$remote = "/sdcard/${Name}_raw.mp4"
$target = Join-Path $PSScriptRoot "captures/${Name}_raw.mp4"
New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null

Write-Host "Grabando $Seconds s. Juega en el emulador ahora..."
& $adb -s $Serial shell rm -f $remote
& $adb -s $Serial shell screenrecord --bit-rate 16000000 --time-limit $Seconds $remote
if ($LASTEXITCODE -ne 0) { throw 'screenrecord falló' }
& $adb -s $Serial pull $remote $target
Write-Host "Captura guardada en $target"

