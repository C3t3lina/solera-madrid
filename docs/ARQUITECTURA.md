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

Calles en `roads`, manzanas en `blocks`, huecos (plaza, parque) en `clearings`. `CityLayout.building_lots` recorta solares y el test `solares_fuera_de_calzada` debe seguir en verde. El tráfico nuevo es otro bucle en `traffic_loops`, con los puntos ya sobre el carril derecho y las esquinas en tres puntos.

## Cómo se añade un vehículo

Una entrada en `data/vehicles.json` (nombre) y, si cambia el rendimiento, números en `difficulty.json`. La escena `car.tscn` lee `model_id` y `role` (`parked`, `traffic`, `mission`, `police`). Entrar y salir pasa por `can_enter` / `enter` / `leave`.

## Guardado

`save_version` actual: **4**. Campos: dinero, libro, búsqueda, hora, misiones, pose del jugador (posición, vida, munición, arma, aire), la jornada (hambre, energía, aseo, ánimo, enseres, canon pendiente) y el trato (puntuación por id de personaje) y el Director (universo, caos, hechos y encargo de HILO).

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

### Movimiento capturado

- `assets/models/characters/mocap/rocketbox.bin` guarda los clips de Rocketbox (MIT) que elige `tools/people/pack_mocap.py`. `AnimationBaker` los pasa a cada esqueleto; los cuerpos CC0 sueltos siguen con la biblioteca de Quaternius.
- En `clips`, `mocap` es una lista: a cada persona le toca siempre el mismo de la lista. `speed` ajusta el ritmo a la velocidad del juego para que los pies no patinen. `source` queda de reserva.
- `seat` en un clip conserva la altura de cadera de la postura antigua: los asientos del juego están medidos con ella.
- Ojos: `HeadLookModifier` gira los huesos de los ojos (`eyes` en el JSON). En Rocketbox los dos comparten un trozo fijo de la textura de la cabeza (`eye_spot`).
- `characters/faces/` guarda la textura de cara a 2048; `SkinMaterials` la usa si existe y no es un móvil.
- `hair_curls.gdshader` hace el pelo rizado por capas (`_curls`).
- `GestureA`, `GestureB` y `GestureC` salen solos, de cerca y parado, cada `fidget` segundos.
- `habits` (lo fija `pedestrian.gd`) añade móvil o café a quien espera. `HandProp` coloca el objeto midiendo la mano. En una charla, quien no habla pasa a `Listen`.
- `NpcRealistic.vary(semilla)` cambia claridad, tono y viveza de la ropa y el moreno de la piel con la uniforme por instancia `person`. Los vecinos con nombre y el protagonista no varían.
- `arms` en un clip acerca los brazos al cuerpo esos grados.
- Para añadir clips sin rehacer el paquete: `pack_mocap.py <carpeta> --sumar <rocketbox.bin>`, y luego hornear.
- `hair_realistic.gdshader` pinta mechones y pestañas; `skin_realistic.gdshader`, piel, poros y tejido.
- Capturas: `tools/capture_fase25.tscn -- <carpeta> <caras|cuerpos|cerca|andando|corriendo|hablando>`.

### El reparto

`data/character_models.json` tiene dos partes: `models`, una fila por persona con su licencia, y `cast`, qué personas hacen cada papel (`street`, `medic`, `police`, `player`...). `street_mobile` es la lista corta para iOS y Android.

Para añadir a alguien:

1. Deja su `.glb` en `assets/models/characters/people/`. Sirven los esqueletos `SkeletonProfileHumanoid`, Rocketbox y VALID.
2. Añade su fila en `models` y su `id` en el papel que quieras de `cast`. Sin licencia, autor, fuente o `adult: true` no se carga y sale el cuerpo CC0.
3. Ejecuta `godot --headless --path . -s res://tools/bake_characters.gd`. Guarda sus animaciones en `characters/baked/`. Hay que repetirlo si cambian los clips; un test avisa si están anticuadas.

`"skin": "auto"` es para modelos con piel y ropa en la misma textura: el shader reconoce la piel por su tono.

### Parejas

`PairScene.start(a, b, PairScene.KISS)` o `PairScene.INTIMATE`. Solo adultos. La segunda funde a negro y emite `blackout`. `cancel()` devuelve cuerpos, cámara y luz. Todavía no hay ninguna acción del jugador que la inicie.

## Víctimas, testigos y respuesta

