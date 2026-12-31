# SOLERA

Prototipo jugable de una ciudad abierta original, hecha en Godot 4 con GDScript. La ciudad se llama **Solera**, en la Comunidad de la Meseta. El aspecto se inspira en una avenida ancha, una plaza, un parque y una glorieta con un arco, con fachadas de ladrillo y estuco. Los nombres de calles, distritos, marcas y personas son inventados.

Qué se puede hacer ya:

- Elegir quién eres: **guardia**, **caco** o **vecino**. Cada decisión tiene consecuencias que llegan más tarde.
- Vivir una historia que empieza en un piso vacío, o jugar en vida libre.
- Andar, correr, conducir, pedir un taxi, subir al autobús, comer, trabajar y acariciar perros y gatos.
- De guardia, atender avisos con un compañero que se fija en lo que haces. De caco, dar golpes de noche y cargar con lo que traen.
- Tratar con veinte vecinos que deciden solos: trabajan, se enfadan, hacen las paces, montan fiestas y se acuerdan de lo que haces.
- Perseguir ladrones, buscar pistas, denunciar y defenderse.
- Pedirle cosas a HILO con la tecla **T**, escribiendo con tus palabras: «que haga sol y dame un coche».

Los sistemas están separados y casi todo se ajusta en los archivos de `data/`. Cómo encaja cada pieza está en `docs/ARQUITECTURA.md`.

## Abrir el proyecto en un Mac (Apple silicon)

1. Instala **Godot 4.7 o 4.8 stable** para macOS Apple silicon desde https://godotengine.org/download
2. Clona este repositorio.
3. En Godot: **Importar** → elige `project.godot` → **Importar y editar**.
4. Pulsa **F5** (o el botón de reproducir). La escena principal es `scenes/main/city.tscn`.
5. El proyecto usa el renderizador **Forward+**, `allow_hidpi` y materiales PBR. En un Mac con pantalla Retina, empieza por el preset **Ultra** del menú de pausa. **Cine** es el máximo y puede bajar los fotogramas.

### Exportar a macOS

Hay un preset `macOS` en `export_presets.cfg` (HiDPI, sin firmar). Las plantillas oficiales de Godot 4.7.2 traen el binario **universal** (arm64 y x86_64), que es el que usa el preset: en un Mac con Apple silicon corre la parte arm64. Hace falta el paquete de plantillas de esa misma versión (Editor → Gestionar plantillas de exportación).

El binario resultante no está firmado ni notarizado. macOS puede bloquearlo la primera vez. En la carpeta de la app exportada:

```bash
xattr -dr com.apple.quarantine Solera.app
```

Luego ábrela con clic derecho → Abrir.

## Controles

### Teclado y ratón

| Acción | Control |
| --- | --- |
| Mover | WASD |
| Cámara | Ratón (se captura al jugar) |
| Zoom | Rueda |
| Robar a quien tengas al lado (solo caco) | X |
| Correr | Shift mantenido, o un toque para seguir corriendo hasta pararte (gasta aire) |
| Saltar | Espacio |
| Hablar, subir o bajar del coche, del tren, del ómnibus o del subterráneo, comer o dormir | E |
| Móvil HILO | H, y E sobre un nudo |
| Golpear | F |
| Disparar | Clic izquierdo |
| Recargar | R |
| Puños / pistola | 1 / 2 |
| Pausa | Esc |
| FPS | F3 |

### Mando

Stick izquierdo mover, stick derecho cámara, **A** saltar, **X** interactuar, **B** golpear, **Y** recargar, **RB** cambiar de arma, **RT** disparar, **LT** frenar en coche, **LB** correr, **Back** abre HILO, **Start** pausa.

### Coche

**W** o **RT** aceleran, **S** o **LT** frenan, **A/D** o el stick giran, **Espacio** es el freno de mano, **E** baja. Si saltas del coche en marcha, te haces daño.

## Qué hay en esta versión

