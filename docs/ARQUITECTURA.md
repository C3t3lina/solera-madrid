# Arquitectura

SOLERA separa datos, reglas y escena. La escena construye mallas y lee input. Las reglas viven en autoloads y en clases `RefCounted` que los tests crean sin dibujar la ciudad.

## Autoloads

| Nombre | Papel |
| --- | --- |
| `EventBus` | Señales (delito, dinero, misión, aviso, disparo). |
| `InputSetup` | Acciones de teclado y mando. |
| `GameData` | Carga los JSON. `num("wanted.sight_range")` lee la dificultad. |
| `GameClock` | Hora. Avanza según `world.json` y se puede congelar en capturas y tests. |
| `Economy` | Saldo, libro de movimientos, formato `S 1.250`. |
| `Wanted` | Nivel 0–5, delitos, decaimiento si nadie ve al jugador. |
| `MissionManager` | Estados de encargo y `tick(delta, contexto)`. |
| `SaveGame` | Versión de partida y `migrate()`. |
| `GraphicsSettings` | Presets y overrides del viewport y del entorno. |
| `GameFlow` | Pausa, muerte y detención. |

El orden importa: `GameData` arranca antes que quien lee JSON.

## Clases puras

- `CityLayout` — solares, calzadas, distritos, marcadores.
- `RoadGraph` — grafo y A* para la Guardia.
- `TrafficPilot` — seguimiento de bucles. Dirección positiva = izquierda.
- `PedestrianBrain`, `PoliceBrain` — deciden; el nodo solo se mueve.
- `WitnessQuery` — radio de testigos y si un coche de encargo es un robo.
- `ScheduleBook` — franjas, también las que cruzan la medianoche.
- `MeshFactory`, `MaterialLibrary`, `Humanoid`, `CityBuilder` — presentación.

## Cómo se añade un encargo

1. Un marcador con `id` y `position` en `data/city_layout.json`.
2. Una fila en `data/missions.json` (`deliver_vehicle` o `reach_point`) que apunte a ese `marker` y a un `giver` que exista en `characters.json`.
3. El faro y el minimapa leen `MissionManager.active_marker_positions()`. No hace falta un script nuevo.
4. Un test llama a `MissionManager.tick` con un contexto falso.

Para un tipo nuevo, añade una rama en `MissionManager.tick` y un test. No metas la regla en la escena.

## Cómo se añade un distrito o una calle

Calles en `roads`, manzanas en `blocks`, huecos (plaza, parque) en `clearings`. `CityLayout.building_lots` recorta solares y el test `solares_fuera_de_calzada` debe seguir en verde. El tráfico nuevo es otro bucle en `traffic_loops`.

## Cómo se añade un vehículo

Una entrada en `data/vehicles.json` (nombre) y, si cambia el rendimiento, números en `difficulty.json`. La escena `car.tscn` lee `model_id` y `role` (`parked`, `traffic`, `mission`, `police`). Entrar y salir pasa por `can_enter` / `enter` / `leave`.

## Guardado

`save_version` actual: **3**. Campos: dinero, libro, búsqueda, hora, misiones, pose del jugador (posición, vida, munición, arma, aire), la jornada (hambre, energía, aseo, ánimo, enseres, canon pendiente) y el trato (puntuación por id de personaje).

Para la versión 2: en `SaveGame.migrate`, si `version < 2`, rellena los campos nuevos y sube `CURRENT_VERSION`. Añade un test con un JSON viejo. No borres el camino desde la versión 0.

La dificultad no se guarda: siempre manda `difficulty.json`. Los gráficos van aparte, en `user://solera_graphics.cfg`.

## Capas de física

1 mundo, 2 jugador, 3 vehículos, 4 personajes, 5 aceras y plazas (solo las pisan las personas). El coche usa el motor de Godot (`GodotPhysics3D`), no Jolt: `VehicleBody3D` depende de él.

## Gráficos

`GraphicsSettings.apply_current` escribe escala, FSR 1/2, MSAA, FXAA o TAA, SSAO, SSR, glow, niebla y sombras. En `--headless` no toca el viewport, pero el diccionario del preset sí se puede testear.