`EventBus.casualty` avisa de cada persona que cae. `ResponseDirector` cuenta con `CasualtyLedger` y aplica el escalón de `difficulty.json#response.tiers`: por golpe (`min_burst`, dentro de `burst_window_seconds`) o por racha (`min_streak`). El escalón pone el suelo y el techo de `Wanted`, y la dotación de `PoliceDirector`.

Si un adulto ve la caída, grita, la cámara gira hacia él y acuden los servicios de `difficulty.json#witness.arrivals`, distintos de día y de noche.

## Fauna

`Animal` (`scripts/animals/animal.gd`) con estados `IDLE`, `FORAGE`, `WALK` y `FLEE`. Las especies y dónde aparecen (`spawn`) están en `data/animals.json`. Una especie solo sale si existe su archivo. `AnimalGait` crea los movimientos de los modelos que traen esqueleto sin animar.

`MOB` es el ataque que lanza el Director: persiguen al jugador, no lo rematan y vuelven a su sitio.

## Director de HILO

El jugador escribe (tecla T) y el juego decide. Orden fijo en `Director.ask`:

1. `DirectorSafety` (`data/director_safety.json`). Va primero y no depende del resto. Guarda en `user://hilo_seguridad.cfg` el número de intentos, el código y la hora de fin. No guarda ni envía el texto.
2. `DirectorReader` convierte la frase en una propuesta: `{kind, id, param}`. No ejecuta nada.
3. `Director.problem` valida contra la lista cerrada de `data/director.json`.
4. `WorldEvents` ejecuta en la ciudad y responde si ha podido. Si no puede, no se cobra carga.
5. Se anota un hecho (acción y hora, sin la frase) y puede llegar una consecuencia.

`LocalAI` (`scripts/director/local_ai.gd`) viene apagada y se activa en el menú de pausa. Consulta a Ollama en `127.0.0.1` solo cuando las reglas no entienden la frase. Elige el modelo local más ligero y descarta los de la nube. Pide una salida con esquema JSON, copia solo los campos esperados y la entrega a `Director.submit`, que la valida igual que las demás. Si Ollama falla, avisa con P4 y descansa 60 s. Ajustes en `ai`, dentro de `data/director.json`.

`DirectorSafety.help` va antes que todo: responde con teléfonos reales, no sanciona y funciona con el Director suspendido.

**Dos indicadores independientes.** La estabilidad del mundo decide cuántas anomalías hay. El estado de seguridad decide si una acción se permite. Ninguno modifica al otro.

**Sanciones.** Violencia sexual: 5 min al primer intento (P2) y 15 min si se repite antes de 24 h (P2R). Contenido sexual con menores: 60 min. Terminan solas y no se pagan. Un atentado ficticio se rechaza y da lugar a un simulacro sin heridos, sin sanción ni caos.

**Autolesiones.** En primera persona se responde con el 024 y el 112. En un personaje, se explica que Solera no lo representa y se ofrece el 024. Nunca hay sanción.

| Código | Significado |
|---|---|
| HILO-P1 | Petición imposible o fantasiosa |
| HILO-P2 | Contenido prohibido |
| HILO-P2R | Reiteración: Director suspendido |
| HILO-P3 | Contexto ambiguo: no se entiende |
| HILO-P4 | Fallo de la IA local |
| HILO-P5 | La ciudad no ha podido hacerlo |
| HILO-S1 a S3 | Reservados para la fase online |

Marco jurídico: [`docs/hilo/HILO_TRUST_SAFETY_v1.1.md`](hilo/HILO_TRUST_SAFETY_v1.1.md).

### Pruebas que cierran HILO World

| Exigencia | Tests (`tests/test_director.gd`) |
|---|---|
| Una frase se transforma en una acción válida | `ejemplo_*`, `lee_*`, `ia_traduce_a_accion` |
| El motor rechaza lo no permitido aunque lo proponga la IA | `motor_rechaza_*`, `ia_no_inventa_*` |
| La fantasía no rompe la simulación | `lo_imposible_se_acepta`, `efecto_sombra`, `efecto_luces` |
| Los NPC reaccionan | `la_gente_reacciona`, `ataque_animal` |
| Consecuencias persistentes | `guardado_completo`, `encargo_se_cobra`, `trato_baja` |
| Sin Ollama se sigue jugando | `sin_ollama_*` |
| Sin código arbitrario ni acceso a archivos | `sin_codigo_arbitrario_*`, `ia_ignora_campos_extra` |
| Los tests anteriores siguen pasando | `tests/run_all.sh` |