- Avenida del Gran Paseo, Plaza del Mediodía, Parque de los Olivos y Glorieta del Arco.
- Tráfico que sigue bucles de puntos y peatones que pasean o huyen.
- Dos caricatos con nombres inventados, solo en `data/characters.json`: la Presidenta de la Meseta y el Canciller. Dan los encargos.
- Encargos: llevar la berlina oficial a la glorieta, y llegar al arco antes de que se agote el tiempo.
- Búsqueda de 0 a 5. Los delitos suben el nivel; baja solo si dejas de estar a la vista. A partir de 2 la Guardia de Solera persigue; a partir de 3 dispara; a partir de 4 sale un coche patrulla.
- Morir o que te detengan quita una parte del dinero. Las cifras están en `data/difficulty.json`.
- Guardar y cargar posición, dinero, búsqueda y encargos (`user://solera_save.json`), con versión de partida.
- HUD y pausa en español: salud, aire, dinero, estrellas de búsqueda, velocidad, minimapa y reloj. Los controles completos están en el menú de pausa; al empezar solo sale un aviso breve abajo.
- Ciclo de día y noche: el sol se mueve, el cielo cambia de color y de noche se encienden farolas, faros y solo algunas ventanas.
- Chubascos que llegan solos: el suelo se moja, se forman charcos, los coches agarran menos y se seca poco a poco.
- Motos: aparcadas en la acera y circulando entre el tráfico, se tumban en las curvas, se te ve conduciendo con casco y un choque fuerte te tira.
- Rincones de Madrid: Puerta de Alcalá, templo egipcio con estanque, Casa del Reloj con campanadas y fuegos, churrería y taxis blancos con franja roja.
- Monumentos de toda España alrededor de la ciudad: acueducto y alcázar de Segovia, murallas de Ávila, Giralda, Torre del Oro, arcos de la Mezquita, Torre de Hércules, molinos que giran, hórreo y barraca, unidos por caminos entre olivos y cipreses.
- Treinta y seis vecinos; dieciséis de ellos con cara, oficio e historia propios, que pasean junto a los monumentos y te cuentan a qué se dedican.
- Diez aspectos de coche civil: entre ellos un clásico, un cupé, una camioneta, un reparto de churros y una autoescuela. El tráfico llega a la Giralda y al acueducto.
- Rincón de Marruecos al sur: puerta de medina con azulejo, zoco, calle azul, alminar y palmeras, con té con hierbabuena y cuatro vecinos que te saludan en darija.
- Personas con movimientos capturados de gente real: cada una con su reposo, su forma de andar y sus gestos; mueven los labios al hablar, los ojos buscan antes que la cabeza y las caras van a 2048 píxeles.
- Los golpes se ven: abolladuras donde pega, faros rotos, matrículas que se caen y humo cuando el motor está tocado.
- Persecuciones con hasta tres patrullas: una te sigue y las otras rodean la manzana para cortarte el paso.
- Rótulos de neón en las tiendas abiertas, que se encienden de noche y cuando la lluvia oscurece la tarde.
- HILO, el móvil del protagonista: apuntar a un semáforo, una cámara, una caja de manzana, un pilón o un peatón. Cuesta carga y, si te ven, sube la búsqueda.
- Hambre y energía, que bajan con el reloj. Con poca, se corre menos; a cero, te desmayas. E en el bar come (cuesta dinero) y E en el piso recupera energía.
- Personajes y coches con modelos CC0 (Quaternius y Kenney), no cajas. Siguen siendo low-poly.
- Sonido de pasos, motor, disparo, sirena y ambiente.

## Dificultad

`data/difficulty.json` es el único sitio de los números duros: vida, munición, aire, policía, multas y coche. El preset se llama `dificil`. No hay regeneración de vida. El cargador de la pistola es corto.

## Tests

Hace falta Godot 4.7 en el `PATH` (en este entorno el binario puede llamarse `godot`).

```bash
chmod +x tests/run_all.sh
GODOT=/ruta/a/Godot tests/run_all.sh
```

O solo el runner:

```bash
godot --headless --path . -s res://tests/run_tests.gd
```

Cubren búsqueda, economía, encargos, guardado, waypoints, grafo de calles, distritos, cerebros de peatón y policía, entrar y salir del coche, aceleración y la carga de todas las escenas. El parser OSM sintético se prueba con `python3 tools/osm/test_import.py`.

## Gráficos

Menú de pausa → **Gráficos**: Bajo, Medio, Alto, Ultra, Cine, escala de resolución, FSR, sombras y antialiasing. El preset por defecto es Ultra. Si sobra potencia, el juego lo dice; si va a tirones, baja un paso solo. Ultra enciende SSAO, SSIL, SSR, glow, niebla volumétrica y tono AgX a escala 1. Cine añade nubes más finas, sombras de sol y de ocho farolas, y luz indirecta a resolución completa.

## Datos, no código

| Archivo | Qué se edita |
| --- | --- |
| `data/characters.json` | Nombres y aspecto de los personajes con nombre |
| `data/missions.json` | Encargos |
| `data/difficulty.json` | Toda la curva de dificultad |
| `data/city_layout.json` | Calles, manzanas, marcadores |
| `data/schedules.json` | Horarios de los NPC |
| `data/economy.json` | Moneda y hueco para tiendas |
| `data/graphics_presets.json` | Presets de imagen |
| `data/visual_style.json` | Paleta, luz, posprocesado y HUD |
| `data/character_animations.json` | Clips, mirada, expresiones y niveles de multitud |
| `data/character_models.json` | Modelos realistas con su licencia |
| `data/animals.json` | Fauna urbana |
| `data/ui_es.json` | Textos en español |

Cómo encajan los sistemas: `docs/ARQUITECTURA.md`. Hacia dónde va el juego: `docs/ROADMAP.md`.

## Licencias

`CREDITS.md`. No hay pantalla de créditos dentro del juego.
