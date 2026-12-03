# Personajes de dibujos animados en 3D (hechos en Godot)

El osito zombi está modelado por código en `scripts/mesh_kit.gd` (`toon_bear_parts`, `toon_bear_rig`)
y se pinta con `shaders/toon.gdshader` (luz en bandas, borde iluminado) y contorno de tinta
(`shaders/outline.gdshader`). Variantes de color: 0 ocre (hordas y Oso Gordinflón), 1 morado
(oso grande), 2 rojizo (La Osa Madre).

- El jefe y el oso grande son 3D de verdad en la partida (uno a la vez, se anima en `_animate_bear`).
- Los osos pequeños de las hordas son estas hojas de sprites, horneadas desde la cámara del juego
  (cientos de osos en 3D serían demasiadas piezas para un móvil):

      godot --path . --rendering-driver opengl3 -s tools/toon/bake3d.gd

  Escribe `oso_walk`, `oso_attack` y `oso_die` (png + json). En la nube, con `xvfb-run -a`.

Vista previa rápida del modelo (4 poses): `-s tools/toon/preview3d.gd -- out=/ruta/oso.png`.

En la pausa, "OSOS: DIBUJO 3D / VÍDEO" cambia entre estos osos y los de vídeo de PixVerse
(se nota al reiniciar o en el siguiente nivel).
