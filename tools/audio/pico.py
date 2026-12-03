"""Voz de Pico (SVOX, Apache 2.0) en español llamada con ctypes, con la ruta de los ficheros
de idioma que se le diga (pico2wave la lleva fija en /usr/share/pico).

PICO_ROOT: carpeta donde se desempaquetaron libttspico0t64 y libttspico-data
(apt-get download ... && dpkg-deb -x paquete.deb $PICO_ROOT)."""
import ctypes, sys, wave, os

ROOT = os.environ.get('PICO_ROOT', os.path.join(os.path.dirname(__file__), '..', 'root'))
LIB = os.path.join(ROOT, 'usr/lib/x86_64-linux-gnu/libttspico.so.0')
LANG = os.path.join(ROOT, 'usr/share/pico/lang/')


def say(text, out, lang='es-ES', speaker='zl0'):
    p = ctypes.CDLL(LIB)
    mem = ctypes.create_string_buffer(2500000)
    system = ctypes.c_void_p()
    assert p.pico_initialize(mem, 2500000, ctypes.byref(system)) == 0
    res_ta = ctypes.c_void_p()
    res_sg = ctypes.c_void_p()
    ta = (LANG + '%s_ta.bin' % lang).encode()
    sg = (LANG + '%s_%s_sg.bin' % (lang, speaker)).encode()
    assert p.pico_loadResource(system, ta, ctypes.byref(res_ta)) == 0
    assert p.pico_loadResource(system, sg, ctypes.byref(res_sg)) == 0
    name_ta = ctypes.create_string_buffer(200)
    name_sg = ctypes.create_string_buffer(200)
    p.pico_getResourceName(system, res_ta, name_ta)
    p.pico_getResourceName(system, res_sg, name_sg)
    voice = b'PicoVoice'
    assert p.pico_createVoiceDefinition(system, voice) == 0
    assert p.pico_addResourceToVoiceDefinition(system, voice, name_ta.value) == 0
    assert p.pico_addResourceToVoiceDefinition(system, voice, name_sg.value) == 0
    engine = ctypes.c_void_p()
    assert p.pico_newEngine(system, voice, ctypes.byref(engine)) == 0
    data = text.encode('utf-8') + b'\0'
    pcm = bytearray()
    buf = ctypes.create_string_buffer(2048)
    pos = 0
    while pos < len(data):
        put = ctypes.c_int16()
        chunk = data[pos:pos + 200]
        p.pico_putTextUtf8(engine, chunk, len(chunk), ctypes.byref(put))
        pos += put.value
        while True:
            got = ctypes.c_int16()
            typ = ctypes.c_int16()
            st = p.pico_getData(engine, buf, 2048, ctypes.byref(got), ctypes.byref(typ))
            if got.value > 0:
                pcm += buf.raw[:got.value]
            if st != 201:   # PICO_STEP_BUSY
                break
    p.pico_disposeEngine(system, ctypes.byref(engine))
    p.pico_releaseVoiceDefinition(system, voice)
    p.pico_unloadResource(system, ctypes.byref(res_sg))
    p.pico_unloadResource(system, ctypes.byref(res_ta))
    p.pico_terminate(ctypes.byref(system))
    w = wave.open(out, 'wb')
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(16000)
    w.writeframes(bytes(pcm))
    w.close()
    return len(pcm) / 32000.0


if __name__ == '__main__':
    print(say(sys.argv[1], sys.argv[2]))
