[CmdletBinding()]
param(
    [string]$Directory = (Join-Path $PSScriptRoot 'videos')
)

$ErrorActionPreference = 'Stop'
$ffmpegRoot = Join-Path $PSScriptRoot 'tools/ffmpeg'
$ffmpeg = Get-ChildItem $ffmpegRoot -Filter ffmpeg.exe -Recurse |
    Select-Object -First 1 -ExpandProperty FullName
$ffprobe = Get-ChildItem $ffmpegRoot -Filter ffprobe.exe -Recurse |
    Select-Object -First 1 -ExpandProperty FullName

if (-not $ffmpeg -or -not $ffprobe) {
    throw 'FFmpeg no está instalado. Ejecuta marketing/setup_ffmpeg.ps1.'
}

$videos = @(Get-ChildItem $Directory -Filter *.mp4 | Sort-Object Name)
if ($videos.Count -eq 0) { throw "No hay videos en $Directory" }

$failed = @()
foreach ($video in $videos) {
    $json = & $ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate `
        -show_entries format=duration -of json $video.FullName | ConvertFrom-Json
    $visual = @($json.streams | Where-Object codec_name -eq 'h264')[0]
    $audio = @($json.streams | Where-Object codec_name -eq 'aac')[0]
    $duration = [double]$json.format.duration
    $valid = $visual.width -eq 1080 -and $visual.height -eq 1920 -and `
        $visual.r_frame_rate -eq '30/1' -and $audio -and `
        $duration -ge 15 -and $duration -le 30

    & $ffmpeg -v error -i $video.FullName -f null NUL
    if ($LASTEXITCODE -ne 0) { $valid = $false }

    $result = if ($valid) { 'OK' } else { 'ERROR' }
    Write-Host ("{0,-5} {1,-40} {2:N2}s  {3}x{4}  {5}" -f `
        $result, $video.Name, $duration, $visual.width, $visual.height, $visual.r_frame_rate)
    if (-not $valid) { $failed += $video.Name }
}

if ($failed.Count -gt 0) {
    throw "Fallaron: $($failed -join ', ')"
}

Write-Host "Verificados: $($videos.Count) videos."
