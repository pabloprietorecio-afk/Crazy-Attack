# Licencias del audio

Casi todo el audio del juego se genera por código (`scripts/sfx.gd`, `tools/gen_audio.py`,
`tools/audio/cadencia.py`) y no usa muestras de terceros. Las excepciones son estas:

## Freedoom (BSD de 3 cláusulas)

`explosion.ogg` y `bazuca.ogg` parten de sonidos de Freedoom (https://freedoom.github.io/),
procesados con `tools/audio/explosion.py`. (Hasta la ronda 13, también los gritos de dolor de
`voz_dolor.ogg`, hechos con `tools/audio/voces.py`; ahora son de ElevenLabs, ver abajo).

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

## Voces del sargento y de la radio (Kokoro TTS, Apache 2.0)

`canto_01.ogg` a `canto_06.ogg` (arengas del sargento seguidas del «¡hurra!» del pelotón) y
`voces/<situación>_<n>.ogg` (avisos y frases de cada situación) son frases propias de este juego
dichas con Kokoro-82M v1.0 (modelo con licencia Apache 2.0, versión ONNX de
huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX), voces «em_alex» (sargento) y «em_santa»
(radio del cuartel), con efecto de sala o de walkie-talkie. Se generan con
`tools/audio/voces_kokoro.py`. Son voces sintéticas generadas por IA. Ronda 13: ya no se usa
ningún clip de A Tank Story II.

## Tambores del principio (aportado por Pablo)

`intro_tambores.ogg` son los primeros 5,75 s (solo tambores, con un fundido) de «March Through
Shadows», de StockTune, que trajo Pablo y que según él se puede usar gratis. No hemos podido
leer los términos de StockTune desde aquí; una fuente secundaria dice que su música es de
dominio público y sin atribución. Conviene confirmarlo en stocktune.com antes de publicar.

## Cánticos del pelotón (aportados por Pablo)

`marcha_1.ogg` y `marcha_2.ogg` (de «marching-soldiers-chant»), `coro_1.ogg` a `coro_6.ogg`
(«Group of soldiers…» y «Distant guttural…») y `cadencia_1.ogg` a `cadencia_4.ogg`
(«Traditional American…») son grabaciones que trajo Pablo, recortadas y niveladas a la misma
sonoridad. Los nombres de los últimos apuntan a sonidos generados con ElevenLabs por él; su
licencia depende de su cuenta. No sabemos de dónde sale «marching-soldiers-chant».

## Sonidos de ElevenLabs (aportados por Pablo, ronda 13)

`rugido.ogg` y `rugido_corto.ogg` (oso jefe), `grito_muneca.ogg` (muñeca poseída),
`grunido1.ogg` a `grunido3.ogg` y `osos.ogg` (un mismo gruñido de oso pequeño en tres tonos y
superpuesto), `jefe_conejo_1.ogg` a `jefe_conejo_4.ogg` (conejo jefe), `voz_dolor.ogg`
(soldados con dolor) y `voces/pablo_avion_1.ogg` (aviso de radio «¡Cuidado, avión enemigo!»)
salen de sonidos que Pablo generó con ElevenLabs a partir de descripciones escritas para este
juego. Se procesan con `tools/audio/elevenlabs.py` (recorte, sin graves por debajo de 110 Hz,
retoque de dibujos animados: más agudos, más cortos y con temblor; sonoridad fija y limitador).

Desde el 6 dic, `jefe_conejo_1.ogg` a `jefe_conejo_4.ogg` y `conejos.ogg` (manada de conejos) salen
de esas mismas tomas del conejo jefe sin el retoque de dibujos animados (`tools/audio/conejos.py`).
Los de antes siguen en `antes/` para el interruptor de la pausa.
Los sintetizados de antes siguen en `antes/` (código propio, `tools/gen_audio.py osos`) para el
interruptor de la pausa. Las condiciones de uso dependen de su cuenta y su plan de
ElevenLabs: conviene comprobarlas antes de publicar.

## Música por los caídos (6 dic)

`caidos.ogg` es el «Taps» (toque de silencio, Daniel Butterfield, 1862, dominio público) con un
redoble de caja y cuerdas graves, escrito en `tools/audio/caidos.py` y tocado con FluidSynth y
la fuente de sonidos FluidR3_GM (licencia MIT). Suena en el resultado cuando se pierde.

## Titán (6 dic)

`titan_paso.ogg` (pisada gigante), `titan_madera.ogg` (madera que se parte), `titan_golpe.ogg` (puñetazo contra el suelo), `titan_caida.ogg` (caída, alargada con capas de la misma toma y de la pisada), `titan_rugido*.ogg` y `rugido_ep_*.ogg` (rugidos) salen de sonidos
pregrabados de Epidemic Sound (https://www.epidemicsound.com) que Pablo eligió y mandó como
grabaciones de pantalla; se recortan con `tools/audio/titan_pablo.py`. **Pendiente:** Pablo
tiene que confirmar que su suscripción de Epidemic Sound cubre su uso en un juego publicado
antes de sacarlo en Play. `titan_bloque` parte de Freedoom
(dspunch, dsbdcls, dsdorcls, dsstnmov, dshoof; licencia BSD de arriba), y `titan_retumbo`, `titan_carga` y `titan_lanza` son síntesis propia (`tools/audio/titan.py`).

## Marcha al compás

Las tres marchas de entrenamiento y los efectos `entreno_redoble.ogg` y `entreno_pifia.ogg`
usan arreglos del juego interpretados con FluidSynth y el banco de sonidos FluidR3_GM de
Frank Wen (2000–2002, 2008) y colaboradores, bajo licencia MIT. Se regeneran con
`tools/gen_marchas_entreno.py`. [Créditos y licencia de FluidR3](https://metadata.ftp-master.debian.org/changelogs/main/f/fluid-soundfont/fluid-soundfont_3.1-5.3_copyright).

## Cañonazo del encuentro lateral (CC BY 4.0)

`cannon_flank.ogg` reutiliza el cañonazo de A Tank Story: «VOC_220925-2130_FR_CannonShots»,
de **kevp888 (Kevin Luce)**, [Freesound 654077](https://freesound.org/s/654077/), bajo
[Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/).
El audio de A Tank Story se recortó a 1,5 s, se aplicó compresión ligera y se redujo el pico inicial en 4 dB.
Toy Soldier Z reutiliza ese archivo sin editarlo.

## Boxeo del cuartel

Las seis órdenes en castellano usan la voz sintética de tripulación `em_alex` de
Kokoro, también utilizada en A Tank Story. Son grabaciones nuevas para este
entrenamiento. Los tres impactos combinan percusión grave, un chasquido de cuero
y una cola corta de tela, sintetizados para Toy Soldier Z.

## Marchas de John Philip Sousa

Los dos fragmentos tienen arreglos y grabaciones sintetizadas para Toy Soldier Z.
El trío de *The Stars and Stripes Forever* sigue la edición de John Church (1897)
en la transcripción de dominio público de Benjamin Bloomfield. [Partitura de Mutopia](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=626)

La primera sección de *The Washington Post* sigue la partitura de Harry Coleman
(1889). [Edición histórica](https://www.loc.gov/item/2018563911/)