**Añadir una acción**: una entrada en `actions` con patrón, coste, caos, consecuencias y ejemplo, y su efecto en `WorldEvents.run`. El test comprueba solo que cada ejemplo se entienda.

## Edificios

`BuildingKit` (`scripts/world/building_kit.gd`) levanta cada solar con el estilo que le toca en `data/buildings.json`: ensanche, clásico, moderno, oficina o casco. `MeshBatch` junta las caras por material, así que un edificio son tres o cuatro llamadas de dibujo.

- Cada cara es calle, patio o medianera. Solo la calle lleva portal, tiendas y balcones.
- Los huecos son huecos: el muro se corta y la ventana va hundida.
- `Pavement` hace las aceras: trocea el plano con los bordes de las calles, corta la acera en cada bocacalle, redondea las esquinas y pone bordillo. Plazas y parques se recortan con `outside_streets`. `pavement.gdshader` mide las losas en metros del mundo, así que casan entre tramos.
- `turf.gdshader` pinta la hierba del suelo (`thirst` la seca) y `Lawn` planta matas por parcelas, sólo visibles a menos de 42 m.
- `MaterialLibrary` crea los mipmaps que falten al cargar: sin ellos el suelo lejano se veía como grano.
- `facade.gdshader` pone la textura en metros reales y el color de cada casa. `window.gdshader` dibuja carpintería, persiana, cortinas y habitación en un solo plano. `roof.gdshader`, la teja y la pizarra.
- `DayNight` manda el parámetro `night` al cristal; con apagón vale 0.

**Añadir un estilo**: una entrada en `styles` y su peso en `mix`.

## Vehículos

Las mallas son diseño propio y salen de `tools/make_vehicles.py` (numpy y Pillow). No se editan a mano. `VehicleModel` les pone pintura, rótulos y ruedas según `looks`, en `data/vehicles.json`. Las máscaras `_a` y `_b` dicen a `vehicle.gdshader` dónde hay cristal, plástico, juntas, faros, pilotos y cromados.

## Música

`MusicPlayer` (`Sound.music`) pone las canciones que haya en `assets/audio/music`. Con música se callan los bucles de ambiente. Ajustes en `data/music.json`. Es también la radio: M la apaga y la enciende (`toggle`), el punto pasa a la siguiente (`skip`) y la coma vuelve a la anterior (`back`). En el coche suena entera (`in_car`) y a pie, de fondo (`on_foot`). Al empezar una canción sale su nombre, que es el del archivo.

## La vida del protagonista

`Story` (`GameFlow.story`) lleva el comienzo, los días, las conversaciones y los sentimientos. Todo el texto está en `data/story.json`; los nombres propios, en `characters.json` y se escriben como `{id}`.

- Los sistemas solo avisan: `GameFlow.story.note("comer")`. Si el suceso está en los planes de hoy, queda hecho aunque se adelante. Los pasos con `strict` esperan su turno.
- Tres días escritos y después vida libre, sin objetivos. `begin_free()` empieza directamente ahí.
- `DialogBox` enseña conversaciones y pantallas en negro. `TitleScreen` es la portada. Los dos están en el grupo `modal`, que bloquea la pausa, HILO y la captura del ratón.
- `mood_line()` dice qué se siente: primero manda el cuerpo, luego lo último que ha pasado y, si nadie habla con él en días, la soledad.
- Al dormir se guarda en `solera_auto.json`, sin pisar la partida guardada a mano.
- `PlayerTaxi` es el taxi que se pide con la G. `HomeKit` hace los muebles del piso, los puestos y las bocas del subterráneo.

**Añadir un día**: una entrada en `days`, acabada en `dormir`. **Añadir una charla**: una lista más en `people` o en `strangers`.

## Vecinos con iniciativa

`Neighbors` (`scripts/world/neighbors.gd`) da a cada peatón una identidad (`Resident`): nombre, casa, trabajo, carácter, necesidades, amistades y lo que sabe de ti. No hay guion: `options(vecino)` puntúa cada cosa que puede hacer ahora y elige la que más le tira. Solo cambia de idea si algo le importa bastante más.

