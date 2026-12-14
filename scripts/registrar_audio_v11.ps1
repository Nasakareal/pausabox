$ErrorActionPreference = 'Stop'
$pubspec = Join-Path (Get-Location).Path 'pubspec.yaml'
$catAudio = Join-Path (Get-Location).Path 'assets\audio\meowdoku\cat_place.wav'
if (-not (Test-Path -LiteralPath $pubspec)) {
    throw 'Ejecuta este comando dentro de C:\Users\naasa\pausabox.'
}
if (-not (Test-Path -LiteralPath $catAudio)) {
    throw 'No se encontro assets\audio\meowdoku\cat_place.wav. Descomprime la version 11 primero.'
}
$content = [System.IO.File]::ReadAllText($pubspec)
if ($content -notmatch '(?m)^[ \t]*-[ \t]*assets/audio/meowdoku/[ \t]*(?=\r?$)') {
    $match = [System.Text.RegularExpressions.Regex]::Match($content, '(?m)^([ \t]*)-[ \t]*assets/audio/[ \t]*(?=\r?$)')
    if (-not $match.Success) {
        throw 'No se encontro assets/audio/ en pubspec.yaml.'
    }
    $lineBreak = "`n"
    if ($content.Contains("`r`n")) { $lineBreak = "`r`n" }
    $insertion = $match.Value + $lineBreak + $match.Groups[1].Value + '- assets/audio/meowdoku/'
    $content = $content.Substring(0, $match.Index) + $insertion + $content.Substring($match.Index + $match.Length)
    [System.IO.File]::WriteAllText($pubspec, $content, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host 'Carpeta de efectos de Meowdoku registrada en pubspec.yaml.'
} else {
    Write-Host 'Los efectos de Meowdoku ya estan registrados.'
}
if (-not (Test-Path -LiteralPath (Join-Path (Get-Location).Path 'assets\audio\meowdoku\track_01.wav'))) {
    Write-Host 'Advertencia: falta el WAV del lapiz. Copia track_01.wav a assets\audio\meowdoku\ para oir las X.'
}
Write-Host 'La carpeta assets\audio conserva los MP3 y el resto de tus efectos.'
