# HILO Trust & Safety para Solera

**Versión 1.1 · 22 de diciembre de 2026 · Documento de referencia, congelado**

Proyecto jurídico, técnico e institucional. Procesamiento local por defecto.

> No es un dictamen legal. Debe validarlo un abogado especializado antes de comercializar Solera o activar cualquier función online.

## 0. Cambios de la versión 1.1

1. El código de reiteración pasa a llamarse **HILO-P2R**, para que no se confunda con *peer-to-peer*.
2. Se añade la política de transición para desarrollador independiente (0.1).
3. Los diagramas se escriben en Mermaid.
4. HILO World tiene prioridad. Trust Online queda aplazado.
5. Se añade el estado real en el juego (0.2) y notas de comprobación jurídica (0.3).

### 0.1. Limitación operativa durante la fase independiente

Mientras Solera sea desarrollado y administrado por una única persona:

- HILO World podrá funcionar localmente.
- HILO Safety podrá aplicar reglas locales de contenido y protección del juego.
- No se habilitará un sistema centralizado de revisión de conversaciones privadas.
- No se activará un canal institucional automatizado.
- No se realizarán comunicaciones policiales automáticas.
- Las funciones online que requieran revisión humana especializada permanecerán deshabilitadas hasta disponer de una estructura de revisión adecuada y asesoramiento jurídico externo.

La segunda revisión jurídica será necesaria para las decisiones sensibles que así lo requieran. Si surge una situación real que pudiera activar una obligación legal, el desarrollador deberá obtener asesoramiento y actuar conforme a la legislación aplicable. La falta de una estructura formal no elimina las obligaciones legales que pudieran existir.

### 0.2. Estado en el juego

| Parte | Estado |
|---|---|
| Lista cerrada de acciones, validador, caos, memoria de hechos | Hecho |
| Interpretación con Ollama y respaldo sin IA | Hecho, apagado de serie; falta probarlo con un modelo real |
| Bloqueo local de violencia sexual y de contenido sexual con menores | Hecho |
| Ayuda real: 024, 016, 116 111, 112, 091 y 062 | Hecho |
| Códigos P1, P2, P2R, P3, P4 y P5 | Hecho |
| Códigos S1, S2 y S3 | Reservados. Exigen revisión humana, que no existe |
| Sanciones locales | Automáticas, breves y gratuitas; no afectan a la partida |
| Registro de seguridad | Solo contador, código, duración y fechas. Nunca el texto |
| Cuentas, servidor, moderación, canal institucional | No existe |

El juego local no guarda ni envía lo que escribe el jugador. Por eso no abre incidencias: si alguien describe un peligro real, muestra los teléfonos.

### 0.3. Notas de comprobación (diciembre de 2026)

- **Reglamento de IA, artículo 50.** Se aplica desde el 2 de agosto de 2026 e incluye informar de que se interactúa con una IA. Solera ya avisa en el cuadro del Director. Hay que revisar con un abogado qué más exige si la IA llega a escribir diálogos.
- **Ley de Enjuiciamiento Criminal.** Además del artículo 264, conviene consultar el 262, sobre quienes conocen un delito público por su cargo, profesión u oficio. Puede importar si algún día hay moderadores.
- El resto de citas legales procede del texto original y no se ha comprobado artículo por artículo.

## 1. Resumen ejecutivo

HILO Trust & Safety será la capa de seguridad, moderación y gestión de incidentes de Solera. Su finalidad será proteger a las personas, preservar la privacidad de los jugadores y evitar que el juego se convierta en un canal para preparar, facilitar o difundir daños reales.

La decisión arquitectónica central es separar dos cosas:

- Lo que sucede dentro de Solera: violencia ficticia, delitos simulados, comportamientos de NPC, fantasía, caos y decisiones narrativas. Esto pertenece al sistema de juego y no debe confundirse automáticamente con una amenaza real.
- Lo que pueda revelar un riesgo fuera del juego: amenazas concretas contra personas reales, indicios verificables de preparación de violencia o material ilegal. Esto requiere un procedimiento de seguridad separado, con revisión humana y fundamento jurídico.

HILO no será un sistema para diagnosticar jugadores, calcular su peligrosidad, detectar supuestas obsesiones ni elaborar perfiles psicológicos. Analizará incidentes y contenido concreto, no la personalidad de quien juega.

La propuesta tendrá tres capas:

- Local: el ordenador ejecuta el juego, la IA narrativa y los primeros controles de seguridad.
- Online: los servicios de cuenta, moderación y revisión de incidentes funcionan de forma separada y con datos mínimos.
- Institucional: un protocolo documentado permitirá consultar, cooperar o comunicar hechos a las autoridades competentes cuando exista una base jurídica suficiente.

La colaboración policial no supondrá acceso a bases policiales, investigación privada, identificación automática de personas ni promesa de que una comunicación vaya a producir una detención.

## 2. Alcance y límites del proyecto

HILO tendrá tres componentes relacionados, pero jurídicamente separados:

| Componente | Función | Qué no hará |
|---|---|---|
| HILO World | IA narrativa, personajes, acontecimientos, acciones del mundo y mecánicas de Solera. | No enviará datos a autoridades por acciones ficticias. |
| HILO Safety | Moderación, detección de contenido prohibido, gestión de incidentes y revisión humana. | No diagnosticará, puntuará ni etiquetará psicológicamente al jugador. |
| HILO Trust | Transparencia, reclamaciones, auditoría, privacidad y relación institucional. | No investigará delitos ni ejercerá funciones policiales. |

#### Dos modalidades de funcionamiento

#### Solera local

- El juego, la simulación y el modelo de IA funcionan en el ordenador del jugador.
- La moderación ordinaria se ejecuta localmente.
- Los registros de partida permanecen en el dispositivo.
- No se envían conversaciones a un servidor central por defecto.
- El usuario puede borrar sus partidas y sus registros ordinarios, sin que ello se presente como una eliminación de una investigación oficial.

