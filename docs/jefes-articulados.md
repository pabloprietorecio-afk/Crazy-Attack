# Finalistas y titanes de Toy Soldier Z

Revisión de la base 8b828f6 con boxeo libre. El código de los adversarios coincide con d321b26. El inventario toma los 51 identificadores únicos de las 37 ternas de FINALISTAS. Las misiones de titán alternan dos rivales adicionales. Se incluyen los gestos y ataques distintivos. El contacto y el barrido utilizan controladores compartidos donde corresponde.

## Diagnóstico y alcance visual

- **GLB**. Los 13 archivos de modelos_ia contienen posición y UV, sin normales, esqueletos ni clips embebidos. Diez se usan en las ternas. conejo_jefe es una alternativa a la versión de pie. conejo_gris y oso_pardo pertenecen al repertorio de horda. Se conserva el detalle original y la textura integrada, salvo la textura externa de conejo_jefe_pie. El rig pasa de 13 a 19 huesos. El párpado solo tiene pesos en el oso. La iluminación pintada en las texturas limita el efecto de las nuevas normales.
- **Piezas**. 32 finalistas con geometría generada, materiales por color de vértice, poses del módulo local y flexión en los segmentos aptos. Se añaden acentos por ritmo, retroceso, cansancio, marcas de daño y caída. Los elementos flotantes y bases rígidas conservan sus excepciones. El shader comparte el patrón de desgaste con desplazamiento por personaje.
- **Atlas**. Nueve finalistas con una hoja de marcha por personaje y sin malla equivalente en el repositorio. Se conservan las ilustraciones. El gesto previo, la compresión, los cambios de tono y la caída afectan al plano. Hacen falta mallas o nuevas vistas para articular sus extremidades de forma independiente.
- **Boxeo**. campeon.webp, rostros.webp y caida.webp se componen en 2D. Se toman como referencia la preparación, recuperación, pausa y asimetría del gesto. Las poses originales del entrenamiento no cambian.
- **Deterioro**. Los umbrales de 75, 50 y 25 % persisten durante el relevo. Los tejidos GLB reciben relieve local en detalle alto. Los acabados rígidos usan grietas y desconchones. Se mantienen los temporizadores de ataques, la vida, el daño y los premios.

## Inventario por personaje

Los nombres de archivo de las piezas corresponden a scripts/. Las hojas de marcha están en assets/toon/. La cifra junto al GLB indica vértices del archivo fuente antes de los recortes.

| ID | Recurso | Tratamiento | Ataque | Escenarios |
|---|---|---|---|---|
| acomodador | locales_casa.gd | Piezas articuladas | Palomitas | cine |
| algodon | enemigos_tanda6.gd | Piezas flotantes | Algodón de azúcar | feria, dulces |
| arenoso | locales_casa.gd | Piezas articuladas | Cubo | arenero |
| astronauta | locales_casa.gd | Piezas articuladas | Planeta | espacio |
| banista | locales_casa.gd | Piezas articuladas | Salvavidas | playa, fondo_marino |
| bibliotecaria | locales_casa.gd | Piezas articuladas | Libro | libreria |
| buzo | locales_extremos.gd | Piezas articuladas | Ancla | playa, barco, fondo_marino |
| caballito | caballito_walk.png | Atlas con gesto de carga | Heno | castillo |
| camarera | locales_casa.gd | Piezas articuladas | Hamburguesa | hamburgueseria |
| cascanueces | cascanueces.glb · 40603 | Madera y giro escalonado | Carga y nuez | mercado |
| cascanueces_engranajes | cascanueces_engranajes.glb · 21394 | Madera y giro escalonado | Engranajes y carga | relojero |
| conejo | conejo_jefe_pie.glb · 24361 | Pelaje y rebote de cabeza | Láser ocular y salto | cuarto, jardin, cojines |
| cria_dino | enemigos_tanda7.gd | Piezas articuladas | Roca | museo, volcan |
| dino_felpa | dino_felpa_walk.png | Atlas con gesto de carga | Fósil | selva, museo, volcan |
| doctor | locales.gd | Piezas articuladas | Jeringa | hospital |
| duende | enemigos_tanda7.gd | Piezas articuladas | Regalo | navidad, mercado, polo |
| enfermera | locales.gd | Piezas articuladas | Tirita | hospital |
| esqueleto | enemigos_tanda7.gd | Piezas articuladas | Hueso | castillo, egipto, caverna |
| esquiador | locales_extremos.gd | Piezas articuladas | Carámbano | hielo |
| explorador | locales_casa.gd | Piezas articuladas | Farol | arenero, selva, museo, flotante, egipto, volcan |
| fantasma | enemigos_tanda7.gd | Piezas flotantes | Vela | encantada, castillo |
| gnomo | locales_casa.gd | Piezas articuladas | Seta | jardin, japones, bosque_luz |
| hojalata | hojalata_walk.png | Atlas con gesto de carga | Rueda | despacho, estacion, fabrica, relojero, espacio, flotante |
| huevo | enemigos_tanda6.gd | Piezas articuladas | Huevo | cocina, hamburgueseria |
| jengibre | jengibre_walk.png | Atlas con gesto de carga | Galleta | cocina, hamburgueseria, mercado, aldea, dulces |
| juguete_roto | enemigos_tanda6.gd | Piezas articuladas | Chispa | fabrica |
| loro | enemigos_tanda7.gd | Piezas articuladas | Pluma | barco |
| marioneta | marioneta_walk.png | Atlas con gesto de carga | Carrete | libreria, jardin, japones, relojero |
| minero | locales_extremos.gd | Piezas articuladas | Cristal | caverna |
| momiita | enemigos_tanda6.gd | Piezas articuladas | Rollo | egipto |
| mono_platillos | mono_platillos.glb · 36127 | Tejido y torsión rítmica | Platillos y discos | selva |
| muneca | muneca.glb · 37133 | Esmalte agrietado y giro de cabeza | Grito | cuarto, hospital, cojines |
| muneco_nieve | locales.gd | Piezas articuladas | Bola de nieve y deshielo | navidad, polo, aldea, hielo |
| murcielago | enemigos_tanda6.gd | Piezas flotantes | Araña | encantada, caverna, bosque_luz |
| obrero | locales_casa.gd | Piezas articuladas | Bloque | ciudad, estacion, arenero |
| oficinista | locales_casa.gd | Piezas articuladas | Taza | despacho |
| oso | oso_jefe.glb · 22771 | Pelaje, orejas, párpado y muñecas | Balón, ojo de botón, zarpazo y rugido | cuarto |
| oveja | locales_casa.gd | Piezas articuladas | Almohada | cojines |
| pasta | enemigos_bano.gd | Piezas articuladas | Embestida | bano |
| patito | enemigos_bano.gd | Piezas articuladas | Pompa de jabón | bano |
| pato | pato.glb · 18044 | Arpillera, alas y pico | Salto y fila de patitos | playa |
| payaso | payaso.glb · 27737 | Plástico y balanceo lateral | Globos y salto de caja | feria, cine |
| pirata | enemigos_tanda7.gd | Piezas articuladas | Barril | barco, fondo_marino |
| radiocontrol | radiocontrol_walk.png | Atlas con gesto de carga | Rueda | ciudad, despacho, estacion, arcade |
| reno | reno_walk.png | Atlas con gesto de carga | Adorno | navidad, polo, aldea, hielo |
| resorte | resorte_walk.png | Atlas con gesto de carga | Muelle | feria, arcade, dulces |
| robot | robot.glb · 24093 | Chapa, abolladura y giro mecánico | Embestida en zigzag y tuercas | ciudad, fabrica, arcade, espacio |
| unicornio | unicornio_walk.png | Atlas con gesto de carga | Estrella | japones, flotante, bosque_luz |
| vater | gigantes_bano.gd | Piezas articuladas | Descarga de agua | bano |
| ventrilocuo | ventrilocuo.glb · 19545 | Madera y mandíbula | Mirada y dentellada | libreria, cine, encantada |
| zanahoria | enemigos_tanda6.gd | Piezas articuladas | Zanahoria | cocina |