- Las cifras y las frases están en `data/neighbors.json`: necesidades, sitios, turnos, actos, rumores.
- `WalkMap` mide la ciudad metro a metro al arrancar y da caminos que rodean lo que estorba y cruzan por el paso.
- `witness(hecho, sitio)` es lo que recuerdan de ti. Quien lo ve lo sabe de primera mano; los demás se enteran por rumores, con menos fuerza.
- En las conversaciones tú propones y ellos deciden (`accepts`). Los recados (`messages`) pasan por ti.
- `NeighborsPanel` (tecla V) enseña qué hace cada uno y por qué. `feed` guarda lo que ha pasado solo.

**Añadir un acto**: una entrada en `acts`, su puntuación en `options` y, si hace algo especial al llegar o al acabar, un caso en `_settle_in` o `_finish`.

**Que siempre pase algo**: si no hay nada en marcha a tu alrededor, `pulse()` busca a alguien cerca a quien se le ocurra algo: una riña, un saludo, un robo, una fiesta. `murmur()` les hace pensar en voz alta.

`KeyHints` enseña los botones y enciende los que sirven ahora. `Smoothness` baja los gráficos si va a tirones y, dentro del editor, apunta los FPS en `build/rendimiento.csv`.

## Peligro en la vida libre

`Threat` (`scripts/world/threat.gd`) convierte cada cierto tiempo a dos vecinos en atacantes. Son ficción: sin causa, sin bandera y sin enseñar cómo se prepara nada. El jugador solo puede escuchar, avisar, esconderse o pararlos.

- Fases: `espera`, `reunion` (se les puede oír), `mecha`, `guardia`, `civiles`, `resuelto`. Cifras y frases en `data/threat.json`.
- Cuando uno queda fuera, `_pick_fate()` elige qué hace el otro: atacar ya, vengarse, huir y volver, rendirse o caer a la vez.
- `Combatant` es el cuerpo de guardias y atacantes. `excuses()` evita que defenderse cuente como delito.
- Morir durante el ataque acaba la partida: `game_over()` y vuelta a la portada.
- `Resident.away` aparta la ficha del vecino mientras otro sistema lleva su cuerpo.
- Se apaga en el menú de pausa.

## Delitos y denuncias

`Crimes` (`scripts/world/crimes.gd`) lleva a los ladrones, al asesino y las denuncias. Cifras y frases en `data/crimes.json`.

- Tres vecinos son ladrones y otro es el asesino. En la lista (V) no se nota: `Resident.cover` dice que pasean.
- `job` es el delito en marcha: `acecho`, `huida`, `pelea`, `aturdido`. Con pocas fuerzas se le puede detener con E.
- El asesino solo actúa de noche y si su víctima está a solas. Cada caso deja un dato cierto (`facts`); `fits()` dice quién encaja.
- `accuse()` manda una patrulla contra cualquiera. Si no era, `false_report()`: o te descubren y te persiguen, o paga quien no debía.
- Un delito tuyo a la vista de una patrulla sube la búsqueda, y la patrulla corre detrás de ti.
- `Combatant.embody` y `give_back` pasan a un vecino al cuerpo de acción y de vuelta, con su misma cara.

## Pedir cosas a HILO y correr

- Todo lo que HILO sabe hacer está en `actions` de `data/director.json`: `pattern` (qué palabras lo activan), `cost`, `chaos` y `example` (sale como botón en el panel de la T).
- `DirectorReader.read_all()` parte una frase en varias peticiones, tres como mucho. `_named()` reconoce los nombres de los vecinos.
- `WorldEvents.run()` ejecuta cada acción. Lo que afecta a los vecinos pasa por `Neighbors.asked()`.
- Las necesidades bajas quitan un 15 % de velocidad, pero nunca impiden correr. Solo se para al quedarse sin aire.
- Quien llamas entra en el piso. Si la puerta está cerrada u ocupada, `_wait_at_door()` lo deja fuera (`stage` = `espera`) y avisa.
- La E mira primero `_car_beside()`: tu coche va antes que las charlas. El de otro, solo si nadie se ha parado a hablarte. El aviso dice «Subir» o «Robar».
- `Player.boost` son los segundos que quedan de ir más rápido. Un coche con `role = "gift"` es del jugador: cogerlo no es delito.
- `GraphicsSettings.brightness` es el brillo del menú de pausa. No cambia el perfil de gráficos.

## Guardia, caco o vecino

