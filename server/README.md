# Servidor dedicado de MotoStith

El servidor es el mismo proyecto de Godot ejecutado **sin interfaz**. Ningún jugador actúa de servidor.

## Ejecutar (desarrollo)

```bash
godot --headless --path . -- --server --port=24680 --min-players=2 --max-rooms=100
```

Argumentos: `--port` (UDP, por defecto 24680) · `--min-players` (por defecto 2) ·
`--max-rooms` · `--max-connections`.

## Desplegar en un VPS / nube

1. En Godot: Proyecto → Exportar → preset **Servidor dedicado (Linux)** (requiere las plantillas de exportación 4.7.2).
2. Copia `motostith_server.x86_64` al servidor y ábrelo con `--headless -- --server`.
3. Abre el puerto **UDP 24680** en el firewall.
4. En el juego: Multijugador → campo "Servidor" → `IP_O_DOMINIO:24680`.

Sin exportar también sirve: `godot --headless --path /ruta/al/proyecto -- --server`.

## Qué decide el servidor

Salas y códigos (`MX-48291`), lobby, salida sincronizada (reloj del servidor), checkpoints, meta,
tiempo, posiciones, monedas y recompensas. Los clientes simulan su propia moto y el servidor
valida cada reporte (`scripts/multiplayer/server/ServerRace.gd`): velocidad instantánea y media,
desplazamiento, terreno, reloj, orden de checkpoints, reaparición. Con 8 infracciones en 10 s el
jugador queda descalificado. Online todos usan la moto base (sin mejoras) para ser justo.

## Limitaciones conocidas

- Sin cuentas: la identidad es un id local; no hay reconexión a carrera en curso (la arquitectura
  guarda `session_token` y `RECONNECT_WINDOW_S` para añadirla).
- Un cliente que modifica sus propias estadísticas (p. ej. torque) puede ganar algo de velocidad dentro de los
  límites plausibles que el servidor acepta; en pruebas la ventaja máxima fue ~28 %. Es el coste de simular la
  física en el cliente; la solución completa es re-simular en el servidor.
- La simulación de física es del cliente (no determinista entre dispositivos); el servidor valida
  plausibilidad, no re-simula.