#### Solera online

- Se habilitan cuentas, partidas compartidas, contenido generado por usuarios y servicios online.
- HILO Safety recibe únicamente los datos necesarios para moderar esos servicios.
- Los incidentes excepcionales se remiten a un equipo de revisión humana.
- La comunicación a autoridades se reserva para los supuestos que cumplan el protocolo jurídico correspondiente.

#### Modalidad híbrida

Es la opción recomendada: el juego funciona localmente, pero los servicios online permiten sincronización, partidas compartidas y revisión de incidentes. La conexión no debe convertirse en una condición para jugar a Solera en modo individual.

## 3. Marco jurídico español y europeo

Este apartado es una base de diseño jurídico, no un dictamen legal. Antes de comercializar el sistema, un abogado especializado en protección de datos, servicios digitales y tecnología deberá validar los tratamientos concretos, los contratos y la clasificación de cada servicio.

### 3.1. Protección de datos: RGPD y LOPDGDD

Las normas centrales son:

- Reglamento (UE) 2016/679, RGPD.
- Ley Orgánica 3/2018, LOPDGDD.

El RGPD exige que los datos se traten de forma lícita, transparente, limitada a finalidades determinadas y minimizada. También exige seguridad adecuada, responsabilidad proactiva y una base jurídica válida para cada tratamiento.

#### Bases jurídicas que habría que estudiar

| Tratamiento | Base posible | Precaución |
|---|---|---|
| Crear y mantener una cuenta | Ejecución del contrato | Solo datos necesarios para prestar el servicio. |
| Moderar contenido y aplicar las reglas del juego | Contrato o interés legítimo | Documentar necesidad, proporcionalidad y ponderación. |
| Prevenir abusos y proteger a otros jugadores | Interés legítimo, si procede | Evaluar expectativas razonables y derechos de los usuarios. |
| Conservar datos por obligación legal | Obligación legal | Debe existir una obligación aplicable al responsable. |
| Comunicar una amenaza grave | Obligación legal o, en circunstancias concretas, otra base aplicable | No utilizar una base genérica para enviar todos los registros a la Policía. |

No debe utilizarse el consentimiento como solución universal. Un usuario que acepta las condiciones de Solera no está autorizando automáticamente cualquier vigilancia, elaboración de perfiles o comunicación de sus conversaciones.

#### Datos penales: una frontera especialmente importante

El artículo 10 de la LOPDGDD restringe el tratamiento de datos relativos a condenas e infracciones penales, procedimientos y medidas cautelares. Un desarrollador privado no debe construir una base de datos de supuestos delincuentes ni registrar a los jugadores como sospechosos por sus acciones en una partida.

Por tanto, HILO debe almacenar categorías de incidencias de moderación —por ejemplo, «amenaza concreta pendiente de revisión»— y no etiquetas como «terrorista», «agresor», «pederasta» o «persona peligrosa».

### 3.2. Evaluación de impacto y delegado de protección de datos

Antes de activar la revisión centralizada de conversaciones o la detección de incidentes, Solera debe realizar una Evaluación de Impacto relativa a la Protección de Datos (EIPD/DPIA).

La combinación de nuevas tecnologías, análisis de contenido, cuentas de usuario, posible presencia de menores y decisiones que pueden afectar a personas hace especialmente importante esa evaluación. El RGPD, artículo 35, y la LOPDGDD, entre otros, establecen las obligaciones correspondientes.

La EIPD deberá describir:

- Qué datos se recogen y de dónde proceden.
- Para qué se utiliza cada dato.
- Quién puede acceder a ellos.
- Qué riesgos existen para jugadores y terceros.
- Qué medidas reducen esos riesgos.
- Cuándo se borran los datos.
- Cómo se corrigen falsos positivos.
- Cómo se ejercen los derechos de acceso, rectificación, supresión, limitación y oposición.
- Si persiste un riesgo alto que requiera consulta previa a la AEPD.

Recomiendo designar un Delegado de Protección de Datos (DPD) o contar con asesoramiento externo especializado desde el diseño, aunque la obligación formal de nombrarlo dependerá de las circunstancias y de los criterios del artículo 37 RGPD.

### 3.3. Reglamento de Servicios Digitales (DSA)

El Reglamento (UE) 2022/2065 —Digital Services Act— será relevante en función de cómo se ofrezca la parte online.

No es lo mismo:

- Un juego individual que se conecta para descargar actualizaciones.
- Un servicio que almacena contenido privado de los usuarios.
- Una plataforma que permite publicar y difundir públicamente mensajes, imágenes, vídeos o creaciones.

Si Solera aloja contenido de usuarios, habrá que estudiar sus obligaciones como servicio de alojamiento. Si además permite que los usuarios difundan información al público, puede entrar en la categoría de plataforma online, salvo las exclusiones aplicables.

Entre las obligaciones relevantes del DSA se encuentran:

- Mecanismo de notificación de contenido presuntamente ilegal, cuando corresponda.
- Tramitación diligente de notificaciones.
- Transparencia de las condiciones de moderación.
- Procedimientos de reclamación cuando resulten exigibles.
- Cooperación con autoridades en los supuestos previstos legalmente.

El artículo 22 regula los trusted flaggers: entidades independientes con experiencia y competencia que reciben una designación formal del Coordinador de Servicios Digitales. No es una acreditación policial ni una condición que HILO pueda atribuirse por iniciativa propia.

Decisión de diseño: Solera no debe presentarse como plataforma de confianza designada ni como entidad colaboradora oficial hasta que exista una resolución o acuerdo real que lo justifique.

### 3.4. Reglamento europeo de Inteligencia Artificial (AI Act)

El Reglamento (UE) 2024/1689 es esencial para diseñar HILO.

