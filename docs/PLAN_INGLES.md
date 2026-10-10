# Plan: MotoStith con inglés

Objetivo: que el motocross 2D enseñe inglés jugando, solo o en la misma red Wi-Fi (con o sin Internet), sin cambiar lo que ya funciona (física base, guardado, servidor).

## Reglas del plan

- Todo en la rama `ingles`; `main` no se toca hasta el pull request.
- Contenido en archivos de datos (`data/`), no en código, para poder ampliarlo.
- Cada fase termina con pruebas en `tests/cases/` y una revisión en Godot 4.7.
- Lo que gana monedas pasa por `RewardCalculator`; online lo valida el servidor.
- Antes de programar pantallas nuevas se aprueban los diseños (imágenes).

## Estado actual (verificado en el código)

- 5 motos (`data/vehicles/`) con potencia, agarre, suspensión, estabilidad y control en el aire.
- 5 terrenos (tierra, hielo, barro, roca, arena) con agarre, resistencia y rebote; 1 pista (`valle_rojo`).
- Carrera con checkpoints, monedas, meta y recompensa por tiempo y puesto.
- Multijugador: ENet (UDP) con servidor dedicado sin pantalla; el cliente escribe `IP:puerto` a mano. No hay descubrimiento en la red local ni forma de crear la partida desde el propio juego.
- No existe tutorial ni sistema de trucos.

## Revisión de la física (para las piruetas)

- La moto es un `RigidBody2D` (chasis) con dos ruedas y suspensión; la física corre a 120 ticks por segundo.
- Todo son fuerzas y torques (`VehiclePhysics`): motor, freno, inclinación y resistencia. Nada mueve posiciones a mano.
- La inclinación en el aire usa `air_lean_accel` y se limita con `max_spin_speed` (12 rad/s), por lo que un giro completo es posible pero lento en motos pesadas.
- `VehiclePhysics.airborne` ya indica cuándo no hay contacto; sirve como inicio y fin de una pirueta.
- `CrashDetector` marca caída si el piloto toca el suelo, si la moto queda boca abajo 0.7 s o si queda atascada. Un giro mal aterrizado ya cuenta como caída.
- El cliente envía al servidor posición, rotación, velocidad y el indicador de aire a 20 Hz. Con eso el servidor puede acumular el giro por su cuenta y no confiar en puntos enviados por el cliente.
- El servidor limita la velocidad a 1.35 veces la `max_speed` de la moto y su promedio a 0.90. El nitro debe quedar dentro de ese margen o el servidor tiene que saber que está activo.

## Decisiones tomadas con Cristian

- Las motos existen en todas las cilindradas y la persona elige la que le guste.
- Los mapas están disponibles en todos los niveles de inglés; el nivel cambia palabras, trucos, escasez de monedas y largo de pista.
- Multijugador por la misma Wi-Fi, con o sin Internet.
- Las palabras son las más comunes de cada nivel, en una lista cerrada y preparada de antemano.
- Piruetas dan nitro, monedas, una palabra de elogio en inglés y premios según cuántas se hagan.

## Fase 0: Base

1. Crear la rama `ingles`.
2. Autoload `EnglishManager`: nivel elegido (A1, A2, B1, B2, C1), progreso y palabras vistas.
3. Guardar nivel y vocabulario en `PlayerData` / `SaveManager`.
4. Selector de nivel en el menú y en ajustes.

## Fase 1: Palabras por nivel

- Archivos `data/words/a1`, `a2`, `b1`, `b2`, `c1`: palabra, traducción, categoría y nivel mínimo.
- Solo las palabras más comunes de cada nivel, en una lista cerrada y revisada.
- Primera entrega: unas 5 palabras listas por nivel para probar, que luego se amplían.
- Una palabra puede repetirse en niveles superiores (por ejemplo `apple` en A1 y de ahí hacia arriba), pero las del nivel alto no aparecen en los bajos.
- La longitud de la palabra y el tiempo para ordenarla suben con el nivel.

## Fase 2: Palabra por letras

1. Al iniciar la carrera se elige una palabra del nivel.
2. Las letras aparecen en el camino como recogibles (como `CoinPickup`, con `index` determinista).
3. En la meta, las letras salen desordenadas y la persona las ordena.
4. Acierta: monedas y bonus. Falla: solo unas pocas monedas, nada más.
5. Online: el servidor decide la palabra y valida cuántas letras recogió cada jugador.

## Fase 3: Tutorial

- Pista corta con pasos guiados: acelerar, frenar, inclinar, aterrizar, pirueta, recoger letra, ordenar palabra.
- Instrucciones en español e inglés según el nivel.
- Se ofrece al primer arranque y se puede repetir desde el menú.
- Versión táctil (Android) y de teclado.

