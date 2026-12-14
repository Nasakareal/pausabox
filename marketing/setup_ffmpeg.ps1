$ErrorActionPreference = 'Stop'
$destination = Join-Path $PSScriptRoot 'tools'
$zip = Join-Path $destination 'ffmpeg.zip'
New-Item -ItemType Directory -Force $destination | Out-Null
curl.exe -L --fail --retry 3 -o $zip 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip'
Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $destination 'ffmpeg') -Force
Get-ChildItem (Join-Path $destination 'ffmpeg') -Filter ffmpeg.exe -Recurse |
    Select-Object -First 1 -ExpandProperty FullName