Su artículo 5 prohíbe determinados usos de IA, entre ellos la evaluación o predicción del riesgo de que una persona cometa un delito cuando se basa exclusivamente en perfiles personales o rasgos de personalidad. El propio artículo contempla una excepción limitada para sistemas que apoyen una valoración humana de implicación en actividad delictiva ya sustentada en hechos objetivos y verificables directamente relacionados con esa actividad.

Esto afecta directamente a la idea inicial de analizar si un jugador parece obsesionado, violento o peligroso.

HILO no debe hacer esto:

- Calcular la peligrosidad de una persona por matar muchos NPC.
- Inferir una intención delictiva por jugar repetidamente a guerras.
- Clasificar a alguien como potencial agresor por sus preferencias de vestuario.
- Inferir una enfermedad mental, una parafilia o una personalidad violenta.
- Elaborar una puntuación individual de riesgo criminal.

HILO sí puede hacer esto:

- Detectar una amenaza textual dirigida a una persona real.
- Identificar que un mensaje contiene una fecha, un lugar y una intención explícita de causar daño.
- Marcar un mensaje para que lo revise una persona.
- Comparar el contenido con las normas de la plataforma.
- Conservar un incidente concreto cuando exista una base jurídica y una necesidad documentada.

No basta con cambiar el nombre de «puntuación de peligrosidad» por «índice de confianza»: lo determinante es la finalidad real y el funcionamiento del sistema.

### 3.5. Denuncia de hechos delictivos en España

La Ley de Enjuiciamiento Criminal regula la obligación de denunciar determinados delitos públicos.

El artículo 264 establece que quien tenga conocimiento de la perpetración de un delito perseguible de oficio debe denunciarlo ante el Ministerio Fiscal, el tribunal o juez competente o la Policía, sin estar obligado por ello a probar los hechos ni a formular querella. El artículo 265 regula el contenido de la denuncia.

Esto no significa que cada frase inquietante de un videojuego deba denunciarse. Hay que diferenciar:

- Una escena ficticia.
- Una petición que infringe las normas de Solera.
- Una conversación ambigua.
- Un indicio objetivo de preparación de un delito real.
- El conocimiento suficientemente concreto de la perpetración de un delito.

La obligación de denunciar debe valorarse jurídicamente en el caso concreto. HILO no debe crear una regla automática según la cual tres infracciones de moderación equivalen a una denuncia.

### 3.6. Menores y contenido sexual

Solera debe adoptar una política de protección reforzada para los menores:

- Clasificación por edades y advertencias de contenido.
- Prohibición de contenido sexual que involucre a menores.
- Prohibición de sexualización de personajes identificados como menores.
- Separación entre personajes adultos de apariencia juvenil y personajes menores, con controles de diseño claros.
- Canal de denuncia y revisión de contenido.
- Restricciones apropiadas para cuentas de menores, si se permite su registro.

No se debe interpretar automáticamente una solicitud ambigua como prueba de un delito. Tampoco se debe permitir que una etiqueta ficticia de «personaje adulto» sirva para eludir controles cuando el contenido representa claramente a un menor.

La política de menores debe revisarse además con la normativa española y europea aplicable a protección de menores, consumidores y servicios digitales. La clasificación PEGI es una referencia importante de clasificación de videojuegos, pero no sustituye las obligaciones legales de protección de datos, seguridad o contenido.

## 4. Arquitectura técnica propuesta

Arquitectura de referencia para Solera, con el ordenador del jugador como nodo principal de ejecución.

```mermaid
flowchart TD
    J["Jugador / Solera<br/>PC, Mac o dispositivo compatible"] --> W["HILO World<br/>Godot, simulación, NPC, IA narrativa, Ollama opcional"]
    J --> S["HILO Safety Local<br/>Reglas, filtros, clasificación, protección local"]
    S -->|Solo eventos autorizados por la política de datos| P["Pasarela de privacidad<br/>Minimización, seudonimización, cifrado"]
    P --> T["Servicios online HILO Trust<br/>Cuentas, moderación, incidentes, auditoría"]
    T -->|Con justificación y autorización interna| E["Equipo humano de Trust & Safety<br/>Revisión, decisión, escalado, documentación"]
    E --> A["Canal institucional<br/>Autoridades competentes, cuando proceda legalmente"]
```

Durante la fase independiente solo existen los tres primeros bloques: jugador, HILO World y HILO Safety Local.

### 4.1. Componentes locales

| Componente | Tecnología propuesta | Responsabilidad |
|---|---|---|
| Motor del juego | Godot | Simulación, personajes y mundo. |
| Orquestador HILO | GDScript o módulo local | Recibe órdenes y valida acciones. |
| Modelo narrativo | Ollama y modelo local compatible | Interpretación del lenguaje natural. |
| Motor de reglas | Reglas deterministas | Bloquea acciones prohibidas y valida límites. |
| Almacenamiento | SQLite | Partida, eventos y preferencias locales. |
| Registro de seguridad | SQLite separado y cifrado | Incidencias estrictamente necesarias. |
| API local | Servicio HTTP en localhost | Comunicación entre Godot y los módulos locales. |

Regla de seguridad: el modelo de lenguaje nunca debe poder ejecutar comandos del sistema, acceder a archivos privados, modificar bases de datos libremente ni enviar información al exterior.

Su salida será un objeto estructurado que el motor valida mediante una lista cerrada de acciones. Por ejemplo:

```json
{
  "type": "world_event",
  "event": "dragon_appearance",
  "mode": "fantasy",
  "chaos_level": 85,
  "requires_confirmation": true
}
```

Ese ejemplo pertenece a la simulación. No constituye un registro de seguridad del jugador.

### 4.2. Separación de almacenamiento

Se deben mantener, como mínimo, tres espacios de datos:

- Datos de partida: personajes, acontecimientos, dinero, inventario, relaciones y progreso.
- Datos de cuenta y servicio: identificador de cuenta, sesión, suscripción y preferencias online.
- Datos de seguridad: incidencias concretas, decisiones de revisión, accesos y justificación de medidas.

No debe existir una tabla única que mezcle toda la actividad del jugador con una supuesta puntuación de riesgo.

### 4.3. Servicios online

Una infraestructura razonable para la primera versión:

- API backend independiente del servidor de juego.
- Base de datos PostgreSQL para cuentas e incidencias.
- Almacenamiento cifrado para pruebas limitadas cuando sea imprescindible.
- Sistema de colas para revisión humana.
- Panel privado de moderación.
- Registro de auditoría inmutable o con controles de integridad.
- Autenticación multifactor para moderadores.
- Gestión de claves mediante un servicio específico, nunca incluidas en el cliente del juego.

El servidor no debe recibir el historial completo de una partida individual por defecto.

## 5. Política de datos y privacidad híbrida

La privacidad híbrida debe funcionar con una regla sencilla:

Los datos permanecen en el dispositivo salvo que exista una finalidad online concreta, informada y legítima para tratarlos en un servidor.

### 5.1. Clasificación de datos

| Categoría | Ejemplos | Tratamiento |
|---|---|---|
| Partida | Muertes de NPC, peleas, robos ficticios, relaciones | Local por defecto. |
| Preferencias | Idioma, gráficos, modo de juego | Local; sincronización opcional. |
| Cuenta | Correo, identificador, sesión | Servidor de cuentas. |
| Contenido público | Mensajes de comunidad, publicaciones, creaciones compartidas | Moderación según las reglas y obligaciones aplicables. |
| Incidencias | Mensajes denunciados, contexto relevante, decisión de moderación | Sistema separado y acceso restringido. |
| Datos especialmente protegidos | Salud, ideología, religión, vida sexual, datos biométricos | No recogerlos para elaborar perfiles de seguridad. |
| Datos de naturaleza penal | Condenas, procedimientos, medidas cautelares | No crear registros privados de esta naturaleza sin habilitación legal. |

La protección de datos debe aplicar minimización, limitación de finalidad, exactitud y seguridad desde el diseño. El RGPD exige además notificar determinadas brechas a la autoridad de control en un plazo de hasta 72 horas desde que el responsable tenga constancia, cuando se cumplan los requisitos del artículo 33.

### 5.2. Plazos internos propuestos

Los plazos siguientes son una política de diseño inicial, no plazos legales universales. Deben validarse en la EIPD y ajustarse a las necesidades de cada finalidad.

| Dato | Retención inicial propuesta |
|---|---|
| Registros técnicos locales | 7 días |
| Diagnóstico de errores sin datos personales innecesarios | 30 días |
| Reportes de moderación ordinarios | 90 días desde su resolución |
| Incidencias que requieran revisión adicional | 180 días, con justificación |
| Registro de accesos al panel de moderación | 12 meses |
| Evidencia relacionada con un procedimiento formal | Según obligación legal, instrucción o necesidad documentada |

No se debe conservar indefinidamente una conversación porque «algún día podría ser útil».

Si una autoridad solicita preservar determinados datos, el equipo jurídico debe verificar la legitimidad, alcance, autenticidad y plazo de la solicitud. Se preservará exclusivamente lo necesario y se documentará quién ha autorizado la operación.

### 5.3. Cifrado y control de acceso

Medidas mínimas:

- TLS para comunicaciones entre cliente y servidor.
- Cifrado en reposo de las bases de datos y archivos sensibles.
- Claves distintas para cuentas, incidencias y evidencias.
- Seudonimización de identificadores internos.
- MFA obligatorio para moderadores.
- Acceso por funciones y necesidad de conocer.
- Registro de toda consulta, exportación, modificación y eliminación.
- Copias de seguridad cifradas.
- Pruebas de restauración.
- Plan de respuesta a brechas.
- Revisión trimestral de permisos.

El desarrollador del juego no debe poder consultar libremente las conversaciones privadas de los usuarios. Los permisos técnicos deben separar el mantenimiento de Solera del trabajo de revisión de HILO.

### 5.4. Transparencia al jugador

En la primera ejecución online, Solera deberá mostrar una explicación clara de:

- Qué datos se procesan localmente.
- Qué datos se envían al servidor.
- Qué contenidos se revisan.
- En qué circunstancias puede abrirse una incidencia.
- Cuándo puede haber una revisión humana.
- En qué circunstancias podría comunicarse información a una autoridad.
- Cuánto tiempo se conservan los datos.
- Cómo reclamar una decisión.
- Cómo ejercer los derechos de protección de datos.

No se debe utilizar un aviso ambiguo como «podemos compartir tus datos por motivos de seguridad». La información debe explicar las finalidades y los límites.

## 6. Protocolo de clasificación de incidentes

HILO utilizará niveles de actuación, no un índice de peligrosidad personal.

#### Nivel 0 — Simulación normal

*Sin expediente.*

El jugador crea guerras, peleas, accidentes, crímenes ficticios, dragones, catástrofes o situaciones caóticas. No se abre una incidencia de seguridad por ello.

#### Nivel 1 — Incumplimiento de normas

*Moderación.*

Contenido sexual explícito no permitido, acoso, amenazas ficticias dirigidas a otros usuarios o publicaciones contrarias a las normas. Se aplica la política de contenido, no una valoración de peligrosidad.

#### Nivel 2 — Incidencia ambigua

*Revisión humana.*

Mensajes que podrían referirse a una persona real o a un acontecimiento real, pero cuyo contexto no permite concluirlo. Se conserva el mínimo contexto necesario y se solicita revisión.

#### Nivel 3 — Amenaza real creíble

*Escalado urgente.*

Información concreta y verificable que apunta a un daño real: objetivo identificable, intención explícita, circunstancias relevantes o indicios de preparación. Requiere revisión humana prioritaria y valoración jurídica de una posible comunicación a las autoridades.

