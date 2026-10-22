# Configura UNA VEZ el despliegue automático (.github/workflows/desplegar.yml):
#   1. crea una clave SSH propia para GitHub Actions (distinta de la tuya, sin contraseña),
#   2. la autoriza en el servidor (con la opción "restrict": sin terminal ni reenvíos),
#   3. guarda en los "secrets" del repositorio la clave, el servidor, su huella y el keystore de Android.
#
# Requisitos: tener gh instalado y haber hecho  gh auth login  (una vez), y poder entrar al servidor
# con tu clave de siempre (~/.ssh/johiner_ed25519).
#
# Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File tools/configurar_despliegue.ps1
param(
    [string]$Repo = "sierrasanabriajohinerstiven-max/PlayEnglish",
    [string]$Servidor = "motostith.newonline.digital",
    [string]$Usuario = "root",
    [string]$ClaveAdmin = "$env:USERPROFILE\.ssh\johiner_ed25519",
    [string]$Keystore = "C:\Users\Stiven\keystores\motostith-release.keystore",
    [string]$KeystoreLeeme = "C:\Users\Stiven\keystores\LEEME-motostith-keystore.txt"
)
$ErrorActionPreference = "Stop"

gh auth status 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Primero ejecuta:  gh auth login" }

$deploy = "$env:USERPROFILE\.ssh\motostith_deploy"
if (-not (Test-Path $deploy)) {
    ssh-keygen -t ed25519 -N '""' -C "github-actions-motostith" -f $deploy -q
}
$pub = (Get-Content "$deploy.pub" -Raw).Trim()

Write-Host "== Autorizando la clave de despliegue en el servidor"
$linea = "restrict $pub"
$remoto = "grep -qF '$pub' ~/.ssh/authorized_keys || echo '$linea' >> ~/.ssh/authorized_keys"
ssh -i $ClaveAdmin "$Usuario@$Servidor" $remoto

function Guardar-Secreto($nombre, $valor) {
    $tmp = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllText($tmp, $valor, (New-Object Text.UTF8Encoding($false)))
        cmd /c "gh secret set $nombre --repo $Repo < `"$tmp`""
        if ($LASTEXITCODE -ne 0) { throw "No se pudo guardar $nombre" }
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
    Write-Host "   guardado: $nombre"
}

Write-Host "== Guardando secrets en $Repo"
Guardar-Secreto "DEPLOY_SSH_KEY" ((Get-Content $deploy -Raw).Replace("`r`n", "`n"))
Guardar-Secreto "DEPLOY_HOST" $Servidor
# La huella se pide al propio servidor por tu conexión de siempre (más fiable que ssh-keyscan en PowerShell 5.1).
$clavePublica = (ssh -i $ClaveAdmin "$Usuario@$Servidor" "cat /etc/ssh/ssh_host_ed25519_key.pub") -join " "
$partes = $clavePublica.Trim() -split "\s+"
if ($partes.Count -lt 2 -or $partes[0] -ne "ssh-ed25519") { throw "No se pudo leer la huella del servidor" }
$huella = "$Servidor $($partes[0]) $($partes[1])"
Guardar-Secreto "DEPLOY_KNOWN_HOSTS" $huella
Guardar-Secreto "ANDROID_KEYSTORE_B64" ([Convert]::ToBase64String([IO.File]::ReadAllBytes($Keystore)))
$pass = (Get-Content $KeystoreLeeme | Where-Object { $_ -like "password=*" }).Substring(9)
Guardar-Secreto "ANDROID_KEYSTORE_PASSWORD" $pass

Write-Host ""
Write-Host "Listo. Desde ahora, cada push a main que pase las pruebas se publica solo."
Write-Host "Para probarlo ya:  gh workflow run Desplegar --repo $Repo"
