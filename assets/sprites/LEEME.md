# Personajes en sprite (vídeos de PixVerse de Pablo)

El juego carga `assets/sprites/<personaje>_<animación>.png/.json` si existen (ver SPRITE_SETS en main.gd).
Personajes: soldado (run, die), jefe (walk, attack, die), muneca (walk, die), conejo (walk, die).

    python3 tools/video_to_sprites.py soldado.mp4 assets/sprites/soldado_run --frames 12 --start 0.3 --end 1.54 --magenta --crop 0.15,0,0.75,1 --height 160
    python3 tools/video_to_sprites.py jefe.mp4 assets/sprites/jefe_walk --frames 16 --start 0.3 --end 4.96 --magenta --blank 0.75,0,1,0.12 --height 300
    python3 tools/video_to_sprites.py conejo.mp4 assets/sprites/conejo_walk --frames 14 --start 0.3 --end 4.25 --green --blank 0.75,0,1,0.12 --height 160
    python3 tools/video_to_sprites.py muneca.mp4 assets/sprites/muneca_walk --frames 14 --start 0.3 --end 3.92 --magenta --blank 0.75,0,1,0.12 --height 200

`--blank` borra la marca de agua de PixVerse (arriba a la derecha). Para buscar el bucle: fotograma
de inicio y final que más se parezcan.