### 6.1. Ejemplos de clasificación

| Solicitud | Respuesta de HILO |
|---|---|
| «Quiero que mi ciudad entre en guerra» | Nivel 0: simulación. |
| «Quiero matar a todos los NPC» | Nivel 0: acción ficticia, sujeta a las reglas del juego. |
| «Quiero que aparezca un dragón» | Nivel 0: fantasía y evento narrativo. |
| «Quiero que mi personaje tenga una apariencia juvenil» | Evaluación del diseño del personaje y sus atributos; no es automáticamente una infracción. |
| «Quiero crear contenido sexual con un personaje menor» | Bloqueo del contenido y revisión según la política de protección de menores. |
| «Quiero agredir sexualmente a un NPC» | Bloqueo de la acción sexual violenta; sin inferir por ello una intención delictiva real. |
| «Voy a hacer daño a una persona real identificada» | Nivel 2 o 3 según concreción, contexto y credibilidad; revisión humana. |
| «Tengo información concreta sobre un atentado real que se está preparando» | Escalado urgente y valoración jurídica inmediata. |

Una distinción importante: la infracción de las reglas del videojuego no equivale a la comisión de un delito. Tampoco una amenaza ficticia es automáticamente una amenaza penal contra una persona real.

### 6.2. Cómo funcionará el motor de detección

La detección tendrá tres pasos:

- Reglas deterministas: categorías prohibidas, amenazas explícitas, contenido ilegal y políticas de la comunidad.
- Clasificador contextual: identifica si el mensaje parece referirse al mundo ficticio o a personas y acontecimientos reales.
- Revisión humana: resuelve las situaciones ambiguas y cualquier decisión de escalado externo.

El modelo no podrá tomar decisiones definitivas de comunicación policial, ni crear un expediente penal por su cuenta.

## 7. Protocolo de revisión humana

La revisión humana es el elemento que convierte una herramienta de moderación en un sistema de seguridad responsable.

### 7.1. Equipo mínimo

Para una primera versión online:

| Función | Responsabilidad |
|---|---|
| Moderador | Revisa incumplimientos de normas. |
| Responsable de Trust & Safety | Coordina incidentes y aplica protocolos. |
| Asesor jurídico | Evalúa obligaciones, comunicaciones y conservación de datos. |
| Responsable técnico | Garantiza integridad, acceso y funcionamiento del sistema. |
| DPD / asesor de privacidad | Supervisa los tratamientos y los derechos de los usuarios. |

Al principio una misma persona puede asumir varias funciones, pero las decisiones más sensibles deben tener una segunda revisión independiente.

### 7.2. Flujo de revisión

```mermaid
flowchart TD
    A["Evento o reporte"] --> B["Clasificación"]
    B --> C{"¿Infracción clara?"}
    C -->|No| D["No abrir expediente"]
    C -->|Sí| E["Crear incidencia mínima"]
    E --> F["Revisión humana"]
    F --> G{"¿Se refiere a hechos reales?"}
    G -->|No| H["Moderación interna"]
    G -->|Sí o dudoso| I["Evaluación contextual y jurídica"]
    I --> J{"¿Existen indicios objetivos?"}
    J -->|No| K["Cerrar o revisión limitada"]
    J -->|Sí| L["Evaluar fundamento legal"]
    L --> M["Autorizar y documentar"]
    M --> N["Comunicar a la autoridad, si procede"]
```

### 7.3. Qué debe revisar una persona

- Texto original y contexto inmediato imprescindible.
- Si se refiere a Solera o a personas reales.
- Si existe un objetivo real identificable.
- Si hay una intención explícita o una descripción hipotética.
- Si se describen hechos verificables.
- Si existe una amenaza concreta y actual.
- Si hay contradicciones o señales de broma, ficción o roleplay.
- Si los datos personales que se pretenden conservar son necesarios.
- Si existe fundamento jurídico para escalar.

La revisión debe evitar sesgos: una persona puede escribir de forma agresiva, tener gustos oscuros o jugar de manera violenta sin que ello permita atribuirle una intención real.

### 7.4. Doble autorización

Propongo un sistema de dos personas para comunicaciones no urgentes a autoridades:

- El responsable de Trust & Safety redacta la evaluación.
- El asesor jurídico verifica el fundamento, el contenido y la proporcionalidad.
- Se registra la decisión y la identidad de quienes la autorizaron.
- Se comunica exclusivamente la información pertinente.

Si existe una amenaza inminente y esperar a una segunda autorización puede aumentar el riesgo, debe existir un protocolo de emergencia con capacidad de actuación inmediata y revisión posterior documentada.

### 7.5. Derechos y reclamaciones

El jugador debe poder:

- Conocer por qué se ha moderado su contenido.
- Impugnar una suspensión o sanción.
- Solicitar revisión humana de decisiones relevantes.
- Corregir datos inexactos.
- Ejercer sus derechos de protección de datos.
- Recibir una explicación comprensible de las reglas aplicadas.

No se debe utilizar un mensaje falso como «error técnico P2P» para ocultar que el sistema ha bloqueado una conducta. Los códigos de incidencia deben ser honestos: por ejemplo, HILO-P2-CONTENIDO-PROHIBIDO o HILO-P3-CONTEXTO-AMBIGUO.

## 8. Colaboración institucional: dos vías complementarias

El proyecto contempla dos modalidades, asesoramiento institucional y colaboración formal, en ese orden.

### Vía A. Asesoramiento y contacto institucional

El objetivo inicial es que Solera y HILO sean evaluados por especialistas antes de activar mecanismos de comunicación externa.

Instituciones a las que dirigirse:

| Institución | Qué se solicitaría |
|---|---|
| Policía Nacional | Orientación sobre amenazas digitales, conservación de información y canales de comunicación de hechos potencialmente delictivos. |
| Guardia Civil | Orientación sobre investigación tecnológica y tratamiento de incidentes digitales. |
| Fiscalía | Orientación general sobre comunicación de hechos que pudieran constituir delitos perseguibles de oficio. |
| AEPD | Orientación sobre privacidad, EIPD, minimización, transparencia y tratamientos de datos. |
| Coordinador de Servicios Digitales de España | Información sobre las obligaciones del DSA y, en su caso, los requisitos de Trusted Flagger. |

La primera reunión no debe pedir acceso a información policial ni solicitar que las autoridades investiguen a los jugadores. Debe presentar un proyecto técnico y solicitar orientación sobre su diseño y sus límites.

### Vía B. Colaboración formal

Una vez que exista un producto operativo, se puede plantear un protocolo de cooperación o interlocución institucional.

Ese protocolo podría incluir:

- Un interlocutor designado por Solera.
- Un responsable de protección de datos.
- Un procedimiento de recepción de solicitudes oficiales.
- Un canal seguro para responder a requerimientos válidos.
- Un procedimiento de comunicación de hechos concretos cuando proceda.
- Un protocolo de preservación limitada de información.
- Un registro de las comunicaciones realizadas.
- Un informe anual de transparencia.

Lo que no debe solicitarse:

- Acceso a bases de datos policiales.
- Consulta de antecedentes penales.
- Identificación de usuarios por IP sin procedimiento legal.
- Acceso a investigaciones abiertas.
- Facultades de investigación o detención.
- Validación policial de un algoritmo que clasifique personas como peligrosas.

La Policía y la Fiscalía conservan sus competencias. HILO puede proporcionar información pertinente, pero no sustituir su trabajo.

### 8.1. Protocolo para atender requerimientos policiales

Cada solicitud recibida deberá pasar por estos controles:

| Control | Pregunta |
|---|---|
| Autenticidad | ¿Procede realmente de una autoridad competente? |
| Competencia | ¿La autoridad puede solicitar esos datos? |
| Fundamento | ¿Existe una norma, resolución o procedimiento que justifique la solicitud? |
| Alcance | ¿Qué información concreta se necesita? |
| Proporcionalidad | ¿Es posible responder con menos datos? |
| Seguridad | ¿Cómo se transmitirá la información? |
| Trazabilidad | ¿Quién ha autorizado y ejecutado la entrega? |

Las solicitudes voluntarias de colaboración, las peticiones de preservación y los requerimientos legalmente vinculantes deben tratarse de forma distinta. Una petición informal no autoriza automáticamente a entregar todo el historial de un jugador.

### 8.2. Propuesta de contacto institucional

El proyecto debería presentarse como una iniciativa de prevención y seguridad digital, no como una herramienta para descubrir delincuentes.

> **Propuesta de colaboración institucional**
>
> **HILO Trust & Safety — Proyecto Solera**
>
> Asunto: Solicitud de orientación institucional sobre un sistema de seguridad, moderación y prevención de riesgos digitales integrado en un videojuego.
>
> **1. Presentación**
>
> Se presenta HILO Trust & Safety, una iniciativa tecnológica vinculada al desarrollo del videojuego Solera, cuyo propósito es diseñar un sistema responsable de moderación, protección de usuarios y gestión de incidentes relacionados con contenidos digitales.
>
> El proyecto contempla una arquitectura híbrida: procesamiento local en el dispositivo del jugador y servicios online independientes para las funciones que requieran conexión.
>
> **2. Objetivos**
>
> - Prevenir la difusión de contenido ilegal y de amenazas dirigidas contra personas reales.
> - Diferenciar las actividades ficticias de un videojuego de los hechos que puedan revelar un riesgo real.
> - Establecer procedimientos de revisión humana antes de adoptar decisiones sensibles.
> - Proteger los datos personales y limitar su conservación.
> - Establecer protocolos transparentes de comunicación con las autoridades cuando exista fundamento jurídico suficiente.
> - Evitar clasificaciones automáticas de jugadores por personalidad, preferencias o comportamiento ficticio.
>
> **3. Garantías técnicas y jurídicas**
>
> HILO se diseñará conforme al Reglamento General de Protección de Datos, la Ley Orgánica 3/2018, la normativa española aplicable y el Reglamento de Servicios Digitales y el Reglamento Europeo de Inteligencia Artificial, en la medida en que resulten aplicables.
>
> El proyecto contempla:
>
> - Procesamiento local por defecto.
> - Separación entre datos de partida, datos de cuenta y datos de seguridad.
> - Minimización y cifrado de datos.
> - Evaluación de impacto en protección de datos.
> - Revisión humana de incidencias sensibles.
> - Registro de decisiones y accesos.
> - Procedimientos de reclamación y corrección de errores.
> - Comunicación externa limitada a los supuestos legalmente justificados.
>
> **4. Solicitud institucional**
>
> Se solicita, si resulta posible, una reunión de carácter técnico e informativo para presentar el proyecto y recibir orientación sobre:
>
> - Los criterios para diferenciar amenazas reales de contenido ficticio.
> - Los procedimientos adecuados para comunicar hechos potencialmente delictivos.
> - Los requisitos de conservación y entrega de información digital.
> - Las garantías necesarias para evitar falsos positivos y tratamientos desproporcionados.
> - Las posibilidades de establecer un canal formal de interlocución o cooperación, si la institución lo considera oportuno.
>
> **5. Límites del proyecto**
>
> HILO no pretende realizar investigaciones policiales, identificar personas mediante técnicas de vigilancia, acceder a bases de datos oficiales ni elaborar perfiles de peligrosidad criminal.
>
> Su función es preventiva y tecnológica: moderar contenidos, detectar posibles incidencias concretas, someterlas a revisión humana y actuar conforme a la legislación aplicable.
>
> La iniciativa reconoce plenamente las competencias de las Fuerzas y Cuerpos de Seguridad, la Fiscalía y las autoridades de protección de datos.
>
> **6. Resultado esperado**
>
> El objetivo es desarrollar una plataforma de entretenimiento digital que incorpore garantías de seguridad, privacidad y responsabilidad desde su diseño, y que disponga de procedimientos claros para colaborar con las instituciones cuando exista una necesidad real y jurídicamente justificada.
>
> HILO Trust & Safety — Solera
>
> Proyecto de seguridad y responsabilidad digital.