## Fase 4: Piruetas

**Detección**
- Se acumula la rotación del chasis mientras la moto está en el aire.
- Giro completo hacia atrás: backflip. Giro completo hacia adelante: frontflip. Se pueden encadenar.
- Cuenta solo si aterriza sin caída (`CrashDetector`).

**Efecto inmediato**
- Backflip: nitro de unos segundos (impulso hacia adelante).
- Frontflip: el mismo nitro más monedas.
- Aparece una palabra de elogio en inglés: `Good`, `Great`, `Awesome`, `Perfect`, y más fuerte según la dificultad de la pirueta y el nivel.

**Premios al terminar la carrera (cantidad de piruetas)**

| Resultado | Piruetas | Premio |
|---|---|---|
| Pierde | Mínimo | Monedas y cosas básicas para las primeras veces |
| Pierde | Más de 5 | Mejores premios |
| Gana | Cualquiera | Un objeto muy bueno para mejorar la moto que quiera, sin importar el nivel |

- Los premios básicos son sencillos y ayudan al principio; no reemplazan ganar.
- Todo vale en todos los modos: entrenamiento, solo y multijugador.
- Online: el servidor suma el giro desde los datos que ya recibe y concede el nitro y los premios; el cliente no envía puntos.
- El nitro respeta el límite de velocidad del servidor.

## Fase 5: Motos

Cada categoría existe en cada cilindrada; la persona elige la combinación.

**Cilindradas (ejemplo):** 80, 125, 250, 450, 650, 800, 1000, 1390 cc.

**Categorías:** Mini, Enduro, Cross, Naked, Deportiva, Superbike.

- La cilindrada fija potencia, velocidad máxima y peso.
- La categoría fija suspensión, agarre, estabilidad, control aéreo y diseño.
- Se generan desde dos tablas (categoría y cilindrada) en vez de escribir 48 motos a mano.
- Campos nuevos en `VehicleData`: `category` y `engine_cc`.
- Precio según cilindrada; selector con filtro por categoría y por cc.
- Online: el servidor valida que la combinación exista y esté desbloqueada.

| Categoría | Carácter |
|---|---|
| Mini | Ligera y fácil |
| Enduro | Mucha suspensión, buena en barro y roca |
| Cross | Salta bien, mucho control aéreo |
| Naked | Equilibrada |
| Deportiva | Rápida y estable, poco agarre fuera de pista |
| Superbike | Máxima potencia, difícil de controlar |

## Fase 6: Biomas y mapas

Todos los mapas están abiertos en todos los niveles. El nivel de inglés ajusta:
- Palabras más difíciles.
- Más y mejores piruetas necesarias para el premio.
- Monedas más escasas.
- Pistas más largas.

| Bioma | Terreno y física |
|---|---|
| Valle (existe) | Tierra y roca |
| Desierto | Arena y dunas |
| Barro / pantano | Poco agarre, mucha resistencia |
| Nieve / hielo | Agarre mínimo, deslizamiento |
| Basurero | Terreno irregular, rebote |
| Luna | Gravedad baja, saltos largos |

- Un `TrackData` por mapa con su paleta, fondo y escenario.
- Gravedad por mapa (campo nuevo).
- Rampas y zonas de turbo como segmentos nuevos.

## Fase 7: Partida en la misma Wi-Fi

- Una persona crea la sala desde su celular o PC: el propio juego hace de servidor (`start_server` ya existe).
- Los demás encuentran la sala solos por la red local (difusión UDP) o escriben la IP que muestra la pantalla.
- Funciona sin Internet: solo hace falta que estén en la misma red, también con el punto de acceso del celular.
- Misma validación del servidor que hoy.
- Pendiente de revisar: firewall de Windows y permisos de red en Android.

## Fase 8: Preguntas, menús y entrega

- Pregunta de 3 opciones al cruzar un checkpoint, sin pausar la moto.
- Quiz de repaso con las palabras vistas.
- Menús y garage en inglés, con el significado.
- Pruebas nuevas, revisión de código muerto y pull request a `main`.

## Orden recomendado

0 -> 1 -> 2 -> 4 -> 5 -> 6 -> 3 -> 7 -> 8.

## Riesgos

- Los trucos online dependen de que el servidor acumule la rotación a 20 Hz; hay que probarlo con latencia.
- El nitro puede romper el equilibrio y el límite de velocidad si no se calibra.
- 48 motos son muchos datos; el equilibrio entre categorías y cilindradas se afina con pruebas.
- El script `tools/run_tests.ps1` falla con rutas con espacios (`NITRO 5`); hay que correr Godot directo o corregir el script.
- Las listas de palabras deben revisarse para que correspondan al nivel real.
