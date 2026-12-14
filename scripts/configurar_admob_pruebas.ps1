$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$android = Join-Path $root 'android\app\src\main\AndroidManifest.xml'
$ios = Join-Path $root 'ios\Runner\Info.plist'
if (-not (Test-Path $android)) { throw 'Ejecuta el script en la carpeta raiz del proyecto pausabox.' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$manifest = [System.IO.File]::ReadAllText($android)
if ($manifest -notmatch 'com\.google\.android\.gms\.ads\.APPLICATION_ID') {
    $m = [regex]::Match($manifest, '<application\b[^>]*>')
    if (-not $m.Success) { throw 'No encontre el elemento application en AndroidManifest.xml' }
    $meta = "`r`n        <meta-data android:name=`"com.google.android.gms.ads.APPLICATION_ID`" android:value=`"ca-app-pub-3940256099942544~3347511713`" />"
    $manifest = $manifest.Insert($m.Index + $m.Length, $meta)
    [System.IO.File]::WriteAllText($android, $manifest, $utf8)
    Write-Host 'Android: App ID de prueba configurado.'
} else {
    Write-Host 'Android: ya existe un App ID; no se modifico.'
}
if (Test-Path $ios) {
    $plist = [System.IO.File]::ReadAllText($ios)
    if ($plist -notmatch '<key>GADApplicationIdentifier</key>') {
        $at = $plist.LastIndexOf('</dict>')
        if ($at -lt 0) { throw 'No encontre el dict final en Info.plist' }
        $entry = "    <key>GADApplicationIdentifier</key>`n    <string>ca-app-pub-3940256099942544~1458002511</string>`n"
        $plist = $plist.Insert($at, $entry)
        [System.IO.File]::WriteAllText($ios, $plist, $utf8)
        Write-Host 'iOS: App ID de prueba configurado.'
    } else {
        Write-Host 'iOS: ya existe un App ID; no se modifico.'
    }
}