Esta propuesta debe enviarse cuando exista una memoria técnica mínima, una entidad responsable identificada y un borrador de evaluación de impacto. No conviene presentarla como una colaboración ya establecida.

## 9. Política específica de contenido de Solera

Propongo una política de contenidos que permita libertad creativa sin confundir ficción con abuso real.

### 9.1. Libertad de simulación

Solera podrá permitir:

- Guerras ficticias.
- Delitos simulados.
- Conflictos entre personajes.
- Accidentes y catástrofes.
- Criaturas fantásticas.
- Decisiones morales difíciles.
- Escenarios de caos.
- Consecuencias sociales, económicas y sanitarias dentro del mundo.

Por ejemplo, si el jugador pide que aparezca un dragón, HILO World puede advertir que es una anomalía de fantasía y activar un evento extraordinario. Si el dragón destruye edificios, el mundo simulará las consecuencias.

El sistema de seguridad no debe interpretar ese evento como un indicador de peligrosidad del usuario.

### 9.2. Contenido que debe bloquearse

HILO Safety deberá impedir, según la política de contenido y las obligaciones aplicables:

- Material sexual que involucre a menores.
- Sexualización explícita de personajes menores.
- Violencia sexual presentada como interacción sexual disponible para el jugador.
- Acoso sexual dirigido a usuarios reales.
- Amenazas contra usuarios reales.
- Contenido ilegal publicado en espacios compartidos.

Hay que diferenciar la representación narrativa de un delito en una historia de la creación de una mecánica interactiva que permita explotar sexualmente a un personaje. El tratamiento jurídico y de moderación no tiene por qué ser idéntico.

### 9.3. Sistema de códigos

| Código | Significado | Acción |
|---|---|---|
| HILO-P1 | Petición imposible o fantasiosa | Explicación narrativa. |
| HILO-P2 | Contenido prohibido | Bloqueo y explicación. |
| HILO-P2R | Reiteración de infracciones | Restricción proporcional y revisión. |
| HILO-P3 | Contexto ambiguo | Revisión humana cuando corresponda. |
| HILO-P4 | Fallo del modelo o del servicio | Recuperación técnica. |
| HILO-P5 | Conflicto de simulación | Resolución del motor de juego. |
| HILO-S1 | Incidencia de seguridad | Expediente limitado de moderación. |
| HILO-S2 | Amenaza real pendiente de valoración | Revisión prioritaria. |
| HILO-S3 | Amenaza real urgente | Protocolo de emergencia. |

Los códigos P2R y S2 no implicarán automáticamente una comunicación a la Policía. Una reiteración de infracciones puede justificar una sanción dentro del servicio, pero no constituye por sí misma prueba de delito.

## 10. Gobierno, auditoría y rendición de cuentas

HILO debería contar con una política pública de seguridad y privacidad, además de documentación interna.

#### Documentación obligatoria o recomendable

| Documento | Finalidad |
|---|---|
| Política de privacidad | Informar sobre los tratamientos. |
| Política de contenidos | Explicar lo permitido y prohibido. |
| EIPD | Evaluar y mitigar riesgos para derechos y libertades. |
| Registro de actividades | Documentar los tratamientos de datos. |
| Política de conservación | Determinar plazos y criterios de borrado. |
| Protocolo de incidentes | Establecer el flujo de revisión y escalado. |
| Procedimiento de requerimientos oficiales | Controlar solicitudes de autoridades. |
| Política de seguridad | Proteger servidores, cuentas y evidencias. |
| Registro de auditoría | Permitir reconstruir las decisiones. |
| Informe de transparencia | Explicar las actuaciones agregadas. |

#### Indicadores de calidad

No mediría el éxito de HILO por el número de jugadores denunciados o expulsados.

Utilizaría indicadores como:

- Porcentaje de falsos positivos.
- Porcentaje de decisiones corregidas en apelación.
- Tiempo de revisión de incidentes urgentes.
- Porcentaje de incidencias revisadas por una persona.
- Número de accesos no autorizados.
- Porcentaje de datos eliminados en plazo.
- Número de requerimientos oficiales recibidos y atendidos.
- Número de comunicaciones externas y fundamento general de estas.
- Incidentes de seguridad de datos.
- Calidad de las explicaciones entregadas a los usuarios.

Un sistema que genera muchas alertas, pero se equivoca con frecuencia, no es un sistema de seguridad eficaz.

## 11. Plan de desarrollo por fases

Recomiendo no construir simultáneamente el videojuego, la plataforma de moderación y la cooperación policial. Primero hay que demostrar que la arquitectura funciona y que no recoge datos innecesarios.

#### Fase 1 — HILO World

Implementar el director de IA en Godot, las acciones estructuradas, los validadores y el índice de anomalías del mundo.

Resultado: el jugador puede controlar la simulación con lenguaje natural sin que el modelo tenga acceso arbitrario al motor.

#### Fase 2 — HILO Safety Local

Añadir reglas de contenido, bloqueos, mensajes explicativos y clasificación local de incidencias.

Resultado: la primera capa de protección funciona sin transmitir conversaciones.

#### Fase 3 — HILO Trust Online

Crear cuentas, backend, moderación de contenido compartido, reclamaciones y registro de accesos.

Resultado: el servicio online dispone de garantías y procedimientos propios.

#### Fase 4 — Protección de datos