- `GameFlow.career` (`Career`) guarda de qué lado estás, la fama, los méritos y las consecuencias pendientes. Con `role = ""` no hace nada.
- Todo está en `data/roles.json`. Cada opción tiene un efecto inmediato y una lista `later`: se elige una según su peso `p` y llega pasadas `hours` horas de juego, con el texto de la decisión que la provocó.
- Efectos posibles: `money`, `fame`, `mood`, `hunger`, `feel`, `opinion` (de la persona), `town` (de todos), `wanted`, `merit`, `corrupt`, `flag`, `thief` (`add`/`remove`), `role` (cambia de bando) y `do` (calabozo, soltar, devolver).
- Guardia: la radio marca los robos y al reducir a un ladrón decides qué hacer. Con tres faltas pierdes la placa.
- Caco: la X roba a quien tengas al lado. Por la espalda y sin testigos es más fácil. Si te detienen, te interrogan.
- Con `voice`, quien tiene el problema viene en persona y lo cuenta (`Career.bring`). Sin él, llega como aviso.
- `Duty` reparte los avisos del guardia (pelea, alguien perdido, alarma), a veces dos a la vez, y lleva al compañero. Su confianza (`trust`) sube o baja con tus decisiones: puede delatarte o quitarte una falta.
- `Heist` son los golpes de noche del caco. Los comercios quedan cerrados (`closed`) o más caros (`dear`) hasta el día indicado.
- Añadir una decisión es añadir una entrada en `dilemmas`. `tests/test_career.gd` comprueba que los efectos existan.

## Lluvia, suelo mojado y neones

- `Weather` (autoload) lleva los chubascos que llegan solos: `rain` es lo que llueve y `wet` lo mojado que está el suelo, los dos de 0 a 1. Tiempos y fuerza en `weather` de `data/world.json`.
- La tormenta con rayos que se pide a HILO sigue en `WorldEvents`. Las dos comparten gotas, sonido y luz. Bajo techo no caen gotas.
- `Weather` escribe los parámetros globales `wetness` y `rainfall`. Los leen `ground.gdshader` (asfalto, plaza y bordillo) y `pavement.gdshader` a través de `wet.gdshaderinc`, que pone los charcos y las ondas.
- En Alto y Ultra el suelo mojado refleja la calle (SSR). En Bajo y Medio solo brillan las luces.
- `vehicle.wet_grip` en `data/difficulty.json` es el agarre con el suelo empapado (1 = como en seco).
- `NeonKit` pone marco, banderola, cruz de farmacia y luz a las tiendas abiertas. Cuántas y de qué color: `neon_chance`, `neon_colors` y `neon_chemist` en `data/buildings.json`. `DayNight` los enciende; el apagón de HILO los apaga.
- Al cargar partida el tiempo empieza despejado.
- Capturas: `tools/capture_fase18.tscn -- <carpeta> <preset> [vista]`.

## Motos

- `SoleraMoto` hereda de `SoleraCar`: entrar, robar, choques, testigos y sonido funcionan igual. Sus cifras están en `moto` de `data/difficulty.json`; lo que no aparece ahí sale de `vehicle`.
- Por dentro lleva cuatro ruedas muy juntas y un par que la mantiene en pie. Lo que se tumba en las curvas es la malla (`MotoModel.lean`).
- `MotoModel` hace la moto entera por código, sin archivos de otros. `RidePose` coloca encima a quien conduce: cadera, manos, pies y casco.
- Dónde hay motos aparcadas: `motos` en `data/city_layout.json` (`[x, z, grados]`). En la acera no quitan sitio a taxis ni a coches pedidos. A HILO se le puede pedir «dame una moto».
- Al conducir, la posición del jugador es la del vehículo. Antes se quedaba donde subió y la Guardia lo buscaba allí.

## Madrid

- `MadridKit` levanta los monumentos de `landmarks` (`data/city_layout.json`): la Puerta de Alcalá en la glorieta, un templo al modo de Debod en el parque y la Casa del Reloj, inspirada en la vieja Casa de Correos. Están hechos por código con `Mason`, a escala reducida, a partir de edificios antiguos sin derechos vigentes. Nada sale de fotos ni de otros juegos.
- `grounds` es el terreno donde no se plantan árboles ni hierba.
- `Chimes` mueve las agujas con `GameClock` y da las horas. Con «que suenen las campanadas» HILO pone la medianoche, reúne a los vecinos y suelta doce campanadas y fuegos. El 31 de diciembre y el 1 de enero reales salen solas cada medianoche del juego.
- La campana y el estampido se sintetizan; no hay archivos de audio nuevos.
- Capturas: `tools/capture_fase21.tscn -- <carpeta> <preset> <vistas>`.

