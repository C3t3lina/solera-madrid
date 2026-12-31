# Hoja de ruta de SOLERA

El objetivo a largo plazo es una ciudad abierta difícil y completa: campaña, trabajos, propiedades, economía y una ciudad grande. Esta hoja no promete fechas. Cada fase se cierra cuando sus entregas se pueden probar.

La ciudad jugable de hoy es ficticia. El realismo de imagen y el callejero real de Madrid llegan en fases propias, sin copiar juegos comerciales.

## Fase 0 — Fundación jugable (esta versión)

Entregas ya comprobables:

- Ciudad pequeña con avenida, plaza, parque y glorieta con arco.
- Jugador en tercera persona: andar, correr, saltar, cámara con ratón y mando.
- Coches `VehicleBody3D`: subir, bajar, robar aparcados y de tráfico.
- Tráfico por waypoints y peatones que huyen.
- Combate corto: puños y una pistola, vida y munición limitadas.
- Búsqueda 0–5, persecución y coche patrulla.
- Dinero, dos encargos y marcadores.
- Guardado versionado.
- HUD y pausa en español, presets gráficos Bajo–Ultra, Forward+, PBR y HDRI CC0.
- Tests de cabeza: `godot --headless -s res://tests/run_tests.gd`.

## Fase 1 — Dificultad que se siente

- Clínica y comisaría como sitios con interior mínimo y reglas de reaparición distintas.
- Más delitos (atropello ya existe; añadir fuego cruzado entre bandas ficticias y huida en coche).
- La policía usa el grafo de calles en lugar de ir en línea recta cuando hay manzanas de por medio. Prueba: un agente rodea una manzana en un test de escena.
- Cobertura: un disparo no atraviesa un edificio. Prueba de rayo ya esbozada; añadir un caso con muro.
- Curvas de `difficulty.json` para un segundo preset `brutal` sin tocar código.

## Fase 2 — Economía viva

- Tiendas en `data/economy.json`: precios, stock y una transacción que reste soles.
- Prueba: comprar con saldo suficiente, rechazar si no llega, y que el guardado conserve el inventario.
- Trabajos de un turno (reparto, turno de noche) como misiones generadas desde datos.
- Multas y sobornos con techo, para que el dinero tenga un sumidero.

## Fase 3 — Ropa e identidad

- Prendas definidas en datos, equipables, guardadas en la partida (versión de save +1 con migración).
- El cuerpo sigue sin copiar a personas reales. Los nombres nuevos solo entran en `data/characters.json`.
- Prueba: equipar una prenda cambia el material y sobrevive a cargar la partida.

## Fase 4 — Más vehículos

- Motos con el mismo contrato de subir/bajar que el coche (otro cuerpo físico, mismas pruebas de entrar y salir).
- Daño visible: humo, ruedas, capó. El casco de puntos de vida ya existe.
- Modelos extra solo CC0 (Quaternius, Kenney o propios). Nada extraído de juegos comerciales.
- Prueba: la moto acelera y el jugador vuelve a pie al bajar.

## Fase 5 — Propiedades

- Comprar un local o un piso. El mapa lo marca. La partida guarda el id.
- Dentro se puede guardar y cambiar de ropa.
- Prueba: sin dinero no se compra; con dinero, el dueño sigue siéndolo al cargar.

## Fase 6 — Actividades de calle

- Carreras de punto a punto, encargos de la Guardia al revés (escapar) y favores de los dos políticos, todos como filas de `missions.json` o de un archivo de actividades.
- El marcador 3D y el minimapa sirven sin código nuevo si el encargo trae `marker`.
- Prueba de tabla: tres actividades se ofrecen, una falla por tiempo, otra paga.

## Fase 7 — Campaña por capítulos

- Capítulos que desbloquean encargos y cierran distritos de la historia.
- Textos en datos, sin cinemáticas de vídeo al principio: viñetas de diálogo.
- Prueba: el capítulo 2 no arranca si el 1 no está completado; el guardado migra el campo `chapter`.

El prototipo ya tiene el Casco del Pozo (calles estrechas y la Plaza del Pozo) y el Parque de la Dehesa, unidos a la avenida por la Calle del Pozo y por el ómnibus. El ambiente cambia con la hora y el barrio. La búsqueda baja antes si cambias de barrio o viajas en el transporte, y la patrulla busca el último punto en el que te vio.

## Fase 8 — Distritos nuevos, todavía ficticios

- Más barrios con nombres inventados, misma tubería que `city_layout.json` (calles, manzanas, horarios).
- Un distrito nocturno y uno de colinas, solo con geometría propia.
- Prueba: los solares no invaden la calzada, igual que el test actual de layout.

