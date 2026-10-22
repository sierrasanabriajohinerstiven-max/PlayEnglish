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

## Realismo (caídas, daños y agua)

- **Piloto con física** (`RiderRagdoll`): al caerse sale despedido y rueda por el suelo; la moto sigue por su cuenta.
- **Daño** (`BikeCondition`): los golpes acumulan daño, suciedad y sangre; la moto sigue funcionando. (Las piezas ya no se desprenden: eso solo pasaba con el dibujo antiguo.)
- **Barro y sangre**: la moto y el piloto se ensucian; la sangre se puede desactivar en Ajustes ("Efectos de sangre").
- **Agua** (`WaterPool`, `VehiclePhysics`): olas simuladas, estela, arrastre cuadrático, golpe de entrada y aquaplaning.
- **Meta**: tras cruzarla la cámara se queda quieta y la moto sigue rodando y frena sola (sin muro cercano).
- Todo es estético o local: el servidor no cambia (las reglas y la validación son las mismas).

Herramientas de desarrollo (solo builds de depuración, tras `--`): `--crash-at=S`, `--cond=daño,barro,sangre`, `--at-x=PX`,
`--jitter`, `--no-interp`. `--near-finish` y `--online=…` guardan en un perfil aparte y no tocan el real.

## Estructura

`scripts/{core,vehicles,tracks,race,save,progression,multiplayer,ui}` · `data/` (recursos .tres editables;
se regeneran con `tools/generate_content.gd`) · `server/` (despliegue) · `tests/`.

## Exportar

`export_presets.cfg` define Windows, Android (permiso de Internet incluido) y Servidor dedicado Linux.
Necesitas instalar las plantillas de exportación de Godot 4.7.2 y, para Android, el SDK/keystore.
