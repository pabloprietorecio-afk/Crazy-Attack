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

## Voces del pelotón y canto de marcha (SVOX Pico, Apache 2.0)

`voz_hurra.ogg`, `voz_yeah.ogg`, `voz_oh.ogg`, `voz_cuidado.ogg`, `voz_victoria.ogg`,
y los versos del canto de marcha (`canto_01.ogg` a `canto_15.ogg`) se hicieron con el sintetizador de voz SVOX Pico
(licencia Apache 2.0) y se procesaron con ffmpeg (coro de voces, eco, compresión). La letra
del canto de marcha es propia.
