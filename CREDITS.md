# Créditos y licencias

SOLERA es un prototipo original. No usa nombres, mapas, interfaz, música ni modelos extraídos de juegos comerciales.

## Código

El código de este repositorio (GDScript, Python y escenas) es original y se publica bajo la licencia MIT. Ver el aviso al final de este archivo.

## Motor

- Godot Engine 4.7.2 — licencia MIT. https://godotengine.org

## Texturas y cielo (CC0)

Todas las texturas y el HDRI vienen de [Poly Haven](https://polyhaven.com), dominio público CC0. La atribución no es obligatoria; se incluye igualmente.

| Uso en el juego | Recurso | Autores | Enlace |
| --- | --- | --- | --- |
| Asfalto | Asphalt 02 | Rob Tuytel | https://polyhaven.com/a/asphalt_02 |
| Fachada de ladrillo | Brick Wall 001 | Dimitrios Savva (foto), Rob Tuytel (proceso) | https://polyhaven.com/a/brick_wall_001 |
| Estuco | Plastered Wall 04 | Rob Tuytel | https://polyhaven.com/a/plastered_wall_04 |
| Aceras | Concrete Floor Worn 001 | Dimitrios Savva (foto), Rico Cilliers (proceso) | https://polyhaven.com/a/concrete_floor_worn_001 |
| Plaza | Cobblestone Floor 01 | Rob Tuytel | https://polyhaven.com/a/cobblestone_floor_01 |
| Parque | Forest Floor | eye-candy.xyz | https://polyhaven.com/a/forest_floor |
| Corteza | Bark Brown 02 | Rob Tuytel | https://polyhaven.com/a/bark_brown_02 |
| Metal | Metal Plate | Rob Tuytel | https://polyhaven.com/a/metal_plate |
| Hormigón pintado | Painted Concrete | Dimitrios Savva (foto), Dario Barresi (proceso) | https://polyhaven.com/a/painted_concrete |
| Zócalo y molduras de piedra | Stone Wall 02, 1K | Charlotte Baglioni (foto), Dario Barresi (proceso) | https://polyhaven.com/a/stone_wall_02 |
| Cielo | Kloofendal 48d Partly Cloudy (Pure Sky), 2K | Greg Zaal, Jarod Guest | https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky |

Resolución descargada: 2K JPG (texturas) y 2K HDR (cielo).

## Modelos 3D (CC0)

Sustituyen las cajas del primer prototipo. Siguen siendo de estilo low-poly, no escaneos realistas.

| Uso | Recurso | Autor | Licencia |
| --- | --- | --- | --- |
| Berlina, taxi y patrulla | Car Kit 3.1 (`sedan.glb`, `taxi.glb`, `police.glb`) | Kenney (www.kenney.nl) | CC0 1.0 |
| Clips Idle, Walk, Jog_Fwd y Sprint | Universal Animation Library, `UAL1_Standard.fbx` | Quaternius | CC0 1.0 |
| Cuerpos vestidos | Ultimate Modular Men y Ultimate Modular Women (`assets/models/characters/outfits/`) | Quaternius | CC0 1.0 |
| Árboles de alcorque | Simple Nature Pack (`tree1.glb`, `tree2.glb`, `tree3.glb`) | Quaternius | CC0 1.0 |
| Semáforo | Modular Streets Pack (`traffic_light.glb`) | Quaternius | CC0 1.0 |

Los GLB vestidos no traen clips. Las animaciones de la biblioteca (otro esqueleto, también CC0) se pasan al cuerpo en el espacio del modelo: idle, andar y sprint se ven en el juego. Las manos siguen un poco abiertas y, en el sprint, un pie puede estirarse. Los políticos siguen llamándose Amalia Vesper y Teodoro Llanos solo en `data/characters.json`. No hay caras ni voces de personas reales. Los coches siguen siendo el kit low-poly de Kenney: el juego les pone clearcoat y tinte, y separa las ruedas. No se encontró un pack CC0 de coches más detallado que cupiera con licencia clara.

## Sonido

| Uso | Recurso | Autor | Licencia |
| --- | --- | --- | --- |
| Pasos en hormigón y puñetazo | Impact Sounds (`footstep_concrete_*.ogg`, `impact_punch_medium_000.ogg`) | Kenney | CC0 1.0 |
| Motor, disparo, sirena, ambiente, tráfico, gente, pájaros, metro, puerta y música de menú | `assets/audio/original/*.wav` | Generados para SOLERA (no son grabaciones de terceros) | Código y audio originales, MIT con el resto del proyecto |

## Transporte

| Uso | Recurso | Autor | Licencia |
| --- | --- | --- | --- |
| Ferrocarril del Olivar | Train Kit, `train-electric-city-a` | Kenney (kenney.nl) | CC0 1.0 |
| Subterráneo S1 | Train Kit, `train-electric-subway-a` | Kenney (kenney.nl) | CC0 1.0 |
| Ómnibus L1 | Public Transport Pack, modelo Bus | Quaternius (quaternius.com/packs/publictransport.html) | CC0 1.0 |

El tubo del subterráneo (techo, paredes y luz) es geometría de este prototipo. No hay logotipos ni libreas de operadores reales. Los nombres de las líneas están en `data/transit.json`.

## Materiales y mallas hechas para este prototipo

Cristal, agua, farolas, bancos, papeleras, bolardos, arco y fuente siguen siendo mallas hechas para este prototipo. El cielo en partida es `ProceduralSkyMaterial`: mediodía, atardecer y noche los mueve el reloj, con una luz de relleno para que las fachadas no queden negras cuando el GI no ha convergido. El HDRI de Poly Haven sigue en el repositorio y no es el cielo de la partida. Las fachadas son bloques con zócalo de piedra, bajo comercial, persianas, rótulos inventados, balcones de barrotes y cornisas.

## Fuentes que se pueden usar más adelante

- CC0 preferente: Poly Haven, ambientCG, Kenney, Quaternius.
- CC-BY solo con la atribución escrita en este archivo.
- Mixamo (personajes y animaciones) queda para una fase posterior. El autor del proyecto tendría que descargarlos con su cuenta de Adobe. Este prototipo no depende de ellos y no los incluye.
- Nunca se incorporarán assets extraídos de juegos comerciales.

## OpenStreetMap

La ciudad jugable de esta versión es ficticia (Solera) y no contiene datos de OSM.

`tools/osm/import_osm.py` puede descargar más adelante calles y huellas de edificios. Esos datos son © colaboradores de OpenStreetMap y se distribuyen bajo la licencia ODbL 1.0 (https://www.openstreetmap.org/copyright). Si se generan y se versionan, hay que repetir esa atribución aquí y en el README. El importador no copia nombres de comercios. El archivo `tools/osm/sample_synthetic.json` es un fixture inventado para tests: no es un extracto de OSM.

## Aviso MIT del código

Copyright (c) 2026 SOLERA prototype contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
