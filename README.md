# Toy Soldier Z (antes Crazy Attack)

Corredor para móvil vertical: un pelotón de soldaditos de plástico cruza puertas que suman, multiplican o restan
tropas y revienta peluches zombis en un dormitorio gigante. Prototipo en **Godot 4.7.2** (renderizador Mobile).

Todo el arte y el sonido de esta versión son **provisionales**: formas simples y sonidos sintetizados en código.

## Cómo se juega
- Desliza el dedo para mover el pelotón y elegir puerta.
- Los soldados disparan solos a los peluches que tienen delante.
- Al final del nivel espera un jefe; cada 5 misiones, un titán gigantesco (oso, dinosaurio de goma...) con su llegada
  a pisotones (`scripts/titan.gd`, `scripts/titanes.gd`).
- Dificultades: Siesta, Recreo, Pesadilla e Inferno. En Inferno hay que desplegar dos armas distintas del cuartel y llevar un cuerpo de élite o dos clases de refuerzo.
- Entre partidas, los botones se gastan en el Cuartel (+3 soldados iniciales) y el Taller (+15 % de daño).

## Estructura
- `scripts/main.gd`: bucle de juego, nivel, pelotón, puertas, peluches, balas, jefe, cámara.
- `scripts/hud.gd`: menú, marcador, barra del jefe, resultado.
- `scripts/mesh_kit.gd`: mallas provisionales (soldadito, osito zombi, bala).
- `scripts/fx.gd`: confeti, relleno, chispas, humo y fuegos artificiales.
- `scripts/sfx.gd`: efectos y música sintetizados.
- `tests/balance.gd`: partidas simuladas con un bot (niveles 1-8, tres dificultades).
- `tests/shots.gd`: capturas de pantalla de una partida automática.

## Compilación
GitHub Actions (`.github/workflows/build-apk.yml`) importa el proyecto, juega las partidas simuladas, saca capturas
(rama `capturas`) y exporta el APK de depuración. El último APK queda en la versión preliminar `ultimo-apk`.
`android_firma/debug.keystore` es solo de depuración (contraseña `android`); para Google Play hace falta una clave
de publicación propia guardada como secreto.