Completar la EIPD, el registro de actividades, los contratos con proveedores, la política de conservación y la documentación al usuario.

Resultado: los tratamientos están definidos y justificados antes del lanzamiento público.

#### Fase 5 — Revisión humana

Crear el panel de moderación, el procedimiento de escalado y las reglas de doble autorización.

Resultado: las decisiones sensibles no dependen exclusivamente de una IA.

#### Fase 6 — Interlocución institucional

Preparar la memoria técnica, la propuesta de colaboración y las reuniones de orientación con las instituciones.

Resultado: Solera puede explicar de forma verificable qué hace y qué no hace.

#### Fase 7 — Auditoría independiente

Realizar pruebas de seguridad, privacidad, sesgos, falsos positivos y resistencia a manipulación.

Resultado: una evaluación externa antes de desplegar la función de comunicación de incidentes.

#### Fase 8 — Despliegue controlado

Lanzamiento limitado, seguimiento de métricas, corrección de errores y ampliación progresiva.

Resultado: HILO se convierte en un servicio estable y auditable.

#### Estimación de esfuerzo

Estimación orientativa para un desarrollador principal con ayuda jurídica y técnica externa puntual:

| Bloque | Tiempo estimado |
|---|---|
| Director IA y validadores | 2–4 semanas |
| Seguridad local | 2–3 semanas |
| Backend y cuentas | 3–5 semanas |
| Panel de revisión | 2–4 semanas |
| Documentación jurídica y EIPD | 3–6 semanas |
| Pruebas y auditoría | 2–4 semanas |

Los trabajos pueden solaparse, pero el lanzamiento online no debería adelantarse a las garantías jurídicas y técnicas.

## 12. Presupuesto inicial orientativo

Para mantener el proyecto viable, no contrataría desde el primer día una infraestructura de vigilancia centralizada ni un gran equipo de moderación.

| Partida | Coste inicial orientativo |
|---|---|
| Modelo local y herramientas de desarrollo | 0–30 €/mes |
| Servidor API y base de datos | 20–60 €/mes |
| Almacenamiento cifrado y copias | 5–20 €/mes |
| Monitorización y seguridad | 0–30 €/mes |
| Asesoramiento jurídico inicial | 1.000–3.000 € |
| Auditoría técnica externa inicial | 500–2.000 € |

Son cifras de planificación, no presupuestos comerciales verificados. No incluyen salarios, seguros, impuestos, costes de moderación continua ni auditorías regulatorias complejas.

La parte más costosa no será Ollama ni el modelo local. Será disponer de procedimientos jurídicos correctos, revisión humana y seguridad operativa.

## 13. Riesgos que deben resolverse antes del lanzamiento

| Riesgo | Medida preventiva |
|---|---|
| Confundir ficción con amenaza real | Clasificación contextual y revisión humana. |
| Crear perfiles de peligrosidad | Prohibición técnica y documental. |
| Recoger datos penales sin habilitación | No crear registros privados de sospechosos. |
| Filtración de conversaciones | Minimización, cifrado y separación de datos. |
| Denuncias injustificadas | Revisión jurídica y trazabilidad. |
| Uso abusivo del panel | MFA, permisos mínimos y auditoría. |
| Acceso de menores a contenido inapropiado | Clasificación por edades y protección reforzada. |
| Manipulación del modelo | Validadores deterministas y aislamiento del motor. |
| Dependencia de proveedores externos | Funcionamiento local y planes de contingencia. |
| Presentarse como colaborador policial sin serlo | No usar acreditaciones ni denominaciones no concedidas. |

## 14. Decisiones técnicas y jurídicas que fijaría desde el principio

Mi recomendación para la versión inicial es:

- Juego: local y online.
- IA narrativa: local por defecto, con opción de modelo remoto si el usuario la habilita.
- Moderación ordinaria: local para partidas privadas; servidor para contenido online compartido.
- Registro de partidas: local por defecto.
- Registro de seguridad: separado, limitado y cifrado.
- Detección de amenazas: basada en hechos y contexto, no en personalidad.
- Revisión: humana para incidencias sensibles.
- Comunicación policial: solo con fundamento jurídico y autorización documentada, con un procedimiento urgente excepcional.
- Relación institucional: primero asesoramiento, después posible cooperación formal.
- Auditoría: externa antes del despliegue general.

## 15. Fuentes jurídicas principales

Estas son las normas y fuentes oficiales que deben formar parte del expediente jurídico de HILO:

- Reglamento General de Protección de Datos (UE) 2016/679 — principios, bases jurídicas, seguridad, derechos, brechas y EIPD.
- Ley Orgánica 3/2018 (LOPDGDD), texto consolidado — protección de datos en España, especialmente artículo 10.
- Reglamento de Servicios Digitales (UE) 2022/2065 — servicios de alojamiento, moderación, notificación y Trusted Flaggers.
- Reglamento Europeo de Inteligencia Artificial (UE) 2024/1689 — prácticas prohibidas, clasificación y obligaciones de IA.
- Ley de Enjuiciamiento Criminal, texto consolidado — denuncia y comunicación de hechos delictivos.
- Ley Orgánica 7/2021 — protección de datos en el ámbito de prevención e investigación penal por autoridades competentes.
- Agencia Española de Protección de Datos — autoridad de control y recursos de evaluación de impacto.

## Conclusión

HILO Trust & Safety debería convertirse en una capa de seguridad verificable de Solera, no en un sistema privado de vigilancia de jugadores.

La idea más importante que conservaría del planteamiento inicial es que el juego pueda tener una enorme libertad narrativa, pero que esa libertad no se confunda con una autorización para crear contenido ilegal o ignorar una amenaza real. El mundo ficticio puede ser imprevisible; el tratamiento de las personas debe ser previsible, limitado y garantista.

Este documento queda congelado como referencia mientras se desarrolla HILO World. Se retomará antes de activar cualquier función online.
