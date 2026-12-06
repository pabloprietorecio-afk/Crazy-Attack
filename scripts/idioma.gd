class_name Idioma
extends RefCounted
## Idiomas del juego (6 dic, Pablo: «hay que ir pensando en las traducciones de diferentes idiomas
## al menos de todo lo que es texto en menú y juego»). Primera tanda elegida por Pablo: inglés,
## francés, alemán, italiano y portugués, que la letra Lilita One ya dibuja (no tiene cirílico ni
## letras asiáticas; tampoco la ẞ mayúscula, así que en alemán se escribe SS).
##
## Cómo funciona: el texto en español ES la clave. La tabla está en idiomas/textos.csv (una fila
## por texto, una columna por idioma; se edita con cualquier hoja de cálculo) y Godot la importa
## sola. Los Label, Button y Label3D se traducen solos al poner .text = "TEXTO EN ESPAÑOL". Lo que
## lleva números o se monta a trozos se traduce con tr("...") (o Idioma.t() en funciones
## estáticas) ANTES de meter los números: tr("MISIÓN %d") % n. Un texto que no esté en la tabla
## sale en español, así que nada se rompe si falta una fila; tests/idiomas.gd lista los que faltan.

## [código, nombre en su propio idioma]
const LANGS := [["es", "ESPAÑOL"], ["en", "ENGLISH"], ["fr", "FRANÇAIS"], ["de", "DEUTSCH"],
	["it", "ITALIANO"], ["pt", "PORTUGUÊS"]]
const CFG := "user://idioma.cfg"


static func codes() -> Array:
	var out: Array = []
	for l in LANGS:
		out.append(l[0])
	return out


## Al arrancar: el elegido en OPCIONES; si no, el del móvil; si no lo tenemos, inglés.
static func start() -> void:
	var cf := ConfigFile.new()
	var code: String = ""
	if cf.load(CFG) == OK:
		code = String(cf.get_value("i", "lang", ""))
	if not code in codes():
		code = OS.get_locale_language()
	if not code in codes():
		code = "en"
	TranslationServer.set_locale(code)


## true si ya se eligió idioma alguna vez (si no, al arrancar sale el selector)
static func chosen() -> bool:
	var cf := ConfigFile.new()
	return cf.load(CFG) == OK and String(cf.get_value("i", "lang", "")) != ""


static func current() -> String:
	var c: String = TranslationServer.get_locale().substr(0, 2)
	return c if c in codes() else "es"


static func name_of(code: String) -> String:
	for l in LANGS:
		if l[0] == code:
			return l[1]
	return code


## Pasa al siguiente idioma de la lista y lo guarda
static func next() -> String:
	var cs: Array = codes()
	var code: String = cs[(cs.find(current()) + 1) % cs.size()]
	set_lang(code)
	return code


static func set_lang(code: String) -> void:
	TranslationServer.set_locale(code)
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("i", "lang", code)
	cf.save(CFG)


## tr() para funciones estáticas
static func t(s: String) -> String:
	return String(TranslationServer.translate(s))