## Titanes

| Titán | Origen | Animación y materiales | Ataques |
|---|---|---|---|
| Oso titán | oso_jefe.glb y equipamiento de MeshKit | Pelaje oscuro, ojo de luz, esmalte, pecho, manos y orejas con retraso | Pisadas, rugido, golpe que abre grieta y lanzamiento de bloque |
| Rex de goma | Titanes.rex_parts | Vinilo agrietado, barrido de cola por vértice, cuello, brazos y caída lateral | Pisadas, rugido, grieta y lluvia de bloques |

## Pruebas reproducibles

Usar Godot 4.7.2 desde la raíz después de importar. El test de poses admite la opción gpu con pantalla y los parámetros look=pato o sample. En modo CPU se dibujan triángulos de la malla deformada, normales y albedo con una proyección ortográfica fija de 360 × 360. Se excluyen shaders de juego, equipo, proyectiles y HUD. El modo CPU sirve para juzgar posturas. Solo el modo gpu captura el viewport.

```sh
godot --headless --import
godot --headless --fixed-fps 30 -s tests/finales_tematicos.gd
for fps in 20 30 60; do
    godot --headless --fixed-fps "$fps" -s tests/jefes_tela.gd -- "$fps"
done
godot --headless -s tests/coste_poses.gd
godot --headless -s tests/poses_oso.gd -- /tmp/poses
godot --resolution 360x360 --fixed-fps 15 --rendering-method mobile -s tests/poses_oso.gd -- /tmp/viewport gpu
```

Las 37 ternas y el rescate se prueban en finales_tematicos. El test de jefes fuerza el tramo final de las misiones 1, 5, 7 y 10. Comprueba el balón, la fila de patitos, el relevo a velocidad normal, la pisada, los bloques, el contacto y el restablecimiento de velocidad. Las doce combinaciones han terminado en victoria. Los tiempos se simulan sin pantalla.

### Coste de animación aislada

Microsegundos por pose en CPU local. Dos ejecuciones de nueve lotes medidos de 180 poses tras calentar. Se indica la mediana de cada ejecución.

| Modelo | Base | Primera revisión | Con apoyos reducidos |
|---|---|---|---|
| Oso | 70,4 / 61,5 | 96,1 / 105,3 | 60,3 / 62,0 |
| Pato | 67,6 / 62,1 | 95,7 / 108,0 | 58,8 / 54,3 |
| Robot | 54,7 / 51,3 | 85,2 / 98,9 | 59,0 / 54,3 |

Se conservan los puntos extremos de la suela para 25 inclinaciones. Es una aproximación. Revisar apoyos en giros extremos y deformación de las muñecas en el móvil. El ensayo excluye carga, horda, física, GPU y llamadas de dibujo. Pendiente medir el tiempo de fotograma, memoria, sombreado y temperatura en Android, así como validar las caídas de los atlas y los dos titanes con la cámara de misión. El entorno de revisión solo permitió renderizar por CPU.