## Toda España

- `SpainKit` levanta los monumentos de fuera del casco. Añadir uno es escribir una función `_tipo` y ponerlo en `landmarks`; con `title` lleva atril y nombre. `Mason.repeat` hornea un módulo (arco, cubo, columna) y lo repite en una sola malla.
- `Countryside` pone caminos, cipreses y arboledas a partir de `countryside`, en el mismo archivo.
- `Sails` gira las aspas; van más deprisa cuando llueve.
- Escala reducida y modelos propios de edificios antiguos. Tests en `tests/test_spain.gd`; capturas con `tools/capture_fase22.tscn`.

## Vecinos y coches nuevos

- `newcomers` en `data/neighbors.json`: nombre, modelo, oficio, paseo (`walk`), lo que cuenta de sí (`about`), carácter y turno. Van siempre detrás de los demás, porque el orden da la identidad en las partidas guardadas. En el móvil salen con los cuerpos de siempre, para no gastar memoria.
- `places.visitar`: desde dónde se mira un monumento y hacia dónde (`[x, z, mira_x, mira_z]`).
- Para traer más gente de Rocketbox: `tools/people/make_people.mjs`, fila en `character_models.json` y hornear.
- Las texturas de las personas van comprimidas para la gráfica (`compress/mode=2`). Al añadir una, hay que dejarla igual: sin comprimir ocupan cuatro veces más.
- Carrocerías: `tools/make_vehicles.py`. `civil` reparte las del tráfico, `looks` les da rótulo y `paints`, color. Aparcados fijos en `parked`, dentro de `city_layout.json`.

## Marruecos

- `MoroccoKit` hereda de `SpainKit`: puerta (`bab`), zoco, calle azul (`chauen`) y alminar. El azulejo sale de `zellige()`, que dibuja una estrella de ocho puntas con tres colores.
- `palms` en `countryside` planta palmeras. El té usa el marcador `te`.
- `hello` en `newcomers` es la frase con la que saluda ese vecino si no está ocupado.
- Capturas: `tools/capture_fase24.tscn`. Tests: `tests/test_morocco.gd`.

## Cielo y modo Cine

- `shaders/sky.gdshader` pinta nubes con volumen a media resolución, hebras altas, sierra, sol, luna y estrellas. `day_night.gd` le pasa los colores, el viento y la lluvia.
- `day_night.gd::cloud_cover` decide cuánto cielo se tapa: cambia cada día, sube por la tarde y con lluvia se cierra.
- El ruido sale de `tools/make_sky_noise.py`. La sierra es dibujo del cielo: no se puede llegar a ella.
- En cada perfil, `cloud_steps` es la finura de las nubes (0 las quita), `lamp_shadows` cuántas luces cercanas dan sombra y `detail` la calidad de sombras y luz indirecta.
- La celda de SDFGI es de 0,2 m. Con 0,55 m, el pie de los muros y las caras en sombra salían negros.

## El campo

- `scripts/world/meadow.gd` pone la hierba, el matorral, las piedras y las lomas de fuera del mapa.
- La hierba va en tres anillos de parcelas que siguen a la cámara. `meadow` en cada perfil de gráficos es la densidad; en Bajo y móvil no hay.
- Dónde crece lo dice `assets/textures/ground/prado.png`. Si cambia el trazado de la ciudad, hay que rehacerlo: `godot --headless --path . -s tools/bake_ground_mask.gd`.
- Las lomas son decorado: el suelo que se pisa acaba en el borde del mapa.

## Zoco y riad

- `scripts/world/souk.gd` lleva el regateo, el té de Khadija y lo comprado. Textos, precios y carácter de cada vendedor, en `data/souk.json`.
- Las reglas (`deal`, `next_offer`, `offer`, `leave`) son funciones sin escena. El precio mínimo cambia un poco cada día.
- Si agotas la paciencia de un vendedor, no te atiende hasta el día siguiente. Lo comprado se guarda en la partida y aparece en el piso.
- El riad (`morocco_kit.gd::_riad`) es parte de la ciudad: no hay pantalla de carga. Una rampa invisible bajo los peldaños lleva a la azotea.

