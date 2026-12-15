# Gama baja (15/12/2026, rama `gama-baja`)

Adaptación a móviles de gama baja con el mismo patrón que A Chess Way. El arranque ya estaba
resuelto (sello, pantalla de carga, carga en hilo); esto añade detección y recorte de gráficos.

## Detección (`scripts/device_profile.gd`)

Solo Android, por puntos; gama baja desde 2:

- RAM física ≤ 3,5 GB: 2 puntos; ≤ 4,5 GB: 1.
- ≤ 4 núcleos: 1 punto.
- GPU débil conocida (PowerVR GE8xxx, Mali-T, Adreno 5xx/610/612, Mali-G52/G57): 2 puntos.

Es heurístico: Godot no expone el SoC ni la frecuencia y el nombre de GPU puede venir vacío.
Ningún dato suelto de 1 punto clasifica solo.

## Qué cambia en gama baja

- Sin elección guardada de gráficos, el defecto es **NORMALES** (antes ALTOS para todos).
  La elección guardada se respeta siempre.
- Con NORMALES en gama baja hay recorte extra: escala 3D inicial 0,65, MSAA apagado, glow
  apagado y sombras direccionales del sol apagadas (quedan las sombras de mancha de soldados
  y peluches; el atlas baja a 1024 por si se reactivan). El cuartel se dibuja al 70 % de
  resolución, sin MSAA, glow ni sombras. El entrenamiento ya bajaba con NORMALES (techo 0,8,
  sin MSAA ni sombras).
- Si el jugador fuerza **ALTOS** en gama baja, Opciones enseña un aviso una sola vez
  («Gráficos ALTOS en gama baja: el juego puede ir lento», marca `s/gfx_low_warned`) y se
  respeta su elección: vuelve todo (MSAA 4x, glow, sombras 4096) y la escala parte de 1,0.
- La escala que aprende el adaptador dinámico en partida se guarda (`s/adaptive_scale`, en
  los guardados normales de fin de partida o menú) y la siguiente sesión arranca desde ella,
  acotada entre 0,55 y el techo del ajuste (1,0 ALTOS / 0,8 NORMALES). Al cambiar de ajuste
  en Opciones se olvida y se parte de la escala inicial de ese ajuste.

En gama alta no cambia nada: defecto ALTOS, escala 1,0, MSAA 4x, glow y sombras como antes;
NORMALES en gama alta sigue como hasta ahora (escala 0,8, MSAA 2x, atlas 2048).

## Pruebas

`tests/test_gama_baja.gd` (lógica pura): clasificación, defecto sin elección, respeto a la
elección guardada, recorte y escala inicial/aprendida acotada.

## Por verificar en móvil real

- Un gama baja tipo Vivo (2-3 GB): que clasifica como gama baja, arranca en NORMALES con el
  recorte y la partida va fluida desde el primer segundo; que el cuartel se ve bien al 70 %
  sin glow ni sombras del sol; y que forzar ALTOS enseña el aviso una vez y no se repite.
- Xiaomi 14T Pro: que nada cambia (ALTOS por defecto, escala 1,0) y que una escala aprendida
  tras una bajada puntual no deja el juego borroso en sesiones siguientes (debe remontar).
