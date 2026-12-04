# Licencias del audio

Casi todo el audio del juego se genera por código (`scripts/sfx.gd`, `tools/gen_audio.py`,
`tools/audio/cadencia.py`) y no usa muestras de terceros. Las excepciones son estas:

## Freedoom (BSD de 3 cláusulas)

`explosion.ogg`, `bazuca.ogg` y los gritos de dolor de `voz_dolor.ogg` parten de sonidos de
Freedoom (https://freedoom.github.io/), procesados con `tools/audio/explosion.py` y
`tools/audio/voces.py`.

Copyright: 2001-2024 Contributors to the Freedoom project. All rights reserved.

Redistribution and use in source and binary forms, with or without modification, are
permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this list of
   conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright notice, this list of
   conditions and the following disclaimer in the documentation and/or other materials
   provided with the distribution.
3. Neither the name of the Freedoom project nor the names of its contributors may be used
   to endorse or promote products derived from this software without specific prior written
   permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS
OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE
GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED
AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED
OF THE POSSIBILITY OF SUCH DAMAGE.

## Voces del pelotón y canto de marcha (código propio)

`voz_hurra.ogg`, `voz_yeah.ogg`, `voz_oh.ogg`, `voz_victoria.ogg`, `voz_grito.ogg` y `voz_huh.ogg`
son coros sintetizados por formantes en `tools/gen_audio.py` (ronda 13: se recuperaron las de
antes de la 0.1.34, que se habían cambiado por voces de SVOX Pico). Ninguno usa grabaciones.
`tools/audio/tarareo.py` hace un tarareo de marcha sin palabras (ahora sin usar).

## Arengas del sargento (Kokoro TTS, Apache 2.0)

`canto_01.ogg` y `canto_02.ogg` son la frase «¡Todos conmigo!» del clip `follow_on.ogg` de
A Tank Story II (del mismo autor; Kokoro TTS, voz «em_alex», con efecto de radio) seguida del
«¡hurra!» del pelotón. Se montan con `tools/audio/arenga.py`.

## Avisos de ataque aéreo (Kokoro TTS, Apache 2.0)

`voz_aviso_avion.ogg` y `voz_aviso_aire.ogg` son los avisos de radio `raid_1.ogg` y `raid_2.ogg`
de A Tank Story II (del mismo autor): Kokoro TTS (licencia Apache 2.0), voz «em_santa», con
efecto de radio. Son voces sintéticas generadas por IA.