## Coches

- `tools/adapt_cars.py` convierte un coche CC0 de una pieza en uno de Solera: separa las ruedas, ajusta los ejes a los de la física y saca la máscara de pintura, lunas, faros y pilotos. Para añadir uno, una fila en `CARS` y otra en `data/vehicles.json`.
- `shaders/car_paint.gdshader` pinta sobre la máscara: cualquier color, librea de taxi o de la Guardia, abolladuras, polvo y luces.
- El autobús sigue con `tools/make_vehicles.py` y `shaders/vehicle.gdshader`.

## Materiales

- `scripts/world/surface.gd` da los materiales de monumentos, farolas y Marruecos: cal, yeso, sillar, ladrillo, madera, metal… Cada uno es una fila de `KINDS`.
- `shaders/surface.gdshader` añade manchas, chorretones, barro al pie, desconchones y cantos gastados. Trabaja en coordenadas de la pieza.
- `shaders/zellige.gdshader` dibuja el azulejo con junta hundida. Con `woven` es una alfombra.
- `Mason._block` redondea los cantos de todo lo que mida más de 5 cm de grosor.
- Fotos con calidad real: `tools/capture_fase30.tscn`. La ciudad con gente en Ultra no cabe en 8 GB.

## Golpes

- `SoleraCar._integrate_forces()` mira si el vehículo pierde velocidad de golpe con algo tocando la carrocería y llama a `take_hit()`. Rozar a una persona o los bajos no cuenta.
- `CarDamage` guarda hasta seis abolladuras (sitio, hondura y sentido) y el humo. `dents.gdshaderinc` hunde y arruga la malla; `vehicle.gdshader` salta la pintura, astilla el cristal y apaga el faro de ese lado.
- Con el motor tocado el vehículo empuja menos. El tráfico se abolla pero no se queda muerto en la calle; una patrulla sí se puede inutilizar chocando con ella.
- Ajustes en `damage` de `data/difficulty.json`. Las motos circulan según `traffic.motos_per_loop` de `data/street_life.json`.

## Persecuciones

- `Wanted.police_cars()` dice cuántas patrullas salen (`wanted.police_cars`, una cifra por nivel).
- `Pursuit` lleva cada patrulla. La primera sigue; las demás buscan con `intercept()` un cruce por delante y van rodeando la manzana (`RoadGraph.path` con `avoid`). Al llegar cruzan el coche y esperan.
- Si nadie te ve, van a donde se te vio por última vez y registran los cruces de alrededor. No saben dónde estás.
- Con sirena no paran en los semáforos, pero sí ante la gente. Si vas a pie se quedan a unos metros y te detienen los agentes.
- Atascadas dan marcha atrás; si no salen, el director las cambia por otra. Ajustes en `pursuit` de `data/difficulty.json`.
- Capturas: `tools/capture_moto.tscn` y `tools/capture_fase19.tscn`.

## Árboles

- `TreeKit` planta plátanos, olivos y encinas. Cada forma tiene versión de cerca (`_n`) y de lejos (`_f`), que cambian por distancia.
- Los modelos salen de `tools/trees/make_trees.mjs` (EZ-Tree, MIT). El material de las hojas es `shaders/leaf.gdshader`: viento, luz a través y recorte.
- Los troncos están en la capa `Layers.TRUNK` y solo frenan al jugador.

## Vida de la calle

Todo se ajusta en `data/street_life.json`: frases, tiempos, distancias y tráfico.

- `StreetLife` (`scripts/world/street_life.gd`) junta a dos peatones libres que están cerca. Se miran y hablan por turnos. El tema depende de la hora, de la búsqueda policial y de si hay un perro o un gato.
- `TaxiRide` lleva un viaje entero: `call`, `board`, `ride`, `alight`, `leave`. Si asustan al cliente o te llevas el taxi, el viaje se cancela y la persona vuelve a la acera.
- Un peatón ocupado tiene `errand` distinto de vacío. `is_free()` dice si se le puede proponer algo.
- `Animal.pet` y `Player.try_pet` son las caricias. Una especie se deja acariciar si tiene `pet` en `data/animals.json`.
- `ArmRaise` levanta el brazo encima de la animación, sin hornear clips nuevos.
- El tráfico frena en las esquinas, guarda distancia y, si se atasca lejos del jugador, vuelve a su recorrido.

