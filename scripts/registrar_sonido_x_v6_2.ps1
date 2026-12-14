$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$pubspec = Join-Path $root 'pubspec.yaml'
$wav = Join-Path $root 'assets\audio\meowdoku\track_01.wav'
if (-not (Test-Path -LiteralPath $pubspec)) {
    throw 'No se encontro pubspec.yaml. Ejecuta el script dentro de la carpeta del proyecto pausabox.'
}
if (-not (Test-Path -LiteralPath $wav)) {
    throw 'Falta assets\audio\meowdoku\track_01.wav. Coloca ahi tu archivo WAV antes de continuar.'
}
$content = [System.IO.File]::ReadAllText($pubspec)
if ($content -notmatch '(?m)^[ \t]*-[ \t]*assets/audio/meowdoku/[ \t]*(?=\r?$)') {
    $match = [System.Text.RegularExpressions.Regex]::Match($content, '(?m)^([ \t]*)-[ \t]*assets/audio/[ \t]*(?=\r?$)')
    if (-not $match.Success) {
        throw 'No se encontro - assets/audio/ en pubspec.yaml. Agrega manualmente - assets/audio/meowdoku/ bajo flutter/assets.'
    }
    $indent = $match.Groups[1].Value
    $lineBreak = "`n"
    if ($content.Contains("`r`n")) { $lineBreak = "`r`n" }
    $insertion = $match.Value + $lineBreak + $indent + '- assets/audio/meowdoku/'
    $content = $content.Substring(0, $match.Index) + $insertion + $content.Substring($match.Index + $match.Length)
    [System.IO.File]::WriteAllText($pubspec, $content, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host 'Sonido X registrado en pubspec.yaml sin modificar otras dependencias.'
} else {
    Write-Host 'La carpeta de sonido X ya estaba registrada.'
}
Write-Host 'Archivo WAV encontrado y listo para flutter pub get.'
