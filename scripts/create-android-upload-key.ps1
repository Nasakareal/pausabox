$ErrorActionPreference = "Stop"

$androidDirectory = Join-Path $PSScriptRoot "..\android"
$keystorePath = Join-Path $androidDirectory "app\upload-keystore.jks"
$propertiesPath = Join-Path $androidDirectory "key.properties"

if ((Test-Path -LiteralPath $keystorePath) -or (Test-Path -LiteralPath $propertiesPath)) {
    throw "La clave o key.properties ya existe. No se sobrescribio ningun archivo."
}

$passwordBytes = New-Object byte[] 24
[System.Security.Cryptography.RandomNumberGenerator]::Fill($passwordBytes)
$password = [Convert]::ToBase64String($passwordBytes)

$keytool = Get-Command keytool -ErrorAction Stop
$arguments = @(
    "-genkeypair",
    "-v",
    "-keystore", $keystorePath,
    "-storetype", "JKS",
    "-keyalg", "RSA",
    "-keysize", "2048",
    "-validity", "10000",
    "-alias", "upload",
    "-storepass", $password,
    "-keypass", $password,
    "-dname", "CN=PausaBox, OU=Mobile, O=PausaBox, L=Morelia, ST=Michoacan, C=MX"
)

& $keytool.Source @arguments | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "keytool no pudo generar la clave de subida."
}

$properties = @(
    "storePassword=$password",
    "keyPassword=$password",
    "keyAlias=upload",
    "storeFile=upload-keystore.jks"
)
[System.IO.File]::WriteAllLines($propertiesPath, $properties, [System.Text.UTF8Encoding]::new($false))

Write-Output "Clave de subida y key.properties creados correctamente."
