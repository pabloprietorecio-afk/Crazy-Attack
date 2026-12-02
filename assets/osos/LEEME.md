# Osos zombis en sprites

`walk.png` sale del vídeo de PixVerse de Pablo (fondo rosa, de 0,5 s a 2,5 s, 12 fotogramas):

    python3 tools/video_to_sprites.py VIDEO.mp4 assets/osos/walk --frames 12 --start 0.5 --end 2.5 --magenta --crop 0.25,0,0.75,1

Si existen también `attack.png/json` (lanzarse) o `die.png/json` (morir), el juego los usa solos.
Requisitos del vídeo: fondo magenta o rosa liso, cámara fija, oso entero y centrado todo el rato.