### Dirección artística

`data/visual_style.json` reúne paleta, luz, posprocesado y medidas del HUD. `VisualStyle` lo lee y fabrica las cajas `StyleBoxFlat`. Nada de ese archivo cambia reglas del juego.

- **Luz.** `DayCycle` y `DayNight` toman de ahí la inclinación del sol, el relleno, el cielo nocturno y la gradación. Los perfiles sin niebla volumétrica usan niebla de profundidad.
- **Posprocesado.** `scripts/world/post_process.gd` (capa 5, bajo el HUD) mueve `hilo_active` de 0 a 1 en `shaders/post_process.gdshader`.
- **HILO.** `scripts/ui/hilo_link.gd` lee `Hilo.aim_at` y dibuja la línea y la tarjeta. No ejecuta acciones.
- **Móvil.** `GraphicsSettings.adapt` apaga SSAO, SSIL, SSR, SDFGI, niebla volumétrica, TAA y FSR si el renderizador es Mobile. En iOS y Android se arranca con el preset `mobile`.

## Personas

Todas pasan por `Humanoid.build`, que devuelve un `NpcRealistic` (`scenes/npc/npc_realistic.tscn`).

- **Animación.** `AnimationBaker` convierte los clips CC0 a cada esqueleto una sola vez al cargar. Después los mueve un `AnimationTree` nativo. `Move` es un `BlendSpace2D`: X es el giro e Y la velocidad. Los estados y clips están en `data/character_animations.json`.
- **Mirada.** `NpcAttention` elige el punto y `HeadLookModifier` gira cuello y cabeza. Ruido, testigo, víctima, coche y jugador tienen prioridad y alcance en el mismo JSON.
- **Piel.** `SkinMaterials` aplica `skin_realistic.gdshader` a las superficies cuyo material contiene «skin», «face» o «eye».
- **Multitud.** `CrowdLodManager` asigna el nivel: hasta 15 m, completo; hasta 40 m, sin blendshapes ni mirada; más lejos, simplificado. El perfil `mobile` es más estricto.

### Cómo se añade un modelo realista

1. Importa el `.glb` con un `BoneMap` de `SkeletonProfileHumanoid`, **Rest Fixer** activado y *Generate LODs*.
2. Añade una fila a `models` en `data/character_models.json`:

```json
{"id": "vecina_01", "path": "res://assets/models/characters/real/vecina_01.glb", "adult": true, "presents": "woman", "height": 1.68, "license": "CC0-1.0", "author": "Autor", "source": "https://..."}
```

3. Pon `"model": "vecina_01"` en una paleta de `crowd.json` o en un personaje. Sin licencia, autor, fuente o `adult: true` no se carga y se usa el cuerpo CC0.
4. Los blendshapes se buscan por nombre en `expressions` (nombres ARKit incluidos).

### Parejas

`PairScene.start(a, b, PairScene.KISS)` o `PairScene.INTIMATE`. Solo adultos. La segunda funde a negro y emite `blackout`. `cancel()` devuelve cuerpos, cámara y luz. Todavía no hay ninguna acción del jugador que la inicie.

## Víctimas, testigos y respuesta

`EventBus.casualty` avisa de cada persona que cae. `ResponseDirector` cuenta con `CasualtyLedger` y aplica el escalón de `difficulty.json#response.tiers`: por golpe (`min_burst`, dentro de `burst_window_seconds`) o por racha (`min_streak`). El escalón pone el suelo y el techo de `Wanted`, y la dotación de `PoliceDirector`.

Si un adulto ve la caída, grita, la cámara gira hacia él y acuden los servicios de `difficulty.json#witness.arrivals`, distintos de día y de noche.

## Fauna

`Animal` (`scripts/animals/animal.gd`) con estados `IDLE`, `FORAGE`, `WALK` y `FLEE`. Las especies están en `data/animals.json`. Ninguna aparece mientras no tenga modelo con licencia, autor y fuente.
