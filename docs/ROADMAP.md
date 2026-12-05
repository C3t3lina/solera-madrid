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
- Lluvia simple: material húmedo en el asfalto y menos agarre, tunables en `difficulty.json`.
- Prueba: a las 23:00 un peatón de `peaton_centro` está en `idle_home` y la energía de la luz direccional es menor que a las 16:00.

## Fase 11 — Realismo gráfico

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

## Reglas que no cambian

- Nombres de personajes con identidad solo en `data/characters.json`.
- Nada copiado de juegos comerciales: ni mapas, ni marcas, ni interfaz, ni música.
- CC0 primero. CC-BY solo con línea en `CREDITS.md`. OSM solo con ODbL citada fuera de la pantalla de juego.
- Cada fase nueva suma un test que se puede ejecutar sin jugar a mano.