## Fase 9 — Madrid real con OpenStreetMap

Objetivo: sustituir o ampliar el centro con el callejero y las huellas reales de Madrid (Gran Vía, Sol, Castellana, Retiro y alrededores), sin copiar un juego.

Entregas comprobables:

- `tools/osm/import_osm.py` (ya en el repo) descarga un bbox de Overpass y escribe calles (`highway`) y huellas (`building`) con altura o plantas.
- No importa nombres de tiendas ni marcas. Los rótulos del juego siguen siendo paródicos e inventados.
- Extrusión procedural: cada huella genera un edificio con los materiales PBR ya usados (ladrillo, estuco, vidrio).
- Atribución ODbL en `CREDITS.md` y `README.md`. No hay pantalla de créditos en el juego.
- Prueba automática del parser con el fixture sintético (`python3 tools/osm/test_import.py`), más una prueba de que un edificio extruido tiene altura > 0 y no contiene la clave `shop`.
- Primera zona jugable pequeña (unas manzanas) antes de cargar el centro entero.
- Los nombres de vías reales que vengan de OSM se conservan como dato geográfico, con la atribución. Los personajes siguen siendo ficticios.

## Fase 10 — Día, noche y clima

- El reloj (`GameClock`) deja de estar congelado y mueve el sol, el HDRI o el cielo físico, y las farolas.
- Los horarios de `schedules.json` vacían las aceras de noche. Prueba ya posible a nivel de datos; aquí se ve en la escena.
- Hecho: lluvia con suelo mojado, charcos y menos agarre (`Weather`, `data/world.json` y `vehicle.wet_grip`).
- Prueba: a las 23:00 un peatón de `peaton_centro` está en `idle_home` y la energía de la luz direccional es menor que a las 16:00.

## Fase 11 — Realismo gráfico

El prototipo ya enciende, según el preset: SDFGI, SSR, SSAO, SSIL, niebla volumétrica, glow, tonemap AgX y TAA. Bajo y Medio bajan eso. El escalado es FSR; en macOS, FSR2 del preset Alto pasa a MetalFX temporal. Las fachadas y los árboles dejan de dibujarse de cerca a lejos (`visibility_range`) y los bloques tapan lo que queda detrás (oclusión). En esta VM, con lavapipe a 1280×720, la medición dio Bajo 3.4 FPS, Medio 2.2, Alto 1.4 y Ultra 1.4: es software, no un Mac, y solo sirve para ver que bajar el preset sube los fotogramas. Siguiente en esta fase:

- Personajes con mallas reales. Mientras no haya modelos CC0 riggeados, se puede usar Mixamo **solo si el autor del proyecto los descarga con su cuenta de Adobe**. El juego no debe fallar si esa carpeta está vacía: el cuerpo procedural sigue siendo el respaldo.
- LOD por distancia en fachadas, coches y árboles.
- Streaming de distritos: cargar y soltar manzanas según el jugador, con un presupuesto de memoria.
- Hitos más detallados inspirados en Madrid (arcos, fuentes, estaciones) modelados aparte, con nombres ficticios o, si el dato es OSM, con atribución ODbL. Sin copiar un monumento registrado como marca más allá de la geometría urbana abierta.
- Presupuesto de fotogramas en Apple silicon: Alto estable; Ultra documentado con lo que cuesta.
- Pruebas: un distrito fuera de rango no está en el árbol; el LOD lejano tiene menos superficies.

## Fase 12 — Audio propio

- Motor, pasos y ambiente generados o grabados para el proyecto. Sin música de terceros con copyright.
- Prueba: al subir al coche existe un reproductor de motor y se calla al bajar.

## Fase 13 — Multijugador (opcional, muy adelante)

No es necesario para que el juego esté completo en solitario. Si algún día se hace:

- Sesión cooperativa pequeña, autoridad del anfitrión, la misma partida versionada.
- No bloquea las fases anteriores.
- Prueba mínima: dos clientes ven el mismo coche moverse en un mapa diminuto, fuera de la campaña.

## Fase 14 — HILO, la red de nudos

Capa propia de intervención urbana. No usa nombres, iconos ni la disposición de interfaz de otros juegos de hackeo. El aparato es el móvil del protagonista y la aplicación se llama **HILO**. Cada objetivo es un **nudo**.

Nudos de esta fase:

- **Cruce.** Fuerza un semáforo. El tráfico cercano acelera hacia el conflicto y los coches de la Guardia frenan dentro del radio.
- **Ojo de calle.** La cámara pasa a ese ojo unos segundos. Mientras dura la cobertura, la Guardia no te marca como visto.
- **Caja de la manzana.** Apaga farolas y el brillo de las ventanas de la zona. La distancia a la que te ven baja.
- **Pilón.** Sube unos bolardos y bloquea el carril.
- **Ficha de paso.** Muestra nombre, oficio, barrio y una nota. Todo sale de listas inventadas y de una semilla; no hay personas reales.

Reglas de dificultad, ya en el prototipo:

- Cada nudo gasta **carga** del móvil y entra en enfriamiento. Sin carga no hay efecto.
- Hacerlo a la vista de un testigo sube la búsqueda (`hack_visto` en `difficulty.json`).
- Cruce, ojo y manzana ayudan a escapar aunque te hayan visto: el efecto físico o la cobertura ocurren igual, y la estrella es el precio de que te pillen.
- Pruebas: `tests/test_hilo.gd` cubre carga, enfriamiento, cruce (freno y acelerón), ojo, manzana, pilón y ficha.

Lo que queda para más adelante: más nudos (paso subterráneo, panel de un portal), un mapa de la red, y que la cobertura dependa de qué ojo concreto te estaba mirando.

## Fase 15 — Jornada, la vida entre encargos

Capa propia de vida cotidiana, mezclada con la ciudad y con HILO. No copia medidores, nombres de moneda ni la presentación de otros juegos de simulación social.

Piezas del diseño:

- **Necesidades:** hambre, energía, higiene y ánimo. Bajan con el reloj de juego, no con el reloj real. Hambre o energía bajas reducen la carrera. A cero, el protagonista se desmaya y despierta mal.
- **El piso:** un interior propio. Se amuebla con **enseres** comprados (cama, mesa, lámpara). Dormir ahí recupera energía. El guardado recuerda qué enseres hay.
- **Canon:** alquiler que se cobra al cambiar el día de juego. Si no llegas, el piso queda cerrado hasta pagar.
- **Turnos** legales (reparto, archivo, cocina) y **favores** ilegales. Los favores pagan más y suben la búsqueda si salen mal. El dinero ya existe; el canon y los turnos son el sumidero y la fuente.
- **Tratos:** relación con personajes inventados, solo con nombres de `data/characters.json` o de listas de ficción. Un trato alto abre un favor; uno bajo cierra una puerta.
- **Rutinas:** los NPC ya tienen franjas en `schedules.json` (paseo de día, casa de noche). La jornada las amplía: comer, trabajar, volver. HILO puede leer la ficha, que sale de esa rutina.

Prototipo jugable: hambre, energía, aseo y ánimo en el HUD; desmayo; comer en el bar o en la mesa; lavarse en el piso; dormir en la cama (o en el suelo, que recupera menos); comprar cama, mesa y lámpara; un turno de archivo que paga y un favor que paga más y sube la búsqueda si te ven. El canon se cobra al cambiar el día. Si no llega el dinero, el piso se cierra hasta pagar la deuda en la puerta. El bucle es archivo, cobrar, comer, dormir y pagar. Los peatones van al trabajo por la mañana, al bar a media tarde y a casa de noche. Hablar sube el trato; llegar con búsqueda alta lo baja, y si queda muy bajo cierra la puerta. La vecina da dos encargos opcionales: apagar una caja de la manzana con HILO, y después un paseo hasta el banco del parque sin estrellas.

## Transporte — modelos usados

Los tres vehículos son modelos genéricos ya hechos, sin marcas ni libreas de operadores reales. La atribución larga está en `CREDITS.md`.

| Línea | Modelo | Autor | Licencia |
| --- | --- | --- | --- |
| Ferrocarril del Olivar | Train Kit, `train-electric-city-a` | Kenney | CC0 1.0 |
| Ómnibus L1 Mediodía | Public Transport Pack, Bus | Quaternius | CC0 1.0 |
| Subterráneo S1 | Train Kit, `train-electric-subway-a` | Kenney | CC0 1.0 |

El tubo del subterráneo, con techo, paredes y luz, es geometría del prototipo. No había un vagón de metro con otra licencia clara que mejorara el de Kenney, así que ese es el modelo del subterráneo.

## Reglas que no cambian

- Nombres de personajes con identidad solo en `data/characters.json`.
- Nada copiado de juegos comerciales: ni mapas, ni marcas, ni interfaz, ni música.
- CC0 primero. CC-BY solo con línea en `CREDITS.md`. OSM solo con ODbL citada fuera de la pantalla de juego.
- Cada fase nueva suma un test que se puede ejecutar sin jugar a mano.
