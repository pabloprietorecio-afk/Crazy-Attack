# Campeonato mundial de Toy Soldier Z

## Cómo probarlo

Desde el menú pulsa **Campeonato mundial** y después **Practicar sin enviar puntuación**. Mueve el pelotón igual que en campaña. Puedes pausar, reintentar o salir. La ficha se abre desde **Mi historial militar** o tocando la divisa. Los controles de Google se habilitan cuando hay recursos propios y complemento Android. La práctica, el expediente, la campaña y los entrenamientos funcionan localmente.

## Reglas 1

La semana cambia en domingo a las 07:00 UTC, según [Play Games](https://developer.android.com/games/pgs/leaderboards). Se rota por dormitorio, baño y cocina con sus jefes. Cada semana tiene una semilla común. El préstamo equivale a 15 soldados iniciales, cuartel 6, taller 4, un sargento y un capitán incluidos. La sede es de nivel 1. Sin ventajas personales, reanimaciones ni pagos. La misión usa la curva de la misión 2 en Pesadilla (índice 2, TIER 3), 880 metros y un límite de 9000 pasos de 1/30 s. La reserva de vida y la protección del jefe se ajustan al 40 % para el reto. Esta calibración viene de simulaciones y queda pendiente contrastarla con jugadores.

- Victoria = 1 000 000 + (9000 − pasos) × 1000 + supervivientes, con tope de 999 supervivientes.
- Derrota = tramo × 1000 + daño. Ambos componentes están entre 0 y 999. El tramo es la fracción recorrida multiplicada por 999 y truncada. El daño se mide en milésimas de la vida del jefe.
- En igualdad de ambos componentes hay empate. Se mantiene la primera marca idéntica. La mejor derrota da 999 999 puntos y la victoria mínima da 1 000 000. El cliente nunca calcula un puesto mundial.
- La práctica guarda la marca por semana y versión en el dispositivo. Un cambio de semana o salto de reloj invalida el registro. Los envíos oficiales requieren sesión, reloj de red de Android 13 o posterior, desfase máximo de 5 s, más de 7 min para empezar y más de 2 min para enviar. Un intento sin confirmación no se reenvía en otra semana. Antes de cambiar reglas hay que separar el marcador por versión y retirar la versión anterior. Sin servidor no se puede certificar ni la integridad del cliente ni el momento de recepción por Google.

## Configuración pendiente

En la consulta de solo lectura del 13 de diciembre de 2026 la [configuración del juego](https://play.google.com/console/u/0/developers/5341725971248496818/app/4975068395302622426/games/configuration) ofrece elegir un proyecto. La prueba cerrada de Android no acredita acceso a Play Games. No se creó ni vinculó ningún proyecto, ni se cambió la publicación.

1. Vincular un proyecto exclusivo del juego. Comprobar la huella SHA-1 del certificado de firma de Play, el cliente Android para com.pabloprieto.crazyattack, consentimiento, privacidad, partidas guardadas y acceso a los testers de servicios. El certificado no se pudo verificar en la vista disponible.
2. En scripts/play_toy.gd completar PROJECT, BOARDS y ACHIEVEMENTS. La plantilla Gradle solo añade ToyGames con un proyecto numérico. Usar los 40 identificadores de logros en orden de familia y nivel según scripts/expediente.gd. El índice es 5 × familia + nivel, ambos desde cero. El cliente vuelve a solicitar los desbloqueos locales de forma idempotente.
3. Crear seis marcadores numéricos de mayor a menor. weekly usa la vista semanal pública. stars suma mejores estrellas, boss y titan cuentan derrotados en victorias de campaña, box cuenta victorias a 10 en modo libre. best3d es el máximo a dificultad 10 sin continuación, en milésimas de (2 × aciertos + certeros − 3 × amigos tocados) / (3 × objetivos), limitado a 0–1000. El expediente sí muestra el mejor índice de todos los niveles. Las composiciones de identificación varían y conviene medir la comparabilidad antes de abrir el marcador.
4. Validar en dos móviles con la firma de Play, sin conexión, con cambio de cuenta, reapertura, compra consumible y conflicto. No se ha compilado ni probado el puente Java con credenciales reales. El acceso a otras cuentas se bloquea para proteger el progreso local. La resolución de conflictos nativos de dos instantáneas de Google sigue pendiente. La aplicación sí permite comparar una partida local con otra remota.

El [SDK](https://developers.google.com/android/reference/com/google/android/gms/games/leaderboard/LeaderboardVariant) ofrece las vistas diaria, semanal e histórica, sin una consulta por semana cerrada. Se archiva el último puesto provisional si existe y se presenta una vez al regresar al menú con sesión. No hay distinción por puesto definitivo. Para certificar resultados haría falta recibir las marcas en un servicio con hora de servidor, autenticar al jugador, validar la versión, conservar el máximo por semana y cerrar la tabla mediante un trabajo programado. El coste dependería de invocaciones, almacenamiento, lecturas y tráfico. No hay previsión de volumen para dar una cifra fiable. No se ha activado ese servicio ni se envían notificaciones.

## Datos

Se conserva user://crazy_attack.cfg y la migración original. La sección service almacena la ficha y las medallas. Se recuperan las estrellas y victorias mínimas demostrables. Las estadísticas nuevas indican su fecha inicial. La restauración reemplaza la partida completa, sin sumar monedas ni ejecutar ascensos. La ranura toy-soldier-z-progress-v1 usa formato toy-z/1 e incluye la sección de progreso y los datos de entrenamiento, sin nombre local, ajustes personales, compras, tokens ni intentos de práctica. Google Play Billing sigue gestionando las compras. Se conserva el saldo consolidado. No se ha añadido verificación de recibos en servidor. Las copias anteriores a la restauración quedan en archivos .bak. En caso de conflicto, abrir la pestaña Nube para comparar y confirmar la operación.

## Verificación con Godot 4.7.2

Ejecutar tras importar el proyecto y con un directorio de datos vacío.

```sh
godot --headless --import
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/mundial.gd
godot --headless --resolution 720x1280 -s tests/mundial_menu.gd
godot --headless --resolution 720x1280 -s tests/panel_mundial.gd
godot --headless -s tests/mundial_bot.gd
```

El bot usa semanas predeterminadas. Las marcas de esas simulaciones se descartan deliberadamente por la comprobación de reloj. La prueba de registros usa la semana vigente.

| Escenario | FPS | Segundos hasta el jefe | Duración en pasos | Puntuación |
|---|---:|---:|---:|---:|
| Dormitorio | 60 | 191 | 6270 | 3730499 |
| Baño | 60 | 194 | 6541 | 3459348 |
| Cocina | 60 | 190 | 6050 | 3950607 |
| Dormitorio con gráficos normales | 20 | 191 | 6270 | 3730499 |

Las pruebas del menú, simulación de dos dispositivos y seis idiomas se ejecutaron en escritorio. También pasaron campana_37, boxeo, boxeo_libre, test_ads, anuncios_mision, finales_tematicos, test_inferno y training_rewards. No se ha validado rendimiento en Android, anuncios reales ni la clasificación pública.
