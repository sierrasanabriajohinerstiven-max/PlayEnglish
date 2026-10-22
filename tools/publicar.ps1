# Empaqueta MotoStith para producción: exporta Windows, Android y el servidor Linux,
# prepara la carpeta web/ con las descargas y, con -Subir, la sube al servidor por SSH.
#
# Uso:
#   powershell -File tools/publicar.ps1                         # solo empaqueta en build/
#   powershell -File tools/publicar.ps1 -Subir -Usuario ubuntu  # además sube e instala en el servidor
#
# Para el APK firmado hace falta el keystore: C:\Users\Stiven\keystores\LEEME-motostith-keystore.txt
param(
    [switch]$Subir,
    [string]$Usuario = "root",
    [string]$Servidor = "motostith.newonline.digital",
    [string]$Clave = "$env:USERPROFILE\.ssh\johiner_ed25519",
    [switch]$SinAndroid
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$godot = (Get-Content "$root\tools\godot_path.txt" -Raw).Trim()
$version = ((Select-String -Path "$root\export_presets.cfg" -Pattern '^version/name="(.+)"').Matches[0].Groups[1].Value)
$build = "$root\build"
New-Item -ItemType Directory -Force "$build\windows", "$build\android", "$build\server", "$build\web\downloads" | Out-Null

function Exportar($preset, $ruta) {
    Write-Host "== Exportando $preset"
    & $godot --headless --path $root --export-release $preset $ruta 2>&1 | Select-String "ERROR|error:|FATAL|failed|No se pudo" | Out-Host
    if (-not (Test-Path $ruta)) { throw "No se generó $ruta" }
}

# Refresca la caché de clases antes de exportar.
& $godot --headless --path $root --import --quit *> $null

Exportar "Windows Desktop" "$build\windows\MotoStith.exe"
Exportar "Servidor dedicado (Linux)" "$build\server\motostith_server.x86_64"

# Versión web (modo individual): se publica en /jugar/.
if (Test-Path "$build\web\jugar") { Remove-Item -Recurse -Force "$build\web\jugar" }
New-Item -ItemType Directory -Force "$build\web\jugar" | Out-Null
Exportar "Web" "$build\web\jugar\index.html"

$info = [ordered]@{ version = $version }
$zip = "$build\web\downloads\MotoStith-Windows.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path "$build\windows\*" -DestinationPath $zip
$info.windows = @{ size = (Get-Item $zip).Length; sha256 = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() }

if (-not $SinAndroid) {
    $ks = @{}
    foreach ($l in Get-Content "C:\Users\Stiven\keystores\LEEME-motostith-keystore.txt") {
        $i = $l.IndexOf("=")   # no sirve ConvertFrom-StringData: las rutas llevan "\"
        if ($i -gt 0) { $ks[$l.Substring(0, $i)] = $l.Substring($i + 1) }
    }
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $ks.keystore
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $ks.alias
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $ks.password
    Exportar "Android" "$build\android\MotoStith.apk"
    Copy-Item "$build\android\MotoStith.apk" "$build\web\downloads\MotoStith.apk" -Force
    $apk = "$build\web\downloads\MotoStith.apk"
    $info.android = @{ size = (Get-Item $apk).Length; sha256 = (Get-FileHash $apk -Algorithm SHA256).Hash.ToLower() }
}

[IO.File]::WriteAllText("$build\web\downloads\info.json", ($info | ConvertTo-Json -Depth 3), (New-Object Text.UTF8Encoding($false)))   # sin BOM
Copy-Item "$root\web\index.html" "$build\web\index.html" -Force
Write-Host "Paquete listo en $build"

if ($Subir) {
    $dest = "$Usuario@$Servidor"
    $ssh = @("-i", $Clave, "-o", "StrictHostKeyChecking=yes")
    Write-Host "== Subiendo a $dest"
    & ssh @ssh $dest "rm -rf /tmp/motostith-subida && mkdir -p /tmp/motostith-subida"
    & scp @ssh -r "$build\web" "$build\server\motostith_server.x86_64" "$root\server\deploy\motostith-server.service" "$root\server\deploy\instalar.sh" "$root\server\deploy\nginx-motostith.conf" "${dest}:/tmp/motostith-subida/"
    & ssh @ssh $dest "bash /tmp/motostith-subida/instalar.sh"
}
