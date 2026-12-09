# Inventario artístico y jugable de Toy Soldier Z

Base examinada: b0dd5358b2cf24cadfa98ccadd8ffee0480ba44f. Las alturas indicadas proceden de las definiciones antes de aplicar la escala individual de cada enemigo. La columna de decisión registra el criterio de esta revisión.

## Hordas locales y brutos

Cada fila corresponde a un identificador de producción. Los módulos construyen las mallas articuladas y sus materiales; las tandas se dibujan mediante atlas de marcha y caída de assets/toon. Los brutos conservan el esqueleto articulado y su ataque de contacto.

|Tipo|Escenario|Módulo en scripts/|Altura|Factor de velocidad|Escala del bruto|Sonido|Decisión|
|---|---|---|---:|---:|---:|---|---|
|patito|bano|enemigos_bano.gd|1.25|1.15|5.4|horda|Perfeccionar. Atlas nuevo.|
|pasta|bano|enemigos_bano.gd|1.6|0.95|5.0|horda|Rediseñar la marcha. Atlas nuevo.|
|huevo|cocina|enemigos_tanda6.gd|1.3|1.15|5.4|horda|Conservar.|
|zanahoria|cocina|enemigos_tanda6.gd|1.6|0.95|5.0|horda|Conservar.|
|algodon|feria|enemigos_tanda6.gd|1.65|1.0|5.0|horda|Rediseñar la marcha. Atlas nuevo.|
|murcielago|encantada|enemigos_tanda6.gd|1.6|1.3|4.6|horda|Conservar.|
|momiita|encantada|enemigos_tanda6.gd|1.6|0.85|5.2|horda|Conservar.|
|juguete_roto|fabrica|enemigos_tanda6.gd|1.65|1.0|5.2|horda|Rediseñar la marcha. Atlas nuevo.|
|esqueleto|castillo|enemigos_tanda7.gd|1.6|1.05|5.2|esqueletos|Conservar.|
|fantasma|castillo|enemigos_tanda7.gd|1.65|1.15|5.0|fantasmas|Conservar.|
|pirata|barco|enemigos_tanda7.gd|1.65|1.0|5.2|piratas|Conservar.|
|loro|barco|enemigos_tanda7.gd|1.45|1.25|5.4|loros|Conservar.|
|cria_dino|volcan|enemigos_tanda7.gd|1.5|1.2|5.4|crias|Conservar.|
|duende|polo|enemigos_tanda7.gd|1.6|1.15|5.2|duendes|Perfeccionar. Atlas nuevo.|
|enfermera|hospital|locales.gd|1.6|1.1|5.2|enfermeras|Conservar.|
|doctor|hospital|locales.gd|1.7|0.95|5.0|doctores|Conservar.|
|arenoso|arenero|locales_casa.gd|1.6|0.95|5.2|arenosos|Rediseñar la marcha. Atlas nuevo.|
|obrero|ciudad|locales_casa.gd|1.6|1.0|5.0|obreros|Conservar.|
|explorador|selva|locales_casa.gd|1.62|1.05|5.0|exploradores|Conservar.|
|banista|playa|locales_casa.gd|1.6|0.95|5.2|banistas|Conservar.|
|oveja|cojines|locales_casa.gd|1.6|1.1|5.4|ovejas|Conservar.|
|gnomo|jardin|locales_casa.gd|1.68|1.0|5.2|gnomos|Conservar.|
|astronauta|espacio|locales_casa.gd|1.6|0.9|5.0|astronautas|Conservar.|
|camarera|hamburgueseria|locales_casa.gd|1.62|1.25|5.0|camareras|Conservar.|
|bibliotecaria|libreria|locales_casa.gd|1.62|0.95|5.2|bibliotecarias|Conservar.|
|acomodador|cine|locales_casa.gd|1.62|1.0|5.0|acomodadores|Conservar.|
|oficinista|despacho|locales_casa.gd|1.62|0.95|5.0|oficinistas|Conservar.|
|esquiador|hielo|locales_extremos.gd|1.62|1.15|5.0|esquiadores|Conservar.|
|minero|caverna|locales_extremos.gd|1.62|1.0|5.2|mineros|Conservar.|
|buzo|fondo_marino|locales_extremos.gd|1.66|0.85|5.0|buzos|Conservar.|

## Hordas comunes, variantes y encuentros especiales

- Oso, muñeca, conejo rabioso y cascanueces. Conservar las tandas, la velocidad del conejo y la marcha en formación del cascanueces. Las versiones de brutos se identifican en BRUTES y _brute_info de scripts/main.gd. El oso grande interrumpe el avance con mordiscos y rugido.
- Oso pardo y conejo gris. Conservar las variantes horneadas desde los GLB. Los originales y los modelos de oso jefe, conejo jefe y conejo jefe en pie están en modelos_ia/.
- Avión con piloto de juguete, avioneta en picado y globo. Conservar pasadas, suelta de osos, embestida y derribo. Los osos bola pueden levantarse o rodar por su carril. El código de vuelo y reacción reside en _place_sky, _step_planes, _step_dives y _step_balloons.

