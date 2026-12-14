[CmdletBinding()]
param(
    [string]$Game,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$marketing = $PSScriptRoot
$ffmpeg = Get-ChildItem (Join-Path $marketing 'tools/ffmpeg') -Filter ffmpeg.exe -Recurse |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $ffmpeg) {
    throw 'FFmpeg no está instalado. Ejecuta marketing/setup_ffmpeg.ps1.'
}

$config = Get-Content (Join-Path $marketing 'ads.json') -Raw | ConvertFrom-Json
$logo = Join-Path $root 'assets/illustrations/app_icon.png'
$font = 'C\:/Windows/Fonts/arialbd.ttf'
$audioDir = Join-Path $marketing 'work/audio'
$videoDir = Join-Path $marketing 'videos'
New-Item -ItemType Directory -Force $audioDir, $videoDir | Out-Null

function Get-Look([string]$name) {
    switch ($name) {
        'vivid' { 'eq=saturation=1.10:contrast=1.04' }
        'punch' { 'eq=saturation=0.95:contrast=1.12' }
        default { 'eq=saturation=1.02:brightness=0.01:contrast=1.03' }
    }
}

function Ensure-OriginalAudio([int]$number, [double]$duration) {
    $audio = Join-Path $audioDir ("original_{0}_{1}.wav" -f $number, ([int][math]::Ceiling($duration)))
    if ((Test-Path $audio) -and -not $Force) { return $audio }
    $base = @(110, 130, 147)[$number - 1]
    $lead = @(440, 520, 587)[$number - 1]
    $audioFilter = "[0:a]tremolo=f=4:d=0.82,volume=0.12[a0];[1:a]tremolo=f=8:d=0.72,volume=0.045[a1];[a0][a1]amix=inputs=2:normalize=0,afade=t=in:st=0:d=0.2,afade=t=out:st=$($duration-0.35):d=0.35,alimiter=limit=0.85[a]"
    & $ffmpeg -hide_banner -loglevel error -y `
        -f lavfi -i "sine=frequency=$base`:duration=$duration`:sample_rate=48000" `
        -f lavfi -i "sine=frequency=$lead`:duration=$duration`:sample_rate=48000" `
        -filter_complex $audioFilter -map '[a]' -c:a pcm_s16le $audio
    if ($LASTEXITCODE -ne 0) { throw "No se pudo generar audio $number" }
    return $audio
}

$games = @($config.games)
if ($Game) { $games = @($games | Where-Object id -eq $Game) }
if ($games.Count -eq 0) { throw "No existe el juego '$Game' en marketing/ads.json" }

foreach ($gameConfig in $games) {
    $source = Join-Path $marketing $gameConfig.source
    if (-not (Test-Path $source)) { throw "Falta la captura $source" }
    $gameplay = [double]$gameConfig.gameplaySeconds
    $endcard = [double]$gameConfig.endcardSeconds
    $total = $gameplay + $endcard
    $index = 0
    foreach ($variant in $gameConfig.variants) {
        $index++
        $output = Join-Path $videoDir ("{0}_{1:d2}_{2}.mp4" -f $gameConfig.id, $index, $variant.slug)
        if ((Test-Path $output) -and -not $Force) {
            Write-Host "Ya existe: $output"
            continue
        }
        $audio = Ensure-OriginalAudio ([int]$variant.music) $total
        $look = Get-Look $variant.look
        $midStart = [math]::Min(4.0, $gameplay * 0.36)
        $midEnd = [math]::Min($gameplay - 0.6, $midStart + 2.8)
        $midSettle = $midStart + 0.3
        $hookFont = if ($variant.hook.Length -gt 24) { 50 } elseif ($variant.hook.Length -gt 20) { 56 } else { 68 }
        $midFont = if ($variant.mid.Length -gt 24) { 40 } elseif ($variant.mid.Length -gt 20) { 44 } else { 48 }
        $fadeOut = $gameplay - 0.25
        $endTitleY = 900
        $filter = @"
[0:v]trim=duration=$gameplay,setpts=PTS-STARTPTS,fps=30,crop=1080:1920:0:240,$look,fade=t=in:st=0:d=0.2,fade=t=out:st=$fadeOut`:d=0.25,tpad=stop_mode=clone:stop_duration=$endcard,
drawtext=fontfile='$font':text='$($variant.hook)':fontcolor=white:fontsize=$hookFont`:borderw=3:bordercolor=0x091427:x=(w-text_w)/2:y='if(lt(t,0.35),90-(0.35-t)*500,90)':box=1:boxcolor=0x091427@0.82:boxborderw=24:enable='between(t,0,2.05)',
drawtext=fontfile='$font':text='$($variant.mid)':fontcolor=white:fontsize=$midFont`:borderw=3:bordercolor=0x091427:x=(w-text_w)/2:y='if(lt(t,$midSettle),1580-($midSettle-t)*500,1580)':box=1:boxcolor=0x6655C8@0.88:boxborderw=20:enable='between(t,$midStart,$midEnd)',
drawbox=x=0:y=0:w=iw:h=ih:color=0x091427@1:t=fill:enable='gte(t,$gameplay)'[base];
[1:v]scale=340:340[logo];
[base][logo]overlay=x=(W-w)/2:y=420:enable='gte(t,$gameplay)'[card];
[card]drawtext=fontfile='$font':text='PAUSABOX':fontcolor=white:fontsize=88:x=(w-text_w)/2:y=790:enable='gte(t,$gameplay)',
drawtext=fontfile='$font':text='$($gameConfig.title)':fontcolor=0xFFCD75:fontsize=54:x=(w-text_w)/2:y=$endTitleY`:enable='gte(t,$gameplay)',
drawtext=fontfile='$font':text='DESCARGA GRATIS':fontcolor=white:fontsize=64:x=(w-text_w)/2:y=1110:box=1:boxcolor=0x6655C8@1:boxborderw=24:enable='gte(t,$gameplay)',
drawtext=fontfile='$font':text='EN GOOGLE PLAY':fontcolor=white:fontsize=42:x=(w-text_w)/2:y=1260:enable='gte(t,$gameplay)',
fade=t=out:st=$($total-0.25):d=0.25[v]
"@ -replace "`r|`n", ''
        Write-Host "Renderizando $($gameConfig.id) / $($variant.slug)..."
        & $ffmpeg -hide_banner -loglevel error -y -i $source -loop 1 -i $logo -i $audio `
            -filter_complex $filter -map '[v]' -map '2:a:0' -t $total `
            -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -r 30 `
            -c:a aac -b:a 192k -ar 48000 -movflags +faststart $output
        if ($LASTEXITCODE -ne 0) { throw "Falló el render de $output" }
    }
}