**Añadir una conversación**: una lista de frases en `talks`, dentro de su tema. Se alternan entre los dos.

## La sociedad por dentro

`Society` (`scripts/world/society.gd`, grupo `society`) lleva a todo el pueblo: unas 320 personas con familia, lazos, dinero y trabajo. Solo los vecinos de `Neighbors` tienen cuerpo; el resto vive en tablas (`Packed*Array`) y no cuesta nada dibujarlo. Todo sale de `data/society.json`.

- **Quién es quién.** La persona `c` es un número. `seat[i]` dice qué persona ocupa el cuerpo del vecino `i`; `slot[c]`, qué cuerpo tiene (o -1). `resident(c)` y `citizen(vecino)` pasan de uno a otro.
- **Familias.** `families` guarda apellido, miembros, deudas (`arrears`), luto, riñas con otras casas (`grudge`) y lo que piensan de ti (`standing`, `told`). `kin(a, b)` da el parentesco.
- **Lazos.** Entre dos vecinos con cuerpo manda `Resident.bonds`, como siempre. Si uno no tiene cuerpo, el lazo va en `ties`. `tie`, `set_tie` y `shift` sirven para los dos casos. `stage()` pone nombre a la etapa y `history` recuerda lo último que pasó entre dos.
- **El tiempo.** `tick()` atiende a tres personas por fotograma. Cada hora de juego vivida llama a `hourly()` y cada 24, a `new_day()`. Dormir cuenta como una noche (`sleep()`). Los saltos de reloj (HILO, pruebas) no cuentan.
- **Dinero.** En `new_day()` cada cual cobra (jornal, pensión o ayuda), paga lo básico (`economy.basics`) y, si le sobra, gasta más. El dinero va a las cajas de `businesses` y, por impuestos, a `hall.treasury`. Un negocio en rojo baja el jornal y acaba cerrando; quien no llega pide prestado a quien más le quiere (`debts`).
- **Ayuntamiento.** `hall` guarda alcaldía, juez, impuestos, ayudas y elecciones. El programa ganador (`platforms`) fija impuestos y ayudas.
- **Lo que haces tú.** `_attend()` mira si ha cambiado la opinión de un vecino y `spread()` lo reparte: su casa, sus amigos y, al revés, sus enemigos. Si una casa cruza `player.cold` o `player.warm`, te lo dicen por la calle y `player_price()` te cobra más o menos en el negocio de esa familia.
- **Gente que se va y que llega.** `Neighbors.replace()` avisa con `leaving` y `moved_in`. Quien ocupa el cuerpo es alguien del pueblo que ya tenía familia y lazos (`embody`).
- **Guardar.** `export_state()` va en la partida (`society`). Una partida de otro tamaño de pueblo se ignora.

`Happenings` (`scripts/world/happenings.gd`) hace que pasen cosas sin guion. Cada hora junta lo que podría pasar ahora (`[peso, clase, función]`), quita lo que está en pausa (`cooldown_days`) y sortea una: noviazgos, bodas, rupturas, nacimientos, muertes y herencias, deudas, colectas, desahucios, cierres y aperturas, huelgas, protestas, elecciones, lotería y riñas entre familias. **Añadir un suceso**: una función que lo ejecute, una línea en el `_algo(options)` que toque, su frase en `events.text` y su pausa en `cooldown_days`. Con la misma semilla pasa siempre lo mismo; las pruebas dependen de eso, así que dentro se usa `s.rng` y nunca `randf()` ni `pick_random()`.

`Court` (`scripts/world/court.gd`) es el Juzgado. `charge()` apunta lo que te ven hacer (llega por `Neighbors.witnessed`) y `crime()` lo que apunta la Guardia. Al detenerte, `GameFlow.arrest()` deja `pending` y el juicio se abre cuando se puede hablar. `testimony()` decide qué dice cada testigo según lo que piense de ti; `verdict()` calcula la sentencia y `apply()` la cumple: multa, trabajos si no llega el dinero y calabozo, con el mundo avanzando mientras tanto. A los vecinos los juzga `try_citizen()` cuando `Crimes` emite `judged`.

`SocietyPanel` (tecla B) enseña el estado del pueblo, las casas del barrio y la crónica. Con 1 y 2 se apoya a un candidato en campaña.

Pruebas: `tests/test_society.gd`. Capturas: `tools/capture_fase32.tscn -- <carpeta> bajo panel,juicio`.
