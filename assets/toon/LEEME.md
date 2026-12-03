# Personajes de dibujos animados en 3D (hechos en Godot)

Todos están modelados por código en `scripts/mesh_kit.gd` y se pintan con `shaders/toon.gdshader`
(luz en bandas, borde iluminado) y contorno de tinta (`shaders/outline.gdshader`), que es lo que
separa cada figura de las de al lado cuando van en grupo.

- Osito zombi: `toon_bear_parts`, `toon_bear_rig`. Variantes de color: 0 ocre (hordas y Oso
  Gordinflón), 1 morado (oso grande), 2 rojizo (La Osa Madre).
- Soldadito de plástico: `toon_soldier_rig` (tres cuerpos: corriendo con el fusil cruzado,
  apuntando al frente y con la bazuca naranja al hombro).
- Muñeca de porcelana: `toon_doll_rig`. Conejo rabioso: `toon_bunny_rig`.

El jefe y el oso grande son 3D de verdad en la partida (uno a la vez, se anima en
`_animate_bear`). Las hordas y el pelotón son hojas de sprites horneadas desde la cámara del
juego (cientos de figuras en 3D serían demasiadas piezas para un móvil). Las poses están en
`tools/toon/toon_poses.gd`:

    godot --path . --rendering-method mobile -s tools/toon/bake3d.gd [-- only=soldado]

Hornear con Vulkan (en la nube: `xvfb-run -a` y lavapipe), que es como pinta el móvil; con
OpenGL los colores salen distintos. Escribe `soldado_run` (una hoja con cuatro filas: correr y
disparar con fusil, y correr y disparar con bazuca), `oso_walk/attack/die`, `muneca_walk/die` y `conejo_walk/die` (png + json).

Vista previa rápida del oso (4 poses): `-s tools/toon/preview3d.gd -- out=/ruta/oso.png`.

En la pausa, "PERSONAJES: DIBUJO 3D / VÍDEO" cambia entre estos personajes y los de vídeo de
PixVerse (se nota al reiniciar o en el siguiente nivel).