## Gigantes de flanco

Aparecen por el borde de la pista, anticipan el impacto y golpean una zona. La escala y la altura de encuadre se usan conjuntamente. Se conservan las mallas y ataques de los gigantes existentes.

|Escenario|Gigante|Escala|Altura de encuadre|
|---|---|---:|---:|
|arenero|cangrejo|10.5|1.05|
|ciudad|robot|9.0|1.6|
|selva|gorila|9.5|1.55|
|playa|pulpo|10.0|1.3|
|cojines|dragon|9.5|1.6|
|jardin|topo|10.0|1.5|
|espacio|marciano|9.0|1.7|
|hamburgueseria|hamburguesa|10.0|1.45|
|hospital|momia|9.5|1.55|
|libreria|libro|9.5|1.5|
|cine|palomitas|9.5|1.6|
|despacho|grapadora|10.0|1.45|
|castillo|caballero|9.5|1.6|
|barco|capitan|9.5|1.6|
|volcan|trex|9.5|1.55|
|polo|muneco_nieve|8.6|2.0|
|hielo|yeti|9.5|1.7|
|caverna|murcielago|9.5|1.75|
|fondo_marino|tiburon|9.5|1.65|
|cocina|tostadora|10.0|1.45|
|feria|payaso_feria|9.5|1.7|
|encantada|calabaza|9.5|1.6|
|fabrica|grua|9.5|1.6|
|bano|vater|9.5|1.55|

En el dormitorio se emplean el oso y la muñeca. Los módulos gigantes_nuevos, gigantes_extremos, gigantes_tanda6, gigantes_tanda7 y gigantes_bano contienen las fábricas específicas.

## Jefes

La Osa Madre y los relevos muñeca de trapo, conejo rabioso, cascanueces, payaso macabro, robot de cuerda y ventrílocuo conservan las mecánicas de mordida, zarpazo y ataques propios. BOSS_LOOKS y PARTNER_TURN de main.gd gobiernan las apariciones. Los titanes alternan oso y rex de goma en scripts/titanes.gd, con escalas 54 y 31,5. Los modelos IA se encuentran en modelos_ia; scripts/mesh_kit.gd proporciona los esqueletos alternativos.

## Figuras incorporadas y reutilizadas

Los nuevos atlas aportan marcha de cuatro poses, dimensiones declaradas mediante JSON y audio propio. El mono emite una onda radial corta, el robot carga un proyectil eléctrico, el coche y el reno alternan preparación y aceleración. El payaso salta, la marioneta y el muñeco de jengibre oscilan lateralmente. El caballito, el unicornio y el dinosaurio comparten una curva de avance a impulsos. El muñeco de nieve mantiene su gigante original y obtiene una versión de horda que lanza nieve. El patito y el elfo aprovechan sus identificadores originales.

## Secuencia de campaña

1. EL DORMITORIO · existente
2. EL BAÑO · existente
3. LA COCINA · existente
4. LA NOCHE DE NAVIDAD · nuevo
5. LA CIUDAD DE BLOQUES · existente
6. EL DESPACHO · existente
7. LA HAMBURGUESERÍA · existente
8. EL HOSPITAL · existente
9. EL MERCADO NAVIDEÑO · nuevo
10. LA LIBRERÍA · existente
11. LA ESTACIÓN DE TRENES · nuevo
12. EL ARENERO · existente
13. EL JARDÍN · existente
14. EL JARDÍN JAPONÉS · nuevo
15. LA SELVA DE MACETAS · existente
16. LA PLAYA · existente
17. LA FÁBRICA DE JUGUETES · existente
18. EL TALLER DEL RELOJERO · nuevo
19. EL MUSEO DE DINOSAURIOS · nuevo
20. LA FERIA · existente
21. EL SALÓN RECREATIVO · nuevo
22. EL CINE · existente
23. LA MONTAÑA DE COJINES · existente
24. LA CASA ENCANTADA · existente
25. EL ESPACIO · existente
26. LA CIUDAD FLOTANTE · nuevo
27. EL CASTILLO · existente
28. EL TEMPLO EGIPCIO · nuevo
29. EL BARCO PIRATA · existente
30. EL VOLCÁN · existente
31. EL POLO NORTE · existente
32. LA ALDEA NAVIDEÑA · nuevo
33. LA MONTAÑA DE HIELO · existente
34. LA CAVERNA · existente
35. EL BOSQUE BIOLUMINISCENTE · nuevo
36. EL REINO DE LOS DULCES · nuevo
37. EL FONDO DEL MAR · existente
