# MotoStith

Motocross 2D de físicas (Godot 4.7, GDScript). Offline completo + multijugador online con servidor dedicado. Windows y Android.

## Jugar / desarrollar

```bash
godot --path .                 # abre el juego (menú principal)
godot --path . -- --race       # (debug) entra directo a una carrera
```

Controles PC: W/↑ acelerar · S/↓ frenar/reversa · A/← inclinar atrás · D/→ inclinar adelante · R reiniciar · ESC pausa · F3 depuración.
Android: 4 botones táctiles (acelerar, frenar, atrás, adelante) en horizontal.

## Pruebas

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1 [-Only 15]
```

Headless con tiempo acelerado: física, pistas, guardado, progresión, menús, servidor, salas y carrera online con bots.

## Estructura

`scripts/{core,vehicles,tracks,race,save,progression,multiplayer,ui}` · `data/` (recursos .tres editables;
se regeneran con `tools/generate_content.gd`) · `server/` (despliegue) · `tests/`.

## Exportar

`export_presets.cfg` define Windows, Android (permiso de Internet incluido) y Servidor dedicado Linux.
Necesitas instalar las plantillas de exportación de Godot 4.7.2 y, para Android, el SDK/keystore.
