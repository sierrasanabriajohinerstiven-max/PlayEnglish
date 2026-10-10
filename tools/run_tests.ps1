# Ejecuta las pruebas del proyecto en modo headless con tiempo de simulación acelerado.
# Uso:  powershell -File tools/run_tests.ps1 [-Only drive] [-TimeoutSec 300]
param(
    [string]$Only = "",
    [int]$TimeoutSec = 300
)

$root = Split-Path -Parent $PSScriptRoot
$godot = $null
foreach ($name in "godot_console", "godot") {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { $godot = $cmd.Source; break }
}
if (-not $godot) {
    $godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "*win64_console.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godot) { Write-Error "No se encontró Godot (instala con: winget install GodotEngine.GodotEngine)"; exit 2 }

# Refresca la caché de class_name (necesario al añadir scripts nuevos).
& $godot --headless --path "$root" --import --quit *> $null

$out = Join-Path $env:TEMP "motostith_tests.out"
$err = Join-Path $env:TEMP "motostith_tests.err"
$args = @("--headless", "--path", "`"$root`"", "--fixed-fps", "120", "res://tests/TestRunner.tscn")
if ($Only -ne "") { $args += @("--", "--only=$Only") }
$p = Start-Process -FilePath $godot -ArgumentList $args -RedirectStandardOutput $out -RedirectStandardError $err -PassThru -NoNewWindow
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    Stop-Process -Id $p.Id -Force
    Write-Host "TIMEOUT tras $TimeoutSec s"
}
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Get-Content $out -Encoding UTF8
$errText = Get-Content $err -Encoding UTF8 -ErrorAction SilentlyContinue
if ($errText) { Write-Host "--- stderr ---"; $errText }
if (-not $p.HasExited) { exit 3 }
# Un error de script nunca puede pasar por OK.
if ($errText -match "SCRIPT ERROR|Parse Error") { Write-Host "ERRORES DE SCRIPT DETECTADOS"; exit 4 }
exit $p.ExitCode
