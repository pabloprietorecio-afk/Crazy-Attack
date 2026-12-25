extends Node3D
## Crazy Attack · prototipo del corredor.
## Pelotón de soldaditos de plástico, puertas que suman/multiplican/restan,
## peluches zombis que avanzan a tirones y la Osa Madre al final.

signal finished(won: bool)
signal startup_progress(progress: float, stage: String)
signal startup_ready

enum State { MENU, RUN, BOSS, END }

const BossMotion := preload("res://scripts/boss_motion.gd")

const BRIDGE_H := 7.0
const SOLDIER_VIS := 1.5   # tamaño visual de los soldados
const TRACK_HALF := 4.0
const RUN_SPEED := 6.0   # antes 8: el pelotón avanza más despacio
const RANGE := 24.0
const BULLET_SPEED := 34.0
const MAX_VISIBLE := 320
const MAX_BULLETS := 160
const SAVE_PATH := "user://crazy_attack.cfg"

# dificultad: vida peluches, velocidad peluches, prob. de puerta mala, recompensa...
# El reto se mide contra el pelotón que tendría un buen jugador en cada punto del nivel
# (se calcula al generarlo): así no desaparece cuando el ejército crece a cientos.
#  horde_t: segundos de fuego perfecto que necesita cada horda
#  eat: soldados que se come un peluche por cada 2,5 de vida que le quede al llegar
#  boss_t / mini_t: segundos mínimos que aguantan el jefe y el oso grande (el jefe solo
#  recibe disparos desde que empieza su pelea; antes moría por el camino y no había pelea)
#  both_bad: parejas en las que las dos puertas restan (elegir el mal menor)
#  minus: resta como parte del pelotón esperado
#  ball_*: bolas de plaga que lanza el jefe (cada cuánto, qué parte de los tocados muere, velocidad)
#  roar: parte del pelotón que tumba la onda expansiva del rugido del oso grande (y del jefe)
#  boss_t subió en la ronda 9 (Pablo: "son pocos segundos"); a cambio el jefe muerde y sus
#  bolas matan menos por segundo, y ruge al bajar al 66 % y al 33 % de vida
#  brute_t / brute_p: segundos que aguanta un bruto (grande especial entre las hordas) y
#  probabilidad de que una horda lleve uno detrás
#  giant_t / giant_hit: segundos de fuego para tumbar a un gigante de los lados antes de su
#  golpe y parte de los soldados que pilla en su zona
#  Ronda 10 (Pablo: "sigue siendo extremadamente fácil"): las hordas se recalculan al despertar
#  con el fuego real del pelotón si supera al esperado; el jefe se mide con el fuego real (y la
#  mitad de lo que aporten los especiales); boss_t, horde_t y ball_hit más altos; jefes por relevos.
## Dificultades (4 dic, 15:00; Pablo: «el nivel medio sea igual que el de pesadilla, y el de
## pesadilla lo hacemos más complicado… comprando soldados especiales y tanques es bastante fácil
## pasarlo»; y «en nivel recreo hay que hacerlo un poquito más complicado»). Cada modo del menú
## usa una fila de la tabla (TIER): Siesta, la 0 (un poco más dura que la de antes); Recreo, la 2
## (el Pesadilla de antes, con su mismo trazado de niveles); Pesadilla, la 3 (nueva, hace falta
## gastar más en especiales). La fila 1 es el Recreo de antes: no la usa ningún modo, se queda por
## si hay que volver atrás.
##  sp_k: parte del fuego de los especiales que cuenta para la vida del jefe al entrar a pelear
##  mis_boss: parte de la vida del jefe que se lleva un misil
##  sp_boss: parte del daño de los especiales comprados que le llega al jefe (6 dic; antes, guardándolos
##  para él, la pelea duraba 7-8 s y no se perdía nunca)
const TIER := [0, 2, 3, 4]
const PESADILLA := 2
const INFERNO := 3
# Fracción de la resistencia que puede ceder por segundo bajo una ráfaga concentrada.
const BOSS_DAMAGE_PACE := [0.082, 0.076, 0.067, 0.050, 0.044]
## 9 dic (Pablo: «que sea más difícil que ahora llegar al jefe y aún más difícil vencerlo»): en
## Recreo, Pesadilla e Inferno las hordas aguantan un 12 % más (horde_t) y los brutos un 10 % más
## (brute_t); los jefes ya se endurecieron el 8 dic
const DIFF := [
	# Siesta: un 30 % del camino hacia el Recreo de antes (antes: hp 0,7, horde_t 0,6, eat 0,5…)
	{"hp": 0.83, "speed": 0.92, "bad": 0.54, "reward": 0.8, "count": 0.91, "horde_t": 0.9, "eat": 0.61,
		"boss_t": 16.0, "mini_t": 2.15, "both_bad": 0.05, "minus": [0.13, 0.3], "ball_cd": 2.75, "ball_hit": 0.29, "ball_speed": 8.6, "roar": 0.06,
		"brute_t": 1.75, "brute_p": 0.33, "giant_t": 1.15, "giant_hit": 0.33, "sky_hit": 0.14, "balloon_t": 2.4, "sp_k": 0.5, "mis_boss": 0.12, "sp_boss": 0.35},
	# Recreo de antes (endurecido en la ronda 8); sin uso desde el 4 dic
	{"hp": 1.12, "speed": 1.07, "bad": 0.75, "reward": 1.0, "count": 1.05, "horde_t": 1.6, "eat": 0.88,
		"boss_t": 13.0, "mini_t": 3.0, "both_bad": 0.15, "minus": [0.2, 0.42], "ball_cd": 2.3, "ball_hit": 0.3, "ball_speed": 10.0, "roar": 0.09,
		"brute_t": 2.3, "brute_p": 0.4, "giant_t": 1.5, "giant_hit": 0.4, "sky_hit": 0.18, "balloon_t": 3.1, "sp_k": 0.5, "mis_boss": 0.12, "sp_boss": 0.3},
	# Recreo: el jefe da margen para recuperarse entre ataques.
	{"hp": 1.35, "speed": 1.15, "bad": 0.85, "reward": 1.5, "count": 1.15, "horde_t": 2.13, "eat": 0.95,
		"boss_t": 17.2, "boss_bite": 0.017, "mini_t": 3.6, "both_bad": 0.2, "minus": [0.25, 0.45], "ball_cd": 2.02, "ball_hit": 0.30, "ball_speed": 11.0, "roar": 0.12,
		"brute_t": 2.86, "brute_p": 0.45, "giant_t": 1.8, "giant_hit": 0.5, "sky_hit": 0.24, "balloon_t": 3.7, "sp_k": 0.5, "mis_boss": 0.12, "sp_boss": 0.15},
	# Pesadilla nueva: todo más duro y los especiales cunden menos contra el jefe
	{"hp": 1.45, "speed": 1.18, "bad": 0.87, "reward": 1.6, "count": 1.2, "horde_t": 2.35, "eat": 1.0,
		"boss_t": 23.0, "mini_t": 3.9, "both_bad": 0.22, "minus": [0.26, 0.47], "ball_cd": 1.62, "ball_hit": 0.36, "ball_speed": 11.3, "roar": 0.13,
		"brute_t": 3.08, "brute_p": 0.47, "giant_t": 2.0, "giant_hit": 0.52, "sky_hit": 0.26, "balloon_t": 4.1, "sp_k": 0.7, "mis_boss": 0.09, "sp_boss": 0.25},
	# Inferno: marcha más exigente, jefe de larga duración y apoyos que merecen desplegarse.
	{"hp": 1.60, "speed": 1.23, "bad": 0.90, "reward": 2.0, "count": 1.24, "horde_t": 2.49, "eat": 1.32,
		"boss_t": 25.0, "boss_bite": 0.0175, "mini_t": 5.3, "both_bad": 0.24, "minus": [0.28, 0.48], "ball_cd": 1.48, "ball_hit": 0.40, "ball_speed": 11.8, "roar": 0.15,
		"brute_t": 3.3, "brute_p": 0.49, "giant_t": 2.15, "giant_hit": 0.54, "sky_hit": 0.27, "balloon_t": 4.3, "sp_k": 0.6, "mis_boss": 0.15, "sp_boss": 0.44},
]


## Nivel con el que crece la vida de hordas, puertas, barriles, brutos y jefes (6 dic): igual a la
## misión hasta la 12 y luego sube más despacio. Lo que dan las puertas y los barriles sigue con la
## misión (bajarlo también hacía las misiones más difíciles). Antes, en Recreo, el bot ganaba el 46 %
## de la 11 a la 13 y el 26 % de la 14 a la 22.
func _lvd() -> int:
	return level if level <= 12 else 12 + int(float(level - 12) * 0.4)


## Fila de DIFF (y de las demás tablas por dificultad) del modo elegido
func _dl() -> int:
	return int(TIER[clampi(difficulty, 0, TIER.size() - 1)])

var state: int = State.MENU
var autoplay: bool = false
var bot_error: float = 0.0   # probabilidad de que el bot elija la puerta peor (simula a un jugador)
var bot_specials: bool = false   # solo pruebas: el bot lanza los especiales que tenga (tests/balance.gd)
var bot_specials_boss: bool = false   # solo pruebas: los guarda todos para el jefe (solo_jefe en balance.gd)
var bot_reserve_boss: bool = false   # solo pruebas: reserva una parte del equipo para el duelo final
var _bot_next_burst: float = 0.0
var seed_offset: int = 0     # solo pruebas: otra semilla para el mismo nivel
var _bot_choice: Dictionary = {}
var skip_save: bool = false
var level: int = 1
var difficulty: int = 1
var coins: int = 0
var merits: int = 0   # ronda 14: méritos del jugador para su graduación (Grados)
# selector de misiones (ronda 15): level es la misión elegida; level_top, la más alta a la que se
# ha llegado. Se guardan las mejores estrellas de cada misión ganada y los fracasos seguidos en una
# misión, para recomendar una anterior con la que ganar botones.
var level_top: int = 1
var best_stars: Dictionary = {}
var fail_level: int = 0
var vol_music: float = 1.0   # ronda 15: volúmenes de las opciones (0..1)
var vol_fx: float = 1.0
var fail_n: int = 0
const FAILS_TIP := 3
var upgrades: Dictionary = {"cuartel": 0, "taller": 0, "sarg": 0, "cap": 0}
# 6 dic: niveles de los minijuegos de entrenamiento del cuartel (scripts/entrenamiento.gd, que los
# guarda aparte); bonificación por tramos: tiro = daño, marcha = cadencia, obstaculos =
# velocidad de lado, esquivar = menos bajas por golpes y mordiscos, limpiar = alcance, punteria =
# daño a jefes y gigantes (7 dic)
var train_lv: Dictionary = {}
var entreno: Entrenamiento
var trng := RandomNumberGenerator.new()   # dado propio del entrenamiento (no mueve el del nivel)
# tienda: especiales de un solo uso (se lanzan en partida con su icono), insignias (soldados de
# rango con los que se empieza cada nivel) y uniformes (color de los soldaditos)
const SPECIALS := {
	"misil": {"name": "MISIL", "price": 250, "desc": "Cae del cielo: arrasa una horda o le quita un buen trozo de vida al jefe."},
	"tanque": {"name": "TANQUE", "price": 450, "desc": "Va delante del pelotón 12 s: dispara obuses y aplasta peluches."},
	"super": {"name": "SÚPER SOLDADO", "price": 350, "desc": "Un soldado dorado gigante pelea delante 15 s."},
	"bolos": {"name": "BOLA DE BOLOS", "price": 300, "desc": "Una bola gigante llega volando, cae delante del pelotón y arrolla a todo lo que pille en su carril."},
	"bombardero": {"name": "BOMBARDERO", "price": 500, "desc": "Un avión de juguete pasa sobre el pelotón y suelta una fila de bombas por todo el camino."},
	"fuegos": {"name": "FUEGOS ARTIFICIALES", "price": 450, "desc": "Una batería de cohetes de feria lanza una lluvia de colores sobre los peluches."},
	# 5 dic: los que acompañan al pelotón (además del tanque y el súper soldado)
	"perro": {"name": "PERRO DE CUERDA", "price": 250, "desc": "Cae en una caja que revienta contra el suelo. Corre 16 s por delante del pelotón y muerde a los peluches que se acercan, y de paso zarandea a los de al lado."},
	"dron": {"name": "DRON", "price": 400, "desc": "Despega del pelotón y vuela 15 s sobre las hordas: su láser marca a los peluches (reciben un 50 % más de daño) y les suelta granadas pequeñas."},
	"medico": {"name": "MÉDICO", "price": 400, "desc": "Llega en ambulancia con la sirena puesta. Durante 12 s devuelve al pelotón, poco a poco, los soldados que habéis perdido."},
	"jeep": {"name": "JEEP", "price": 450, "desc": "Llega de un salto por encima del pelotón y va a su lado 14 s: su ametralladora barre las hordas de lado a lado y atropella peluches pequeños."},
	"heli": {"name": "HELICÓPTERO", "price": 600, "desc": "Entra en vuelo rasante y escolta al pelotón 15 s: lanza cohetes al jefe, a los brutos y a los osos grandes, y si no, a la horda más apretada."},
	"ingeniero": {"name": "INGENIERO", "price": 500, "desc": "Monta torretas por delante del pelotón durante 18 s: cada una dispara hasta que la pasáis y él corre a montar la siguiente."},
}
const INSIGNIAS := {
	"sarg": {"name": "SARGENTO DE SALIDA", "rank": 0, "price": 600, "desc": "Empiezas cada misión con un sargento más (dispara por 4)."},
	"cap": {"name": "CAPITÁN DE SALIDA", "rank": 1, "price": 1500, "desc": "Empiezas cada misión con un capitán más (dispara por 10)."},
}
const UNIFORMS := [
	{"key": "verde", "name": "VERDE", "price": 0, "hsv": Vector3(0.0, 1.0, 1.0)},
	{"key": "nieve", "name": "NIEVE", "price": 400, "hsv": Vector3(0.0, 0.1, 1.45)},
	{"key": "rojo", "name": "ROJO", "price": 600, "hsv": Vector3(0.70, 1.05, 1.05)},
	{"key": "morado", "name": "MORADO", "price": 800, "hsv": Vector3(0.48, 0.9, 1.0)},
	{"key": "noche", "name": "NOCHE", "price": 1000, "hsv": Vector3(0.32, 0.35, 0.45)},
	{"key":"camuflaje", "name":"CAMUFLAJE", "pattern":1, "hsv":Vector3(0.94, 0.75, 0.88)},
	{"key":"verano", "name":"VERANO", "pattern":2, "hsv":Vector3(0.80, 0.62, 1.24)},
	{"key":"noel", "name":"PAPÁ NOEL", "pattern":3, "hsv":Vector3(0.70, 1.10, 1.18)},
	{"key":"banador", "name":"BAÑADOR", "pattern":4, "hsv":Vector3(0.23, 1.03, 1.24)},
	{"key":"marinero", "name":"MARINERO", "pattern":5, "hsv":Vector3(0.31, 0.85, 0.88)},
]
## Cuerpos de élite (4 dic, 15:03; Pablo eligió «pelotón entero»): se compra uno una vez y se
## lleva puesto como un uniforme; todo el pelotón cambia de gorro y equipo (MeshKit._corps_gear,
## hojas en assets/toon/elite_<cuerpo>_run.png) y gana una ventaja pequeña. Solo uno a la vez.
## Los de EE. UU. con marca registrada van con nombre genérico (los Marines registraron «Marines»;
## la Armada, «Navy SEALs» y «SEAL Team»). Sin escudos ni emblemas; desde el 6 dic el abanderado
## lleva la bandera del país del cuerpo (scripts/bandera.gd).
const CORPS := [
	{"key": "marina", "name": "INFANTERÍA DE MARINA", "from": "España", "price": 800, "desc": "Casco azul y flotador. Empiezas cada misión con 3 soldados más."},
	{"key": "rangers", "name": "RANGERS", "from": "EE. UU.", "price": 1000, "desc": "Boina tostada. Las puertas de arma se abren un 25 % antes."},
	{"key": "lanceros", "name": "LANCEROS", "from": "Colombia", "price": 1000, "desc": "Pañuelo verde y machete. 20 % más de daño en la selva y el jardín."},
	{"key": "bersaglieri", "name": "BERSAGLIERI", "from": "Italia", "price": 1200, "desc": "Sombrero con plumas. El pelotón se mueve de lado un 15 % más rápido."},
	{"key": "blackwatch", "name": "BLACK WATCH", "from": "Escocia", "price": 1200, "desc": "Falda escocesa y plumero rojo. Los rugidos les quitan un 30 % menos."},
	{"key": "seal", "name": "HOMBRES RANA", "from": "EE. UU.", "price": 1500, "desc": "Neopreno y botella de aire. 50 % más de granadas."},
	{"key": "gurkhas", "name": "GURKHAS", "from": "Nepal", "price": 1500, "desc": "Sombrero de ala y cuchillo curvo. Los mordiscos de la horda se llevan un 25 % menos."},
	{"key": "extranjera", "name": "LEGIÓN EXTRANJERA", "from": "Francia", "price": 1500, "desc": "Quepis blanco. Las puertas malas les quitan un 20 % menos."},
	{"key": "avispas", "name": "AVISPAS NEGRAS", "from": "Cuba", "price": 1800, "desc": "Negro con rayas amarillas. 20 % más de daño a brutos, osos grandes y jefes."},
	{"key": "sas", "name": "SAS", "from": "Reino Unido", "price": 2000, "desc": "Boina arena y pasamontañas. 10 % más de daño contra todo."},
	{"key": "desembarco", "name": "DESEMBARCO AMERICANO", "from": "EE. UU.", "price": 2500, "desc": "Gorra blanca de gala. Lo que cae del cielo les quita un 30 % menos."},
	{"key": "legion", "name": "LA LEGIÓN", "from": "España", "price": 2500, "desc": "Gorrillo con borla roja. Disparan un 12 % más rápido."},
]
var corps_owned: Array = []
var corps: String = ""   # cuerpo que lleva el pelotón ("" = tropa normal)
# cuartel (5 dic, propuesta aprobada): nivel 1 a 6. Cada nivel abre cosas de la tienda; lo que ya
# se tenía se queda aunque sea de un nivel más alto. Las mejoras (Barracones y Taller) suben hasta
# 3 niveles por cada nivel del cuartel.
var hq_level: int = 1
const HQ_UNLOCK := {
	"sp_misil": 1, "sp_tanque": 2, "sp_super": 3, "in_sarg": 3, "in_cap": 4,
	"sp_bolos": 2, "sp_bombardero": 3, "sp_fuegos": 4,
	"sp_perro": 1, "sp_dron": 2, "sp_medico": 2, "sp_jeep": 3, "sp_heli": 4, "sp_ingeniero": 5,
	"co_marina": 1, "co_rangers": 1, "co_lanceros": 1, "co_bersaglieri": 2, "co_blackwatch": 2,
	"co_seal": 3, "co_gurkhas": 3, "co_extranjera": 4, "co_avispas": 4, "co_sas": 5,
	"co_desembarco": 6, "co_legion": 6,
	"ar_ametralladora": 2, "ar_agua": 3, "ar_lanzallamas": 4, "ar_mortero": 4, "ar_lanzacohetes": 5,
}
const HQ_LOOK := ["", "", "barracón, torre de vigía, campo de tiro y camión",
	"valla con garita y barrera, patio de armas asfaltado, segundo barracón, pista de obstáculos y parque de vehículos",
	"hangar, helipuerto con helicóptero, radar y farolas",
	"torres de vigía, alambre de espino, búnker de sacos, tanque bajo red de camuflaje y desfile por el patio",
	"edificio de mando con antena y parabólica, banderas y fuegos artificiales"]
const MEJORAS_PER_HQ := 3
const TANK_TIME := 12.0
const HERO_TIME := 15.0
const HERO_SCALE := 5.5   # unas 3,4 veces un soldado
var specials: Dictionary = {"misil": 0, "tanque": 0, "super": 0, "bolos": 0, "bombardero": 0, "fuegos": 0,
	"perro": 0, "dron": 0, "medico": 0, "jeep": 0, "heli": 0, "ingeniero": 0}
# armas para empezar (cuartel, entrega 2): se compran en la armería para una sola misión; la elegida
# la lleva un artillero desde el principio y se gasta al empezar (como los especiales)
const START_ARMS := [
	{"key": "ametralladora", "price": 300, "desc": "Sales con el artillero de la ametralladora: 300 balas en ráfaga hacia delante."},
	{"key": "agua", "price": 400, "desc": "Chorro largo que empuja a los peluches hacia atrás y los deja empapados y lentos. Va muy bien contra las hordas que paran al pelotón."},
	{"key": "lanzallamas", "price": 400, "desc": "Fuego de corto alcance en cono: quema a todo lo que tenga delante."},
	{"key": "mortero", "price": 500, "desc": "12 bombas que caen donde marca la diana, unos 15 m por delante, y revientan en círculo. Solo dispara si la diana pilla peluches."},
	{"key": "lanzacohetes", "price": 600, "desc": "8 ráfagas de 6 cohetes en abanico. Hacen mucho daño a brutos, osos grandes y jefes."},
]
var arms: Dictionary = {"ametralladora": 0, "agua": 0, "lanzallamas": 0, "mortero": 0, "lanzacohetes": 0}
var arm_pick: String = ""     # la que se lleva a la próxima misión ("" = ninguna)
var _arm_key: String = ""
var _arm_wait: float = -1.0
const INFERNO_ARMAMENT := ["misil", "tanque", "bolos", "bombardero", "fuegos", "dron", "jeep", "heli"]
const INFERNO_REINFORCEMENTS := ["super", "medico", "ingeniero"]
const INFERNO_REQUIREMENT := 2
# Inferno: resistencia real en el recorrido, sin bloqueo artificial al llegar al jefe.
const INFERNO_FRONT_FROM := 0.22
const INFERNO_FRONT_HOLD := 1.65
const INFERNO_FINAL_FRONT_HOLD := 1.65
const INFERNO_FRONT_SPEED := 1.30
const INFERNO_ARMOR_K := 0.45
const INFERNO_RING_SECONDS := 120.0
const INFERNO_FURY_START := 36.0
var _inferno_ring_left := INFERNO_RING_SECONDS
var _inferno_wave_left := INFERNO_FURY_START
var _inferno_wave_started := false
var _inferno_deployed: Dictionary = {}
var _inferno_unlocked := false
var _special_weapon_used := false
var training_rewards: int = 0
var training_claims: int = 0
var uniforms_owned: Array = ["verde"]
var uniform: String = "verde"
var missiles: Array = []           # misiles cayendo
var tank: Dictionary = {}          # tanque en marcha
var hero: Dictionary = {}          # súper soldado en marcha
var missile_mesh: Mesh
var tank_meshes: Dictionary = {}
# granadas: arma con munición (barra a la derecha); se consiguen disparando a su barril
const GRENADE_AMMO := 10
const GRENADE_R := 3.2
var grenades: int = 0
var grenades_max: int = 0
var gren_cd: float = 0.0
var nades: Array = []              # granadas en el aire
## Puertas de arma (ronda 10): a un lado de la puerta un arma que hay que abrir a tiros antes
## de cruzarla; al otro, soldados. Las pesadas las lleva un artillero delante del pelotón.
const WEAPONS := {
	"ametralladora": {"name": "AMETRALLADORA", "ammo": 300, "color": Color("#FFB03B"), "ready": "LISTA"},
	"lanzallamas": {"name": "LANZALLAMAS", "ammo": 100, "color": Color("#FF6A2B"), "ready": "LISTO"},
	"granadas": {"name": "GRANADAS", "ammo": 10, "color": Color("#B6FF3B"), "ready": "LISTAS"},
	"agua": {"name": "PISTOLA DE AGUA", "ammo": 120, "color": Color("#3FC8FF"), "ready": "LISTA"},
	"mortero": {"name": "MORTERO", "ammo": 12, "color": Color("#D9C24A"), "ready": "LISTO"},
	"lanzacohetes": {"name": "LANZACOHETES", "ammo": 8, "color": Color("#B57BFF"), "ready": "LISTO"},
}
const GUNNER_SCALE := 3.8
const MG_RATE := 20.0          # balas por segundo de la ametralladora
const FLAME_RANGE := 9.0
const FLAME_USE := 10.0        # combustible por segundo de llama
# pistola de agua gigante (cuartel, entrega 2): chorro largo y estrecho que empuja a los peluches
# hacia atrás y los deja empapados (más lentos un rato); hace poco daño, el que mata es el pelotón
const WATER_RANGE := 13.0
const WATER_USE := 10.0        # agua por segundo de chorro (120 = 12 s)
const WATER_PUSH := 7.0        # m/s hacia atrás a los peluches de las hordas
const WATER_PUSH_BIG := 1.2    # a los grandes, apenas; al jefe y a los gigantes, nada
const WET_TIME := 3.5
const WET_SLOW := 0.45
var water_jet_mesh: CylinderMesh
var heavy: Dictionary = {}     # artillero con su arma pesada
var b_col: Array = []          # color de cada trazadora (alfa 0: la del pelotón)
var _sp_hit: bool = false     # el daño que se está aplicando viene de un especial comprado
var _sp_launch: bool = false  # el cohete que se lanza ahora es de un especial (tanque, súper, helicóptero)
var b_sp: Array = []           # bala de un especial comprado (súper soldado, jeep, torreta): ver SP_BOSS
var _wgate_last: int = -9      # índice de la última pareja de puertas con arma
var _wgate_n: int = 0
var _wdisplay: Dictionary = {}
var wrng := RandomNumberGenerator.new()   # dado propio de las puertas de arma (no mueve el del nivel)
# brutos (grandes especiales entre las hordas) y gigantes que asoman por los lados
const BRUTES := {
	"oso": {"name": "OSO BRUTO", "scale": 5.0},
	"muneca": {"name": "MUÑECA GIGANTE", "scale": 5.2},
	"conejo": {"name": "CONEJO GIGANTE", "scale": 6.0},
	"cascanueces": {"name": "CASCANUECES GIGANTE", "scale": 4.6},
}
var nut_shout: bool = false   # el aviso de los cascanueces sale una vez por nivel
var _local_n: int = 0   # turno de los enemigos propios del rincón (Locales)
var _ia_horde_n: int = 0          # turno de los peluches de IA en las hordas (7 dic)
var _ia_pool: Array = []
var _local_shout: Dictionary = {}   # avisos ya dados en esta misión
var xrng := RandomNumberGenerator.new()   # dado propio de brutos y gigantes
var giants: Array = []
var flank: Flanco   # ataque por el flanco con puntería (scripts/flanco.gd)
var room_toys: Array = []   # ronda 13: peluches sentados contra las paredes del cuarto (Plush)
var _toy_beat: float = 0.0
var giant_mat: StandardMaterial3D
var env_res: Environment
var sun_light: DirectionalLight3D
var theme: String = "cuarto"   # rincón de la casa del nivel (Scenery.THEMES)
var scene_pick: String = ""    # ronda 13: escenario elegido en el menú ("" = cambia con cada nivel)
var grenade_mesh: Mesh
var nade_mat: ShaderMaterial
var shop_icons: Dictionary = {}
var result_won: bool = false

# pelotón
var count: int = 10
var squad_engaged: bool = false
var horde_contact: bool = false   # hay peluches pegados al frente: el pelotón se para a pelear
var march: float = 1.0            # 0 parado, 1 avanzando (se frena y arranca suave)
var boss_dolly: float = 0.0       # retroceso suave de la cámara si el jefe no cabe (5 dic)
var cam_ahead: float = 5.0        # metros que la cámara va por delante del pelotón (ronda 10: casi abajo del todo)
var squad_x: float = 0.0
var target_x: float = 0.0
var squad_z: float = 0.0
var offs: Array = []          # Vector3 desplazamiento actual de cada soldado visible
var pops: Array = []          # escala de aparición 0..1
var t: float = 0.0
var fire_acc: float = 0.0
var kills: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var start_count: int = 10

# nivel
var level_len: float = 200.0
var z_stop: float = -200.0
var gates: Array = []
var zombies: Array = []
var groups: Array = []
var boss: Dictionary = {}
## titán de las misiones múltiplos de 5 (6 dic, scripts/titan.gd); null en las demás
var titan: Titan = null
var bosses: Array = []             # jefes del nivel (relevos); el que pelea es boss
var boss_eat_timer: float = 0.0
var growl_t: float = 1.0           # cuándo gruñe el próximo oso que se acerca
var waves: Array = []              # ondas expansivas de los rugidos
var cones: Array = []              # ronda 13: gritos de la muñeca en cono (aviso y onda)
var last_scream_lost: int = -1     # para las pruebas (tests/doll_dodge.gd)
var last_eye_lost: int = -1
var _cone_id: int = 0
var cone_warn_mat: StandardMaterial3D
## Ronda 13 (Pablo: «la lucha contra la muñeca en el modo difícil se ha hecho interminable… no
## se puede alargar tanto una pelea que no se va a ganar»). Si con el fuego que queda el pelotón
## no puede acabar con los jefes que quedan en un tiempo razonable, entran en furia: van a por
## el pelotón y lo despachan en pocos segundos. Una pelea que se va ganando no cambia.
var boss_fight_t: float = 0.0
var boss_rage: float = 0.0
var _rage_on: bool = false
var _rage_count0: int = 0
var _rage_check: float = 0.0
var wave_mats: Array = []         # [anillo del suelo, pared de aire]

# balas
var b_pos: Array = []
var b_vel: Array = []
var b_life: Array = []
var b_dmg: Array = []

# nodos
var world: Node3D
var level_root: Node3D
var cam: Camera3D
var shake: float = 0.0
var soldiers_mm: MultiMeshInstance3D
# abanderado (6 dic): el soldado del centro lleva la bandera del país de las tropas (scripts/bandera.gd)
var flag_bearer: Node3D
var flag_o: Vector3 = Vector3.ZERO   # sitio del abanderado dentro del pelotón (se desliza)
# soldados de rango: van en primera fila, más grandes y de otro color, y disparan por varios
const RANKS := [
	{"set": "sargento3d", "name": "SARGENTO", "plural": "SARGENTOS", "fire": 4.0, "scale": 1.3},
	{"set": "capitan3d", "name": "CAPITÁN", "plural": "CAPITANES", "fire": 10.0, "scale": 1.6},
]
const MAX_RANK := 24
var ranks: Array = [0, 0]          # cuántos sargentos y capitanes lleva el pelotón
var rank_mms: Array = []           # una MultiMesh por rango (vacío si no hay hojas 3D)
var _rank_seen: int = 0
var rank_pos: Array = []           # dónde van ahora (para que sus disparos salgan de ellos)
## Esquivas (5 dic, idea de Pablo): un botón SEPARA el pelotón hacia los lados y otro lo JUNTA en
## el centro durante MAN_DUR s; luego vuelve a su formación. Separarse salva de lo que cae en medio
## (ojo del oso, bolas del jefe, osos rodando); juntarse, de lo que llega por los lados (gigantes,
## zarpazos) y ayuda a salir del cono del grito. Recarga común de MAN_CD s.
const MAN_DUR := 2.0
const MAN_IN := 0.22
const MAN_OUT := 0.35
const MAN_CD := 5.0
const MAN_GAP := 1.25       # medio hueco que se abre en el centro al separarse (m)
var man_kind: String = ""   # "abrir", "juntar" o ""
var man_t: float = 0.0
var man_cd: float = 0.0
var man_uses: int = 0       # para las pruebas
var _rank_acc: float = 0.0
var soldier_shadows: MultiMeshInstance3D
var soldier_sprite: bool = false
var soldier_frames: int = 1
var soldier_fps: float = 10.0
var soldier_rows: int = 1          # 2: la segunda fila es disparar quieto
var soldier_mat: ShaderMaterial
var soldier_quad: QuadMesh
var bullets_mm: MultiMeshInstance3D
var hud: Hud
# 6 dic: anuncios con recompensa y compra de botones (scripts/monetizacion.gd)
var monet: Monetizacion
var ad_soldiers: int = 0        # soldados de más en la próxima misión (anuncio al perder)
var corps_trial: String = ""    # cuerpo de élite de prueba para una misión (anuncio)
var corps_before: String = ""   # el que se llevaba antes de la prueba
var _result_ad: String = ""     # premio del botón de anuncio del resultado ("double" o "soldiers")
var _attempt := 0
var _revive_used := false
var _resume_state := -1
var _trial_specials: Dictionary = {}
var sfx: Sfx
var fx: Fx
var bear_parts_cache: Array = []
var sprite_sets: Dictionary = {}   # todos los personajes en sprite (ver SPRITE_SETS)
var drum_meshes: Dictionary = {}
var car_mesh: Mesh
var crate_mesh: Mesh
var rocket_mesh: Mesh

# objetos del nivel y armas
var barrels: Array = []
var drags: Array = []   # fichas rotas que se arrastran hasta el pelotón (ronda 16)
var cielo: Cielo = null   # cielo vivo de los rincones al aire libre (ronda 16)
var eyes: Array = []   # ojos de botón que lanza el oso jefe (ronda 16)
var _eye_id: int = 0
var eye_mesh: Mesh = null
var eye_socket_mesh: Mesh = null
var eye_ring_mat: ShaderMaterial = null
var crates: Array = []
var hazards: Array = []      # pelotas y coches que cruzan
var tiles: Array = []        # casillas negativas (pegamento, plaga)
var debris: Array = []       # trozos de peluche volando
var rockets: Array = []
var bazooka_lv: int = 0
var bazooka_planned: int = 0
var gun_bonus: float = 0.0
var super_timer: float = 0.0
var rocket_acc: float = 0.0
var hazard_cd: float = 0.0
var tile_acc: float = 0.0
var mat_cache: Dictionary = {}
var rng := RandomNumberGenerator.new()
var visual_rng := rng
var _prog: float = 0.0  # 0 al principio del nivel, 1 al final (rampa de dificultad interna)

# ajustes (se guardan) y fuente de los textos 3D
var sound_on: bool = true
var vibration_on: bool = true
var eleven_on: bool = true   # sonidos de ElevenLabs retocados (false: los anteriores, sintetizados)
var gfx_high: bool = true   # gráficos ALTOS: antialiasing 4x, sombras suaves y con más detalle, filtrado 16x
var performance_tier: int = DeviceProfile.TIER_HIGH
var _building_level := false
var low_end: bool = false   # gama baja detectada (DeviceProfile): sin elección guardada arranca en NORMALES
var gfx_low_warned: bool = false   # aviso ya enseñado al forzar ALTOS en gama baja (una sola vez)
var _offer_normal_graphics := false
var _saved_adaptive_scale: float = 0.0   # escala 3D aprendida en sesiones anteriores (0: ninguna)
var show_fps: bool = false  # contador de imágenes por segundo en la esquina (para medir en el móvil)
var ui_font: Font
# marcador del pelotón: cambios que se muestran como +N / -N y estrellas del final
var peak_count: int = 0
var _count_seen: int = 0
var _float_acc: int = 0
var _float_t: float = 0.0
var _float_side: float = 1.0
var _badge_pos: Vector2 = Vector2(-1, -1)
var last_stats: Dictionary = {}
var total_enemies: int = 1
var _exp: float = 1.0          # pelotón esperado de un buen jugador (al generar el nivel)
var pballs: Array = []         # bolas de plaga del jefe
var pball_mesh: Mesh
var pball_mat: StandardMaterial3D
var _pball_id: int = 0
var lost_total: int = 0
var gained_total: int = 0
var fov_kick: float = 0.0
var fov_kick_prev: float = 0.0
# objetivos a tiro, calculados una vez por fotograma
var _tg_cache: Array = []
var _tg_frame: int = -1
# sombra de mancha compartida por todos los peluches en sprite
var zshadow_mesh: Mesh
var zshadow_mat: StandardMaterial3D


const Weekly = preload("res://scripts/mundial.gd")
var weekly := Weekly.new()
const Service = preload("res://scripts/expediente.gd")
var record := {}
var cloud := preload("res://scripts/nube_toy.gd").new()
var games := preload("res://scripts/play_toy.gd").new()
var dossier

func _ready() -> void:
	var initial_load := get_tree().has_meta("arranque")
	if initial_load:
		set_process(false)
		await _startup_stage(0.64, "Preparando pelotón")
	Idioma.start()
	_load()
	MeshKit.seg_k = 1.5 if gfx_high and (not OS.has_feature("mobile") or performance_tier >= DeviceProfile.TIER_UPPER) else 1.0
	ui_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	sfx = Sfx.new()
	add_child(sfx)
	sfx.keep_when_paused(["click", "pop", "pickup"])
	fx = Fx.new()
	add_child(fx)
	add_child(Flames.new())
	_build_environment()
	world = Node3D.new()
	add_child(world)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 52.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_load_sprite_sets()
	drum_meshes = {"bazuca": MeshKit.drum(Color("#E8344E")), "fusil": MeshKit.drum(Color("#2FA8FF")), "tropas": MeshKit.drum(Color("#3FBF3F")),
		"sargento": MeshKit.insignia(1), "capitan": MeshKit.insignia(2), "granadas": MeshKit.drum(Color("#6E8F2E"))}
	car_mesh = MeshKit.toy_car(Color("#FF5F5F"))
	crate_mesh = MeshKit.crate()
	rocket_mesh = MeshKit.rocket()
	_build_squad_nodes()
	if initial_load:
		await _startup_stage(0.72, "Montando el juego")
	hud = Hud.new()
	add_child(hud)
	hud.play_pressed.connect(_on_play)
	# 6 dic: al salir de la pantalla de resultado puede tocar un anuncio normal (Monetizacion)
	hud.next_pressed.connect(func() -> void: _after_result(func() -> void: hud.load_screen(_on_next)))
	hud.retry_pressed.connect(func() -> void: _after_result(func() -> void: hud.load_screen(_on_retry)))
	hud.menu_pressed.connect(func() -> void: hud.load_screen(_on_menu))
	hud.difficulty_changed.connect(func(i: int) -> void: hud.load_screen(_on_difficulty.bind(i)))
	hud.scene_changed.connect(func(i: int) -> void: hud.load_screen(_on_scene.bind(i)))
	hud.mission_chosen.connect(func(i: int) -> void: hud.load_screen(_on_mission.bind(i)))
	hud.tip_play.connect(func(lv: int) -> void: _after_result(func() -> void: hud.load_screen(_on_tip_play.bind(lv))))
	hud.volumes_changed.connect(func(m: float, fx: float) -> void:
		vol_music = m
		vol_fx = fx
		sfx.set_volumes(m, fx)
		_save())
	hud.tip_shop.connect(func() -> void: _after_result(func() -> void: hud.load_screen(_on_next)))
	hud.pause_pressed.connect(pause_game)
	hud.resume_pressed.connect(resume_game)
	hud.settings_changed.connect(_on_settings)
	hud.gfx_changed.connect(func(high: bool, fps: bool) -> void:
		var changed := high != gfx_high
		gfx_high = high
		show_fps = fps
		if changed:
			_offer_normal_graphics = false
			# al cambiar de ajuste se parte de la escala inicial de ese ajuste, no de la aprendida
			_adaptive_initialized = false
			_saved_adaptive_scale = 0.0
			_adaptive_raise_pending = false
			if high and low_end and not gfx_low_warned:
				gfx_low_warned = true
				hud.toast(tr("Gráficos ALTOS en gama baja: el juego puede ir lento"))
		if changed:
			_apply_gfx()
		else:
			hud.set_gfx(gfx_high, show_fps)
		_save())
	hud.shop_opened.connect(func() -> void: hud.load_screen(_on_shop_open))
	hud.shop_buy.connect(_on_shop_buy)
	hud.special_pressed.connect(use_special)
	hud.maneuver_pressed.connect(maneuver)
	hud.lang_pressed.connect(func() -> void: open_lang_selector(false))
	monet = Monetizacion.new()
	monet.skip_save = skip_save   # las pruebas no gastan el cupo de anuncios del día
	monet.blocked = func() -> bool: return state == State.RUN or state == State.BOSS
	monet.loading = func() -> bool: return _building_level or _has_loading_cover() or get_tree().has_meta("arranque") and get_tree().current_scene != self
	add_child(monet)
	monet.coins_granted.connect(_on_coins_granted)
	monet.ad_rewarded.connect(_on_ad_rewarded)
	monet.notice.connect(func(t2: String) -> void: hud.toast(t2))
	monet.changed.connect(func() -> void:
		if hud.is_shop_shown():
			_refresh_shop())
	hud.shop_ad.connect(func(tag: String) -> void: monet.show_ad(tag))
	hud.result_ad_pressed.connect(func() -> void:
		if _result_ad != "":
			monet.show_ad(_result_ad + ":" + str(_attempt)))
	hud.retry_armed_pressed.connect(func() -> void:
		if state == State.END and not result_won and _result_ad == "soldiers":
			monet.show_ad("armed:" + str(_attempt)))
	hud.rescue_pressed.connect(func() -> void:
		if _resume_state >= 0:
			monet.show_ad("rescue:" + str(_attempt)))
	hud.rescue_declined.connect(func() -> void:
		if _resume_state >= 0:
			state = _resume_state
			_resume_state = -1
			hud.rescue.hide()
			_end(false))
	entreno = Entrenamiento.new()
	entreno.setup(self)
	hud.root.add_child(entreno)
	dossier = preload("res://scripts/panel_mundial.gd").new()
	add_child(cloud)
	add_child(games)
	dossier.install(self)
	if not skip_save:
		games.install(self)
		if cloud.available() and not FileAccess.file_exists(SAVE_PATH):
			cloud.queue_save()
	hud.training_pressed.connect(func() -> void: hud.load_screen(entreno.open))
	entreno.changed.connect(func() -> void:
		if hud.shop.visible:
			_refresh_shop()
		hud.set_top(level, difficulty, coins))
	hud.sfx = sfx
	hud.set_settings(sound_on, vibration_on)
	hud.set_gfx(gfx_high, show_fps)
	_apply_gfx()
	sfx.set_eleven(eleven_on)
	hud.set_volumes(vol_music, vol_fx)
	sfx.set_volumes(vol_music, vol_fx)
	_apply_settings()
	hud.set_difficulty(difficulty)
	_refresh_menu()
	if initial_load:
		await setup_level(true)
	else:
		setup_level()
	hud.show_menu(level)
	var splash: Node = _show_oso_splash()
	# 6 dic: la primera vez, el selector de idioma (carta de presentación) con el paracaidista del
	# idioma del móvil cayendo en cuanto se va el sello de OsoStudio
	if not Idioma.chosen() and _app_start():
		var sel := open_lang_selector(false)
		if is_instance_valid(title_intro):
			# con la intro del título delante, el paracaidista cae cuando la intro termina
			title_intro.finished.connect(func() -> void:
				if is_instance_valid(sel):
					sel.drop_now())
		elif splash:
			splash.finished.connect(func() -> void:
				if is_instance_valid(sel):
					sel.drop_now())
		else:
			sel.drop_now()

	if _offer_normal_graphics and _app_start():
		if is_instance_valid(lang_sel):
			lang_sel.closed.connect(_show_graphics_offer, CONNECT_ONE_SHOT)
		elif is_instance_valid(title_intro):
			title_intro.finished.connect(_show_graphics_offer, CONNECT_ONE_SHOT)
		else:
			_show_graphics_offer()
	if initial_load:
		set_process(true)
		startup_ready.emit()


func _show_graphics_offer() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = tr("Gráficos")
	dialog.dialog_text = tr("Recomendamos usar gráficos normales para que el juego vaya más fluido en este móvil.")
	dialog.dialog_autowrap = true
	dialog.ok_button_text = tr("Usar normales")
	dialog.cancel_button_text = tr("Mantener altos")
	dialog.confirmed.connect(func() -> void:
		hud.gfx_changed.emit(false, show_fps)
		dialog.queue_free())
	dialog.canceled.connect(func() -> void:
		_offer_normal_graphics = false
		_save()
		dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered(Vector2i(mini(420, int(get_viewport().get_visible_rect().size.x * 0.9)), 160))


func _startup_stage(progress: float, stage: String) -> void:
	startup_progress.emit(progress, stage)
	if hud and hud.loading_cover and hud.loading_cover.visible:
		hud.update_loading(progress, stage)
	await get_tree().process_frame
	await get_tree().process_frame


## Selector de idioma con el paracaidista (scripts/selector_idioma.gd). Desde OPCIONES se abre
## encima; al cerrarlo se vuelve a OPCIONES. La caída del primer arranque la lanza drop_now().
var lang_sel: SelectorIdioma


func open_lang_selector(auto: bool) -> SelectorIdioma:
	if is_instance_valid(lang_sel):
		return lang_sel
	var was_opt: bool = hud.is_options_shown()
	hud.options.visible = false
	# el selector lleva su propio logo: el menú de detrás se esconde mientras está abierto
	hud.visible = false
	lang_sel = SelectorIdioma.new(self)
	add_child(lang_sel)
	lang_sel.closed.connect(func() -> void:
		hud.visible = true
		_on_lang_changed()
		if was_opt:
			hud.show_options())
	lang_sel.open(auto)
	return lang_sel


## Textos montados a trozos que hay que rehacer al cambiar de idioma
func _on_lang_changed() -> void:
	hud.call("_relang")
	hud.menu_mission.text = tr("MISIÓN %d") % level
	_refresh_menu()


var title_intro: Node = null   # intro del título TOY SOLDIER Z mientras se ve


## Sello de OsoStudio al arrancar, el mismo de A Chess Way (Pablo, 6 dic). Va en una capa por encima de todo; debajo
## ya está el menú montado, así que al fundirse se ve el menú. Solo cuando el juego arranca de verdad (escena
## principal): las pruebas que cargan main.tscn a mano no lo ven.
## true si es el arranque de verdad del juego (no una prueba que carga main.tscn a mano): o es la escena principal
## o la ha montado la escena de arranque (scripts/arranque.gd).
func _app_start() -> bool:
	return get_tree().current_scene == self or get_tree().has_meta("arranque")


func _show_oso_splash() -> Node:
	if not _app_start():
		return null
	if get_tree().has_meta("arranque"):
		# 7 dic: el sello ya lo enseñó la escena de arranque mientras cargaba; aquí solo la intro del título, que
		# arranca arranque.gd al quitar la pantalla de carga
		title_intro = _show_title_intro()
		return null
	# debajo del sello, la intro del título: ya está montada cuando el sello se funde y arranca entonces
	var intro := _show_title_intro()
	title_intro = intro
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var splash := OsoSplash.new()
	layer.add_child(splash)
	splash.leaving.connect(func() -> void:
		intro.target_rect = _menu_logo_rect()
		intro.play())
	splash.finished.connect(layer.queue_free)
	return splash


## Dónde se ve el logo del título en el menú (la intro acaba encima de él). Vacío si no lo encuentra.
func _menu_logo_rect() -> Rect2:
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is TextureRect and (n as TextureRect).is_visible_in_tree():
			var tr := n as TextureRect
			if tr.texture and tr.texture.resource_path.ends_with("logo_toysoldierz.png"):
				var r := tr.get_global_rect()
				var ts := tr.texture.get_size()
				var k := minf(r.size.x / ts.x, r.size.y / ts.y)
				var sz := ts * k
				return Rect2(r.get_center() - sz * 0.5, sz)
		stack.append_array(n.get_children())
	return Rect2()


## Intro del título «TOY SOLDIER Z» tras el sello de OsoStudio (Pablo, 6 dic): cada palabra sale de los anillos con un
## cañonazo (scripts/intro_titulo.gd). Un toque la salta; al acabar se abre un iris y queda el menú.
func _show_title_intro() -> IntroTitulo:
	var layer := CanvasLayer.new()
	layer.layer = 99
	add_child(layer)
	var intro := IntroTitulo.new()
	intro.muted = not sound_on
	layer.add_child(intro)
	intro.tree_exited.connect(layer.queue_free)
	return intro


# ------------------------------------------------------------ guardado

func _load() -> void:
	var hardware := DeviceProfile.detect()
	performance_tier = DeviceProfile.performance_tier(OS.get_name(), int(hardware.cores), int(hardware.ram_mb), String(hardware.gpu), RenderingServer.get_current_rendering_method() == "gl_compatibility")
	low_end = bool(hardware.low) or (OS.has_feature("mobile") and performance_tier == DeviceProfile.TIER_LOW)
	if low_end and OS.has_feature("mobile"):
		performance_tier = DeviceProfile.TIER_LOW
	gfx_high = DeviceProfile.default_gfx_high(low_end, false, true)
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		level = maxi(int(cf.get_value("p", "level", 1)), 1)
		# partidas de antes del selector: «level» era la misión más alta a la que se había llegado
		level_top = maxi(int(cf.get_value("p", "level_top", level)), level)
		var bs = cf.get_value("p", "stars", {})
		if bs is Dictionary:
			for k in bs:
				best_stars[int(k)] = clampi(int(bs[k]), 0, 3)
		var fl = cf.get_value("p", "fails", [0, 0])
		if fl is Array and fl.size() == 2:
			fail_level = int(fl[0])
			fail_n = int(fl[1])
		if int(cf.get_value("p", "campaign_format", 1)) < 2:
			level = Scenery.from_legacy_level(level)
			level_top = Scenery.from_legacy_level(level_top)
			fail_level = Scenery.from_legacy_level(fail_level)
			var migrated := {}
			for old in best_stars:
				migrated[Scenery.from_legacy_level(int(old))] = best_stars[old]
			best_stars = migrated
		difficulty = clampi(int(cf.get_value("p", "difficulty", 1)), 0, TIER.size() - 1)
		coins = int(cf.get_value("p", "coins", 0))
		# partidas de antes de la graduación: méritos aproximados por el nivel alcanzado
		merits = int(cf.get_value("p", "merits", Grados.merits_from_level(level_top)))
		upgrades["cuartel"] = int(cf.get_value("p", "cuartel", 0))
		upgrades["taller"] = int(cf.get_value("p", "taller", 0))
		upgrades["sarg"] = int(cf.get_value("p", "sarg", 0))
		upgrades["cap"] = int(cf.get_value("p", "cap", 0))
		hq_level = clampi(int(cf.get_value("p", "hq", 1)), 1, Cuartel.MAX_LEVEL)
		var sp = cf.get_value("p", "specials", {})
		if sp is Dictionary:
			for k in specials:
				specials[k] = maxi(int(sp.get(k, 0)), 0)
		var ar = cf.get_value("p", "arms", {})
		if ar is Dictionary:
			for k in arms:
				arms[k] = maxi(int(ar.get(k, 0)), 0)
		arm_pick = String(cf.get_value("p", "arm_pick", ""))
		if int(arms.get(arm_pick, 0)) <= 0:
			arm_pick = ""
		training_rewards = maxi(0, int(cf.get_value("p", "training_rewards", 0)))
		training_claims = maxi(0, int(cf.get_value("p", "training_claims", 0)))
		var uo = cf.get_value("p", "uniforms", ["verde"])
		if uo is Array:
			uniforms_owned = ["verde"]
			for u in uo:
				if not uniforms_owned.has(String(u)):
					uniforms_owned.append(String(u))
		uniform = String(cf.get_value("p", "uniform", "verde"))
		var co = cf.get_value("p", "corps_owned", [])
		corps_owned = []
		if co is Array:
			for c in co:
				if _corps_def(String(c)).size() > 0 and not corps_owned.has(String(c)):
					corps_owned.append(String(c))
		corps = String(cf.get_value("p", "corps", ""))
		if not corps_owned.has(corps):
			corps = ""
		# ronda 15 (Pablo): el escenario lo decide la misión; se ignora el que se eligiera antes
		scene_pick = ""
		if not uniforms_owned.has(uniform):
			uniform = "verde"
		sound_on = bool(cf.get_value("s", "sound", true))
		vibration_on = bool(cf.get_value("s", "vibration", true))
		eleven_on = bool(cf.get_value("s", "eleven", true))
		gfx_high = DeviceProfile.default_gfx_high(low_end, cf.has_section_key("s", "gfx_high"),
			bool(cf.get_value("s", "gfx_high", true)))
		gfx_low_warned = bool(cf.get_value("s", "gfx_low_warned", false))
		_offer_normal_graphics = DeviceProfile.should_offer_normals(low_end, cf)
		_saved_adaptive_scale = float(cf.get_value("s", "adaptive_scale", 0.0))
		show_fps = bool(cf.get_value("s", "fps", false))
		vol_music = clamp(float(cf.get_value("s", "vol_music", 1.0)), 0.0, 1.0)
		vol_fx = clamp(float(cf.get_value("s", "vol_fx", 1.0)), 0.0, 1.0)

	record = Service.read_record(cf,self)

func _save() -> void:
	if skip_save or weekly.active:
		return
	var cf := ConfigFile.new()
	cf.set_value("p", "campaign_format", 2)
	cf.set_value("p", "level", level)
	cf.set_value("p", "level_top", level_top)
	cf.set_value("p", "stars", best_stars)
	cf.set_value("p", "fails", [fail_level, fail_n])
	cf.set_value("p", "difficulty", difficulty)
	cf.set_value("p", "scene", scene_pick)
	cf.set_value("p", "coins", coins)
	cf.set_value("p", "merits", merits)
	cf.set_value("p", "cuartel", upgrades["cuartel"])
	cf.set_value("p", "taller", upgrades["taller"])
	cf.set_value("p", "sarg", int(upgrades.get("sarg", 0)))
	cf.set_value("p", "cap", int(upgrades.get("cap", 0)))
	cf.set_value("p", "hq", hq_level)
	cf.set_value("p", "specials", specials)
	cf.set_value("p", "arms", arms)
	cf.set_value("p", "arm_pick", arm_pick)
	cf.set_value("p", "training_rewards", training_rewards)
	cf.set_value("p", "training_claims", training_claims)
	cf.set_value("p", "uniforms", uniforms_owned)
	cf.set_value("p", "uniform", uniform)
	cf.set_value("p", "corps_owned", corps_owned)
	# un cuerpo de prueba (anuncio) no se guarda como puesto
	cf.set_value("p", "corps", corps if corps_trial == "" else corps_before)
	cf.set_value("s", "sound", sound_on)
	cf.set_value("s", "vibration", vibration_on)
	cf.set_value("s", "eleven", eleven_on)
	cf.set_value("s", "gfx_high", gfx_high)
	cf.set_value("s", "gfx_low_warned", gfx_low_warned)
	cf.set_value("s", "offer_normal_graphics", _offer_normal_graphics)
	cf.set_value("s", "adaptive_scale", _adaptive_scale if _adaptive_initialized else _saved_adaptive_scale)
	cf.set_value("s", "fps", show_fps)
	cf.set_value("s", "vol_music", vol_music)
	cf.set_value("s", "vol_fx", vol_fx)
	cf.set_value("service","v1",record)
	cf.set_value("service","date", Weekly.now())
	if cf.save(SAVE_PATH)==OK and cloud.is_inside_tree():
		cloud.queue_save()

func _on_settings(sound: bool, vib: bool) -> void:
	sound_on = sound
	vibration_on = vib
	_apply_settings()
	_save()


func _apply_settings() -> void:
	AudioServer.set_bus_mute(0, not sound_on)


## Calidad de imagen. ALTOS (por defecto desde la 0.1.55): antialiasing 4x (también suaviza el
## contorno de los soldados y peluches), sombras del sol con el doble de resolución y borde suave,
## filtrado anisótropo 8x en el suelo, humo más redondo y hojas de sprites algo más nítidas.
## NORMALES deja lo de la 0.1.54 (las texturas al doble de resolución se quedan en los dos).
func _apply_gfx() -> void:
	var cut := DeviceProfile.low_cut(low_end, gfx_high)
	if OS.has_feature("mobile") and not _adaptive_initialized:
		_adaptive_initialized = true
		_adaptive_scale = DeviceProfile.mobile_initial_scale(performance_tier, gfx_high, _saved_adaptive_scale)
		var pressure := DeviceProfile.pressure()
		_adaptive_scale = DeviceProfile.pressure_scale(_adaptive_scale, int(pressure.thermal), bool(pressure.memory))
	if OS.has_feature("mobile"):
		Engine.max_fps = _fps_budget(_adaptive_scale)
	else:
		_adaptive_scale = 1.0
	_apply_render_budget(_adaptive_scale)
	if hud:
		hud.set_gfx(gfx_high, show_fps)
		if hud.cuartel:
			hud.cuartel.set_quality(gfx_high and _adaptive_scale >= 0.95, cut or _adaptive_scale < 0.75)
			hud._layout_cq()


func _apply_render_budget(scale: float) -> void:
	var vp := get_viewport()
	var cut := DeviceProfile.low_cut(low_end, gfx_high)
	var budget := DeviceProfile.render_budget(scale, gfx_high, cut)
	if OS.has_feature("mobile"):
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			vp.scaling_3d_scale = scale
		var cap := _fps_budget(scale)
		if Engine.max_fps == 0 or cap < Engine.max_fps or state not in [State.RUN, State.BOSS]:
			Engine.max_fps = cap
	vp.msaa_3d = int(budget.msaa)
	vp.mesh_lod_threshold = float(budget.lod)
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_8X if budget.detail else Viewport.ANISOTROPY_4X
	# El atlas se reserva al cambiar de ajuste, nunca en mitad de la partida.
	if not _building_level and state != State.RUN and state != State.BOSS:
		RenderingServer.directional_shadow_atlas_set_size(1024 if not budget.shadows else (4096 if budget.detail else 2048), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if budget.detail else RenderingServer.SHADOW_QUALITY_HARD)
	if sun_light:
		sun_light.shadow_enabled = bool(budget.shadows)
		sun_light.shadow_blur = 0.8 if budget.detail else 0.6
		sun_light.directional_shadow_max_distance = float(budget.shadow_distance)
	if env_res:
		env_res.glow_enabled = bool(budget.glow)
	Fx.set_quality(bool(budget.detail))
	MeshKit.seg_k = 1.5 if budget.detail else 1.0
	RenderingServer.global_shader_parameter_set("sprite_lod_bias", -0.4 if budget.detail else 0.0)
	Ambiente.density = float(budget.particles)
	# La densidad de partículas ambientales se aplica en el siguiente montaje: no se reinician en plena partida.


func _fps_budget(scale: float) -> int:
	return 30 if scale < 0.75 else DeviceProfile.target_fps(performance_tier, DisplayServer.screen_get_refresh_rate())


func upgrade_cost(key: String) -> int:
	var lv: int = upgrades[key]
	return (40 + lv * 60) if key == "cuartel" else (60 + lv * 80)


func _refresh_menu() -> void:
	hud.set_top(level, difficulty, coins)
	hud.set_rank(Grados.index_for(merits), merits)
	hud.set_missions(level, level_top, best_stars)
	var th: String = scene_pick if scene_pick != "" else Scenery.theme_for(level)
	hud.set_scene(String(Scenery.NAMES.get(th, th)), scene_pick == "")
	if hud.is_shop_shown():
		_refresh_shop()


# ------------------------------------------------------------ escena fija

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8FD0FF")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color("#BFE3FF")
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env_res = env
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 0.6
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.25
	add_child(fill)


func _mat(c: Color, rough: float = 0.35) -> StandardMaterial3D:
	var key: String = c.to_html() + str(rough)
	if not mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic_specular = 0.7 if rough < 0.5 else 0.2
		mat_cache[key] = m
	return mat_cache[key]


## Material con textura procedural (assets/tex), proyectada en coordenadas del mundo:
## sirve igual para suelos, cajas y paredes sin preocuparse de sus UV.
func _tex_mat(name: String, per_m: float, rough: float = 0.6) -> StandardMaterial3D:
	var key: String = "tex_" + name + str(per_m)
	if not mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/%s.png" % name)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * per_m
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = rough
		mat_cache[key] = m
	return mat_cache[key]


func _mesh_inst(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	return mi


## Selecciona la hoja de la tropa o del cuerpo de élite.
func _apply_soldier_look() -> void:
	if flag_bearer != null:
		flag_bearer.set_country(flag_bearer.country_of(corps))
	if soldier_mat == null:
		return
	var key: String = "soldado3d"
	# cuerpo de élite: su hoja se carga solo cuando se lleva (cada una ocupa ~10 MB de vídeo)
	var elite: bool = false
	if corps != "":
		var ek: String = "elite_" + corps
		if not sprite_sets.has(ek):
			_load_elite_set(corps)
		if _has_set(ek, "run"):
			key = ek
			elite = true
	var m: Dictionary = sprite_sets[key]["run"]
	# soldados más pequeños (antes 1,75): los peluches parecen más grandes y el pelotón se lee mejor.
	# La hoja 3D cubre 0,87 de alto (para que quepa la bazuca) en vez de 0,73: cuadro mayor, mismo soldado
	var hq: float = 1.2 * (0.87 / 0.73 if key == "soldado3d" else 1.0)
	soldier_quad.size = Vector2(hq * float(m["w"]) / float(m["h"]), hq)
	soldier_quad.center_offset = Vector3(0, hq * 0.5, 0)
	soldier_mat.set_shader_parameter("atlas", _anim_tex(m))
	soldier_mat.set_shader_parameter("grid", Vector2(float(m["cols"]), float(m["rows"])))
	soldier_mat.set_shader_parameter("frames", float(m["frames"]))
	# los cuerpos llevan sus propios colores: el uniforme de color solo tiñe a la tropa normal
	var uh: Vector3 = _uniform_hsv("verde" if elite else uniform)
	soldier_mat.set_shader_parameter("recolor", uniform != "verde" and not elite)
	soldier_mat.set_shader_parameter("tint_hsv", uh)
	soldier_mat.set_shader_parameter("fabric", 0 if elite else _uniform_pattern(uniform))
	soldier_rows = int(m["rows"])
	soldier_frames = int(m["cols"]) if soldier_rows > 1 else int(m["frames"])
	soldier_fps = float(m["fps"])


## Una MultiMesh por rango con su hoja de dibujo 3D (sin hojas, no hay insignias en la pista)
func _build_rank_nodes() -> void:
	for ri in RANKS.size():
		if not _has_set(String(RANKS[ri]["set"]), "run"):
			rank_mms.clear()
			return
	for ri in RANKS.size():
		var m: Dictionary = sprite_sets[String(RANKS[ri]["set"])]["run"]
		var q := QuadMesh.new()
		var hq: float = 1.2 * 0.87 / 0.73 * float(RANKS[ri]["scale"])
		q.size = Vector2(hq * float(m["w"]) / float(m["h"]), hq)
		q.center_offset = Vector3(0, hq * 0.5, 0)
		var rmat := ShaderMaterial.new()
		rmat.shader = load("res://shaders/sprite_mm.gdshader")
		rmat.set_shader_parameter("atlas", _anim_tex(m))
		rmat.set_shader_parameter("grid", Vector2(float(m["cols"]), float(m["rows"])))
		rmat.set_shader_parameter("frames", float(m["frames"]))
		var rm := MultiMesh.new()
		rm.transform_format = MultiMesh.TRANSFORM_3D
		rm.use_custom_data = true
		rm.mesh = q
		rm.instance_count = MAX_RANK
		rm.visible_instance_count = 0
		var rmi := MultiMeshInstance3D.new()
		rmi.multimesh = rm
		rmi.material_override = rmat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.extra_cull_margin = 400.0
		add_child(rmi)
		rank_mms.append({"mm": rm, "cols": int(m["cols"]), "rows": int(m["rows"]), "fps": float(m["fps"])})


func _build_squad_nodes() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	soldier_sprite = _has_set("soldado3d", "run")
	if soldier_sprite:
		# un cuadrado por soldado, animado en el shader (hoja de dibujo 3D o de vídeo)
		soldier_quad = QuadMesh.new()
		mm.use_custom_data = true
		mm.mesh = soldier_quad
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/sprite_mm.gdshader")
		soldier_mat = sm
		_apply_soldier_look()
		mm.instance_count = MAX_VISIBLE
		mm.visible_instance_count = 0
		soldiers_mm = MultiMeshInstance3D.new()
		soldiers_mm.multimesh = mm
		soldiers_mm.material_override = sm
		soldiers_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_build_rank_nodes()
		# sombras de mancha bajo cada soldado
		var sh := MultiMesh.new()
		sh.transform_format = MultiMesh.TRANSFORM_3D
		sh.mesh = MeshKit.cylinder(0.22, 0.01, 12)
		sh.instance_count = MAX_VISIBLE
		sh.visible_instance_count = 0
		soldier_shadows = MultiMeshInstance3D.new()
		soldier_shadows.multimesh = sh
		var shm := StandardMaterial3D.new()
		shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shm.albedo_color = Color(0.05, 0.08, 0.2, 0.35)
		soldier_shadows.material_override = shm
		soldier_shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soldier_shadows.extra_cull_margin = 400.0
		add_child(soldier_shadows)
	else:
		mm.mesh = MeshKit.soldier()
		mm.instance_count = MAX_VISIBLE
		mm.visible_instance_count = 0
		soldiers_mm = MultiMeshInstance3D.new()
		soldiers_mm.multimesh = mm
	soldiers_mm.extra_cull_margin = 400.0
	add_child(soldiers_mm)
	flag_bearer = preload("res://scripts/bandera.gd").new()
	flag_bearer.visible = false
	add_child(flag_bearer)
	flag_bearer.set_country(flag_bearer.country_of(corps))
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	bm.use_custom_data = true
	# trazadoras: cuadrado orientado a la cámara con núcleo blanco y estela de color
	var tq := QuadMesh.new()
	tq.size = Vector2.ONE
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/tracer.gdshader")
	tq.material = tm
	bm.mesh = tq
	bm.instance_count = MAX_BULLETS
	bm.visible_instance_count = 0
	bullets_mm = MultiMeshInstance3D.new()
	bullets_mm.multimesh = bm
	bullets_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bullets_mm.extra_cull_margin = 400.0
	add_child(bullets_mm)


# ------------------------------------------------------------ nivel

func setup_level(initial_load: bool = false) -> void:
	_building_level = true
	_attempt += 1
	_revive_used = false
	_resume_state = -1
	_trial_specials.clear()
	_result_ad = ""
	if hud and hud.rescue:
		hud.rescue.hide()
	_inferno_ring_left = INFERNO_RING_SECONDS
	_inferno_wave_left = INFERNO_FURY_START
	_inferno_wave_started = false
	_inferno_deployed.clear()
	_inferno_unlocked = false
	_special_weapon_used = false
	man_kind = ""
	man_t = 0.0
	man_cd = 0.0
	_apply_soldier_look()
	if cielo and is_instance_valid(cielo):
		cielo.release()
	if level_root:
		world.remove_child(level_root)
		level_root.queue_free()
	cielo = null
	level_root = Node3D.new()
	world.add_child(level_root)
	gates.clear()
	_bot_choice.clear()
	_bot_next_burst = 0.0
	zombies.clear()
	groups.clear()
	barrels.clear()
	drags.clear()
	_eye_clear_all()
	crates.clear()
	hazards.clear()
	tiles.clear()
	pballs.clear()
	jacks.clear()
	cbombs.clear()
	_charge_strip = null
	waves.clear()
	for c in cones:
		for k in ["warn", "ring", "wall"]:
			if c[k] != null and is_instance_valid(c[k]):
				(c[k] as Node).queue_free()
	cones.clear()
	boss_fight_t = 0.0
	boss_rage = 0.0
	_rage_on = false
	_rage_check = 0.0
	growl_t = 1.0
	debris.clear()
	rockets.clear()
	boss = {}
	bosses.clear()
	if titan != null:
		titan.clear()
	titan = null
	b_pos.clear(); b_vel.clear(); b_life.clear(); b_dmg.clear(); b_col.clear(); b_sp.clear()
	rng.seed = level * 7919 + _dl() * 31 + seed_offset * 104729
	visual_rng = RandomNumberGenerator.new() if weekly.active else rng
	if weekly.active:
		visual_rng.seed = seed_offset * 3571
	wrng.seed = level * 92821 + _dl() * 13 + seed_offset * 7177
	# 5 dic: rrng no tenía semilla y mueve el bamboleo de los osos rodando: el bot no repetía
	# la misma partida con la misma semilla
	rrng.seed = level * 104723 + _dl() * 17 + seed_offset * 3301
	var d: Dictionary = DIFF[_dl()]
	level_len = 880.0 if weekly.active else min(260.0 + level * 22.0, 560.0)
	z_stop = -level_len
	start_count = 1 + 2 * int(upgrades["cuartel"]) + (3 if corps == "marina" else 0)
	count = start_count
	peak_count = count
	_count_seen = count
	lost_total = 0
	gained_total = 0
	_float_acc = 0
	_float_t = 0.0
	fov_kick = 0.0
	fov_kick_prev = 0.0
	march = 1.0
	horde_contact = false
	cam.fov = 52.0
	_tg_frame = -1
	squad_x = 0.0
	target_x = 0.0
	squad_z = 0.0
	offs.clear()
	pops.clear()
	kills = 0
	combo = 0
	t = 0.0
	shake = 0.0
	boss_eat_timer = 0.0
	bazooka_lv = 0
	# insignias compradas: se empieza con esos sargentos y capitanes (además del pelotón)
	ranks = [int(upgrades.get("sarg", 0)), int(upgrades.get("cap", 0))]
	count = start_count + int(ranks[0]) + int(ranks[1])
	peak_count = count
	_count_seen = count
	_rank_seen = count
	_rank_acc = 0.0
	missiles.clear()
	tank = {}
	hero = {}
	air_planes.clear()
	bombs.clear()
	fw_rockets.clear()
	bomber = {}
	bowl = {}
	fw = {}
	jeep = {}
	heli = {}
	dog = {}
	drone = {}
	medic = {}
	eng = {}
	drone_drops.clear()
	grenades = 0
	grenades_max = 0
	gren_cd = 0.0
	nades.clear()
	shells.clear()
	giants.clear()
	road_bits.clear()
	heavy = {}
	_wgate_last = -9
	_wgate_n = 0
	_calm_t = 0.0
	_chant_cd = 2.0
	bazooka_planned = 0
	gun_bonus = 0.0
	super_timer = 0.0
	rocket_acc = 0.0
	hazard_cd = 0.0
	tile_acc = 0.0
	Engine.time_scale = 1.0
	if fx:
		fx.clear()
	if Flames.inst:
		Flames.inst.clear()
	_corpse_reset()
	nut_shout = false
	_local_n = 0
	_local_shout.clear()
	var titan_kind := Titan.kind_for(level) if test_roster.is_empty() else ""
	if initial_load:
		await _startup_stage(0.81, "Preparando escenario")
	var layout_state := rng.state
	await _build_track(not titan_kind.is_empty(), initial_load)
	if weekly.active:
		rng.state = layout_state
	if initial_load:
		await _startup_stage(0.90, "Preparando misión")
	# secuencia del nivel: puertas alternadas con acciones (hordas, barriles, obstáculos, casillas, cajas)
	var z: float = -26.0
	var flip: bool = false
	var mini_done: bool = level < 2
	var barrel_done: bool = false
	# ritmo: nunca dos tramos seguidos sin horda (antes había niveles casi vacíos)
	var since_group: int = 0
	var last_update_z := z
	_exp = float(start_count)
	while z > -level_len + 25.0:
		_prog = clamp(-z / level_len, 0.0, 1.0)
		if not flip:
			_make_gate_pair(z, d)
		elif not mini_done and _prog > 0.55:
			_make_miniboss(z, d)
			mini_done = true
			since_group = 0
		elif not barrel_done and _prog > 0.15:
			_make_barrel(z, d)
			barrel_done = true
			since_group += 1
		else:
			var pick: String = "group"
			if since_group == 0:
				# los obstáculos y casillas no aparecen en el primer 20 % del nivel: se empieza con un soldado
				var early: bool = _prog < 0.2
				var opts: Array = [["group", 4.0], ["barrel", 1.6], ["crate", 0.6 if level >= 2 else 0.0], ["hazard", 1.5 if level >= 2 and not early else 0.0], ["tile", 1.2 if level >= 2 and not early else 0.0]]
				var total: float = 0.0
				for o in opts:
					total += float(o[1])
				var r: float = rng.randf() * total
				for o in opts:
					r -= float(o[1])
					if r <= 0.0:
						pick = o[0]
						break
			var with_group: bool = pick == "group" or pick == "crate"
			match pick:
				"group":
					_make_group(z, d)
				"barrel":
					_make_barrel(z, d)
				"crate":
					_make_crate(z)
					_make_group(z - 8.0, d)
				"hazard":
					_make_hazard(z)
					_exp *= 0.95
				"tile":
					_make_tile(z)
					_exp *= 0.95
					if rng.randf() < 0.5:
						_make_group(z - 6.0, d)
						with_group = true
			since_group = 0 if with_group else since_group + 1
		flip = not flip
		z -= rng.randf_range(17.0, 23.0)
		if initial_load and last_update_z - z >= 70.0:
			last_update_z = z
			await _startup_stage(lerpf(0.90, 0.97, clampf(-z / level_len, 0.0, 1.0)), "Preparando misión")
	# En Inferno, ninguna semilla de la primera misión debe quedar sin resistencia
	# organizada en el último tramo. Se combate contra peluches reales, sin bloqueo de equipo.
	if difficulty == INFERNO and level == 1:
		var last_front := -1
		for i in groups.size():
			if groups[i].get("inferno_front", false) and float(groups[i]["z"]) <= z_stop + 55.0:
				if last_front < 0 or float(groups[i]["z"]) < float(groups[last_front]["z"]):
					last_front = i
		if last_front < 0:
			_prog = 0.93
			_make_group(z_stop + 20.0, d)
			last_front = groups.size() - 1
		# Refuerzo físico de la última horda, idéntico con y sin equipo.
		# El armamento de área permite abrirse paso; nunca se bloquea por inventario.
		groups[last_front]["inferno_final_front"] = true
		for zb in zombies:
			if int(zb["group"]) == last_front:
				zb["hp"] = float(zb["hp"]) * INFERNO_FINAL_FRONT_HOLD
				zb["max"] = float(zb["max"]) * INFERNO_FINAL_FRONT_HOLD
	if initial_load:
		await _startup_stage(0.97, "Preparando misión")
	if not titan_kind.is_empty():
		titan = Titan.new(self, titan_kind)
		titan.make(d)
	else:
		_make_boss(d)
	_boss_fibers()
	xrng.seed = level * 15485863 + _dl() * 7919 + seed_offset * 31337
	_place_brutes(d)
	_place_giants()
	if flank == null:
		flank = Flanco.new(self)
	flank.plan()
	srng.seed = level * 49157 + _dl() * 101 + seed_offset * 2741
	_place_sky()
	# Preparar una sola vez los cambios de animación del reparto de esta misión.
	var cast := {}
	for enemy in zombies + bosses:
		var set_name: String = enemy.get("parts", {}).get("set", "")
		if not set_name.is_empty():
			cast[set_name] = true
	for set_name in cast:
		for anim in ["attack", "die"]:
			if _has_set(set_name, anim):
				_anim_tex(sprite_sets[set_name][anim])
	total_enemies = zombies.size() + 1
	_sync_soldiers(0.0)
	_update_camera(1.0)
	hud.hide_boss()
	hud.set_weapons("")
	hud.set_ammo(0, 0)
	hud.set_heavy("", 0, 0)
	_refresh_specials_hud()
	sfx.set_tension(0.0)
	_building_level = false


func _build_track(has_titan: bool, staged: bool = false) -> void:
	var total: float = level_len + 140.0
	var scenery_total := level_len + Titan.START_BACK + 62.0 if has_titan else total
	cam.far = 500.0 if has_titan else 400.0
	# rincón de la casa de este nivel (ronda 10): cuarto, arenero, ciudad de bloques o selva
	theme = scene_pick if scene_pick != "" else Scenery.theme_for(level)
	_release_unused_atlases(theme)
	if OS.has_feature("mobile"):
		Scenery.trim_render_caches(48 if bool(DeviceProfile.pressure().memory) else 96)
	room_toys.clear()
	var room: bool = theme == "cuarto"
	_apply_theme_env(theme)
	if Cielo.outdoor(theme):
		cielo = Cielo.new()
		level_root.add_child(cielo)
		cielo.setup(cam, env_res, sun_light, sfx, theme, level * 131 + seed_offset * 17 + _dl())
	# 6 dic: nevada, motas que brillan o burbujas alrededor de la cámara (scripts/ambiente.gd)
	if Ambiente.has(theme):
		var amb := Ambiente.new()
		level_root.add_child(amb)
		amb.setup(theme)
	# los muñecos gigantes sentados son solo del cuarto infantil (Pablo, 4 dic): cada rincón
	# tiene sus propios adornos
	var slots: Array = _toy_slots(total) if room else []
	if not room:
		await Scenery.new(level_root, scenery_total, level * 7717 + _dl() * 131 + seed_offset * 7).build(theme, staged)
	if staged:
		await _startup_stage(0.84, "Preparando escenario")
	await Dioramas.dress(level_root, theme, scenery_total, staged)
	if staged:
		await _startup_stage(0.87, "Preparando escenario")
	await _build_room_toys(slots, staged)
	# la pista es una pasarela elevada (una regla gigante sobre el cuarto); el suelo y los
	# juguetes del decorado quedan abajo, para dar profundidad como un puente
	var low := Node3D.new()
	low.position.y = -BRIDGE_H
	level_root.add_child(low)
	if room:
		var floor_m := PlaneMesh.new()
		floor_m.size = Vector2(120, scenery_total + 120)
		_mesh_inst(floor_m, _tex_mat("madera", 1.0 / 9.0, 0.55), Vector3(0, -0.02, -scenery_total * 0.5 + 40), low, false)
		# ronda 13: alfombra de puzle de goma de colores (tools/gen_cuarto.py) con su borde
		# blanco; antes era una moqueta azul con rayas amarillas y Pablo la veía como carretera
		var carpet := BoxMesh.new()
		carpet.size = Vector3(TRACK_HALF * 2 + 1.0, 0.06, total)
		_mesh_inst(carpet, _tex_mat("puzle", 1.0 / 4.5, 0.95), Vector3(0, 0.0, -total * 0.5 + 30), level_root, false)
		for s in [-1, 1]:
			var edge := BoxMesh.new()
			edge.size = Vector3(0.45, 0.1, total)
			_mesh_inst(edge, _mat(Color("#F4F1EA"), 0.9), Vector3(s * (TRACK_HALF + 0.3), 0.02, -total * 0.5 + 30), level_root, false)
		_build_bridge(total)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.22, 0.08, 1.6)
	var zz: float = 20.0
	while zz > -total + 30 and theme == "ciudad":
		_mesh_inst(dash, _mat(Color("#FFE23B"), 0.6), Vector3(0, 0.01, zz), level_root, false)
		zz -= 4.0
	# decorado: bloques, pelotas, ceras, libros (escala gigante: somos soldaditos). En los otros
	# rincones no se dibuja, pero se tiran igual los dados para que el trazado del nivel (que
	# sale del mismo dado) sea el mismo que antes
	var cols := [Color("#FF5F5F"), Color("#FFE23B"), Color("#2FA8FF"), Color("#3FBF3F"), Color("#FF9A1F"), Color("#B07CFF"), Color("#2EE6C8"), Color("#FF7EB6")]
	zz = 15.0
	while zz > -total:
		for s in [-1, 1]:
			var x: float = s * rng.randf_range(7.5, 16.0)
			var c: Color = cols[rng.randi() % cols.size()]
			var k: int = rng.randi() % 5
			var pos := Vector3(x, 0, zz + rng.randf_range(-3, 3))
			# sitio de un muñeco sentado (ronda 13): se tiran los mismos dados, pero no se dibuja
			var draw: bool = room and not _near_slot(slots, x, pos.z, 4.5)
			if k == 0 or k == 1:
				var sz: float = rng.randf_range(1.4, 3.0)
				var yaw: float = rng.randf_range(0, 1.2)
				if draw:
					var b := BoxMesh.new()
					b.size = Vector3(sz, sz, sz)
					var mi := _mesh_inst(b, _mat(c), pos + Vector3(0, sz * 0.5, 0), low)
					mi.rotation.y = yaw
					var stud := MeshKit.cylinder(sz * 0.16, sz * 0.12, 10)
					for q in 4:
						var sx: float = (q % 2 - 0.5) * sz * 0.5
						var sz2: float = (q / 2 - 0.5) * sz * 0.5
						_mesh_inst(stud, _mat(c), Vector3(sx, sz * 0.5 + sz * 0.06, sz2), mi)
			elif k == 2:
				var r: float = rng.randf_range(0.9, 1.8)
				if draw:
					var sp := MeshKit.sphere(r, 20, 12)
					_mesh_inst(sp, _mat(c, 0.25), pos + Vector3(0, r, 0), low)
			elif k == 3:
				var rot := Vector3(0, rng.randf_range(0, PI), PI * 0.5)
				if draw:
					var cr := Node3D.new()
					low.add_child(cr)
					cr.position = pos + Vector3(0, 0.45, 0)
					cr.rotation = rot
					_mesh_inst(MeshKit.cylinder(0.45, 5.0, 8), _mat(c, 0.6), Vector3.ZERO, cr)
					var tip := CylinderMesh.new()
					tip.top_radius = 0.05
					tip.bottom_radius = 0.45
					tip.height = 1.0
					tip.radial_segments = 8
					_mesh_inst(tip, _mat(c, 0.6), Vector3(0, 3.0, 0), cr)
			else:
				var hh: float = 0.0
				for q in rng.randi_range(2, 4):
					var bh: float = rng.randf_range(0.5, 0.9)
					var bsz := Vector3(rng.randf_range(3.0, 4.0), bh, rng.randf_range(2.2, 2.8))
					var bc: Color = cols[rng.randi() % cols.size()]
					var byaw: float = rng.randf_range(-0.3, 0.3)
					if draw:
						var bk := BoxMesh.new()
						bk.size = bsz
						var bm := _mesh_inst(bk, _mat(bc, 0.7), pos + Vector3(0, hh + bh * 0.5, 0), low)
						bm.rotation.y = byaw
					hh += bh
		zz -= rng.randf_range(9.0, 14.0)
	if not room:
		return
	# patas gigantes de la cama; paredes con friso, papel pintado infantil, ventanas con cortinas
	# y adornos (ronda 14, scripts/room_walls.gd)
	for s in [-1, 1]:
		_mesh_inst(MeshKit.cylinder(1.3, 30.0, 16), _mat(Color("#F5F1E8"), 0.4), Vector3(s * 18.0, 15.0, -level_len * 0.6), low)
	RoomWalls.build(level_root, scenery_total, -BRIDGE_H, level)


## Luz, cielo y niebla del rincón de la casa
func _apply_theme_env(th: String) -> void:
	if env_res == null:
		return
	var e: Dictionary = Scenery.ENV[th]
	env_res.background_mode = Environment.BG_COLOR
	env_res.sky = null
	if Dioramas.SURFACES.has(th):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load("res://assets/panoramas/%s.webp" % th)
		var sky := Sky.new()
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		sky.sky_material = panorama
		env_res.sky = sky
		env_res.background_mode = Environment.BG_SKY
	env_res.background_color = Color(e["bg"])
	env_res.fog_light_color = Color(e["fog"])
	env_res.fog_density = float(e["fog_d"])
	env_res.ambient_light_color = e["amb"]
	env_res.ambient_light_energy = float(e["amb_e"])
	if sun_light:
		sun_light.light_color = e["sun"]
		sun_light.light_energy = float(e["sun_e"])


## Ronda 13 (Pablo: «si es una habitación infantil, hay que poner grandes peluches y juguetes
## apoyados en las paredes… que muevan las cabezas al ritmo del pelotón»; y luego: «peluches de
## verdad, no zombies, con textura de verdad, apoyados sobre la pared del fondo, no tan pegados
## al camino»). Peluches grandes (Plush: ositos, conejos, perritos y elefantes) sentados con la
## espalda contra las paredes del cuarto y un par contra la pared del final. No se levantan, pero
## giran la cabeza siguiendo al pelotón y la mecen al ritmo de la marcha (_step_room_toys). Usan
## su propio dado: el trazado del nivel no cambia.
const ROOM_WALL_X := 33.0   # junto a la cara de dentro del rodapié (RoomWalls)


## Sitios de los peluches (con su propio dado), solo en el cuarto infantil.
func _toy_slots(total: float) -> Array:
	var tr := RandomNumberGenerator.new()
	tr.seed = level * 911 + _dl() * 37 + 77
	var out: Array = []
	var last: String = ""
	for side in [-1.0, 1.0]:
		var z: float = -4.0 - tr.randf_range(0.0, 9.0)
		while z > -total + 10.0:
			var kind: String = Plush.KINDS[tr.randi() % Plush.KINDS.size()]
			if kind == last:
				kind = Plush.KINDS[(Plush.KINDS.find(kind) + 1) % Plush.KINDS.size()]
			last = kind
			var sc: float = tr.randf_range(8.5, 11.5)
			out.append({"z": z, "side": side, "kind": kind, "var": tr.randi_range(0, 5), "sc": sc,
				"x": side * (ROOM_WALL_X - 0.4 * sc), "yaw": -side * (PI * 0.5 - tr.randf_range(0.25, 0.55)),
				"wob": tr.randf_range(0.8, 1.2), "lag": tr.randf_range(0.0, 0.12)})
			z -= tr.randf_range(13.0, 20.0)
	# dos grandes contra la pared del final, mirando al pelotón
	for sd in [-1.0, 1.0]:
		var sc2: float = tr.randf_range(12.0, 14.0)
		out.append({"z": -total - 29.0 + 0.4 * sc2, "side": sd, "kind": "oso" if sd < 0 else "conejo", "var": tr.randi_range(0, 5),
			"sc": sc2, "x": sd * tr.randf_range(13.0, 17.0), "yaw": -sd * 0.2, "wob": 1.0, "lag": tr.randf_range(0.0, 0.12)})
	return out


func _near_slot(slots: Array, x: float, z: float, r: float) -> bool:
	for sl in slots:
		if absf(float(sl["x"]) - x) < r and absf(float(sl["z"]) - z) < r:
			return true
	return false


func _build_room_toys(slots: Array, staged: bool = false) -> void:
	var deadline := Time.get_ticks_usec() + 8000
	for sl in slots:
		var rig: Dictionary = Plush.make(String(sl["kind"]), int(sl["var"]))
		var node: Node3D = rig["root"]
		var yaw: float = sl["yaw"]
		node.rotation.y = yaw
		node.position = Vector3(float(sl["x"]), -BRIDGE_H, float(sl["z"]))
		node.scale = Vector3.ONE * float(sl["sc"])
		level_root.add_child(node)
		for mi in rig["meshes"]:
			var gi: GeometryInstance3D = mi
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.visibility_range_end = 150.0
		room_toys.append({"node": node, "rig": rig, "side": sl["side"], "yaw": yaw, "z": float(sl["z"]),
			"wob": sl["wob"], "lag": sl["lag"]})
		if staged and Time.get_ticks_usec() >= deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec() + 8000


func _step_room_toys(delta: float) -> void:
	if room_toys.is_empty():
		return
	# un golpe por paso de la marcha (más lento con el pelotón parado), igual para todos
	_toy_beat += delta * (0.9 + 1.1 * march)
	var target := Vector3(squad_x, -1.0, squad_z)
	var k: float = min(delta * 6.0, 1.0)
	for toy in room_toys:
		var tz: float = toy["z"]
		if tz > squad_z + 30.0 or tz < squad_z - 120.0:
			continue
		var node: Node3D = toy["node"]
		if not is_instance_valid(node):
			continue
		var rig: Dictionary = toy["rig"]
		var neck: Node3D = rig["neck"]
		var d: Vector3 = target - node.position
		var rel: float = wrapf(atan2(d.x, d.z) - float(toy["yaw"]), -PI, PI)
		rel = clamp(rel, -1.25, 1.25)
		# la cabeza se ladea a un lado y al otro al ritmo de la marcha, todos a la vez
		var ph: float = (_toy_beat - float(toy["lag"])) * PI
		var tick: float = clamp(sin(ph) * 2.2, -1.0, 1.0)
		neck.rotation.y = lerp_angle(neck.rotation.y, rel + 0.1 * tick, k)
		neck.rotation.z = lerp(neck.rotation.z, 0.22 * float(toy["wob"]) * tick, min(delta * 10.0, 1.0))
		neck.rotation.x = 0.08 * absf(sin(ph * 2.0)) - 0.04


## Cuerpo de la pasarela (canto de la regla con marcas) y barandillas con postes.
func _build_bridge(total: float) -> void:
	var zc: float = -total * 0.5 + 30
	var body := BoxMesh.new()
	body.size = Vector3(TRACK_HALF * 2 + 1.4, BRIDGE_H, total)
	_mesh_inst(body, _tex_mat("regla", 1.0 / 3.0, 0.35), Vector3(0, -BRIDGE_H * 0.5 - 0.03, zc), level_root, false)
	# marcas de regla en los cantos
	var tick := BoxMesh.new()
	tick.size = Vector3(0.04, 1.0, 0.08)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tick
	var n: int = int(total / 1.0)
	mm.instance_count = n * 2
	for i in n:
		var z: float = 30.0 - float(i)
		var long: bool = i % 10 == 0
		var h: float = 1.4 if long else (0.9 if i % 5 == 0 else 0.5)
		for sd in 2:
			var sx: float = (TRACK_HALF + 0.72) * (1.0 if sd == 0 else -1.0)
			mm.set_instance_transform(i * 2 + sd, Transform3D(Basis().scaled(Vector3(1, h, 1)), Vector3(sx, -0.1 - h * 0.5, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat(Color("#3A2A10"), 0.8)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(mmi)
	# barandillas: postes (MultiMesh) y pasamanos
	var post := MeshKit.cylinder(0.07, 0.9, 8)
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = post
	var np: int = int(total / 2.5)
	pm.instance_count = np * 2
	for i in np:
		for sd in 2:
			var sx2: float = (TRACK_HALF + 0.62) * (1.0 if sd == 0 else -1.0)
			pm.set_instance_transform(i * 2 + sd, Transform3D(Basis(), Vector3(sx2, 0.45, 30.0 - i * 2.5)))
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	pmi.material_override = _mat(Color("#E9EEF5"), 0.3)
	level_root.add_child(pmi)
	for sd in [-1.0, 1.0]:
		var rail := BoxMesh.new()
		rail.size = Vector3(0.16, 0.12, total)
		_mesh_inst(rail, _mat(Color("#2FA8FF"), 0.25), Vector3(sd * (TRACK_HALF + 0.62), 0.92, zc), level_root)
		var rail2 := BoxMesh.new()
		rail2.size = Vector3(0.08, 0.06, total)
		_mesh_inst(rail2, _mat(Color("#E9EEF5"), 0.3), Vector3(sd * (TRACK_HALF + 0.62), 0.5, zc), level_root, false)


## Números redondos a partir de 20 (como en los juegos del género: +35, -120...).
static func _nice(x: float) -> int:
	if x < 20.0:
		return maxi(int(round(x)), 1)
	if x < 100.0:
		return int(round(x / 5.0)) * 5
	return int(round(x / 10.0)) * 10


func _gate_value(good: bool, d: Dictionary) -> Dictionary:
	var lv: float = float(level)
	if good:
		var r: float = rng.randf()
		if r < 0.05 and level >= 4:
			return {"op": "x", "v": 3}
		if r < 0.28:
			return {"op": "x", "v": 2}
		# las sumas crecen con el pelotón esperado: siguen compitiendo con el ×2
		var base: float = rng.randi_range(6, 14) + lv * 2.0
		return {"op": "+", "v": _nice(max(base, _exp * rng.randf_range(0.3, 0.75)))}
	var rb: float = rng.randf()
	if rb < 0.25:
		return {"op": "÷", "v": 3 if (_dl() >= 2 and _prog > 0.3 and rng.randf() < 0.35) else 2}
	# las restas se llevan una parte del pelotón esperado (más en Pesadilla);
	# al principio no pueden borrarlo entero
	var mr: Array = d["minus"]
	var v: float = max((rng.randi_range(6, 14) + lv * 3.0) * float(d["count"]) * lerp(0.35, 1.0, _prog), _exp * rng.randf_range(float(mr[0]), float(mr[1])))
	if _prog < 0.25:
		v = min(v, max(4.0 + level, _exp * 0.5))
	return {"op": "-", "v": maxi(_nice(v), 2)}


func _op_text(g: Dictionary) -> String:
	return "%s%d" % [g["op"] if g["op"] != "x" else "×", g["v"]]


static func apply_op(n: int, g: Dictionary) -> int:
	match g["op"]:
		"+": return n + int(g["v"])
		"x": return n * int(g["v"])
		"-": return n - int(g["v"])
		"÷": return int(n / int(g["v"]))
	return n


static func is_good(g: Dictionary) -> bool:
	return g["op"] == "+" or g["op"] == "x"


func _make_gate_pair(z: float, d: Dictionary) -> void:
	var a: Dictionary
	var b: Dictionary
	var roll: float = rng.randf()
	if roll < float(d["both_bad"]) and gates.size() >= 2:
		# las dos restan: hay que elegir el mal menor (o disparar para arreglar una)
		a = _gate_value(false, d)
		b = _gate_value(false, d)
	elif roll < float(d["bad"]):
		a = _gate_value(true, d)
		b = _gate_value(false, d)
	else:
		a = _gate_value(true, d)
		b = _gate_value(true, d)
	if rng.randf() < 0.5:
		var tmp := a
		a = b
		b = tmp
	# se empieza con un solo soldado: las dos primeras parejas de puertas siempre suman
	# (y sin multiplicar: ×2 con un soldado son dos, una trampa para quien empieza)
	if gates.size() < 2:
		var lo: int = rng.randi_range(5, 8) + level
		a = {"op": "+", "v": lo}
		b = {"op": "+", "v": lo + rng.randi_range(4, 7)}
		if rng.randf() < 0.5:
			var tmp2 := a
			a = b
			b = tmp2
	# puerta de arma: un lado se cambia por un arma que hay que abrir a tiros
	var wside: int = -1
	if _weapon_gate_due():
		wside = wrng.randi() % 2
		var w: Dictionary = _weapon_op(d)
		if wside == 0:
			a = w
		else:
			b = w
		_wgate_last = gates.size()
		_wgate_n += 1
	if wside >= 0:
		# el arma no suma soldados: el buen jugador que la coge tiene más fuego, no más tropa
		var other: Dictionary = b if wside == 0 else a
		_exp = max(_exp, float(apply_op(int(_exp), other)))
	else:
		_exp = max(float(maxi(apply_op(int(_exp), a), apply_op(int(_exp), b))), 1.0)
	var pair := {"z": z, "left": a, "right": b, "used": false, "nodes": [], "vis": [], "acc": [0.0, 0.0], "gained": [0, 0]}
	for side in 2:
		var vis := _make_gate_node((-1.0 if side == 0 else 1.0) * TRACK_HALF * 0.5, z, a if side == 0 else b)
		pair["nodes"].append(vis["node"])
		pair["vis"].append(vis)
	gates.append(pair)


static func shootable(g: Dictionary) -> bool:
	return g["op"] == "+" or g["op"] == "-" or (g["op"] == "w" and not g["open"])


## ¿Toca puerta de arma? Desde la tercera pareja, una de cada tres más o menos y nunca dos
## seguidas; en el nivel 1 como mucho una (para aprenderla).
func _weapon_gate_due() -> bool:
	if gates.size() < 2 or gates.size() - _wgate_last < 2:
		return false
	if level == 1 and _wgate_n >= 1:
		return false
	return wrng.randf() < (0.5 if level == 1 else 0.36)


## Arma de la puerta: la vida es lo que tarda en abrirla un buen jugador disparándole
func _weapon_op(d: Dictionary) -> Dictionary:
	var opts: Array = ["ametralladora", "ametralladora"]
	if level >= 2:
		opts.append("lanzallamas")
		opts.append("lanzallamas")
	if level >= 3:
		opts.append("granadas")
	# la pistola de agua sale en las puertas cuando el cuartel llega a Base cercada (nivel 3)
	if hq_level >= 3 and level >= 2:
		opts.append("agua")
	# mortero (Base con helipuerto, nivel 4) y lanzacohetes (Fortaleza, nivel 5): cuartel, entrega 3
	if hq_level >= 4 and level >= 3:
		opts.append("mortero")
	if hq_level >= 5 and level >= 3:
		opts.append("lanzacohetes")
	var key: String = opts[wrng.randi() % opts.size()]
	var sdps: float = 1.25 * (1.0 + 0.15 * int(upgrades["taller"]))
	var hp: float = max(5.0, _exp * sdps * [1.35, 1.7, 2.0, 2.3, 2.45][_dl()] * (1.0 + 0.03 * _lvd()))
	return {"op": "w", "w": key, "v": int(ceil(hp)), "hp": hp, "max": hp, "open": false}


## Puerta: postes, travesaño luminoso, panel de color y número. Las de suma y resta
## llevan además una barra de carga: los disparos la llenan y cada vez que se
## completa la puerta sube un punto (una resta puede acabar convertida en suma).
func _make_gate_node(x: float, z: float, g: Dictionary) -> Dictionary:
	if g["op"] == "w":
		return _make_weapon_gate_node(x, z, g)
	var good: bool = is_good(g)
	var c: Color = Color("#1E90FF") if good else Color("#E8344E")
	var edge: Color = Color("#7DF9FF") if good else Color("#FF8A8A")
	var n := Node3D.new()
	level_root.add_child(n)
	n.position = Vector3(x, 0, z)
	var post := BoxMesh.new()
	post.size = Vector3(0.28, 2.6, 0.28)
	for s in [-1, 1]:
		_mesh_inst(post, _mat(Color.WHITE, 0.3), Vector3(s * 1.85, 1.3, 0), n)
	var top := BoxMesh.new()
	top.size = Vector3(4.0, 0.3, 0.3)
	var glow := MeshKit.glow_mat(edge, 2.2)
	_mesh_inst(top, glow, Vector3(0, 2.65, 0), n, false)
	var panel := QuadMesh.new()
	panel.size = Vector2(3.5, 2.4)
	var pm := StandardMaterial3D.new()
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(c.r, c.g, c.b, 0.5 if good else 0.6)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_inst(panel, pm, Vector3(0, 1.3, 0), n, false)
	var l := Label3D.new()
	l.font = ui_font
	l.text = _op_text(g)
	l.font_size = 200
	l.outline_size = 44
	l.modulate = Color.WHITE
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.0085
	l.position = Vector3(0, 1.45, 0.05)
	n.add_child(l)
	var vis := {"node": n, "label": l, "panel": pm, "glow": glow, "fill": null, "flash": 0.0, "pulse": 0.0, "alpha": pm.albedo_color.a}
	if shootable(g):
		var bg := QuadMesh.new()
		bg.size = Vector2(2.9, 0.34)
		var bgm := StandardMaterial3D.new()
		bgm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bgm.albedo_color = Color(0.06, 0.08, 0.2, 0.8)
		_mesh_inst(bg, bgm, Vector3(0, 0.45, 0.03), n, false)
		var fq := QuadMesh.new()
		fq.size = Vector2(2.64, 0.2)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color("#FFE23B")
		var fi := _mesh_inst(fq, fm, Vector3(-1.32, 0.45, 0.06), n, false)
		fi.scale.x = 0.001
		vis["fill"] = fi
	return vis


## Puerta de arma: cristal ámbar con el arma de juguete dentro y la vida que le queda.
## Al abrirla a tiros se pone verde, el arma gira y pone ¡LISTA! (o ¡LISTO!); cruzándola se coge.
func _make_weapon_gate_node(x: float, z: float, g: Dictionary) -> Dictionary:
	var key: String = g["w"]
	var n := Node3D.new()
	level_root.add_child(n)
	n.position = Vector3(x, 0, z)
	var post := BoxMesh.new()
	post.size = Vector3(0.28, 2.6, 0.28)
	for s in [-1, 1]:
		_mesh_inst(post, _mat(Color("#2B2F38"), 0.3), Vector3(s * 1.85, 1.3, 0), n)
	var top := BoxMesh.new()
	top.size = Vector3(4.0, 0.3, 0.3)
	var glow := MeshKit.glow_mat(Color("#FFC233"), 2.4)
	_mesh_inst(top, glow, Vector3(0, 2.65, 0), n, false)
	var panel := QuadMesh.new()
	panel.size = Vector2(3.5, 2.4)
	var pm := StandardMaterial3D.new()
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(1.0, 0.55, 0.08, 0.42)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_inst(panel, pm, Vector3(0, 1.3, 0), n, false)
	# el arma, de perfil y flotando dentro del cristal
	var wp := Node3D.new()
	wp.position = Vector3(0, 1.72, 0.25)
	n.add_child(wp)
	var spin: MeshInstance3D = null
	if key == "granadas":
		if grenade_mesh == null:
			grenade_mesh = MeshKit.grenade()
		for k in 3:
			var gm := MeshInstance3D.new()
			gm.mesh = grenade_mesh
			gm.position = Vector3((k - 1) * 0.62, -0.42 + (0.12 if k == 1 else 0.0), 0)
			gm.rotation_degrees = Vector3(0, 30 + k * 40, (k - 1) * -14)
			gm.scale = Vector3.ONE * 1.25
			wp.add_child(gm)
	else:
		if not _wdisplay.has(key):
			_wdisplay[key] = MeshKit.heavy_display(key)
		var dsp: Dictionary = _wdisplay[key]
		var holder := Node3D.new()
		holder.scale = Vector3.ONE * {"ametralladora": 5.6, "agua": 4.4, "mortero": 4.6, "lanzacohetes": 4.6}.get(key, 5.2)
		holder.rotation_degrees = Vector3(0, 90, 0)
		wp.add_child(holder)
		var bm := MeshInstance3D.new()
		bm.mesh = dsp["body"]
		bm.position = Vector3(0, 0, -0.07 if key == "agua" else 0.12)
		holder.add_child(bm)
		if dsp["spin"] != null:
			spin = MeshInstance3D.new()
			spin.mesh = dsp["spin"]
			spin.position = Vector3(0, 0, 0.12)
			holder.add_child(spin)
	var title := Label3D.new()
	title.font = ui_font
	title.text = tr(String(WEAPONS[key]["name"])) + (" x%d" % GRENADE_AMMO if key == "granadas" else "")
	title.font_size = 50
	title.outline_size = 18
	title.modulate = Color("#FFE9A8")
	title.outline_modulate = Color("#1B2A4A")
	title.pixel_size = 0.0085
	title.position = Vector3(0, 2.28, 0.06)
	n.add_child(title)
	var l := Label3D.new()
	l.font = ui_font
	l.text = str(int(g["v"]))
	l.font_size = 150
	l.outline_size = 40
	l.modulate = Color.WHITE
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.0085
	l.position = Vector3(0, 0.62, 0.3)
	n.add_child(l)
	return {"node": n, "label": l, "panel": pm, "glow": glow, "fill": null, "flash": 0.0, "pulse": 0.0, "alpha": pm.albedo_color.a,
		"wpn": wp, "spin": spin, "title": title}


func _shoot_weapon_gate(g: Dictionary, side: int, dmg: float, p: Vector3) -> void:
	var op: Dictionary = g["left"] if side == 0 else g["right"]
	var vis: Dictionary = g["vis"][side]
	op["hit"] = true
	op["hp"] = float(op["hp"]) - dmg
	vis["flash"] = 1.0
	if rng.randf() < 0.35:
		fx.emit(p, Fx.K_SPARK, [Color(3.0, 2.6, 1.2), Color(3.0, 3.0, 3.6)], 1, 0.5, 2.5, 0.12, 0.0, 0.0, 1.4, 1.0)
	var l: Label3D = vis["label"]
	var left: int = int(ceil(max(float(op["hp"]), 0.0)))
	if left != int(op["v"]):
		op["v"] = left
		l.text = str(left)
	if float(op["hp"]) > 0.0:
		return
	# abierta: el cristal salta en pedazos y el arma queda girando, lista para cogerla
	op["open"] = true
	l.text = tr("¡%s!") % tr(String(WEAPONS[op["w"]].get("ready", "LISTA")))
	l.font_size = 110
	l.modulate = Color("#B6FF3B")
	vis["pulse"] = 1.0
	vis["alpha"] = 0.22
	var pm: StandardMaterial3D = vis["panel"]
	pm.albedo_color = Color(0.3, 1.0, 0.45, 0.22)
	var gm: StandardMaterial3D = vis["glow"]
	gm.albedo_color = Color("#7DFF8A") * 0.3
	gm.emission = Color("#7DFF8A")
	var np: Vector3 = (vis["node"] as Node3D).global_position + Vector3(0, 1.4, 0)
	Fx.sparks(level_root, np, Color("#FFE23B"), 40)
	fx.emit(np, Fx.K_CONFETTI, [Color(2.2, 2.6, 3.0), Color(1.6, 2.2, 2.6), Color(2.6, 2.0, 0.8)], 30, 3.0, 7.0, 0.9, -9.0, 0.4, 1.3, 1.0)
	sfx.play("clac", 0.0, 0.8)
	sfx.play("gate_good", -4.0, 1.4)
	var sp: Vector2 = _screen(np)
	if sp.x >= 0.0:
		hud.float_text(tr("¡%s %s!") % [tr(String(WEAPONS[op["w"]]["name"])), tr(String(WEAPONS[op["w"]].get("ready", "LISTA")))], sp + Vector2(0, -90), Hud.C_LIME, Hud.F_H2)


## Coste en daño de subir un punto una puerta; cada punto cuesta un poco más.
func _gate_cost(gained: int) -> float:
	return (3.0 + _lvd() * 1.0) * float(DIFF[_dl()]["hp"]) * (1.0 + 0.06 * gained)


## Puertas de suma o resta por cruzar que están a tiro (en orden, de la más cercana).
func _shootable_gates() -> Array:
	var out: Array = []
	for g in gates:
		if g["used"]:
			continue
		var dz: float = squad_z - float(g["z"])
		if dz > RANGE + 2.0:
			break
		if dz < 0.0:
			continue
		for side in 2:
			if shootable(g["left"] if side == 0 else g["right"]):
				out.append([g, side])
	return out


func _shoot_gate(g: Dictionary, side: int, dmg: float, p: Vector3) -> void:
	var op: Dictionary = g["left"] if side == 0 else g["right"]
	if op["op"] == "w":
		_shoot_weapon_gate(g, side, dmg, p)
		return
	var acc: Array = g["acc"]
	var gained: Array = g["gained"]
	var vis: Dictionary = g["vis"][side]
	var was_good: bool = is_good(op)
	acc[side] = float(acc[side]) + dmg
	vis["flash"] = 1.0
	var changed: bool = false
	while float(acc[side]) >= _gate_cost(int(gained[side])):
		acc[side] = float(acc[side]) - _gate_cost(int(gained[side]))
		gained[side] = int(gained[side]) + 1
		var sv: int = int(op["v"]) if op["op"] == "+" else -int(op["v"])
		sv += 1
		if sv == 0:
			sv = 1   # al cruzar el cero salta directamente a +1
		op["op"] = "+" if sv > 0 else "-"
		op["v"] = absi(sv)
		changed = true
	var fill: Variant = vis["fill"]
	if fill is MeshInstance3D:
		var fr: float = clamp(float(acc[side]) / _gate_cost(int(gained[side])), 0.0, 1.0)
		var fi: MeshInstance3D = fill
		fi.scale.x = max(fr, 0.001)
		fi.position.x = -1.32 * (1.0 - fr)
	if changed:
		var l: Label3D = vis["label"]
		l.text = _op_text(op)
		vis["pulse"] = 1.0
		sfx.play("click", -3.0, min(1.0 + float(gained[side]) * 0.04, 2.2), 0.04)
		if not was_good and is_good(op):
			_recolor_gate(vis, true)
			var np: Vector3 = (vis["node"] as Node3D).global_position + Vector3(0, 1.4, 0)
			Fx.sparks(level_root, np, Color("#7DF9FF"), 36)
			sfx.play("gate_good", -5.0, 1.25)
			var sp: Vector2 = _screen(np)
			if sp.x >= 0.0:
				hud.float_text("¡SUMA!", sp + Vector2(0, -90), Hud.C_CYAN, Hud.F_H2)
	elif rng.randf() < 0.3:
		fx.emit(p, Fx.K_SPARK, [Color(3.0, 3.0, 3.6), Color(3.0, 2.6, 1.0)], 1, 0.5, 2.5, 0.12, 0.0, 0.0, 1.4, 1.0)


func _recolor_gate(vis: Dictionary, good: bool) -> void:
	var c: Color = Color("#1E90FF") if good else Color("#E8344E")
	var edge: Color = Color("#7DF9FF") if good else Color("#FF8A8A")
	var pm: StandardMaterial3D = vis["panel"]
	vis["alpha"] = 0.5 if good else 0.6
	pm.albedo_color = Color(c.r, c.g, c.b, float(vis["alpha"]))
	var gm: StandardMaterial3D = vis["glow"]
	gm.albedo_color = edge * 0.3
	gm.emission = edge


## Pesadilla en las primeras misiones (ronda 16; Pablo, desde cero en Pesadilla: «he llegado a la
## misión 5 sin demasiados problemas»). Las hordas aguantan más y el jefe también, sobre todo en
## las misiones 1 y 2; el extra se va apagando hasta desaparecer en la 8. Recreo y Siesta, igual.
const NM_HOLD := 0.25
const NM_BOSS := 0.0


func _nightmare_early() -> float:
	if _dl() < 2:
		return 0.0
	return clampf((8.0 - float(level)) / 6.0, 0.0, 1.0)


## Peluches de IA disponibles para las hordas (los que tienen su hoja horneada)
func _ia_horde_pool() -> Array:
	if _ia_pool.is_empty():
		for k in IA_HORDE:
			if _has_set(k + "3d"):
				_ia_pool.append(k)
	return _ia_pool


func _make_group(z: float, d: Dictionary) -> void:
	var n: int = int((9 + _lvd() * 2.5 + rng.randi_range(0, 6)) * float(d["count"]) * lerp(0.5, 1.0, _prog))
	n = clamp(n, 3, 48)
	# las primeras hordas son pequeñas: se empieza con un soldado
	if _prog < 0.2:
		n = min(n, 3 + level / 2)
	# Las primeras puertas siguen permitiendo formar un pelotón. Después, Inferno
	# enfrenta al jugador con líneas de peluches que cubren la pista de lado a lado.
	var inferno_front := difficulty == INFERNO and _prog >= INFERNO_FRONT_FROM
	if inferno_front:
		n = mini(48, ceili(float(n) * 1.40))
	var gx: float = rng.randf_range(-2.0, 2.0)
	var grp := {"alive": 0, "disk": null, "z": z, "cleared": false, "woke": false, "look": "oso", "inferno_front": inferno_front}
	var gi: int = groups.size()
	# vida repartida para que la horda aguante horde_t segundos de fuego del pelotón
	# esperado (un poco más en cada nivel); ya no depende del nivel a secas, que en los
	# niveles altos hacía imposibles las primeras hordas con pocos soldados
	var sdps: float = 1.25 * (1.0 + 0.15 * int(upgrades["taller"]))
	var hold: float = float(d["horde_t"]) * lerp(0.6, 1.0, _prog) * (1.0 + 0.04 * (_lvd() - 1)) * (1.0 + NM_HOLD * _nightmare_early())
	if inferno_front:
		hold *= INFERNO_FRONT_HOLD
	var hp_base: float = max(1.2 * float(d["hp"]), _exp * sdps * hold / float(n))
	grp["plan"] = _exp * sdps
	_exp = max(_exp * 0.93, 1.0)
	# cada tanda es de un solo tipo de peluche (mezclados quedaban mal)
	var look: String = "oso"
	var roll: float = rng.randf()
	if level >= 3 and roll < 0.25:
		look = "conejo"
	elif roll < 0.42 and level >= 2 and not _ia_horde_pool().is_empty():
		# 7 dic: tandas de los peluches nuevos de IA, por turnos (sale del mismo dado: el
		# trazado del nivel no cambia)
		# el turno cuenta también la misión: si no, en cada misión saldría siempre el primero
		var pool: Array = _ia_horde_pool()
		look = pool[(level + _ia_horde_n) % pool.size()]
		_ia_horde_n += 1
	elif roll > 0.65:
		# ronda 11: la mitad de las tandas de muñecas pasan a ser de cascanueces (desde el nivel 2);
		# sale del mismo dado, así que el resto del nivel no cambia
		look = "cascanueces" if level >= 2 and roll > 0.825 else "muneca"
		# 6 dic (Pablo: «más personajes pequeños acordes al paisaje»): en los rincones con enemigos
		# propios (scripts/locales.gd), estas tandas son de los del rincón, por turnos. Sin dados
		# nuevos: el trazado del nivel no cambia
		var locs: Array = Locales.for_theme(theme)
		if not locs.is_empty():
			look = locs[_local_n % locs.size()]
			_local_n += 1
	if DIORAMA_HORDES.has(theme) and groups.size() % 3 != 2:
		var themed: Array = DIORAMA_HORDES[theme]
		look = themed[(groups.size() - groups.size() / 3) % themed.size()]
	if look == "conejo":
		# una tanda entera de conejos rabiosos llega mucho antes: menos conejos (misma vida
		# cada uno), para que no sea una trampa con un pelotón pequeño
		n = max(3, int(n * 0.7))
	grp["look"] = look
	# los cascanueces marchan en filas de cinco, al paso (mismos dados que una tanda suelta)
	var cols: int = mini(n, 5)
	var fx0: float = clampf(gx, -TRACK_HALF + 0.6 + (cols - 1) * 0.65, TRACK_HALF - 0.6 - (cols - 1) * 0.65)
	var mph: float = fposmod(z * 0.37, TAU)
	for i in n:
		var rabid: bool = look == "conejo"
		var pos := Vector3(clamp(gx + rng.randf_range(-3.0, 3.0), -TRACK_HALF + 0.5, TRACK_HALF - 0.5), 0, z + rng.randf_range(-3.0 - n * 0.25, 1.5))
		if look == "cascanueces":
			pos = Vector3(fx0 + (float(i % cols) - (cols - 1) * 0.5) * 1.3 + (pos.x - gx) * 0.03, 0, z + 1.0 - float(i / cols) * 1.6)
		if inferno_front:
			# Cinco columnas visibles y filas sucesivas: no hay un carril vacío permanente.
			pos.x = lerpf(-TRACK_HALF + 0.6, TRACK_HALF - 0.6, float(i % 5) / 4.0)
			pos.z = z - floorf(float(i) / 5.0) * 1.6
		var zb: Dictionary = _spawn_zombie(pos, "rabid" if rabid else "small", hp_base, d, gi, look)
		if look == "cascanueces":
			zb["march"] = true
			zb["ph"] = mph
			if zb["parts"].has("sprite"):
				var soldier_parts: Dictionary = zb["parts"]
				var frame_count := int(sprite_sets[soldier_parts["set"]]["walk"]["frames"])
				soldier_parts["frame_t"] = fposmod(mph / TAU, 1.0) * frame_count
			zb["speed"] = 1.7 * float(d["speed"])
			zb["tilt"] = 0.0
		if inferno_front:
			zb["inferno_front"] = true
			zb["speed"] = float(zb["speed"]) * INFERNO_FRONT_SPEED
		grp["alive"] = int(grp["alive"]) + 1
	groups.append(grp)


func _spawn_zombie(pos: Vector3, kind: String, hp_base: float, d: Dictionary, gi: int, look: String = "oso") -> Dictionary:
	var rabid: bool = kind == "rabid"
	var big: bool = kind == "big"
	var set_name: String = ""
	if rabid and _has_set("conejo3d"):
		set_name = "conejo3d"
	elif kind == "small":
		if (Locales.has(look) or TOY_NAMES.has(look)) and _has_set(look + "3d"):
			set_name = look + "3d"
		elif look == "cascanueces" and _has_set("cascanueces3d"):
			set_name = "cascanueces3d"
		elif IA_HORDE.has(look) and _has_set(look + "3d"):
			set_name = look + "3d"
		elif look == "muneca" and _has_set("muneca3d"):
			set_name = "muneca3d"
		elif _has_set("oso3d"):
			set_name = "oso3d"
	var parts: Dictionary
	if set_name != "":
		parts = _build_bear_sprite(set_name)
	elif big:
		parts = MeshKit.toon_bear_rig(1)
	else:
		parts = _build_bear(1 if rabid else (2 if big else 0))
	var node: Node3D = parts["root"]
	level_root.add_child(node)
	node.position = pos
	# peluches gigantes al lado de los soldaditos (los sprites guardan sus proporciones);
	# el radio de juego sale siempre de la escala de antes para no tocar el equilibrio
	var sc: float = 1.9 if rabid else (4.3 if big else rng.randf_range(2.2, 2.7))
	# los conejos se dibujan más grandes que su radio de juego (con 1.9 no se reconocían en
	# la horda); las orejas los dejan algo más altos que los osos
	# (sin tirar del rng, que movería el trazado del nivel)
	var vis: float = 2.8 + fmod(absf(pos.x * 7.3 + pos.z * 3.1), 0.4) if rabid else sc
	node.scale = Vector3.ONE * (6.2 if parts.has("toon") else vis)
	var hp: float = hp_base * (0.7 if rabid else (14.0 if big else 1.0))
	var zb := {
		"toy": look, "node": node, "parts": parts, "pos": pos, "kind": kind,
		"hp": hp, "max": hp,
		"speed": (3.6 if rabid else (1.3 if big else 1.7)) * float(d["speed"]) * rng.randf_range(0.85, 1.15),
		"bite": 3 if rabid else 2, "r": (2.2 if parts.has("toon") else 0.36 * sc), "rabid": rabid, "big": big,
		"active": false, "dead": false, "ph": rng.randf() * TAU, "walk": rng.randf() * TAU,
		"squash": 0.0, "flash": 0.0, "group": gi, "tilt": rng.randf_range(-0.45, 0.45),
		"twist": 0.0, "twist_t": rng.randf_range(1.0, 4.0), "lunge": 0.0, "lunged": false, "eat": 0.0,
		"color": MeshKit.STUFFING,
	}
	node.rotation.y = rng.randf_range(-0.4, 0.4)
	if Locales.has(look):
		zb["speed"] = float(zb["speed"]) * float(Locales.def(look).get("speed", 1.0))
	zombies.append(zb)
	return zb


func _make_boss(d: Dictionary) -> void:
	var lineup: Array = FINALISTAS[theme]
	if test_roster.is_empty() and lineup[0] != "oso":
		_build_ring()
		_make_partner(String(lineup[0]), -1, d)
		boss = bosses.back()
		var partners := _boss_roster()
		for i in partners.size():
			_make_partner(String(partners[i]), i, d)
		return
	var big: bool = level % 5 == 0
	var parts: Dictionary
	if ia_conejo and MeshKit.ia_has("oso"):
		parts = MeshKit.ia_rig("oso")
	else:
		parts = MeshKit.toon_bear_rig(2 if big else 0)
	BossMotion.prepare(parts, "oso")
	if level > 1:
		MeshKit.equip_bear(parts, level % 2 == 0)
	var node: Node3D = parts["root"]
	level_root.add_child(node)
	# más cerca que antes (24 m) para que el gigante se vea de verdad; anda la mitad de rápido
	# y sus bolas ruedan más despacio, así que llega y deja esquivar como antes
	var pos := Vector3(0, 0, z_stop - 15.0)
	node.position = pos
	node.scale = Vector3.ONE * (10.0 if big else 9.0)
	var hp: float = (220.0 + _lvd() * 150.0) * float(d["hp"]) * (1.4 if big else 1.0)
	# (el círculo verde del suelo se cambió por el cuadrilátero de los relevos: Pablo no lo entendía)
	_build_ring()
	boss = {
		"node": node, "parts": parts, "pos": pos, "hp": hp, "max": hp, "r": 0.36 * node.scale.x,
		"speed": 0.6 * float(d["speed"]), "name": "LA OSA MADRE" if big else "OSO GORDINFLÓN",
		"active": false, "dead": false, "ph": 0.0, "walk": 0.0, "squash": 0.0, "flash": 0.0,
		"tilt": 0.25, "twist": 0.0, "twist_t": 2.0, "lunge": 0.0, "eat": 0.0, "rabid": false, "big": true,
		"color": MeshKit.STUFFING, "look": "oso", "tstate": "wait", "tags": 0, "fresh": true,
		"bench": Vector3(0.0, 0.0, z_stop - 29.5),
	}
	bosses.append(boss)
	var roster: Array = _boss_roster()
	for i in roster.size():
		_make_partner(String(roster[i]), i, d)


# ------------------------------------------------------------ flujo

func _on_play() -> void:
	sfx.play("click")
	start_run()


func start_run() -> void:
	if _adaptive_raise_pending:
		_apply_adaptive_scale(minf(DeviceProfile.mobile_initial_scale(performance_tier, gfx_high, 0.0), _adaptive_scale + 0.05))
	if OS.has_feature("mobile"):
		var pressure := DeviceProfile.pressure()
		_apply_adaptive_scale(DeviceProfile.pressure_scale(_adaptive_scale, int(pressure.thermal), bool(pressure.memory)))
		Engine.max_fps = _fps_budget(_adaptive_scale)
	_adaptive_raise_pending = false
	_adaptive_good = 0
	_adaptive_slow = 0
	_adaptive_elapsed = 0.0
	_adaptive_frames = 0
	_adaptive_last_us = Time.get_ticks_usec()
	state = State.RUN
	hud.show_play()
	_refresh_specials_hud()
	hud.set_top(level, difficulty, coins)
	sfx.start_music()
	# tras los tambores suena un cántico grabado: la primera arenga espera a que acabe
	_chant_cd = 14.0
	sfx.voice("huh", -1.0, 0.0)
	# nombre del rincón de la casa donde pasa el nivel
	hud.shout_text(String(Scenery.NAMES.get(theme, "")), Color("#FFE23B"), 56)
	# 6 dic: refuerzos del anuncio de la pantalla de derrota
	if ad_soldiers > 0:
		count += ad_soldiers
		peak_count = maxi(peak_count, count)
		hud.shout_text(tr("¡+%d SOLDADOS DE REFUERZO!") % ad_soldiers, Hud.C_GAIN, 52)
		ad_soldiers = 0
	# arma para empezar (armería): se gasta ahora y el artillero sale al poco de arrancar
	_arm_wait = -1.0
	if arm_pick != "" and int(arms.get(arm_pick, 0)) > 0:
		arms[arm_pick] = int(arms[arm_pick]) - 1
		_arm_key = arm_pick
		_arm_wait = 1.4
		if int(arms[arm_pick]) <= 0:
			arm_pick = ""
		_save()


## Tras ganar se pasa por el cuartel (5 dic); su ¡A LA CARGA! empieza la misión siguiente
func _on_next() -> void:
	await _on_menu()
	_on_shop_open()


func _on_retry() -> void:
	if weekly.active:
		if weekly.week != Weekly.period(Weekly.now()):
			await _on_menu()
			dossier.open(-1)
			return
		_unpause()
		weekly.restore(self)
		weekly.begin(self, Weekly.now(),weekly.player)
		return
	_unpause()
	sfx.play("click")
	await setup_level(_has_loading_cover())
	start_run()


func _on_menu() -> void:
	if weekly.active:
		weekly.restore(self)
		_save()
	_unpause()
	sfx.play("click")
	sfx.stop_music()
	sfx.set_tension(0.0)
	state = State.MENU
	await setup_level(_has_loading_cover())
	_refresh_menu()
	hud.show_menu(level)


## Pausa: botón de la barra superior, botón Atrás o el móvil manda el juego a segundo plano.
func pause_game() -> void:
	if autoplay or get_tree().paused or (state != State.RUN and state != State.BOSS):
		return
	if flank != null:
		flank.cancel_aim_input()
	get_tree().paused = true
	hud.show_pause()


func resume_game() -> void:
	_unpause()


func _unpause() -> void:
	if get_tree().paused:
		get_tree().paused = false
	if hud:
		hud.hide_pause()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_adaptive_last_us = Time.get_ticks_usec()
			pause_game()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_adaptive_last_us = Time.get_ticks_usec()


## Atrás en Android: pausa en partida, continúa si ya está en pausa, vuelve al menú
## desde el resultado y solo cierra el juego desde el menú.
func _has_loading_cover() -> bool:
	return is_instance_valid(hud) and is_instance_valid(hud.loading_cover) and hud.loading_cover.visible


func _on_back() -> void:
	if _building_level or _has_loading_cover():
		return
	if dossier and dossier.visible:
		dossier.hide()
		return
	if hud == null:
		return
	if hud.is_pause_shown():
		resume_game()
	elif state == State.RUN or state == State.BOSS:
		pause_game()
	elif hud.is_result_shown():
		hud.load_screen(_on_menu)
	elif hud.is_missions_shown():
		hud.hide_missions()
	elif hud.is_options_shown():
		hud.options.visible = false
	elif hud.is_shop_shown():
		hud.shop.visible = false
	elif state == State.MENU:
		get_tree().quit()


func _on_difficulty(i: int) -> void:
	sfx.play("click")
	difficulty = i
	_save()
	await setup_level(_has_loading_cover())
	_refresh_menu()


## Selector de misiones (ronda 15): se elige una ya superada (o la que toca) y el fondo del
## menú se monta con su nivel.
func _on_mission(lv: int) -> void:
	sfx.play("click")
	level = clampi(lv, 1, level_top)
	_save()
	await setup_level(_has_loading_cover())
	_refresh_menu()
	hud.show_menu(level)


## Recomendación tras varios fracasos: jugar ya la misión anterior.
func _on_tip_play(lv: int) -> void:
	_unpause()
	sfx.play("click")
	level = clampi(lv, 1, level_top)
	_save()
	await setup_level(_has_loading_cover())
	start_run()


func _on_scene(step: int) -> void:
	# ronda 13: ◀ / ▶ recorre «cambia con cada nivel» y los cuatro rincones; el fondo del menú
	# se monta otra vez para que se vea el escenario elegido. Solo cambia el decorado y el
	# aspecto del gigante: el trazado del nivel sale del mismo dado en todos.
	var opts: Array = [""] + Scenery.THEMES
	var i: int = opts.find(scene_pick)
	scene_pick = String(opts[posmod(i + step, opts.size())])
	_save()
	await setup_level(_has_loading_cover())
	_refresh_menu()


func _end(won: bool) -> void:
	if state == State.END:
		return
	if not weekly.active and not won and count <= 0 and not _revive_used and not autoplay and monet and monet.ads_available():
		_revive_used = true
		_resume_state = state
		state = State.END
		hud.offer_rescue(maxi(1, ceili(peak_count * 0.5)))
		return
	state = State.END
	result_won = won
	_laser_clear()
	_gaze_clear()
	hud.pause_btn.visible = false
	hud.set_weapons("")
	hud.set_ammo(0, 0)
	hud.set_heavy("", 0, 0)
	_refresh_specials_hud()
	sfx.set_tension(0.0)
	sfx.stop_music()
	if weekly.active:
		weekly.finish(self,won)
		if weekly.result.official:
			games.finish()
		Engine.time_scale = 1.0
		_save()
		finished.emit(won)
		if not autoplay:
			_on_menu.call_deferred()
			dossier.show_result.call_deferred()
		return
	var d: Dictionary = DIFF[_dl()]
	var gain: int = 0
	var stars: int = 0
	var lvl_played: int = level
	var replay: bool = lvl_played < level_top
	var best_before: int = int(best_stars.get(lvl_played, 0))
	var tip: int = 0
	if won:
		gain = int((kills + count / 2 + level * 10) * float(d["reward"]))
		# estrellas: ganar es una; las otras dos, según los soldados que llegan vivos frente al
		# pelotón más grande que se tuvo. (9 dic, Pablo: «todas las misiones se acaban con una
		# estrella». Antes se medía lo perdido frente a lo ganado en toda la misión, y con jefes
		# que se comen medio pelotón casi nunca bajaba del 40 %: el bot sacaba 1 en 37 de 38
		# victorias en Recreo. Ahora, en Recreo, 2 estrellas en ~6 de cada 10 y 3 en ~1 de 4)
		var alive_k: float = float(count) / float(max(peak_count, 1))
		stars = 1 + (1 if alive_k >= 0.15 else 0) + (1 if alive_k >= 0.4 else 0)
		if stars > best_before:
			best_stars[lvl_played] = stars
		level += 1
		level_top = maxi(level_top, level)
		fail_n = 0
		sfx.play("win")
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void: sfx.voice("victoria", 0.0, 0.0))
		get_tree().create_timer(2.4, true, false, true).timeout.connect(func() -> void: sfx.say("victoria", 3))
	else:
		gain = int(kills * 0.5 * float(d["reward"]))
		# Pablo (4 dic): tras varios fracasos seguidos en la misma misión, se le recomienda una
		# anterior para ganar botones y comprar refuerzos en la tienda
		if fail_level == lvl_played:
			fail_n += 1
		else:
			fail_level = lvl_played
			fail_n = 1
		if difficulty != INFERNO and fail_n >= FAILS_TIP and lvl_played > 1:
			tip = lvl_played - 1
		sfx.play("lose")
		get_tree().create_timer(0.7, true, false, true).timeout.connect(func() -> void: sfx.say("derrota", 3))
	# entre misiones, cuando han callado la fanfarria y el sargento: si se ha ganado, una cadencia
	# del pelotón; si se ha perdido, la música por los caídos (empieza antes, con su redoble)
	get_tree().create_timer(5.0 if won else 3.0, true, false, true).timeout.connect(func() -> void:
		if state == State.END or state == State.MENU:
			sfx.coro_between(won))
	coins += gain
	# el cuerpo de élite de prueba (anuncio) dura una misión
	if corps_trial != "":
		corps = corps_before
		corps_trial = ""
	var progress: int = int(clamp(-squad_z / level_len, 0.0, 1.0) * 100.0)
	# graduación (ronda 14): méritos de la misión y, si toca, ascenso con su paga
	var m_gain: int = Grados.merits_for(won, stars, lvl_played, progress, difficulty)
	if replay:
		# repetir una misión ya superada da la mitad de méritos (los botones, enteros): así no
		# se sube de empleo repitiendo la misión 1, pero sí sirve para ganar botones
		m_gain = int(ceil(m_gain * 0.5))
	var m_before: int = merits
	var r_before: int = Grados.index_for(merits)
	merits += m_gain
	var r_after: int = Grados.index_for(merits)
	var promo: int = 0
	for r in range(r_before + 1, r_after + 1):
		promo += Grados.promo_coins(r)
	coins += promo
	last_stats = {"kills": kills, "alive": count, "gain": gain, "stars": stars, "peak": peak_count, "total": total_enemies,
		"lost": lost_total, "gained": gained_total, "progress": progress,
		"merits": m_gain, "m_before": m_before, "m_after": merits, "r_before": r_before, "r_after": r_after, "promo": promo,
		"level": lvl_played, "best_before": best_before, "replay": replay, "tip": tip}
	Service.mission(self,won,lvl_played,stars)
	_save()
	hud.set_top(level, difficulty, coins)
	finished.emit(won)
	if autoplay:
		return
	get_tree().create_timer(1.6 if won else 1.0, true, false, true).timeout.connect(show_result_now)


## Sale de la pantalla de resultado, con un anuncio normal antes si toca (nunca en partida)
func _after_result(f: Callable) -> void:
	if state == State.END and monet and not autoplay:
		monet.interstitial_then(f)
	else:
		f.call()


func show_result_now() -> void:
	hud.show_result(result_won, last_stats)
	if monet and not autoplay:
		monet.mission_done()
	# 6 dic: anuncio con premio: doblar los botones de la victoria o reintentar con refuerzos
	_result_ad = ""
	var g: int = int(last_stats.get("gain", 0))
	if monet and monet.ads_available():
		if result_won and g > 0:
			_result_ad = "double"
		elif not result_won:
			_result_ad = "soldiers"
	hud.set_result_ad("" if _result_ad == "" else (tr("▶ DOBLAR BOTONES (+%d)") % g if _result_ad == "double" else tr("▶ REINTENTAR CON +%d SOLDADOS") % Monetizacion.AD_SOLDIERS))
	hud.result_armed.visible = _result_ad == "soldiers"
	hud.result_armed.text = tr("▶ ANUNCIO · REINTENTAR CON ESPECIALES ×2") if specials.values().any(func(n): return int(n) > 0) else tr("▶ ANUNCIO · REINTENTAR CON 2 MISILES")


# ------------------------------------------------------------ entrada

func _input(event: InputEvent) -> void:
	if _building_level or _has_loading_cover():
		return
	if state == State.RUN and flank != null and flank.input(event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _building_level or _has_loading_cover():
		return
	if state != State.RUN and state != State.BOSS:
		return
	if flank != null and flank.busy():
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var w: float = get_viewport().get_visible_rect().size.x
		target_x += event.relative.x * (TRACK_HALF * 2.0 * 1.5 / max(w, 1.0))
		target_x = clamp(target_x, -TRACK_HALF, TRACK_HALF)
		hud.hint.visible = false


# ------------------------------------------------------------ bucle

# Resolución dinámica del mundo 3D; canvas_items conserva la nitidez de la UI.
var _adaptive_initialized := false
var _adaptive_scale: float = 1.0
var _adaptive_last_us := 0
var _adaptive_elapsed: float = 0.0
var _adaptive_frames: int = 0
var _adaptive_good: int = 0
var _adaptive_slow: int = 0
var _adaptive_raise_pending := false

func _boss_fibers() -> void:
	for b in bosses:
		if b.get("dead", false):
			continue
		var rig: Dictionary = b["parts"]
		if not rig.has("couture"):
			for piece: MeshInstance3D in rig.get("meshes",[]):
				piece.set_instance_shader_parameter("fine_detail",_adaptive_scale >= .75)
		if rig.has("couture"):
			var body: MeshInstance3D = rig["meshes"][0]
			body.set_instance_shader_parameter("fine_detail", _adaptive_scale >= 0.75)
			if rig.has("enamel"):
				rig.enamel.set_instance_shader_parameter("fine_detail", _adaptive_scale >= 0.75)


func _adaptive_graphics(_delta: float) -> void:
	if not OS.has_feature("mobile"):
		return
	var now := Time.get_ticks_usec()
	var delta := float(now - _adaptive_last_us) / 1000000.0
	_adaptive_last_us = now
	if (state != State.RUN and state != State.BOSS) or _building_level or get_tree().paused or delta < 0.0:
		_adaptive_elapsed = 0.0
		_adaptive_frames = 0
		_adaptive_good = 0
		_adaptive_slow = 0
		return
	_adaptive_elapsed += minf(delta, 1.0)
	_adaptive_frames += 1
	if _adaptive_elapsed < 3.0:
		return
	var fps: float = float(_adaptive_frames) / _adaptive_elapsed
	_adaptive_elapsed = 0.0
	_adaptive_frames = 0
	var ceiling: float = DeviceProfile.mobile_initial_scale(performance_tier, gfx_high, 0.0)
	var next_scale: float = minf(_adaptive_scale, ceiling)
	var pressure := DeviceProfile.pressure()
	var thermal := int(pressure.thermal)
	var memory := bool(pressure.memory)
	if thermal >= 3 or memory:
		_adaptive_raise_pending = false
		_adaptive_good = 0
		_adaptive_slow = 0
		_apply_adaptive_scale(DeviceProfile.pressure_scale(next_scale, thermal, memory))
		return
	var target := Entrenamiento3D.sample_target_fps()
	if fps < target * 0.8 or thermal >= 2:
		_adaptive_raise_pending = false
		_adaptive_slow += 1
		if _adaptive_slow >= 2 or fps < target * 0.55:
			next_scale = maxf(DeviceProfile.MIN_SCALE, next_scale - 0.10)
			_adaptive_slow = 0
		_adaptive_good = 0
	elif fps >= target * 0.95 and thermal < 2:
		_adaptive_slow = 0
		_adaptive_good += 1
		if _adaptive_good >= 20:
			_adaptive_raise_pending = _adaptive_scale < ceiling
			_adaptive_good = 0
	else:
		_adaptive_slow = 0
		_adaptive_good = 0
	_apply_adaptive_scale(next_scale)


func _apply_adaptive_scale(next_scale: float) -> void:
	if is_equal_approx(next_scale, _adaptive_scale):
		return
	_adaptive_scale = next_scale
	_boss_fibers()
	_apply_render_budget(next_scale)


func _process(delta: float) -> void:
	if _building_level or _has_loading_cover():
		return
	_adaptive_graphics(delta)
	if not weekly.active:
		_simulate(delta)
		return
	weekly.carry += delta
	while weekly.active and weekly.carry + 1e-9 >= Weekly.STEP:
		weekly.carry -= Weekly.STEP
		weekly.ticks += 1
		if weekly.ticks%30 == 1:
			var seconds := ceili((Weekly.LIMIT-weekly.ticks)/30.0)
			hud.prog_label.text = "%s · %d:%02d" % [tr("Práctica local" if weekly.player.is_empty() else "Campeonato mundial"),seconds/60,seconds%60]
		_simulate(Weekly.STEP)
		if weekly.active and weekly.ticks >= Weekly.LIMIT:
			_end(false)

func _simulate(delta: float) -> void:
	t += delta
	_step_room_toys(delta)
	if state in [State.RUN, State.BOSS] and titan != null and titan.phase == "dead":
		# La pelea ha terminado. No quedan ataques ni bajas durante la caída.
		titan.step(delta)
	elif state == State.RUN and flank != null and flank.step(delta):
		# ataque por el flanco: la marcha se para y solo se apunta (scripts/flanco.gd)
		_step_road(delta)
		_update_weapons_hud()
		if count <= 0:
			count = 0
			flank.clear()
			_end(false)
	elif state == State.RUN or state == State.BOSS:
		if autoplay:
			_bot()
		_step_squad(delta)
		if state == State.END:
			return
		_step_maneuver(delta)
		_step_gates()
		_step_zombies(delta)
		_step_boss(delta)
		_step_pballs(delta)
		_step_waves(delta)
		_step_cones(delta)
		_step_barrels(delta)
		_step_drags(delta)
		_step_eyes(delta)
		_step_jacks(delta)
		_step_cbombs(delta)
		_step_crates(delta)
		_step_hazards(delta)
		_step_tiles(delta)
		_step_fire(delta)
		_step_bullets(delta)
		_step_rockets(delta)
		_step_grenades(delta)
		_step_shells(delta)
		if _arm_wait >= 0.0:
			_arm_wait -= delta
			if _arm_wait < 0.0:
				_give_weapon(_arm_key, Vector3(squad_x, 0.8, squad_z - squad_radius() - 2.6))
				_record_inferno_deployment(_arm_key)
		_step_heavy(delta)
		_step_giants(delta)
		_step_road(delta)
		_step_sky(delta)
		_step_specials(delta)
		_step_chant(delta)
		_update_ranks()
		super_timer = max(super_timer - delta, 0.0)
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
		_update_weapons_hud()
		hud.set_progress(clamp(-squad_z / level_len, 0.0, 1.0), state == State.BOSS)
		if count <= 0:
			count = 0
			_end(false)
	elif state == State.MENU:
		squad_x = sin(t * 0.6) * 0.6
		_step_hazards(delta)
	_track_count(delta)
	_step_debris(delta)
	_sync_soldiers(delta)
	_animate_world(delta)
	_update_camera(delta)
	if cielo and is_instance_valid(cielo):
		cielo.step(delta)


## Cada cambio del pelotón se ve: el marcador salta y sale un +N / -N junto a él
## (los cambios muy seguidos se suman en un solo número).
func _track_count(delta: float) -> void:
	peak_count = max(peak_count, count)
	if count != _count_seen:
		var dn: int = count - _count_seen
		# entrenamiento «esquiva peluches»: una parte de las bajas por golpes y mordiscos se
		# salva (las puertas de resta ya han puesto _count_seen al día y no entran aquí)
		if dn < 0 and count > 0 and (state == State.RUN or state == State.BOSS) and train_k("esquivar") > 0.0:
			var save_f: float = float(-dn) * train_k("esquivar")
			var saved: int = int(save_f) + (1 if trng.randf() < save_f - floor(save_f) else 0)
			count += saved
			dn += saved
		_count_seen = count
		if dn > 0:
			gained_total += dn
		else:
			lost_total -= dn
		if state == State.RUN or state == State.BOSS:
			_float_acc += dn
			hud.count_bump(dn > 0)
	_float_t -= delta
	if _float_acc != 0 and _float_t <= 0.0 and _badge_pos.x >= 0.0:
		var up: bool = _float_acc > 0
		var big: bool = absi(_float_acc) >= 10
		# a un lado del marcador y subiendo poco: que no se confunda con el número de una puerta
		_float_side = -_float_side
		hud.float_text(("+%d" if up else "-%d") % absi(_float_acc), _badge_pos + Vector2(_float_side * rng.randf_range(85.0, 110.0), -24.0), Hud.C_GAIN if up else Hud.C_LOSS, Hud.F_H1 if big else Hud.F_H2, 55.0)
		_float_acc = 0
		_float_t = 0.3


func squad_radius() -> float:
	var n: int = min(count, MAX_VISIBLE)
	return min(0.4 * sqrt(float(n)) + 0.33, 3.6)


func _step_squad(delta: float) -> void:
	# La entrada y la caída cinematográficas de un titán no consumen tiempo de duelo.
	if difficulty == INFERNO and state == State.BOSS and (titan == null or titan.fighting()):
		_inferno_ring_left = maxf(0.0, _inferno_ring_left - delta)
		var seconds := ceili(_inferno_ring_left)
		hud.prog_boss.text = "%d:%02d" % [seconds / 60, seconds % 60]
		if _inferno_ring_left <= 0.0:
			# Salvaguarda del duelo; la furia normalmente lo resuelve mucho antes.
			_end(false)
			return
		_step_inferno_fury(delta)
	var r: float = squad_radius()
	if man_kind == "juntar":
		# juntos ocupan menos: pueden pegarse más al borde (así se esquiva a un gigante)
		r *= 1.0 - 0.6 * _man_k()
	var lim: float = max(TRACK_HALF - r * 0.85, 0.0)
	squad_x = lerp(squad_x, clamp(target_x, -lim, lim), min(delta * (11.5 if corps == "bersaglieri" else 10.0) * (1.0 + train_k("obstaculos")), 1.0))
	if state == State.RUN:
		# al chocar con el enemigo (horda u oso intermedio) el pelotón se para y pelea quieto
		var halt: bool = squad_engaged or horde_contact
		march = move_toward(march, 0.0 if halt else 1.0, delta * (7.0 if halt else 3.0))
		squad_z -= (5.0 if weekly.active else RUN_SPEED) * march * delta
		if squad_z <= z_stop:
			squad_z = z_stop
			state = State.BOSS
			if titan != null:
				titan.arrive()
				return
			boss["active"] = true
			boss["tstate"] = "fight"
			_boss_toughen(boss)
			boss["throw_cd"] = 1.4
			sfx.play("boss", 0.0)
			sfx.start_boss_music()
			sfx.voice("grito", 0.0, 0.0)
			sfx.say("jefe", 3)
			hud.shout_text(String(boss["name"]), Color("#B6FF3B"), 56)
			hud.set_boss(String(boss["name"]), 1.0)
			shake = 0.6


## La furia añade ondas de suelo cada vez más rápidas y potentes. Se ven y se oyen
## antes de alcanzar al pelotón, pero desplazarse indefinidamente de lado no las evita.
## No depende del inventario ni del número de soldados; se aplica también a los titanes.
func _step_inferno_fury(delta: float) -> void:
	if boss.is_empty() or boss.get("dead", false) or not boss.get("active", false):
		return
	_inferno_wave_left -= delta
	if _inferno_wave_left > 0.0:
		return
	var pressure := clampf((INFERNO_RING_SECONDS - _inferno_ring_left - INFERNO_FURY_START) / (INFERNO_RING_SECONDS - INFERNO_FURY_START), 0.0, 1.0)
	_inferno_wave_left = lerpf(6.5, 3.5, pressure)
	if not _inferno_wave_started:
		_inferno_wave_started = true
		hud.shout_text(tr("¡FURIA!"), Hud.C_LOSS, 64)
	_boss_cry(boss)
	var bp: Vector3 = boss["pos"]
	# La onda nace en la pista, del lado del jefe, y su frente abarca ambos bordes.
	var origin := Vector3(0.0, 0.0, clampf(bp.z, squad_z - 16.0, squad_z - 7.0))
	_spawn_wave(origin, 0.5, false, lerpf(1.15, 2.8, pressure))


## Vida de la puerta de arma según el pelotón real (ronda 10, a Pablo le era imposible abrirlas
## en Pesadilla: la vida salía del pelotón de un jugador perfecto). Mientras se acerca y nadie
## le ha disparado, la vida es lo que tarda en abrirla el pelotón que lleva: segundos de fuego
## de todo el pelotón, por dificultad. Al primer disparo se queda fija.
const WGATE_T := [0.98, 1.15, 1.3, 1.45, 1.57]


func _fit_weapon_gate(g: Dictionary) -> void:
	var dz: float = squad_z - float(g["z"])
	if dz > 70.0 or dz < 0.0:
		return
	for side in 2:
		var op: Dictionary = g["left"] if side == 0 else g["right"]
		if op["op"] != "w" or op["open"] or op.get("hit", false):
			continue
		var hp: float = max(5.0, dps() * float(WGATE_T[_dl()]) * (1.0 + 0.02 * _lvd()) * (0.75 if corps == "rangers" else 1.0))
		op["hp"] = hp
		op["max"] = hp
		var v: int = int(ceil(hp))
		if v != int(op["v"]):
			op["v"] = v
			(g["vis"][side]["label"] as Label3D).text = str(v)


func _step_gates() -> void:
	for g in gates:
		if g["used"]:
			continue
		_fit_weapon_gate(g)
		if squad_z <= float(g["z"]):
			g["used"] = true
			var left: bool = squad_x < 0.0
			var op: Dictionary = g["left"] if left else g["right"]
			var before: int = count
			count = max(apply_op(count, op), 0)
			if corps == "extranjera" and count < before:
				count = before - int(round(float(before - count) * 0.8))
			var chosen: Node3D = g["nodes"][0 if left else 1]
			var other: Node3D = g["nodes"][1 if left else 0]
			var p: Vector3 = chosen.global_position + Vector3(0, 1.4, 0)
			var sp: Vector2 = _screen(p)
			if op["op"] == "w":
				if OS.has_environment("CA_DEBUG"):
					var oth: Dictionary = g["right"] if left else g["left"]
					print("WGATE z=%d %s open=%s hp=%.0f/%.0f count=%d otro=%s%d" % [int(g["z"]), op["w"], op["open"], op["hp"], op["max"], count, oth["op"], int(oth.get("v", 0))])
				if op["open"]:
					_give_weapon(String(op["w"]), p)
				else:
					# sin abrir no se coge: el cristal se rompe contra el pelotón y no da nada
					Fx.sparks(level_root, p, Color("#FFC233"), 24)
					sfx.play("gate_bad", -6.0, 1.2)
					sfx.voice("oh")
					if sp.x >= 0.0:
						hud.float_text("¡CERRADA!", sp, Hud.C_LOSS, 80)
			elif is_good(op):
				Fx.sparks(level_root, p, Color("#7DF9FF"), 40)
				Fx.confetti(level_root, p, Color("#2FA8FF"), 20)
				sfx.play("gate_good")
				if count - before >= maxi(5, int(before * 0.3)):
					sfx.voice("hurra")
				fov_kick = 4.0
				if sp.x >= 0.0:
					hud.float_text(_op_text(op), sp, Hud.C_CYAN, 96)
			else:
				Fx.sparks(level_root, p, Color("#FF5050"), 30)
				Fx.smoke(level_root, Vector3(squad_x, 0.5, squad_z), 16)
				sfx.play("gate_bad")
				# algo malo: el pelotón se lamenta "¡oh!"; si cuesta mucho, grita de dolor
				if before - count >= maxi(5, int(before * 0.25)):
					sfx.voice("dolor")
				else:
					sfx.voice("oh")
				if sp.x >= 0.0:
					hud.float_text(_op_text(op), sp, Hud.C_LOSS, 96)
				_vibrate(60)
				shake = max(shake, 0.25)
			# el número ya sale de la puerta: el marcador solo salta
			if count != before:
				hud.count_bump(count > before)
			if count > _count_seen:
				gained_total += count - _count_seen
			else:
				lost_total += _count_seen - count
			_count_seen = count
			if count < before:
				_soldier_deaths(min(before - count, 6))
			for nd in [chosen, other]:
				var tw := create_tween()
				tw.tween_property(nd, "scale", Vector3(1.2, 0.01, 1.2), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				tw.tween_callback(nd.queue_free)


func _step_zombies(delta: float) -> void:
	var r: float = squad_radius()
	squad_engaged = false
	horde_contact = false
	var bear_near: bool = false
	var nearest: float = 999.0
	var big_active: Dictionary = {}
	for zb in zombies:
		if zb["dead"]:
			continue
		var pos: Vector3 = zb["pos"]
		var ahead: float = squad_z - pos.z
		if not zb["active"]:
			if ahead < (34.0 if zb["big"] else 30.0):
				zb["active"] = true
				var gi: int = zb["group"]
				if gi >= 0 and not zb["big"]:
					_scale_to_squad(zb, groups[gi])
				if zb["big"]:
					# mini_t se ajustó con el pelotón a 8 m/s: más despacio tarda más en llegar al
					# oso y, sin compensarlo, el oso moría antes de la pelea cuerpo a cuerpo
					if zb.get("brute", false):
						_toughen(zb, float(DIFF[_dl()]["brute_t"]))
						sfx.play("gr" + str(1 + visual_rng.randi() % 3), 0.0, 0.6)
					else:
						_toughen(zb, float(DIFF[_dl()]["mini_t"]) * 8.0 / RUN_SPEED)
						sfx.say("oso_grande", 2)
					sfx.play("roar", 0.0, 1.25)
					hud.shout_text(String(zb.get("name", "")), Color("#FF9A1F"), 60)
				elif gi >= 0 and not groups[gi]["woke"]:
					groups[gi]["woke"] = true
					if groups[gi]["look"] in ["muneco_nieve", "duende"] and Dioramas.SURFACES.has(theme) and count >= 5 and -squad_z > level_len * 0.18 and sky_drops.is_empty() and _calm_now(true):
						zb["toy_windup"] = 0.0
						zb["toy_payload"] = "regalo" if groups[gi]["look"] == "duende" else "nieve"
					sfx.play("growl", -4.0, visual_rng.randf_range(0.85, 1.15), 0.3)
					# cada tanda se anuncia con su sonido (la muñeca da miedo; los peluches, en masa)
					var look: String = String(groups[gi]["look"])
					if sfx.has("toy_" + look):
						sfx.play("toy_" + look, -1.0, 1.0, 0.6)
					if look == "oso":
						# los osos llegan gruñendo, con el gemido de la masa por debajo
						sfx.play("osos", -2.0, visual_rng.randf_range(0.92, 1.06), 1.5)
						sfx.play("horda", -10.0, visual_rng.randf_range(0.95, 1.05), 1.5)
						growl_t = 1.2
					elif look == "cascanueces":
						# castañeteo de dientes de madera, redoble y gritos de terror
						sfx.play("cascanueces", -2.0, visual_rng.randf_range(0.95, 1.05), 1.5)
						if not nut_shout:
							nut_shout = true
							hud.shout_text("¡CASCANUECES!", Color("#FF5A4E"), 64)
					elif Locales.has(look):
						var ld: Dictionary = Locales.def(look)
						var snd: String = String(ld.get("sound", ""))
						sfx.play(snd if snd != "" and sfx.has(snd) else "horda", -2.0, visual_rng.randf_range(0.95, 1.05), 1.5)
						if not _local_shout.has(look):
							_local_shout[look] = true
							hud.shout_text(String(ld.get("shout", "")), Color("#FF5A4E"), 64)
					else:
						sfx.play("muneca" if look == "muneca" else "conejos", -3.0, visual_rng.randf_range(0.95, 1.05), 1.5)
			else:
				if ahead < 60.0:
					_animate_bear(zb, delta, 0.15)
				continue
		nearest = min(nearest, abs(ahead))
		var ph: float = zb["ph"]
		var lurch: float = 0.25 + 1.6 * pow(abs(sin(t * (5.0 if zb["rabid"] else 2.6) + ph)), 4.0)
		if zb.get("march", false):
			lurch = 0.85   # los cascanueces marchan al paso: misma velocidad media, sin tirones
		var toy: String = zb.get("toy", "")
		var start_pos: Vector3 = zb["pos"]
		match toy:
			"radiocontrol", "reno":
				lurch = 2.4 if fmod(t + ph, 2.0) > 1.4 else 0.42
			"hojalata":
				lurch = 1.55 if sin(t * 4.0 + ph) > 0 else 0.25
			"jengibre", "marioneta":
				pos.x += delta * sin(4.0 * t + ph) * 1.9
			"resorte", "caballito", "unicornio", "dino_felpa":
				lurch = 0.42 + 1.7 * maxf(0, sin(t * 3.8 + ph))
		var dist: float = Vector2(pos.x - squad_x, pos.z - squad_z).length()
		# oso caído del cielo: se levanta mareado un momento (se le puede disparar y no muerde)
		if zb.has("dizzy"):
			zb["dizzy"] = float(zb["dizzy"]) - delta
			if float(zb["dizzy"]) > 0.0:
				_animate_bear(zb, delta, 0.1)
				continue
			zb.erase("dizzy")
		# se lanza contra el pelotón cuando lo tiene cerca
		if not zb["lunged"] and dist < 6.5 and not zb["big"]:
			zb["lunged"] = true
			zb["lunge"] = 0.6
			sfx.play("growl2", -6.0, visual_rng.randf_range(0.9, 1.3), 0.15)
		var lunge: float = max(float(zb["lunge"]) - delta, 0.0)
		zb["lunge"] = lunge
		var sp: float = float(zb["speed"]) * lurch * (2.4 if lunge > 0.0 else 1.0)
		var wet: float = float(zb.get("wet", 0.0))
		if wet > 0.0:
			# empapado por la pistola de agua: más lento y goteando
			zb["wet"] = wet - delta
			sp *= WET_SLOW
			if randf() < delta * 7.0:
				var wr: float = float(zb["r"])
				fx.emit_dir(pos + Vector3(randf_range(-wr, wr) * 0.6, randf_range(0.4, 1.4) * wr, 0.2), Fx.K_SPARK,
					[Color(0.55, 0.82, 1.3), Color(0.9, 1.05, 1.35)], 1, Vector3(0, -1.0, 0), 0.4, 0.5, -12.0, 1.1, 0.2)
		if float(zb.get("roar", 0.0)) > 0.3:
			sp = 0.0   # se planta a rugir
		if zb.has("toy_windup"):
			sp = 0.0
			lurch = 0.0
		var reach: float = r + float(zb["r"])
		var node: Node3D = zb["node"]
		if zb["big"] and not zb.get("roared", false) and dist < reach + 7.0:
			_roar(zb)
		if not zb["big"] and squad_z - pos.z < 18.0 and int(zb["group"]) >= 0 and String(groups[int(zb["group"])]["look"]) == "oso":
			bear_near = true
		var swiping: bool = zb["big"] and not zb.get("brute", false) and _step_swipe(zb, delta, dist - (reach + 0.3))
		if swiping:
			# zarpazo (ronda 15): el oso se planta y el pelotón sigue parado aunque se aparte
			squad_engaged = true
			zb["eat"] = 1.0
		elif zb["big"] and dist < reach + 0.3:
			# choque: el oso se planta, el pelotón se detiene y pelean hasta que uno caiga
			squad_engaged = true
			pos.x = lerp(pos.x, squad_x, delta * 1.5)
			zb["eat"] = 1.0
			boss_eat_timer -= delta
			if boss_eat_timer <= 0.0:
				boss_eat_timer = 0.3
				var before: int = count
				count = max(count - maxi(int(zb.get("bite_min", 2)), int(ceil(count * float(zb.get("bite_k", 0.03)) * float(DIFF[_dl()]["eat"]) * _bite_k()))), 0)
				_soldier_deaths(min(before - count, 3))
				shake = max(shake, 0.2)
				sfx.play("fump", -3.0, 0.7)
				_vibrate(20)
		else:
			zb["eat"] = 0.0
			pos.z += sp * delta
			var dx: float = squad_x - pos.x
			if toy == "radiocontrol" and lurch > 2.0:
				dx = 0.0  # al acelerar, las ruedas quedan rectas hasta la siguiente frenada
			elif toy == "reno" and lunge > 0.0:
				dx *= 0.30
			elif toy == "unicornio":
				dx += sin(2.1 * t + ph) * 1.4
			pos.x += clamp(dx, -1.0, 1.0) * (1.4 if zb["rabid"] else 0.8) * delta * lurch
			if not nades.is_empty() and not zb["big"]:
				pos.x += _dodge(pos, zb["rabid"]) * delta
			if zb.get("inferno_front", false) and not zb.has("toy_windup"):
				# Al alcanzar el frente, los peluches persiguen a la tropa en vez de
				# desaparecer detrás de ella. No se puede atravesar el grupo por un borde.
				pos.z = move_toward(start_pos.z, squad_z - 0.65, sp * delta)
				pos.x = move_toward(pos.x, squad_x, 1.8 * delta)
		pos.x = clamp(pos.x, -TRACK_HALF, TRACK_HALF)
		zb["pos"] = pos
		node.position = pos
		if toy in ["platillos", "hojalata"] and ahead < 13.0 and ahead > 4.0:
			var group: int = zb["group"]
			if group >= 0 and not groups[group].has("discharged"):
				groups[group]["discharged"] = true
				zb["toy_windup"] = 0.0
				zb["toy_payload"] = toy
		var travel := Vector2(pos.x - start_pos.x, pos.z - start_pos.z)
		if travel.length_squared() > 0.000001:
			var heading := clampf(atan2(travel.x, maxf(travel.y, 0.001)), -0.75, 0.75)
			node.rotation.y = lerp_angle(node.rotation.y, heading, 1.0 - exp(-delta * 6.0))
		if swiping:
			node.position.z += _swipe_dz(zb)
		_animate_bear(zb, delta, lurch)
		if zb.has("toy_windup"):
			_step_horde_gesture(zb, delta)
		var step_angle := float(zb["walk"])
		if zb["parts"].has("sprite"):
			var parts: Dictionary = zb["parts"]
			var frames := int(sprite_sets[parts["set"]][parts["anim"]]["frames"])
			step_angle = TAU * fmod(float(parts["frame_t"]) / frames, 1.0)
		match toy:
			"resorte":
				node.position.y += 1.8 * maxf(0.0, sin(step_angle))
			"caballito":
				node.rotation.x = 0.14 * sin(step_angle)
			"unicornio":
				node.position.y += 0.48 * maxf(0, sin(step_angle))
			"patito":
				node.rotation.z = 0.10 * sin(step_angle)
			"marioneta":
				node.rotation.z = sin(t * 5.3 + ph) * 0.14
			"dino_felpa":
				if lunge > 0:
					node.position.y += 0.45 * sin(lunge * PI / 0.6)
			"jengibre":
				if float(zb["hp"]) < float(zb["max"]) * 0.5:
					node.rotation.z = 0.22 * sin(t * 7.0 + ph)
		if zb["parts"].has("shadow"):
			var shadow: Node3D = zb["parts"]["shadow"]
			shadow.global_position = level_root.to_global(pos + Vector3.UP * 0.025)
		if zb["big"]:
			if pos.z > squad_z + 5.0:
				# el pelotón lo dejó atrás por un lado: se queda perdido y desaparece
				zb["dead"] = true
				node.queue_free()
				continue
			big_active = zb
			continue
		# peluche pegado al frente del pelotón: se paran a pelear
		if pos.z < squad_z and dist < reach + 1.6:
			horde_contact = true
		if zb.get("inferno_front", false) and absf(pos.z - squad_z) < reach + 1.6:
			horde_contact = true
			# En estas filas el contacto se mide después de la persecución.
			dist = Vector2(pos.x - squad_x, pos.z - squad_z).length()
		if dist < reach:
			# un peluche que llega entero se come más soldados: según la vida que le queda
			var bite: int = zb["bite"]
			bite = maxi(bite, int(ceil(float(zb["hp"]) * float(DIFF[_dl()]["eat"]) * _bite_k() / 2.5)))
			bite = mini(bite, maxi(int(ceil(count * 0.35)), int(zb["bite"])))
			var before2: int = count
			count = max(count - bite, 0)
			_soldier_deaths(min(before2 - count, 3))
			_kill_zombie(zb, false)
			shake = max(shake, 0.18)
			_vibrate(25)
		elif pos.z > squad_z + 6.0:
			zb["dead"] = true
			node.queue_free()
			_group_dec(int(zb["group"]))
	# los osos que se acercan gruñen de vez en cuando (el grande, más grave y más fuerte)
	growl_t -= delta
	if growl_t <= 0.0 and (bear_near or not big_active.is_empty()):
		growl_t = rng.randf_range(0.6, 1.6)
		var big_g: bool = not big_active.is_empty() and (not bear_near or rng.randf() < 0.4)
		sfx.play(["gr1", "gr2", "gr3"][visual_rng.randi() % 3], -2.0 if big_g else -8.0, visual_rng.randf_range(0.62, 0.75) if big_g else visual_rng.randf_range(0.9, 1.25), 0.25)
	if not big_active.is_empty() and state == State.RUN:
		hud.set_boss(String(big_active["name"]), float(big_active["hp"]) / float(big_active["max"]), int(ceil(float(big_active["hp"]))), _head_screen(big_active, 3.6 if big_active["parts"].has("toon") else 2.6))
	elif state == State.RUN:
		hud.hide_boss()
	var tension: float = clamp(1.0 - (nearest - 4.0) / 24.0, 0.0, 1.0) if nearest < 900.0 else 0.0
	if state == State.BOSS:
		tension = 1.0
	_tension_now = tension
	sfx.set_tension(tension)


func _step_horde_gesture(zb: Dictionary, delta: float) -> void:
	var elapsed := float(zb["toy_windup"]) + delta
	zb["toy_windup"] = elapsed
	var preload_pose := sin(PI * clampf(elapsed / 0.38, 0.0, 1.0))
	var snap := sin(PI * clampf((elapsed - 0.32) / 0.28, 0.0, 1.0))
	var parts: Dictionary = zb["parts"]
	var node: Node3D = zb["node"]
	var origin := node.to_global(Vector3(0, 0.65, 0.18))
	if parts.has("sprite"):
		var sprite: Sprite3D = parts["sprite"]
		sprite.scale *= Vector3(1.0 + preload_pose * 0.065, 1.0 - preload_pose * 0.11 + snap * 0.09, 1.0)
		var height := float(_set_def(parts["set"])["height"])
		origin = node.to_global(Vector3(0, height * 0.49 * sprite.scale.y, height * 0.10))
	if elapsed >= 0.38 and zb.has("toy_payload"):
		var payload: String = zb["toy_payload"]
		zb.erase("toy_payload")
		if payload in ["platillos", "hojalata"]:
			sfx.play("toy_" + payload, 1.0, 0.95)
		if payload == "platillos":
			_spawn_wave(zb["pos"], 0.5, false, 0.34)
			waves.back()["limit"] = 6.0
		elif payload == "hojalata":
			Fx.sparks(level_root, origin, Color.CYAN, 16)
			if _calm_now(true):
				_throw_payload("chispa", level_root.to_local(origin))
		else:
			_throw_payload(payload, level_root.to_local(origin))
	if elapsed >= 0.6:
		zb.erase("toy_windup")


func _step_boss(delta: float) -> void:
	if titan != null:
		titan.step(delta)
		return
	if boss.is_empty() or boss["dead"]:
		return
	_step_bench(delta)
	if not boss["active"]:
		if String(boss.get("tstate", "")) == "enter":
			_step_boss_enter(delta)
		else:
			_animate_bear(boss, delta, 0.1)
		return
	var look: String = boss.get("look", "oso")
	var head_h: float = float(boss.get("head_h", 2.9 if boss["parts"].has("toon") else 4.6))
	_step_rage(delta)
	if boss.has("melt"):
		_step_snow_melt(delta)
		hud.set_boss(String(boss.name), float(boss.hp) / float(boss.max), ceili(boss.hp), _head_screen(boss, head_h))
		return
	# relevo: a punto de caer, si hay un compañero descansado entra él (con furia, ya no)
	if boss.has("ball_time"):
		_step_bear_delivery(delta)
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if boss.has("release_kind"):
		_step_ranged_gesture(delta)
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if not _rage_on and float(boss["hp"]) < float(boss["max"]) * 0.2 and int(boss.get("tags", 0)) < _max_tags() and not _partner_ready().is_empty():
		_tag_out()
		return
	if _step_bunny_leap(delta):
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if _step_charge(delta):
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if _step_laser(delta):
		_animate_bear(boss, delta, 0.0)
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if _step_eye_windup(delta):
		_animate_bear(boss, delta, 0.0)
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if _step_key_stun(delta) or _step_clap(delta):
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	if _step_gaze(delta):
		hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))
		return
	var pos: Vector3 = boss["pos"]
	var dist: float = squad_z - pos.z
	var reach: float = float(boss["r"]) + squad_radius() * 0.8
	var node: Node3D = boss["node"]
	var move: float = 0.0
	# ruge al bajar al 66 % y al 33 % de vida: onda expansiva como la del oso grande
	var frac: float = float(boss["hp"]) / max(float(boss["max"]), 1.0)
	var roars: int = int(boss.get("roars", 0))
	if look == "oso" and ((roars == 0 and frac < 0.66) or (roars == 1 and frac < 0.33)):
		boss["roars"] = roars + 1
		_roar(boss)
	if float(boss.get("roar", 0.0)) > 0.3:
		pass
	elif _step_swipe(boss, delta, dist - reach):
		# zarpazo (ronda 15): se planta mientras carga y barre; los mordiscos esperan
		boss["eat"] = 1.0
		node.position = pos + Vector3(0, 0, _swipe_dz(boss))
	elif dist > reach:
		var lurch: float = 0.3 + 1.4 * pow(abs(sin(t * 1.8)), 4.0)
		# El patito anadea con un avance regular, no a tirones de oso.
		if look == "patito":
			lurch = 0.825 + 0.12 * sin(t * 2.4)
		pos.z += float(boss["speed"]) * lurch * delta * (1.0 + 3.0 * boss_rage)
		pos.x = lerp(pos.x, squad_x, delta * 0.4)
		boss["pos"] = pos
		node.position = pos
		boss["eat"] = 0.0
		move = lurch
	else:
		boss["eat"] = 1.0
		boss_eat_timer -= delta
		if boss_eat_timer <= 0.0:
			boss_eat_timer = 0.35 / (1.0 + boss_rage)
			var before: int = count
			var tuning: Dictionary = DIFF[_dl()]
			var bite_ratio := float(tuning.get("boss_bite", 0.020))
			var bite: int = maxi(2, int(ceil(count * bite_ratio * float(tuning["eat"]) * _bite_k())))
			# con furia, cada mordisco se lleva una parte fija del pelotón con el que empezó
			if boss_rage > 0.0:
				bite = maxi(bite, int(ceil(float(_rage_count0) * 0.035 * boss_rage)))
			count = max(count - bite, 0)
			_soldier_deaths(min(before - count, 3))
			Fx.confetti(level_root, pos + Vector3(0, 1.0, 1.5), Color("#3FBF3F"), 8)
			shake = max(shake, 0.3)
			sfx.play("fump", -2.0, 0.6)
			_vibrate(30)
	boss["throw_cd"] = float(boss.get("throw_cd", 1.4)) - delta
	if float(boss["throw_cd"]) <= 0.0:
		var cd: float = float(DIFF[_dl()]["ball_cd"])
		match look:
			"muneco_nieve":
				boss["throw_cd"] = cd * 1.4
				if boss.get("melt_next", false):
					_start_snow_melt()
				else:
					_prepare_boss_toss(look)
				boss["melt_next"] = not boss.get("melt_next", false)
			"patito", "pasta", "vater":
				boss["throw_cd"] = cd * rng.randf_range(0.95, 1.15)
				if look == "vater":
					_spawn_wave(pos, 1.0, false, 0.6)
					sfx.play("agua", -2.0)
				elif look == "pasta":
					_charge_start(false)
				else:
					_prepare_ranged_gesture("burbuja")
			"muneca":
				boss["throw_cd"] = cd * 2.2 * rng.randf_range(0.85, 1.15)
				_doll_scream()
			"cascanueces", "payaso", "robot", "ventrilocuo", "mono_platillos", "pato", "cascanueces_engranajes":
				boss["throw_cd"] = cd * 2.0 * rng.randf_range(0.85, 1.15)
				_new_boss_attack(look)
			"conejo":
				boss["throw_cd"] = cd * 2.0 * rng.randf_range(0.85, 1.15)
				# ronda 15 (Pablo): rayos láser por los ojos, por turnos con el salto
				if bool(boss.get("lz_next", true)):
					_laser_start()
				else:
					_bunny_leap_start()
				boss["lz_next"] = not bool(boss.get("lz_next", true))
			"oso":
				boss["throw_cd"] = cd * rng.randf_range(0.8, 1.2)
				# ronda 16 (Pablo): de cada tres lanzamientos, uno es el ojo de botón arrancado
				var tn: int = int(boss.get("throw_n", 0)) + 1
				boss["throw_n"] = tn
				if tn % 3 == 0 and float(boss.get("ey_t", -1.0)) < 0.0:
					_eye_start(boss)
				else:
					_start_bear_delivery()
			_:
				boss["throw_cd"] = cd * rng.randf_range(0.8, 1.2)
				_prepare_boss_toss(look)
	_animate_bear(boss, delta, move)
	hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]), int(ceil(float(boss["hp"]))), _head_screen(boss, head_h))


## El jefe arranca bolas de plaga y las lanza rodando por un carril: se ven venir y
## hay que apartar el pelotón; mueren los soldados que pilla según su carril.
## kind: "balon" (oso), "nuez" (cascanueces, rueda sin botar) o "tuerca" (robot: una de las
## cinco de la ráfaga en abanico, k = 0..4; vuelan bajas girando y cada una quita poco)
func _start_bear_delivery() -> void:
	var ball := MeshInstance3D.new()
	ball.mesh = MeshKit.beach_ball()
	var body: Node3D = boss["node"]
	body.add_child(ball)
	ball.global_basis = Basis.IDENTITY.scaled(Vector3.ONE * 1.15)
	var hand := _eye_hand(boss)
	ball.global_position = Vector3(hand.x - 3.2, 1.15, hand.z)
	boss["ball_start"] = ball.global_position
	boss["held_ball"] = ball
	boss["ball_time"] = 0.0
	boss["eat"] = 0.0


func _step_bear_delivery(delta: float) -> void:
	var elapsed := float(boss["ball_time"]) + delta
	boss["ball_time"] = elapsed
	_animate_bear(boss, delta, 0.0)
	if boss.has("held_ball"):
		var ball: MeshInstance3D = boss["held_ball"]
		var palm := _eye_hand(boss) + (boss.node as Node3D).global_basis.orthonormalized()*Vector3(-0.3, 0.0, 0.55)
		var start: Vector3 = boss["ball_start"]
		var roll := smoothstep(0.0, 0.42, elapsed)
		ball.global_position = start.lerp(Vector3(palm.x, 1.15, palm.z), roll).lerp(palm, smoothstep(0.42, 0.66, elapsed))
		if elapsed < 0.42:
			ball.rotate_z(-delta * 5.0)
		if elapsed >= 1.04:
			ball.reparent(level_root, true)
			boss.erase("held_ball")
			_boss_throw("balon", 0, ball)
	if elapsed >= 1.42:
		boss.erase("ball_time")
		boss.erase("ball_start")


func _boss_throw(kind: String, k: int = 0, held: MeshInstance3D = null) -> void:
	if pball_mesh == null:
		pball_mesh = MeshKit.beach_ball()
	var lane: float = clamp(squad_x + rng.randf_range(-1.8, 1.8), -TRACK_HALF + 1.1, TRACK_HALF - 1.1)
	var rad: float = 1.15
	var spd: float = float(DIFF[_dl()]["ball_speed"]) * 0.65
	var mesh: Mesh = pball_mesh
	var hit_k: float = 1.0
	if kind == "burbuja":
		mesh = Scenery.cached("burbuja_jefe", func() -> Mesh:
			var bubble := SphereMesh.new()
			bubble.radius = 1.0
			bubble.height = 2.0
			var film := StandardMaterial3D.new()
			film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			film.albedo_color = Color(0.35, 0.89, 1.0, 0.65)
			film.roughness = 0.12
			film.rim_enabled = true
			bubble.material = film
			return bubble)
	elif kind == "nuez":
		mesh = _nut_mesh()
		rad = 1.25
		spd *= 0.9
	elif kind == "tuerca":
		mesh = _bolt_mesh()
		rad = 0.85
		spd *= 1.35
		hit_k = 0.45
		lane = clamp(squad_x + (float(k) - 2.0) * 1.35, -TRACK_HALF + 0.6, TRACK_HALF - 0.6)
	elif kind == "disco":
		# platillo del mono: vuela plano girando y rebota entre los bordes del camino
		mesh = _cymbal_mesh()
		rad = 0.95
		spd *= 0.8
		hit_k = 0.5
	elif kind == "engranaje":
		# rueda dentada del cascanueces de cuerda: rueda de canto echando chispas
		mesh = _gear_mesh()
		rad = 1.05
		spd *= 0.95
		hit_k = 0.6
		lane = clamp(squad_x + (-1.0 if k == 0 else 1.0) * rng.randf_range(0.9, 2.0), -TRACK_HALF + 1.0, TRACK_HALF - 1.0)
	elif kind == "patito":
		# patito de goma zombi de la fila del pato
		mesh = _rubber_duck_mesh()
		rad = 0.8
		spd *= 0.75
		hit_k = 0.4
	var node := held
	if node == null:
		node = MeshInstance3D.new()
		node.mesh = mesh
		node.scale = Vector3.ONE * rad
		node.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0) if kind == "balon" else Vector3.ZERO
		level_root.add_child(node)
	var p := level_root.to_local(_ranged_origin(kind, k)) if held == null else held.position
	node.position = p
	_pball_id += 1
	pballs.append({"node": node, "pos": p, "x": lane, "r": rad, "speed": spd, "done": false, "id": _pball_id,
		"kind": kind, "hit_k": hit_k})
	if kind in ["balon", "nuez"]:
		pballs.back()["vy"] = 2.8 if kind == "balon" else 0.0
	elif kind == "burbuja":
		pballs.back()["age"] = 0.0
		node.scale = Vector3.ONE * 0.15
	if kind == "disco":
		pballs.back()["vx"] = (1.0 if k % 2 == 0 else -1.0) * rng.randf_range(3.6, 5.0)
		boss["lunge"] = 0.4
		sfx.play("mono_disco", -2.0, visual_rng.randf_range(0.95, 1.08), 0.1)
		return
	if kind == "engranaje":
		boss["lunge"] = 0.4
		boss["squash"] = 0.6
		sfx.play("engr_ruedas", -2.0, visual_rng.randf_range(0.95, 1.05), 0.2)
		return
	if kind == "patito":
		pballs.back()["quiet"] = k > 0
		return
	if kind != "balon":
		boss["lunge"] = 0.4
		boss["squash"] = 0.6
		sfx.play("agua" if kind == "burbuja" else ("zarpazo" if kind == "tuerca" else "growl2"), -3.0, 1.3 if kind == "tuerca" else 0.7, 0.2)
		return
	boss["lunge"] = 0.4
	boss["squash"] = 0.6
	sfx.play("growl2", -1.0, 0.55, 0.2)
	Fx.sparks(level_root, p + Vector3(0, 0.5, 0), Color("#B6FF3B"), 18)


func _step_pballs(delta: float) -> void:
	var i: int = pballs.size() - 1
	while i >= 0:
		var b: Dictionary = pballs[i]
		if b.has("landing"):
			if _step_boss_toss(b, delta):
				pballs.remove_at(i)
			i -= 1
			continue
		var p: Vector3 = b["pos"]
		p.z += float(b["speed"]) * delta
		if b.has("vx"):
			p.x += float(b["vx"]) * delta
			var lim: float = TRACK_HALF - float(b["r"]) * 0.6
			if absf(p.x) > lim:
				p.x = signf(p.x) * lim
				b["vx"] = -float(b["vx"])
				sfx.play("pickup", -8.0, 0.6, 0.05)
				Fx.sparks(level_root, p, Color("#FFD23F"), 8)
		else:
			p.x = lerp(p.x, float(b["x"]), min(delta * 4.0, 1.0))
		b["pos"] = p
		var node: MeshInstance3D = b["node"]
		# balón de playa: va botando mientras rueda; la nuez rueda pegada al suelo; las tuercas
		# vuelan bajando hasta la altura del pelotón y giran como hélices
		var kind: String = b.get("kind", "balon")
		var bounce: float = absf(sin(p.z * 0.55 + float(b["id"]))) * 1.1 if kind in ["balon", "burbuja"] else 0.0
		if b.has("vy"):
			var vy := float(b["vy"])
			p.y += vy * delta - 9.0 * delta * delta
			vy -= 18.0 * delta
			if p.y <= float(b["r"]):
				p.y = float(b["r"])
				vy = -vy * 0.48 if kind == "balon" and vy < -1.5 else 0.0
			b["vy"] = vy
			b["pos"] = p
			bounce = p.y - float(b["r"])
			node.position = p
			node.rotate_x(float(b["speed"]) * delta / float(b["r"]))
		elif kind == "tuerca":
			p.y = move_toward(p.y, 0.9, delta * 2.5)
			b["pos"] = p
			node.position = p
			node.rotate_y(delta * 18.0)
		elif kind == "disco":
			p.y = move_toward(p.y, 1.0, delta * 1.5)
			b["pos"] = p
			node.position = p
			node.rotate_y(delta * 22.0)
		elif kind == "patito":
			node.position = p + Vector3(0, absf(sin(p.z * 0.9 + float(b["id"]))) * 0.5, 0)
			if b.has("beak"):
				b.flight += delta
				var flight := smoothstep(0,.31,float(b.flight))
				node.position = (b.beak as Vector3).lerp(node.position,flight) + Vector3.UP*sin(flight*PI)*.5
				node.scale = Vector3.ONE*float(b.r)*lerpf(.26,1.0,flight)
			node.rotation = Vector3(0, PI, sin(t * 9.0 + float(b["id"])) * 0.25)
		elif kind == "engranaje":
			p.y = move_toward(p.y, float(b["r"]), delta * 6.0)
			b["pos"] = p
			node.position = p
			node.rotate_x(float(b["speed"]) * delta / float(b["r"]))
			if rng.randf() < 0.35:
				Fx.sparks(level_root, p + Vector3(0, -float(b["r"]) * 0.9, 0), Color("#FFB03A"), 3)
		else:
			if kind == "burbuja":
				b["age"] = float(b["age"]) + delta
				node.scale = Vector3.ONE * lerpf(0.15, float(b["r"]), smoothstep(0.0, 0.24, float(b["age"])))
				p.y = move_toward(p.y, float(b["r"]), delta * 1.2)
				b["pos"] = p
				bounce *= smoothstep(0.0, 0.5, float(b["age"]))
			node.position = p + Vector3(0, bounce, 0)
			node.rotate_x(float(b["speed"]) * delta / float(b["r"]))
		if kind not in ["tuerca", "burbuja", "disco", "patito", "engranaje"] and bounce < 0.12 and rng.randf() < 0.5:
			fx.emit(p + Vector3(0, -0.9, 0), Fx.K_PUFF, [Color("#E9E2D2"), Color("#CFC6B4")], 2, 0.4, 1.4, 0.4, 0.0, 0.3, 0.5, 2.0)
		if not b["done"] and p.z >= squad_z:
			b["done"] = true
			_pball_hit(b)
		if p.z > squad_z + 9.0:
			node.queue_free()
			pballs.remove_at(i)
		i -= 1


func _pball_hit(b: Dictionary) -> void:
	var n: int = mini(count, offs.size())
	if n <= 0:
		return
	var bx: float = float(b["pos"].x)
	var reach: float = float(b["r"]) + 0.25
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		if absf(squad_x + o.x - bx) < reach:
			inside += 1
	var sp: Vector2 = _screen(Vector3(bx, 1.2, squad_z))
	if inside == 0:
		if sp.x >= 0.0 and not bool(b.get("quiet", false)):
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		sfx.play("pickup", -10.0, 1.6, 0.1)
		return
	var lost: int = int(ceil(float(count) * float(inside) / float(n) * float(DIFF[_dl()]["ball_hit"]) * float(b.get("hit_k", 1.0))))
	count = max(count - lost, 0)
	_soldier_deaths(mini(lost, 8))
	var hp3 := Vector3(bx, 0.6, squad_z)
	Fx.sparks(level_root, hp3, Color("#FFE23B"), 40)
	Fx.smoke(level_root, hp3, 10)
	Fx.confetti(level_root, hp3, Color("#E53935"), 24)
	sfx.play("boom", -2.0, 0.7)
	sfx.play("thud", 2.0, 0.8)
	var spl: Vector2 = _screen(Vector3(bx, 1.5, squad_z))
	if spl.x >= 0.0:
		hud.float_text("-%d" % lost, spl + Vector2(0, -60), Hud.C_LOSS, 96)
	shake = max(shake, 0.4)
	_vibrate(70)
	if lost * 6 >= count + lost:
		sfx.voice("dolor")
	else:
		sfx.voice("oh")


## Los enemigos grandes aguantan al menos unos segundos de fuego del pelotón tal como
## llega: con un ejército enorme la pelea sigue siendo un momento, no un parpadeo.
## Horda que despierta: si el pelotón real dispara más que el esperado al generar el nivel,
## sus peluches aguantan en proporción (un buen jugador ya no barre sin despeinarse)
func _scale_to_squad(zb: Dictionary, grp: Dictionary) -> void:
	if not grp.has("k"):
		var plan: float = float(grp.get("plan", 0.0))
		grp["k"] = clamp(dps() / plan, 1.0, 6.0) if plan > 0.0 else 1.0
	var k: float = grp["k"]
	if k > 1.0:
		zb["hp"] = float(zb["hp"]) * k
		zb["max"] = float(zb["max"]) * k


func _toughen(e: Dictionary, seconds: float) -> void:
	var floor_hp: float = dps() * seconds
	if float(e["hp"]) < floor_hp:
		e["hp"] = floor_hp
		e["max"] = floor_hp


func _targets() -> Array:
	var f: int = -weekly.ticks-2 if weekly.active else Engine.get_process_frames()
	if f == _tg_frame:
		return _tg_cache
	_tg_frame = f
	var out: Array = []
	_tg_cache = out
	for zb in zombies:
		if zb["active"] and not zb["dead"]:
			out.append(zb)
	for b in barrels:
		if not b["dead"] and squad_z - float(b["pos"].z) < RANGE and squad_z - float(b["pos"].z) > -1.0:
			out.append(b)
	# el jefe solo recibe disparos cuando empieza su pelea: antes, en los primeros niveles,
	# moría a tiros mientras el pelotón llegaba y la pelea no se llegaba a ver
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		out.append(boss)
	for g in giants:
		if int(g["state"]) == 1:
			out.append(g)
	for b in balloons:
		if int(b["state"]) == 0:
			out.append(b)
	for ro in rollers:
		if not ro["dead"]:
			out.append(ro)
	for cb in cbombs:
		if not cb["dead"]:
			out.append(cb)
	return out


## ¿Hay algo a tiro por delante (en cualquier carril)? Solo entonces se dispara.
func _enemy_ahead() -> bool:
	for tg in _targets():
		if tg["dead"]:
			continue
		var dd: float = squad_z - float(tg["pos"].z)
		if dd > -1.0 and dd < shot_range():
			return true
	# también se dispara a las puertas de suma o resta que hay por delante
	return not _shootable_gates().is_empty()


func dps() -> float:
	var troops: float = float(count) + float(ranks[0]) * (float(RANKS[0]["fire"]) - 1.0) + float(ranks[1]) * (float(RANKS[1]["fire"]) - 1.0)
	return troops * 1.25 * (1.0 + 0.15 * int(upgrades["taller"])) * (1.0 + gun_bonus) * (1.5 if super_timer > 0.0 else 1.0) \
		* (1.0 + train_k("tiro")) * (1.0 + train_k("marcha"))


## Bonificación del entrenamiento del cuartel (0..0,20)
func train_k(key: String) -> float:
	return Entrenamiento.level_bonus(int(train_lv.get(key, 0)))


## Alcance de tiro (limpiar el cuartel: armas relucientes)
func shot_range() -> float:
	return RANGE * (1.0 + train_k("limpiar"))


func _step_fire(delta: float) -> void:
	if count <= 0:
		return
	# disparo solo hacia delante: cada soldado tira recto; apuntar es mover el pelotón
	if not _enemy_ahead():
		return
	var bps: float = min(float(count) * 2.0, 70.0) * (1.6 if super_timer > 0.0 else 1.0) * (1.0 + train_k("marcha"))
	var dmg: float = dps() / bps
	if corps == "legion":
		bps *= 1.12   # La Legión: más balas, cada una con el mismo daño
	var extra: float = float(ranks[0]) * (float(RANKS[0]["fire"]) - 1.0) + float(ranks[1]) * (float(RANKS[1]["fire"]) - 1.0)
	var rank_share: float = (extra + float(ranks[0]) + float(ranks[1])) / max(float(count) + extra, 1.0)
	fire_acc += delta * bps
	var n_vis: int = min(count, MAX_VISIBLE)
	var flashes: int = 0
	while fire_acc >= 1.0:
		fire_acc -= 1.0
		if b_pos.size() >= MAX_BULLETS:
			break
		var i: int = rng.randi() % max(n_vis, 1)
		var o: Vector3 = offs[i] if i < offs.size() else Vector3.ZERO
		var from := Vector3(squad_x, 0, squad_z) + o + Vector3(0.15, 0.62, -0.6)
		# los de rango disparan por varios: buena parte de las balas sale de ellos
		if not rank_pos.is_empty() and rng.randf() < rank_share:
			from = rank_pos[rng.randi() % rank_pos.size()] + Vector3(0.2, 0.85, -0.6)
		b_pos.append(from)
		_set_bullet_flight(from, Vector3(0, 0, -BULLET_SPEED), shot_range())
		b_dmg.append(dmg)
		b_col.append(Color(0, 0, 0, 0))
		b_sp.append(false)
		if flashes < 3:
			flashes += 1
			fx.emit(from, Fx.K_SPARK, [Color(3.0, 2.4, 0.8)], 1, 0.0, 0.5, 0.06, 0.0, 0.0, 2.2, 0.0)
		sfx.play("pew", -16.0, visual_rng.randf_range(0.9, 1.15), 0.06)
	# bazuca: corchos-cohete con estela que explotan en área
	if bazooka_lv > 0:
		rocket_acc += delta * bazooka_lv * clamp(0.6 + count * 0.01, 0.6, 2.2)
		while rocket_acc >= 1.0:
			rocket_acc -= 1.0
			# sale del tubo de uno de los soldados con bazuca
			var bl: Vector2i = _baz_layout(n_vis)
			var i2: int = (rng.randi() % bl.x) * bl.y + bl.y - 1 if bl.x > 0 else rng.randi() % max(n_vis, 1)
			var o2: Vector3 = offs[i2] if i2 < offs.size() else Vector3.ZERO
			var from2 := Vector3(squad_x, 0, squad_z) + o2 + (Vector3(0.33, 0.9, -0.65) if bl.x > 0 else Vector3(0, 0.6, -0.3))
			_fire_rocket(from2)


## Fracción del trayecto donde la bala toca por primera vez la silueta horizontal.
static func _bullet_contact(start: Vector3, finish: Vector3, center: Vector3, width: float, depth: float) -> float:
	if center.z + depth < minf(start.z, finish.z) or center.z - depth > maxf(start.z, finish.z):
		return -1.0
	var ray := finish - start
	var near := 0.0
	var far := 1.0
	for axis in [Vector3.AXIS_Z, Vector3.AXIS_X]:
		var half_size := depth if axis == Vector3.AXIS_Z else width
		var offset: float = center[axis] - start[axis]
		if is_zero_approx(ray[axis]):
			if absf(offset) > half_size:
				return -1.0
		else:
			var a: float = (offset - half_size) / ray[axis]
			var b: float = (offset + half_size) / ray[axis]
			near = maxf(near, minf(a, b))
			far = minf(far, maxf(a, b))
			if near > far:
				return -1.0
	return near


func _set_bullet_flight(origin: Vector3, velocity: Vector3, reach: float) -> void:
	var duration := reach / BULLET_SPEED + 0.25
	if titan != null and titan.fighting() and velocity.z < -0.01:
		var chest: Vector3 = titan._chest_pos()
		var travel := (origin.z - chest.z) / -velocity.z
		if travel > 0.0:
			velocity.y = (chest.y - origin.y) / travel
			duration = maxf(duration, travel + 0.25)
	b_vel.append(velocity)
	b_life.append(duration)


func _step_bullets(delta: float) -> void:
	var targets: Array = _targets()
	var sg: Array = _shootable_gates()
	var impacts: int = 0
	var i: int = b_pos.size() - 1
	while i >= 0:
		if b_life[i] <= 0.0:
			b_pos.remove_at(i)
			b_vel.remove_at(i)
			b_life.remove_at(i)
			b_dmg.remove_at(i)
			b_col.remove_at(i)
			b_sp.remove_at(i)
			i -= 1
			continue
		var prev: Vector3 = b_pos[i]
		var p: Vector3 = prev + b_vel[i] * minf(delta, b_life[i])
		b_pos[i] = p
		b_life[i] = float(b_life[i]) - delta
		var first_contact := 2.0
		var gate: Array = []
		var struck: Dictionary = {}
		for e in sg:
			var gx: float = (-1.0 if int(e[1]) == 0 else 1.0) * TRACK_HALF * 0.5
			var fraction := _bullet_contact(prev, p, Vector3(gx, 0, e[0]["z"]), 1.75, 0.0)
			if fraction >= 0.0 and fraction < first_contact:
				first_contact = fraction
				gate = e
		for tg in targets:
			if tg["dead"]:
				continue
			var tp: Vector3 = tg["pos"]
			var rr: float = float(tg["r"]) + 0.15
			# El radio sirve para apuntar en horizontal. Las hojas se dibujan en un
			# plano y el radio de combate de un jefe llega mucho más lejos que su cuerpo.
			var depth := rr
			if tg.get("titan", false) and titan != null:
				tp = titan._chest_pos()
				tp.x = tg["pos"].x
				depth = 0.0
			elif tg.has("parts"):
				tp = (tg["node"] as Node3D).global_position
				depth = 0.0 if tg["parts"].has("sprite") else rr * 0.25
			var fraction := _bullet_contact(prev, p, tp, rr, depth)
			if fraction >= 0.0 and fraction < first_contact:
				first_contact = fraction
				struck = tg
		var hit := first_contact <= 1.0
		if hit:
			var contact := prev.lerp(p, first_contact)
			# Dibuja la punta en el contacto durante este fotograma antes de retirarla.
			b_pos[i] = contact
			b_life[i] = 0.0
			if struck.is_empty():
				_shoot_gate(gate[0], int(gate[1]), float(b_dmg[i]), contact)
			else:
				if impacts < 4 and not struck.has("balloon"):
					impacts += 1
					fx.emit(contact, Fx.K_PUFF, [Color("#F2EEE8"), struck.get("color", Color.WHITE)], 2, 0.5, 2.0, 0.35, -3.0, 0.4, 0.6, 2.0)
					fx.emit(contact, Fx.K_SPARK, [Color(4.0, 3.2, 1.4), Color(3.5, 3.5, 4.0)], 2, 0.5, 3.0, 0.14, 0.0, 0.0, 2.0, 1.0)
				_sp_hit = bool(b_sp[i])
				_damage(struck, float(b_dmg[i]), contact)
				_sp_hit = false
				sfx.play("fump", -12.0, visual_rng.randf_range(0.9, 1.1), 0.05)
		i -= 1
	var mm: MultiMesh = bullets_mm.multimesh
	var n: int = min(b_pos.size(), MAX_BULLETS)
	mm.visible_instance_count = n
	# color de la trazadora según el arma: informa de la mejora sin mirar el texto
	var tc := Color(1.0, 0.55, 0.12)
	if super_timer > 0.0:
		tc = Color(1.0, 0.25, 0.75)
	elif gun_bonus > 0.0:
		tc = Color(0.2, 0.7, 1.0)
	var wid: float = 0.46 if super_timer > 0.0 else 0.34
	for k in n:
		var v: Vector3 = b_vel[k]
		var basis := Basis.looking_at(v.normalized(), Vector3.UP) if v.length() > 0.01 else Basis()
		# la estela va detrás de la bala: el centro del cuadrado se retrasa media longitud
		mm.set_instance_transform(k, Transform3D(basis.scaled(Vector3(wid, 1, 2.2)), b_pos[k] - v.normalized() * 1.1))
		var bc: Color = b_col[k] if k < b_col.size() else Color(0, 0, 0, 0)
		mm.set_instance_custom_data(k, tc if bc.a == 0.0 else bc)


## Desmonta un peluche: cabeza, brazos y piernas salen volando y se encogen.


func _kill_zombie(zb: Dictionary, by_bullet: bool) -> void:
	if zb["dead"]:
		return
	zb["dead"] = true
	var node: Node3D = zb["node"]
	var p: Vector3 = node.global_position + Vector3(0, 0.6 * node.scale.y, 0)
	var big: bool = zb["big"]
	Fx.confetti(level_root, p, zb["color"], 60 if big else (26 if by_bullet else 16), 1.6 if big else 1.0)
	if big:
		Fx.sparks(level_root, p, Color("#B6FF3B"), 50)
		sfx.play("boom", 0.0, 0.9)
		sfx.voice("yeah")
		shake = max(shake, 0.6)
		_vibrate(150)
		hud.hide_boss()
	_scatter_parts(zb, 1.4 if big else 1.0)
	Flames.burn(node.global_position, 0.3 * node.scale.x, 2.6 if big else 2.0)
	node.queue_free()
	_group_dec(int(zb["group"]))
	sfx.play("rip", -4.0, visual_rng.randf_range(0.85, 1.2), 0.05)
	if by_bullet:
		kills += 1
		combo = combo + 1 if combo_timer > 0.0 else 1
		combo_timer = 0.7
		sfx.play("pop", -3.0, 1.0 + min(combo, 12) * 0.0595)
		if combo >= 5 and combo % 5 == 0:
			hud.shout_text(tr("¡COMBO x%d!") % combo)
			if combo % 10 == 0:
				sfx.voice("hurra", -4.0)
			_vibrate(40)
	else:
		sfx.play("pop", -6.0, 0.7)


func _group_dec(gi: int) -> void:
	if gi < 0 or gi >= groups.size():
		return
	var g: Dictionary = groups[gi]
	g["alive"] = int(g["alive"]) - 1
	if int(g["alive"]) <= 0 and not g["cleared"]:
		g["cleared"] = true
		# limpiar la plaga devuelve el color: se apaga la luz enferma
		var disk: Variant = g["disk"]
		if disk is MeshInstance3D and is_instance_valid(disk):
			var m: StandardMaterial3D = disk.material_override
			var tw := create_tween()
			tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
			tw.tween_callback(disk.queue_free)
			Fx.sparks(level_root, disk.global_position + Vector3(0, 0.4, 0), Color("#FFE23B"), 30)


func _fall_effects(fighter: Dictionary, final_hit: bool) -> void:
	var model: Node3D = fighter.node
	var kind: String = fighter.look
	for key in ["held_prop","held_ball"]:
		if is_instance_valid(fighter.get(key)):
			fighter[key].queue_free()
			fighter.erase(key)
	var debris := BossMotion.debris(kind)
	var stage_root := level_root
	var size := model.scale.x
	var at := model.global_position
	var count_fx := 12 if _adaptive_scale < .75 else 26
	Fx.confetti(stage_root, at+Vector3.UP*size*.48, debris, count_fx, 1.25)
	BossMotion.knockout(fighter.parts,final_hit,func() -> void:
		if not is_instance_valid(stage_root) or stage_root != level_root:
			return
		var floor_hit := at + Vector3(0,.35,-size*.52)
		sfx.play("fump",1.0,.65)
		shake = maxf(shake,.34 if final_hit else .16)
		Fx.confetti(stage_root,floor_hit,debris,count_fx,1.1)
		if BossMotion.material_for(kind)==2:
			Fx.sparks(stage_root,floor_hit,Color("#FFB35B"),count_fx)
		else:
			Flames.smoke(floor_hit,count_fx/2,1.35,Color("#D4BBA2")))


func _kill_boss() -> void:
	if boss["dead"]:
		return
	_clear_snow_melt()
	if titan != null:
		titan.die()
		return
	if _bosses_left() > 1:
		_boss_ko()
		return
	boss["dead"] = true
	kills += 1
	hud.hide_boss()
	_boss_cry(boss)
	sfx.play("boom", 2.0)
	shake = 1.0
	_vibrate(300)
	Engine.time_scale = 0.3
	_fall_effects(boss, true)
	var tr := get_tree().create_timer(1.0, true, false, true)
	var defeated := boss
	tr.timeout.connect(func() -> void:
		if is_same(boss, defeated):
			Engine.time_scale = 1.0)
	for k in 5:
		var tf := get_tree().create_timer(0.3 + k * 0.25, true, false, true)
		tf.timeout.connect(func() -> void:
			if is_same(boss, defeated) and is_instance_valid(level_root):
				Fx.firework(level_root, Vector3(visual_rng.randf_range(-5, 5), visual_rng.randf_range(5, 9), squad_z - visual_rng.randf_range(10, 18)))
				sfx.play("pop", -4.0, visual_rng.randf_range(1.2, 1.6)))
	_end(true)


func _bot_ignores(key: String) -> bool:
	if not _bot_choice.has(key):
		_bot_choice[key] = _bot_roll(key) < bot_error
	return _bot_choice[key]


## Los fallos del bot salen de su propio dado, fijo para cada puerta u obstáculo: así dos
## versiones del juego se comparan con los mismos fallos (con el dado de la partida, cualquier
## cambio de ritmo cambiaba qué puertas fallaba y el resultado era casi lotería)
func _bot_roll(key: String) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d|%d|%d" % [key, level, _dl(), seed_offset])
	return r.randf()


## Pulsado un botón de esquiva: separar («abrir») o juntar el pelotón un par de segundos.
func maneuver(kind: String) -> void:
	if state != State.RUN and state != State.BOSS:
		return
	if flank != null and flank.busy():
		return   # en el ataque por el flanco solo se apunta
	if man_cd > 0.0 or count <= 0:
		return
	man_kind = kind
	man_t = 0.0
	man_cd = MAN_CD
	man_uses += 1
	sfx.play("silbido", -6.0, 1.5 if kind == "abrir" else 1.15, 0.05)
	sfx.play("pop", -4.0, 0.8 if kind == "abrir" else 1.2)
	var sp: Vector2 = _screen(Vector3(squad_x, 1.4, squad_z))
	if sp.x >= 0.0:
		hud.float_text("¡SEPARAOS!" if kind == "abrir" else "¡JUNTAOS!", sp + Vector2(0, -110), Hud.C_CYAN, Hud.F_H2, 60.0)
	_vibrate(25)


func _step_maneuver(delta: float) -> void:
	if man_kind != "":
		man_t += delta
		if man_t >= MAN_DUR:
			man_kind = ""
	man_cd = maxf(man_cd - delta, 0.0)
	hud.set_maneuver(1.0 - man_cd / MAN_CD, man_kind)


## Cuánto está hecha la maniobra (0 formación normal, 1 del todo abierta o junta)
func _man_k() -> float:
	if man_kind == "":
		return 0.0
	return smoothstep(0.0, MAN_IN, man_t) * (1.0 - smoothstep(MAN_DUR - MAN_OUT, MAN_DUR, man_t))


## Hueco del soldado en la formación con la maniobra aplicada (o relativo al centro del pelotón).
## Abiertos: se apartan del centro dejando un pasillo de 2·MAN_GAP; juntos: columna estrecha.
func _man_shape(o: Vector3, mk: float, kind: String = "") -> Vector3:
	if kind == "":
		kind = man_kind
	if mk <= 0.0 or kind == "":
		return o
	var r := o
	if kind == "abrir":
		var sg: float = 1.0 if o.x > 0.0 or (o.x == 0.0 and o.z > 0.0) else -1.0
		r.x = o.x * (1.0 + 0.6 * mk) + sg * MAN_GAP * mk
		r.z = o.z * (1.0 - 0.2 * mk)
	else:
		r.x = o.x * (1.0 - 0.6 * mk)
		r.z = o.z * (1.0 + 0.3 * mk)
	var lim: float = TRACK_HALF - 0.35
	r.x = clampf(squad_x + r.x, -lim, lim) - squad_x
	return r


## Esquivas: de los soldados que pilla un ataque, la parte que pillaría con la formación normal.
## Sin maniobra vale 1 (el daño de siempre); con ella baja (o sube) según quién queda dentro.
## test recibe la posición en el mundo de cada soldado.
func _dodge_ratio(test: Callable) -> float:
	if _man_k() <= 0.0 and man_kind == "":
		return 1.0
	var n: int = mini(count, offs.size())
	if n <= 0:
		return 1.0
	var fs: float = min(1.0, 3.4 / max(0.4 * sqrt(float(n)), 0.01))
	var now: int = 0
	var base: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		if test.call(Vector3(squad_x + o.x, 0.0, squad_z + o.z)):
			now += 1
		var f: Vector3 = formation(k) * fs
		if test.call(Vector3(squad_x + f.x, 0.0, squad_z + f.z)):
			base += 1
	if now == 0:
		return 0.0
	return clampf(float(now) / float(maxi(base, 1)), 0.0, 1.5)


func _soldier_deaths(n: int) -> void:
	var nv: int = offs.size()
	for k in n:
		if nv - 1 - k < 0:
			break
		var o: Vector3 = offs[nv - 1 - k]
		Fx.plastic_bits(level_root, Vector3(squad_x, 0.3, squad_z) + o, 5)
		_add_corpse(Vector3(squad_x, 0.0, squad_z) + o)
	sfx.play("clac", -6.0, visual_rng.randf_range(0.9, 1.2), 0.04)


## Soldados muertos aplastados que se quedan en el camino (ronda 10, petición de Pablo). Un
## anillo de CORPSE_MAX: los más viejos (ya muy atrás) se reutilizan. Dado global (randf):
## es solo dibujo y no debe mover el azar de la partida.
const CORPSE_MAX := 120
var corpse_mm: MultiMeshInstance3D
var _corpse_i: int = 0
var _corpse_key: String = ""


func _corpse_reset() -> void:
	if corpse_mm == null:
		corpse_mm = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = CORPSE_MAX
		mm.visible_instance_count = 0
		corpse_mm.multimesh = mm
		corpse_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(corpse_mm)
	if _corpse_key != uniform:
		_corpse_key = uniform
		var hsv: Vector3 = _uniform_hsv(uniform)
		var g: Color = MeshKit.GREEN
		var c := Color.from_hsv(fposmod(g.h + hsv.x, 1.0), clampf(g.s * hsv.y, 0.0, 1.0), clampf(g.v * hsv.z, 0.0, 1.0))
		corpse_mm.multimesh.mesh = MeshKit.squashed_soldier(c.darkened(0.18))
	corpse_mm.multimesh.visible_instance_count = 0
	_corpse_i = 0


func _add_corpse(p: Vector3) -> void:
	if corpse_mm == null:
		return
	var mm: MultiMesh = corpse_mm.multimesh
	var b := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3.ONE * randf_range(1.0, 1.15))
	var x: float = clampf(p.x, -TRACK_HALF + 0.4, TRACK_HALF - 0.4)
	mm.set_instance_transform(_corpse_i, Transform3D(b, Vector3(x, 0.04, p.z)))
	_corpse_i = (_corpse_i + 1) % CORPSE_MAX
	mm.visible_instance_count = mini(mm.visible_instance_count + 1, CORPSE_MAX)


func _vibrate(ms: int, amplitude: float = -1.0) -> void:
	if vibration_on and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)


# ------------------------------------------------------------ dibujo

## Cuántos soldados llevan bazuca y cada cuántos del pelotón (x = cuántos, y = paso).
## Se reparten por todo el grupo para que se vean; con la hoja de vídeo no hay bazuca.
func _baz_layout(n: int) -> Vector2i:
	if soldier_rows < 4 or bazooka_lv <= 0 or n <= 0:
		return Vector2i(0, 1)
	var nb: int = clampi(2 + 3 * bazooka_lv, 1, maxi(1, n / 3))
	return Vector2i(nb, maxi(1, n / nb))


static func formation(i: int) -> Vector3:
	var r: float = 0.4 * sqrt(float(i) + 0.3)
	var a: float = float(i) * 2.39996
	return Vector3(cos(a) * r, 0, sin(a) * r * 0.85)


func _sync_soldiers(delta: float) -> void:
	# los soldados de rango van aparte, en primera fila
	var nr: int = int(ranks[0]) + int(ranks[1])
	var n: int = clampi(count - nr, 0, MAX_VISIBLE)
	while offs.size() < n:
		offs.append(Vector3(visual_rng.randf_range(-0.2, 0.2), 0, visual_rng.randf_range(-0.2, 0.2)))
		pops.append(0.0)
	while offs.size() > n:
		offs.pop_back()
		pops.pop_back()
	var mm: MultiMesh = soldiers_mm.multimesh
	mm.visible_instance_count = n
	if soldier_sprite:
		soldier_shadows.multimesh.visible_instance_count = n
	var moving: bool = state == State.RUN and march > 0.4
	var bl: Vector2i = _baz_layout(n)
	var k: float = min(delta * 7.0, 1.0)
	var fs: float = min(1.0, 3.4 / max(0.4 * sqrt(float(n)), 0.01))
	var mk: float = _man_k()
	if mk > 0.0:
		k = min(delta * 12.0, 1.0)
	for i in n:
		var target: Vector3 = _man_shape(formation(i) * fs, mk)
		var o: Vector3 = offs[i]
		o = o.lerp(target, k) if delta > 0.0 else target
		offs[i] = o
		var pp: float = min(float(pops[i]) + delta * 4.0, 1.0) if delta > 0.0 else 1.0
		pops[i] = pp
		var s: float = ease(pp, -2.4) * (1.0 + 0.25 * sin(pp * PI))
		var hop: float = abs(sin(t * 13.0 + i * 0.73)) * (0.09 if moving else 0.03)
		var yaw: float = sin(t * 3.0 + i) * 0.08 + (squad_x - target_x) * 0.04
		if flank != null and flank.cb > 0.0:
			yaw += flank.soldier_yaw()
		if soldier_sprite:
			var ss: float = max(s, 0.01)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * ss), Vector3(squad_x + o.x, hop * 0.5, squad_z + o.z)))
			var fr: float
			if soldier_rows > 1:
				# segunda fila: quieto disparando (cada uno a su ritmo); filas 3 y 4: con bazuca
				fr = fposmod(t * soldier_fps * (1.4 if moving else 1.0) + float(i) * 3.7, float(soldier_frames))
				if not moving:
					fr += float(soldier_frames)
				if bl.x > 0 and i % bl.y == bl.y - 1 and i / bl.y < bl.x:
					fr += 2.0 * float(soldier_frames)
				fr = floor(fr) + 0.5
			else:
				fr = fposmod(t * soldier_fps * (1.4 if moving else 0.35) + float(i) * 3.7, float(soldier_frames))
			mm.set_instance_custom_data(i, Color(fr / float(soldier_frames * soldier_rows), 0, 0, 0))
			soldier_shadows.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(ss, 1, ss)), Vector3(squad_x + o.x, 0.04, squad_z + o.z)))
		else:
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * max(s, 0.01) * SOLDIER_VIS)
			mm.set_instance_transform(i, Transform3D(basis, Vector3(squad_x + o.x, hop, squad_z + o.z)))
	# abanderado: el soldado de delante más centrado (así no lo tapa nadie); el mástil, en su
	# mano derecha. Si cambia de soldado, la bandera se desliza hasta él.
	if flag_bearer != null:
		flag_bearer.visible = n > 0
		if n > 0:
			var fb: int = 0
			var best: float = 1e9
			for i in n:
				var oi: Vector3 = offs[i]
				var sc_i: float = oi.z + absf(oi.x) * 0.9
				if sc_i < best:
					best = sc_i
					fb = i
			var fo: Vector3 = offs[fb]
			# si cambia el de delante, la bandera pasa al nuevo deslizándose (sin saltos)
			flag_o = flag_o.lerp(fo, minf(delta * 8.0, 1.0)) if delta > 0.0 and flag_o.distance_to(fo) < 2.5 else fo
			fo = flag_o
			var fhop: float = abs(sin(t * 13.0 + fb * 0.73)) * (0.09 if moving else 0.03) * 0.5
			var fsc: float = max(ease(float(pops[fb]), -2.4), 0.01) if soldier_sprite else 1.0
			flag_bearer.step(delta, Vector3(squad_x + fo.x + 0.15 * fsc, fhop, squad_z + fo.z + 0.05), fsc, moving, target_x - squad_x)
	_sync_ranks(nr, moving)
	var wp := Vector3(squad_x, 1.2, squad_z - squad_radius() - 0.3 - (1.2 if nr > 0 else 0.0))
	var sp: Vector2 = _screen(wp)
	if sp.x >= 0.0:
		_badge_pos = hud.set_count(str(count), sp, count > 0)


## Sargentos y capitanes delante del pelotón, en filas de seis, más grandes que la tropa
func _sync_ranks(nr: int, moving: bool) -> void:
	rank_pos.clear()
	if rank_mms.is_empty():
		return
	var front: float = squad_radius() * 0.8 + 0.55
	var slot: int = 0
	for ri in rank_mms.size():
		var rd: Dictionary = rank_mms[ri]
		var rmm: MultiMesh = rd["mm"]
		var nri: int = mini(int(ranks[ri]), MAX_RANK)
		rmm.visible_instance_count = nri
		var cols: int = rd["cols"]
		for k in nri:
			var row: int = slot / 6
			var in_row: int = mini(6, nr - row * 6)
			var px: float = squad_x + _man_shape(Vector3((float(slot % 6) - float(in_row - 1) * 0.5) * 0.85, 0, 0), _man_k()).x
			var pz: float = squad_z - front - float(row) * 0.95
			var hop: float = absf(sin(t * 11.0 + float(slot) * 1.3)) * (0.05 if moving else 0.0)
			rmm.set_instance_transform(k, Transform3D(Basis(), Vector3(px, hop, pz)))
			var fr: float = fposmod(t * float(rd["fps"]) * (1.3 if moving else 1.0) + float(slot) * 2.3, float(cols))
			if not moving and int(rd["rows"]) > 1:
				fr += float(cols)
			fr = floor(fr) + 0.5
			rmm.set_instance_custom_data(k, Color(fr / float(cols * int(rd["rows"])), 0, 0, 0))
			rank_pos.append(Vector3(px, 0, pz))
			slot += 1


## Punto del mundo en pantalla (o (-1, -1) si queda detrás de la cámara).
func _screen(wp: Vector3) -> Vector2:
	if not cam.is_inside_tree() or cam.is_position_behind(wp):
		return Vector2(-1, -1)
	return cam.unproject_position(wp)


func _animate_world(delta: float) -> void:
	for g in gates:
		if g["used"]:
			continue
		for vis in g["vis"]:
			var n3: Node3D = vis["node"]
			if not is_instance_valid(n3):
				continue
			n3.position.y = sin(t * 2.0 + n3.position.x) * 0.05
			var fl: float = max(float(vis["flash"]) - delta * 6.0, 0.0)
			var pu: float = max(float(vis["pulse"]) - delta * 5.0, 0.0)
			vis["flash"] = fl
			vis["pulse"] = pu
			var l: Label3D = vis["label"]
			l.scale = Vector3.ONE * (1.0 + pu * 0.3)
			var pm: StandardMaterial3D = vis["panel"]
			pm.albedo_color.a = float(vis["alpha"]) + fl * 0.25
			if vis.has("wpn"):
				var op: Dictionary = g["left"] if is_same(vis, g["vis"][0]) else g["right"]
				var open: bool = op.get("open", false)
				var wp: Node3D = vis["wpn"]
				wp.rotation.y = (t * 2.4) if open else sin(t * 1.4 + n3.position.x) * 0.45
				wp.position.y = 1.72 + sin(t * 2.6) * (0.1 if open else 0.05)
				wp.scale = Vector3.ONE * (1.0 + pu * 0.25 + fl * 0.06)
				if vis["spin"] != null:
					(vis["spin"] as Node3D).rotation.z += delta * (18.0 if open else 3.0)


## Posición en pantalla por encima de la cabeza de un enemigo grande (para su vida)
func _head_screen(e: Dictionary, h: float) -> Vector2:
	var node: Node3D = e["node"]
	var wp: Vector3 = node.global_position + Vector3(0, h * node.scale.y / 2.0 + 1.0, 0)
	if not cam.is_inside_tree() or cam.is_position_behind(wp):
		return Vector2(-1, -1)
	return cam.unproject_position(wp)


func _update_camera(delta: float) -> void:
	var spread: float = squad_radius() * 0.6
	# cámara alta y cercana (~45°), como los juegos del género: el pelotón se ve grande
	# el pelotón va abajo en la pantalla (cam_ahead adelanta cámara y mirada a la vez, sin
	# cambiar la inclinación): se ve más camino por delante
	var desired := Vector3(squad_x * 0.3, 9.0 + spread * 1.3, squad_z + 6.0 + spread - cam_ahead)
	var look := Vector3(squad_x * 0.4, 0.0, squad_z - 6.5 - cam_ahead)
	var fov: float = 52.0
	# 5 dic (Pablo): en la pelea del jefe se queda la misma cámara de la marcha (antes cambiaba de
	# ángulo y se alejaba de golpe y no le convencía). Solo si el jefe, al acercarse, se saldría
	# por arriba, la cámara retrocede poco a poco por su mismo eje, sin cambiar la inclinación.
	var tcam: Array = titan.camera([desired, look, fov]) if titan != null and (state == State.RUN or state == State.BOSS) else []
	if not tcam.is_empty():
		desired = tcam[0]
		look = tcam[1]
		fov = tcam[2]
		boss_dolly = 0.0
	elif state == State.END and result_won and is_instance_valid(boss.get("node")):
		pass # Mantener el encuadre durante la caída.
	elif state == State.BOSS and not boss.is_empty() and not boss["dead"]:
		var bn: Node3D = boss["node"]
		var framing_height: float = boss.get("framing_height", 1.3 if boss["parts"].has("toon") else 0.95)
		var top := Vector3(bn.position.x, bn.position.y + bn.scale.y * framing_height, bn.position.z)
		var f: Vector3 = (look - desired).normalized()
		var upc: Vector3 = f.cross(Vector3.UP).cross(f).normalized() * -1.0
		if upc.y < 0.0:
			upc = -upc
		var rel: Vector3 = top - desired
		var u: float = rel.dot(upc)
		var w: float = rel.dot(f)
		var tmax: float = tan(deg_to_rad(fov * 0.5) * 0.76)
		var back: float = clampf(u / tmax - w, 0.0, 22.0)
		boss_dolly = lerpf(boss_dolly, back, minf(delta * 1.2, 1.0))
	else:
		boss_dolly = lerpf(boss_dolly, 0.0, minf(delta * 1.2, 1.0))
	desired -= (look - desired).normalized() * boss_dolly
	if flank != null and flank.cb > 0.0:
		var fc: Array = flank.camera(desired, look, fov)
		desired = fc[0]
		look = fc[1]
		fov = fc[2]
	var k: float = min(delta * 5.0, 1.0)
	fov_kick = max(fov_kick - delta * 9.0, 0.0)
	cam.fov = lerp(cam.fov - fov_kick_prev, fov, k) + fov_kick
	fov_kick_prev = fov_kick
	var cp: Vector3 = cam.position.lerp(desired, k) if delta < 0.9 else desired
	cam.position = cp
	shake = max(shake - delta * 2.2, 0.0)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * 0.6
	cam.look_at_from_position(cp + sh, look + sh * 0.5, Vector3.UP)


func _build_bear(variant: int) -> Dictionary:
	if bear_parts_cache.is_empty():
		bear_parts_cache = [MeshKit.bear_parts(0), MeshKit.bear_parts(1), MeshKit.bear_parts(2)]
	var m: Dictionary = bear_parts_cache[variant]
	var root := Node3D.new()
	var hip := Node3D.new()
	hip.position = Vector3(0, 0.3, 0)
	root.add_child(hip)
	var meshes: Array = []
	var torso := MeshInstance3D.new()
	torso.mesh = m["torso"]
	hip.add_child(torso)
	meshes.append(torso)
	var neck := Node3D.new()
	neck.position = Vector3(0, 0.5, 0)
	hip.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = m["head"]
	neck.add_child(head)
	meshes.append(head)
	var arms: Array = []
	for s in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0.33 * s, 0.42, 0.05)
		hip.add_child(sh)
		var a := MeshInstance3D.new()
		a.mesh = m["arm"]
		sh.add_child(a)
		meshes.append(a)
		arms.append(sh)
	var legs: Array = []
	for s in [-1, 1]:
		var hp := Node3D.new()
		hp.position = Vector3(0.18 * s, 0.0, 0.0)
		hip.add_child(hp)
		var l := MeshInstance3D.new()
		l.mesh = m["leg"]
		hp.add_child(l)
		meshes.append(l)
		legs.append(hp)
	for mi in meshes:
		var g: MeshInstance3D = mi
		g.visibility_range_end = 85.0
	return {"root": root, "hip": hip, "neck": neck, "arms": arms, "legs": legs, "meshes": meshes, "torso": torso}


func _make_miniboss(z: float, d: Dictionary) -> void:
	var hp_base: float = (3.0 + _lvd() * 1.1) * float(d["hp"])
	var zb := _spawn_zombie(Vector3(rng.randf_range(-1.5, 1.5), 0, z), "big", hp_base, d, -1)
	zb["name"] = "OSO GRANDE"
	if level % 3 != 1:
		MeshKit.equip_bear(zb["parts"], level % 3 == 2)


func _make_barrel(z: float, d: Dictionary) -> void:
	var opts: Array = ["tropas", "fusil"]
	if bazooka_planned < 3:
		opts.append("bazuca")
		opts.append("bazuca")
	# insignias: no todo es multiplicar; se ganan soldados de rango que disparan por varios
	if level >= 2 and not rank_mms.is_empty():
		opts.append("sargento")
		opts.append("sargento")
	if level >= 4 and not rank_mms.is_empty():
		opts.append("capitan")
	# granadas (arma con munición) desde el nivel 3
	if level >= 3:
		opts.append("granadas")
	var reward: String = opts[rng.randi() % opts.size()]
	if reward == "bazuca":
		bazooka_planned += 1
	elif reward == "tropas":
		_exp += 8.0 + level * 2.0
	elif reward == "sargento":
		_exp += float(_rank_gift(0)) * float(RANKS[0]["fire"])
	elif reward == "capitan":
		_exp += float(_rank_gift(1)) * float(RANKS[1]["fire"])
	var x: float = [-2.2, 0.0, 2.2][rng.randi() % 3]
	var hp: float = (22.0 + _lvd() * 12.0) * float(d["hp"]) * lerp(0.5, 1.0, _prog)
	hp *= {"sargento": 1.4, "capitan": 2.0}.get(reward, 1.0)
	var node := Node3D.new()
	level_root.add_child(node)
	node.position = Vector3(x, 0, z)
	var mi := MeshInstance3D.new()
	mi.mesh = drum_meshes[reward]
	node.add_child(mi)
	if reward == "granadas":
		if grenade_mesh == null:
			grenade_mesh = MeshKit.grenade()
		var gm := MeshInstance3D.new()
		gm.mesh = grenade_mesh
		gm.position = Vector3(0, 1.12, 0)
		gm.scale = Vector3.ONE * 1.7
		gm.rotation_degrees = Vector3(0, 30, -12)
		node.add_child(gm)
	var l := Label3D.new()
	l.font = ui_font
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 120
	l.outline_size = 32
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.0075
	l.position = Vector3(0, 4.05 if reward in ["sargento", "capitan"] else (3.0 if reward == "granadas" else 2.0), 0)
	if reward in ["sargento", "capitan"]:
		l.modulate = Color("#FFD23F") if reward == "sargento" else Color("#9CC3FF")
	node.add_child(l)
	var names := {"bazuca": "BAZUCA", "fusil": "FUSIL +25%", "tropas": "+%d" % (8 + level * 2),
		"sargento": tr("+%d SARGENTOS") % _rank_gift(0), "capitan": tr("+%d CAPITÁN") % _rank_gift(1), "granadas": tr("GRANADAS x%d") % GRENADE_AMMO}
	var b := {"node": node, "mesh": mi, "label": l, "pos": node.position, "hp": hp, "max": hp, "r": 1.1 if reward in ["sargento", "capitan"] else 0.85,
		"reward": reward, "title": names[reward], "dead": false, "squash": 0.0, "flash": 0.0}
	_barrel_label(b)
	barrels.append(b)


func _barrel_label(b: Dictionary) -> void:
	var lb: Label3D = b["label"]
	lb.text = "%s\n%d" % [tr(String(b["title"])), int(ceil(max(float(b["hp"]), 0.0)))]


func _make_crate(z: float) -> void:
	var x: float = [-2.5, 2.5][rng.randi() % 2]
	var node := Node3D.new()
	level_root.add_child(node)
	node.position = Vector3(x, 0.4, z)
	var mi := MeshInstance3D.new()
	mi.mesh = crate_mesh
	node.add_child(mi)
	var l := Label3D.new()
	l.font = ui_font
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.text = "?"
	l.font_size = 200
	l.outline_size = 40
	l.modulate = Color("#FFE23B")
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.008
	l.position = Vector3(0, 2.1, 0)
	node.add_child(l)
	crates.append({"node": node, "pos": node.position, "taken": false})


func _make_hazard(z: float) -> void:
	var kind: String = "ball" if rng.randf() < 0.55 else "car"
	var node := Node3D.new()
	level_root.add_child(node)
	var h := {"node": node, "kind": kind, "z": z, "ph": rng.randf() * TAU, "x": 0.0, "hit": 0.0}
	if kind == "ball":
		var cols := [Color("#FF5F5F"), Color("#2FA8FF"), Color("#FFE23B"), Color("#B07CFF")]
		var c: Color = cols[rng.randi() % cols.size()]
		var ball := Node3D.new()
		node.add_child(ball)
		ball.position = Vector3(0, 1.1, 0)
		var sp := MeshKit.sphere(1.1, 22, 14)
		_mesh_inst(sp, _mat(c, 0.2), Vector3.ZERO, ball)
		var stripe := MeshKit.cylinder(1.12, 0.35, 22)
		_mesh_inst(stripe, _mat(Color.WHITE, 0.2), Vector3.ZERO, ball)
		h["ball"] = ball
		h["r"] = 1.1
		h["amp"] = rng.randf_range(2.2, 3.0)
		h["w"] = rng.randf_range(1.0, 1.6)
	else:
		var car := MeshInstance3D.new()
		car.mesh = car_mesh
		node.add_child(car)
		h["car"] = car
		h["r"] = 1.3
		h["amp"] = 2.8
		h["w"] = rng.randf_range(0.7, 1.0)
	hazards.append(h)


func _make_tile(z: float) -> void:
	var kind: String = "glue" if rng.randf() < 0.5 else "plague"
	var cx: float = [-2.0, 2.0][rng.randi() % 2]
	var node := Node3D.new()
	level_root.add_child(node)
	node.position = Vector3(cx, 0.05, z)
	var m := StandardMaterial3D.new()
	if kind == "glue":
		m.albedo_color = Color(0.95, 0.95, 0.88)
		m.roughness = 0.05
		m.metallic_specular = 1.0
		m.rim_enabled = true
	else:
		m.albedo_color = Color(0.35, 0.6, 0.12)
		m.emission_enabled = true
		m.emission = Color("#9BFF3B")
		m.emission_energy_multiplier = 0.9
		m.roughness = 0.4
	var slab := MeshKit.box(Vector3(4.0, 0.06, 6.0))
	_mesh_inst(slab, m, Vector3.ZERO, node, false)
	# burbujas / gotas encima
	for k in 7:
		var bub := MeshKit.sphere(rng.randf_range(0.15, 0.35), 10, 6)
		_mesh_inst(bub, m, Vector3(rng.randf_range(-1.6, 1.6), 0.05, rng.randf_range(-2.6, 2.6)), node, false)
	var l := Label3D.new()
	l.font = ui_font
	l.text = "PEGAMENTO" if kind == "glue" else "PLAGA"
	l.font_size = 90
	l.outline_size = 26
	l.modulate = Color.WHITE if kind == "glue" else Color("#B6FF3B")
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.008
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.position = Vector3(0, 0.1, 2.0)
	node.add_child(l)
	tiles.append({"node": node, "kind": kind, "x": cx, "z": z, "half_x": 2.0, "half_z": 3.0, "inside": false})


## Soldados de rango que da una insignia: sargentos, más cuanto más nivel; capitán, uno
func _rank_gift(ri: int) -> int:
	return (2 + level / 4) if ri == 0 else 1


## Si el pelotón pierde soldados, también caen de los de rango (a la mitad de ritmo: aguantan
## más) y nunca puede haber más soldados de rango que soldados.
func _update_ranks() -> void:
	if count < _rank_seen and _rank_seen > 0:
		var f: float = float(_rank_seen - count) / float(_rank_seen)
		_rank_acc += float(int(ranks[0]) + int(ranks[1])) * f * 0.5
		while _rank_acc >= 1.0 and int(ranks[0]) + int(ranks[1]) > 0:
			_rank_acc -= 1.0
			var ri: int = 0 if int(ranks[0]) > 0 else 1
			ranks[ri] = int(ranks[ri]) - 1
	_rank_seen = count
	while int(ranks[0]) + int(ranks[1]) > count:
		var rj: int = 0 if int(ranks[0]) > 0 else 1
		ranks[rj] = int(ranks[rj]) - 1


func _update_weapons_hud() -> void:
	# la partida puede acabar a mitad de fotograma: al terminar no se vuelve a escribir
	if state == State.END:
		hud.set_weapons("")
		hud.set_ammo(0, 0)
		hud.set_heavy("", 0, 0)
		return
	var parts: Array = []
	if bazooka_lv > 0:
		parts.append(tr("BAZUCA nv.%d") % bazooka_lv)
	if gun_bonus > 0.0:
		parts.append(tr("FUSIL +%d%%") % int(round(gun_bonus * 100.0)))
	if super_timer > 0.0:
		parts.append(tr("SUPERDISPARO %ds") % int(ceil(super_timer)))
	for ri in 2:
		if int(ranks[ri]) > 0:
			parts.append("%d %s" % [ranks[ri], tr("SARG." if ri == 0 else "CAP.")])
	hud.set_weapons("   ".join(parts))
	hud.set_ammo(grenades, grenades_max)
	if heavy.is_empty():
		hud.set_heavy("", 0, 0)
	else:
		hud.set_heavy(String(heavy["kind"]), int(ceil(float(heavy["ammo"]))), int(heavy["max"]))
	_refresh_specials_hud()


## Animación por piezas de un peluche: andar a tirones, brazos estirados, cabeza que gira de golpe.


func _animate_bear(zb: Dictionary, delta: float, move: float) -> void:
	# El paso mide la distancia realmente recorrida, incluidos giros y frenadas.
	# Se ignora la altura del salto y se descartan teletransportes entre estados.
	var root_pos: Vector3 = (zb["node"] as Node3D).position
	var here := Vector2(root_pos.x, root_pos.z)
	var previous: Vector2 = zb.get("gait_position", here)
	var distance := here.distance_to(previous)
	zb["gait_position"] = here
	var kind: String = zb.get("toy", zb.get("look", zb.get("pose_kind", "oso")))
	if not zb.has("stride_length"):
		var cycle_length := 0.62
		match kind:
			"conejo", "conejo_gris", "reno", "unicornio", "resorte", "caballito": cycle_length = 0.92
			"patito", "muneco_nieve", "hojalata", "muneca", "jengibre": cycle_length = 0.46
			"radiocontrol", "esquiador", "camarera": cycle_length = 1.18
		zb["stride_length"] = maxf(absf((zb["node"] as Node3D).scale.x) * cycle_length, 0.1)
	var cycles := distance / float(zb["stride_length"]) if distance < maxf(1.0, delta * 55.0) else 0.0
	var airborne := kind in FLOATING_ENEMIES
	if airborne:
		cycles = maxf(cycles, delta * 0.95)
	zb["gait_cycles"] = cycles
	if move > 0.0:
		move = 1.0 if cycles > 0.00001 else 0.0
	# Aceleración y frenada de la marcha, no congelar una pose en mitad del paso.
	if zb.has("tstate") and not zb["parts"].has("sprite"):
		var blend := move_toward(float(zb.get("motion_stride", 0.0)), clampf(move, 0.0, 1.0), delta * 4.5)
		zb["motion_stride"] = blend
		move = blend
	if zb.parts.has("rest_accent"):
		zb.parts.hip.rotation = zb.parts.rest_accent[0]
		zb.parts.neck.rotation = zb.parts.rest_accent[1]
	_animate_bear_base(zb, delta, move)
	var parts: Dictionary = zb["parts"]
	if not zb.has("scream_time") and (parts.has("ia") or parts.has("sprite") or zb.has("pose_kind")) and float(zb.get("roar", 0.0)) > 0.0:
		zb["roar"] = maxf(float(zb["roar"]) - delta, 0.0)
	var look: String = zb.get("look", "")
	if not zb.has("tstate"):
		return
	zb["lunge"] = maxf(float(zb["lunge"]) - delta, 0.0)
	if not parts.has("hip"):
		if parts.has("character"):
			BossMotion.expression(parts,zb,0,move,t,delta)
		return
	var hip: Node3D = parts["hip"]
	var phase := float(zb["walk"]) * (TAU if parts.has("ia") else 1.0)
	var stride := clampf(move, 0.0, 1.0)
	if stride > 0.0 and parts.has("ia"):
		var weight := sin(phase - 0.35) * stride
		hip.position.x += weight * (0.055 if look == "oso" else 0.035)
		hip.position.y -= pow(absf(cos(phase)), 4.0) * stride * 0.025
		hip.rotation.y += weight * (0.10 if look == "oso" else 0.16)
	if zb.has("ball_time"):
		var beat := float(zb["ball_time"])
		var reach := smoothstep(0.0, 0.38, beat) * (1.0 - smoothstep(0.42, 0.80, beat))
		var wind := smoothstep(0.42, 0.85, beat) * (1.0 - smoothstep(0.88, 1.05, beat))
		var cast := smoothstep(0.88, 1.04, beat) * (1.0 - smoothstep(1.09, 1.42, beat))
		hip.position.y -= 0.12 * reach
		hip.rotation.x += 0.22 * reach - 0.12 * wind + 0.18 * cast
		hip.rotation.z += 0.15 * reach
		hip.rotation.y += 0.12 * wind - 0.09 * cast
		_accent_joint(parts, 5, Vector3(-0.15 * reach - 1.48 * wind - 0.98 * cast, -0.19 * wind + 0.53 * cast, -0.72 * wind))
		_accent_joint(parts, 6, Vector3(-0.38 * reach + 0.12 * wind + 0.22 * cast, 0, 0.18 * wind))
	elif zb.has("scream_time"):
		var beat := float(zb["scream_time"])
		var inhale := smoothstep(0.0, SCREAM_WARN - 0.15, beat) * (1.0 - smoothstep(SCREAM_WARN - 0.08, SCREAM_WARN + 0.12, beat))
		var shout := smoothstep(SCREAM_WARN - 0.06, SCREAM_WARN + 0.12, beat) * (1.0 - smoothstep(SCREAM_WARN + 0.32, SCREAM_WARN + 0.72, beat))
		hip.rotation.x += -0.20 * inhale + 0.33 * shout
		hip.position.y += 0.045 * inhale - 0.045 * shout
		_accent_joint(parts, 1, Vector3(-0.22 * inhale - 0.18 * shout, 0, 0.1 * inhale))
		_accent_joint(parts, 2, Vector3(0.32 * shout, 0, 0))
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			_accent_joint(parts, 5 + i, Vector3(-0.25 * inhale - 0.15 * shout, -side * 0.12 * inhale, side * (0.28 * shout - 0.07 * inhale)))
			if parts.has("skel"):
				_accent_joint(parts, 3 + i, Vector3(-0.16 * shout, 0, side * 0.17 * shout))
	BossMotion.animate(parts, zb, phase * (TAU if zb.has("pose_kind") and not parts.has("ia") else 1.0), stride, t)
	if parts.has("character"):
		BossMotion.expression(parts,zb,phase,stride,t,delta)
	if parts.has("ia") and not zb.has("release_kind"):
		_ground_boss_feet(parts, stride)
	elif not parts.has("ia") and look not in FLOATING_ENEMIES and not zb.has("leap") and zb.get("tstate", "") != "enter":
		BossMotion.ground(parts, stride)


func _ground_boss_feet(parts: Dictionary, stride: float) -> void:
	var sk: Skeleton3D = parts["skel"]
	var body: Node3D = parts["root"]
	var surface_y := body.global_position.y + minf(.025,body.scale.y*.002)
	var world_to_rig := sk.global_basis.inverse()
	for i in 2:
		var leg := 7 + i
		var rest := sk.get_bone_rest(leg)
		sk.set_bone_pose_position(leg, rest.origin)
		var foot := 16 + i
		var skin := sk.global_transform * sk.get_bone_global_pose(foot) * sk.get_bone_global_rest(foot).affine_inverse()
		var lowest := INF
		for point: Vector3 in parts["soles"][i]:
			lowest = minf(lowest, (skin * point).y)
		if lowest == INF:
			continue
		var shift := surface_y - lowest
		# En marcha solo se corrige la penetración. En reposo apoyan las dos plantas.
		if shift < 0:
			shift *= 1.0 - stride
		# Con el pie de apoyo, compensar el desplazamiento del torso respecto
		# a la posición neutra del tobillo. La pierna libre conserva su arco.
		var ankle := sk.get_bone_global_rest(foot).origin
		var neutral: Vector3 = parts.torso.transform * ankle + Vector3.UP*MeshKit.IA_HIP_Y
		var slip := body.to_global(neutral) - skin*ankle
		slip.y = 0.0
		var lock := 1.0-stride
		var correction := (world_to_rig*slip).limit_length(.076)*lock
		sk.set_bone_pose_position(leg,rest.origin+world_to_rig*Vector3.UP*shift+correction)


func _accent_joint(parts: Dictionary, index: int, rotation_offset: Vector3) -> void:
	if parts.has("skel"):
		var skeleton: Skeleton3D = parts["skel"]
		skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * Quaternion.from_euler(rotation_offset))
	else:
		var joint: Node3D
		match index:
			1: joint = parts["neck"]
			2: joint = parts.get("jaw")
			_: joint = parts["arms"][index - 5]
		if joint != null:
			joint.rotation += rotation_offset


func _animate_bear_base(zb: Dictionary, delta: float, move: float) -> void:
	var p: Dictionary = zb["parts"]
	if p.has("ia"):
		_animate_ia(zb, delta, move)
		return
	if zb.has("pose_kind") and not p.has("sprite"):
		_animate_brute(zb, delta, move)
		return
	if p.has("sprite"):
		_animate_bear_sprite(zb, delta, move)
		return
	var hip: Node3D = p["hip"]
	var neck: Node3D = p["neck"]
	var arms: Array = p["arms"]
	var legs: Array = p["legs"]
	var ph0: float = zb["ph"]
	var rabid: bool = zb["rabid"]
	var toon: bool = p.has("toon")
	var walk: float = fmod(float(zb["walk"]) + TAU * float(zb["gait_cycles"]), TAU)
	zb["walk"] = walk
	var sq: float = float(zb["squash"]) * (.16 if zb.has("tstate") else 1.0)
	var amp: float = clamp(move, 0.0, 1.5)
	var la: Node3D = legs[0]
	var lb: Node3D = legs[1]
	var heavy: bool = toon and not rabid
	if heavy:
		# paso pesado de zombi (el mismo que en tools/toon/toon_poses.gd): una pierna
		# arrastra, el cuerpo cae y gira hacia la que pisa y la cabeza llega tarde
		la.rotation.x = sin(walk) * 0.65 * amp
		lb.rotation.x = -sin(walk) * 0.4 * amp
		hip.position.y = 0.3 + pow(absf(sin(walk)), 0.6) * 0.05 * amp
		hip.rotation.y = sin(walk) * 0.12 * amp
		hip.rotation.z = sin(walk) * 0.14 * amp + sin(t * 13.0 + ph0) * 0.02
		hip.rotation.x = 0.18 - sq * 0.45
	else:
		la.rotation.x = sin(walk) * 0.75 * amp
		lb.rotation.x = -sin(walk) * 0.75 * amp
		hip.position.y = 0.3 + abs(sin(walk)) * 0.07 * amp
		hip.rotation.y = 0.0
		hip.rotation.z = sin(walk) * 0.1 * amp + sin(t * 13.0 + ph0) * 0.03
		hip.rotation.x = (1.0 if rabid else 0.14) - sq * 0.45
	var eat: float = zb["eat"]
	var lunge: float = zb["lunge"]
	if eat > 0.0 and not rabid:
		# ronda 15: zarpazos alternos en vez de subir y bajar los brazos
		_pose_rake(arms, hip, ph0, 1.35)
	for i in 2:
		var a: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		if eat > 0.0 and not rabid:
			continue
		a.rotation.y = 0.0
		if rabid:
			a.rotation.x = -0.7 + sin(walk + PI * i) * 0.8 * amp
			a.rotation.z = side * 0.1
		elif heavy:
			# brazos alternos que intentan agarrar, a destiempo de las piernas
			a.rotation.x = -1.7 - lunge * 0.6 + sin(walk + PI * i) * 0.3 * amp + sin(t * 9.0 + ph0 + i * 2.0) * 0.05
			a.rotation.z = side * (0.14 + 0.08 * sin(walk + PI * i + 0.5))
		else:
			a.rotation.x = (-1.75 if toon else -1.4) - lunge * 0.6 + sin(t * 9.0 + ph0 + i * 2.0) * 0.14
			a.rotation.z = side * (0.12 + sin(t * 5.0 + i) * 0.05)
	if toon and zb["big"]:
		# los gigantes no apartan la cara: el giro de cabeza de golpe se queda en un ladeo
		zb["twist"] = clamp(float(zb["twist"]), -0.25, 0.25)
	var roar: float = float(zb.get("roar", 0.0))
	if roar > 0.0:
		# ruge: se yergue, abre los brazos hacia arriba y echa la cabeza atrás
		zb["roar"] = max(roar - delta, 0.0)
		var rk: float = clamp(min(roar, 1.6 - roar) * 4.0, 0.0, 1.0)
		hip.rotation.x = lerp(hip.rotation.x, -0.12, rk)
		for i in 2:
			var ra: Node3D = arms[i]
			ra.rotation.x = lerp(ra.rotation.x, -2.7, rk)
			ra.rotation.z = lerp(ra.rotation.z, (-1.0 if i == 0 else 1.0) * 0.55, rk)
	if toon:
		# mandíbula: castañetea al andar y se abre del todo al morder (y al rugir)
		var jaw: Node3D = p["jaw"]
		var want_open: float = 0.12 + 0.3 * absf(sin(walk * 2.0 + ph0)) + (0.45 + 0.2 * sin(t * 18.0) if eat > 0.0 else 0.0) + lunge * 0.4
		if roar > 0.0:
			want_open = 0.95 + 0.08 * sin(t * 40.0)
		jaw.rotation.x = lerp(jaw.rotation.x, want_open, min(delta * 14.0, 1.0))
	# cabeza ladeada que, de vez en cuando, gira de golpe
	var tw: float = float(zb["twist_t"]) - delta
	if tw <= 0.0:
		if absf(float(zb["twist"])) > 0.1:
			zb["twist"] = 0.0
			tw = rng.randf_range(1.5, 4.0)
		else:
			zb["twist"] = rng.randf_range(-1.6, 1.6) * (0.3 if toon else 1.0)
			tw = rng.randf_range(0.25, 0.5)
	zb["twist_t"] = tw
	neck.rotation.y = lerp_angle(neck.rotation.y, float(zb["twist"]), min(delta * 18.0, 1.0))
	if roar > 0.0:
		neck.rotation.z = lerp(neck.rotation.z, 0.0, min(delta * 8.0, 1.0))
		neck.rotation.x = lerp(neck.rotation.x, -0.45 + 0.04 * sin(t * 40.0), min(delta * 10.0, 1.0))
	elif heavy:
		neck.rotation.z = float(zb["tilt"]) + sin(walk - 0.8) * 0.13 * amp + sin(t * 11.0 + ph0) * 0.03
		neck.rotation.x = 0.06 + absf(sin(walk - 0.5)) * 0.1 * amp + sin(t * 7.0 + ph0 * 2.0) * 0.04 + (0.35 if eat > 0.0 else 0.0) * sin(t * 15.0)
	else:
		neck.rotation.z = float(zb["tilt"]) + sin(t * 11.0 + ph0) * 0.07
		neck.rotation.x = (-0.9 if rabid else 0.0) + sin(t * 7.0 + ph0 * 2.0) * 0.08 + (0.35 if eat > 0.0 else 0.0) * sin(t * 15.0)
	# zarpazo lateral (ronda 15): pisa la postura de brazos, cadera y cuello
	_pose_swipe(zb, arms, hip, neck, p.get("jaw"))
	# ojo arrancado (ronda 16)
	_pose_eye(zb, arms, hip, neck)
	# destello al recibir disparos
	var fl: float = max(float(zb["flash"]) - delta * 8.0, 0.0)
	if fl != float(zb["flash"]) or fl > 0.0:
		for mi in p["meshes"]:
			var g: MeshInstance3D = mi
			g.set_instance_shader_parameter("flash", fl * (0.04 if zb["big"] else 0.4))
	zb["flash"] = fl
	zb["squash"] = max(sq - delta * 6.0, 0.0)


## Voz del conejo jefe (ElevenLabs, ronda 13): una de sus cuatro tomas.
func _bunny_voice(vol_db: float = 0.0) -> void:
	if sfx.eleven:
		sfx.play("jc%d" % (1 + visual_rng.randi() % 4), vol_db, visual_rng.randf_range(0.96, 1.04))
	else:
		sfx.play("conejos", vol_db, visual_rng.randf_range(0.72, 0.8))


## Alarido de un jefe (furia o derrota): el conejo con su voz, los demás con el rugido corto.
func _boss_cry(b: Dictionary) -> void:
	match String(b.get("look", "")):
		"conejo":
			_bunny_voice()
		"ventrilocuo":
			sfx.play("ventri_risa", 0.0, visual_rng.randf_range(0.95, 1.05))
		"mono_platillos":
			sfx.play("mono_chillido", 0.0, visual_rng.randf_range(0.95, 1.05))
		"pato":
			sfx.play("pato_graznido", 0.0, visual_rng.randf_range(0.95, 1.05))
		"cascanueces_engranajes":
			sfx.play("engr_cuerda", 0.0, 0.8)
			sfx.play("cascanueces", -3.0, 0.75)
		_:
			sfx.play("roar", 0.0, 0.8)


## El oso grande ruge al acercarse: se para a rugir, sale una onda expansiva por el suelo y
## tumba una parte del pelotón cuando llega hasta él.
func _roar(zb: Dictionary) -> void:
	zb["roared"] = true
	zb["roar"] = 1.6
	sfx.play("rugido", 2.0, visual_rng.randf_range(0.95, 1.03))
	# ronda 16 (Pablo: bajar el resto del sonido mientras ruge «no queda bien»): sin sfx.duck
	shake = max(shake, 0.7)
	fov_kick = 5.0
	_vibrate(120)
	_spawn_wave(zb["pos"], float(zb["r"]) * 0.6, false)
	Fx.smoke(level_root, (zb["pos"] as Vector3) + Vector3(0, 0.4, 0), 18)


## Onda expansiva en el suelo (anillo + pared de aire). harmless: la del misil, que no mata soldados.
func _spawn_wave(c: Vector3, rad: float, harmless: bool, power: float = 1.0) -> void:
	if wave_mats.is_empty():
		for w in [false, true]:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/shockwave.gdshader")
			m.set_shader_parameter("wall", w)
			wave_mats.append(m)
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	ring.mesh = pm
	ring.material_override = wave_mats[0]
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = Vector3(c.x, 0.06, c.z)
	var wall := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 40
	cm.rings = 1
	wall.mesh = cm
	wall.material_override = wave_mats[1]
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(wall)
	wall.position = Vector3(c.x, 0.5, c.z)
	waves.append({"ring": ring, "wall": wall, "c": c, "rad": rad, "hit": harmless, "harmless": harmless, "life": 0.0, "power": power})


func _step_waves(delta: float) -> void:
	var i: int = waves.size() - 1
	while i >= 0:
		var w: Dictionary = waves[i]
		var rad: float = float(w["rad"]) + 15.0 * delta
		w["rad"] = rad
		w["life"] = float(w["life"]) + delta
		var c: Vector3 = w["c"]
		var dist: float = Vector2(squad_x - c.x, squad_z - c.z).length()
		var fade: float = clamp(1.0 - (rad - dist) / 9.0, 0.0, 1.0) if w["hit"] else 1.0
		if w.get("harmless", false):
			fade = clamp(1.0 - float(w["life"]) / 1.1, 0.0, 1.0)
		var ring: MeshInstance3D = w["ring"]
		var wall: MeshInstance3D = w["wall"]
		ring.scale = Vector3(rad, 1.0, rad)
		wall.scale = Vector3(rad, 1.0 + rad * 0.06, rad)
		wall.position.y = wall.scale.y * 0.5
		ring.set_instance_shader_parameter("fade", fade)
		wall.set_instance_shader_parameter("fade", fade)
		# polvo que levanta el frente de la onda
		if rng.randf() < 0.7:
			var ang: float = rng.randf_range(-PI, PI)
			var fp: Vector3 = c + Vector3(sin(ang) * rad, 0.15, cos(ang) * rad)
			if absf(fp.x) < TRACK_HALF + 2.0:
				fx.emit(fp, Fx.K_PUFF, [Color("#E8C79A"), Color("#B89874")], 1, 0.3, 1.2, 0.5, 0.0, 0.6, 0.6, 2.0)
		if not w["hit"] and rad >= dist - squad_radius() * 0.6:
			w["hit"] = true
			_wave_hit(float(w.get("power", 1.0)))
		if fade <= 0.0 or float(w["life"]) > 3.0 or rad >= float(w.get("limit", INF)):
			ring.queue_free()
			wall.queue_free()
			waves.remove_at(i)
		i -= 1


func _wave_hit(power: float = 1.0) -> void:
	if count <= 0:
		return
	var lost: int = mini(maxi(2, int(ceil(float(count) * float(DIFF[_dl()]["roar"]) * power * (0.7 if corps == "blackwatch" else 1.0)))), count)
	var before: int = count
	count = max(count - lost, 0)
	_soldier_deaths(min(before - count, 8))
	var sp: Vector2 = _screen(Vector3(squad_x, 1.5, squad_z))
	if sp.x >= 0.0:
		hud.float_text("-%d" % (before - count), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	sfx.play("thud", 0.0, 0.7)
	# la onda les alcanza: el pelotón grita de dolor (por encima del rugido, que ya se apaga)
	sfx.voice("dolor", 2.0, 0.3)
	sfx.voice("grito", -4.0, 0.3)
	shake = max(shake, 0.5)
	_vibrate(80)


func _step_barrels(delta: float) -> void:
	var r: float = squad_radius()
	for b in barrels:
		if b["dead"]:
			continue
		var node: Node3D = b["node"]
		var sq: float = max(float(b["squash"]) - delta * 6.0, 0.0)
		b["squash"] = sq
		node.scale = Vector3(1.0 + sq * 0.12, 1.0 - sq * 0.15, 1.0 + sq * 0.12)
		var fl: float = max(float(b["flash"]) - delta * 8.0, 0.0)
		b["flash"] = fl
		var mi: MeshInstance3D = b["mesh"]
		mi.set_instance_shader_parameter("flash", fl * 0.6)
		var pos: Vector3 = b["pos"]
		if Vector2(pos.x - squad_x, pos.z - squad_z).length() < float(b["r"]) + r * 0.75:
			# chocar con un barril sin romper cuesta soldados
			b["dead"] = true
			# chocar duele, pero nunca borra el pelotón entero
			var lost: int = mini(mini(int(float(b["hp"]) / 3.0) + 2, 25), int(ceil(count * 0.4)))
			var before: int = count
			count = max(count - lost, 0)
			_soldier_deaths(min(before - count, 6))
			Fx.smoke(level_root, pos + Vector3(0, 0.8, 0), 14)
			sfx.play("thud")
			sfx.voice("oh")
			shake = max(shake, 0.3)
			_vibrate(60)
			node.queue_free()


func _break_barrel(b: Dictionary) -> void:
	if b["dead"]:
		return
	b["dead"] = true
	# ronda 16 (Pablo: «que se vea cómo se desplazan, cómo se arrastran hacia el pelotón»): al
	# romperla, la ficha da un salto y se arrastra por el suelo hasta el pelotón; el premio llega
	# al tocarlo (_step_drags)
	var node: Node3D = b["node"]
	var p: Vector3 = node.global_position + Vector3(0, 0.8, 0)
	Fx.sparks(level_root, p, Color("#FFB03B"), 26)
	fx.emit(p, Fx.K_CONFETTI, [Color(2.6, 2.4, 0.8), Color(2.2, 2.6, 3.0)], 18, 2.5, 6.0, 0.7, -9.0, 0.5, 1.2, 1.0)
	sfx.play("clac", -2.0, 0.9)
	sfx.play("boom", -9.0, 1.5)
	shake = max(shake, 0.15)
	_vibrate(30)
	var lb: Label3D = b["label"]
	lb.text = String(b["title"])
	lb.modulate = Color("#B6FF3B")
	b["dt"] = 0.0
	b["dust"] = 0.0
	b["y0"] = node.position.y
	drags.append(b)


## Fichas rotas que se arrastran hasta el pelotón (ronda 16). Primero un saltito de «¡abierta!»;
## luego se desliza cada vez más deprisa hacia la primera fila, cabeceando por los baches del
## suelo y levantando polvo. Si algo la entretiene más de 4 s, el premio llega igual.
const DRAG_POP := 0.28
const DRAG_MAX := 9.0


func _step_drags(delta: float) -> void:
	if drags.is_empty():
		return
	var r: float = squad_radius()
	var done: Array = []
	for b in drags:
		var node: Node3D = b["node"]
		if not is_instance_valid(node):
			done.append(b)
			continue
		var dt: float = float(b["dt"]) + delta
		b["dt"] = dt
		var tgt := Vector3(squad_x, 0.0, squad_z - r * 0.55)
		var to: Vector3 = tgt - Vector3(node.position.x, 0.0, node.position.z)
		var dist: float = to.length()
		if dist < 0.6 + r * 0.25 or dt > 4.0:
			done.append(b)
			_grant_barrel(b)
			continue
		var y0: float = float(b["y0"])
		if dt < DRAG_POP:
			# salto de «¡abierta!» en el sitio, con un estirón
			var k: float = dt / DRAG_POP
			node.position.y = y0 + sin(k * PI) * 0.9
			node.scale = Vector3(1.0 - 0.15 * sin(k * PI), 1.0 + 0.25 * sin(k * PI), 1.0 - 0.15 * sin(k * PI))
			continue
		if not b.get("sliding", false):
			b["sliding"] = true
			sfx.play("arrastre", -6.0, randf_range(0.92, 1.08), 0.05)
		var sp: float = minf(2.0 + (dt - DRAG_POP) * 13.0, DRAG_MAX)
		var step: Vector3 = to / maxf(dist, 0.001) * minf(sp * delta, dist)
		node.position += step
		b["pos"] = node.position
		# arrastrada: inclinada hacia el pelotón, cabeceando de lado y con botes pequeños
		var w: float = dt * 17.0
		node.position.y = y0 + absf(sin(w)) * 0.1
		node.rotation = Vector3(0.24, node.rotation.y + delta * 1.5, sin(w) * 0.13)
		node.scale = Vector3.ONE
		var du: float = float(b["dust"]) - delta
		if du <= 0.0:
			du = 0.04
			var back: Vector3 = node.position - step.normalized() * 0.7
			fx.emit(back + Vector3(0, 0.15, 0), Fx.K_PUFF, [Color(0.86, 0.78, 0.64), Color(0.7, 0.66, 0.6)], 3, 0.5, 1.6, 0.6, -0.5, 0.7, 1.5, 2.0)
		b["dust"] = du
	for b in done:
		drags.erase(b)


## La ficha llega al pelotón: se entrega su premio
func _grant_barrel(b: Dictionary) -> void:
	var node: Node3D = b["node"]
	if is_instance_valid(node):
		var p: Vector3 = node.global_position + Vector3(0, 0.8, 0)
		Fx.confetti(level_root, p, Color("#FFE23B"), 40, 1.3)
		Fx.sparks(level_root, p, Color("#FFB03B"), 24)
		node.queue_free()
	if count <= 0 or state != State.RUN and state != State.BOSS:
		return
	sfx.play("pickup", 0.0)
	sfx.voice("yeah")
	fov_kick = 3.0
	_vibrate(50)
	match String(b["reward"]):
		"bazuca":
			bazooka_lv += 1
			hud.shout_text("¡BAZUCA!" if bazooka_lv == 1 else tr("¡BAZUCA NV.%d!") % bazooka_lv, Color("#FF9A1F"), 76)
		"fusil":
			gun_bonus += 0.25
			hud.shout_text("¡FUSIL +25%!", Color("#7DF9FF"), 76)
		"tropas":
			var n: int = 8 + level * 2
			count += n
			hud.shout_text(tr("+%d SOLDADOS") % n, Color("#7DFF8A"), 70)
		"sargento", "capitan":
			var ri: int = 0 if String(b["reward"]) == "sargento" else 1
			var ng: int = _rank_gift(ri)
			ranks[ri] = mini(int(ranks[ri]) + ng, MAX_RANK)
			count += ng
			_rank_seen = count
			var rk: Dictionary = RANKS[ri]
			hud.shout_text(tr("¡+%d %s!") % [ng, tr(rk["plural"] if ng > 1 else rk["name"])], Color("#FFD23F") if ri == 0 else Color("#7FB2FF"), 70)
			sfx.voice("hurra", -2.0)
		"granadas":
			_add_grenades()


func _step_crates(delta: float) -> void:
	var r: float = squad_radius()
	for c in crates:
		if c["taken"]:
			continue
		var node: Node3D = c["node"]
		node.rotation.y += delta * 2.0
		node.position.y = 0.4 + sin(t * 3.0) * 0.15
		var pos: Vector3 = c["pos"]
		if absf(pos.z - squad_z) < 1.0 + r * 0.5 and absf(pos.x - squad_x) < 0.9 + r * 0.6:
			c["taken"] = true
			super_timer = 7.0
			Fx.sparks(level_root, node.global_position + Vector3(0, 0.8, 0), Color("#FF5FA2"), 40)
			Fx.confetti(level_root, node.global_position + Vector3(0, 0.8, 0), Color("#FF5FA2"), 24)
			sfx.play("pickup", 2.0, 1.2)
			sfx.voice("yeah")
			hud.shout_text("¡SUPERDISPARO!", Color("#FF5FA2"), 70)
			_vibrate(40)
			node.queue_free()


func _hazard_x(h: Dictionary, at_time: float) -> float:
	return float(h["amp"]) * sin(at_time * float(h["w"]) + float(h["ph"]))


func _step_hazards(delta: float) -> void:
	hazard_cd = max(hazard_cd - delta, 0.0)
	var r: float = squad_radius()
	for h in hazards:
		var node: Node3D = h["node"]
		var x: float = _hazard_x(h, t)
		var dx: float = x - float(h["x"])
		h["x"] = x
		node.position = Vector3(x, 0, float(h["z"]))
		if h["kind"] == "ball":
			var ball: Node3D = h["ball"]
			ball.rotation.z -= dx / 1.1
		else:
			var car: Node3D = h["car"]
			car.rotation.y = 0.0 if cos(t * float(h["w"]) + float(h["ph"])) > 0.0 else PI
		if state != State.RUN:
			continue
		var hr: float = h["r"]
		var hit: bool
		if h["kind"] == "ball":
			hit = Vector2(x - squad_x, float(h["z"]) - squad_z).length() < hr + r * 0.7
		else:
			hit = absf(x - squad_x) < hr + r * 0.6 and absf(float(h["z"]) - squad_z) < 0.7 + r * 0.6
		if hit and hazard_cd <= 0.0:
			hazard_cd = 0.25
			var lost: int = 2 + int(count * 0.05)
			var before: int = count
			count = max(count - lost, 0)
			_soldier_deaths(min(before - count, 5))
			sfx.play("thud", -2.0, visual_rng.randf_range(0.9, 1.1))
			sfx.voice("oh", -3.0, 2.5)
			shake = max(shake, 0.22)
			_vibrate(35)


func _step_tiles(delta: float) -> void:
	var r: float = squad_radius()
	for tl in tiles:
		var inside: bool = absf(squad_x - float(tl["x"])) < float(tl["half_x"]) + r * 0.3 and absf(squad_z - float(tl["z"])) < float(tl["half_z"]) + r * 0.3
		if inside and not tl["inside"]:
			sfx.play("squelch" if tl["kind"] == "glue" else "whisper", 0.0)
			sfx.voice("oh")
		tl["inside"] = inside
		if inside:
			tile_acc += delta * (10.0 + count * 0.3)
			while tile_acc >= 1.0 and count > 0:
				tile_acc -= 1.0
				count -= 1
				if rng.randf() < 0.3:
					var c: Color = Color("#F2F2E6") if tl["kind"] == "glue" else Color("#B6FF3B")
					Fx.sparks(level_root, Vector3(squad_x + rng.randf_range(-r, r), 0.3, squad_z + rng.randf_range(-r, r)), c, 4)
			if rng.randf() < delta * 8.0:
				sfx.play("squelch" if tl["kind"] == "glue" else "clac", -8.0, visual_rng.randf_range(0.8, 1.3), 0.08)


# ------------------------------------------------------------ brutos y gigantes de los lados

## Enemigos grandes especiales entre las hordas: lentos y duros, del mismo tipo que su horda.
## Se deciden con su propio dado (xrng) para no cambiar el resto del nivel.
func _place_brutes(d: Dictionary) -> void:
	if level < 2:
		return
	var maxn: int = 1 + level / 3
	var placed: int = 0
	for g in groups:
		if placed >= maxn:
			break
		var pr: float = -float(g["z"]) / level_len
		var roll: float = xrng.randf()
		if pr < 0.3 or pr > 0.9 or roll >= float(d["brute_p"]):
			continue
		# lejos del oso grande, que ya es el gigante de ese tramo
		var near_big: bool = false
		for zb in zombies:
			if zb["big"] and absf(float(zb["pos"].z) - float(g["z"])) < 18.0:
				near_big = true
		if near_big:
			continue
		var back: float = float(g["z"]) - 6.0 - float(g["alive"]) * 0.25
		_spawn_brute(Vector3(xrng.randf_range(-1.6, 1.6), 0.0, back), String(g["look"]), d)
		placed += 1


## Nombre y escala del bruto de cada tanda (los enemigos propios de cada rincón, en Locales)
func _brute_info(look: String) -> Dictionary:
	if TOY_NAMES.has(look):
		return {"name": TOY_NAMES[look], "scale": 4.8}
	if Locales.has(look):
		var ld: Dictionary = Locales.def(look)
		return {"name": String(ld.get("name", "GIGANTE")), "scale": float(ld.get("brute", 5.0))}
	return BRUTES.get(look, BRUTES["oso"])


func _spawn_brute(pos: Vector3, look: String, d: Dictionary) -> void:
	var parts: Dictionary
	if TOY_NAMES.has(look) and _has_set(look + "3d"):
		parts = _build_bear_sprite(look + "3d")
	elif Locales.has(look):
		parts = Locales.rig(look)
	else:
		match look:
			"muneca":
				parts = MeshKit.toon_doll_rig()
			"conejo":
				parts = MeshKit.toon_bunny_rig()
			"cascanueces":
				parts = MeshKit.toon_nutcracker_rig()
			_:
				parts = MeshKit.toon_bear_rig(0)
				look = "oso"
	var info: Dictionary = _brute_info(look)
	var node: Node3D = parts["root"]
	level_root.add_child(node)
	node.position = pos
	node.scale = Vector3.ONE * float(info["scale"])
	var hp: float = (3.0 + _lvd() * 1.1) * float(d["hp"]) * 6.0
	zombies.append({
		"node": node, "parts": parts, "pos": pos, "kind": "big", "hp": hp, "max": hp,
		"speed": 0.8 * float(d["speed"]) * (1.3 if look == "conejo" else 1.0),
		"bite": 2, "bite_k": 0.015, "bite_min": 1, "r": 1.6, "rabid": false, "big": true, "brute": true, "roared": true, "pose_kind": look,
		"active": false, "dead": false, "ph": xrng.randf() * TAU, "walk": xrng.randf(), "squash": 0.0, "flash": 0.0, "group": -1,
		"tilt": 0.0, "twist": 0.0, "twist_t": 2.0, "lunge": 0.0, "lunged": true, "eat": 0.0, "color": MeshKit.STUFFING, "name": info["name"],
	})


## Anima un bruto con las mismas poses con las que se hornean los peluches de su horda
func _animate_brute(zb: Dictionary, delta: float, move: float) -> void:
	var p: Dictionary = zb["parts"]
	var kind: String = zb["pose_kind"]
	var eat: float = zb["eat"]
	var u := fmod(float(zb["walk"]) + (delta * 0.95 if eat > 0.0 else float(zb["gait_cycles"])), 1.0)
	zb["walk"] = u
	ToonPoses.pose(p, kind, "attack" if eat > 0.0 and kind == "oso" else "walk", u)
	if zb.has("tstate") and p.has("hip_rest"):
		var stride := clampf(move, 0.0, 1.0)
		if kind == "patito":
			BossMotion.duck(p, u * TAU, stride, t, eat, (squad_x - float(zb["pos"].x)) * 0.05)
		elif not kind in FLOATING_ENEMIES and not kind in ["vater", "muneco_nieve"]:
			var body: Node3D = p["hip"]
			var rest: Vector3 = p["hip_rest"]
			body.position = rest.lerp(body.position, stride)
			body.position.y += sin(t * 2.2) * 0.009 * (1.0 - stride)
			body.rotation.z *= stride
			for leg: Node3D in p["legs"]:
				leg.rotation.x *= stride
	# ronda 15: los jefes muñeca y conejo dan zarpazos alternos al morder, el zarpazo lateral
	# y el conejo levanta las garras y baja la cabeza mientras dispara el láser por los ojos
	if eat > 0.0 and kind not in ["oso", "patito", "vater"] and float(zb.get("sw_t", -1.0)) < 0.0:
		_pose_rake(p["arms"], p["hip"], float(zb.get("ph", 0.0)), 1.35)
	_pose_swipe(zb, p["arms"], p["hip"], p["neck"], p.get("jaw"))
	if float(zb.get("lz_t", -1.0)) >= 0.0:
		var lk: float = clamp(float(zb["lz_t"]) / 0.3, 0.0, 1.0)
		var nk2: Node3D = p["neck"]
		nk2.rotation.x = lerp(nk2.rotation.x, 0.3 + sin(t * 30.0) * 0.03, lk)
		nk2.rotation.y = 0.0
		for i in 2:
			var la2: Node3D = (p["arms"] as Array)[i]
			var sd: float = -1.0 if i == 0 else 1.0
			la2.rotation = la2.rotation.lerp(Vector3(-2.4, sd * 0.35, sd * 0.7), lk)
	var fl: float = max(float(zb["flash"]) - delta * 8.0, 0.0)
	if fl != float(zb["flash"]) or fl > 0.0:
		for mi in p["meshes"]:
			(mi as MeshInstance3D).set_instance_shader_parameter("flash", fl * 0.08)
	zb["flash"] = fl
	var base: float = float(zb.get("base_scale", _brute_info(kind)["scale"]))
	var sq: float = float(zb["squash"]) * (.16 if zb.has("tstate") else 1.0)
	(zb["node"] as Node3D).scale = Vector3(base * (1.0 + sq * 0.05), base * (1.0 - sq * 0.07), base * (1.0 + sq * 0.05))
	zb["squash"] = max(sq - delta * 6.0, 0.0)


## Personajes de IA (5 dic): malla única con huesos puestos por código (MeshKit.ia_rig). Anda
## con paso pesado de zombi (piernas y brazos alternos, cadera que cae y gira), la cabeza
## cabecea y mira al pelotón, la boca se abre al rugir y morder, las orejas o coletas se
## bambolean con retraso, y los brazos arañan al morder, cargan y barren en el zarpazo y se
## levantan con el láser. Los impactos solo le dan un toque rojizo (Pablo: el blanco lo lavaba).
func _animate_ia(zb: Dictionary, delta: float, move: float) -> void:
	var p: Dictionary = zb["parts"]
	var eat: float = zb["eat"]
	var u := fmod(float(zb["walk"]) + (delta * 0.9 if eat > 0.0 else float(zb["gait_cycles"])), 1.0)
	zb["walk"] = u
	_pose_ia(zb, p, u, eat, clamp(move, 0.0, 1.5))
	var fl: float = max(float(zb["flash"]) - delta * 8.0, 0.0)
	if fl != float(zb["flash"]) or fl > 0.0:
		for mi in p["meshes"]:
			(mi as MeshInstance3D).set_instance_shader_parameter("flash", fl * 0.08)
	zb["flash"] = fl
	var node: Node3D = zb["node"]
	if not zb.has("ia_base"):
		zb["ia_base"] = float(zb.get("base_scale", node.scale.x))
	var base: float = zb["ia_base"]
	var sq: float = float(zb["squash"]) * (.16 if zb.has("tstate") else 1.0)
	node.scale = Vector3(base * (1.0 + sq * 0.05), base * (1.0 - sq * 0.07), base * (1.0 + sq * 0.05))
	zb["squash"] = max(sq - delta * 6.0, 0.0)


func _pose_ia(zb: Dictionary, p: Dictionary, u: float, eat: float, amp: float) -> void:
	var hip: Node3D = p["hip"]
	var sk: Skeleton3D = p["skel"]
	var a: float = u * TAU
	var ph: float = float(zb.get("ph", 0.0))
	# zarpazo: carga hacia un lado (0..1), golpe (barrido) y vuelta
	var sw_load: float = 0.0
	var sw_hit: float = 0.0
	var side: float = float(zb.get("sw_side", 1.0))
	var st: float = float(zb.get("sw_t", -1.0))
	if st >= 0.0:
		var wind: float = float(zb.get("sw_wind", 0.8))
		if st < wind:
			sw_load = _ss01(st / wind)
		elif st < wind + SWIPE_HIT:
			sw_load = 1.0
			sw_hit = (st - wind) / SWIPE_HIT
		else:
			sw_hit = 1.0 - clamp((st - wind - SWIPE_HIT) / SWIPE_REC, 0.0, 1.0)
	var laser: float = clamp(float(zb.get("lz_t", -1.0)) / 0.3, 0.0, 1.0) if float(zb.get("lz_t", -1.0)) >= 0.0 else 0.0
	var bite: float = eat * (0.5 + 0.5 * sin(t * 9.0 + ph))
	var lunge: float = max(max(bite * 0.6, sw_hit * 0.8), float(zb.get("lunge", 0.0)))
	var walking: float = amp * (1.0 - eat)
	# paso pesado: cae sobre cada pie y gira hacia el que pisa
	var step: float = pow(absf(sin(a)), 0.6)
	hip.position = Vector3(side * sw_load * 0.03, MeshKit.IA_HIP_Y + step * 0.035 * walking - bite * 0.02, lunge * 0.1)
	var yaw: float = sin(a) * 0.1 * walking + side * (0.35 * sw_load - 0.75 * sw_hit * sw_load)
	hip.rotation = Vector3(float(p.get("lean", 0.0)) + 0.06 + lunge * 0.16 - sw_load * 0.06 + 0.02 * sin(t * 2.0 + ph), yaw, sin(a) * 0.08 * walking + side * sw_load * 0.06 + sin(t * 11.0 + ph) * 0.012)
	var br: float = 1.0 + 0.02 * sin(t * 3.1 + ph)
	var torso: Node3D = p["torso"]
	if not p.has("ia_k"):
		p["ia_k"] = torso.scale.y
	var k: float = p["ia_k"]
	torso.scale = Vector3(k * (2.0 - br), k * br, k * (2.0 - br))
	# piernas: alternas al andar; abiertas y plantadas al morder o dar el zarpazo
	for i in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		var leg: float = sin(a + float(i) * PI) * 0.42 * walking
		sk.set_bone_pose_rotation(7 + i, Quaternion.from_euler(Vector3(leg - lunge * 0.15, 0.0, sd * (0.04 + sw_load * 0.06))))
	# cabeza: llega tarde al paso, se adelanta al morder, mira al pelotón y baja con el láser
	var look: float = clamp((squad_x - float(zb["pos"].x)) * 0.05, -0.35, 0.35)
	sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(
		0.06 * sin(a * 2.0 + 0.9) * walking + bite * 0.2 + laser * 0.25 - sw_load * 0.12 + sw_hit * 0.18,
		look - yaw * 0.4 + 0.07 * sin(t * 1.3 + ph),
		-sin(a + 0.6) * 0.07 * walking - side * sw_load * 0.1)))
	# boca: algo abierta, jadea, muerde y ruge
	var roar: float = clamp(float(zb.get("roar", 0.0)), 0.0, 1.0)
	# ventrílocuo: castañeteo antes de la dentellada (clack) y boca de par en par al saltar
	var clack: float = clamp(float(zb.get("clack", 0.0)), 0.0, 1.0)
	var open_jaw: float = clamp(float(zb.get("bite_open", 0.0)), 0.0, 1.0)
	var jaw: float = minf(0.04 + 0.03 * sin(t * 5.0 + ph) + bite * 0.2 + sw_load * 0.18 + laser * 0.15 + roar * 0.25
		+ clack * (0.5 + 0.5 * sin(t * (16.0 + 22.0 * clack))) * 0.16 + open_jaw * 0.22, 0.22)
	sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(jaw, 0, 0)))
	# orejas o coletas: muelle con retraso respecto al paso; se agitan al golpear
	if p.get("ears", false):
		for i in 2:
			var sd: float = -1.0 if i == 0 else 1.0
			var lag: float = sin(a * 2.0 - 1.2 + float(i) * 0.5) * walking + sin(t * 2.3 + float(i) * 2.0) * 0.5
			var flop: float = 0.1 * lag + sw_hit * 0.3 + bite * 0.12
			sk.set_bone_pose_rotation(3 + i, Quaternion.from_euler(Vector3(-0.1 * lag - lunge * 0.2, 0.0, -sd * flop)))
	# brazos: zombi que intenta agarrar (alternos, a destiempo de las piernas); arañan al morder;
	# zarpazo: suben hacia un lado y barren; láser: se levantan
	var clap: float = clamp(float(zb.get("clap", 0.0)), 0.0, 1.0)
	for i in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		var swing: float = sin(a + float(i) * PI + PI) * 0.25 * walking - clap * 0.55
		var claw: float = maxf(sin(t * 9.0 + ph + float(i) * PI), 0.0) * 0.45 * eat
		var x: float = -0.15 + swing - claw - sw_load * 0.5 + sw_hit * 0.3 - laser * 0.45 + sin(t * 7.0 + ph + float(i) * 2.0) * 0.04
		var z: float = sd * (0.1 * claw + laser * 0.2 - clap * 0.7) - side * sw_load * 0.3 + side * sw_hit * 0.6
		sk.set_bone_pose_rotation(5 + i, Quaternion.from_euler(Vector3(x, -sd * sw_load * 0.2, z)))
	_pose_ia_eye(zb, sk)


## Ojo arrancado con el modelo de IA (solo el oso): la zarpa izquierda sube al ojo de botón, tirón,
## brazo atrás por encima de la cabeza y latigazo al soltarlo. Ángulos probados con
## tests/ia3d_poses.gd set=ojo: más allá se rasga la piel del hombro.
const IA_EYE_GRAB := Vector3(-1.5, 1.2, -0.5)
const IA_EYE_TUG := Vector3(-1.1, 0.5, -0.9)
const IA_EYE_BACK := Vector3(-2.3, 0.1, -0.35)
const IA_EYE_THROW := Vector3(-0.8, 0.0, -0.1)
const IA_EYE_HEAD := Vector3(0.2, -0.15, 0.25)
const IA_HAND := Vector3(-0.13, -0.17, 0.1)   # zarpa respecto al hombro (unidades del .glb)


func _pose_ia_eye(a: Dictionary, sk: Skeleton3D) -> void:
	var et: float = float(a.get("ey_t", -1.0))
	var ef: float = float(a.get("ey_f", 0.0))
	if et < 0.0 and ef <= 0.0:
		return
	var arm := Vector3.ZERO
	var head := Vector3.ZERO
	if et >= 0.0:
		if et < EYE_RIP:
			var k: float = smoothstep(0.0, EYE_RIP * 0.85, et)
			arm = Vector3(-0.15, 0, 0).lerp(IA_EYE_GRAB, k)
			head = IA_EYE_HEAD * k
		elif et < EYE_RIP + 0.15:
			var k2: float = (et - EYE_RIP) / 0.15
			arm = IA_EYE_GRAB.lerp(IA_EYE_TUG, k2)
			head = IA_EYE_HEAD * (1.0 - k2) + Vector3(-0.2, 0.25, -0.1) * sin(k2 * PI)
		else:
			var k3: float = smoothstep(EYE_RIP + 0.15, EYE_REL, et)
			arm = IA_EYE_TUG.lerp(IA_EYE_BACK, k3)
			head = Vector3(-0.12, 0, 0) * k3
	else:
		ef = maxf(ef - get_process_delta_time(), 0.0)
		a["ey_f"] = ef
		var k4: float = 1.0 - ef / 0.3
		arm = IA_EYE_BACK.lerp(IA_EYE_THROW, smoothstep(0.0, 0.5, k4))
		head = Vector3(0.15, 0, 0) * sin(k4 * PI)
	sk.set_bone_pose_rotation(5, Quaternion.from_euler(arm))
	sk.set_bone_pose_rotation(1, Quaternion.from_euler(head))


func _ss01(x: float) -> float:
	return smoothstep(0.0, 1.0, clamp(x, 0.0, 1.0))


## Gigantes que asoman por un lado de la regla (cabeza y brazos) y dan un manotazo en esa
## mitad de la pista: avisan con una zona roja; o te apartas o lo tumbas a tiros antes.
func _place_giants() -> void:
	if level < 3:
		return
	var n: int = mini(1 + (level - 3) / 3, 3)
	for k in n:
		var z: float = -level_len * lerp(0.35, 0.86, (float(k) + xrng.randf_range(0.15, 0.85)) / float(n))
		giants.append({"z": z, "side": -1.0 if xrng.randf() < 0.5 else 1.0, "look": _giant_look(k),
			"state": 0, "t": 0.0, "pos": Vector3.ZERO, "dead": false, "hp": 1.0, "max": 1.0, "r": 1.3, "giant": true,
			"squash": 0.0, "flash": 0.0})


## Cada rincón de la casa tiene su gigante (ronda 10): en el cuarto, oso o muñeca; en el
## arenero, un cangrejo; en la ciudad, un robot de piezas; en la selva, un gorila.
## Tanda 4: en la playa, un pulpo; en la montaña de cojines, un dragón de peluche; en el
## jardín, un topo minero; en el espacio, un marciano (scripts/gigantes_nuevos.gd).
const GIANT_LOOKS := {"arenero": "cangrejo", "ciudad": "robot", "selva": "gorila",
	"playa": "pulpo", "cojines": "dragon", "jardin": "topo", "espacio": "marciano", "hamburgueseria": "hamburguesa",
	"hospital": "momia", "libreria": "libro", "cine": "palomitas", "despacho": "grapadora",
	"castillo": "caballero", "barco": "capitan", "volcan": "trex", "polo": "muneco_nieve",
	"hielo": "yeti", "caverna": "murcielago", "fondo_marino": "tiburon",
	"cocina": "tostadora", "feria": "payaso_feria", "encantada": "calabaza", "fabrica": "grua",
	"bano": "vater"}
# escala de la malla y altura del modelo (para que asome lo mismo por el borde de la pista)
const GIANT_FIT := {"oso": [10.0, 1.55], "muneca": [8.8, 1.85], "cangrejo": [10.5, 1.05], "robot": [9.0, 1.6], "gorila": [9.5, 1.55],
	"pulpo": [10.0, 1.3], "dragon": [9.5, 1.6], "topo": [10.0, 1.5], "marciano": [9.0, 1.7], "hamburguesa": [10.0, 1.45],
	"momia": [9.5, 1.55], "libro": [9.5, 1.5], "palomitas": [9.5, 1.6], "grapadora": [10.0, 1.45],
	"caballero": [9.5, 1.6], "capitan": [9.5, 1.6], "trex": [9.5, 1.55], "muneco_nieve": [8.6, 2.0],
	"yeti": [9.5, 1.7], "murcielago": [9.5, 1.75], "tiburon": [9.5, 1.65],
	"tostadora": [10.0, 1.45], "payaso_feria": [9.5, 1.7], "calabaza": [9.5, 1.6], "grua": [9.5, 1.6],
	"vater": [9.5, 1.55]}


func _giant_look(k: int) -> String:
	if GIANT_LOOKS.has(theme):
		return GIANT_LOOKS[theme]
	return "muneca" if (k + level) % 2 == 1 else "oso"


func _step_giants(delta: float) -> void:
	for g in giants:
		var st: int = g["state"]
		if st == 3:
			continue
		var gz: float = g["z"]
		if st == 0:
			if squad_z - gz < 12.5 and squad_z - gz > 0.0 and state == State.RUN:
				_giant_rise(g)
			continue
		g["t"] = float(g["t"]) + delta
		var tt: float = g["t"]
		var side: float = g["side"]
		var node: Node3D = g["node"]
		var rig: Dictionary = g["rig"]
		var arms: Array = rig["arms"]
		var hide_y: float = float(g["peek_y"]) - 15.0
		var zone: MeshInstance3D = g["zone"]
		if st == 1:
			# asoma (0–0,7 s), levanta los brazos (hasta 1,45 s) y golpea
			var up: float = ease(clamp(tt / 0.7, 0.0, 1.0), 0.4)
			node.position.y = lerp(hide_y, float(g["peek_y"]), up)
			var wind: float = clamp((tt - 0.5) / 0.9, 0.0, 1.0)
			var brace := smoothstep(0.0, 1.0, wind)
			node.rotation.z = -side * 0.09 * brace
			(rig["hip"] as Node3D).rotation.x = -0.12 * brace
			for i in 2:
				var a: Node3D = arms[i]
				a.rotation.x = lerp(-1.6, -3.0, wind) + sin(t * 20.0 + i) * 0.05
				a.rotation.z = (-1.0 if i == 0 else 1.0) * 0.25
			(rig["jaw"] as Node3D).rotation.x = 0.5 + 0.4 * wind
			(rig["neck"] as Node3D).rotation.x = -0.3 * wind
			zone.transparency = 0.75 - 0.45 * (0.5 + 0.5 * sin(tt * (10.0 + 14.0 * wind)))
			if tt >= 1.45:
				g["state"] = 2
				g["t"] = 0.0
		elif st == 2:
			# manotazo: los brazos caen sobre la pista; al llegar, mata a los que estén en la zona
			var k: float = clamp(tt / 0.14, 0.0, 1.0)
			var recovery := 1.0 - smoothstep(0.20, 0.68, tt)
			node.rotation.z = side * lerpf(-0.09, 0.15, k * k) * recovery
			(rig["hip"] as Node3D).rotation.x = lerpf(-0.12, 0.20, k * k) * recovery
			for i in 2:
				(arms[i] as Node3D).rotation.x = lerpf(-1.5, lerpf(-3.0, -0.75, k * k), recovery)
			if not g.get("hit", false) and k >= 1.0:
				g["hit"] = true
				_giant_hit(g)
			zone.transparency = clamp(0.3 + tt * 1.5, 0.0, 1.0)
			if tt > 1.0:
				var down: float = clamp((tt - 1.0) / 0.8, 0.0, 1.0)
				node.position.y = lerp(float(g["peek_y"]), hide_y, down * down)
				if down >= 1.0:
					_giant_free(g)
		elif st == 4:
			# tumbado a tiros antes del golpe: se hunde y no golpea
			var down2: float = clamp(tt / 0.7, 0.0, 1.0)
			node.position.y = lerp(float(g["sink_from"]), hide_y, down2 * down2)
			node.rotation.z = side * 0.4 * down2
			for i in 2:
				(arms[i] as Node3D).rotation.x = lerp((arms[i] as Node3D).rotation.x, 0.4, min(delta * 4.0, 1.0))
			if down2 >= 1.0:
				_giant_free(g)
		# destello al recibir disparos
		var fl: float = max(float(g["flash"]) - delta * 8.0, 0.0)
		if fl > 0.0 or fl != float(g["flash"]):
			for mi in rig["meshes"]:
				(mi as MeshInstance3D).set_instance_shader_parameter("flash", fl * 0.08)
		g["flash"] = fl


func _giant_rise(g: Dictionary) -> void:
	# con el tanque o el súper soldado en marcha, el gigante va a por él: sale por su lado y
	# golpea donde estará al caer el manotazo (ronda 10)
	var prey: Dictionary = _swat_target()
	if not prey.is_empty():
		var px: float = (prey["pos"] as Vector3).x
		if absf(px) > 0.3:
			g["side"] = signf(px)
		g["z"] = (prey["pos"] as Vector3).z - RUN_SPEED * march * 1.55
		g["prey"] = true
	var side: float = g["side"]
	var gz: float = g["z"]
	var rig: Dictionary
	match String(g["look"]):
		"muneca":
			rig = MeshKit.toon_doll_rig()
		"cangrejo":
			rig = MeshKit.toon_crab_rig()
		"robot":
			rig = MeshKit.toon_robot_rig()
		"gorila":
			rig = MeshKit.toon_gorilla_rig()
		"pulpo":
			rig = GigantesNuevos.pulpo_rig()
		"dragon":
			rig = GigantesNuevos.dragon_rig()
		"topo":
			rig = GigantesNuevos.topo_rig()
		"marciano":
			rig = GigantesNuevos.marciano_rig()
		"hamburguesa":
			rig = GigantesNuevos.hamburguesa_rig()
		"momia":
			rig = GigantesNuevos.momia_rig()
		"libro":
			rig = GigantesNuevos.libro_rig()
		"palomitas":
			rig = GigantesNuevos.palomitas_rig()
		"grapadora":
			rig = GigantesNuevos.grapadora_rig()
		"caballero", "capitan", "trex", "muneco_nieve":
			rig = GigantesTanda7.rig(String(g["look"]))
		"yeti":
			rig = GigantesExtremos.yeti_rig()
		"murcielago":
			rig = GigantesExtremos.murcielago_rig()
		"tiburon":
			rig = GigantesExtremos.tiburon_rig()
		"tostadora", "payaso_feria", "calabaza", "grua":
			rig = GigantesTanda6.rig(String(g["look"]))
		"vater":
			rig = GigantesBano.rig("vater")
		_:
			rig = MeshKit.toon_bear_rig(2)
	var node: Node3D = rig["root"]
	var fit: Array = GIANT_FIT.get(String(g["look"]), [10.0, 1.55])
	var sc: float = float(fit[0])
	node.scale = Vector3.ONE * sc
	# de pie en el suelo del rincón, junto a la pista, mirando a la pista y un poco a la cámara
	g["peek_y"] = 7.0 - float(fit[1]) * sc
	node.position = Vector3(side * (TRACK_HALF + 1.8), float(g["peek_y"]) - 15.0, gz - 1.5)
	node.rotation.y = -side * 0.75
	level_root.add_child(node)
	g["node"] = node
	g["rig"] = rig
	# Los modelos procedurales del flanco también se usan para los manotazos rápidos.
	var material_detail := 1.0
	match String(g["look"]):
		"oso":
			material_detail = 0.0
		"robot", "grapadora", "caballero", "tostadora", "grua", "vater":
			material_detail = 2.0
	if material_detail > 0.0:
		for mesh in rig["meshes"]:
			(mesh as MeshInstance3D).set_instance_shader_parameter("surface_detail", material_detail)
	# zona roja: la mitad de la pista donde caerá el golpe
	var zone := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(TRACK_HALF + 0.2, 6.0)
	zone.mesh = pm
	if giant_mat == null:
		giant_mat = StandardMaterial3D.new()
		giant_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		giant_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		giant_mat.albedo_color = Color(1.0, 0.12, 0.1, 0.55)
	zone.material_override = giant_mat
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.transparency = 0.6
	level_root.add_child(zone)
	zone.position = Vector3(side * (TRACK_HALF * 0.5 + 0.1), 0.08, gz)
	# Pablo pidió quitar la zona roja: el aviso es el propio gigante levantando los brazos
	zone.visible = false
	g["zone"] = zone
	g["state"] = 1
	g["t"] = 0.0
	# se le puede tumbar a tiros antes del golpe (sus manos están en el borde de la pista)
	g["pos"] = Vector3(side * (TRACK_HALF - 0.9), 0.0, gz)
	g["hp"] = max(dps() * float(DIFF[_dl()]["giant_t"]), 6.0)
	# a por el tanque o el súper soldado aguanta más: si no, el propio especial lo tumba
	# siempre antes del manotazo
	if g.get("prey", false):
		g["hp"] = float(g["hp"]) * 2.2
	g["max"] = g["hp"]
	# cada gigante con su voz: el robot chirría y retumba, el gorila ruge más grave (ronda 13:
	# sin bajar de 0,7 de tono, que en el móvil los graves hacían vibrar el altavoz)
	match String(g["look"]):
		"robot":
			sfx.play("rugido", -3.0, 0.7)
			sfx.play("clac", 3.0, 0.55)
		"gorila":
			sfx.play("rugido", 0.0, 0.75)
		"cangrejo", "pulpo":
			sfx.play("rugido", 0.0, 1.05)
		"marciano":
			sfx.play("rugido", -2.0, 1.15)
			sfx.play("clac", 0.0, 1.4)
		"dragon", "topo":
			sfx.play("rugido", 0.0, 0.85)
		"hamburguesa":
			sfx.play("rugido", 0.0, 0.95)
			sfx.play("clac", -2.0, 0.8)
		"momia", "palomitas":
			sfx.play("rugido", 0.0, 0.8)
		"yeti":
			sfx.play("rugido", 1.0, 0.78)
		"murcielago":
			sfx.play("rugido", -1.0, 1.25)
			sfx.play("clac", -3.0, 1.6)
		"tiburon":
			sfx.play("rugido", 0.0, 0.85)
			sfx.play("clac", 0.0, 0.75)
		"libro", "grapadora":
			sfx.play("rugido", 0.0, 0.9)
			sfx.play("clac", -1.0, 0.7 if String(g["look"]) == "libro" else 1.2)
		"caballero":
			sfx.play("rugido", 0.0, 0.8)
			sfx.play("clac", 0.0, 0.6)
		"capitan":
			sfx.play("rugido", 0.0, 0.78)
		"trex":
			sfx.play("rugido", 2.0, 0.72)
			sfx.play("roar", -2.0, 0.85)
		"muneco_nieve":
			sfx.play("rugido", 0.0, 0.95)
		"tostadora":
			# ¡clinc! y escupe tostadas quemadas por encima de la pista
			sfx.play("clac", 2.0, 1.3)
			sfx.play("rugido", -2.0, 1.0)
			Fx.confetti(level_root, Vector3(side * (TRACK_HALF + 1.0), 6.0, gz - 1.5), Color("#8A5A2A"), 18, 1.4)
		"payaso_feria":
			sfx.play("rugido", 0.0, 1.1)
			sfx.play("roar", -4.0, 1.4)
		"calabaza":
			sfx.play("rugido", 0.0, 0.78)
		"grua":
			sfx.play("clac", 2.0, 0.6)
			sfx.play("rugido", -3.0, 0.75)
		"vater":
			# ¡clonc! de la tapa, gárgaras y salpicón de agua verde por encima de la pista
			sfx.play("clac", 2.0, 0.85)
			sfx.play("rugido", -1.0, 1.15)
			Fx.confetti(level_root, Vector3(side * (TRACK_HALF + 1.0), 6.0, gz - 1.5), Color("#8EE03A"), 22, 1.4)
		_:
			sfx.play("rugido", 0.0, 0.72)
	sfx.say("gigante", 2)
	Fx.smoke(level_root, Vector3(side * (TRACK_HALF + 1.5), 0.5, gz), 14)
	shake = max(shake, 0.35)
	_vibrate(60)
	var sp: Vector2 = _screen(Vector3(side * TRACK_HALF * 0.5, 1.5, gz))
	if sp.x >= 0.0:
		hud.float_text("¡CUIDADO!", sp, Hud.C_LOSS, Hud.F_H2, 80.0)


func _giant_hit(g: Dictionary) -> void:
	var side: float = g["side"]
	var gz: float = g["z"]
	var hp3 := Vector3(side * TRACK_HALF * 0.5, 0.4, gz)
	_break_road(side * TRACK_HALF * 0.5, gz, side)
	Fx.smoke(level_root, hp3, 20)
	Fx.sparks(level_root, hp3, Color("#FFB03B"), 30)
	Fx.confetti(level_root, hp3, Color("#B6FF3B"), 16)
	sfx.play("thud", 4.0, 0.55)
	sfx.play("boom", 0.0, 0.6)
	shake = max(shake, 0.7)
	_vibrate(110)
	# el tanque o el súper soldado que pille en su mitad sale volando de un manotazo
	for sp in [tank, hero, jeep]:
		if sp.is_empty() or sp.has("swat") or float(sp["life"]) <= 0.0:
			continue
		var spp: Vector3 = sp["pos"]
		if spp.x * side > -0.8 and absf(spp.z - gz) < 4.0:
			_swat_special(sp, side)
	var n: int = mini(count, offs.size())
	if n <= 0:
		return
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		var sx: float = (squad_x + o.x) * side
		if sx > 0.15 and absf(squad_z + o.z - gz) < 3.2:
			inside += 1
	var sp: Vector2 = _screen(Vector3(squad_x, 1.2, squad_z))
	if inside == 0:
		if sp.x >= 0.0 and absf(squad_z - gz) < 8.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return
	var lost: int = int(ceil(float(count) * float(inside) / float(n) * float(DIFF[_dl()]["giant_hit"])))
	var before: int = count
	count = max(count - lost, 0)
	_soldier_deaths(mini(before - count, 8))
	if sp.x >= 0.0:
		hud.float_text("-%d" % (before - count), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	sfx.voice("dolor" if lost * 5 >= before else "oh")


func _giant_beaten(g: Dictionary) -> void:
	if int(g["state"]) != 1:
		return
	g["state"] = 4
	g["t"] = 0.0
	g["sink_from"] = (g["node"] as Node3D).position.y
	(g["zone"] as MeshInstance3D).visible = false
	kills += 1
	var p: Vector3 = (g["pos"] as Vector3) + Vector3(0, 2.0, 0)
	Fx.confetti(level_root, p, MeshKit.STUFFING, 50, 1.5)
	Fx.sparks(level_root, p, Color("#B6FF3B"), 30)
	sfx.play("roar", 0.0, 0.7)
	sfx.voice("yeah")
	hud.shout_text("¡FUERA DE AQUÍ!", Color("#7DFF8A"), 64)


func _giant_free(g: Dictionary) -> void:
	g["state"] = 3
	g["dead"] = true
	(g["node"] as Node3D).queue_free()
	(g["zone"] as MeshInstance3D).queue_free()


# ------------------------------------------------------------ camino roto (ronda 12)

## Pablo: donde golpea un gigante de los lados, el camino se destroza. Estrella de grietas en
## el golpe, una grieta larga que corre hacia delante por la pista (se ve por delante del
## pelotón), socavón con las losas levantadas, cascotes que saltan y se quedan, y el borde de
## la pista que se desmorona y cae al vacío. Solo es decorado: no cambia el juego.
var road_bits: Array = []    # {node, kind, t, ...}: grietas, losas, cascotes y trozos del borde
var _crack_mats: Dictionary = {}
var rrng := RandomNumberGenerator.new()   # dado propio de los cascotes (no mueve el resto)
const ROAD_G := 22.0


func _road_look() -> Dictionary:
	match theme:
		"arenero":
			return {"top": Scenery.tex("arena_camino", 1.0 / (TRACK_HALF * 2.0), 0.95, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)),
				"under": Scenery.tex("arena", 1.0 / 7.0, 0.95, Color("#F2E2C4")), "edge": Scenery.tex("arena", 1.0 / 7.0, 0.95),
				"tint": Color(0.62, 0.47, 0.3), "dust": [Color("#E8D3A6"), Color("#CDB283"), Color("#F2E2C4")]}
		"ciudad":
			return {"top": Scenery.tex("asfalto", 1.0 / 5.0, 0.9, Color.WHITE, 1.2),
				"under": Scenery.tex("ladrillo", 1.0 / 9.6, 0.55, Color("#C9CED8")), "edge": _mat(Color("#E8344E"), 0.4),
				"tint": Color(0.8, 0.8, 0.84), "dust": [Color("#B9BCC2"), Color("#8E9198"), Color("#D5D7DB")]}
		"selva":
			return {"top": Scenery.flat_mat(Color("#E9C68E"), 0.9), "under": Scenery.flat_mat(Color("#3A2616"), 1.0),
				"edge": Scenery.flat_mat(Color("#B9CC4E"), 0.6), "tint": Color(0.55, 0.4, 0.25),
				"dust": [Color("#E9C68E"), Color("#C9A46E"), Color("#8A6A3E")]}
		"playa":
			return {"top": Scenery.tex("tablas", 1.0 / 5.4, 0.8), "under": Scenery.tex("tablas", 1.0 / 4.0, 0.85, Color("#B08A5A")),
				"edge": Scenery.flat_mat(Color("#F7F4EC"), 0.5), "tint": Color(0.45, 0.32, 0.2),
				"dust": [Color("#E8D3A6"), Color("#C9A06E"), Color("#F5E6C8")]}
		"cojines":
			return {"top": Scenery.tex("punto", 1.0 / 1.2, 0.95, Color("#FF5F6E"), 1.3), "under": Scenery.tex("punto", 1.0 / 1.6, 0.95, Color("#B9A2E8"), 1.2),
				"edge": Scenery.flat_mat(Color("#FFF1D8"), 0.9), "tint": Color(0.55, 0.3, 0.4),
				"dust": [Color("#FFF1D8"), Color("#FFB3C1"), Color("#B9A2E8")]}
		"jardin":
			return {"top": Scenery.tex("piedras", 1.0 / 6.5, 0.9), "under": Scenery.tex("tierra", 1.0 / 6.0, 0.95),
				"edge": Scenery.flat_mat(Color("#B9B3A6"), 0.8), "tint": Color(0.4, 0.32, 0.22),
				"dust": [Color("#C9B79A"), Color("#8A6A3E"), Color("#6E9E4A")]}
		"hamburgueseria":
			return {"top": Scenery.tex("formica", 1.0 / 7.0, 0.3), "under": Scenery.tex("vinilo", 1.0 / 3.2, 0.45),
				"edge": Scenery.flat_mat(Color("#DCE3EC"), 0.12), "tint": Color(0.3, 0.45, 0.45),
				"dust": [Color("#6FD6CE"), Color("#D81E33"), Color("#FFF3DA")]}
		"hospital":
			return {"top": Scenery.tex("gasa", 1.0 / 8.6, 0.95, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("colchon", 1.0 / 2.4, 0.4),
				"edge": Scenery.flat_mat(Color("#F8F8F4"), 0.9), "tint": Color(0.45, 0.6, 0.75),
				"dust": [Color("#FBFAF6"), Color("#7FC4F2"), Color("#E8E0CC")]}
		"libreria":
			return {"top": Scenery.tex("lomos", 1.0 / 8.6, 0.55, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("cantos", 1.0 / 3.0, 0.8),
				"edge": Scenery.flat_mat(Color("#E2B44C"), 0.35), "tint": Color(0.5, 0.35, 0.25),
				"dust": [Color("#F2E6C8"), Color("#8E1E2A"), Color("#E2B44C")]}
		"cine":
			return {"top": Scenery.tex("pelicula", 1.0 / 8.6, 0.5, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("terciopelo", 1.0 / 6.0, 0.8),
				"edge": Scenery.flat_mat(Color("#E2B44C"), 0.3), "tint": Color(0.3, 0.2, 0.2),
				"dust": [Color("#2A1E18"), Color("#B0122A"), Color("#FFF1C8")]}
		"bano":
			return {"top": Scenery.tex("bano_toalla", 1.0 / 8.6, 0.95, Color.WHITE, 1.4, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("bano_esmalte", 1.0 / 6.0, 0.12),
				"edge": Scenery.flat_mat(Color("#1E8EA0"), 0.9), "tint": Color(0.35, 0.5, 0.55),
				"dust": [Color("#F8F8F4"), Color("#2FB6C8"), Color("#BFEFF6")]}
		"cocina":
			return {"top": Scenery.tex("cocina_tabla", 1.0 / 8.6, 0.6, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("cocina_marmol", 1.0 / 10.0, 0.15),
				"edge": Scenery.flat_mat(Color("#C9935A"), 0.5), "tint": Color(0.5, 0.36, 0.22),
				"dust": [Color("#E8C08A"), Color("#B0824A"), Color("#F4F2EE")]}
		"feria":
			return {"top": Scenery.tex("feria_tablas", 1.0 / 8.6, 0.75, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("feria_madera", 1.0 / 7.0, 0.6),
				"edge": Scenery.flat_mat(Color("#E2B44C"), 0.3), "tint": Color(0.4, 0.22, 0.16),
				"dust": [Color("#F4E6C4"), Color("#D8283A"), Color("#B98A5A")]}
		"encantada":
			return {"top": Scenery.tex("encantada_alfombra", 1.0 / 8.6, 0.95, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("encantada_boiserie", 1.0 / 7.0, 0.55),
				"edge": Scenery.flat_mat(Color("#2A160C"), 0.5), "tint": Color(0.25, 0.14, 0.22),
				"dust": [Color("#7A2E6E"), Color("#4A3424"), Color("#8A8A90")]}
		"fabrica":
			return {"top": Scenery.tex("fabrica_cinta", 1.0 / 8.6, 0.7, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.flat_mat(Color("#1E2024"), 0.8),
				"edge": Scenery.flat_mat(Color("#5A6472"), 0.35), "tint": Color(0.2, 0.2, 0.24),
				"dust": [Color("#3A3D44"), Color("#8E959E"), Color("#F2C21A")]}
		"despacho":
			return {"top": Scenery.tex("teclado", 1.0 / 8.6, 0.5, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("folios", 1.0 / 3.0, 0.85),
				"edge": Scenery.flat_mat(Color("#2E3038"), 0.4), "tint": Color(0.4, 0.42, 0.48),
				"dust": [Color("#F6F4EE"), Color("#C8CCD6"), Color("#3A7BD5")]}
		"castillo":
			return {"top": Scenery.tex("castillo_adarve", 1.0 / 8.6, 0.9, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("castillo_muro", 1.0 / 7.0, 0.9),
				"edge": Scenery.flat_mat(Color("#C9C0AE"), 0.9), "tint": Color(0.45, 0.42, 0.38),
				"dust": [Color("#B4AA98"), Color("#8E8678"), Color("#D8CFBC")]}
		"barco":
			return {"top": Scenery.tex("barco_cubierta", 1.0 / 8.6, 0.75, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("barco_casco", 1.0 / 7.0, 0.6),
				"edge": Scenery.flat_mat(Color("#C89A5E"), 0.5), "tint": Color(0.3, 0.2, 0.14),
				"dust": [Color("#C8965E"), Color("#8A5A32"), Color("#2A2626")]}
		"volcan":
			return {"top": RinconesTanda7._rock_mat(1.0 / 8.6, true), "under": RinconesTanda7._rock_mat(1.0 / 6.0, false),
				"edge": Scenery.flat_mat(Color("#3A3236"), 0.9), "tint": Color(0.9, 0.35, 0.1),
				"dust": [Color("#3A3236"), Color("#FF6A1A"), Color("#5A4A44")]}
		"polo":
			return {"top": Scenery.tex("polo_hielo", 1.0 / 8.6, 0.15, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("polo_nieve", 1.0 / 6.0, 0.7),
				"edge": Scenery.flat_mat(Color("#F4F9FF"), 0.7), "tint": Color(0.5, 0.7, 0.9),
				"dust": [Color("#F4F9FF"), Color("#BFE6F6"), Color("#DDEEFF")]}
		"hielo":
			return {"top": Scenery.tex("hielo_pista", 1.0 / (TRACK_HALF * 2.0), 0.12, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("nieve", 1.0 / 9.0, 0.8, Color("#E4EEFA")),
				"edge": Scenery.flat_mat(Color("#F4F8FF"), 0.8), "tint": Color(0.35, 0.55, 0.8),
				"dust": [Color("#FFFFFF"), Color("#CFEFFF"), Color("#9BDDFF")]}
		"caverna":
			return {"top": Scenery.tex("vias_mina", 1.0 / (TRACK_HALF * 2.0), 0.7, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("roca_cueva", 1.0 / 9.0, 0.85),
				"edge": Scenery.flat_mat(Color("#5E3E24"), 0.8), "tint": Color(0.3, 0.25, 0.35),
				"dust": [Color("#6A5A74"), Color("#8A7A6A"), Color("#B06EFF")]}
		"fondo_marino":
			return {"top": Scenery.tex("cubierta", 1.0 / (TRACK_HALF * 2.0), 0.8, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), "under": Scenery.tex("coral_roca", 1.0 / 7.0, 0.9, Color("#D8C8C0")),
				"edge": Scenery.flat_mat(Color("#6E5A4A"), 0.8), "tint": Color(0.25, 0.4, 0.45),
				"dust": [Color("#E8D4A0"), Color("#9A7550"), Color("#FF7E8E")]}
		"espacio":
			return {"top": Scenery.tex("panel", 1.0 / 4.0, 0.4), "under": Scenery.flat_mat(Color("#2A2E44"), 0.5),
				"edge": Scenery.flat_mat(Color("#FFC21A"), 0.45), "tint": Color(0.2, 0.22, 0.3),
				"dust": [Color("#9AA3B8"), Color("#5A6078"), Color("#FFC21A")]}
	return {"top": _tex_mat("puzle", 1.0 / 4.5, 0.95), "under": _tex_mat("regla", 1.0 / 3.0, 0.35),
		"edge": _mat(Color("#E8344E"), 0.4), "tint": Color(0.5, 0.55, 0.85), "dust": [Color("#C9CCE0"), Color("#9AA0C8"), Color("#F0E6D2")]}


func _crack_mat(name: String, mode: int, tint: Color) -> ShaderMaterial:
	var key: String = name + tint.to_html()
	if not _crack_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/grieta.gdshader")
		m.set_shader_parameter("tex", load("res://assets/fx/%s.png" % name))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("mode", mode)
		m.render_priority = -2
		_crack_mats[key] = m
	return _crack_mats[key]


func _road_decal(name: String, mode: int, tint: Color, size: Vector2, pos: Vector3, yaw: float, grow_time: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := _mesh_inst(pm, _crack_mat(name, mode, tint), pos, level_root, false)
	mi.rotation.y = yaw
	mi.set_instance_shader_parameter("grow", 0.0 if grow_time > 0.0 else 1.2)
	mi.set_instance_shader_parameter("fade", 1.0)
	road_bits.append({"node": mi, "kind": "decal", "t": 0.0, "grow": grow_time, "z": pos.z})


func _break_road(x0: float, gz: float, side: float) -> void:
	var lk: Dictionary = _road_look()
	var tint: Color = lk["tint"]
	var c := Vector3(x0, 0.0, gz)
	# grietas: estrella en el golpe, socavón y una grieta larga que corre hacia delante
	_road_decal("socavon", 2, Color(1, 1, 1).lerp(tint, 0.4), Vector2(3.8, 3.8), Vector3(x0, 0.036, gz), rrng.randf_range(-0.3, 0.3), 0.18)
	_road_decal("grieta_estrella", 0, tint, Vector2(5.0, 5.0), Vector3(x0 - side * 0.3, 0.041, gz), rrng.randf() * TAU, 0.3)
	var x1: float = clamp(-side * rrng.randf_range(0.3, 1.6), -TRACK_HALF + 1.6, TRACK_HALF - 1.6)
	var dx: float = x1 - x0
	var flen: float = 24.0
	var yaw: float = atan2(-dx, flen)
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	_road_decal("grieta_larga", 1, tint, Vector2(3.6, flen), Vector3(x0, 0.043, gz) + dir * (flen * 0.5 + 0.6), yaw, 0.55)
	# borde de la pista roto: muesca oscura
	_road_decal("socavon", 2, Color(1, 1, 1).lerp(tint, 0.4), Vector2(1.8, 3.6), Vector3(side * (TRACK_HALF - 0.1), 0.08, gz + rrng.randf_range(-0.6, 0.6)), 0.0, 0.12)
	# losas levantadas alrededor del socavón (el centro se hunde, los bordes se alzan)
	var top: Material = lk["top"]
	var under: Material = lk["under"]
	var n_slab: int = 7
	for k in n_slab:
		var a: float = TAU * (float(k) + rrng.randf_range(-0.25, 0.25)) / float(n_slab)
		var rad: float = rrng.randf_range(1.55, 1.95)
		var p: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * rad
		if absf(p.x) > TRACK_HALF - 0.35:
			continue
		var bm := BoxMesh.new()
		var d: float = rrng.randf_range(0.85, 1.25)
		bm.size = Vector3(rrng.randf_range(1.0, 1.5), 0.2, d)
		var mi := _mesh_inst(bm, top, Vector3(p.x, -0.05, p.z), level_root, false)
		var yawk: float = atan2(cos(a), sin(a))
		mi.rotation = Vector3(0.0, yawk, 0.0)
		var tilt: float = rrng.randf_range(0.35, 0.62)
		road_bits.append({"node": mi, "kind": "slab", "t": 0.0, "z": p.z, "yaw": yawk, "tilt": -tilt,
			"y1": sin(tilt) * d * 0.42 - 0.02, "roll": rrng.randf_range(-0.12, 0.12)})
	# cascotes que saltan: de la superficie y de lo de debajo; los que caen en la pista se quedan
	for k in 16:
		var bm2 := BoxMesh.new()
		var sz: float = rrng.randf_range(0.22, 0.55)
		bm2.size = Vector3(sz * rrng.randf_range(0.8, 1.6), sz * rrng.randf_range(0.35, 0.7), sz)
		var mi2 := _mesh_inst(bm2, top if k % 3 != 2 else under, c + Vector3(rrng.randf_range(-0.6, 0.6), 0.25, rrng.randf_range(-0.6, 0.6)), level_root, k % 4 == 0)
		var ang: float = rrng.randf() * TAU
		var hs: float = rrng.randf_range(1.2, 4.6)
		road_bits.append({"node": mi2, "kind": "chunk", "t": 0.0, "z": gz, "half": bm2.size.y * 0.5,
			"vel": Vector3(cos(ang) * hs, rrng.randf_range(7.0, 12.5), sin(ang) * hs - 1.5),
			"spin": Vector3(rrng.randf_range(-12, 12), rrng.randf_range(-8, 8), rrng.randf_range(-12, 12)), "bounced": false})
	# el borde se desmorona: trozos del borde y de la pista caen al vacío por su lado
	for k in 5:
		var bm3 := BoxMesh.new()
		var on_edge: bool = k < 3
		bm3.size = Vector3(0.5, 0.3, rrng.randf_range(0.8, 1.3)) if on_edge else Vector3(rrng.randf_range(0.8, 1.2), 0.22, rrng.randf_range(0.9, 1.4))
		var ex: float = side * (TRACK_HALF + 0.3 if on_edge else TRACK_HALF - 0.4)
		var mi3 := _mesh_inst(bm3, lk["edge"] if on_edge else top, Vector3(ex, 0.02, gz + rrng.randf_range(-1.8, 1.8)), level_root, true)
		road_bits.append({"node": mi3, "kind": "fall", "t": -rrng.randf_range(0.05, 0.35), "z": gz,
			"vel": Vector3(side * rrng.randf_range(0.8, 2.2), rrng.randf_range(0.5, 2.5), rrng.randf_range(-0.5, 0.5)),
			"spin": Vector3(rrng.randf_range(-3, 3), 0.0, -side * rrng.randf_range(2.0, 5.0))})
	# polvo del rincón
	var dust: Array = lk["dust"]
	fx.emit(c + Vector3(0, 0.3, 0), Fx.K_PUFF, dust, 22, 2.0, 6.5, 0.9, -1.5, 0.35, 1.3, 2.5)
	fx.emit(Vector3(side * TRACK_HALF, 0.2, gz), Fx.K_PUFF, dust, 12, 1.0, 3.5, 1.1, 2.0, 0.0, 1.1, 2.0)
	sfx.play("derrumbe", 2.0, rrng.randf_range(0.92, 1.05))


func _step_road(delta: float) -> void:
	if road_bits.is_empty():
		return
	var cz: float = cam.position.z
	var i: int = road_bits.size() - 1
	while i >= 0:
		var b: Dictionary = road_bits[i]
		var node: Node3D = b["node"]
		b["t"] = float(b["t"]) + delta
		var tt: float = b["t"]
		var gone: bool = float(b["z"]) > cz + 6.0
		match String(b["kind"]):
			"decal":
				var gt: float = b["grow"]
				if gt > 0.0 and tt <= gt + delta:
					(node as GeometryInstance3D).set_instance_shader_parameter("grow", 1.2 * ease(clamp(tt / gt, 0.0, 1.0), 0.45))
			"slab":
				# la losa se levanta de golpe (con rebote) y se queda inclinada
				var u: float = clamp(tt / 0.28, 0.0, 1.0)
				var k: float = 1.0 + 0.25 * sin(u * PI) * (1.0 - u) if u < 1.0 else 1.0
				k *= ease(u, 0.4)
				node.position.y = lerp(-0.05, float(b["y1"]), k)
				node.rotation = Vector3(float(b["tilt"]) * k, float(b["yaw"]), float(b["roll"]) * k)
				if u >= 1.0:
					b["kind"] = "still"
			"chunk":
				if b.has("vel"):
					var v: Vector3 = b["vel"]
					v.y -= ROAD_G * delta
					var p: Vector3 = node.position + v * delta
					node.rotation += (b["spin"] as Vector3) * delta
					var half: float = b["half"]
					if p.y < half + 0.03 and absf(p.x) < TRACK_HALF + 0.3 and v.y < 0.0:
						if not b["bounced"] and v.y < -3.0:
							b["bounced"] = true
							v = Vector3(v.x * 0.45, -v.y * 0.28, v.z * 0.45)
							b["spin"] = (b["spin"] as Vector3) * 0.4
							p.y = half + 0.03
						else:
							# se queda tirado en la pista, plano
							p.y = half + 0.02
							node.rotation = Vector3(0.0, node.rotation.y, 0.0)
							b.erase("vel")
					b["vel"] = v
					node.position = p
					if p.y < -BRIDGE_H - 1.0:
						gone = true
			"fall":
				if tt > 0.0:
					var v2: Vector3 = b["vel"]
					v2.y -= ROAD_G * delta
					b["vel"] = v2
					node.position += v2 * delta
					node.rotation += (b["spin"] as Vector3) * delta
					if node.position.y < -BRIDGE_H - 1.0:
						gone = true
		if gone:
			node.queue_free()
			road_bits.remove_at(i)
		i -= 1


# ------------------------------------------------------------ canto de marcha (ronda 10)

## En los tramos tranquilos (sin peluches cerca ni nada cayendo del cielo) el pelotón canta
## una cadencia de llamada y respuesta; en cuanto asoma el enemigo se corta.
var _tension_now: float = 0.0
var _calm_t: float = 0.0
var _chant_cd: float = 6.0


func _calm_now(sky_only: bool = false) -> bool:
	if (_tension_now > 0.01 and not sky_only) or not planes.is_empty() or not dives.is_empty() or not balloons.is_empty() or not sky_drops.is_empty() or not rollers.is_empty():
		return false
	for g in giants:
		if int(g["state"]) == 1 or int(g["state"]) == 2:
			return false
	return true


func _step_chant(delta: float) -> void:
	if state != State.RUN:
		if sfx.chant_playing():
			sfx.chant_stop()
		return
	var calm: bool = _calm_now()
	_calm_t = _calm_t + delta if calm else 0.0
	if sfx.chant_playing():
		# ronda 12: el verso (unos 6 s) baja de volumen cuando se acerca la horda y solo se
		# corta con el enemigo ya encima (a unos 7 m) o con algo cayendo del cielo; antes se
		# cortaba a 16 m y casi nunca se oía entero
		sfx.chant_duck(clamp((_tension_now - 0.4) / 0.45, 0.0, 1.0))
		if _tension_now > 0.85 or not _calm_now(true):
			sfx.chant_stop()
			_chant_cd = 3.0
			if OS.has_environment("CA_DEBUG"):
				print("  canto cortado t=", snappedf(t, 0.1))
		return
	_chant_cd -= delta
	if _calm_t > 0.7 and _chant_cd <= 0.0 and sfx.chant_start():
		_chant_cd = 7.0   # ronda 13: arenga o cántico, con respiro entre medias; si no, cansan
		if OS.has_environment("CA_DEBUG"):
			print("  canto t=", snappedf(t, 0.1), " z=", int(squad_z))


# ------------------------------------------------------------ ataques del cielo (ronda 10)

## El enemigo también ataca desde arriba (a Pablo le encantó el misil y pidió algo así para
## los peluches). Dos sucesos, colocados con su propio dado (srng) para no mover el trazado:
## - Avión de juguete pilotado por un oso: cruza la pista de lado y suelta osos hechos bola
##   en una fila con un hueco; un círculo rojo avisa de dónde caen. Aplastan a los soldados
##   que pillen dentro y se levantan como zombis. En los niveles altos da varias pasadas.
## - Globo gigante de colores con un oso en la cesta: baja flotando delante del pelotón.
##   A tiros se revienta (la cesta cae y el oso no se levanta); si toca el suelo salen osos.
const PLANE_Y := 4.4
const PLANE_SPEED := 15.0
const PLANE_SC := 2.1
const SKY_ROW_AHEAD := 12.5   # la fila de osos cae a esta distancia por delante del pelotón
# ronda 12 (idea de Pablo): algunas pasadas sueltan los osos mucho más adelante y llegan
# rodando por la pista; se esquivan cambiando de carril o se revientan a tiros
const ROLL_AHEAD := 34.0
const ROLL_SPEED := 6.5
const ROLL_SC := 1.0   # al tocar el suelo crece un poco (de lejos se leía pequeño)
const ROLL_HP := [0.23, 0.3, 0.4, 0.5, 0.56]   # vida en segundos de fuego de todo el pelotón
const DROP_FALL := 0.62
const BALL_SC := 0.8
const BALLOON_SC := 1.5
const BALLOON_TIME := 6.5

var srng := RandomNumberGenerator.new()   # dado propio de los ataques del cielo
var sky: Array = []          # sucesos por llegar: {"kind", "z", "done"}
var planes: Array = []       # aviones en vuelo
var dives: Array = []        # avionetas en picado hacia la cámara (ronda 11)
var sky_drops: Array = []    # osos bola avisados o cayendo
var balloons: Array = []     # globos (también son blancos)
var rollers: Array = []      # osos bola que ruedan por la pista hacia el pelotón (ronda 12)
var _roll_shout: bool = false
var warn_edge_mat: StandardMaterial3D
var sky_shadow_mat: StandardMaterial3D


func _place_sky() -> void:
	sky.clear()
	planes.clear()
	dives.clear()
	sky_drops.clear()
	balloons.clear()
	rollers.clear()
	_roll_shout = false
	if level < 2:
		return
	var evs: Array = []
	for k in (1 if level < 6 else 2):
		evs.append("carga" if Dioramas.PAYLOADS.has(theme) and k == 0 else "avion")
	for k in (0 if level < 3 else (1 if level < 7 else 2)):
		evs.append("globo")
	# avioneta en picado (ronda 11): una desde el nivel 2 y dos desde el 8
	for k in (1 if level < 8 else 2):
		evs.append("picado")
	for i in range(evs.size() - 1, 0, -1):
		var j: int = srng.randi_range(0, i)
		var tmp: String = evs[i]
		evs[i] = evs[j]
		evs[j] = tmp
	var n: int = evs.size()
	for k in n:
		var z: float = -level_len * lerp(0.2, 0.8, (float(k) + srng.randf_range(0.25, 0.75)) / float(n))
		# lejos de los gigantes de los lados: dos sustos a la vez no se leen
		for g in giants:
			if absf(z - float(g["z"])) < 22.0:
				z += 26.0 if z + 26.0 < -30.0 else -26.0
		sky.append({"kind": evs[k], "z": z, "done": false})


func _step_sky(delta: float) -> void:
	if state == State.RUN:
		for ev in sky:
			if not ev["done"] and squad_z <= float(ev["z"]):
				ev["done"] = true
				if OS.has_environment("CA_DEBUG"):
					print("CIELO ", ev["kind"], " nivel=", level, " t=", snappedf(t, 0.1), " pelotón=", count, " z=", int(squad_z))
				if ev["kind"] == "carga":
					_throw_payload(Dioramas.PAYLOADS[theme][srng.randi_range(0, 1)])
				elif ev["kind"] == "avion":
					_launch_plane()
				elif ev["kind"] == "picado":
					_launch_dive()
				else:
					_launch_balloon()
	_step_planes(delta)
	_step_dives(delta)
	_step_sky_drops(delta)
	_step_rollers(delta)
	_step_balloons(delta)


## Círculo rojo de aviso en el suelo, con un borde que se ve por encima del pelotón
func _warn_ring(c: Vector3, rad: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = 0.04
	cm.radial_segments = 36
	ring.mesh = cm
	if giant_mat == null:
		giant_mat = StandardMaterial3D.new()
		giant_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		giant_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		giant_mat.albedo_color = Color(1.0, 0.12, 0.1, 0.38)
	ring.material_override = giant_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var edge := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad - 0.3
	tm.outer_radius = rad
	tm.rings = 48
	tm.ring_segments = 6
	edge.mesh = tm
	if warn_edge_mat == null:
		warn_edge_mat = StandardMaterial3D.new()
		warn_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		warn_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		warn_edge_mat.albedo_color = Color(1.0, 0.1, 0.08, 0.9)
		warn_edge_mat.no_depth_test = true
		warn_edge_mat.render_priority = 8
	edge.material_override = warn_edge_mat
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(edge)
	level_root.add_child(ring)
	ring.position = c
	return ring


## Cuántos soldados quedan dentro de un círculo y cuántos se pierden (parte de sky_hit)
func _crush_in_circle(c: Vector3, rad: float, hit: float) -> int:
	var n: int = mini(count, offs.size())
	if n <= 0:
		return 0
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		if Vector2(squad_x + o.x - c.x, squad_z + o.z - c.z).length() < rad:
			inside += 1
	if inside == 0:
		return 0
	var lost: int = int(ceil(float(count) * float(inside) / float(n) * hit))
	var before: int = count
	count = max(count - lost, 0)
	_soldier_deaths(mini(before - count, 8))
	sfx.voice("dolor" if lost * 5 >= before else "oh")
	return before - count


# ---- avión de juguete

## Avioneta de juguete con su hélice y el oso piloto (la usan el avión y el picado)
func _plane_node() -> Dictionary:
	var m: Dictionary = MeshKit.toy_plane()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = m["body"]
	node.add_child(body)
	var prop := MeshInstance3D.new()
	prop.mesh = m["prop"]
	prop.position = m["prop_at"]
	node.add_child(prop)
	var pilot := MeshInstance3D.new()
	pilot.mesh = m["pilot"]
	pilot.position = m["pilot_at"]
	node.add_child(pilot)
	node.scale = Vector3.ONE * PLANE_SC
	node.visible = false
	level_root.add_child(node)
	return {"node": node, "prop": prop, "pilot": pilot}


func _launch_plane() -> void:
	var pn: Dictionary = _plane_node()
	var node: Node3D = pn["node"]
	var prop: Node3D = pn["prop"]
	var pilot: Node3D = pn["pilot"]
	var passes: int = 1 if level < 6 else 2
	var pl := {"node": node, "prop": prop, "pilot": pilot, "t": 0.0, "pass": 0, "passes": passes,
		"dir": -1.0 if srng.randf() < 0.5 else 1.0, "row": [], "x": 0.0, "z": 0.0}
	planes.append(pl)
	_plane_row(pl)
	hud.shout_text("¡AVIÓN ENEMIGO!", Color("#FF5A4E"), 64)
	sfx.say("avion", 2)


## Una pasada: dos osos bola en dos de los tres carriles; el hueco nunca es el carril donde
## está ahora el pelotón (hay que moverse). Los círculos salen antes que el avión.
func _plane_row(pl: Dictionary) -> void:
	var lanes: Array = [-2.65, 0.0, 2.65]
	var near: int = 0
	for li in 3:
		if absf(squad_x - float(lanes[li])) < absf(squad_x - float(lanes[near])):
			near = li
	var others: Array = []
	for li in 3:
		if li != near:
			others.append(li)
	var gap: int = others[srng.randi_range(0, 1)]
	# con un pelotón pequeño, un solo oso por pasada (el pelotón entero no cabe por el hueco
	# y las pérdidas se encadenan)
	var single: int = -1
	if count < 25:
		single = others[0] if others[1] == gap else others[1]
		single = near if srng.randf() < 0.5 else single
	# la mitad de las pasadas (desde el nivel 3) sueltan los osos lejos y llegan rodando
	var roll: bool = level >= 3 and srng.randf() < 0.5
	var z: float = squad_z - (ROLL_AHEAD if roll else SKY_ROW_AHEAD)
	var rad: float = [1.35, 1.45, 1.6, 1.7, 1.8][_dl()]
	var row: Array = []
	for li in 3:
		if li == gap or (single >= 0 and li != single):
			continue
		var x: float = float(lanes[li]) + srng.randf_range(-0.25, 0.25)
		var dr := {"x": x, "z": z, "rad": rad, "state": 0, "t": 0.0, "roll": roll}
		if not roll:
			dr["ring"] = _warn_ring(Vector3(x, 0.1, z), rad)
		sky_drops.append(dr)
		row.append(dr)
	pl["row"] = row
	pl["z"] = z
	pl["t"] = -0.55
	pl["x"] = -float(pl["dir"]) * 9.5


func _step_planes(delta: float) -> void:
	var i: int = planes.size() - 1
	while i >= 0:
		var pl: Dictionary = planes[i]
		pl["t"] = float(pl["t"]) + delta
		var node: Node3D = pl["node"]
		var dir: float = pl["dir"]
		(pl["prop"] as Node3D).rotation.z += delta * 45.0
		if float(pl["t"]) < 0.0:
			i -= 1
			continue
		if not node.visible:
			node.visible = true
			sfx.play("avion", 2.0, visual_rng.randf_range(0.95, 1.05))
		var x: float = float(pl["x"]) + dir * PLANE_SPEED * delta
		pl["x"] = x
		node.position = Vector3(x, PLANE_Y + sin(t * 3.0) * 0.15, float(pl["z"]))
		node.rotation = Vector3(0.0, -PI * 0.5 * dir, sin(t * 2.5) * 0.12)
		# el piloto mira al pelotón
		var pilot: Node3D = pl["pilot"]
		pilot.rotation = Vector3(-0.35, -PI * 0.5 * dir, 0.0)
		for dr in pl["row"]:
			if int(dr["state"]) == 0 and (x - float(dr["x"])) * dir > -1.3:
				_release_ball(dr, node.position + Vector3(0, -0.7, 0))
		if absf(x) > 9.6 and x * dir > 0.0:
			pl["pass"] = int(pl["pass"]) + 1
			node.visible = false
			if int(pl["pass"]) < int(pl["passes"]) and state == State.RUN:
				pl["dir"] = -dir
				_plane_row(pl)
				pl["t"] = -0.9
			else:
				node.queue_free()
				planes.remove_at(i)
		i -= 1


func _throw_payload(kind: String, origin := Vector3.ZERO) -> void:
	var target := Vector3(clampf(squad_x, -2.6, 2.6), 0.1, squad_z - 10.0)
	var dr := {"x": target.x, "z": target.z, "rad": 1.55, "payload": kind, "roll": false,
		"ring": _warn_ring(target, 1.55), "duration": 1.65}
	sky_drops.append(dr)
	_release_ball(dr, target + Vector3(0, 17, -2) if origin == Vector3.ZERO else origin)


func _release_ball(dr: Dictionary, from: Vector3) -> void:
	var bn := MeshInstance3D.new()
	if dr.has("payload"):
		var kind: String = dr["payload"]
		bn.mesh = Scenery.cached("carga_" + kind, func() -> Mesh: return Dioramas.falling_mesh(kind))
	else:
		bn.mesh = MeshKit.bear_ball()
	bn.scale = Vector3.ONE * BALL_SC
	level_root.add_child(bn)
	bn.position = from
	dr["node"] = bn
	dr["from"] = from
	dr["state"] = 1
	dr["t"] = 0.0
	sfx.play("silbido", -4.0, visual_rng.randf_range(0.9, 1.1), 0.1)


func _step_sky_drops(delta: float) -> void:
	if giant_mat != null and not sky_drops.is_empty():
		giant_mat.albedo_color.a = 0.3 + 0.25 * absf(sin(t * 9.0))
	var i: int = sky_drops.size() - 1
	while i >= 0:
		var dr: Dictionary = sky_drops[i]
		if dr.has("ring"):
			(dr["ring"] as Node3D).scale = Vector3.ONE * (1.0 + sin(t * 16.0) * 0.04)
		if int(dr["state"]) == 1:
			dr["t"] = float(dr["t"]) + delta
			var u: float = clamp(float(dr["t"]) / float(dr.get("duration", DROP_FALL)), 0.0, 1.0)
			var a: Vector3 = dr["from"]
			var b := Vector3(float(dr["x"]), BALL_SC * 0.95, float(dr["z"]))
			var p: Vector3 = a.lerp(b, u)
			p.y = lerp(a.y, b.y, u * u)
			if dr.get("payload", "") == "nieve" and a.y < 8.0:
				p.y += 20.0 * u * (1.0 - u)
			var bn: Node3D = dr["node"]
			bn.position = p
			bn.rotation.x += delta * 7.0
			bn.rotation.z += delta * 3.0
			if u >= 1.0:
				if dr.get("roll", false):
					_start_roller(dr)
				else:
					_ball_land(dr)
				sky_drops.remove_at(i)
		i -= 1


## El oso bola cae: aplasta a los soldados del círculo y se levanta como zombi
func _ball_land(dr: Dictionary) -> void:
	var c := Vector3(float(dr["x"]), 0.0, float(dr["z"]))
	(dr["ring"] as Node3D).queue_free()
	(dr["node"] as Node3D).queue_free()
	Fx.smoke(level_root, c + Vector3(0, 0.3, 0), 12)
	fx.emit(c + Vector3(0, 0.2, 0), Fx.K_PUFF, [Color("#D9C2A0"), Color("#BFA886")], 10, 2.0, 5.0, 0.6, -1.0, 0.2, 0.9, 2.5)
	Fx.confetti(level_root, c + Vector3(0, 0.5, 0), MeshKit.STUFFING, 10, 0.8)
	sfx.play("thud", 4.0, visual_rng.randf_range(0.6, 0.75))
	sfx.play("squelch", -2.0, 0.8, 0.05)
	shake = max(shake, 0.45)
	_vibrate(50)
	var lost: int = 0
	if state == State.RUN or state == State.BOSS:
		lost = _crush_in_circle(c, float(dr["rad"]), float(DIFF[_dl()]["sky_hit"]) * (0.7 if corps == "desembarco" else 1.0))
	if OS.has_environment("CA_DEBUG"):
		print("  plaf t=", snappedf(t, 0.1), " perdidos=", lost, " quedan=", count, " x=", snappedf(float(dr["x"]), 0.1), " pelotón_x=", snappedf(squad_x, 0.1))
	var sp: Vector2 = _screen(c + Vector3(0, 1.6, 0))
	if sp.x >= 0.0:
		hud.float_text("¡PLAF!" if lost == 0 else tr("¡PLAF! -%d") % lost, sp, Hud.C_LOSS, Hud.F_H2, 70.0)
	if dr.has("payload"):
		return
	# se levanta como un oso zombi más
	var d: Dictionary = DIFF[_dl()]
	# poca vida: un oso con mucha vida muerde a muchos soldados al llegar
	var zb: Dictionary = _spawn_zombie(c, "small", max(1.2 * float(d["hp"]), dps() * 0.1), d, -1, "oso")
	zb["active"] = true
	zb["squash"] = 1.0
	zb["dizzy"] = 1.1


# ---- osos rodando (ronda 12)

## El oso bola cae lejos, bota y viene rodando por su carril hacia el pelotón: o te apartas
## o lo revientas a tiros antes de que llegue. Si llega, arrolla a los soldados de su carril.
func _start_roller(dr: Dictionary) -> void:
	var bn: Node3D = dr["node"]
	var c := Vector3(float(dr["x"]), 0.0, float(dr["z"]))
	fx.emit(c + Vector3(0, 0.2, 0), Fx.K_PUFF, [Color("#D9C2A0"), Color("#BFA886")], 10, 2.0, 5.0, 0.6, -1.0, 0.2, 0.9, 2.5)
	sfx.play("thud", 0.0, rrng.randf_range(0.6, 0.75))
	var hp: float = max(dps() * float(ROLL_HP[_dl()]), 3.0)
	rollers.append({"node": bn, "pos": Vector3(c.x, ROLL_SC * 0.95, c.z), "r": 1.0, "hp": hp, "max": hp,
		"dead": false, "big": false, "roller": true, "squash": 0.0, "flash": 0.0, "color": Color("#8C6B3C"),
		"hit": false, "t": 0.0, "x0": c.x, "wob": rrng.randf() * TAU, "puff": 0.0, "bump": 0.0})
	if not _roll_shout:
		_roll_shout = true
		hud.shout_text("¡OSOS RODANDO!", Color("#FF5A4E"), 64)
		sfx.say("rodando", 1)


func _step_rollers(delta: float) -> void:
	var i: int = rollers.size() - 1
	var cz: float = cam.position.z
	while i >= 0:
		var ro: Dictionary = rollers[i]
		# 5 dic: primero mirar si ya reventó. Si lo revienta algo que va después en el fotograma
		# (un especial), su nodo ya está liberado y asignarlo daba error cada fotograma.
		if ro["dead"]:
			rollers.remove_at(i)
			i -= 1
			continue
		var node: Node3D = ro["node"]
		ro["t"] = float(ro["t"]) + delta
		var tt: float = ro["t"]
		var p: Vector3 = ro["pos"]
		var spd: float = ROLL_SPEED * (0.75 if ro["hit"] else 1.0)
		p.z += spd * delta
		p.x = float(ro["x0"]) + sin(tt * 2.3 + float(ro["wob"])) * 0.22
		ro["pos"] = p
		var sc: float = lerp(BALL_SC, ROLL_SC, clamp(tt / 0.25, 0.0, 1.0))
		var rr: float = sc * 0.95
		node.position = Vector3(p.x, rr + absf(sin(tt * 6.5)) * 0.22, p.z)
		node.rotation.x += spd / rr * delta
		node.rotation.z = sin(tt * 2.3 + float(ro["wob"])) * 0.15
		var sq: float = ro["squash"]
		node.scale = Vector3(sc * (1.0 + sq * 0.06), sc * (1.0 - sq * 0.08), sc * (1.0 + sq * 0.06))
		ro["squash"] = max(sq - delta * 6.0, 0.0)
		# polvo y golpes sordos al rodar
		ro["puff"] = float(ro["puff"]) - delta
		if float(ro["puff"]) <= 0.0:
			ro["puff"] = 0.12
			fx.emit(Vector3(p.x, 0.15, p.z - 0.6), Fx.K_PUFF, [Color("#D9C2A0"), Color("#BFA886")], 2, 0.3, 1.2, 0.5, -0.5, 0.3, 0.7, 2.0)
		ro["bump"] = float(ro["bump"]) - delta
		if float(ro["bump"]) <= 0.0 and squad_z - p.z < 30.0:
			ro["bump"] = PI / 6.5
			sfx.play("thud", -12.0, rrng.randf_range(0.5, 0.6), 0.1)
		# llega al pelotón: arrolla a los de su carril
		if not ro["hit"] and p.z >= squad_z - 1.2 and (state == State.RUN or state == State.BOSS):
			ro["hit"] = true
			_roller_hit(ro)
		if p.z > cz + 3.0 or (state != State.RUN and state != State.BOSS):
			ro["dead"] = true
			node.queue_free()
			rollers.remove_at(i)
		i -= 1


func _roller_hit(ro: Dictionary) -> void:
	var p: Vector3 = ro["pos"]
	var n: int = mini(count, offs.size())
	var lost: int = 0
	if n > 0:
		var inside: int = 0
		for k in n:
			var o: Vector3 = offs[k]
			if absf(squad_x + o.x - p.x) < 1.0:
				inside += 1
		if inside > 0:
			# arrolla una franja: con un pelotón grande que ocupa toda la pista no se puede
			# esquivar del todo, así que cada oso quita menos que uno que cae encima
			lost = int(ceil(float(count) * float(inside) / float(n) * float(DIFF[_dl()]["sky_hit"]) * 0.6 * (0.7 if corps == "desembarco" else 1.0)))
			var before: int = count
			count = max(count - lost, 0)
			lost = before - count
			_soldier_deaths(mini(lost, 8))
			sfx.voice("dolor" if lost * 5 >= before else "oh")
			sfx.play("squelch", -2.0, 0.8, 0.05)
			shake = max(shake, 0.4)
			_vibrate(50)
	if OS.has_environment("CA_DEBUG"):
		print("  rodando t=", snappedf(t, 0.1), " perdidos=", lost, " quedan=", count, " x=", snappedf(p.x, 0.1), " pelotón_x=", snappedf(squad_x, 0.1))
	var sp: Vector2 = _screen(p + Vector3(0, 1.6, 0))
	if sp.x >= 0.0:
		if lost > 0:
			hud.float_text(tr("¡ARROLLADOS! -%d") % lost, sp, Hud.C_LOSS, Hud.F_H2, 70.0)
		else:
			hud.float_text("¡ESQUIVADO!", sp, Hud.C_CYAN, Hud.F_BODY, 70.0)


## Reventado a tiros antes de llegar: estalla en relleno y no se levanta
func _burst_roller(ro: Dictionary) -> void:
	if ro["dead"]:
		return
	ro["dead"] = true
	var p: Vector3 = (ro["node"] as Node3D).position
	(ro["node"] as Node3D).queue_free()
	if OS.has_environment("CA_DEBUG"):
		print("  rodando reventado t=", snappedf(t, 0.1), " a ", int(squad_z - p.z), " m")
	kills += 1
	Fx.confetti(level_root, p, MeshKit.STUFFING, 34, 1.3)
	Fx.sparks(level_root, p, Color("#FFB03B"), 18)
	fx.emit(p, Fx.K_PUFF, [Color("#8C6B3C"), Color("#6E522C"), Color("#F2EEE8")], 10, 2.0, 5.0, 0.5, -3.0, 0.3, 0.8, 2.0)
	sfx.play("squelch", -2.0, rrng.randf_range(1.0, 1.2), 0.05)
	sfx.play("fump", -2.0, 0.7)
	var sp: Vector2 = _screen(p + Vector3(0, 1.2, 0))
	if sp.x >= 0.0:
		hud.float_text("¡PUM!", sp, Hud.C_CYAN, Hud.F_BODY, 60.0)


# ---- avioneta en picado (ronda 11)

## Idea de Pablo: además del avión que cruza de lado, otra avioneta sale del fondo (arriba de
## la pantalla), baja en picado sobre un carril soltando osos bola que llegan rodando (ronda
## 12) y sigue de frente, rasante por encima del pelotón, hasta ocupar toda la cámara y perderse
## por abajo. Su sombra en la pista avisa también del carril.
const DIVE_SPEED := 20.0   # m/s hacia la cámara (el pelotón va a 6 en sentido contrario)
const DIVE_FROM := 95.0    # sale tan lejos que asoma por arriba, en el fondo
const DIVE_LOW := 3.2      # altura de la pasada sobre el carril


func _launch_dive() -> void:
	var pn: Dictionary = _plane_node()
	var lanes: Array = [-2.65, 0.0, 2.65]
	var lane: float = float(lanes[srng.randi_range(0, 2)])
	var rad: float = [1.35, 1.45, 1.6, 1.7, 1.8][_dl()]
	var row: Array = []
	# con un pelotón pequeño, dos osos y no tres (como en el avión)
	for k in (2 if count < 25 else 3):
		var x: float = lane + srng.randf_range(-0.25, 0.25)
		var dz: float = squad_z - 30.0 - 8.0 * float(k)
		# ronda 12: los osos de la avioneta en picado caen lejos y llegan rodando por su carril
		var dr := {"x": x, "z": dz, "rad": rad, "state": 0, "t": 0.0, "roll": true}
		sky_drops.append(dr)
		row.append(dr)
	if sky_shadow_mat == null:
		sky_shadow_mat = StandardMaterial3D.new()
		sky_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sky_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sky_shadow_mat.albedo_color = Color(0, 0, 0, 0.3)
	var sh := _mesh_inst(MeshKit.cylinder(1.5, 0.02, 24), sky_shadow_mat, Vector3(lane, 0.05, squad_z - DIVE_FROM), level_root, false)
	sh.scale = Vector3(1.6, 1.0, 0.7)
	dives.append({"node": pn["node"], "prop": pn["prop"], "pilot": pn["pilot"], "shadow": sh, "lane": lane,
		"z": squad_z - DIVE_FROM, "row": row, "whoosh": false, "last": Vector3.ZERO})
	hud.shout_text("¡AVIÓN EN PICADO!", Color("#FF5A4E"), 64)
	sfx.say("picado", 2)
	sfx.play("avion", -2.0, 0.85)


func _step_dives(delta: float) -> void:
	var i: int = dives.size() - 1
	while i >= 0:
		var dv: Dictionary = dives[i]
		var node: Node3D = dv["node"]
		(dv["prop"] as Node3D).rotation.z += delta * 45.0
		var cp: Vector3 = cam.position
		var crel: float = cp.z - squad_z
		# frena un poco al pasar por delante de la cámara para que se le vea llenar la pantalla
		var slow: float = smoothstep(-8.0, crel, float(dv["z"]) - squad_z)
		var z: float = float(dv["z"]) + lerp(DIVE_SPEED, DIVE_SPEED * 0.6, slow) * delta
		dv["z"] = z
		var rel: float = z - squad_z
		var lane: float = dv["lane"]
		var x: float = lane
		var y: float
		if rel < -30.0:
			# picado desde el fondo: entra alto y baja hasta el carril
			y = lerp(DIVE_LOW, 9.0, smoothstep(0.0, 1.0, (-30.0 - rel) / (DIVE_FROM - 30.0)))
		else:
			# rasante sobre el pelotón y, al final, hacia la cámara por debajo de ella: llena la
			# pantalla y se pierde por abajo
			var u: float = smoothstep(-8.0, crel, rel)
			y = lerp(DIVE_LOW, maxf(cp.y - 4.2, DIVE_LOW + 0.6), u)
			x = lerp(lane, cp.x, u)
		var p := Vector3(x, y + sin(t * 3.0) * 0.08, z)
		var last: Vector3 = dv["last"]
		var vel: Vector3 = p - last if last != Vector3.ZERO else Vector3(0, -0.3, 1.0)
		dv["last"] = p
		node.position = p
		if vel.length() > 0.0001:
			var b := Basis.looking_at(vel.normalized(), Vector3.UP) * Basis(Vector3(0, 0, 1), sin(t * 2.2) * 0.2)
			node.basis = b.scaled(Vector3.ONE * PLANE_SC)
		node.visible = true
		(dv["pilot"] as Node3D).rotation = Vector3(-0.2, 0.0, 0.0)
		var sh: Node3D = dv["shadow"]
		sh.position = Vector3(x, 0.05, z)
		sh.visible = y < 7.0
		for dr in dv["row"]:
			if int(dr["state"]) == 0 and z >= float(dr["z"]) - 1.0:
				_release_ball(dr, p + Vector3(0, -0.7, 0))
		if not dv["whoosh"] and rel > -10.0:
			dv["whoosh"] = true
			sfx.play("avion", 5.0, 1.2)
			shake = max(shake, 0.3)
		if z > cp.z + 3.0 or state != State.RUN and state != State.BOSS:
			node.queue_free()
			sh.queue_free()
			dives.remove_at(i)
		i -= 1


# ---- globo gigante

func _launch_balloon() -> void:
	var m: Dictionary = MeshKit.balloon()
	var node := Node3D.new()
	var env := MeshInstance3D.new()
	env.mesh = m["envelope"]
	node.add_child(env)
	var bas := MeshInstance3D.new()
	bas.mesh = m["basket"]
	node.add_child(bas)
	var rig: Dictionary = MeshKit.toon_bear_rig(0)
	var bear: Node3D = rig["root"]
	bear.scale = Vector3.ONE * 0.52
	bear.position = Vector3(0, 0.1, 0)
	node.add_child(bear)
	node.scale = Vector3.ONE * BALLOON_SC
	level_root.add_child(node)
	if sky_shadow_mat == null:
		sky_shadow_mat = StandardMaterial3D.new()
		sky_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sky_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sky_shadow_mat.albedo_color = Color(0, 0, 0, 0.3)
	var sh := _mesh_inst(MeshKit.cylinder(1.6, 0.02, 24), sky_shadow_mat, Vector3(0, 0.05, 0), level_root, false)
	var x: float = srng.randf_range(-2.3, 2.3)
	# 5 dic (Pablo): «son muy fáciles de destruir y casi nunca llegan al suelo»: vida x2,2
	var hp: float = max(dps() * float(DIFF[_dl()]["balloon_t"]), 22.0)
	balloons.append({"node": node, "env": env, "rig": rig, "shadow": sh, "x": x, "t": 0.0, "y": 13.0,
		"pos": Vector3(x, 0.0, squad_z - 23.0), "hp": hp, "max": hp, "r": 2.3, "dead": false, "big": false,
		"balloon": true, "state": 0, "squash": 0.0, "flash": 0.0, "color": Color("#FDD835"), "vy": 0.0})
	hud.shout_text("¡GLOBO A LA VISTA!", Color("#FFD23F"), 60)
	sfx.say("globo", 2)


func _step_balloons(delta: float) -> void:
	var i: int = balloons.size() - 1
	while i >= 0:
		var b: Dictionary = balloons[i]
		b["t"] = float(b["t"]) + delta
		var node: Node3D = b["node"]
		var env: MeshInstance3D = b["env"]
		var rig: Dictionary = b["rig"]
		var st: int = b["state"]
		var sh: MeshInstance3D = b["shadow"]
		if st == 0:
			# baja flotando por delante del pelotón, balanceándose; el oso saluda desde la cesta
			var u: float = clamp(float(b["t"]) / BALLOON_TIME, 0.0, 1.0)
			b["y"] = 13.0 * pow(1.0 - u, 1.25)
			var p := Vector3(float(b["x"]) + sin(float(b["t"]) * 0.9) * 0.5, 0.0, squad_z - lerp(23.0, 9.5, u))
			b["pos"] = p
			node.position = p + Vector3(0, float(b["y"]), 0)
			node.rotation = Vector3(0.0, node.rotation.y + delta * 0.3, sin(float(b["t"]) * 1.3) * 0.06)
			ToonPoses.pose(rig, "oso", "attack", fmod(float(b["t"]) * 0.7, 1.0))
			sh.position = Vector3(p.x, 0.05, p.z)
			sh.scale = Vector3.ONE * lerp(1.4, 0.6, float(b["y"]) / 13.0)
			var fl: float = max(float(b["flash"]) - delta * 8.0, 0.0)
			b["flash"] = fl
			env.set_instance_shader_parameter("flash", fl * 0.12)
			if u >= 1.0:
				_balloon_land(b)
		elif st == 1:
			# reventado: la cesta cae a plomo con el oso
			b["vy"] = float(b["vy"]) - 24.0 * delta
			b["y"] = max(float(b["y"]) + float(b["vy"]) * delta, 0.0)
			node.position = (b["pos"] as Vector3) + Vector3(0, float(b["y"]), 0)
			node.rotation.z += delta * 1.5
			sh.position = Vector3((b["pos"] as Vector3).x, 0.05, (b["pos"] as Vector3).z)
			if float(b["y"]) <= 0.0:
				var c: Vector3 = b["pos"]
				Fx.smoke(level_root, c + Vector3(0, 0.4, 0), 16)
				Fx.confetti(level_root, c + Vector3(0, 0.8, 0), MeshKit.STUFFING, 40, 1.3)
				Fx.sparks(level_root, c + Vector3(0, 0.6, 0), Color("#B6FF3B"), 24)
				sfx.play("thud", 4.0, 0.6)
				sfx.play("squelch", 0.0, 0.7)
				shake = max(shake, 0.4)
				node.queue_free()
				sh.queue_free()
				balloons.remove_at(i)
		elif st == 2:
			# en el suelo: se desinfla, cae de lado sobre la cesta y desaparece
			var k: float = clamp(float(b["t"]) / 1.2, 0.0, 1.0)
			env.scale = Vector3(1.0 - 0.35 * k, max(1.0 - 0.6 * k, 0.05), 1.0 - 0.35 * k)
			env.rotation.z = -1.25 * k * k
			if float(b["t"]) > 2.4:
				Fx.smoke(level_root, (b["pos"] as Vector3) + Vector3(0, 0.5, 0), 10)
				node.queue_free()
				sh.queue_free()
				balloons.remove_at(i)
		i -= 1


## A tiros: el globo revienta en confeti y la cesta cae con el oso (no se levanta)
func _pop_balloon(b: Dictionary) -> void:
	if int(b["state"]) != 0:
		return
	b["state"] = 1
	b["dead"] = true
	b["vy"] = 1.5
	b["t"] = 0.0
	(b["env"] as Node3D).visible = false
	var node: Node3D = b["node"]
	var ep: Vector3 = node.position + Vector3(0, 2.9 * BALLOON_SC, 0)
	fx.emit(ep, Fx.K_CONFETTI, [Color(2.4, 0.5, 0.4), Color(2.4, 1.4, 0.2), Color(2.4, 2.2, 0.4), Color(0.6, 2.0, 0.6), Color(0.5, 1.2, 2.6), Color(1.6, 0.6, 2.2)], 70, 4.0, 10.0, 1.2, -8.0, 0.3, 1.6, 1.0)
	Fx.sparks(level_root, ep, Color("#FFE23B"), 30)
	sfx.play("boom", 4.0, 1.5)
	sfx.play("pop", 6.0, 0.45)
	shake = max(shake, 0.35)
	_vibrate(70)
	kills += 1
	if OS.has_environment("CA_DEBUG"):
		print("  globo reventado t=", snappedf(t, 0.1), " pelotón=", count)
	hud.shout_text("¡GLOBO REVENTADO!", Color("#7DFF8A"), 64)
	sfx.voice("yeah")


## Aterriza sin reventar: los osos saltan de la cesta y van a por el pelotón
func _balloon_land(b: Dictionary) -> void:
	if OS.has_environment("CA_DEBUG"):
		print("  globo aterriza t=", snappedf(t, 0.1), " pelotón=", count)
	b["state"] = 2
	b["dead"] = true
	b["t"] = 0.0
	(b["rig"]["root"] as Node3D).visible = false
	var c: Vector3 = b["pos"]
	var d: Dictionary = DIFF[_dl()]
	var n: int = mini(2 + level / 4 + (1 if _dl() >= 2 else 0), 6)
	if corps == "desembarco":
		n = maxi(int(round(float(n) * 0.7)), 1)
	var hp: float = max(1.2 * float(d["hp"]), dps() * 0.1)
	for k in n:
		var a: float = TAU * float(k) / float(n) + srng.randf_range(-0.3, 0.3)
		var p := c + Vector3(cos(a) * 1.6, 0.0, sin(a) * 1.3 - 0.4)
		p.x = clamp(p.x, -TRACK_HALF + 0.5, TRACK_HALF - 0.5)
		var zb: Dictionary = _spawn_zombie(p, "small", hp, d, -1, "oso")
		zb["active"] = true
		zb["squash"] = 1.0
		zb["dizzy"] = 0.5
	Fx.smoke(level_root, c + Vector3(0, 0.4, 0), 12)
	sfx.play("thud", 2.0, 0.7)
	sfx.play("osos", -2.0, 1.0, 1.0)
	hud.shout_text("¡OSOS AL ATAQUE!", Color("#FF5A4E"), 60)


# ---- gigantes contra el tanque y el súper soldado

## Especial que un gigante puede apartar de un manotazo (el tanque antes que el soldado)
func _swat_target() -> Dictionary:
	for sp in [tank, hero, jeep]:
		if not sp.is_empty() and not sp.has("swat") and not sp.has("air") and float(sp["life"]) > 0.0:
			return sp
	return {}


func _swat_special(sp: Dictionary, side: float) -> void:
	sp["swat"] = {"t": 0.0, "vel": Vector3(-side * 13.0, 12.0, -2.0),
		"spin": Vector3(rng.randf_range(4.0, 8.0), rng.randf_range(-6.0, 6.0), -side * 9.0)}
	hud.shout_text("¡MANOTAZO!", Color("#FF5A4E"), 70)
	sfx.play("thud", 6.0, 0.5)
	sfx.play("boom", 0.0, 0.8)
	sfx.voice("oh", 0.0)
	shake = max(shake, 0.8)
	_vibrate(120)
	var sp2: Vector2 = _screen((sp["pos"] as Vector3) + Vector3(0, 2.0, 0))
	if sp2.x >= 0.0:
		hud.float_text("¡FUERA!", sp2, Hud.C_LOSS, Hud.F_H2, 80.0)


## El tanque o el súper soldado sale volando y se pierde fuera de la pista
func _step_swat(sp: Dictionary, delta: float) -> bool:
	var sw: Dictionary = sp["swat"]
	sw["t"] = float(sw["t"]) + delta
	var v: Vector3 = sw["vel"]
	v.y -= 26.0 * delta
	sw["vel"] = v
	var p: Vector3 = sp["pos"]
	p += v * delta
	sp["pos"] = p
	var node: Node3D = sp["node"]
	node.position = p
	node.rotation += (sw["spin"] as Vector3) * delta
	if float(sw["t"]) > 1.15:
		Fx.smoke(level_root, p, 14)
		node.queue_free()
		return true
	return false


# ------------------------------------------------------------ granadas

## Lanza granadas mientras quede munición: van lejos, sobre la parte más apretada de la horda
## que viene, con un círculo rojo donde caerán. Los peluches que lo ven se apartan (los conejos,
## más rápido); los grandes no se molestan.
func _step_grenades(delta: float) -> void:
	if grenades > 0 and count > 0:
		gren_cd -= delta
		if gren_cd <= 0.0:
			var to: Vector3 = _grenade_target()
			if to.y < 0.0:
				gren_cd = 0.25
			else:
				gren_cd = 1.25
				_throw_grenade(to)
	var i: int = nades.size() - 1
	while i >= 0:
		var g: Dictionary = nades[i]
		g["t"] = float(g["t"]) + delta
		var u: float = clamp(float(g["t"]) / float(g["dur"]), 0.0, 1.0)
		var from: Vector3 = g["from"]
		var to2: Vector3 = g["to"]
		var p: Vector3 = from.lerp(to2, u)
		p.y = lerp(from.y, 0.3, u) + sin(u * PI) * float(g["apex"])
		var node: Node3D = g["node"]
		node.position = p
		node.rotation += Vector3(7.0, 4.0, 0.0) * delta
		fx.emit(p + Vector3(0, 0.25, 0), Fx.K_SPARK, [Color(3.2, 2.2, 0.6)], 1, 0.2, 1.0, 0.18, 0.0, 0.3, 0.9, 1.0)
		var ring: MeshInstance3D = g["ring"]
		ring.set_instance_shader_parameter("fade", 0.55 + 0.45 * sin(float(g["t"]) * 18.0))
		ring.scale = Vector3.ONE * lerp(1.25, 1.0, u)
		if u >= 1.0:
			_grenade_blast(to2)
			node.queue_free()
			ring.queue_free()
			nades.remove_at(i)
		i -= 1


## Punto donde más peluches pequeños caen dentro del radio, a 9–30 m (y.x < 0: no hay a quién)
func _grenade_target() -> Vector3:
	var best := Vector3(0, -1, 0)
	var best_n: float = 1.5
	var zs: Array = []
	for zb in zombies:
		if zb["active"] and not zb["dead"]:
			zs.append(zb)
	for zb in zs:
		var zp: Vector3 = zb["pos"]
		var ahead: float = squad_z - zp.z
		if ahead < 9.0 or ahead > 30.0:
			continue
		var n: float = 4.0 if zb["big"] else 0.0
		if not zb["big"]:
			for o in zs:
				if not o["big"] and (o["pos"] as Vector3).distance_to(zp) < GRENADE_R:
					n += 1.0
		if n > best_n:
			best_n = n
			best = Vector3(zp.x, 0.0, zp.z + (0.0 if zb["big"] else 1.2))
	if best.y < 0.0 and not boss.is_empty() and not boss["dead"] and boss["active"]:
		var bp: Vector3 = boss["pos"]
		if squad_z - bp.z < 32.0:
			best = Vector3(bp.x, 0.0, bp.z + float(boss["r"]) * 0.5)
	return best


func _throw_grenade(to: Vector3) -> void:
	if grenade_mesh == null:
		grenade_mesh = MeshKit.grenade()
	if nade_mat == null:
		nade_mat = ShaderMaterial.new()
		nade_mat.shader = load("res://shaders/shockwave.gdshader")
		nade_mat.set_shader_parameter("wall", false)
		nade_mat.set_shader_parameter("tint", Color(1.0, 0.18, 0.12))
	grenades -= 1
	var r: float = squad_radius()
	var from := Vector3(squad_x + rng.randf_range(-r, r) * 0.5, 1.1, squad_z - r * 0.6)
	var node := MeshInstance3D.new()
	node.mesh = grenade_mesh
	node.scale = Vector3.ONE * 1.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.position = from
	# círculo rojo en el suelo: aquí va a caer (los peluches lo ven y se apartan)
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(GRENADE_R * 2.0, GRENADE_R * 2.0)
	ring.mesh = pm
	ring.material_override = nade_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = Vector3(to.x, 0.07, to.z)
	var dist: float = Vector2(to.x - from.x, to.z - from.z).length()
	nades.append({"node": node, "ring": ring, "from": from, "to": to, "t": 0.0, "dur": 0.95 + dist * 0.02, "apex": 3.0 + dist * 0.14})
	sfx.play("clac", -4.0, visual_rng.randf_range(0.8, 0.95), 0.05)
	sfx.play("whisper", -10.0, 1.4, 0.1)


func _grenade_blast(p: Vector3) -> void:
	Fx.sparks(level_root, p + Vector3(0, 0.4, 0), Color("#FFB03B"), 50)
	Fx.smoke(level_root, p, 12)
	Fx.confetti(level_root, p + Vector3(0, 0.3, 0), Color("#9BC53D"), 14, 1.2)
	fx.emit(p + Vector3(0, 0.6, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 14, 2.0, 5.5, 0.45, -1.0, 0.7, 2.2, 3.0)
	sfx.play("boom", -1.0, visual_rng.randf_range(0.8, 0.95), 0.05)
	shake = max(shake, 0.3)
	_vibrate(30)
	var dmg: float = max(20.0 + level * 6.0, dps() * 0.12) * (1.0 + gun_bonus)
	for tg in _targets():
		if tg["dead"] or tg.has("reward"):
			continue
		var tp: Vector3 = tg["pos"]
		if Vector2(tp.x - p.x, tp.z - p.z).length() < GRENADE_R + float(tg["r"]) * 0.3:
			_damage(tg, dmg * (3.0 if bool(tg.get("big", false)) else 1.0))


## Cuánto se aparta de lado un peluche que ve caer una granada cerca (m/s; 0 si no hay)
func _add_grenades() -> void:
	grenades += GRENADE_AMMO * 3 / 2 if corps == "seal" else GRENADE_AMMO
	grenades_max = max(grenades_max, grenades)
	gren_cd = 0.4
	hud.shout_text("¡GRANADAS!", Color("#B6FF3B"), 76)
	sfx.voice("hurra", -2.0)


## Se coge el arma de una puerta abierta. Las pesadas las lleva un artillero que se pone
## delante del pelotón; si ya había uno con la misma arma, se le suma munición.
func _give_weapon(key: String, at: Vector3) -> void:
	_special_weapon_used = true
	Fx.confetti(level_root, at, Color(WEAPONS[key]["color"]), 34, 1.2)
	sfx.play("pickup", 0.0)
	sfx.play("gate_good")
	fov_kick = 4.0
	_vibrate(50)
	if key == "granadas":
		_add_grenades()
		return
	var ammo: float = float(WEAPONS[key]["ammo"])
	if not heavy.is_empty() and String(heavy["kind"]) == key:
		heavy["ammo"] = float(heavy["ammo"]) + ammo
		heavy["max"] = max(float(heavy["max"]), float(heavy["ammo"]))
	else:
		if not heavy.is_empty():
			(heavy["node"] as Node3D).queue_free()
			if heavy.has("aim"):
				(heavy["aim"] as Node3D).queue_free()
		var rig: Dictionary = MeshKit.toon_gunner_rig(key)
		var holder := Node3D.new()
		holder.add_child(rig["root"])
		holder.scale = Vector3.ONE * 0.01
		level_root.add_child(holder)
		var p := Vector3(squad_x, 0.0, squad_z - squad_radius() - 2.6)
		holder.position = p
		heavy = {"kind": key, "node": holder, "rig": rig, "pos": p, "ammo": ammo, "max": ammo, "u": 0.0,
			"fire": 0.0, "spin_v": 0.0, "grow": 0.0, "out": -1.0, "flame_snd": 0.0, "kick": 0.0}
		if key == "agua":
			heavy["jet"] = _make_water_jet(holder)
			heavy["jet_on"] = 0.0
			heavy["splash_snd"] = 0.0
		elif key == "mortero":
			heavy["cd"] = 0.6
			heavy["aim"] = _make_mortar_aim()
		elif key == "lanzacohetes":
			heavy["cd"] = 0.4
			heavy["salvo"] = 0
			heavy["salvo_t"] = 0.0
	hud.shout_text(tr("¡%s!") % tr(String(WEAPONS[key]["name"])), Color(WEAPONS[key]["color"]), 76)
	sfx.voice("hurra", -1.0)


func _step_heavy(delta: float) -> void:
	if heavy.is_empty():
		return
	var node: Node3D = heavy["node"]
	var rig: Dictionary = heavy["rig"]
	var p: Vector3 = heavy["pos"]
	# sin munición: suelta el arma y vuelve con los demás (se encoge entre el pelotón)
	if float(heavy["out"]) >= 0.0:
		heavy["out"] = float(heavy["out"]) + delta
		var o: float = float(heavy["out"])
		p.z = move_toward(p.z, squad_z, 6.0 * delta)
		node.position = p
		node.scale = Vector3.ONE * GUNNER_SCALE * max(1.0 - o * 2.2, 0.01)
		if o > 0.45:
			node.queue_free()
			heavy = {}
		return
	var r: float = squad_radius()
	heavy["grow"] = min(float(heavy["grow"]) + delta * 4.0, 1.0)
	var gk: float = float(heavy["grow"])
	node.scale = Vector3.ONE * GUNNER_SCALE * (1.0 + sin(gk * PI) * 0.25) * max(gk, 0.01)
	p.x = move_toward(p.x, squad_x, 8.0 * delta)
	# bien por delante del pelotón: que no lo tape el marcador de soldados
	p.z = move_toward(p.z, squad_z - r - 2.6, 10.0 * delta)
	heavy["pos"] = p
	node.position = p
	var kind: String = heavy["kind"]
	var running: bool = march > 0.3 and state == State.RUN
	var firing: bool = false
	if kind == "ametralladora":
		firing = _enemy_ahead()
	elif kind == "agua":
		firing = not _water_targets(p).is_empty()
	elif kind == "mortero":
		firing = _mortar_worth(p)
	elif kind == "lanzacohetes":
		firing = _heavy_has_targets(p, 3.0, RANGE + 4.0, 4.5)
	else:
		firing = not _flame_targets(p).is_empty()
	heavy["u"] = fmod(float(heavy["u"]) + delta * (1.6 if running else 0.9), 1.0)
	ToonPoses.pose(rig, "soldado", "run" if running else "shoot", float(heavy["u"]))
	(rig["torso"] as Node3D).visible = false
	(rig["aim"] as Node3D).visible = false
	(rig["baz"] as Node3D).visible = false
	heavy["kick"] = max(float(heavy["kick"]) - delta * 10.0, 0.0)
	var hip: Node3D = rig["hip"]
	hip.position.z += float(heavy["kick"]) * 0.012
	if kind == "ametralladora":
		_heavy_minigun(delta, firing)
	elif kind == "agua":
		_heavy_water(delta, firing)
	elif kind == "mortero":
		_heavy_mortar(delta, firing)
	elif kind == "lanzacohetes":
		_heavy_rockets(delta, firing)
	else:
		_heavy_flamer(delta, firing)
	if float(heavy["ammo"]) <= 0.0 and int(heavy.get("salvo", 0)) <= 0:
		heavy["ammo"] = 0.0
		heavy["out"] = 0.0
		if heavy.has("jet"):
			(heavy["jet"] as Node3D).visible = false
		if heavy.has("aim"):
			(heavy["aim"] as Node3D).queue_free()
			heavy.erase("aim")
		var sp: Vector2 = _screen(p + Vector3(0, 2.6, 0))
		if sp.x >= 0.0:
			hud.float_text("¡SIN MUNICIÓN!", sp, Hud.C_LOSS, 64)
		Fx.smoke(level_root, p + Vector3(0, 1.0, 0), 8)


## Muzzle del arma en el mundo (las coordenadas del rig son de la cadera)
func _heavy_muzzle() -> Vector3:
	var rig: Dictionary = heavy["rig"]
	var hip: Node3D = rig["hip"]
	return hip.global_transform * (rig["muzzle"] as Vector3)


## Ametralladora: los cañones cogen vueltas y escupe un chorro de balas recto hacia delante
## (como el pelotón, se apunta moviéndose) con casquillos de latón saltando a un lado.
func _heavy_minigun(delta: float, firing: bool) -> void:
	var rig: Dictionary = heavy["rig"]
	var sv: float = float(heavy["spin_v"])
	sv = move_toward(sv, 1.0 if firing else 0.0, delta * (4.0 if firing else 1.5))
	heavy["spin_v"] = sv
	(rig["spin"] as Node3D).rotation.z += delta * sv * 40.0
	if not firing or sv < 0.85:
		return
	var mdps: float = max(dps() * 0.9, 14.0 + level * 5.0)
	heavy["fire"] = float(heavy["fire"]) + delta * MG_RATE
	var muzzle: Vector3 = _heavy_muzzle()
	var flashed: bool = false
	while float(heavy["fire"]) >= 1.0 and float(heavy["ammo"]) > 0.0:
		heavy["fire"] = float(heavy["fire"]) - 1.0
		heavy["ammo"] = float(heavy["ammo"]) - 1.0
		if b_pos.size() >= MAX_BULLETS:
			continue
		b_pos.append(muzzle + Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.3, 0.0)))
		_set_bullet_flight(b_pos.back(), Vector3(rng.randf_range(-0.6, 0.6), 0, -BULLET_SPEED * 1.1), RANGE)
		b_dmg.append(mdps / MG_RATE)
		b_col.append(Color(1.0, 0.9, 0.35))
		b_sp.append(false)
		heavy["kick"] = 1.0
		if not flashed:
			flashed = true
			fx.emit(muzzle, Fx.K_SPARK, [Color(4.0, 3.2, 1.2), Color(3.6, 2.2, 0.6)], 3, 0.5, 3.0, 0.07, 0.0, 0.0, 3.0, 0.0)
			fx.emit(muzzle + Vector3(0.3, 0.1, 0.9), Fx.K_CONFETTI, [Color("#E0B040"), Color("#F2CF6A")], 1, 2.5, 4.0, 0.5, -14.0, 0.7, 0.55, 0.5)
			sfx.play("pew", -8.0, visual_rng.randf_range(1.25, 1.4), 0.04)


## Lanzallamas: corto alcance y en cono; quema a todo lo que pille delante
func _flame_targets(p: Vector3) -> Array:
	var out: Array = []
	for tg in _targets():
		if tg["dead"] or tg.has("reward") or tg.has("balloon"):
			continue
		var tp: Vector3 = tg["pos"]
		var dz: float = p.z - tp.z
		var rr: float = float(tg["r"])
		if dz < -rr or dz > FLAME_RANGE + rr:
			continue
		if absf(tp.x - p.x) < 0.9 + max(dz, 0.0) * 0.2 + rr * 0.6:
			out.append(tg)
	return out


func _heavy_flamer(delta: float, firing: bool) -> void:
	if not firing:
		return
	var p: Vector3 = heavy["pos"]
	var muzzle: Vector3 = _heavy_muzzle()
	heavy["ammo"] = float(heavy["ammo"]) - FLAME_USE * delta
	# chorro de fuego: bocanadas que salen disparadas hacia delante y se abren
	if Flames.inst:
		var n: int = 5 if Engine.get_frames_per_second() > 40 else 3
		var puff_rng := visual_rng
		for k in n:
			var sp: float = puff_rng.randf_range(15.0, 20.0)
			var v := Vector3(puff_rng.randf_range(-3.0, 3.0), puff_rng.randf_range(0.4, 2.0), -sp)
			var u0: float = puff_rng.randf() * 0.25
			Flames.inst.puff(muzzle + v * u0 * 0.05, v, puff_rng.randf_range(1.4, 2.4), puff_rng.randf_range(0.42, 0.58), puff_rng.randf_range(1.2, 1.6))
	heavy["flame_snd"] = float(heavy["flame_snd"]) - delta
	if float(heavy["flame_snd"]) <= 0.0:
		heavy["flame_snd"] = 0.12
		sfx.play("flame", -4.0, visual_rng.randf_range(0.9, 1.1), 0.08)
	var fdps: float = max(dps() * 0.22, 8.0 + level * 3.0)
	for tg in _flame_targets(p):
		var dmg: float = fdps * delta * (0.35 if is_same(tg, boss) or tg.get("big", false) else 1.0)
		_damage(tg, dmg)
		if rng.randf() < 0.08:
			Flames.burn(tg["pos"] + Vector3(0, 0.3, 0), 0.6, 0.5)


## Pistola de agua: alcance largo y carril estrecho (se apunta moviendo el pelotón, como todo)
func _water_targets(p: Vector3) -> Array:
	var out: Array = []
	for tg in _targets():
		if tg["dead"] or tg.has("reward") or tg.has("balloon"):
			continue
		var tp: Vector3 = tg["pos"]
		var dz: float = p.z - tp.z
		var rr: float = float(tg["r"])
		if dz < -rr or dz > WATER_RANGE + rr:
			continue
		if absf(tp.x - p.x) < 0.7 + max(dz, 0.0) * 0.04 + rr * 0.6:
			out.append(tg)
	return out


## Chorro: tubo con el shader water_jet, suelto del artillero (top_level) para colocarlo en el mundo
func _make_water_jet(holder: Node3D) -> MeshInstance3D:
	if water_jet_mesh == null:
		water_jet_mesh = CylinderMesh.new()
		water_jet_mesh.top_radius = 0.42
		water_jet_mesh.bottom_radius = 1.0
		water_jet_mesh.height = 1.0
		water_jet_mesh.radial_segments = 14
		water_jet_mesh.rings = 18
		water_jet_mesh.cap_top = false
		water_jet_mesh.cap_bottom = false
	var jet := MeshInstance3D.new()
	jet.mesh = water_jet_mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water_jet.gdshader")
	m.set_shader_parameter("fx_noise", load("res://assets/fx/noise.png"))
	jet.material_override = m
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.top_level = true
	jet.visible = false
	jet.extra_cull_margin = 20.0
	holder.add_child(jet)
	return jet


## Pistola de agua: el chorro sale de la boquilla, se alarga hasta el primer peluche del carril (o
## cae al suelo al final del alcance) y salpica. Empuja hacia atrás a los de las hordas y los deja
## empapados: azulados, goteando y a menos de la mitad de velocidad durante WET_TIME.
func _heavy_water(delta: float, firing: bool) -> void:
	var jet: MeshInstance3D = heavy["jet"]
	var on: float = move_toward(float(heavy["jet_on"]), 1.0 if firing else 0.0, delta * (7.0 if firing else 5.0))
	heavy["jet_on"] = on
	jet.visible = on > 0.02
	if not jet.visible:
		return
	var p: Vector3 = heavy["pos"]
	var a: Vector3 = _heavy_muzzle()
	var tgs: Array = _water_targets(p) if firing else []
	var end := Vector3(a.x, 0.1, a.z - WATER_RANGE)
	var first: Dictionary = {}
	var best: float = 1e9
	for tg in tgs:
		var dz0: float = p.z - float(tg["pos"].z)
		if dz0 < best:
			best = dz0
			first = tg
	if not first.is_empty():
		var fp: Vector3 = first["pos"]
		var fr: float = float(first["r"])
		end = Vector3(lerp(a.x, fp.x, 0.6), clamp(fr * 1.1, 0.5, 2.4), min(fp.z + fr * 0.6, a.z - 1.0))
	var je: Vector3 = heavy.get("jet_end", end)
	je = je.lerp(end, min(delta * 14.0, 1.0))
	heavy["jet_end"] = je
	var b: Vector3 = a.lerp(je, on)
	var d: Vector3 = a - b
	var L: float = max(d.length(), 0.05)
	var dn: Vector3 = d / L
	var xu: Vector3 = Vector3.UP.cross(dn).normalized()
	var zu: Vector3 = xu.cross(dn)
	var R: float = 0.4
	jet.global_transform = Transform3D(Basis(xu * R, d, zu * R), (a + b) * 0.5)
	var jm: ShaderMaterial = jet.material_override
	jm.set_shader_parameter("len_m", L)
	var sag: float = 0.05 * L   # flecha de la parábola en metros
	jm.set_shader_parameter("arc", sag / R)
	jm.set_shader_parameter("fade", clamp(on * 1.5, 0.0, 1.0))
	if not firing:
		return
	heavy["ammo"] = float(heavy["ammo"]) - WATER_USE * delta
	heavy["kick"] = max(float(heavy["kick"]), 0.35)
	# gotas que se sueltan del chorro, vaho en la boquilla y salpicón donde da
	var wcols: Array = [Color(0.7, 0.9, 1.25), Color(0.45, 0.78, 1.3), Color(1.15, 1.25, 1.4)]
	var fwd: Vector3 = -dn
	for k in 2:
		var u: float = randf()
		var q: Vector3 = a.lerp(b, u) + Vector3.UP * sag * 4.0 * u * (1.0 - u)
		fx.emit_dir(q, Fx.K_SPARK, wcols, 1, fwd * randf_range(4.0, 9.0) + Vector3(0, 0.5, 0), 1.2, 0.45, -14.0, 1.5, 0.3)
	if randf() < 0.3:
		fx.emit_dir(a, Fx.K_PUFF, [Color("#E8F7FF"), Color("#CDEBFF")], 1, fwd * 3.0, 0.6, 0.35, 0.0, 0.7, 3.0)
	if on > 0.9:
		var back: Vector3 = Vector3(0, 0, 1)
		fx.emit_dir(b, Fx.K_SPARK, wcols, 3, back * 2.5 + Vector3(0, 3.5, 0), 2.6, 0.5, -14.0, 1.7, 0.4)
		if randf() < 0.5:
			fx.emit_dir(b, Fx.K_PUFF, [Color("#F2FAFF"), Color("#D2EEFF")], 1, Vector3(0, 1.2, 1.0), 1.0, 0.45, 0.0, 1.3, 2.5)
	heavy["flame_snd"] = float(heavy["flame_snd"]) - delta
	if float(heavy["flame_snd"]) <= 0.0:
		heavy["flame_snd"] = 0.12
		sfx.play("agua", -5.0, randf_range(0.92, 1.08), 0.08)
	if not first.is_empty():
		heavy["splash_snd"] = float(heavy["splash_snd"]) - delta
		if float(heavy["splash_snd"]) <= 0.0:
			heavy["splash_snd"] = 0.22
			sfx.play("chof", -7.0, randf_range(0.85, 1.2), 0.1)
	var wdps: float = max(dps() * 0.06, 2.0 + level * 0.8)
	for tg in tgs:
		var big: bool = is_same(tg, boss) or tg.get("big", false) or tg.has("giant")
		_damage(tg, wdps * delta * (0.5 if big else 1.0))
		if not tg.has("lunged") or tg["dead"]:
			continue   # solo los peluches de las hordas (y sus grandes) se empapan y retroceden
		tg["wet"] = WET_TIME
		var tp: Vector3 = tg["pos"]
		var k2: float = 1.0 - clamp((p.z - tp.z) / WATER_RANGE, 0.0, 1.0) * 0.5
		tp.z -= (WATER_PUSH_BIG if tg["big"] else WATER_PUSH) * k2 * delta
		tg["pos"] = tp


# ------------------------------------------------------------ jefes por relevos
# Como en la lucha libre: pelea un jefe y, cuando está a punto de caer, entra otro de un
# salto y el primero se va a su rincón a recuperar vida. Pablo (4 dic): uno solo en las
# misiones 1 a 4, dos de la 5 a la 9 (oso y muñeca o conejo) y los tres desde la 10. Cada uno
# con su ataque.

## Personajes con modelo 3D hecho por IA (5 dic, rama de prueba): jefes oso, conejo y muñeca
## (y los que vayan saliendo); false = los muñecos de piezas de antes
var ia_conejo: bool = true

const BOSS_LOOKS := {
	# Altura física de unos 10 m, igual que el oso; no la escala de un bruto de camino.
	"patito": {"name": "PATITO GIGANTE", "scale": 10.4, "head": 1.65, "framing_height": 1.02, "enter": "¡ENTRA EL PATITO!"},
	"muneca": {"name": "MUÑECA DE TRAPO", "scale": 9.4, "head": 2.2, "enter": "¡ENTRA LA MUÑECA!"},
	"conejo": {"name": "CONEJO RABIOSO", "scale": 9.0, "head": 2.4, "enter": "¡ENTRA EL CONEJO!"},
	# jefes nuevos (5 dic): hasta tener su modelo de IA van con el muñeco de piezas más parecido
	"cascanueces": {"name": "CASCANUECES ZOMBI", "scale": 7.2, "head": 2.8, "enter": "¡ENTRA EL CASCANUECES!"},
	"payaso": {"name": "PAYASO MACABRO", "scale": 8.2, "head": 2.4, "enter": "¡ENTRA EL PAYASO!"},
	"robot": {"name": "ROBOT DE CUERDA", "scale": 9.8, "head": 2.0, "framing_height": 1.0, "enter": "¡ENTRA EL ROBOT!"},
	"radiocontrol": {"name": "COCHE TELEDIRIGIDO", "scale": 9.2, "head": 1.55, "framing_height": 0.82, "enter": "COCHE TELEDIRIGIDO"},
	# 7 dic: primero de los siete personajes nuevos de IA (dentellada y mirada del ojo amarillo)
	"ventrilocuo": {"name": "MUÑECO DE VENTRÍLOCUO", "scale": 8.0, "head": 2.5, "enter": "¡ENTRA EL VENTRÍLOCUO!"},
	# 9 dic: tres más de los siete de IA (ataques aprobados por Pablo el 7 dic)
	"mono_platillos": {"name": "MONO DE PLATILLOS", "scale": 8.4, "head": 2.4, "enter": "¡ENTRA EL MONO!"},
	"pato": {"name": "PATO DESCOSIDO", "scale": 8.6, "head": 2.5, "enter": "¡ENTRA EL PATO!"},
	"cascanueces_engranajes": {"name": "CASCANUECES DE CUERDA", "scale": 7.6, "head": 2.8, "enter": "¡ENTRA EL CASCANUECES DE CUERDA!"},
}
const FINALISTAS := {
	"cuarto": ["oso", "muneca", "conejo"],
	"bano": ["patito", "pasta", "vater"],
	"cocina": ["huevo", "zanahoria", "jengibre"],
	"navidad": ["muneco_nieve", "reno", "duende"],
	"ciudad": ["obrero", "robot", "radiocontrol"],
	"despacho": ["oficinista", "hojalata", "radiocontrol"],
	"hamburgueseria": ["camarera", "huevo", "jengibre"],
	"hospital": ["doctor", "enfermera", "muneca"],
	"mercado": ["cascanueces", "duende", "jengibre"],
	"libreria": ["bibliotecaria", "marioneta", "ventrilocuo"],
	"estacion": ["hojalata", "obrero", "radiocontrol"],
	"arenero": ["arenoso", "explorador", "obrero"],
	"jardin": ["gnomo", "conejo", "marioneta"],
	"japones": ["marioneta", "gnomo", "unicornio"],
	"selva": ["explorador", "mono_platillos", "dino_felpa"],
	"playa": ["banista", "pato", "buzo"],
	"fabrica": ["robot", "juguete_roto", "hojalata"],
	"relojero": ["hojalata", "cascanueces_engranajes", "marioneta"],
	"museo": ["dino_felpa", "cria_dino", "explorador"],
	"feria": ["payaso", "algodon", "resorte"],
	"arcade": ["radiocontrol", "robot", "resorte"],
	"cine": ["acomodador", "ventrilocuo", "payaso"],
	"cojines": ["oveja", "muneca", "conejo"],
	"encantada": ["ventrilocuo", "fantasma", "murcielago"],
	"espacio": ["astronauta", "robot", "hojalata"],
	"flotante": ["hojalata", "explorador", "unicornio"],
	"castillo": ["esqueleto", "fantasma", "caballito"],
	"egipto": ["momiita", "explorador", "esqueleto"],
	"barco": ["pirata", "loro", "buzo"],
	"volcan": ["cria_dino", "dino_felpa", "explorador"],
	"polo": ["muneco_nieve", "duende", "reno"],
	"aldea": ["reno", "jengibre", "muneco_nieve"],
	"hielo": ["esquiador", "muneco_nieve", "reno"],
	"caverna": ["minero", "murcielago", "esqueleto"],
	"bosque_luz": ["unicornio", "gnomo", "murcielago"],
	"dulces": ["jengibre", "algodon", "resorte"],
	"fondo_marino": ["buzo", "pirata", "banista"],
}


## Cuadrilátero de lucha libre al final de la regla: lona, faldón, postes con almohadillas y
## tres cuerdas a los lados y al fondo (por delante queda abierto: entra el pelotón)
func _build_ring() -> void:
	var zc: float = z_stop - 13.0
	var half_x: float = 7.6
	var near_z: float = z_stop + 3.0
	var far_z: float = z_stop - 31.0
	var len_z: float = near_z - far_z
	var ring := Node3D.new()
	level_root.add_child(ring)
	# lona clara con borde azul y un gran escudo pintado en el centro
	# 5 dic: algo menos blanca para que las balas se vean encima
	var mat_canvas := _mat(Color("#D5DDEA"), 0.85)
	var lona := BoxMesh.new()
	lona.size = Vector3(half_x * 2.0 + 1.6, 0.12, len_z + 1.6)
	_mesh_inst(lona, mat_canvas, Vector3(0, 0.0, (near_z + far_z) * 0.5), ring, false)
	var borde := BoxMesh.new()
	borde.size = Vector3(half_x * 2.0 + 1.62, 0.13, 0.6)
	for zz in [near_z + 0.5, far_z - 0.5]:
		_mesh_inst(borde, _mat(Color("#2B56C9"), 0.6), Vector3(0, 0.005, zz), ring, false)
	var borde2 := BoxMesh.new()
	borde2.size = Vector3(0.6, 0.13, len_z + 1.62)
	for sx in [-1.0, 1.0]:
		_mesh_inst(borde2, _mat(Color("#2B56C9"), 0.6), Vector3(sx * (half_x + 0.5), 0.005, (near_z + far_z) * 0.5), ring, false)
	var disc := MeshKit.cylinder(4.2, 0.02, 40)
	_mesh_inst(disc, _mat(Color("#E8344E"), 0.7), Vector3(0, 0.07, zc), ring, false)
	var disc2 := MeshKit.cylinder(3.3, 0.02, 40)
	_mesh_inst(disc2, _mat(Color("#FFD23F"), 0.7), Vector3(0, 0.08, zc), ring, false)
	var star := Label3D.new()
	star.font = ui_font
	star.text = "TOY\nSOLDIER Z"
	star.font_size = 105
	star.pixel_size = 0.01
	star.line_spacing = -21.0
	star.modulate = Color("#1B2A4A")
	star.rotation_degrees = Vector3(-90, 0, 0)
	star.position = Vector3(0, 0.1, zc)
	ring.add_child(star)
	# faldón con estrellas bajo la lona (se ve por los lados del puente)
	var skirt := BoxMesh.new()
	skirt.size = Vector3(half_x * 2.0 + 1.5, 2.2, len_z + 1.5)
	_mesh_inst(skirt, _mat(Color("#1A2E7A"), 0.7), Vector3(0, -1.16, (near_z + far_z) * 0.5), ring, false)
	# postes y almohadillas de las esquinas (rojo y azul, como dos bandos)
	var post := MeshKit.cylinder(0.32, 3.4, 14)
	var pad := BoxMesh.new()
	pad.size = Vector3(0.75, 0.55, 0.75)
	var corner_cols: Array = [Color("#E8344E"), Color("#2B8CFF"), Color("#F2F2F2"), Color("#F2F2F2")]
	var corners: Array = [Vector3(-half_x, 0, far_z), Vector3(half_x, 0, far_z), Vector3(-half_x, 0, near_z), Vector3(half_x, 0, near_z)]
	for i in 4:
		var cp: Vector3 = corners[i]
		_mesh_inst(post, _mat(Color("#C9CED8"), 0.25), cp + Vector3(0, 1.7, 0), ring)
		for h in [1.0, 1.7, 2.4]:
			_mesh_inst(pad, _mat(corner_cols[i], 0.6), cp + Vector3(0, h, 0), ring)
	# cuerdas: rojo, blanco y azul a tres alturas (lados y fondo)
	var rope_cols: Array = [Color("#E8344E"), Color("#F4F4F4"), Color("#2B8CFF")]
	for k in 3:
		var h: float = [1.0, 1.7, 2.4][k]
		var rm := _mat(rope_cols[k], 0.45)
		var side := MeshKit.cylinder(0.085, len_z, 8)
		for sx in [-1.0, 1.0]:
			var mi := _mesh_inst(side, rm, Vector3(sx * half_x, h, (near_z + far_z) * 0.5), ring, false)
			mi.rotation_degrees = Vector3(90, 0, 0)
		var back := MeshKit.cylinder(0.085, half_x * 2.0, 8)
		var mb := _mesh_inst(back, rm, Vector3(0, h, far_z), ring, false)
		mb.rotation_degrees = Vector3(0, 0, 90)
	# focos del techo sobre el cuadrilátero
	for sx in [-1.0, 1.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(sx * 5.0, 22.0, zc + 6.0)
		spot.rotation_degrees = Vector3(-75, sx * -12.0, 0)
		spot.spot_range = 40.0
		spot.spot_angle = 28.0
		spot.light_energy = 2.2
		spot.light_color = Color("#FFF1D0")
		ring.add_child(spot)


var test_roster: Array = []   # solo pruebas: fuerza los compañeros del jefe


func _boss_roster() -> Array:
	if not test_roster.is_empty():
		return test_roster
	if level <= 4:
		return []
	var lineup: Array = FINALISTAS[theme]
	return lineup.slice(1, 2 if level <= 9 else 3)


var _finalista_mat: ShaderMaterial

func _make_partner(look: String, slot: int, d: Dictionary) -> void:
	var parts: Dictionary
	if Locales.has(look):
		parts = Locales.rig(look)
	elif TOY_NAMES.has(look):
		parts = _build_bear_sprite(look + "3d")
	elif look == "vater":
		parts = GigantesBano.vater_rig()
	elif ia_conejo and MeshKit.ia_has(look):
		parts = MeshKit.ia_rig(look)
	elif look == "muneca" or look == "payaso" or look == "ventrilocuo":
		parts = MeshKit.toon_doll_rig()
	elif look == "cascanueces":
		parts = MeshKit.toon_nutcracker_rig()
	elif look == "robot":
		parts = MeshKit.toon_robot_rig()
	else:
		parts = MeshKit.toon_bunny_rig()
	var info: Dictionary = BOSS_LOOKS.get(look, _brute_info(look))
	if look == "vater":
		info = {"name": "VÁTER ZOMBI", "scale": 7.6}
	BossMotion.prepare(parts, look)
	var opening := slot < 0
	var node: Node3D = parts["root"]
	if parts.has("sprite"):
		# La distancia de descarte de la horda hacía desaparecer al finalista en su esquina.
		var figure: Sprite3D = parts["sprite"]
		figure.visibility_range_end = 0.0
		figure.shaded = true
		(parts["shadow"] as MeshInstance3D).visibility_range_end = 0.0
	elif not parts.has("ia"):
		if _finalista_mat == null:
			_finalista_mat = ShaderMaterial.new()
			_finalista_mat.shader = preload("res://shaders/finalista.gdshader")
		for mesh: MeshInstance3D in parts["meshes"]:
			mesh.material_override = _finalista_mat
			mesh.set_instance_shader_parameter("variation",float(look.hash()%23)*.008-.088)
	level_root.add_child(node)
	# cada compañero espera en su esquina del cuadrilátero
	var bench := Vector3(0 if opening else (6.2 if slot == 0 else -6.2), 0.0, z_stop - 29.0)
	node.position = Vector3(0, 0, z_stop - 15.0) if opening else bench
	node.scale = Vector3.ONE * float(info["scale"])
	var hp: float = (220.0 + _lvd() * 150.0) * float(d["hp"])
	bosses.append({
		"node": node, "parts": parts, "pos": node.position, "hp": hp, "max": hp, "r": 3.24 if opening else 2.9,
		"speed": 0.6 * float(d["speed"]) * (1.25 if look == "conejo" else 1.0), "name": info["name"],
		"look": look, "pose_kind": ("muneca" if (look == "payaso" or look == "ventrilocuo") else ("oso" if look == "robot" else look)), "base_scale": info["scale"], "head_h": info.get("head", 2.6), "opening": opening,
		"framing_height": info.get("framing_height", 1.3 if parts.has("toon") else 0.95),
		"active": false, "dead": false, "ph": 0.0, "walk": rng.randf(), "squash": 0.0, "flash": 0.0,
		"tilt": 0.0, "twist": 0.0, "twist_t": 2.0, "lunge": 0.0, "eat": 0.0, "rabid": false, "big": true,
		"color": MeshKit.STUFFING, "bench": bench, "tstate": "wait" if opening else "bench", "tags": 0, "fresh": true, "roars": 2,
	})


## Potencia de fuego con la que se mide al jefe: el pelotón y la mitad de lo que aporten
## tanque, súper soldado y ametralladora (con todo a la vez la pelea ya no es un suspiro)
func _fight_dps() -> float:
	var extra: float = 0.0
	# (6 dic) el tanque y el súper soldado ya no suben la vida del jefe al entrar: su daño al jefe
	# se recorta con sp_boss, como el de todos los especiales, los lance antes o durante la pelea
	if not heavy.is_empty() and String(heavy["kind"]) == "ametralladora":
		extra += max(dps() * 0.9, 14.0 + level * 5.0)
	return dps() + extra * float(DIFF[_dl()]["sp_k"])


## Vida del jefe que entra a pelear: segundos de fuego del pelotón real (no del esperado)
func _boss_toughen(b: Dictionary) -> void:
	var n: int = bosses.size()
	var share: float = 1.0
	# (ronda 15, jefes en las misiones 1-4 / 5-9 / 10+: dejar el oso solo en la 4 con la vida de
	# los dos de antes, 1,2, hacía perder al bot 4 de cada 6 veces, porque un oso que no descansa
	# no deja de morder; con 1,1, 3 de 6. Con 1,0 gana como antes. De la 7 a la 9, con dos jefes
	# y un 15 % más de vida, ganaba 4 de 9 en Recreo frente a 6 de 9 con los tres: tampoco se sube)
	if n == 2:
		share = 0.7 if b.get("opening", b["look"] == "oso") else 0.5
	elif n >= 3:
		share = 0.5 if b.get("opening", b["look"] == "oso") else 0.35
	b["guard_share"] = share
	var floor_hp: float = _fight_dps() * float(DIFF[_dl()]["boss_t"]) * share * (1.0 + NM_BOSS * _nightmare_early())
	if float(b["hp"]) < floor_hp:
		b["hp"] = floor_hp
		b["max"] = floor_hp
	if weekly.active:
		b["guard_share"] = 0.4
		b["hp"] *= 0.4
		b["max"] = b["hp"]
	b["fresh"] = false


func _max_tags() -> int:
	return 1


func _partner_ready() -> Dictionary:
	for b in bosses:
		if is_same(b, boss) or b["dead"] or String(b["tstate"]) != "bench":
			continue
		if float(b["hp"]) >= float(b["max"]) * 0.35:
			return b
	return {}


## El que pelea se va a su rincón y entra el compañero de un salto
func _tag_out() -> void:
	var out: Dictionary = boss
	var inn: Dictionary = _partner_ready()
	out["active"] = false
	out["tstate"] = "leave"
	out["tags"] = int(out.get("tags", 0)) + 1
	out["eat"] = 0.0
	out["sw_t"] = -1.0
	out["lz_t"] = -1.0
	out["ey_t"] = -1.0
	out["ey_f"] = 0.0
	if float(out.get("ch_t", -1.0)) >= 0.0:
		out["ch_t"] = -1.0
		(out["node"] as Node3D).position = out["pos"]
		if _charge_strip != null and is_instance_valid(_charge_strip):
			_charge_strip.visible = false
	_laser_clear()
	_gaze_clear()
	out["clap_t"] = -1.0
	out["clap"] = 0.0
	out["key_stun"] = 0.0
	out.erase("key_hp")
	if not out.has("bench"):
		out["bench"] = Vector3(0.0, 0.0, z_stop - 27.0)
	sfx.play("growl2", 0.0, 0.5)
	_tag_in(inn)


func _tag_in(inn: Dictionary) -> void:
	boss = inn
	inn["tstate"] = "enter"
	inn["active"] = false
	inn["leap_t"] = 0.0
	inn["leap_from"] = inn["pos"]
	var lx: float = clamp(squad_x * 0.5, -1.5, 1.5)
	inn["leap_to"] = Vector3(lx, 0.0, squad_z - squad_radius() - float(inn["r"]) - 6.0)
	hud.shout_text(String(BOSS_LOOKS.get(inn["look"], {}).get("enter", "¡VUELVE EL OSO!" if inn["look"] == "oso" else tr(String(inn["name"])))), Color("#FF9A1F"), 64)
	if inn["look"] == "conejo":
		_bunny_voice()
	elif inn["look"] == "ventrilocuo":
		sfx.play("ventri_risa", 1.0, visual_rng.randf_range(0.95, 1.05))
	elif inn["look"] == "mono_platillos":
		sfx.play("mono_platillazo", -2.0, 1.0)
		sfx.play("mono_chillido", 0.0, 1.0)
	elif inn["look"] == "pato":
		sfx.play("pato_graznido", 1.0, 1.0)
	elif inn["look"] == "cascanueces_engranajes":
		sfx.play("engr_cuerda", 0.0, 1.0)
	else:
		sfx.play("roar", 0.0, 0.9 if inn["look"] == "oso" else 1.3)
	if inn["look"] == "muneca":
		sfx.play("muneca", 0.0, 0.85)


## Salto del compañero al ring; al caer, onda (sin daño) y empieza su pelea
func _step_boss_enter(delta: float) -> void:
	boss["leap_t"] = float(boss["leap_t"]) + delta
	var u: float = clamp(float(boss["leap_t"]) / 1.1, 0.0, 1.0)
	var a: Vector3 = boss["leap_from"]
	var b: Vector3 = boss["leap_to"]
	var p: Vector3 = a.lerp(b, u)
	(boss["node"] as Node3D).position = p + Vector3(0, sin(u * PI) * 9.0, 0)
	boss["pos"] = p
	_animate_bear(boss, delta, 1.4)
	if u < 1.0:
		return
	boss["tstate"] = "fight"
	boss["active"] = true
	if boss.get("fresh", false) or float(boss["hp"]) <= 0.0:
		_boss_toughen(boss)
	boss["throw_cd"] = 1.6
	boss["roar"] = 0.0
	_spawn_wave(p, float(boss["r"]) * 0.5, true)
	Fx.smoke(level_root, p + Vector3(0, 0.3, 0), 24)
	Fx.sparks(level_root, p + Vector3(0, 1.0, 0), Color("#FF9A1F"), 40)
	sfx.play("thud", 4.0, 0.45)
	sfx.play("boom", 0.0, 0.5)
	shake = max(shake, 0.9)
	fov_kick = 5.0
	_vibrate(150)


## Los que no pelean: el que se retira anda a su rincón; en el rincón recuperan vida
func _step_bench(delta: float) -> void:
	for b in bosses:
		if b["dead"] or is_same(b, boss):
			continue
		var node: Node3D = b["node"]
		var st: String = b["tstate"]
		if st == "leave":
			var p: Vector3 = b["pos"]
			var to: Vector3 = b["bench"]
			p = p.move_toward(to, 5.0 * delta)
			b["pos"] = p
			node.position = p
			node.rotation.y = lerp_angle(node.rotation.y, PI, min(delta * 4.0, 1.0))
			_animate_bear(b, delta, 1.2)
			if p.distance_to(to) < 0.2:
				b["tstate"] = "bench"
		else:
			node.rotation.y = lerp_angle(node.rotation.y, 0.0, min(delta * 3.0, 1.0))
			if not b.get("fresh", false) and state == State.BOSS:
				# descansa: recupera vida hasta la mitad
				b["hp"] = min(float(b["hp"]) + float(b["max"]) * 0.03 * delta, float(b["max"]) * 0.45)
			_animate_bear(b, delta, 0.1)


## Muñeca: chillido de caja de música rota. Ronda 13 (Pablo: «la onda expansiva del grito de la
## muñeca debería estar dirigida, que no sea 360 grados, sino que vaya hacia el frente y que los
## soldados tengan una mínima opción de esquivarlo»): primero se ve en el suelo una cuña roja
## hacia donde está el pelotón (SCREAM_WARN s); luego grita y la onda sale solo por esa cuña. Los
## soldados que siguen dentro caen; si el pelotón se aparta a tiempo, se libra (con un pelotón
## muy grande siempre se lleva a los de delante).
const SCREAM_WARN := 1.2
## Ronda 16 (Pablo: «prácticamente hace el mismo daño si te quitas del medio que si no»): la cuña
## era de ±2,3 m a la altura del pelotón y el daño iba por los soldados que pisaba; un pelotón
## grande ocupa casi toda la pista y solo se puede apartar 1 m, así que siempre quedaba dentro.
## Ahora la cuña mide ±1,2 m, el aviso dura más y el daño depende de lo lejos que quede el centro
## del pelotón del eje de la cuña: centrado, mucho daño; apartado 0,9 m o más, solo caen un par
## de los de delante, sea cual sea el tamaño del pelotón.
## Después (Pablo: «si los soldados no se apartan, debería hacer bastante daño»): centrado se
## lleva el 10 / 18 / 24 % del pelotón según la dificultad (antes, el 3,5 / 6 / 8 %).
const SCREAM_HALF_W := 1.2
const SCREAM_K := 2.5
const SCREAM_SAFE := 0.9


func _doll_scream() -> void:
	var from: Vector3 = boss["pos"]
	var d := Vector3(squad_x - from.x, 0.0, squad_z - from.z)
	var dist: float = maxf(d.length(), 0.1)
	var dir: Vector3 = d / dist
	var half: float = clamp(atan(SCREAM_HALF_W / maxf(dist, 4.0)), deg_to_rad(7.0), deg_to_rad(20.0))
	var yaw: float = atan2(dir.x, dir.z)
	if cone_warn_mat == null:
		cone_warn_mat = StandardMaterial3D.new()
		cone_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cone_warn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cone_warn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cone_warn_mat.no_depth_test = true
		cone_warn_mat.render_priority = 6
		cone_warn_mat.albedo_color = Color(1.0, 0.12, 0.1, 0.35)
	var warn := MeshInstance3D.new()
	warn.mesh = _sector_mesh(half, false)
	warn.material_override = cone_warn_mat
	warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(warn)
	warn.position = Vector3(from.x, 0.08, from.z)
	warn.rotation.y = yaw
	warn.scale = Vector3.ONE * (dist + 7.0)
	_cone_id += 1
	cones.append({"id": _cone_id, "owner": boss, "t": 0.0, "from": from, "yaw": yaw, "half": half, "warn": warn,
		"ring": null, "wall": null, "rad": float(boss["r"]) * 0.6, "fired": false, "hit": false, "life": 0.0})
	# se queda quieta tomando aire mientras se ve el aviso
	boss["roar"] = SCREAM_WARN + 0.7
	boss["scream_time"] = 0.0
	boss["squash"] = 0.5
	sfx.play("muneca", -3.0, 1.35)


## Cuña de radio 1 que se abre hacia +Z (half: medio ángulo). wall: la pared baja de aire que
## avanza por su borde (UV como la del cilindro de _spawn_wave, para el mismo shader).
func _sector_mesh(half: float, wall: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 24
	for i in n:
		var a0: float = -half + 2.0 * half * float(i) / float(n)
		var a1: float = -half + 2.0 * half * float(i + 1) / float(n)
		var p0 := Vector3(sin(a0), 0.0, cos(a0))
		var p1 := Vector3(sin(a1), 0.0, cos(a1))
		if wall:
			var u0: float = (a0 + PI) / TAU
			var u1: float = (a1 + PI) / TAU
			for v in [[p0, u0, 1.0], [p1, u1, 1.0], [p1 + Vector3.UP, u1, 0.0], [p0, u0, 1.0], [p1 + Vector3.UP, u1, 0.0], [p0 + Vector3.UP, u0, 0.0]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(float(v[1]), float(v[2])))
				st.add_vertex(v[0])
		else:
			for v2 in [Vector3.ZERO, p0, p1]:
				var q: Vector3 = v2
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(q.x * 0.5 + 0.5, q.z * 0.5 + 0.5))
				st.add_vertex(q)
	return st.commit()


func _step_cones(delta: float) -> void:
	var i: int = cones.size() - 1
	while i >= 0:
		var c: Dictionary = cones[i]
		c["t"] = float(c["t"]) + delta
		var performer: Dictionary = c["owner"]
		if performer.has("scream_time"):
			performer["scream_time"] = c["t"]
			performer["roar"] = maxf(SCREAM_WARN + 0.7 - float(c["t"]), 0.0)
			if float(c["t"]) >= SCREAM_WARN + 0.72 or not is_same(performer, boss) or performer["dead"]:
				performer.erase("scream_time")
				performer["roar"] = 0.0
		var from: Vector3 = c["from"]
		if not c["fired"]:
			var owner: Dictionary = c["owner"]
			var warn: MeshInstance3D = c["warn"]
			if owner.is_empty() or owner["dead"] or not is_same(owner, boss) or not (state == State.BOSS or state == State.RUN):
				warn.queue_free()
				cones.remove_at(i)
				i -= 1
				continue
			cone_warn_mat.albedo_color.a = 0.25 + 0.25 * absf(sin(float(c["t"]) * 14.0))
			if float(c["t"]) >= SCREAM_WARN:
				warn.queue_free()
				c["warn"] = null
				c["fired"] = true
				_cone_fire(c)
			i -= 1
			continue
		var rad: float = float(c["rad"]) + 15.0 * delta
		c["rad"] = rad
		c["life"] = float(c["life"]) + delta
		var dist: float = Vector2(squad_x - from.x, squad_z - from.z).length()
		var fade: float = clamp(1.0 - (rad - dist) / 9.0, 0.0, 1.0) if c["hit"] else 1.0
		var ring: MeshInstance3D = c["ring"]
		var wall: MeshInstance3D = c["wall"]
		ring.scale = Vector3(rad, 1.0, rad)
		wall.scale = Vector3(rad, 1.0 + rad * 0.06, rad)
		ring.set_instance_shader_parameter("fade", fade)
		wall.set_instance_shader_parameter("fade", fade)
		if not c["hit"] and rad >= dist - squad_radius() * 0.6:
			c["hit"] = true
			_cone_hit(c)
		if fade <= 0.0 or float(c["life"]) > 3.0:
			ring.queue_free()
			wall.queue_free()
			cones.remove_at(i)
		i -= 1


var scream_mats: Array = []


func _cone_fire(c: Dictionary) -> void:
	var performer: Dictionary = c["owner"]
	var parts: Dictionary = performer["parts"]
	if parts.has("skel"):
		var sk: Skeleton3D = parts["skel"]
		var mouth := sk.global_transform * (sk.get_bone_global_pose(2) * Vector3(0, -0.015, 0.14))
		var ripple := MeshInstance3D.new()
		ripple.mesh = Scenery.cached("onda_boca_muneca", func() -> Mesh:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.42
			ring.outer_radius = 0.48
			ring.rings = 32
			ring.ring_segments = 6
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#ffc5dc")
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material = mat
			return ring)
		level_root.add_child(ripple)
		ripple.global_position = mouth
		ripple.rotation = Vector3(PI * 0.5, float(c["yaw"]), 0)
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var outward := Vector3(sin(float(c["yaw"])), -0.24, cos(float(c["yaw"])))
		var wave := ripple.create_tween().set_parallel(true)
		wave.tween_property(ripple, "position", ripple.position + outward * 3.8, 0.32)
		wave.tween_property(ripple, "scale", Vector3.ONE * 3.0, 0.32)
		wave.tween_property(ripple, "transparency", 1.0, 0.20).set_delay(0.12)
		wave.chain().tween_callback(ripple.queue_free)
	if scream_mats.is_empty():
		for w in [false, true]:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/scream_wave.gdshader")
			m.set_shader_parameter("wall", w)
			scream_mats.append(m)
	var from: Vector3 = c["from"]
	var half: float = c["half"]
	var ring := MeshInstance3D.new()
	ring.mesh = _sector_mesh(half, false)
	ring.material_override = scream_mats[0]
	var wall := MeshInstance3D.new()
	wall.mesh = _sector_mesh(half, true)
	wall.material_override = scream_mats[1]
	for mi in [ring, wall]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level_root.add_child(mi)
		(mi as Node3D).rotation.y = float(c["yaw"])
	ring.position = Vector3(from.x, 0.06, from.z)
	wall.position = Vector3(from.x, 0.0, from.z)
	c["ring"] = ring
	c["wall"] = wall
	if not boss.is_empty():
		boss["squash"] = 0.8
	sfx.play("grito_muneca", 2.0, visual_rng.randf_range(0.95, 1.05))
	# ronda 16: tampoco baja el resto del sonido con el grito de la muñeca (Pablo)
	shake = max(shake, 0.5)
	_vibrate(90)
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.2))) if not boss.is_empty() else Vector2(-1, -1)
	if sp.x >= 0.0:
		# a un lado de la cabeza: encima tapaba la vida de la muñeca
		var sx: float = 170.0 if sp.x < get_viewport().get_visible_rect().size.x * 0.5 else -170.0
		hud.float_text("¡IIIIH!", sp + Vector2(sx, 70), Hud.C_LOSS, Hud.F_H2)


## La onda llega al pelotón: caen los soldados que siguen dentro de la cuña
func _cone_hit(c: Dictionary) -> void:
	if count <= 0:
		return
	var from: Vector3 = c["from"]
	var yaw: float = c["yaw"]
	var half: float = c["half"]
	var n: int = mini(count, offs.size())
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		var px: float = squad_x + o.x - from.x
		var pz: float = squad_z + o.z - from.z
		if absf(wrapf(atan2(px, pz) - yaw, -PI, PI)) < half:
			inside += 1
	# lo lejos que va el centro del pelotón del eje de la cuña
	var cx: float = squad_x - from.x
	var cz: float = squad_z - from.z
	var off: float = absf(cx * cos(yaw) - cz * sin(yaw))
	var power: float = 1.0 - smoothstep(0.2, SCREAM_SAFE, off)
	power *= _dodge_ratio(func(p: Vector3) -> bool: return absf(wrapf(atan2(p.x - from.x, p.z - from.z) - yaw, -PI, PI)) < half)
	var sp: Vector2 = _screen(Vector3(squad_x, 1.5, squad_z))
	if inside == 0 or n == 0 or power <= 0.0:
		if sp.x >= 0.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return
	var lost: int = mini(maxi(2, int(ceil(float(count) * power * float(DIFF[_dl()]["roar"]) * SCREAM_K))), count)
	last_scream_lost = lost
	var before: int = count
	count = max(count - lost, 0)
	_soldier_deaths(min(before - count, 8))
	if sp.x >= 0.0:
		hud.float_text("-%d" % (before - count), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	sfx.play("thud", 0.0, 0.7)
	sfx.voice("dolor", 2.0, 0.3)
	sfx.voice("grito", -4.0, 0.3)
	shake = max(shake, 0.5)
	_vibrate(80)


## Cada medio segundo: ¿puede el pelotón acabar con los jefes que quedan? Vida que les queda
## (los que aún no han peleado, como la tendrán al entrar) entre el fuego de ahora. Si pasa de lo
## que debería durar la pelea (unos 75 s en total), furia.
func _step_rage(delta: float) -> void:
	boss_fight_t += delta
	if _rage_on:
		boss_rage = minf(boss_rage + delta * 0.5, 1.0)
		return
	_rage_check -= delta
	if _rage_check > 0.0:
		return
	_rage_check = 0.5
	var dps_now: float = maxf(_fight_dps(), 1.0)
	var team_hp: float = 0.0
	for b in bosses:
		if b["dead"]:
			continue
		var hp: float = float(b["hp"])
		if b.get("fresh", false):
			hp = maxf(hp, dps_now * float(DIFF[_dl()]["boss_t"]) * 0.35)
		team_hp += hp
	var ttk: float = team_hp / dps_now
	var allowed: float = maxf(75.0 - boss_fight_t, 12.0)
	if ttk > allowed * 1.15 or boss_fight_t > 120.0:
		_rage_on = true
		_rage_count0 = count
		hud.shout_text("¡FURIA!", Color("#FF3B3B"), 72)
		_boss_cry(boss)
		shake = max(shake, 0.6)
		if OS.has_environment("CA_DEBUG"):
			print("  furia t=%.1f vida=%.0f dps=%.0f soldados=%d" % [boss_fight_t, team_hp, dps_now, count])


func _start_snow_melt() -> void:
	var center := Vector3(squad_x, 0.0, squad_z)
	var radius := clampf(squad_radius() * 0.8, 1.8, 2.8)
	var ring := _warn_ring(center + Vector3.UP * 0.16, radius)
	var puddle := MeshInstance3D.new()
	puddle.mesh = Scenery.cached("charco_muneco_nieve", func() -> Mesh: return MeshKit.cylinder(1.0, 0.04, 32))
	puddle.material_override = Scenery.flat_mat(Color("#9FDCEB"), 0.15)
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(puddle)
	puddle.hide()
	_atk_n += 1
	boss["melt"] = {"time": 0.0, "from": boss.pos, "center": center, "radius": radius, "ring": ring, "puddle": puddle, "hit": false, "id": _atk_n}
	boss["eat"] = 0.0
	sfx.play("agua", -3.0)


func _step_snow_melt(delta: float) -> void:
	var melt: Dictionary = boss.melt
	var elapsed := float(melt.time) + delta
	melt.time = elapsed
	var node: Node3D = boss.node
	var height := 1.0 - smoothstep(0.0, 0.34, elapsed)
	var pos: Vector3 = melt.from
	if elapsed >= 0.34 and elapsed < 1.65:
		pos = melt.center
		height = smoothstep(0.80, 1.10, elapsed) * (1.0 - smoothstep(1.40, 1.65, elapsed))
	elif elapsed >= 1.65:
		height = smoothstep(1.68, 2.0, elapsed)
	node.position = pos
	boss.pos = pos
	_animate_bear(boss, delta, 0.0)
	node.visible = height > 0.005
	node.scale = float(boss.base_scale) * Vector3(1.0 + 0.24 * (1.0 - height), maxf(0.005, height), 1.0 + 0.24 * (1.0 - height))
	var puddle: MeshInstance3D = melt.puddle
	var spread := lerpf(0.1, float(melt.radius), 1.0 - height)
	puddle.position = pos + Vector3.UP * 0.11
	puddle.scale = Vector3(spread, 1.0, spread * 0.85)
	puddle.visible = height < 0.98
	if elapsed >= 0.98 and not melt.hit:
		melt.hit = true
		(melt.ring as Node3D).hide()
		var lost := _crush_in_circle(melt.center, melt.radius, float(DIFF[_dl()]["ball_hit"]))
		Fx.confetti(level_root, melt.center + Vector3.UP, Color.SNOW, 24)
		sfx.play("thud", -1.0, 0.8)
		hud.float_text("-%d" % lost if lost else "¡ESQUIVADO!", _screen(melt.center + Vector3.UP), Hud.C_LOSS if lost else Hud.C_CYAN, Hud.F_BODY)
	if elapsed >= 2.0:
		_clear_snow_melt()


func _clear_snow_melt() -> void:
	if not boss.has("melt"):
		return
	var node: Node3D = boss.node
	node.show()
	node.scale = Vector3.ONE * float(boss.base_scale)
	(boss.melt.ring as Node3D).queue_free()
	(boss.melt.puddle as Node3D).queue_free()
	boss.erase("melt")


## Conejo: salta sobre el pelotón; un círculo rojo avisa de dónde va a caer
func _bunny_leap_start(who: String = "conejo") -> void:
	var sx: float = clamp(squad_x, -TRACK_HALF + 1.5, TRACK_HALF - 1.5)
	var rad: float = clamp(squad_radius() * 0.85, 2.2, 3.4)
	var c := Vector3(sx, 0.16, squad_z - squad_radius() * 0.3)
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = 0.04
	cm.radial_segments = 36
	ring.mesh = cm
	if giant_mat == null:
		giant_mat = StandardMaterial3D.new()
		giant_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		giant_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		giant_mat.albedo_color = Color(1.0, 0.12, 0.1, 0.38)
	ring.material_override = giant_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# borde rojo intenso que se ve por encima del pelotón (si no, los soldados tapan el aviso)
	var edge := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad - 0.32
	tm.outer_radius = rad
	tm.rings = 48
	tm.ring_segments = 6
	edge.mesh = tm
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em.albedo_color = Color(1.0, 0.1, 0.08, 0.9)
	em.no_depth_test = true
	em.render_priority = 8
	edge.material_override = em
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(edge)
	level_root.add_child(ring)
	ring.position = c
	boss["leap"] = {"t": 0.0, "from": boss["pos"], "c": c, "rad": rad, "ring": ring,
		"to": Vector3(sx, 0.0, squad_z - squad_radius() - float(boss["r"]) * 0.7)}
	boss["squash"] = 1.0
	if who == "pato":
		# pato descosido: aletea, grazna y se lanza en picado sobre el centro del pelotón
		sfx.play("pato_aleteo", 0.0, visual_rng.randf_range(0.95, 1.05))
		var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.5)))
		if sp.x >= 0.0:
			hud.float_text("¡EN PICADO!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)
	else:
		_bunny_voice()


func _step_bunny_leap(delta: float) -> bool:
	if not boss.has("leap"):
		return false
	var lp: Dictionary = boss["leap"]
	lp["t"] = float(lp["t"]) + delta
	var ring: MeshInstance3D = lp["ring"]
	ring.scale = Vector3.ONE * (1.0 + sin(t * 18.0) * 0.05)
	giant_mat.albedo_color.a = 0.3 + 0.25 * absf(sin(t * 9.0))
	# se agacha un momento, salta alto y cae
	var u: float = clamp((float(lp["t"]) - 0.35) / 1.0, 0.0, 1.0)
	var a: Vector3 = lp["from"]
	var b: Vector3 = lp["to"]
	var p: Vector3 = a.lerp(b, u)
	boss["pos"] = p
	(boss["node"] as Node3D).position = p + Vector3(0, sin(u * PI) * 11.0, 0)
	_animate_bear(boss, delta, 1.5)
	if u < 1.0:
		return true
	# aterriza: aplasta a los soldados que siguen dentro del círculo
	var c: Vector3 = lp["c"]
	var rad: float = lp["rad"]
	ring.queue_free()
	boss.erase("leap")
	var n: int = mini(count, offs.size())
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		if Vector2(squad_x + o.x - c.x, squad_z + o.z - c.z).length() < rad:
			inside += 1
	_spawn_wave(b, 1.2, true)
	Fx.smoke(level_root, b + Vector3(0, 0.3, 0), 20)
	sfx.play("thud", 4.0, 0.5)
	shake = max(shake, 0.8)
	_vibrate(120)
	var sp: Vector2 = _screen(Vector3(c.x, 1.2, c.z))
	if inside == 0 or n == 0:
		if sp.x >= 0.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return true
	var lost: int = int(ceil(float(count) * float(inside) / float(n) * float(DIFF[_dl()]["ball_hit"]) * 1.1))
	var before: int = count
	count = max(count - lost, 0)
	_soldier_deaths(mini(before - count, 8))
	Fx.confetti(level_root, Vector3(c.x, 0.6, c.z), Color("#3FBF3F"), 24)
	if sp.x >= 0.0:
		hud.float_text("-%d" % (before - count), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	sfx.voice("dolor")
	return true


## Un jefe cae pero quedan compañeros: K.O. con explosión de relleno y entra el siguiente
func _boss_ko() -> void:
	var b: Dictionary = boss
	b["dead"] = true
	b["active"] = false
	kills += 1
	_boss_cry(b)
	sfx.play("boom", 2.0)
	shake = 0.9
	_vibrate(200)
	_fall_effects(b, false)
	if b.has("leap"):
		(b["leap"]["ring"] as Node3D).queue_free()
		b.erase("leap")
	hud.shout_text("¡K.O.!", Color("#FFE23B"), 90)
	# entra el más entero (los que aún no han peleado, primero)
	var next: Dictionary = {}
	var best: float = -1.0
	for o in bosses:
		if o["dead"]:
			continue
		var f: float = 2.0 if o.get("fresh", false) else float(o["hp"]) / max(float(o["max"]), 1.0)
		if f > best:
			best = f
			next = o
	if not next.is_empty():
		_tag_in(next)


func _bosses_left() -> int:
	var n: int = 0
	for b in bosses:
		if not b["dead"]:
			n += 1
	return n


func _dodge(pos: Vector3, rabid: bool) -> float:
	var v: float = 0.0
	for g in nades:
		if float(g["t"]) < 0.2:
			continue   # tarda un poco en verla
		var to: Vector3 = g["to"]
		var dx: float = pos.x - to.x
		var dz: float = pos.z - to.z
		var reach: float = GRENADE_R + 1.3
		if dx * dx + dz * dz < reach * reach:
			var side: float = signf(dx) if absf(dx) > 0.05 else (1.0 if pos.x < 0.0 else -1.0)
			if absf(pos.x + side * 1.2) > TRACK_HALF:
				side = -side
			v += side * (4.4 if rabid else 2.7)
	return clamp(v, -4.6, 4.6)


# ------------------------------------------------------------ tienda y especiales

func _uniform_pattern(key: String) -> int:
	for u in UNIFORMS:
		if u.key == key:
			return int(u.get("pattern", 0))
	return 0


func training_choices() -> Array:
	var choices: Array = []
	for u in UNIFORMS:
		if u.has("pattern") and not uniforms_owned.has(u.key):
			choices.append({"key": u.key, "name": u.name})
			break
	var arm: Dictionary = START_ARMS[training_claims % START_ARMS.size()]
	choices.append({"key": arm.key, "name": WEAPONS[arm.key].name})
	return choices


func claim_training_reward(key: String) -> bool:
	if training_rewards <= 0:
		return false
	for choice in training_choices():
		if choice.key != key:
			continue
		if arms.has(key):
			arms[key] += 1
		else:
			uniforms_owned.append(key)
		training_rewards -= 1
		training_claims += 1
		_save()
		return true
	return false


func _uniform_hsv(key: String) -> Vector3:
	for u in UNIFORMS:
		if String(u["key"]) == key:
			return u["hsv"]
	return Vector3(0.0, 1.0, 1.0)


func _icon(name: String) -> Texture2D:
	if not shop_icons.has(name):
		var path: String = "res://assets/ui/icon_%s.png" % name
		shop_icons[name] = load(path) if ResourceLoader.exists(path) else null
	return shop_icons[name]


const INSIGNIA_MAX := {"sarg": 8, "cap": 4}


func insignia_cost(key: String) -> int:
	return int(INSIGNIAS[key]["price"]) * (int(upgrades.get(key, 0)) + 1)


func _on_shop_open() -> void:
	_refresh_shop()
	hud.show_shop()


## Nivel de cuartel que hace falta para comprar algo (0 si no tiene candado)
func hq_lock(key: String) -> int:
	var need: int = int(HQ_UNLOCK.get(key, 1))
	return need if need > hq_level else 0


## Lo que abre el nivel lv del cuartel, para la tarjeta de mejorar
func _hq_opens(lv: int) -> String:
	var names: Array = []
	for k in HQ_UNLOCK:
		if int(HQ_UNLOCK[k]) != lv:
			continue
		var kind: String = String(k).substr(0, 3)
		var key: String = String(k).substr(3)
		match kind:
			"sp_":
				names.append(_cap1(tr(String(SPECIALS[key]["name"]))))
			"in_":
				names.append(tr("sargentos de salida" if key == "sarg" else "capitanes de salida"))
			"co_":
				names.append(tr(_corps_short(key)))
			"ar_":
				var wn: String = _cap1(tr(String(WEAPONS[key]["name"])))
				# las armas nuevas del cuartel salen además en las puertas de arma
				var new_arm: bool = key in ["agua", "mortero", "lanzacohetes"]
				names.append(tr("%s en puertas y armería" if new_arm else "%s para empezar") % wn)
	var txt: String = ""
	for i in names.size():
		txt += ("" if i == 0 else (" %s " % tr("y") if i == names.size() - 1 else ", ")) + String(names[i])
	return txt + ".\n" + tr("La base gana %s.") % tr(String(HQ_LOOK[lv]))


## «MISIL» -> «Misil» (los nombres de la tienda van en mayúsculas)
static func _cap1(s: String) -> String:
	return s.substr(0, 1) + s.substr(1).to_lower()


func _corps_short(key: String) -> String:
	if key == "seal":
		return "Hombres rana"
	if key == "desembarco":
		return "Desembarco americano"
	var n: String = String(_corps_def(key).get("name", key))
	var out: String = ""
	for w in n.split(" "):
		var lw: String = w.to_lower()
		out += ("" if out == "" else " ") + (lw if lw in ["de", "la", "el"] and out != "" else lw.capitalize())
	return out.replace("Sas", "SAS")


func _hq_ranks() -> Array:
	var r: Array = []
	for i in mini(int(upgrades.get("sarg", 0)), 2):
		r.append(0)
	for i in mini(int(upgrades.get("cap", 0)), 2):
		r.append(1)
	return r


func _mejora_lock(key: String) -> int:
	var have: int = int(upgrades.get(key, 0))
	if have < MEJORAS_PER_HQ * hq_level:
		return 0
	return have / MEJORAS_PER_HQ + 1


func _refresh_shop() -> void:
	# 6 dic: con anuncios disponibles, los de un uso se pueden llevar gratis (o probar si tienen
	# candado) y los cuerpos de élite probar en una misión
	var ads: bool = monet != null and monet.ads_available()
	# armería: especiales de un solo uso
	# (5 dic) en dos secciones: los de un golpe y los que van un rato con el pelotón
	var esp: Array = [{"section": "ESPECIALES"}]
	for k in SPECIALS:
		if not COMPANIONS.has(k):
			esp.append(_special_card(k))
	esp.append({"section": "ACOMPAÑAN AL PELOTÓN"})
	for k in COMPANIONS:
		esp.append(_special_card(k))
	# armas para empezar: la elegida (borde amarillo) sale con el pelotón en la próxima misión
	esp.append({"section": "ARMAS PARA EMPEZAR"})
	esp.append({"key": "ar_", "title": "SIN ARMA", "desc": "Sales solo con los fusiles. Las armas compradas se guardan para otra misión.",
		"icon": _icon("soldado"), "badge": "Elegido" if arm_pick == "" else "",
		"btn": "ELEGIDO" if arm_pick == "" else "ELEGIR", "color": Hud.C_OFF if arm_pick == "" else Hud.C_BLUE,
		"enabled": arm_pick != "", "selected": arm_pick == ""})
	for a in START_ARMS:
		var ak: String = a["key"]
		var an: int = int(arms[ak])
		var picked: bool = arm_pick == ak and an > 0
		var ap: int = a["price"]
		var take: bool = an > 0 and not picked
		esp.append({"key": "ar_" + ak, "title": WEAPONS[ak]["name"], "desc": a["desc"], "icon": _icon(ak),
			"lock": 0 if an > 0 else hq_lock("ar_" + ak),
			"badge": (tr("La llevas · tienes %d") % an) if picked else (tr("Tienes %d") % an),
			"btn": "LLEVAR" if take else tr("COMPRAR") + "\n%d" % ap, "color": Hud.C_BLUE if take else Hud.C_GREEN,
			"enabled": take or coins >= ap, "selected": picked,
			"ad": "ar_" + ak if ads else "", "ad_btn": "▶ PROBAR" if hq_lock("ar_" + ak) > 0 else "▶ GRATIS"})
	# reclutas: rangos de salida y cuerpos de élite
	var rec: Array = [{"section": "RANGOS DE SALIDA"}]
	for k in ["sarg", "cap"]:
		var e2: Dictionary = INSIGNIAS[k]
		var c2: int = insignia_cost(k)
		var have: int = int(upgrades.get(k, 0))
		var full: bool = have >= int(INSIGNIA_MAX[k])
		rec.append({"key": "in_" + k, "title": e2["name"], "desc": e2["desc"], "icon": _icon("sargento" if k == "sarg" else "capitan"),
			"lock": 0 if full else hq_lock("in_" + k),
			"badge": tr("Llevas %d") % have, "btn": "MÁXIMO" if full else tr("MEJORAR") + "\n%d" % c2,
			"color": Hud.C_OFF if full else Hud.C_ORANGE, "enabled": not full and coins >= c2})
	rec.append({"section": "CUERPOS DE ÉLITE"})
	rec.append({"key": "co_", "title": "TROPA NORMAL", "desc": "Soldaditos verdes de siempre, sin ventaja. Llevan el color del uniforme.",
		"icon": _icon("soldado"), "badge": "Puesto" if corps == "" else "",
		"btn": "PUESTO" if corps == "" else "PONER", "color": Hud.C_OFF if corps == "" else Hud.C_BLUE,
		"enabled": corps != "", "selected": corps == ""})
	for c in CORPS:
		var ck: String = c["key"]
		var have2: bool = corps_owned.has(ck)
		var worn: bool = corps == ck
		var cp: int = c["price"]
		var trial: bool = corps_trial == ck
		rec.append({"key": "co_" + ck, "title": "%s (%s)" % [tr(c["name"]), tr(c["from"])], "desc": c["desc"], "icon": _icon("elite_" + ck),
			"lock": 0 if have2 or trial else hq_lock("co_" + ck),
			"ad": "co_" + ck if ads and not have2 and not trial else "", "ad_btn": "▶ PROBAR",
			"badge": "De prueba en la próxima misión" if trial else ("Puesto" if worn else ("Ya es tuyo" if have2 else "")),
			"btn": "PUESTO" if worn else ("PONER" if have2 else tr("COMPRAR") + "\n%d" % cp),
			"color": Hud.C_OFF if worn else (Hud.C_BLUE if have2 else Hud.C_GREEN),
			"enabled": not worn and (have2 or coins >= cp), "selected": worn})
	# sastre: uniformes
	var uni: Array = []
	for u in UNIFORMS:
		var key: String = u["key"]
		var owned: bool = uniforms_owned.has(key)
		var on: bool = uniform == key
		var price2: int = u.get("price", 0)
		var exclusive: bool = u.has("pattern") and not owned
		uni.append({"key": "un_" + key, "title": u["name"], "icon": _icon("soldado"), "hsv": u["hsv"], "pattern": u.get("pattern", 0),
			"badge": "Puesto" if on else ("Ya es tuyo" if owned else ""),
			"btn": "ENTRENAMIENTO" if exclusive else "PUESTO" if on else ("PONER" if owned else tr("COMPRAR") + "\n%d" % price2),
			"color": Hud.C_OFF if on else (Hud.C_BLUE if owned else Hud.C_GREEN),
			"enabled": not exclusive and not on and (owned or coins >= price2), "selected": on})
	# mejoras para siempre (antes, los dos botones naranjas del menú)
	var mej: Array = []
	var mdef: Array = [["cuartel", "BARRACONES", "Empiezas cada misión con 2 soldados más.", "soldado"],
		["taller", "TALLER", "Tus soldados hacen un 15 % más de daño.", "ametralladora"]]
	for m in mdef:
		var mk: String = m[0]
		var mc: int = upgrade_cost(mk)
		var lk: int = _mejora_lock(mk)
		var top: bool = lk > Cuartel.MAX_LEVEL
		mej.append({"key": "mj_" + mk, "title": m[1], "desc": m[2], "icon": _icon(m[3]), "lock": 0 if top else lk,
			"badge": tr("Nivel %d") % int(upgrades.get(mk, 0)), "btn": "MÁXIMO" if top else tr("MEJORAR") + "\n%d" % mc,
			"color": Hud.C_OFF if top else Hud.C_ORANGE, "enabled": not top and coins >= mc})
	hud.set_shop({"armeria": esp, "reclutas": rec, "sastre": uni, "mejoras": mej, "botones": _botones_cards(ads)}, coins)
	var next: Dictionary = {}
	if hq_level < Cuartel.MAX_LEVEL:
		var nd: Dictionary = Cuartel.LEVELS[hq_level]
		next = {"name": tr("NIVEL %d · %s") % [hq_level + 1, tr(nd["name"])], "price": int(nd["price"]),
			"opens": _hq_opens(hq_level + 1), "enabled": coins >= int(nd["price"])}
	hud.set_hq(hq_level, String(Cuartel.LEVELS[hq_level - 1]["name"]), next)
	hud.cuartel.set_state(hq_level, corps_owned, corps, _hq_ranks())


func _special_card(k: String) -> Dictionary:
	var e: Dictionary = SPECIALS[k]
	var price: int = e["price"]
	var ads: bool = monet != null and monet.ads_available()
	return {"key": "sp_" + k, "title": e["name"], "desc": e["desc"], "icon": _icon(k), "lock": hq_lock("sp_" + k),
		"badge": tr("Tienes %d") % int(specials[k]), "btn": tr("COMPRAR") + "\n%d" % price, "color": Hud.C_GREEN, "enabled": coins >= price,
		"ad": "sp_" + k if ads else "", "ad_btn": "▶ PROBAR" if hq_lock("sp_" + k) > 0 else "▶ GRATIS"}


## 6 dic: pestaña BOTONES del cuartel: botones gratis con un anuncio y paquetes de Google Play
func _botones_cards(ads: bool) -> Array:
	var out: Array = [{"section": "GRATIS"}]
	var left: int = monet.ads_left() if monet else 0
	out.append({"key": "ad:coins", "title": tr("%d BOTONES GRATIS") % Monetizacion.AD_COINS,
		"desc": "Mira un anuncio corto entero. Los anuncios también te dan especiales, armas para empezar y cuerpos de élite de prueba.",
		"icon": null, "coin_icon": true, "badge": (tr("Te quedan %d anuncios hoy") % left) if left > 0 else "Mañana más",
		"btn": "▶ VER\nANUNCIO", "enabled": ads})
	out.append({"section": "PAQUETES"})
	var can: bool = monet != null and monet.can_buy()
	for p in Monetizacion.PACKS:
		var id: String = p["id"]
		out.append({"key": "bt_" + id, "title": String(p["name"]), "desc": tr("%s botones para el cuartel. Cualquier compra quita para siempre los anuncios entre misiones.") % _miles(int(p["coins"])),
			"icon": null, "coin_icon": true, "badge": String(p["extra"]), "btn": monet.price_of(id) if monet else String(p["price"]),
			"color": Hud.C_ORANGE, "enabled": can})
	if monet and monet.privacy_required():
		out.append({"key": "pv_", "title": "PRIVACIDAD DE LOS ANUNCIOS", "desc": "Cambia lo que aceptaste sobre los anuncios.",
			"icon": _icon("soldado"), "btn": "OPCIONES", "color": Hud.C_BLUE})
	return out


func _miles(n: int) -> String:
	var t: String = str(n)
	var out: String = ""
	while t.length() > 3:
		out = "." + t.right(3) + out
		t = t.left(t.length() - 3)
	return t + out


func _on_coins_granted(n: int, _why: String) -> void:
	if weekly.active:
		# Compra ya consolidada por facturación durante el reto.
		if not skip_save:
			var cf := ConfigFile.new()
			cf.load(SAVE_PATH)
			cf.set_value("p","coins",coins+n)
			cf.save(SAVE_PATH)
		coins += n
		return
	coins += n
	_save()
	sfx.play("pickup", -2.0, 1.1)
	sfx.voice("hurra", -2.0, 0.0)
	hud.toast(tr("¡+%s botones!") % _miles(n))
	_refresh_menu()


## Reanudar en el encuadre y separación de entrada al ring, conservando la vida
## del jefe, el progreso, el armamento y el reloj de dificultad. No se reinicia la misión.
func _reset_boss_rescue() -> void:
	if titan == null and not boss.is_empty() and not boss.get("dead", false):
		# Cancelar ataques que se quedaron congelados al aparecer el anuncio.
		_clear_snow_melt()
		_laser_clear()
		_gaze_clear()
		if is_instance_valid(_charge_strip):
			_charge_strip.hide()
		for hazards: Array in [pballs, waves, cones, eyes, jacks, cbombs]:
			for hazard: Dictionary in hazards:
				for key in ["node", "ring", "wall", "warn"]:
					var n: Variant = hazard.get(key)
					if is_instance_valid(n):
						(n as Node).queue_free()
			hazards.clear()
		for n: Variant in [boss.get("held_prop"), boss.get("held_ball"), boss.get("leap", {}).get("ring")]:
			if is_instance_valid(n):
				(n as Node).queue_free()
		for key in ["held_prop", "held_ball", "ball_time", "ball_start", "release_kind", "release_time", "released", "leap", "scream_time", "gait_position"]:
			boss.erase(key)
		for key in ["sw_t", "lz_t", "ch_t", "ey_t", "gz_t"]:
			boss[key] = -1.0
		for key in ["eat", "lunge", "roar", "squash", "ey_f", "clack", "bite_open", "motion_stride"]:
			boss[key] = 0.0
		boss["throw_cd"] = 1.4
		var node: Node3D = boss["node"]
		var start := Vector3(0.0, 0.0, squad_z - 15.0)
		if boss.get("tstate", "") == "enter":
			# Si la derrota ocurrió durante un relevo, no saltarse su entrada.
			boss["leap_t"] = 0.0
			boss["leap_from"] = boss["bench"]
			boss["leap_to"] = start
			start = boss["bench"]
		boss["pos"] = start
		node.position = start
		node.rotation = Vector3.ZERO
		squad_x = 0.0
		target_x = 0.0
		_animate_bear(boss, 0.0, 0.0)
		_sync_soldiers(0.0)
	# Resolver la cámara antes del primer fotograma de vuelta, no recuperar
	# lentamente el zoom de la derrota con cero soldados.
	boss_dolly = 0.0
	shake = 0.0
	fov_kick = 0.0
	fov_kick_prev = 0.0
	_update_camera(1.0)


## Premio de un anuncio visto entero
func _on_ad_rewarded(tag: String) -> void:
	if tag.contains(":"):
		if tag.get_slice(":", 1) != str(_attempt) or state != State.END:
			return
		var offer := tag.get_slice(":", 0)
		if offer == "rescue" and _resume_state >= 0:
			count = maxi(1, ceili(peak_count * 0.5))
			state = _resume_state
			_resume_state = -1
			boss_eat_timer = maxf(boss_eat_timer, 1.0)
			if state == State.BOSS:
				_reset_boss_rescue()
			hud.rescue.hide()
			hud.shout_text(tr("¡REFUERZOS!"), Hud.C_GAIN, 52)
			return
		if offer == "armed" and _result_ad == "soldiers":
			var supply := {}
			for key in specials:
				if int(specials[key]) > 0:
					supply[key] = int(specials[key])
			if supply.is_empty():
				supply["misil"] = 2
			_on_retry()
			_trial_specials = supply
			_refresh_specials_hud()
			return
		if _result_ad.is_empty() or offer != _result_ad:
			return
		_result_ad = ""
		tag = offer
	var kind: String = tag.substr(0, 3)
	var k: String = tag.substr(3)
	var msg: String = ""
	match kind:
		"coi":   # "coins"
			coins += Monetizacion.AD_COINS
			msg = tr("¡+%d botones!") % Monetizacion.AD_COINS
		"sp_":
			if specials.has(k):
				specials[k] = int(specials[k]) + 1
				msg = tr("¡%s para la próxima misión!") % tr(String(SPECIALS[k]["name"]))
		"ar_":
			if arms.has(k):
				arms[k] = int(arms[k]) + 1
				arm_pick = k
				msg = tr("¡%s para empezar la próxima misión!") % tr(String(WEAPONS[k]["name"]))
		"co_":
			if corps_trial == "":
				corps_before = corps
			corps_trial = k
			corps = k
			msg = tr("¡%s de prueba en la próxima misión!") % tr(_corps_short(k)).to_upper()
			setup_level()
		"dou":   # "double"
			var g: int = int(last_stats.get("gain", 0))
			coins += g
			last_stats["gain"] = g * 2
			msg = tr("¡Botones doblados! +%d") % g
			_result_ad = ""
			hud.set_result_ad("")
		"sol":   # "soldiers"
			ad_soldiers = Monetizacion.AD_SOLDIERS
			_result_ad = ""
			hud.set_result_ad("")
			_save()
			_on_retry()
			return
	if msg == "":
		return
	sfx.play("pickup", -2.0, 1.1)
	sfx.voice("hurra", -2.0, 0.0)
	hud.toast(msg)
	_save()
	if kind == "co_":
		_apply_soldier_look()
	_refresh_menu()


func _on_shop_buy(key: String) -> void:
	var kind: String = key.substr(0, 3)
	var k: String = key.substr(3)
	var ok: bool = false
	var hq_up: bool = false
	# candado del cuartel: lo que ya se tiene se puede seguir poniendo
	var locked: bool = hq_lock(key) > 0
	match kind:
		"bt_":
			monet.buy(k)
			return
		"pv_":
			monet.open_privacy()
			return
		"hq_":
			if hq_level < Cuartel.MAX_LEVEL:
				var price0: int = int(Cuartel.LEVELS[hq_level]["price"])
				if coins >= price0:
					coins -= price0
					hq_level += 1
					ok = true
					hq_up = true
		"ar_":
			if k == "":
				if arm_pick == "":
					return
				arm_pick = ""
				ok = true
			elif arms.has(k):
				if int(arms[k]) > 0 and arm_pick != k:
					arm_pick = k
					ok = true
				elif not locked:
					var ap: int = _arm_price(k)
					if coins >= ap:
						coins -= ap
						arms[k] = int(arms[k]) + 1
						arm_pick = k
						ok = true
		"sp_":
			var price: int = SPECIALS[k]["price"]
			if coins >= price and not locked:
				coins -= price
				specials[k] = int(specials[k]) + 1
				ok = true
		"in_":
			var c: int = insignia_cost(k)
			if coins >= c and int(upgrades.get(k, 0)) < int(INSIGNIA_MAX[k]) and not locked:
				coins -= c
				upgrades[k] = int(upgrades.get(k, 0)) + 1
				ok = true
		"mj_":
			var mc: int = upgrade_cost(k)
			if coins >= mc and _mejora_lock(k) == 0:
				coins -= mc
				upgrades[k] = int(upgrades.get(k, 0)) + 1
				ok = true
		"co_":
			if corps_trial != "":
				corps = corps_before
				corps_trial = ""
				ok = k == corps   # quitar la prueba ya es un cambio aunque se vuelva al de antes
			if corps == k:
				if ok:
					_save()
					setup_level()
					_refresh_menu()
				return
			if k == "" or corps_owned.has(k):
				corps = k
				ok = true
			elif not locked:
				var cd: Dictionary = _corps_def(k)
				if not cd.is_empty() and coins >= int(cd["price"]):
					coins -= int(cd["price"])
					corps_owned.append(k)
					corps = k
					ok = true
		"un_":
			if uniform == k:
				return
			if uniforms_owned.has(k):
				uniform = k
				ok = true
			else:
				for u in UNIFORMS:
					if String(u["key"]) == k and u.has("price") and coins >= int(u["price"]):
						coins -= int(u["price"])
						uniforms_owned.append(k)
						uniform = k
						ok = true
	if not ok:
		sfx.play("gate_bad", -8.0)
		return
	if hq_up:
		sfx.play("gate_good")
		sfx.voice("hurra", -2.0, 0.0)
	else:
		sfx.play("pickup", -2.0, 1.1)
	_save()
	if kind == "un_":
		_apply_soldier_look()
	elif kind in ["co_", "in_", "mj_"]:
		setup_level()   # el pelotón del menú sale ya con su gorro, sus rangos y sus soldados de más
	_refresh_menu()
	_refresh_shop()
	if hq_up:
		hud.cuartel.celebrate(hq_level)


func _arm_price(key: String) -> int:
	for a in START_ARMS:
		if String(a["key"]) == key:
			return int(a["price"])
	return 999999


func _refresh_specials_hud() -> void:
	if hud == null:
		return
	var active: Dictionary = {}
	if not tank.is_empty():
		active["tanque"] = max(float(tank["life"]), 0.01)
	if not hero.is_empty():
		active["super"] = max(float(hero["life"]), 0.01)
	if not missiles.is_empty():
		active["misil"] = 0.01
	if not bomber.is_empty():
		active["bombardero"] = 0.01
	if not bowl.is_empty():
		active["bolos"] = 0.01
	if not fw.is_empty():
		active["fuegos"] = 0.01
	for k in ["jeep", "heli", "perro", "dron", "medico", "ingeniero"]:
		var d: Dictionary = _special_on(k)
		if not d.is_empty():
			active[k] = max(float(d.get("life", 0.0)), 0.01)
	var stock := specials if _trial_specials.is_empty() else specials.duplicate()
	for key in _trial_specials:
		stock[key] = int(stock.get(key, 0)) + int(_trial_specials[key])
	hud.set_specials(stock, active, state == State.RUN or state == State.BOSS)


## Estado del especial que está en marcha ({} si no hay ninguno de ese tipo)
func _special_on(key: String) -> Dictionary:
	match key:
		"tanque":
			return tank
		"super":
			return hero
		"misil":
			return {"on": true} if not missiles.is_empty() else {}
		"bombardero":
			return bomber
		"bolos":
			return bowl
		"fuegos":
			return fw
		"jeep":
			return jeep
		"heli":
			return heli
		"perro":
			return dog
		"dron":
			return drone
		"medico":
			return medic
		"ingeniero":
			return eng
	return {}


## Lanza un especial comprado (botón de la derecha en partida). Uno de cada tipo a la vez.
func use_special(key: String) -> void:
	if state != State.RUN and state != State.BOSS:
		return
	if flank != null and flank.busy():
		return   # en el ataque por el flanco solo se apunta
	if int(specials.get(key, 0)) + int(_trial_specials.get(key, 0)) <= 0:
		return
	if not _special_on(key).is_empty():
		return
	if int(_trial_specials.get(key, 0)) > 0:
		_trial_specials[key] -= 1
	else:
		specials[key] = int(specials[key]) - 1
	if key in INFERNO_ARMAMENT:
		_special_weapon_used = true
	_record_inferno_deployment(key)
	_save()
	match key:
		"misil":
			_launch_missile()
		"tanque":
			_launch_tank()
		"super":
			_launch_hero()
		"bombardero":
			_launch_bomber()
		"bolos":
			_launch_bowl()
		"fuegos":
			_launch_fireworks()
		"jeep":
			_launch_jeep()
		"heli":
			_launch_heli()
		"perro":
			_launch_dog()
		"dron":
			_launch_drone()
		"medico":
			_launch_medic()
		"ingeniero":
			_launch_eng()
	sfx.say(key, 2)
	_vibrate(40)
	_refresh_specials_hud()


func _inferno_loadout() -> Vector2i:
	var weapons := 0
	var troops := int(int(upgrades.get("sarg", 0)) > 0) + int(int(upgrades.get("cap", 0)) > 0)
	for key in _inferno_deployed:
		if key in INFERNO_ARMAMENT or arms.has(key):
			weapons += 1
		elif key in INFERNO_REINFORCEMENTS:
			troops += 1
	return Vector2i(weapons, INFERNO_REQUIREMENT if not corps.is_empty() else troops)


func _record_inferno_deployment(key: String) -> void:
	if difficulty != INFERNO or _inferno_unlocked or _inferno_deployed.has(key):
		return
	_inferno_deployed[key] = true
	var deployed := _inferno_loadout()
	_inferno_unlocked = mini(deployed.x, deployed.y) >= INFERNO_REQUIREMENT


func _step_specials(delta: float) -> void:
	_step_missiles(delta)
	_step_air_planes(delta)
	_step_tank(delta)
	_step_hero(delta)
	_step_bombs(delta)
	_step_bowl(delta)
	_step_fireworks(delta)
	_step_companions(delta)
	if not bomber.is_empty() and int(bomber["dropped"]) >= BOMB_N and bombs.is_empty():
		bomber = {}


## Los grandes (oso grande y jefe en su pelea): el tanque y el súper soldado no se meten dentro
func _big_enemies() -> Array:
	var out: Array = []
	for zb in zombies:
		if zb["big"] and zb["active"] and not zb["dead"]:
			out.append(zb)
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		out.append(boss)
	return out


## Peluche pequeño que choca con el tanque o con el súper soldado: aplastado
func _crush_small(p: Vector3, hx: float, hz: float, snd: String) -> void:
	for zb in zombies:
		if zb["dead"] or not zb["active"] or zb["big"]:
			continue
		var zp: Vector3 = zb["pos"]
		var rr: float = float(zb["r"]) * 0.3
		if absf(zp.x - p.x) < hx + rr and absf(zp.z - p.z) < hz + rr:
			_kill_zombie(zb, true)
			sfx.play(snd, -4.0, visual_rng.randf_range(0.8, 1.05), 0.08)
			shake = max(shake, 0.12)


## Objetivo más cercano por delante (peluches y jefe; los barriles no)
func _nearest_target(p: Vector3, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = max_d
	for tg in _targets():
		if tg["dead"] or tg.has("reward"):
			continue
		var tp: Vector3 = tg["pos"]
		if tp.z > p.z + 1.0:
			continue
		var d: float = Vector2(tp.x - p.x, tp.z - p.z).length() - float(tg["r"])
		if d < bd:
			bd = d
			best = tg
	return best


# ---- misil: cae del cielo sobre el jefe, el oso grande o la horda más apretada

func _missile_target() -> Dictionary:
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		return boss
	var best: Dictionary = {}
	var best_s: float = -1.0e9
	for zb in zombies:
		if zb["dead"]:
			continue
		var zp: Vector3 = zb["pos"]
		var ahead: float = squad_z - zp.z
		if ahead < 6.0 or ahead > 38.0:
			continue
		var n: float = 12.0 if zb["big"] else 0.0
		if not zb["big"]:
			for o in zombies:
				if not o["dead"] and (o["pos"] as Vector3).distance_to(zp) < 6.0:
					n += 1.0
		var sc: float = n - ahead * 0.15
		if sc > best_s:
			best_s = sc
			best = zb
	return best


func _launch_missile() -> void:
	if missile_mesh == null:
		missile_mesh = MeshKit.missile()
	var tg: Dictionary = _missile_target()
	var to: Vector3 = (tg["pos"] as Vector3) if not tg.is_empty() else Vector3(squad_x, 0.0, squad_z - 20.0)
	to.y = 0.0
	var node := MeshInstance3D.new()
	node.mesh = missile_mesh
	node.scale = Vector3.ONE * 3.4
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	# entra desde arriba y por detrás de la cámara, y acelera al caer
	var from: Vector3 = to + Vector3(rng.randf_range(-4.0, 4.0), 34.0, 24.0)
	node.global_position = from
	missiles.append({"node": node, "from": from, "to": to, "tg": tg, "t": 0.0, "dur": 1.1})
	sfx.play("rocket", 3.0, 0.5)
	hud.shout_text("¡MISIL!", Hud.C_RED, 84)


func _step_missiles(delta: float) -> void:
	var i: int = missiles.size() - 1
	while i >= 0:
		var m: Dictionary = missiles[i]
		var tg: Dictionary = m["tg"]
		if not tg.is_empty() and not tg["dead"]:
			var tp: Vector3 = tg["pos"]
			m["to"] = Vector3(tp.x, 0.0, tp.z)
		m["t"] = float(m["t"]) + delta
		var u: float = clamp(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
		var from: Vector3 = m["from"]
		var to: Vector3 = m["to"]
		var p: Vector3 = from.lerp(to, u * u)
		var node: MeshInstance3D = m["node"]
		node.global_position = p
		node.look_at(p + (to - from), Vector3.UP)
		fx.emit(p, Fx.K_PUFF, [Color("#F2EEE8"), Color("#D5D0C8")], 3, 0.2, 0.8, 1.0, 0.4, 0.2, 1.6, 2.0)
		fx.emit(p, Fx.K_SPARK, [Color(3.2, 1.6, 0.4), Color(3.0, 2.4, 0.8)], 3, 0.5, 2.0, 0.25, 0.0, 0.0, 1.4, 1.0)
		if u >= 1.0:
			_missile_blast(to)
			node.queue_free()
			missiles.remove_at(i)
		i -= 1


func _missile_blast(p: Vector3) -> void:
	Fx.sparks(level_root, p + Vector3(0, 0.6, 0), Color("#FFB03B"), 110)
	Fx.confetti(level_root, p + Vector3(0, 0.6, 0), Color("#FFE23B"), 40, 2.2)
	Fx.smoke(level_root, p, 26)
	fx.emit(p + Vector3(0, 1.0, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 30, 3.0, 9.0, 0.7, -1.5, 0.9, 3.2, 3.0)
	Flames.burn(p, 2.2, 2.4)
	sfx.play("boom", 4.0, 0.62)
	sfx.play("thud", 2.0, 0.5)
	shake = max(shake, 1.0)
	fov_kick = 7.0
	_vibrate(180)
	_spawn_wave(p, 1.5, true)
	for zb in zombies:
		if zb["dead"]:
			continue
		var zp: Vector3 = zb["pos"]
		if Vector2(zp.x - p.x, zp.z - p.z).length() < 7.0 + float(zb["r"]) * 0.5:
			_damage(zb, float(zb["max"]) * 0.5 if zb["big"] else float(zb["hp"]) + 1.0)
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		var bp: Vector3 = boss["pos"]
		if Vector2(bp.x - p.x, bp.z - p.z).length() < 8.0 + float(boss["r"]):
			# ronda 10: un misil ya no se lleva un tercio del jefe (Pablo lo mataba de un misilazo)
			_damage(boss, float(boss["max"]) * float(DIFF[_dl()]["mis_boss"]))


# ---- especiales nuevos (5 dic). Pablo: «el misil que viene grande en primer plano hasta caer
# está genial». Bombardero, bola de bolos y fuegos artificiales, y entradas nuevas del tanque
# (avión de carga con paracaídas) y del súper soldado (caída de superhéroe). Todos entran por
# abajo de la pantalla, grandes y pasando junto a la cámara, y se van alejando.

const ARMY_PLANE_SC := 1.9
const ARMY_PLANE_SPEED := 26.0
const ARMY_PLANE_Y := 3.2
const BOMB_N := 10
const BOWL_R := 1.5
const FW_N := 24
const FW_COLORS := [Color("#FF5FA2"), Color("#2EE6C8"), Color("#FFE23B"), Color("#2FA8FF"), Color("#B6FF3B"), Color("#FF9A1F")]
var air_planes: Array = []     # aviones de nuestro bando: {node, props, x, z, kind, t, ...}
var bomber: Dictionary = {}    # el bombardero mientras suelta sus bombas
var bombs: Array = []          # bombas cayendo: {node, from, to, t, dur}
var bowl: Dictionary = {}      # bola de bolos
var fw: Dictionary = {}        # batería de fuegos artificiales
var fw_rockets: Array = []     # cohetes de feria en vuelo


## Base con el eje Y apuntando en la dirección d (para orientar bombas y cohetes por su velocidad)
static func _basis_y(d: Vector3) -> Basis:
	var y: Vector3 = d.normalized() if d.length_squared() > 0.0001 else Vector3.UP
	var x: Vector3 = Vector3.FORWARD.cross(y) if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	x = x.normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


func _army_plane(kind: String, x: float) -> Dictionary:
	var m: Dictionary = MeshKit.army_plane()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = m["body"]
	node.add_child(body)
	var props: Array = []
	for pa in m["prop_at"]:
		var pr := MeshInstance3D.new()
		pr.mesh = m["prop"]
		pr.position = pa
		node.add_child(pr)
		props.append(pr)
	node.scale = Vector3.ONE * ARMY_PLANE_SC
	level_root.add_child(node)
	var pl := {"node": node, "props": props, "x": x, "z": squad_z + 12.0, "kind": kind, "t": 0.0}
	node.position = Vector3(x, ARMY_PLANE_Y, float(pl["z"]))
	air_planes.append(pl)
	sfx.play("avion", 6.0, 0.72)
	return pl


## Vuela recto hacia delante: entra por debajo de la cámara, pasa por encima del pelotón y se
## aleja subiendo. El bombardero suelta sus bombas y el de carga, el tanque.
func _step_air_planes(delta: float) -> void:
	var i: int = air_planes.size() - 1
	while i >= 0:
		var pl: Dictionary = air_planes[i]
		pl["t"] = float(pl["t"]) + delta
		var z: float = float(pl["z"]) - ARMY_PLANE_SPEED * delta
		pl["z"] = z
		var past: float = max(squad_z - 8.0 - z, 0.0)
		var node: Node3D = pl["node"]
		node.position = Vector3(float(pl["x"]), ARMY_PLANE_Y + past * 0.13 + sin(float(pl["t"]) * 3.0) * 0.12, z)
		node.rotation = Vector3(min(past * 0.006, 0.12), 0.0, sin(float(pl["t"]) * 2.2) * 0.06)
		for pr in pl["props"]:
			(pr as Node3D).rotation.z += delta * 50.0
		if String(pl["kind"]) == "bomber":
			_bomber_drops(pl)
		elif String(pl["kind"]) == "cargo":
			_cargo_drop(pl)
		if z < squad_z - 95.0:
			node.queue_free()
			air_planes.remove_at(i)
		i -= 1


# -- bombardero: una fila de bombas a lo largo del camino, de cerca a lejos

func _launch_bomber() -> void:
	bomber = _army_plane("bomber", 0.0)
	bomber["dropped"] = 0
	bomber["next_z"] = squad_z - 2.0
	hud.shout_text("¡BOMBARDERO!", Hud.C_GREEN, 80)
	sfx.voice("hurra", -2.0)


func _bomber_drops(pl: Dictionary) -> void:
	var k: int = int(pl["dropped"])
	if k >= BOMB_N or float(pl["z"]) > float(pl["next_z"]):
		return
	pl["dropped"] = k + 1
	pl["next_z"] = float(pl["next_z"]) - 4.6
	var from: Vector3 = (pl["node"] as Node3D).position + Vector3(0, -0.8, 0)
	var land_z: float = float(pl["z"]) - 8.5
	# en zigzag por el camino; si hay peluches cerca de donde cae, se va hacia ellos
	var lanes: Array = [-1.6, 1.6, 0.0]
	var bx: float = float(lanes[k % lanes.size()]) + rng.randf_range(-0.3, 0.3)
	var sx: float = 0.0
	var n: int = 0
	for zb in zombies:
		if zb["dead"]:
			continue
		var zp: Vector3 = zb["pos"]
		if absf(zp.z - land_z) < 4.0:
			sx += zp.x
			n += 1
	if n > 0:
		bx = lerp(bx, sx / n, 0.75)
	var to := Vector3(clamp(bx, -TRACK_HALF + 0.8, TRACK_HALF - 0.8), 0.0, land_z)
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.toy_bomb()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.position = from
	bombs.append({"node": node, "from": from, "to": to, "t": 0.0, "dur": 0.62})
	if k % 3 == 0:
		sfx.play("silbido", -6.0, visual_rng.randf_range(1.2, 1.4), 0.1)


func _step_bombs(delta: float) -> void:
	var i: int = bombs.size() - 1
	while i >= 0:
		var b: Dictionary = bombs[i]
		b["t"] = float(b["t"]) + delta
		var u: float = clamp(float(b["t"]) / float(b["dur"]), 0.0, 1.0)
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		# sale con la velocidad del avión (se frena hacia delante) y cae cada vez más deprisa
		var p := Vector3(lerp(from.x, to.x, u), lerp(from.y, to.y, u * u), lerp(from.z, to.z, 1.0 - (1.0 - u) * (1.0 - u)))
		var v := Vector3(to.x - from.x, (to.y - from.y) * 2.0 * u, (to.z - from.z) * 2.0 * (1.0 - u))
		var node: MeshInstance3D = b["node"]
		node.global_transform = Transform3D(_basis_y(-v).scaled(Vector3.ONE * 1.5), p)
		if u >= 1.0:
			_bomb_blast(to)
			node.queue_free()
			bombs.remove_at(i)
		i -= 1


func _bomb_blast(p: Vector3) -> void:
	Fx.sparks(level_root, p + Vector3(0, 0.5, 0), Color("#FFB03B"), 45)
	fx.emit(p + Vector3(0, 0.8, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 14, 2.5, 7.0, 0.55, -1.5, 0.9, 2.6, 3.0)
	Fx.smoke(level_root, p, 10)
	Flames.burn(p, 1.4, 1.4)
	sfx.play("boom", 0.0, visual_rng.randf_range(0.75, 0.95), 0.05)
	shake = max(shake, 0.5)
	fov_kick = max(fov_kick, 2.5)
	_vibrate(45)
	var lk: Dictionary = _road_look()
	_road_decal("socavon", 2, Color(1, 1, 1).lerp(lk["tint"], 0.4), Vector2(2.6, 2.6), Vector3(p.x, 0.036, p.z), visual_rng.randf() * TAU, 0.12)
	for zb in zombies:
		if zb["dead"] or squad_z - float((zb["pos"] as Vector3).z) > 70.0:
			continue
		var zp: Vector3 = zb["pos"]
		if Vector2(zp.x - p.x, zp.z - p.z).length() < 3.3 + float(zb["r"]) * 0.4:
			_damage(zb, float(zb["max"]) * 0.18 if zb["big"] else float(zb["hp"]) + 1.0)
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		var bp: Vector3 = boss["pos"]
		if Vector2(bp.x - p.x, bp.z - p.z).length() < 3.5 + float(boss["r"]):
			_damage(boss, float(boss["max"]) * float(DIFF[_dl()]["mis_boss"]) * 0.2)


# -- bola de bolos: llega volando desde detrás de la cámara, cae delante del pelotón y rueda

func _launch_bowl() -> void:
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.bowling_ball()
	node.scale = Vector3.ONE * BOWL_R
	level_root.add_child(node)
	var x: float = clamp(squad_x, -TRACK_HALF + BOWL_R, TRACK_HALF - BOWL_R)
	var from := Vector3(x * 0.5, 7.5, squad_z + 10.0)
	node.position = from
	bowl = {"node": node, "from": from, "t": 0.0, "x": x, "z": 0.0, "y": BOWL_R, "vy": 0.0, "phase": 0,
		"kills": 0, "life": 0.0, "snd": 0.0, "boss_hit": false}
	hud.shout_text("¡BOLA DE BOLOS!", Color("#B48CFF"), 76)
	sfx.play("silbido", -3.0, 0.62)


func _step_bowl(delta: float) -> void:
	if bowl.is_empty():
		return
	var node: MeshInstance3D = bowl["node"]
	bowl["t"] = float(bowl["t"]) + delta
	if int(bowl["phase"]) == 0:
		var u: float = clamp(float(bowl["t"]) / 0.75, 0.0, 1.0)
		var from: Vector3 = bowl["from"]
		var land := Vector3(float(bowl["x"]), BOWL_R, squad_z - squad_radius() - 3.5)
		var p: Vector3 = from.lerp(land, u)
		p.y = lerp(from.y, land.y, u * u) + sin(u * PI) * 1.5
		node.position = p
		node.rotation.x -= delta * 9.0
		if u >= 1.0:
			bowl["phase"] = 1
			bowl["z"] = land.z
			bowl["vy"] = 5.0
			Fx.smoke(level_root, land - Vector3(0, BOWL_R - 0.2, 0), 14)
			fx.emit(land - Vector3(0, BOWL_R - 0.3, 0), Fx.K_CONFETTI, [Color("#8E5CF0"), Color("#D96CFF"), Color("#FFE23B")], 16, 3.0, 7.0, 0.8, -12.0, 0.6, 1.2, 1.0)
			sfx.play("thud", 4.0, 0.45)
			sfx.play("boom", -2.0, 0.55)
			shake = max(shake, 0.75)
			fov_kick = max(fov_kick, 4.0)
			_vibrate(90)
			var lk: Dictionary = _road_look()
			_road_decal("grieta_estrella", 0, lk["tint"], Vector2(4.2, 4.2), Vector3(land.x, 0.041, land.z), visual_rng.randf() * TAU, 0.2)
			_spawn_wave(Vector3(land.x, 0.0, land.z), 1.0, true)
		return
	# rueda hacia delante: se apunta con el pelotón (la bola se le va arrimando poco a poco)
	var sp: float = 21.0
	var z: float = float(bowl["z"]) - sp * delta
	bowl["z"] = z
	var x: float = move_toward(float(bowl["x"]), clamp(squad_x, -TRACK_HALF + BOWL_R, TRACK_HALF - BOWL_R), 2.5 * delta)
	bowl["x"] = x
	var vy: float = float(bowl["vy"]) - 30.0 * delta
	var y: float = float(bowl["y"]) + vy * delta
	if y <= BOWL_R:
		y = BOWL_R
		vy = -vy * 0.3 if vy < -3.0 else 0.0
	bowl["y"] = y
	bowl["vy"] = vy
	node.position = Vector3(x, y, z)
	node.rotation.x -= sp * delta / BOWL_R
	bowl["snd"] = float(bowl["snd"]) - delta
	if float(bowl["snd"]) <= 0.0:
		bowl["snd"] = 1.1
		sfx.play("bola", 2.0, visual_rng.randf_range(0.95, 1.05))
	if randf() < 0.6:
		fx.emit_dir(Vector3(x + randf_range(-0.8, 0.8), 0.15, z + BOWL_R * 0.8), Fx.K_PUFF, [Color("#D8D2C8"), Color("#BDB6AA")], 1, Vector3(0, 0.8, 2.0), 0.6, 0.5, 0.5, 1.2, 2.5)
	_bowl_hits(node.position)
	bowl["life"] = float(bowl["life"]) + delta
	if z < squad_z - 75.0 or float(bowl["life"]) > 4.5:
		if int(bowl["kills"]) >= 8:
			hud.shout_text("¡PLENO!", Color("#FFE23B"), 96)
			sfx.voice("hurra", -1.0)
		node.queue_free()
		bowl = {}


func _bowl_hits(p: Vector3) -> void:
	var hits: int = 0
	for zb in zombies:
		if zb["dead"] or not zb["active"]:
			continue
		var zp: Vector3 = zb["pos"]
		var rr: float = float(zb["r"]) * 0.5
		if absf(zp.x - p.x) > BOWL_R + rr or absf(zp.z - p.z) > BOWL_R + rr:
			continue
		if zb["big"]:
			if not zb.get("bowled", false):
				zb["bowled"] = true
				_damage(zb, float(zb["max"]) * 0.3)
				sfx.play("boom", 0.0, 0.7)
				shake = max(shake, 0.5)
		else:
			_kill_zombie(zb, true)
			bowl["kills"] = int(bowl["kills"]) + 1
			hits += 1
	if hits > 0:
		sfx.play("pleno", -2.0 + min(hits, 4) * 1.0, visual_rng.randf_range(0.9, 1.1), 0.12)
		shake = max(shake, 0.25)
	if not boss.is_empty() and not boss["dead"] and boss["active"] and not bool(bowl["boss_hit"]):
		var bp: Vector3 = boss["pos"]
		if absf(bp.x - p.x) < BOWL_R + float(boss["r"]) * 0.6 and absf(bp.z - p.z) < BOWL_R + float(boss["r"]) * 0.5:
			bowl["boss_hit"] = true
			_damage(boss, float(boss["max"]) * float(DIFF[_dl()]["mis_boss"]) * 0.5)
			sfx.play("boom", 2.0, 0.6)
			sfx.play("pleno", 2.0, 0.8)
			shake = max(shake, 0.8)
			bowl["life"] = 99.0


# -- fuegos artificiales: una batería cae delante del pelotón y lanza una lluvia de cohetes

func _launch_fireworks() -> void:
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.firework_battery()
	node.scale = Vector3.ONE * 1.7
	level_root.add_child(node)
	var p := Vector3(clamp(squad_x, -2.6, 2.6), 0.0, squad_z - squad_radius() - 3.0)
	node.position = p + Vector3(0, 10.0, 0)
	fw = {"node": node, "pos": p, "t": 0.0, "fired": 0, "acc": 0.0, "drop": 0.4, "out": 0.0}
	hud.shout_text("¡FUEGOS ARTIFICIALES!", Color("#FF5FA2"), 68)
	sfx.voice("hurra", -2.0)


func _step_fireworks(delta: float) -> void:
	_step_fw_rockets(delta)
	if fw.is_empty():
		return
	var node: MeshInstance3D = fw["node"]
	var p: Vector3 = fw["pos"]
	# va delante del pelotón, como el tanque
	p.x = move_toward(p.x, clamp(squad_x, -2.6, 2.6), 4.0 * delta)
	p.z = move_toward(p.z, squad_z - squad_radius() - 3.0, 10.0 * delta)
	fw["pos"] = p
	var dy: float = 0.0
	if float(fw["drop"]) > 0.0:
		fw["drop"] = float(fw["drop"]) - delta
		var k: float = max(float(fw["drop"]), 0.0) / 0.4
		dy = 10.0 * k * k
		if float(fw["drop"]) <= 0.0:
			Fx.smoke(level_root, p + Vector3(0, 0.2, 0), 10)
			sfx.play("thud", 1.0, 0.8)
			shake = max(shake, 0.35)
		node.position = p + Vector3(0, dy, 0)
		return
	if int(fw["fired"]) >= FW_N:
		# se apaga: humea y se encoge
		fw["out"] = float(fw["out"]) + delta
		var o: float = float(fw["out"])
		node.position = p
		node.scale = Vector3.ONE * 1.7 * max(1.0 - max(o - 0.6, 0.0) * 2.5, 0.01)
		if randf() < 0.3:
			Fx.smoke(level_root, p + Vector3(0, 1.4, 0), 1)
		if o > 1.0:
			node.queue_free()
			fw = {}
		return
	fw["t"] = float(fw["t"]) + delta
	node.position = p
	node.scale = Vector3.ONE * 1.7 * (1.0 + sin(float(fw["t"]) * 40.0) * 0.015)
	fw["acc"] = float(fw["acc"]) + delta * 9.0
	while float(fw["acc"]) >= 1.0 and int(fw["fired"]) < FW_N:
		fw["acc"] = float(fw["acc"]) - 1.0
		fw["fired"] = int(fw["fired"]) + 1
		_fire_fw_rocket(p)


## Un cohete: sale de un tubo de la batería, sube y cae sobre un peluche (o sobre el jefe)
func _fire_fw_rocket(base: Vector3) -> void:
	var tg: Dictionary = {}
	var cands: Array = []
	for zb in zombies:
		if zb["dead"] or not zb["active"]:
			continue
		var ahead: float = squad_z - float((zb["pos"] as Vector3).z)
		if ahead > 6.0 and ahead < 46.0 and int(zb.get("fw_n", 0)) < (3 if zb["big"] else 1):
			cands.append(zb)
	if not cands.is_empty():
		tg = cands[rng.randi() % cands.size()]
		tg["fw_n"] = int(tg.get("fw_n", 0)) + 1
	elif not boss.is_empty() and not boss["dead"] and boss["active"]:
		tg = boss
	var to: Vector3
	if tg.is_empty():
		to = Vector3(rng.randf_range(-3.0, 3.0), 0.0, squad_z - rng.randf_range(14.0, 34.0))
	else:
		to = tg["pos"]
	var col: Color = FW_COLORS[rng.randi() % FW_COLORS.size()]
	var from: Vector3 = base + Vector3(rng.randf_range(-0.5, 0.5), 1.9, rng.randf_range(-0.5, 0.5))
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.firework_rocket(col)
	node.scale = Vector3.ONE * 1.6
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.position = from
	var dist: float = from.distance_to(to)
	fw_rockets.append({"node": node, "from": from, "side": rng.randf_range(-2.0, 2.0), "to": to, "tg": tg, "t": 0.0,
		"dur": 0.8 + dist * 0.012, "col": col})
	fx.emit(from, Fx.K_SPARK, [Color(col.r * 3.0, col.g * 3.0, col.b * 3.0), Color(3, 3, 3)], 6, 1.0, 4.0, 0.2, 0.0, 0.6, 1.2, 1.0)
	sfx.play("rocket", -9.0, visual_rng.randf_range(1.5, 1.8), 0.05)


func _step_fw_rockets(delta: float) -> void:
	var i: int = fw_rockets.size() - 1
	while i >= 0:
		var r: Dictionary = fw_rockets[i]
		var tg: Dictionary = r["tg"]
		if not tg.is_empty() and not tg["dead"]:
			r["to"] = tg["pos"]
		r["t"] = float(r["t"]) + delta
		var u: float = clamp(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var a: Vector3 = r["from"]
		var b: Vector3 = (r["to"] as Vector3) + Vector3(0, 1.7, 0)
		var c: Vector3 = (a + b) * 0.5 + Vector3(float(r["side"]), 9.0 + a.distance_to(b) * 0.12, 0)
		var p: Vector3 = a.lerp(c, u).lerp(c.lerp(b, u), u)
		var v: Vector3 = (c - a) * (1.0 - u) + (b - c) * u
		var node: MeshInstance3D = r["node"]
		node.global_transform = Transform3D(_basis_y(v).scaled(Vector3.ONE * 1.6), p)
		var col: Color = r["col"]
		fx.emit(p, Fx.K_SPARK, [Color(col.r * 3.2, col.g * 3.2, col.b * 3.2), Color(3.2, 2.8, 1.6)], 2, 0.2, 1.2, 0.35, -3.0, 0.0, 1.0, 1.0)
		if u >= 1.0:
			_fw_burst(p, col)
			node.queue_free()
			fw_rockets.remove_at(i)
		i -= 1


func _fw_burst(p: Vector3, col: Color) -> void:
	# el color se queda cerca de 2 para que el tonemap (filmic) no lo lave a blanco; solo
	# una chispa de cada cuatro es blanca
	var hdr := Color(col.r * 2.0, col.g * 2.0, col.b * 2.0)
	fx.emit(p, Fx.K_SPARK, [hdr, hdr, hdr, Color(2.6, 2.6, 2.6)], 55, 6.0, 10.0, 0.9, -3.0, 0.0, 2.0, 1.5)
	fx.emit(p, Fx.K_SPARK, [hdr], 24, 2.5, 4.0, 1.1, -2.0, 0.0, 1.5, 1.2)
	fx.emit(p, Fx.K_CONFETTI, [col, col.lightened(0.4), Color("#FFFFFF")], 10, 2.0, 5.0, 1.0, -8.0, 0.3, 0.9, 1.2)
	fx.emit(p, Fx.K_PUFF, [Color("#F2EEE8"), col.lightened(0.6)], 3, 0.5, 1.5, 0.6, 0.5, 0.3, 1.4, 2.5)
	sfx.play("fw_pop", -3.0, visual_rng.randf_range(0.85, 1.2), 0.04)
	shake = max(shake, 0.18)
	var g := Vector3(p.x, 0.0, p.z)
	for zb in zombies:
		if zb["dead"] or not zb["active"]:
			continue
		var zp: Vector3 = zb["pos"]
		if Vector2(zp.x - g.x, zp.z - g.z).length() < 2.6 + float(zb["r"]) * 0.4:
			_damage(zb, float(zb["max"]) * (0.06 if zb["big"] else 0.65))
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		var bp: Vector3 = boss["pos"]
		if Vector2(bp.x - g.x, bp.z - g.z).length() < 2.6 + float(boss["r"]):
			_damage(boss, float(boss["max"]) * float(DIFF[_dl()]["mis_boss"]) * 0.08)


# -- tanque: lo trae un avión de carga y baja con tres paracaídas

func _cargo_drop(pl: Dictionary) -> void:
	if pl.get("dropped", false) or tank.is_empty() or not tank.has("air") or not is_same(tank.get("plane"), pl):
		return
	var tp: Vector3 = tank["pos"]
	if float(pl["z"]) > tp.z + 7.5:
		return
	pl["dropped"] = true
	var node: Node3D = tank["node"]
	node.visible = true
	tank["air"] = 1
	tank["air_t"] = 0.0
	tank["air_y"] = (pl["node"] as Node3D).position.y - 1.2
	tank["air_vy"] = 0.0
	tank["air_z"] = float(pl["z"])
	tank["air_x"] = float(pl["x"])
	var chutes: Array = []
	for k in 3:
		var ch := MeshInstance3D.new()
		ch.mesh = MeshKit.parachute()
		ch.position = Vector3((k - 1) * 1.25, 3.35 + (0.25 if k == 1 else 0.0), (0.35 if k == 1 else 0.0))
		ch.rotation = Vector3(0, 0, (1 - k) * 0.25)
		ch.scale = Vector3.ONE * 0.05
		node.add_child(ch)
		chutes.append(ch)
	tank["chutes"] = chutes
	sfx.play("clac", 0.0, 0.7)


## Caída del tanque: medio segundo en caída libre, se abren los paracaídas (con rebote), baja
## balanceándose y aterriza con un golpe que tumba a los peluches de alrededor
func _step_tank_air(delta: float) -> void:
	var node: Node3D = tank["node"]
	var p: Vector3 = tank["pos"]
	p.x = move_toward(p.x, _tank_x(), 5.0 * delta)
	p.z = move_toward(p.z, squad_z - squad_radius() - 6.5, 10.0 * delta)
	tank["pos"] = p
	if int(tank["air"]) == 0:
		return
	var tk: float = float(tank["air_t"]) + delta
	tank["air_t"] = tk
	var vy: float = float(tank["air_vy"])
	if tk < 0.35:
		vy -= 15.0 * delta
	else:
		vy = move_toward(vy, -3.4, 26.0 * delta)
	var y: float = float(tank["air_y"]) + vy * delta
	tank["air_y"] = y
	tank["air_vy"] = vy
	var hk: float = clamp(tk / 0.9, 0.0, 1.0)
	hk = 1.0 - (1.0 - hk) * (1.0 - hk)
	var nx: float = lerp(float(tank["air_x"]), p.x, hk)
	var nz: float = lerp(float(tank["air_z"]), p.z, hk)
	var op: float = clamp((tk - 0.3) / 0.3, 0.0, 1.0)
	var spring: float = 1.0 + sin(op * PI * 1.5) * (1.0 - op) * 0.5
	for ch in tank["chutes"]:
		(ch as Node3D).scale = Vector3.ONE * max(op * spring * 1.35, 0.05)
	node.rotation = Vector3(sin(tk * 2.6) * 0.07, 0.0, sin(tk * 3.1) * 0.1)
	if y > 0.0:
		node.position = Vector3(nx, y, nz)
		return
	# aterriza
	node.position = p
	node.rotation = Vector3.ZERO
	tank.erase("air")
	tank["chutes_out"] = 0.0
	Fx.smoke(level_root, p + Vector3(0, 0.3, 0), 22)
	fx.emit(p + Vector3(0, 0.2, 0), Fx.K_PUFF, [Color("#D8D2C8"), Color("#BDB6AA"), Color("#EDE8DF")], 18, 4.0, 8.0, 0.7, 0.0, 0.1, 1.8, 2.5)
	sfx.play("thud", 4.0, 0.5)
	sfx.play("boom", 0.0, 0.5)
	shake = max(shake, 0.8)
	fov_kick = max(fov_kick, 4.0)
	_vibrate(90)
	_spawn_wave(p, 1.0, true)
	var lk: Dictionary = _road_look()
	_road_decal("grieta_estrella", 0, lk["tint"], Vector2(4.6, 4.6), Vector3(p.x, 0.041, p.z), visual_rng.randf() * TAU, 0.2)
	_landing_hit(p, 5.0, 0.12)


## Onda del aterrizaje (tanque y súper soldado): mata a los peluches pequeños de alrededor y le
## quita un poco a los grandes
func _landing_hit(p: Vector3, rad: float, big_k: float) -> void:
	for zb in zombies:
		if zb["dead"] or not zb["active"]:
			continue
		var zp: Vector3 = zb["pos"]
		if Vector2(zp.x - p.x, zp.z - p.z).length() < rad + float(zb["r"]) * 0.4:
			_damage(zb, float(zb["max"]) * big_k if zb["big"] else float(zb["hp"]) + 1.0)


func _step_chutes_out(delta: float) -> void:
	var o: float = float(tank["chutes_out"]) + delta
	tank["chutes_out"] = o
	var k: float = clamp(1.0 - o / 0.8, 0.0, 1.0)
	for ch in tank["chutes"]:
		var c: Node3D = ch
		c.scale = Vector3.ONE * 1.35 * k
		c.position.y -= delta * 1.5
		c.position.z += delta * 2.0
	if o >= 0.8:
		for ch in tank["chutes"]:
			(ch as Node3D).queue_free()
		tank.erase("chutes")
		tank.erase("chutes_out")


# -- súper soldado: cae desde la cámara en picado de superhéroe y aterriza con una rodilla en el
# suelo; el suelo se agrieta y una onda dorada lanza por los aires a los peluches de alrededor

func _step_hero_air(delta: float) -> void:
	var node: Node3D = hero["node"]
	var rig: Dictionary = hero["rig"]
	var p: Vector3 = hero["pos"]
	p.x = move_toward(p.x, _hero_x(), 6.0 * delta)
	p.z = move_toward(p.z, squad_z - squad_radius() - 3.0, 9.0 * delta)
	hero["pos"] = p
	var tk: float = float(hero["air"]) + delta
	hero["air"] = tk
	var u: float = clamp(tk / 0.8, 0.0, 1.0)
	var from: Vector3 = hero["from"]
	var q: Vector3 = from.lerp(p, u)
	q.y = lerp(from.y, 0.0, u * u)
	node.position = q
	# en picado: el cuerpo inclinado hacia delante, que se endereza al llegar al suelo
	node.rotation = Vector3(lerp(-0.9, -0.2, u), 0.0, sin(tk * 9.0) * 0.05 * (1.0 - u))
	ToonPoses.pose(rig, "soldado", "run", 0.25)
	if randf() < 0.8:
		fx.emit(q + Vector3(0, 1.2, 0.5) * HERO_SCALE * 0.3, Fx.K_SPARK, [Color(3.4, 2.8, 0.9), Color(3.0, 2.2, 0.6)], 2, 0.3, 1.5, 0.3, 0.0, 0.0, 1.6, 1.0)
	if u < 1.0:
		return
	hero.erase("air")
	hero["kneel"] = 0.55
	node.position = p
	node.rotation = Vector3.ZERO
	var lk: Dictionary = _road_look()
	_road_decal("grieta_estrella", 0, lk["tint"], Vector2(5.5, 5.5), Vector3(p.x, 0.041, p.z), visual_rng.randf() * TAU, 0.15)
	_road_decal("socavon", 2, Color(1, 1, 1).lerp(lk["tint"], 0.4), Vector2(2.4, 2.4), Vector3(p.x, 0.036, p.z), visual_rng.randf() * TAU, 0.1)
	_spawn_wave(p, 1.0, true)
	Fx.sparks(level_root, p + Vector3(0, 0.6, 0), Color("#FFD23F"), 80)
	fx.emit(p + Vector3(0, 0.3, 0), Fx.K_PUFF, [Color(2.6, 2.1, 0.7), Color(2.2, 1.7, 0.5), Color("#F2EEE8")], 20, 5.0, 10.0, 0.6, 0.0, 0.05, 1.8, 3.0)
	fx.emit(p + Vector3(0, 0.4, 0), Fx.K_CONFETTI, [Color("#FFD23F"), Color("#FFE9A8"), Color("#F2B01E")], 30, 4.0, 9.0, 1.0, -10.0, 0.5, 1.2, 1.0)
	sfx.play("boom", 2.0, 0.55)
	sfx.play("thud", 4.0, 0.5)
	shake = max(shake, 0.9)
	fov_kick = max(fov_kick, 6.0)
	_vibrate(120)
	_landing_hit(p, 6.0, 0.15)


# ---- tanque: cae delante del pelotón, apunta la torreta, dispara obuses y aplasta peluches

func _launch_tank() -> void:
	if tank_meshes.is_empty():
		tank_meshes = MeshKit.toy_tank()
	var node := Node3D.new()
	var h := MeshInstance3D.new()
	h.mesh = tank_meshes["hull"]
	node.add_child(h)
	var tu := MeshInstance3D.new()
	tu.mesh = tank_meshes["turret"]
	tu.position = Vector3(0, 0.87, 0)
	node.add_child(tu)
	node.scale = Vector3.ONE * 1.25
	level_root.add_child(node)
	var p := Vector3(_tank_x(), 0.0, squad_z - squad_radius() - 6.5)
	node.position = p + Vector3(0, 40.0, 0)
	node.visible = false
	# 5 dic: lo trae un avión de carga y baja con paracaídas (antes caía en medio segundo)
	tank = {"node": node, "turret": tu, "pos": p, "life": TANK_TIME, "drop": 0.0, "cd": 0.6, "out": 0.0, "kick": 0.0,
		"air": 0, "plane": _army_plane("cargo", p.x)}
	hud.shout_text("¡TANQUE!", Hud.C_GREEN, 84)
	sfx.voice("hurra", -2.0)


func _step_tank(delta: float) -> void:
	if tank.is_empty():
		return
	if tank.has("swat"):
		if _step_swat(tank, delta):
			tank = {}
		return
	if tank.has("air"):
		_step_tank_air(delta)
		return
	if tank.has("chutes_out"):
		_step_chutes_out(delta)
	var node: Node3D = tank["node"]
	var tu: Node3D = tank["turret"]
	var p: Vector3 = tank["pos"]
	tank["life"] = float(tank["life"]) - delta
	if float(tank["life"]) <= 0.0:
		# se acaba su tiempo: arranca hacia delante y se va
		tank["out"] = float(tank["out"]) + delta
		p.z -= 16.0 * delta
		tank["pos"] = p
		node.position = p
		if float(tank["out"]) > 1.2:
			Fx.smoke(level_root, p + Vector3(0, 0.6, 0), 10)
			node.queue_free()
			tank = {}
		return
	var r: float = squad_radius()
	# bien por delante: más cerca, los soldados de la primera fila lo tapan desde la cámara
	var tz: float = squad_z - r - 6.5
	for e in _big_enemies():
		var ep: Vector3 = e["pos"]
		if ep.z < squad_z and absf(ep.x - p.x) < float(e["r"]) + 2.0:
			tz = max(tz, ep.z + float(e["r"]) + 2.3)
	tz = min(tz, squad_z - r - 0.5)
	p.x = move_toward(p.x, _tank_x(), 5.0 * delta)
	p.z = move_toward(p.z, tz, 10.0 * delta)
	tank["pos"] = p
	var dy: float = 0.0
	if float(tank["drop"]) > 0.0:
		tank["drop"] = float(tank["drop"]) - delta
		var k: float = max(float(tank["drop"]), 0.0) / 0.45
		dy = 12.0 * k * k
		if float(tank["drop"]) <= 0.0:
			Fx.smoke(level_root, p + Vector3(0, 0.3, 0), 16)
			sfx.play("thud", 2.0, 0.55)
			shake = max(shake, 0.5)
			_vibrate(60)
	node.position = p + Vector3(0, dy, 0)
	node.rotation.x = sin(t * 19.0) * 0.012   # traqueteo de las cadenas
	# torreta: apunta al objetivo más cercano y dispara cuando lo tiene enfilado
	tank["kick"] = max(float(tank["kick"]) - delta * 5.0, 0.0)
	tu.position = Vector3(0, 0.87, float(tank["kick"]) * 0.35)
	var tg: Dictionary = _nearest_target(p, RANGE + 6.0)
	if not tg.is_empty() and dy <= 0.0:
		var tp: Vector3 = tg["pos"]
		var want: float = atan2(-(tp.x - p.x), -(tp.z - p.z))
		tu.rotation.y = lerp_angle(tu.rotation.y, want, delta * 7.0)
		tank["cd"] = float(tank["cd"]) - delta
		if float(tank["cd"]) <= 0.0 and absf(angle_difference(tu.rotation.y, want)) < 0.3:
			tank["cd"] = 0.75
			_tank_fire(tg)
	else:
		tu.rotation.y = lerp_angle(tu.rotation.y, 0.0, delta * 3.0)
	_crush_small(p, 1.9, 2.2, "thud")


## Con el súper soldado en marcha, cada uno va a un lado del pelotón para no taparse
func _tank_x() -> float:
	return clamp(squad_x - (1.7 if not hero.is_empty() else 0.0), -TRACK_HALF + 1.6, TRACK_HALF - 1.6)


func _hero_x() -> float:
	return clamp(squad_x + (1.7 if not tank.is_empty() else 0.0), -TRACK_HALF + 0.8, TRACK_HALF - 0.8)


func _tank_fire(tg: Dictionary) -> void:
	var tu: Node3D = tank["turret"]
	var muzzle: Vector3 = tu.global_transform * Vector3(0, 0.36, -2.25)
	var tp: Vector3 = (tg["pos"] as Vector3) + Vector3(0, 0.8, 0)
	var dist: float = muzzle.distance_to(tp)
	var spd: float = 28.0
	# compensa la caída del cohete (3,5 m/s²) para que llegue al blanco
	var v: Vector3 = (tp - muzzle).normalized() * spd + Vector3(0, 3.5 * (dist / spd) * 0.5, 0)
	_sp_launch = true
	_fire_rocket(muzzle, v, max(25.0 + level * 6.0, dps() * 0.9), 2.4)
	_sp_launch = false
	fx.emit(muzzle, Fx.K_PUFF, [Color(3.0, 1.8, 0.5), Color(2.8, 1.2, 0.3)], 6, 1.0, 3.5, 0.25, 0.0, 0.2, 1.6, 3.0)
	Fx.smoke(level_root, muzzle, 4)
	tank["kick"] = 1.0
	sfx.play("boom", -3.0, 1.35, 0.05)
	shake = max(shake, 0.18)


# ---- súper soldado: soldado dorado gigante (dibujo 3D animado en vivo) que pelea delante

func _launch_hero() -> void:
	var rig: Dictionary = MeshKit.toon_soldier_rig(3)
	var holder := Node3D.new()
	holder.add_child(rig["root"])
	holder.scale = Vector3.ONE * HERO_SCALE
	level_root.add_child(holder)
	var p := Vector3(_hero_x(), 0.0, squad_z - squad_radius() - 3.0)
	# 5 dic: cae desde la cámara en picado de superhéroe (antes caía en medio segundo)
	var from := Vector3(p.x * 0.5, cam.position.y + 6.0, cam.position.z - 2.0)
	holder.position = from
	hero = {"node": holder, "rig": rig, "pos": p, "life": HERO_TIME, "drop": 0.0, "u": 0.0, "fire": 0.0, "rk": 0.6, "out": 0.0,
		"air": 0.0, "from": from}
	sfx.play("silbido", -2.0, 0.8)
	hud.shout_text("¡SÚPER SOLDADO!", Color("#FFD23F"), 76)
	sfx.voice("hurra", 0.0)


func _step_hero(delta: float) -> void:
	if hero.is_empty():
		return
	if hero.has("swat"):
		if _step_swat(hero, delta):
			hero = {}
		return
	if hero.has("air"):
		_step_hero_air(delta)
		return
	var node: Node3D = hero["node"]
	var rig: Dictionary = hero["rig"]
	var p: Vector3 = hero["pos"]
	hero["life"] = float(hero["life"]) - delta
	if float(hero["life"]) <= 0.0:
		# se acaba su tiempo: salta y se va con un destello dorado
		hero["out"] = float(hero["out"]) + delta
		var o: float = float(hero["out"])
		node.position = p + Vector3(0, o * o * 40.0, 0)
		if o > 0.55:
			Fx.sparks(level_root, node.position + Vector3(0, 2.0, 0), Color("#FFD23F"), 40)
			node.queue_free()
			hero = {}
		return
	var r: float = squad_radius()
	var hz: float = squad_z - r - 3.0
	for e in _big_enemies():
		var ep: Vector3 = e["pos"]
		if ep.z < squad_z and absf(ep.x - p.x) < float(e["r"]) + 1.0:
			hz = max(hz, ep.z + float(e["r"]) + 1.3)
	hz = min(hz, squad_z - 0.8)
	p.x = move_toward(p.x, _hero_x(), 6.0 * delta)
	p.z = move_toward(p.z, hz, 9.0 * delta)
	hero["pos"] = p
	var dy: float = 0.0
	if float(hero["drop"]) > 0.0:
		hero["drop"] = float(hero["drop"]) - delta
		var k: float = max(float(hero["drop"]), 0.0) / 0.45
		dy = 14.0 * k * k
		if float(hero["drop"]) <= 0.0:
			Fx.smoke(level_root, p + Vector3(0, 0.3, 0), 16)
			Fx.sparks(level_root, p + Vector3(0, 1.0, 0), Color("#FFD23F"), 30)
			sfx.play("thud", 2.0, 0.6)
			shake = max(shake, 0.45)
			_vibrate(60)
	node.position = p + Vector3(0, dy, 0)
	# corre cuando el pelotón avanza y dispara cuando hay algo delante
	var shooting: bool = dy <= 0.0 and _enemy_ahead()
	var running: bool = march > 0.3 and state == State.RUN
	hero["u"] = fmod(float(hero["u"]) + delta * (1.6 if running else 1.1), 1.0)
	ToonPoses.pose(rig, "soldado", "run" if running else "shoot", float(hero["u"]))
	if hero.has("kneel"):
		# aterrizaje de superhéroe: rodilla en el suelo y se levanta poco a poco
		hero["kneel"] = float(hero["kneel"]) - delta
		var kn: float = clamp(float(hero["kneel"]) / 0.55, 0.0, 1.0)
		var legs: Array = rig["legs"]
		(legs[0] as Node3D).rotation.x = lerp((legs[0] as Node3D).rotation.x, -1.35, kn)
		(legs[1] as Node3D).rotation.x = lerp((legs[1] as Node3D).rotation.x, 1.25, kn)
		var hip: Node3D = rig["hip"]
		hip.position.y -= 0.1 * kn
		hip.rotation.x += 0.35 * kn
		if float(hero["kneel"]) <= 0.0:
			hero.erase("kneel")
	if running and shooting:
		(rig["torso"] as Node3D).visible = false
		(rig["aim"] as Node3D).visible = true
	if shooting:
		var muzzle: Vector3 = p + Vector3(0.07, 0.42, -0.4) * HERO_SCALE
		var hdps: float = max(dps() * 0.8, 14.0 + level * 4.0)
		hero["fire"] = float(hero["fire"]) + delta * 12.0
		var flashed: bool = false
		while float(hero["fire"]) >= 1.0:
			hero["fire"] = float(hero["fire"]) - 1.0
			if b_pos.size() >= MAX_BULLETS:
				continue
			b_pos.append(muzzle + Vector3(rng.randf_range(-0.15, 0.15), 0.0, 0.0))
			_set_bullet_flight(b_pos.back(), Vector3(0, 0, -BULLET_SPEED), RANGE)
			b_dmg.append(hdps / 12.0)
			b_col.append(Color(0, 0, 0, 0))
			b_sp.append(true)
			if not flashed:
				flashed = true
				fx.emit(muzzle, Fx.K_SPARK, [Color(3.4, 2.8, 0.9)], 3, 0.5, 2.5, 0.08, 0.0, 0.0, 3.2, 0.0)
				sfx.play("pew", -9.0, visual_rng.randf_range(0.7, 0.8), 0.05)
		hero["rk"] = float(hero["rk"]) - delta
		if float(hero["rk"]) <= 0.0:
			hero["rk"] = 1.3
			_sp_launch = true
			_fire_rocket(muzzle + Vector3(0, 0.2, -0.4))
			_sp_launch = false
	_crush_small(p, 1.0, 1.2, "fump")


# ------------------------------------------------------------ especiales que acompañan al pelotón
# 5 dic (Pablo: «más armas tipo soldado especial, tanque, que vaya acompañando a la tropa»; aprobó
# los seis): jeep, helicóptero, perro de cuerda, dron, médico e ingeniero. Como el tanque y el súper
# soldado, van con el pelotón un rato y cada uno llega con su entrada.

const COMPANIONS := ["perro", "tanque", "dron", "medico", "super", "jeep", "heli", "ingeniero"]
const JEEP_TIME := 14.0
const JEEP_SC := 1.1
const JEEP_RATE := 14.0         # balas por segundo de la ametralladora del jeep
const HELI_TIME := 15.0
const HELI_SC := 0.85
const HELI_Y := 4.8
const DOG_TIME := 16.0
const DOG_SC := 1.1
const DOG_SPEED := 11.0
const DRONE_TIME := 15.0
const DRONE_Y := 4.4
const DRONE_R := 3.2            # radio de lo que marca el láser
const MEDIC_TIME := 12.0
const ENG_TIME := 18.0
const TURRET_RATE := 12.0
const TURRET_SC := 1.3
const CREW_SC := 3.3            # médico e ingeniero (el artillero va a 3,8)
var jeep: Dictionary = {}
var heli: Dictionary = {}
var dog: Dictionary = {}
var drone: Dictionary = {}
var medic: Dictionary = {}
var eng: Dictionary = {}
var drone_drops: Array = []
var mark_mat: ShaderMaterial
var laser_mat: StandardMaterial3D


func _step_companions(delta: float) -> void:
	_step_jeep(delta)
	_step_heli(delta)
	_step_dog(delta)
	_step_drone(delta)
	_step_drone_drops(delta)
	_step_medic(delta)
	_step_eng(delta)


## Bala de un compañero (jeep, torreta): va hacia dir con el daño dado
func _ally_bullet(from: Vector3, dir: Vector3, dmg: float) -> void:
	if b_pos.size() >= MAX_BULLETS:
		return
	b_pos.append(from)
	_set_bullet_flight(b_pos.back(), dir.normalized() * BULLET_SPEED, RANGE)
	b_dmg.append(dmg)
	b_col.append(Color(0, 0, 0, 0))
	b_sp.append(true)


## Lado del pelotón con más sitio hasta el borde de la pista (1 derecha, -1 izquierda)
func _roomy_side() -> float:
	var r: float = squad_radius()
	return 1.0 if TRACK_HALF - (squad_x + r) >= squad_x - r + TRACK_HALF else -1.0


static func _yaw_to(p: Vector3, q: Vector3) -> float:
	return atan2(-(q.x - p.x), -(q.z - p.z))


## Peluches (y el jefe) a los que se puede morder o marcar: barriles, globos y demás no
func _plush_targets() -> Array:
	var out: Array = []
	for zb in zombies:
		if zb["active"] and not zb["dead"]:
			out.append(zb)
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		out.append(boss)
	return out


func _comp_dust(p: Vector3, n: int, power: float = 1.0) -> void:
	fx.emit(p + Vector3(0, 0.2, 0), Fx.K_PUFF, [Color("#D8D2C8"), Color("#BDB6AA"), Color("#EDE8DF")], n, 2.5 * power, 6.5 * power, 0.6, 0.0, 0.1, 1.6, 2.5)


## Pieza que vuela en arco de from a to (u de 0 a 1) con una altura extra apex en medio
static func _arc(from: Vector3, to: Vector3, u: float, apex: float) -> Vector3:
	var q: Vector3 = from.lerp(to, u)
	q.y = lerp(from.y, to.y, u) + sin(u * PI) * apex
	return q


static func _bezier_through(p0: Vector3, mid: Vector3, p2: Vector3, u: float) -> Vector3:
	# curva que pasa por mid a la mitad del camino
	var c: Vector3 = mid * 2.0 - (p0 + p2) * 0.5
	return p0 * (1.0 - u) * (1.0 - u) + c * 2.0 * (1.0 - u) * u + p2 * u * u


# -- jeep: salta desde detrás de la cámara por encima del pelotón, cae a su lado y su artillero
# barre las hordas de lado a lado con la ametralladora; atropella a los peluches pequeños

func _launch_jeep() -> void:
	var m: Dictionary = MeshKit.toy_jeep()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = m["body"]
	node.add_child(body)
	var wheels: Array = []
	for wa in m["wheel_at"]:
		var w := MeshInstance3D.new()
		w.mesh = m["wheel"]
		w.position = wa
		node.add_child(w)
		wheels.append(w)
	var gun := MeshInstance3D.new()
	gun.mesh = m["gun"]
	gun.position = m["gun_at"]
	node.add_child(gun)
	node.scale = Vector3.ONE * JEEP_SC
	level_root.add_child(node)
	jeep = {"node": node, "wheels": wheels, "gun": gun, "muzzle": m["muzzle"], "side": _roomy_side(), "life": JEEP_TIME,
		"air": 0.0, "fire": 0.0, "out": 0.0, "motor": 1.3, "bump": 0.0}
	var p: Vector3 = _jeep_spot()
	jeep["pos"] = p
	# sale de justo debajo de la cámara: se le ve grande en primer plano y cae de un salto delante
	var from: Vector3 = cam.position + Vector3(0.0, -3.8, -1.6)
	from.x = lerp(from.x, p.x, 0.5)
	jeep["from"] = from
	node.position = from
	sfx.play("motor", 4.0, 1.05)
	hud.shout_text("¡JEEP!", Hud.C_GREEN, 84)
	sfx.voice("hurra", -2.0)


## Al lado del pelotón, por el lado con más sitio; si no cabe, justo por delante en ese lado
func _jeep_spot() -> Vector3:
	var r: float = squad_radius()
	var lim: float = TRACK_HALF - 1.3
	var x: float = squad_x + float(jeep["side"]) * (r + 1.4)
	# un poco por delante de la primera fila: más atrás, la cámara lo corta por abajo
	var z: float = squad_z - r - 1.6
	if absf(x) > lim:
		x = clamp(x, -lim, lim)
		z = squad_z - r - 2.6
	for e in _big_enemies():
		var ep: Vector3 = e["pos"]
		if ep.z < squad_z and absf(ep.x - x) < float(e["r"]) + 1.6:
			z = max(z, ep.z + float(e["r"]) + 2.0)
	return Vector3(x, 0.0, min(z, squad_z + 0.5))


func _step_jeep(delta: float) -> void:
	if jeep.is_empty():
		return
	if jeep.has("swat"):
		if _step_swat(jeep, delta):
			jeep = {}
		return
	var node: Node3D = jeep["node"]
	var gun: Node3D = jeep["gun"]
	if jeep.has("air"):
		var tk: float = float(jeep["air"]) + delta
		jeep["air"] = tk
		var u: float = clamp(tk / 0.95, 0.0, 1.0)
		var to: Vector3 = _jeep_spot()
		jeep["pos"] = to
		node.position = _arc(jeep["from"], to, u, 1.8)
		# morro arriba al saltar y abajo al caer
		node.rotation = Vector3(lerp(0.3, -0.2, u), 0.0, sin(tk * 5.0) * 0.08)
		for w in jeep["wheels"]:
			(w as Node3D).rotation.x -= delta * 25.0
		if u < 1.0:
			return
		jeep.erase("air")
		node.position = to
		node.rotation = Vector3.ZERO
		jeep["bump"] = 0.5
		_comp_dust(to, 18)
		Fx.smoke(level_root, to + Vector3(0, 0.3, 0), 10)
		sfx.play("thud", 4.0, 0.6)
		sfx.play("motor", 2.0, 1.2)
		shake = max(shake, 0.6)
		fov_kick = max(fov_kick, 3.0)
		_vibrate(70)
		_spawn_wave(to, 0.8, true)
		_landing_hit(to, 3.2, 0.06)
		return
	var p: Vector3 = jeep["pos"]
	jeep["life"] = float(jeep["life"]) - delta
	if float(jeep["life"]) <= 0.0:
		# se acaba su tiempo: acelera y se va por delante
		jeep["out"] = float(jeep["out"]) + delta
		var o: float = float(jeep["out"])
		p.z -= (RUN_SPEED * march + 8.0 + o * 22.0) * delta
		jeep["pos"] = p
		node.position = p
		node.rotation.x = 0.06
		gun.rotation.y = lerp_angle(gun.rotation.y, 0.0, min(delta * 4.0, 1.0))
		for w in jeep["wheels"]:
			(w as Node3D).rotation.x -= delta * 30.0
		if o > 1.4:
			Fx.smoke(level_root, p + Vector3(0, 0.5, 0), 10)
			node.queue_free()
			jeep = {}
		return
	var want: Vector3 = _jeep_spot()
	var oldz: float = p.z
	p.x = move_toward(p.x, want.x, 6.0 * delta)
	p.z = move_toward(p.z, want.z, 10.0 * delta)
	jeep["pos"] = p
	for w in jeep["wheels"]:
		(w as Node3D).rotation.x -= (oldz - p.z) / (0.4 * JEEP_SC)
	jeep["bump"] = max(float(jeep["bump"]) - delta, 0.0)
	var bk: float = float(jeep["bump"]) / 0.5
	node.position = p + Vector3(0, absf(sin(bk * PI * 2.0)) * 0.5 * bk + absf(sin(t * 13.0)) * 0.04 * march, 0)
	node.rotation = Vector3(sin(t * 9.0) * 0.015 * march, clamp((want.x - p.x) * -0.08, -0.3, 0.3), 0.0)
	# humo del tubo de escape
	if rng.randf() < 0.25:
		fx.emit(node.global_transform * Vector3(0.5, 0.45, 1.25), Fx.K_PUFF, [Color("#C9C2B8"), Color("#A8A29A")], 1, 0.3, 1.0, 0.5, 0.8, 0.5, 0.7, 2.0)
	jeep["motor"] = float(jeep["motor"]) - delta
	if float(jeep["motor"]) <= 0.0:
		jeep["motor"] = 1.3
		sfx.play("motor", -12.0, 0.95 + march * 0.1)
	# ametralladora: barre de lado a lado alrededor del peluche más cercano
	var tg: Dictionary = _nearest_target(p + Vector3(0, 0, -1.0), RANGE)
	var aim: float = sin(t * 0.8) * 0.2
	if not tg.is_empty():
		aim = clamp(_yaw_to(p, tg["pos"]), -0.9, 0.9) + sin(t * 2.6) * 0.32
	gun.rotation.y = lerp_angle(gun.rotation.y, aim - node.rotation.y, min(delta * 10.0, 1.0))
	if tg.is_empty():
		jeep["fire"] = 0.0
	else:
		jeep["fire"] = float(jeep["fire"]) + delta * JEEP_RATE
		var dmg: float = max(dps() * 0.6, 12.0 + level * 4.0) / JEEP_RATE
		var flashed: bool = false
		while float(jeep["fire"]) >= 1.0:
			jeep["fire"] = float(jeep["fire"]) - 1.0
			var gb: Basis = gun.global_transform.basis
			var d: Vector3 = -gb.z
			d.y = 0.0
			d = d.normalized().rotated(Vector3.UP, rng.randf_range(-0.03, 0.03))
			d.y = -0.07   # baja poco a poco: a media distancia va a la altura de los peluches
			var muzzle: Vector3 = gun.global_transform * (jeep["muzzle"] as Vector3)
			_ally_bullet(muzzle, d, dmg)
			if not flashed:
				flashed = true
				fx.emit(muzzle, Fx.K_SPARK, [Color(3.4, 2.6, 0.8), Color(3.0, 2.0, 0.6)], 3, 0.5, 2.5, 0.07, 0.0, 0.0, 2.6, 0.0)
				sfx.play("pew", -10.0, visual_rng.randf_range(0.6, 0.7), 0.05)
	_crush_small(p, 1.1 * JEEP_SC * 0.8, 1.9, "thud")


# -- helicóptero escolta: baja en vuelo rasante desde detrás de la cámara, pasa sobre el pelotón y
# se pone en cabeza; tira cohetes al jefe y a lo grande y, si no hay, a la horda más apretada

func _launch_heli() -> void:
	var m: Dictionary = MeshKit.toy_heli()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = m["body"]
	node.add_child(body)
	var rotor := MeshInstance3D.new()
	rotor.mesh = m["rotor"]
	rotor.position = m["rotor_at"]
	node.add_child(rotor)
	var tail := MeshInstance3D.new()
	tail.mesh = m["tail"]
	tail.position = m["tail_at"]
	node.add_child(tail)
	node.scale = Vector3.ONE * HELI_SC
	level_root.add_child(node)
	var from := Vector3(squad_x + 4.0, cam.position.y + 5.0, cam.position.z + 9.0)
	node.position = from
	heli = {"node": node, "rotor": rotor, "tail": tail, "pods": m["pods"], "pos": from, "from": from, "life": HELI_TIME,
		"air": 0.0, "cd": 0.5, "out": 0.0, "chop": 0.0}
	hud.shout_text("¡HELICÓPTERO!", Color("#7FD8FF"), 76)
	sfx.voice("hurra", -2.0)


func _heli_spot() -> Vector3:
	var r: float = squad_radius()
	var z: float = squad_z - r - 6.0
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		z = max(z, float((boss["pos"] as Vector3).z) + float(boss["r"]) + 5.0)
	z = min(z, squad_z - r - 3.0)
	var lim: float = TRACK_HALF - 1.2
	return Vector3(clamp(squad_x * 0.6 + sin(t * 0.7) * 1.4, -lim, lim), HELI_Y + sin(t * 1.9) * 0.25, z)


## Adónde tira el helicóptero: al jefe, a lo grande (brutos, osos grandes, gigantes, globos y
## peluches rodando) y si no, a la horda más apretada (y < 0: a nadie)
func _heli_aim(p: Vector3) -> Vector3:
	if not boss.is_empty() and not boss["dead"] and boss["active"]:
		var bp: Vector3 = boss["pos"]
		return Vector3(bp.x, 1.2, bp.z + float(boss["r"]) * 0.3)
	var best: Dictionary = {}
	var bd: float = 1.0e9
	for tg in _targets():
		if tg["dead"] or tg.has("reward"):
			continue
		if not (bool(tg.get("big", false)) or tg.has("giant") or tg.has("balloon") or tg.has("roller")):
			continue
		var tp: Vector3 = tg["pos"]
		var ahead: float = squad_z - tp.z
		if ahead < 3.0 or ahead > 36.0:
			continue
		if ahead < bd:
			bd = ahead
			best = tg
	if not best.is_empty():
		var bp2: Vector3 = best["pos"]
		return Vector3(bp2.x, 1.0, bp2.z)
	var gt: Vector3 = _grenade_target()
	if gt.y >= 0.0:
		return gt + Vector3(0, 0.5, 0)
	var nt: Dictionary = _nearest_target(Vector3(p.x, 0.0, squad_z - 3.0), 30.0)
	if not nt.is_empty():
		return (nt["pos"] as Vector3) + Vector3(0, 0.6, 0)
	return Vector3(0, -1, 0)


func _step_heli(delta: float) -> void:
	if heli.is_empty():
		return
	var node: Node3D = heli["node"]
	(heli["rotor"] as Node3D).rotation.y += delta * 32.0
	(heli["tail"] as Node3D).rotation.x += delta * 40.0
	heli["chop"] = float(heli["chop"]) - delta
	if float(heli["chop"]) <= 0.0:
		heli["chop"] = 0.9
		sfx.play("helice", 3.0 if heli.has("air") else -9.0)
	if heli.has("air"):
		var tk: float = float(heli["air"]) + delta
		heli["air"] = tk
		var u: float = clamp(tk / 1.8, 0.0, 1.0)
		var ue: float = 1.0 - (1.0 - u) * (1.0 - u)
		var q: Vector3 = _bezier_through(heli["from"], Vector3(squad_x * 0.5, 5.5, squad_z + 2.5), _heli_spot(), ue)
		node.position = q
		# morro abajo mientras entra deprisa, ladeado; se endereza al llegar
		node.rotation = Vector3(-0.35 * (1.0 - ue), 0.0, sin(tk * 3.0) * 0.15 * (1.0 - ue))
		heli["pos"] = q
		if u < 1.0:
			return
		heli.erase("air")
		# el aire del rotor levanta polvo y aparta un poco a los de abajo
		var g := Vector3(q.x, 0.0, q.z)
		_spawn_wave(g, 1.2, true)
		_comp_dust(g, 22, 1.3)
		sfx.play("thud", 0.0, 0.45)
		shake = max(shake, 0.35)
		_vibrate(50)
		return
	var p: Vector3 = heli["pos"]
	heli["life"] = float(heli["life"]) - delta
	if float(heli["life"]) <= 0.0:
		# se acaba su tiempo: sube y se va por delante
		heli["out"] = float(heli["out"]) + delta
		var o: float = float(heli["out"])
		p += Vector3(0.0, 5.0 * o, -(RUN_SPEED * march + 10.0 + o * 12.0)) * delta
		heli["pos"] = p
		node.position = p
		node.rotation.x = lerp(node.rotation.x, -0.3, min(delta * 3.0, 1.0))
		if o > 2.0:
			node.queue_free()
			heli = {}
		return
	var want: Vector3 = _heli_spot()
	var vx: float = want.x - p.x
	p = p.lerp(want, min(delta * 2.5, 1.0))
	heli["pos"] = p
	node.position = p
	node.rotation = Vector3(-0.08 + sin(t * 1.3) * 0.03, 0.0, clamp(-vx * 0.12, -0.3, 0.3))
	heli["cd"] = float(heli["cd"]) - delta
	if float(heli["cd"]) > 0.0:
		return
	var aim: Vector3 = _heli_aim(p)
	if aim.y < 0.0:
		heli["cd"] = 0.25
		return
	heli["cd"] = 0.9
	var rdmg: float = max(28.0 + level * 7.0, dps() * 0.5)
	var bfrac: float = float(DIFF[_dl()]["mis_boss"]) * 0.06
	for k in 2:
		var muzzle: Vector3 = node.global_transform * ((heli["pods"] as Array)[k] as Vector3)
		var tp: Vector3 = aim + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		var dist: float = muzzle.distance_to(tp)
		var v: Vector3 = (tp - muzzle).normalized() * 30.0 + Vector3(0, 3.5 * (dist / 30.0) * 0.5, 0)
		_sp_launch = true
		_fire_rocket(muzzle, v, rdmg, 1.5, 2.0, bfrac)
		_sp_launch = false
	sfx.play("rocket", 0.0, 0.8)


# -- perro de cuerda: cae en una caja que revienta al tocar el suelo; sale ladrando, corre por
# delante del pelotón y muerde a los peluches que se acercan. Al acabarse la cuerda, se cae de lado.

func _launch_dog() -> void:
	var cm: Dictionary = MeshKit.dog_crate()
	var crate := Node3D.new()
	var box := MeshInstance3D.new()
	box.mesh = cm["box"]
	crate.add_child(box)
	var lid := MeshInstance3D.new()
	lid.mesh = cm["lid"]
	lid.position = Vector3(0, 1.36, 0)
	crate.add_child(lid)
	crate.scale = Vector3.ONE * 1.1
	level_root.add_child(crate)
	var dm: Dictionary = MeshKit.wind_dog()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = dm["body"]
	node.add_child(body)
	var legs: Array = []
	for la in dm["leg_at"]:
		var lg := Node3D.new()
		lg.position = la
		var lm := MeshInstance3D.new()
		lm.mesh = dm["leg"]
		lg.add_child(lm)
		node.add_child(lg)
		legs.append(lg)
	var key := MeshInstance3D.new()
	key.mesh = dm["key"]
	key.position = dm["key_at"]
	node.add_child(key)
	node.scale = Vector3.ONE * DOG_SC
	node.visible = false
	level_root.add_child(node)
	var spot := Vector3(clamp(squad_x, -TRACK_HALF + 1.0, TRACK_HALF - 1.0), 0.0, squad_z - squad_radius() - 11.0)
	crate.position = spot + Vector3(0, 12.0, 0)
	dog = {"node": node, "legs": legs, "key": key, "crate": crate, "lid": lid, "spot": spot, "pos": spot, "life": DOG_TIME,
		"phase": 0, "pt": 0.0, "u": 0.0, "bite_cd": 0.0, "pounce": 0.0, "out": 0.0, "tg": {}}
	sfx.play("silbido", -2.0, 1.1)
	hud.shout_text("¡PERRO AL ATAQUE!", Color("#FFB03B"), 72)
	sfx.voice("hurra", -2.0)


## A por quién va el perro: el peluche más cercano a él de los que hay por delante del pelotón
func _dog_target(p: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 1.0e9
	for tg in _plush_targets():
		var tp: Vector3 = tg["pos"]
		var ahead: float = squad_z - tp.z
		if ahead < -0.5 or ahead > 34.0:
			continue
		var d: float = Vector2(tp.x - p.x, tp.z - p.z).length()
		if d < bd:
			bd = d
			best = tg
	return best


func _dog_bite(tg: Dictionary) -> void:
	var tp: Vector3 = tg["pos"]
	dog["pounce"] = 0.25
	fx.emit(tp + Vector3(0, 0.6, 0), Fx.K_CONFETTI, [tg.get("color", Color.WHITE), Color("#F2EEE8")], 10, 2.0, 5.0, 0.6, -10.0, 0.5, 1.0, 1.0)
	sfx.play("mordisco", 0.0, visual_rng.randf_range(0.9, 1.15), 0.05)
	if is_same(tg, boss):
		_damage(tg, float(boss["max"]) * float(DIFF[_dl()]["mis_boss"]) * 0.04)
		dog["bite_cd"] = 0.4
	elif bool(tg.get("big", false)):
		_damage(tg, max(float(tg["max"]) * 0.08, dps() * 0.35))
		dog["bite_cd"] = 0.4
	else:
		_damage(tg, float(tg["hp"]) + 1.0)
		dog["bite_cd"] = 0.25
		# lo zarandea y se lleva por delante a los que están pegados (hasta 2)
		var extra: int = 0
		for zb in zombies:
			if extra >= 2 or zb["dead"] or not zb["active"] or zb["big"]:
				continue
			if (zb["pos"] as Vector3).distance_squared_to(tp) < 1.69:
				_damage(zb, float(zb["hp"]) + 1.0)
				extra += 1
	if rng.randf() < 0.3:
		sfx.play("guau", -4.0, visual_rng.randf_range(0.95, 1.1), 0.6)


func _step_dog(delta: float) -> void:
	if dog.is_empty():
		return
	var node: Node3D = dog["node"]
	var ph: int = int(dog["phase"])
	dog["pt"] = float(dog["pt"]) + delta
	var pt: float = float(dog["pt"])
	var spot: Vector3 = dog["spot"]
	if dog.has("crate"):
		var crate: Node3D = dog["crate"]
		if ph == 0:
			# la caja cae del cielo
			var u: float = clamp(pt / 0.75, 0.0, 1.0)
			crate.position = spot + Vector3(0, 12.0 * (1.0 - u * u), 0)
			crate.rotation = Vector3(0.0, (1.0 - u) * 3.0, (1.0 - u) * 0.5)
			if u >= 1.0:
				crate.position = spot
				crate.rotation = Vector3.ZERO
				_comp_dust(spot, 16)
				sfx.play("thud", 4.0, 0.6)
				shake = max(shake, 0.45)
				_vibrate(50)
				_landing_hit(spot, 2.4, 0.04)
				dog["phase"] = 1
				dog["pt"] = 0.0
			return
		if ph == 1:
			# tiembla y revienta: la tapa sale volando y el perro salta fuera ladrando
			crate.position = spot + Vector3(sin(pt * 70.0) * 0.06, 0, 0)
			crate.scale = Vector3.ONE * 1.1 * (1.0 + 0.05 * sin(pt * 40.0))
			if pt < 0.32:
				return
			var lid: Node3D = dog["lid"]
			lid.reparent(level_root, true)
			debris.append({"node": lid, "vel": Vector3(visual_rng.randf_range(-2.0, 2.0), 11.0, 2.0), "spin": Vector3(6, 2, 4), "life": 1.3, "scale": lid.scale})
			fx.emit(spot + Vector3(0, 1.0, 0), Fx.K_CONFETTI, [Color("#C08A4E"), Color("#8A5A2B"), Color("#FFD23F")], 30, 4.0, 9.0, 1.0, -12.0, 0.6, 1.3, 1.0)
			Fx.smoke(level_root, spot + Vector3(0, 0.6, 0), 10)
			sfx.play("guau", 4.0)
			sfx.play("fump", 0.0, 0.7)
			node.visible = true
			dog["phase"] = 2
			dog["pt"] = 0.0
			dog["crate_t"] = 0.0
			return
		# la caja se desarma y se queda en el suelo
		var ct: float = float(dog["crate_t"]) + delta
		dog["crate_t"] = ct
		var ck: float = clamp(ct / 0.3, 0.0, 1.0)
		crate.scale = Vector3(1.1 * (1.0 + ck * 0.3), 1.1 * max(1.0 - ck, 0.05), 1.1 * (1.0 + ck * 0.3))
		if ct > 0.9:
			crate.queue_free()
			dog.erase("crate")
	if ph == 2:
		# salta fuera de la caja
		var u2: float = clamp(pt / 0.45, 0.0, 1.0)
		node.scale = Vector3.ONE * DOG_SC * lerp(0.4, 1.0, min(u2 * 2.0, 1.0))
		node.position = spot + Vector3(0, sin(u2 * PI) * 2.0, -u2 * 1.2)
		node.rotation = Vector3(lerp(0.5, -0.3, u2), 0, 0)
		if u2 < 1.0:
			return
		dog["pos"] = spot + Vector3(0, 0, -1.2)
		dog["phase"] = 3
		_comp_dust(dog["pos"], 8, 0.6)
		return
	var p: Vector3 = dog["pos"]
	if ph == 4:
		# se le acaba la cuerda: se cae de lado, y puf
		dog["out"] = float(dog["out"]) + delta
		var o: float = float(dog["out"])
		node.rotation = Vector3(0.0, node.rotation.y, lerp(0.0, 1.5, clamp(o / 0.4, 0.0, 1.0)))
		node.position = p + Vector3(0, 0.25 * clamp(o / 0.4, 0.0, 1.0), 0)
		if o > 1.0:
			Fx.smoke(level_root, p + Vector3(0, 0.5, 0), 10)
			Fx.sparks(level_root, p + Vector3(0, 0.8, 0), Color("#FFD23F"), 16)
			node.queue_free()
			dog = {}
		return
	dog["life"] = float(dog["life"]) - delta
	if float(dog["life"]) <= 0.0:
		dog["phase"] = 4
		sfx.play("clac", -2.0, 0.6)
		return
	var r: float = squad_radius()
	var tg: Dictionary = dog["tg"]
	if not tg.is_empty():
		var tz: float = float((tg["pos"] as Vector3).z)
		if tg["dead"] or not tg["active"] or squad_z - tz > 36.0 or tz > squad_z + 1.0:
			tg = {}
	if tg.is_empty():
		tg = _dog_target(p)
		dog["tg"] = tg
	var want := Vector3(clamp(squad_x, -TRACK_HALF + 0.6, TRACK_HALF - 0.6), 0.0, squad_z - r - 2.5)
	var reach: float = 0.0
	if not tg.is_empty():
		want = tg["pos"]
		var hard: bool = is_same(tg, boss) or bool(tg.get("big", false))
		reach = float(tg["r"]) * (0.8 if hard else 0.45) + 0.7
	var to := Vector3(want.x - p.x, 0.0, want.z - p.z)
	var dist: float = to.length()
	var old: Vector3 = p
	if dist > reach + 0.05:
		p += to / dist * min(DOG_SPEED * delta, dist - reach)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), min(delta * 12.0, 1.0))
	elif tg.is_empty():
		node.rotation.y = lerp_angle(node.rotation.y, 0.0, min(delta * 8.0, 1.0))
	p.x = clamp(p.x, -TRACK_HALF + 0.4, TRACK_HALF - 0.4)
	dog["pos"] = p
	dog["bite_cd"] = max(float(dog["bite_cd"]) - delta, 0.0)
	if not tg.is_empty() and dist <= reach + 0.4 and float(dog["bite_cd"]) <= 0.0:
		_dog_bite(tg)
	# galope: patas de delante y de detrás a destiempo, la llave da vueltas
	var run_k: float = clamp((p - old).length() / max(delta, 0.001) / DOG_SPEED, 0.0, 1.0)
	dog["u"] = fmod(float(dog["u"]) + delta * (2.5 + 3.0 * run_k), 1.0)
	var u: float = float(dog["u"])
	var legs: Array = dog["legs"]
	for i in 4:
		var off: float = (0.0 if i < 2 else 0.5) + (0.08 if i % 2 == 1 else 0.0)
		(legs[i] as Node3D).rotation.x = sin((u + off) * TAU) * 0.8 * max(run_k, 0.15)
	(dog["key"] as Node3D).rotation.y += delta * (4.0 + 10.0 * run_k)
	dog["pounce"] = max(float(dog["pounce"]) - delta, 0.0)
	var pk: float = float(dog["pounce"]) / 0.25
	node.position = p + Vector3(0, absf(sin(u * TAU)) * 0.25 * run_k + sin(pk * PI) * 0.6, 0)
	node.rotation.x = sin(u * TAU) * 0.08 * run_k - sin(pk * PI) * 0.35
	node.rotation.z = 0.0


# -- dron: despega del pelotón, pasa rozando la cámara y se pone encima de la horda más apretada;
# su láser marca a los peluches de debajo (reciben más daño) y les suelta granadas pequeñas

func _launch_drone() -> void:
	var m: Dictionary = MeshKit.toy_drone()
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = m["body"]
	node.add_child(body)
	var props: Array = []
	for pa in m["prop_at"]:
		var pr := MeshInstance3D.new()
		pr.mesh = m["prop"]
		pr.position = pa
		node.add_child(pr)
		props.append(pr)
	node.scale = Vector3.ONE * 1.6
	level_root.add_child(node)
	var from := Vector3(squad_x, 1.2, squad_z)
	node.position = from
	if mark_mat == null:
		mark_mat = ShaderMaterial.new()
		mark_mat.shader = load("res://shaders/shockwave.gdshader")
		mark_mat.set_shader_parameter("wall", false)
		mark_mat.set_shader_parameter("tint", Color(1.0, 0.15, 0.1))
	if laser_mat == null:
		laser_mat = StandardMaterial3D.new()
		laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		laser_mat.albedo_color = Color(1.0, 0.12, 0.08, 0.8)
		laser_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(DRONE_R * 2.0, DRONE_R * 2.0)
	ring.mesh = pm
	ring.material_override = mark_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	level_root.add_child(ring)
	var laser := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.035
	lm.bottom_radius = 0.035
	lm.height = 1.0
	lm.radial_segments = 8
	lm.rings = 1
	laser.mesh = lm
	laser.material_override = laser_mat
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser.visible = false
	level_root.add_child(laser)
	drone = {"node": node, "props": props, "eye": m["eye"], "ring": ring, "laser": laser, "pos": from, "from": from,
		"life": DRONE_TIME, "air": 0.0, "drop": 0.6, "out": 0.0, "buzz": 0.0, "spot_t": 0.0, "lz": Vector3.ZERO, "lz_t": 0.0}
	_drone_update_spot()
	hud.shout_text("¡DRON!", Color("#FF8A3B"), 84)
	sfx.voice("hurra", -2.0)


## Encima de la horda más apretada de 6 a 26 m por delante (o en cabeza si no hay nadie). Se
## recalcula 4 veces por segundo: con muchas hordas, contar vecinos cuesta.
func _drone_update_spot() -> void:
	var best := Vector3(clamp(squad_x, -TRACK_HALF + 1.0, TRACK_HALF - 1.0), DRONE_Y, squad_z - squad_radius() - 7.0)
	var best_n: float = 0.5
	var zs: Array = []
	for zb0 in _plush_targets():
		var a0: float = squad_z - float((zb0["pos"] as Vector3).z)
		if a0 > 6.0 - DRONE_R and a0 < 26.0 + DRONE_R:
			zs.append(zb0)
	for zb in zs:
		var zp: Vector3 = zb["pos"]
		var ahead: float = squad_z - zp.z
		if ahead < 6.0 or ahead > 26.0:
			continue
		var is_boss: bool = is_same(zb, boss)
		var n: float = 3.0 if (bool(zb.get("big", false)) or is_boss) else 0.0
		for o in zs:
			if (o["pos"] as Vector3).distance_squared_to(zp) < DRONE_R * DRONE_R:
				n += 1.0
		n -= ahead * 0.12   # mejor la que llega antes, y así se le ve más grande
		if n > best_n:
			best_n = n
			# delante del jefe, no dentro de su cabeza
			best = Vector3(zp.x, DRONE_Y, zp.z + (float(zb["r"]) + 1.2 if is_boss else 0.8))
	drone["spot"] = best


func _laser_between(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.01:
		return
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)


func _step_drone(delta: float) -> void:
	if drone.is_empty():
		return
	var node: Node3D = drone["node"]
	for pr in drone["props"]:
		(pr as Node3D).rotation.y += delta * 45.0
	drone["buzz"] = float(drone["buzz"]) - delta
	if float(drone["buzz"]) <= 0.0:
		drone["buzz"] = 0.95
		sfx.play("dron", 2.0 if drone.has("air") else -11.0)
	var ring: MeshInstance3D = drone["ring"]
	var laser: MeshInstance3D = drone["laser"]
	drone["spot_t"] = float(drone["spot_t"]) - delta
	if float(drone["spot_t"]) <= 0.0:
		drone["spot_t"] = 0.25
		_drone_update_spot()
	if drone.has("air"):
		# despega girando sobre sí mismo y pasa muy cerca de la cámara
		var tk: float = float(drone["air"]) + delta
		drone["air"] = tk
		var u: float = clamp(tk / 1.4, 0.0, 1.0)
		var ue: float = u * u * (3.0 - 2.0 * u)
		var q: Vector3 = _bezier_through(drone["from"], Vector3(squad_x * 0.5, cam.position.y - 2.2, cam.position.z - 3.5), drone["spot"], ue)
		node.position = q
		node.rotation = Vector3(-0.4 * sin(u * PI), tk * 7.0 * (1.0 - u), 0.0)
		drone["pos"] = q
		if u < 1.0:
			return
		drone.erase("air")
		node.rotation = Vector3.ZERO
		Fx.sparks(level_root, q, Color("#FF5A3B"), 20)
		sfx.play("pickup", -4.0, 1.3)
		return
	var p: Vector3 = drone["pos"]
	drone["life"] = float(drone["life"]) - delta
	if float(drone["life"]) <= 0.0:
		# se va hacia arriba y se pierde
		ring.visible = false
		laser.visible = false
		drone["out"] = float(drone["out"]) + delta
		var o: float = float(drone["out"])
		p += Vector3(0.0, 9.0 * o + 2.0, -RUN_SPEED * march) * delta
		drone["pos"] = p
		node.position = p
		node.rotation.y += delta * 8.0
		if o > 1.2:
			Fx.sparks(level_root, p, Color("#FF8A3B"), 14)
			node.queue_free()
			ring.queue_free()
			laser.queue_free()
			drone = {}
		return
	var want: Vector3 = drone["spot"]
	var old: Vector3 = p
	p = p.lerp(want, min(delta * 3.0, 1.0))
	p.y = want.y + sin(t * 4.0) * 0.12
	drone["pos"] = p
	node.position = p
	var v: Vector3 = (p - old) / max(delta, 0.001)
	node.rotation = Vector3(clamp(v.z * 0.04, -0.35, 0.35), 0.0, clamp(-v.x * 0.04, -0.35, 0.35))
	# marca a los peluches que tiene debajo
	var g := Vector3(p.x, 0.0, p.z)
	var lit: Array = []
	for tg in _plush_targets():
		var tp: Vector3 = tg["pos"]
		if Vector2(tp.x - g.x, tp.z - g.z).length() < DRONE_R + float(tg["r"]) * 0.5:
			tg["mark_t"] = t + 0.35
			lit.append(tg)
	ring.visible = true
	ring.position = g + Vector3(0, 0.07, 0)
	ring.rotation.y += delta * 1.5
	ring.set_instance_shader_parameter("fade", (0.6 if not lit.is_empty() else 0.3) + 0.25 * sin(t * 12.0))
	# el láser salta de un peluche marcado a otro
	drone["lz_t"] = float(drone["lz_t"]) - delta
	if float(drone["lz_t"]) <= 0.0:
		drone["lz_t"] = 0.15
		if lit.is_empty():
			drone["lz"] = g
		else:
			var lt: Dictionary = lit[rng.randi() % lit.size()]
			drone["lz"] = (lt["pos"] as Vector3) + Vector3(0, 0.7 if not is_same(lt, boss) else 2.5, 0)
	var eye: Vector3 = node.global_transform * (drone["eye"] as Vector3)
	var lz: Vector3 = drone["lz"]
	laser.visible = not lit.is_empty() or fmod(t, 0.5) < 0.35
	_laser_between(laser, eye, lz)
	if not lit.is_empty() and rng.randf() < 0.5:
		fx.emit(lz, Fx.K_SPARK, [Color(4.0, 0.6, 0.4), Color(3.0, 1.2, 0.8)], 1, 0.5, 2.0, 0.15, 0.0, 0.0, 1.4, 1.0)
	drone["drop"] = float(drone["drop"]) - delta
	if float(drone["drop"]) <= 0.0 and not lit.is_empty():
		drone["drop"] = 0.85
		_drone_drop(node.global_transform * Vector3(0, -0.3, 0))


func _drone_drop(from: Vector3) -> void:
	if grenade_mesh == null:
		grenade_mesh = MeshKit.grenade()
	var node := MeshInstance3D.new()
	node.mesh = grenade_mesh
	node.scale = Vector3.ONE * 1.1
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.position = from
	drone_drops.append({"node": node, "pos": from, "vy": -1.0})
	sfx.play("clac", -6.0, 1.3, 0.05)


func _step_drone_drops(delta: float) -> void:
	var i: int = drone_drops.size() - 1
	while i >= 0:
		var d: Dictionary = drone_drops[i]
		var vy: float = float(d["vy"]) - 22.0 * delta
		d["vy"] = vy
		var p: Vector3 = d["pos"]
		p.y += vy * delta
		d["pos"] = p
		var node: Node3D = d["node"]
		node.position = p
		node.rotation += Vector3(8.0, 3.0, 0.0) * delta
		if p.y <= 0.25:
			_sp_hit = true
			_drone_blast(Vector3(p.x, 0.0, p.z))
			_sp_hit = false
			node.queue_free()
			drone_drops.remove_at(i)
		i -= 1


func _drone_blast(p: Vector3) -> void:
	Fx.sparks(level_root, p + Vector3(0, 0.3, 0), Color("#FFB03B"), 26)
	Fx.smoke(level_root, p, 6)
	fx.emit(p + Vector3(0, 0.5, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 8, 1.5, 4.0, 0.35, -1.0, 0.6, 1.6, 3.0)
	sfx.play("boom", -6.0, visual_rng.randf_range(1.15, 1.35), 0.05)
	shake = max(shake, 0.12)
	var dmg: float = max(18.0 + level * 5.0, dps() * 0.12) * (1.0 + gun_bonus)
	for tg in _targets():
		if tg["dead"] or tg.has("reward"):
			continue
		var tp: Vector3 = tg["pos"]
		if Vector2(tp.x - p.x, tp.z - p.z).length() < 2.4 + float(tg["r"]) * 0.3:
			_damage(tg, dmg * (2.0 if bool(tg.get("big", false)) else 1.0))


# -- médico: llega en ambulancia con la sirena, frena al lado del pelotón y se baja de un salto;
# la ambulancia se va marcha atrás. Mientras dura, devuelve poco a poco los soldados perdidos.

func _crew_rig(kind: String) -> Dictionary:
	var rig: Dictionary = MeshKit.toon_soldier_rig(0)
	var gear: Dictionary = MeshKit.trooper_gear(kind)
	var hg := MeshInstance3D.new()
	hg.mesh = gear["head"]
	(rig["neck"] as Node3D).add_child(hg)
	var bg := MeshInstance3D.new()
	bg.mesh = gear["back"]
	(rig["hip"] as Node3D).add_child(bg)
	return rig


func _launch_medic() -> void:
	var am: Dictionary = MeshKit.toy_ambulance()
	var amb := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = am["body"]
	amb.add_child(body)
	var wheels: Array = []
	for wa in am["wheel_at"]:
		var w := MeshInstance3D.new()
		w.mesh = am["wheel"]
		w.position = wa
		amb.add_child(w)
		wheels.append(w)
	var lights: Array = []
	for k in 2:
		var lm := MeshInstance3D.new()
		lm.mesh = (am["lights"] as Array)[k]
		lm.position = (am["lights_at"] as Array)[k]
		amb.add_child(lm)
		lights.append(lm)
	amb.scale = Vector3.ONE * 1.35
	level_root.add_child(amb)
	var rig: Dictionary = _crew_rig("medico")
	var holder := Node3D.new()
	holder.add_child(rig["root"])
	holder.scale = Vector3.ONE * CREW_SC
	holder.visible = false
	level_root.add_child(holder)
	var side: float = -float(jeep["side"]) if not jeep.is_empty() else _roomy_side()
	medic = {"node": holder, "rig": rig, "amb": amb, "wheels": wheels, "lights": lights, "side": side, "pos": Vector3.ZERO,
		"life": MEDIC_TIME, "phase": 0, "pt": 0.0, "heal": 0.5, "u": 0.0, "out": 0.0, "siren": 0.0}
	amb.position = _amb_spot(17.0)
	hud.shout_text("¡MÉDICO!", Color("#4BE08A"), 84)
	sfx.voice("hurra", -2.0)


## La ambulancia frena al lado de la primera fila (más atrás la cámara la corta por abajo)
func _amb_spot(rel: float) -> Vector3:
	var lim: float = TRACK_HALF - 1.1
	var r: float = squad_radius()
	return Vector3(clamp(squad_x + float(medic["side"]) * (r + 2.0), -lim, lim), 0.0, squad_z - r - 1.2 + rel)


func _medic_spot() -> Vector3:
	var lim: float = TRACK_HALF - 0.5
	return Vector3(clamp(squad_x + float(medic["side"]) * (squad_radius() + 0.8), -lim, lim), 0.0, squad_z - 0.3)


func _step_medic(delta: float) -> void:
	if medic.is_empty():
		return
	var node: Node3D = medic["node"]
	var rig: Dictionary = medic["rig"]
	medic["pt"] = float(medic["pt"]) + delta
	var pt: float = float(medic["pt"])
	var ph: int = int(medic["phase"])
	if medic.has("amb"):
		var amb: Node3D = medic["amb"]
		var lights: Array = medic["lights"]
		var blink: bool = fmod(t, 0.3) < 0.15
		(lights[0] as Node3D).visible = blink
		(lights[1] as Node3D).visible = not blink
		medic["siren"] = float(medic["siren"]) - delta
		if float(medic["siren"]) <= 0.0 and ph < 2:
			medic["siren"] = 1.55
			sfx.play("sirena", 2.0)
		var rel: float = 15.0
		if ph == 0:
			var u: float = clamp(pt / 1.0, 0.0, 1.0)
			rel = lerp(17.0, 0.0, 1.0 - (1.0 - u) * (1.0 - u))
			amb.rotation.x = 0.0
			if u >= 1.0:
				medic["phase"] = 1
				medic["pt"] = 0.0
				sfx.play("thud", -2.0, 1.4)
				_comp_dust(amb.position + Vector3(0, 0, 1.2), 8, 0.6)
		elif ph == 1:
			rel = 0.0
			# frenazo: el morro se hunde y vuelve
			amb.rotation.x = -0.07 * sin(clamp(pt / 0.35, 0.0, 1.0) * PI)
		else:
			# se va marcha atrás
			var o: float = float(medic["out"]) + delta
			medic["out"] = o
			rel = o * o * 10.0
			amb.rotation.x = 0.03
			if o > 1.4:
				amb.queue_free()
				medic.erase("amb")
		if medic.has("amb"):
			var old: Vector3 = amb.position
			amb.position = _amb_spot(rel)
			for w in medic["wheels"]:
				(w as Node3D).rotation.x -= (old.z - amb.position.z) / (0.36 * 1.35)
		if ph == 0:
			return
		if ph == 1:
			# se baja de un salto por la puerta de atrás
			var ju: float = clamp(pt / 0.5, 0.0, 1.0)
			var door: Vector3 = amb.position + Vector3(0, 0.6, 1.5)
			node.visible = true
			node.position = _arc(door, _medic_spot(), ju, 1.2)
			ToonPoses.pose(rig, "soldado", "run", 0.25)
			if ju < 1.0:
				return
			medic["pos"] = _medic_spot()
			medic["phase"] = 2
			medic["pt"] = 0.0
			Fx.sparks(level_root, node.position + Vector3(0, 1.0, 0), Color("#4BE08A"), 20)
	var p: Vector3 = medic["pos"]
	medic["life"] = float(medic["life"]) - delta
	if float(medic["life"]) <= 0.0:
		# se despide con un destello verde y se mete en el pelotón
		var o2: float = -float(medic["life"])
		node.scale = Vector3.ONE * CREW_SC * max(1.0 - o2 * 2.2, 0.01)
		node.position = p.lerp(Vector3(squad_x, 0.0, squad_z), min(o2 * 2.0, 1.0))
		if o2 > 0.45:
			Fx.sparks(level_root, node.position + Vector3(0, 0.6, 0), Color("#4BE08A"), 16)
			node.queue_free()
			if medic.has("amb"):
				(medic["amb"] as Node3D).queue_free()
			medic = {}
		return
	var want: Vector3 = _medic_spot()
	p.x = move_toward(p.x, want.x, 6.0 * delta)
	p.z = move_toward(p.z, want.z, 9.0 * delta)
	medic["pos"] = p
	node.position = p
	var running: bool = march > 0.3 and state == State.RUN
	medic["u"] = fmod(float(medic["u"]) + delta * (1.6 if running else 0.6), 1.0)
	ToonPoses.pose(rig, "soldado", "run" if running else "shoot", float(medic["u"]))
	# cura: soldado a soldado, hasta los que llegó a tener
	medic["heal"] = float(medic["heal"]) - delta
	if float(medic["heal"]) > 0.0:
		return
	medic["heal"] = 1.0
	if count <= 0 or count >= peak_count:
		return
	var n: int = mini(maxi(1, int(round(float(peak_count) * 0.03))), peak_count - count)
	count += n
	var sq := Vector3(squad_x, 1.0, squad_z)
	fx.emit(sq, Fx.K_SPARK, [Color(0.6, 3.2, 1.4), Color(2.4, 3.2, 2.4), Color(1.0, 3.0, 1.0)], 18, 1.0, 3.0, 0.8, 2.5, 0.8, 1.6, 2.0)
	fx.emit(p + Vector3(0, 1.4, 0), Fx.K_CONFETTI, [Color("#4BE08A"), Color("#F7F3E8")], 6, 1.0, 2.5, 0.8, -4.0, 0.8, 1.0, 1.0)
	sfx.play("cura", -3.0, visual_rng.randf_range(0.97, 1.05))


# -- ingeniero: corre por delante del pelotón y monta una torreta que dispara hasta que el
# pelotón la pasa; la recoge y corre a montar la siguiente. La primera llega volando por piezas.

func _launch_eng() -> void:
	var rig: Dictionary = _crew_rig("ingeniero")
	var holder := Node3D.new()
	holder.add_child(rig["root"])
	holder.scale = Vector3.ONE * CREW_SC
	level_root.add_child(holder)
	var p := Vector3(squad_x, 0.0, squad_z - squad_radius() * 0.6)
	holder.position = p
	var tm: Dictionary = MeshKit.toy_turret()
	var tur := Node3D.new()
	var base := MeshInstance3D.new()
	base.mesh = tm["base"]
	tur.add_child(base)
	var gun := MeshInstance3D.new()
	gun.mesh = tm["gun"]
	gun.position = tm["gun_at"]
	tur.add_child(gun)
	tur.scale = Vector3.ONE * TURRET_SC
	tur.visible = false
	level_root.add_child(tur)
	eng = {"node": holder, "rig": rig, "tur": tur, "base": base, "gun": gun, "muzzle": tm["muzzle"], "pos": p, "life": ENG_TIME,
		"phase": 0, "pt": 0.0, "u": 0.0, "fire": 0.0, "first": true, "side": _roomy_side(), "out": 0.0, "clank": 0.0,
		"gun_at": tm["gun_at"]}
	_eng_pick_spot(22.0)
	# la primera torreta llega volando por piezas desde detrás de la cámara
	var spot: Vector3 = eng["spot"]
	eng["fly_t"] = 0.0
	eng["base_from"] = Vector3(spot.x - 3.0, cam.position.y - 1.0, cam.position.z + 2.0)
	eng["gun_from"] = Vector3(spot.x + 3.0, cam.position.y + 1.0, cam.position.z + 4.0)
	base.top_level = true
	gun.top_level = true
	base.global_position = eng["base_from"]
	gun.global_position = eng["gun_from"]
	base.scale = Vector3.ONE * TURRET_SC
	gun.scale = Vector3.ONE * TURRET_SC
	tur.position = spot
	tur.visible = true
	sfx.play("silbido", -4.0, 0.9)
	hud.shout_text("¡INGENIERO!", Color("#FFD23F"), 84)
	sfx.voice("hurra", -2.0)


## Sitio para la próxima torreta, a un lado del pelotón (va alternando). Lejos: mientras él corre
## y la monta, el pelotón sigue avanzando a 6 m/s y se le echaría encima enseguida.
func _eng_pick_spot(ahead: float = 17.0) -> void:
	var r: float = squad_radius()
	var side: float = float(eng["side"])
	var x: float = clamp(squad_x + side * (r * 0.5 + 0.8), -TRACK_HALF + 1.0, TRACK_HALF - 1.0)
	var z: float = squad_z - r - ahead * march
	for e in _big_enemies():
		var ep: Vector3 = e["pos"]
		if ep.z < squad_z and absf(ep.x - x) < float(e["r"]) + 1.5 and z < ep.z + float(e["r"]) + 2.5:
			z = ep.z + float(e["r"]) + 2.5
	eng["spot"] = Vector3(x, 0.0, min(z, squad_z - r - 4.0))
	eng["side"] = -side


func _step_eng(delta: float) -> void:
	if eng.is_empty():
		return
	var node: Node3D = eng["node"]
	var rig: Dictionary = eng["rig"]
	var tur: Node3D = eng["tur"]
	var gun: Node3D = eng["gun"]
	var base: Node3D = eng["base"]
	var spot: Vector3 = eng["spot"]
	var p: Vector3 = eng["pos"]
	eng["pt"] = float(eng["pt"]) + delta
	var pt: float = float(eng["pt"])
	var ph: int = int(eng["phase"])
	eng["u"] = fmod(float(eng["u"]) + delta * (3.2 if ph == 0 else 1.7), 1.0)
	if eng.has("fly_t"):
		# piezas de la primera torreta en el aire
		var ft: float = float(eng["fly_t"]) + delta
		eng["fly_t"] = ft
		var fu: float = clamp(ft / 1.1, 0.0, 1.0)
		var bto: Vector3 = spot
		var gto: Vector3 = spot + (eng["gun_at"] as Vector3) * TURRET_SC
		base.global_position = _arc(eng["base_from"], bto, fu, 2.0)
		gun.global_position = _arc(eng["gun_from"], gto, clamp(fu * 1.1 - 0.1, 0.0, 1.0), 2.5)
		base.rotation = Vector3(0, (1.0 - fu) * 5.0, (1.0 - fu) * 1.2)
		gun.rotation = Vector3((1.0 - fu) * 3.0, (1.0 - fu) * -4.0, 0)
		if fu >= 1.0:
			eng.erase("fly_t")
			base.top_level = false
			gun.top_level = false
			base.position = Vector3.ZERO
			base.rotation = Vector3.ZERO
			base.scale = Vector3.ONE
			gun.position = eng["gun_at"]
			gun.rotation = Vector3.ZERO
			gun.scale = Vector3.ONE
			_comp_dust(spot, 14)
			Fx.sparks(level_root, spot + Vector3(0, 1.0, 0), Color("#FFD23F"), 40)
			sfx.play("thud", 2.0, 0.7)
			sfx.play("clac", 2.0, 0.6)
			shake = max(shake, 0.4)
			_vibrate(50)
			_landing_hit(spot, 2.2, 0.04)
	if float(eng["life"]) > 0.0:
		eng["life"] = float(eng["life"]) - delta
	var ending: bool = float(eng["life"]) <= 0.0
	if ph == 0:
		# corre al sitio
		var to := Vector3(spot.x + 1.0 * signf(squad_x - spot.x + 0.01) - p.x, 0.0, spot.z + 0.9 - p.z)
		var dist: float = to.length()
		if dist > 0.05:
			p += to / dist * min(15.0 * delta, dist)
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), min(delta * 10.0, 1.0))
		eng["pos"] = p
		node.position = p
		ToonPoses.pose(rig, "soldado", "run", float(eng["u"]))
		if ending:
			_eng_exit(delta)
			return
		if dist < 0.3 and not eng.has("fly_t"):
			eng["phase"] = 1
			eng["pt"] = 0.0
			if not bool(eng["first"]):
				tur.position = spot
				tur.visible = true
				tur.scale = Vector3.ONE * 0.05
		return
	if ph == 1:
		# monta la torreta a martillazos (chispas de soldar)
		node.rotation.y = lerp_angle(node.rotation.y, _yaw_to(p, spot), min(delta * 10.0, 1.0))
		ToonPoses.pose(rig, "soldado", "shoot", fmod(pt * 3.0, 1.0))
		var bt: float = 0.5 if bool(eng["first"]) else 0.6
		var k: float = clamp(pt / bt, 0.0, 1.0)
		if not bool(eng["first"]):
			tur.scale = Vector3.ONE * TURRET_SC * (k + sin(k * PI) * 0.15)
		eng["clank"] = float(eng["clank"]) - delta
		if float(eng["clank"]) <= 0.0:
			eng["clank"] = 0.15
			sfx.play("clac", -3.0, visual_rng.randf_range(0.55, 0.75))
			fx.emit(spot + Vector3(visual_rng.randf_range(-0.5, 0.5), 0.9, 0.4) * TURRET_SC, Fx.K_SPARK, [Color(4.0, 3.4, 1.4), Color(3.4, 3.4, 4.0)], 6, 1.5, 4.0, 0.25, -6.0, 0.6, 1.2, 1.0)
		if k < 1.0:
			return
		tur.scale = Vector3.ONE * TURRET_SC
		eng["first"] = false
		eng["phase"] = 2
		eng["pt"] = 0.0
		sfx.play("pickup", -6.0, 0.8)
		return
	if ph == 2:
		# la torreta dispara hasta que el pelotón la pasa; él al lado, apuntando con el fusil
		node.rotation.y = lerp_angle(node.rotation.y, 0.0, min(delta * 6.0, 1.0))
		ToonPoses.pose(rig, "soldado", "shoot", float(eng["u"]))
		var tp: Vector3 = spot
		var tg: Dictionary = _nearest_target(tp + Vector3(0, 0, -0.5), RANGE)
		var aim: float = sin(t * 0.9) * 0.25
		if not tg.is_empty():
			aim = clamp(_yaw_to(tp, tg["pos"]), -0.8, 0.8) + sin(t * 3.1) * 0.18
		gun.rotation.y = lerp_angle(gun.rotation.y, aim, min(delta * 9.0, 1.0))
		if not tg.is_empty() and not ending:
			eng["fire"] = float(eng["fire"]) + delta * TURRET_RATE
			var dmg: float = max(dps() * 0.5, 10.0 + level * 4.0) / TURRET_RATE
			var flashed: bool = false
			while float(eng["fire"]) >= 1.0:
				eng["fire"] = float(eng["fire"]) - 1.0
				var d: Vector3 = -gun.global_transform.basis.z
				d.y = 0.0
				d = d.normalized().rotated(Vector3.UP, rng.randf_range(-0.04, 0.04))
				d.y = -0.05
				var muzzle: Vector3 = gun.global_transform * (eng["muzzle"] as Vector3)
				_ally_bullet(muzzle, d, dmg)
				if not flashed:
					flashed = true
					fx.emit(muzzle, Fx.K_SPARK, [Color(3.4, 2.6, 0.8), Color(3.0, 2.0, 0.6)], 3, 0.5, 2.5, 0.07, 0.0, 0.0, 2.4, 0.0)
					sfx.play("pew", -11.0, visual_rng.randf_range(0.75, 0.85), 0.05)
					gun.position.z = 0.06
		gun.position.z = move_toward(gun.position.z, 0.0, delta * 0.6)
		# la recoge cuando la primera fila del pelotón llega a ella
		if ending or squad_z - squad_radius() - 0.5 < spot.z:
			eng["phase"] = 3
			eng["pt"] = 0.0
		return
	# ph == 3: la recoge (se encoge en su caja de herramientas) y va a por el siguiente sitio
	ToonPoses.pose(rig, "soldado", "run", float(eng["u"]))
	var pk: float = clamp(pt / 0.35, 0.0, 1.0)
	tur.scale = Vector3.ONE * TURRET_SC * max(1.0 - pk, 0.02)
	if pk < 1.0:
		return
	tur.visible = false
	Fx.smoke(level_root, spot + Vector3(0, 0.5, 0), 6)
	sfx.play("clac", -4.0, 0.9)
	if ending:
		eng["phase"] = 0
		eng["pt"] = 0.0
		return
	_eng_pick_spot()
	eng["phase"] = 0
	eng["pt"] = 0.0


## Se acaba su tiempo: vuelve corriendo al pelotón y se mete entre los demás
func _eng_exit(delta: float) -> void:
	var node: Node3D = eng["node"]
	eng["out"] = float(eng["out"]) + delta
	var o: float = float(eng["out"])
	var p: Vector3 = eng["pos"]
	p = p.move_toward(Vector3(squad_x, 0.0, squad_z), 10.0 * delta)
	eng["pos"] = p
	node.position = p
	node.scale = Vector3.ONE * CREW_SC * max(1.0 - max(o - 0.3, 0.0) * 2.5, 0.01)
	if o > 0.75:
		Fx.sparks(level_root, p + Vector3(0, 0.6, 0), Color("#FFD23F"), 14)
		node.queue_free()
		(eng["tur"] as Node3D).queue_free()
		eng = {}


# ------------------------------------------------------------ mortero y lanzacohetes (cuartel, entrega 3)
# Como el resto del pelotón, solo tiran hacia delante: se apunta moviéndose de lado.

const MORTAR_EVERY := 2.0      # una bomba cada 2 s
const MORTAR_DIST := 15.0      # cae unos 15 m por delante del artillero, donde marca la diana
const MORTAR_FLIGHT := 1.1     # s en el aire (mientras, el pelotón sigue avanzando)
const MORTAR_R := 3.8
const SALVO_EVERY := 2.4
const SALVO_N := 6
const SALVO_FAN := 0.26        # medio abanico (rad): unos 15 grados a cada lado
var shells: Array = []
var shell_aim_mat: ShaderMaterial


## ¿Hay a quién tirar entre zmin y zmax por delante y no más lejos que half_w de lado?
func _heavy_has_targets(p: Vector3, zmin: float, zmax: float, half_w: float) -> bool:
	for tg in _targets():
		if tg["dead"] or tg.has("reward") or tg.has("balloon"):
			continue
		var tp: Vector3 = tg["pos"]
		var dz: float = p.z - tp.z
		var rr: float = float(tg["r"])
		if dz > zmin - rr and dz < zmax + rr and absf(tp.x - p.x) < half_w + rr:
			return true
	return false


## Donde caería una bomba disparada ahora: MORTAR_DIST por delante del artillero cuando llegue al
## suelo (se suma lo que el pelotón avanza mientras vuela)
## El mortero no gasta bombas en un peluche suelto: dispara cuando la diana pilla a 3 o más, a uno
## grande o a un gigante o jefe. Cuenta también a los que están algo más allá, porque mientras la
## bomba vuela siguen andando hacia el pelotón.
func _mortar_worth(p: Vector3) -> bool:
	var spot: Vector3 = _mortar_spot(p)
	var n: float = 0.0
	for tg in _targets():
		if tg["dead"] or tg.has("reward") or tg.has("balloon"):
			continue
		var tp: Vector3 = tg["pos"]
		var rr: float = float(tg["r"])
		var dz: float = tp.z - spot.z
		if absf(tp.x - spot.x) > MORTAR_R + rr * 0.3 or dz < -MORTAR_R - 2.5 - rr or dz > MORTAR_R + rr:
			continue
		n += 3.0 if (bool(tg.get("big", false)) or not tg.has("lunged")) else 1.0
		if n >= 3.0:
			return true
	return false


func _mortar_spot(p: Vector3) -> Vector3:
	return Vector3(clamp(p.x, -TRACK_HALF + 0.6, TRACK_HALF - 0.6), 0.0, p.z - MORTAR_DIST - RUN_SPEED * march * MORTAR_FLIGHT)


## Diana del mortero: anillo amarillo en el suelo donde caerá la próxima bomba (va con el artillero)
func _make_mortar_aim() -> MeshInstance3D:
	if shell_aim_mat == null:
		shell_aim_mat = ShaderMaterial.new()
		shell_aim_mat.shader = load("res://shaders/shockwave.gdshader")
		shell_aim_mat.set_shader_parameter("wall", false)
		shell_aim_mat.set_shader_parameter("tint", Color(1.0, 0.85, 0.25))
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MORTAR_R * 2.0, MORTAR_R * 2.0)
	ring.mesh = pm
	ring.material_override = shell_aim_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = _mortar_spot(heavy["pos"]) + Vector3(0, 0.06, 0)
	return ring


func _heavy_mortar(delta: float, firing: bool) -> void:
	var p: Vector3 = heavy["pos"]
	var aim: MeshInstance3D = heavy.get("aim")
	heavy["cd"] = float(heavy["cd"]) - delta
	var cd: float = float(heavy["cd"])
	if aim != null:
		aim.position = _mortar_spot(p) + Vector3(0, 0.06, 0)
		# late más fuerte justo antes de disparar
		var k: float = 1.0 - clamp(cd / MORTAR_EVERY, 0.0, 1.0)
		aim.set_instance_shader_parameter("fade", (0.28 + 0.4 * k * k) * (1.0 if firing else 0.55))
		aim.scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 9.0))
	if not firing or cd > 0.0 or float(heavy["ammo"]) < 1.0:
		return
	heavy["cd"] = MORTAR_EVERY
	heavy["ammo"] = float(heavy["ammo"]) - 1.0
	heavy["kick"] = 1.6
	var muzzle: Vector3 = _heavy_muzzle()
	_fire_shell(muzzle, _mortar_spot(p))


func _fire_shell(from: Vector3, to: Vector3) -> void:
	if nade_mat == null:
		nade_mat = ShaderMaterial.new()
		nade_mat.shader = load("res://shaders/shockwave.gdshader")
		nade_mat.set_shader_parameter("wall", false)
		nade_mat.set_shader_parameter("tint", Color(1.0, 0.18, 0.12))
	var node := MeshInstance3D.new()
	node.mesh = MeshKit.mortar_shell()
	node.scale = Vector3.ONE * 2.2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.position = from
	# círculo rojo fijo donde va a caer (de este no se apartan: la gracia es apuntar bien)
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MORTAR_R * 2.0, MORTAR_R * 2.0)
	ring.mesh = pm
	ring.material_override = nade_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = Vector3(to.x, 0.07, to.z)
	shells.append({"node": node, "ring": ring, "from": from, "to": to, "t": 0.0, "dur": MORTAR_FLIGHT, "apex": 9.0, "whistle": false})
	# fogonazo y humo por la boca del tubo
	fx.emit(from, Fx.K_SPARK, [Color(3.4, 2.4, 0.9), Color(3.0, 1.6, 0.5)], 8, 1.0, 4.0, 0.14, 0.0, 0.8, 1.6, 2.0)
	fx.emit(from, Fx.K_PUFF, [Color("#F2EEE8"), Color("#C9C2B8"), Color("#B0A898")], 5, 0.6, 2.4, 0.7, 0.6, 0.8, 1.2, 2.2)
	sfx.play("mortero", 0.0, visual_rng.randf_range(0.92, 1.06), 0.05)
	shake = max(shake, 0.12)
	_vibrate(20)


func _step_shells(delta: float) -> void:
	var i: int = shells.size() - 1
	while i >= 0:
		var g: Dictionary = shells[i]
		g["t"] = float(g["t"]) + delta
		var u: float = clamp(float(g["t"]) / float(g["dur"]), 0.0, 1.0)
		var from: Vector3 = g["from"]
		var to: Vector3 = g["to"]
		var p: Vector3 = from.lerp(to, u)
		p.y = lerp(from.y, 0.2, u) + sin(u * PI) * float(g["apex"])
		var node: Node3D = g["node"]
		var prev: Vector3 = node.position
		node.position = p
		if (p - prev).length() > 0.001:
			node.look_at(p + (p - prev), Vector3.UP)
		fx.emit(p, Fx.K_PUFF, [Color("#EDEAE4"), Color("#D5D0C8")], 1, 0.1, 0.4, 0.5, 0.4, 0.2, 0.9, 2.0)
		if not bool(g["whistle"]) and u > 0.4:
			g["whistle"] = true
			sfx.play("silbido", -6.0, visual_rng.randf_range(1.15, 1.3), 0.05)
		var ring: MeshInstance3D = g["ring"]
		ring.set_instance_shader_parameter("fade", 0.55 + 0.45 * sin(float(g["t"]) * 18.0))
		ring.scale = Vector3.ONE * lerp(1.2, 1.0, u)
		if u >= 1.0:
			_mortar_blast(to)
			node.queue_free()
			ring.queue_free()
			shells.remove_at(i)
		i -= 1


## Revienta en círculo: bola de fuego grande, socavón en el suelo, onda y tierra por los aires.
## Mata de un golpe a los peluches pequeños que pille; a los grandes les quita bastante; al jefe, poco.
func _mortar_blast(p: Vector3) -> void:
	Fx.sparks(level_root, p + Vector3(0, 0.5, 0), Color("#FFB03B"), 55)
	fx.emit(p + Vector3(0, 0.8, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 16, 2.5, 7.5, 0.55, -1.5, 0.9, 2.8, 3.0)
	fx.emit(p + Vector3(0, 0.3, 0), Fx.K_CONFETTI, [Color("#6B4A2E"), Color("#8A6A44"), Color("#4A3420")], 16, 3.0, 8.0, 1.0, -14.0, 0.8, 0.9, 1.2)
	Fx.smoke(level_root, p, 12)
	sfx.play("boom", 1.0, visual_rng.randf_range(0.7, 0.85), 0.05)
	shake = max(shake, 0.45)
	fov_kick = max(fov_kick, 2.0)
	_vibrate(40)
	_spawn_wave(p + Vector3(0, 0.05, 0), MORTAR_R + 0.6, true, 0.7)
	var lk: Dictionary = _road_look()
	_road_decal("socavon", 2, Color(1, 1, 1).lerp(lk["tint"], 0.4), Vector2(3.0, 3.0), Vector3(p.x, 0.036, p.z), visual_rng.randf() * TAU, 0.12)
	var dmg: float = max(40.0 + level * 10.0, dps() * 0.3) * (1.0 + gun_bonus)
	for tg in _targets():
		if tg["dead"] or tg.has("reward"):
			continue
		var tp: Vector3 = tg["pos"]
		if Vector2(tp.x - p.x, tp.z - p.z).length() < MORTAR_R + float(tg["r"]) * 0.3:
			if tg.has("lunged") and not bool(tg.get("big", false)):
				_damage(tg, max(dmg, float(tg["hp"]) + 1.0))
			elif bool(tg.get("big", false)):
				_damage(tg, max(dmg * 2.5, float(tg["max"]) * 0.15))
			else:
				_damage(tg, dmg)


## Lanzacohetes: cada SALVO_EVERY s suelta una ráfaga de 6 cohetes en abanico, uno tras otro
func _heavy_rockets(delta: float, firing: bool) -> void:
	if rocket_mesh == null:
		rocket_mesh = MeshKit.rocket()
	heavy["cd"] = float(heavy["cd"]) - delta
	var n: int = int(heavy["salvo"])
	if n > 0:
		heavy["salvo_t"] = float(heavy["salvo_t"]) - delta
		if float(heavy["salvo_t"]) <= 0.0:
			heavy["salvo_t"] = 0.075
			heavy["salvo"] = n - 1
			var k: int = SALVO_N - n
			# de fuera hacia dentro, alternando lados: -15, +15, -9, +9, -3, +3 grados
			var side: float = -1.0 if k % 2 == 0 else 1.0
			var a: float = side * SALVO_FAN * (1.0 - float(k / 2) / 2.5)
			var muzzle: Vector3 = _heavy_muzzle() + Vector3(side * 0.2, 0.0, 0.0)
			var v := Vector3(sin(a) * 20.0, 1.6, -cos(a) * 20.0)
			var rdmg: float = max(16.0 + level * 4.5, dps() * 0.09) * (1.0 + gun_bonus)
			_fire_rocket(muzzle, v, rdmg, 1.5, 3.5)
			heavy["kick"] = 1.0
		return
	if not firing or float(heavy["cd"]) > 0.0 or float(heavy["ammo"]) < 1.0:
		return
	heavy["cd"] = SALVO_EVERY
	heavy["ammo"] = float(heavy["ammo"]) - 1.0
	heavy["salvo"] = SALVO_N
	heavy["salvo_t"] = 0.0


## vel / dmg / sc: el tanque los usa para sus obuses (apuntados y más fuertes)
func _fire_rocket(from: Vector3, vel: Vector3 = Vector3.ZERO, dmg: float = -1.0, sc: float = 1.8, big_k: float = 1.0, boss_frac: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = rocket_mesh
	level_root.add_child(node)
	node.global_position = from
	node.scale = Vector3.ONE * sc   # cohete grande: se tiene que ver que es otra arma
	# fogonazo delante y llamarada de gases por detrás del tubo
	fx.emit(from, Fx.K_SPARK, [Color(3.2, 1.8, 0.6), Color(3.0, 2.6, 1.2)], 5, 1.0, 3.0, 0.18, 0.0, 0.2, 0.9, 2.0)
	fx.emit(from + Vector3(0, 0, 1.1), Fx.K_PUFF, [Color("#F2EEE8"), Color("#C9C2B8")], 3, 0.8, 2.2, 0.6, -0.5, 0.3, 1.0, 2.5)
	# recto hacia delante, con un pequeño arco
	var v := Vector3(rng.randf_range(-0.4, 0.4), 2.2, -17.0) if vel == Vector3.ZERO else vel
	var life: float = RANGE / 17.0 + 0.2 if vel == Vector3.ZERO else RANGE / max(-v.z, 4.0) + 0.3
	rockets.append({"node": node, "pos": from, "vel": v, "life": life, "dmg": (8.0 + level * 3.0) * (1.0 + gun_bonus) if dmg < 0.0 else dmg, "big_k": big_k, "boss_frac": boss_frac, "sp": _sp_launch})
	sfx.play("rocket", -3.0, visual_rng.randf_range(0.85, 1.0), 0.08)


func _step_rockets(delta: float) -> void:
	var i: int = rockets.size() - 1
	while i >= 0:
		var rk: Dictionary = rockets[i]
		var v: Vector3 = rk["vel"]
		v.y -= 3.5 * delta
		rk["vel"] = v
		var p: Vector3 = rk["pos"] + v * delta
		rk["pos"] = p
		rk["life"] = float(rk["life"]) - delta
		var node: MeshInstance3D = rk["node"]
		node.global_position = p
		if v.length() > 0.1:
			node.look_at(p + v, Vector3.UP)
		# estela gruesa de humo y llama naranja (antes era fina y se confundía con las balas)
		fx.emit(p, Fx.K_PUFF, [Color("#EDEAE4"), Color("#D5D0C8")], 2, 0.1, 0.5, 0.7, 0.5, 0.3, 1.0, 2.0)
		fx.emit(p, Fx.K_SPARK, [Color(3.2, 1.6, 0.4), Color(3.0, 2.4, 0.8)], 2, 0.2, 1.2, 0.22, 0.0, 0.0, 0.9, 1.0)
		var close: bool = false
		for tg in _targets():
			var tp: Vector3 = tg["pos"]
			if not tg["dead"] and Vector2(p.x - tp.x, p.z - tp.z).length() < float(tg["r"]) + 0.3:
				close = true
				break
		if close or p.y < 0.1 or float(rk["life"]) <= 0.0:
			_sp_hit = bool(rk.get("sp", false))
			_explode(p, float(rk["dmg"]), float(rk.get("big_k", 1.0)), float(rk.get("boss_frac", 0.0)))
			_sp_hit = false
			node.queue_free()
			rockets.remove_at(i)
		i -= 1


## boss_frac > 0: al jefe le quita esa parte de su vida en vez del daño normal (helicóptero)
func _explode(p: Vector3, dmg: float, big_k: float = 1.0, boss_frac: float = 0.0) -> void:
	# explosión de bazuca: bola de fuego, chispas y humo, bastante más que un balazo
	Fx.sparks(level_root, p, Color("#FFB03B"), 46)
	Fx.confetti(level_root, p, Color("#FFE23B"), 24, 1.4)
	Fx.smoke(level_root, p, 9)
	fx.emit(p + Vector3(0, 0.4, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 8, 1.5, 3.5, 0.35, -1.0, 0.5, 1.6, 3.0)
	sfx.play("boom", -4.0, visual_rng.randf_range(0.9, 1.15), 0.05)
	shake = max(shake, 0.16)
	for tg in _targets():
		if tg["dead"]:
			continue
		var tp: Vector3 = tg["pos"]
		if Vector2(tp.x - p.x, tp.z - p.z).length() < 2.4 + float(tg["r"]):
			var hard: bool = tg.get("big", false) or is_same(tg, boss) or tg.has("giant")
			if boss_frac > 0.0 and is_same(tg, boss):
				_damage(tg, float(boss["max"]) * boss_frac)
			else:
				_damage(tg, dmg * (big_k if hard else 1.0))


func _boss_burst_damage(target: Dictionary, damage: float) -> float:
	var max_hp := float(target["max"])
	var share := float(target.get("guard_share", 1.0))
	var capacity := max_hp * minf(0.11 / share, 0.30)
	var elapsed := maxf(t - float(target.get("guard_at", t)), 0.0)
	var available := minf(capacity, float(target.get("guard_hp", capacity)) + elapsed * max_hp * float(BOSS_DAMAGE_PACE[_dl()]) / share)
	var applied := minf(damage, available)
	target["guard_at"] = t
	target["guard_hp"] = available - applied
	return applied


func _damage(tg: Dictionary, dmg: float, contact: Vector3 = Vector3.INF) -> void:
	if tg["dead"]:
		return
	if tg.has("melt") and not (tg.node as Node3D).visible:
		return
	# marcado por el láser del dron: +50 % (+25 % a lo grande)
	if float(tg.get("mark_t", -1.0)) > t:
		dmg *= 1.25 if (bool(tg.get("big", false)) or is_same(tg, boss) or tg.has("giant")) else 1.5
	if corps != "":
		dmg *= _corps_dmg(tg)
	# 6 dic (Pablo: «es más fácil vencer a los enemigos finales que llegar hasta ellos»): guardando
	# los especiales para el jefe, la pelea bajaba de 30-45 s a 7-8 s y no se perdía nunca. Contra el
	# jefe, lo que hacen los especiales que disparan según la fuerza del pelotón (tanque, súper soldado,
	# helicóptero, jeep, torreta, dron) cuenta solo en parte (sp_boss); en el camino, entero. El misil,
	# las bombas, la bola, los fuegos y el perro quitan una parte fija de su vida (mis_boss) y no cambian
	if _sp_hit and is_same(tg, boss):
		dmg *= float(DIFF[_dl()]["sp_boss"])
	# entrenamiento «puntería» del cuartel: más daño a jefes y gigantes
	if is_same(tg, boss) or tg.has("giant"):
		dmg *= 1.0 + train_k("punteria")
	if is_same(tg, boss):
		dmg = _boss_burst_damage(tg, dmg)
		# El blindaje de Inferno es resistencia, no invulnerabilidad: un jugador
		# excepcional puede seguir haciendo daño incluso sin el equipo recomendado.
		if difficulty == INFERNO and not _inferno_unlocked and _bosses_left() == 1:
			dmg *= INFERNO_ARMOR_K
			if not boss.get("shield_warned", false):
				boss["shield_warned"] = true
				hud.shout_text(tr("¡BLINDAJE ACTIVO!"), Hud.C_LOSS, 50)
	tg["hp"] = float(tg["hp"]) - dmg
	tg["squash"] = 1.0
	tg["flash"] = 1.0
	if is_same(tg, boss):
		if difficulty == PESADILLA and not _special_weapon_used and _bosses_left() == 1:
			boss["hp"] = maxf(float(boss["hp"]), float(boss["max"]) * 0.15)
		if boss.parts.has("character"):
			var rig: Dictionary = boss.parts
			var power := clampf(.54 + dmg*30.0/maxf(1.0,boss.max),.54,1.36)
			if power >= float(rig.get("impact",0.0)):
				rig.impact = power
				if contact.is_finite():
					var local: Vector3 = (boss.node as Node3D).transform.affine_inverse() * contact
					rig.impact_side = signf(local.x) if absf(local.x)>.02 else -float(rig.kick_side)
					rig.impact_high = local.y > .57
				else:
					rig.erase("impact_side")
					rig.erase("impact_high")
			BossMotion.wear(boss["parts"], float(boss["hp"]) / maxf(float(boss["max"]), 1.0))
		if float(boss["hp"]) <= 0.0:
			_kill_boss()
	elif tg.has("giant"):
		if float(tg["hp"]) <= 0.0:
			_giant_beaten(tg)
	elif tg.has("balloon"):
		# los impactos se ven en la tela del globo (las balas van bajas)
		if rng.randf() < 0.3:
			var bp: Vector3 = (tg["node"] as Node3D).position + Vector3(rng.randf_range(-1.2, 1.2), 2.9 * BALLOON_SC + rng.randf_range(-1.0, 1.0), 1.6)
			fx.emit(bp, Fx.K_SPARK, [Color(4.0, 3.2, 1.4), Color(3.5, 3.5, 4.0)], 3, 0.5, 3.0, 0.14, 0.0, 0.0, 2.0, 1.0)
		if float(tg["hp"]) <= 0.0:
			_pop_balloon(tg)
	elif tg.has("roller"):
		if float(tg["hp"]) <= 0.0:
			_burst_roller(tg)
	elif tg.has("cbomb"):
		if float(tg["hp"]) <= 0.0:
			_pop_cbomb(tg)
	elif tg.has("reward"):
		_barrel_label(tg)
		if float(tg["hp"]) <= 0.0:
			_break_barrel(tg)
	elif float(tg["hp"]) <= 0.0:
		_kill_zombie(tg, true)


func _scatter_parts(zb: Dictionary, power: float) -> void:
	var p: Dictionary = zb["parts"]
	if p.has("sprite"):
		_sprite_death(zb)
		return
	var pieces: Array = [p["neck"]]
	if debris.size() < 70:
		pieces.append_array(p["arms"])
		pieces.append_array(p["legs"])
		pieces.append(p["torso"])
	for pc in pieces:
		var n3: Node3D = pc
		if not is_instance_valid(n3):
			continue
		n3.reparent(level_root, true)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.8, 1.6), rng.randf_range(-0.6, 0.6)).normalized()
		debris.append({"node": n3, "vel": dir * visual_rng.randf_range(4.0, 8.0) * power, "spin": Vector3(visual_rng.randf_range(-12, 12), visual_rng.randf_range(-12, 12), visual_rng.randf_range(-12, 12)), "life": 1.3, "scale": n3.scale})


func _step_debris(delta: float) -> void:
	var i: int = debris.size() - 1
	while i >= 0:
		var d: Dictionary = debris[i]
		var n3: Node3D = d["node"]
		var l: float = float(d["life"]) - delta
		d["life"] = l
		if l <= 0.0 or not is_instance_valid(n3):
			if is_instance_valid(n3):
				n3.queue_free()
			debris.remove_at(i)
		else:
			var v: Vector3 = d["vel"]
			v.y -= 15.0 * delta
			var gp: Vector3 = n3.global_position + v * delta
			if gp.y < 0.15:
				gp.y = 0.15
				v = Vector3(v.x * 0.5, absf(v.y) * 0.35, v.z * 0.5)
			d["vel"] = v
			n3.global_position = gp
			var sp: Vector3 = d["spin"]
			n3.rotation += sp * delta
			var s0: Vector3 = d["scale"]
			n3.scale = s0 * clamp(l / 0.35, 0.0, 1.0)
		i -= 1


## Hojas de animación renderizadas a partir de los personajes 3D.
const SPRITE_SETS := {
	"reno3d": {"dir": "res://assets/toon/reno_%s", "anims": ["walk"], "height": 1.65},
	"jengibre3d": {"dir": "res://assets/toon/jengibre_%s", "anims": ["walk"], "height": 1.55},
	"hojalata3d": {"dir": "res://assets/toon/hojalata_%s", "anims": ["walk"], "height": 1.7},
	"resorte3d": {"dir": "res://assets/toon/resorte_%s", "anims": ["walk"], "height": 1.95},
	"marioneta3d": {"dir": "res://assets/toon/marioneta_%s", "anims": ["walk"], "height": 1.85},
	"radiocontrol3d": {"dir": "res://assets/toon/radiocontrol_%s", "anims": ["walk"], "height": 1.1},
	"platillos3d": {"dir": "res://assets/toon/platillos_%s", "anims": ["walk"], "height": 1.7},
	"caballito3d": {"dir": "res://assets/toon/caballito_%s", "anims": ["walk"], "height": 1.55},
	"unicornio3d": {"dir": "res://assets/toon/unicornio_%s", "anims": ["walk"], "height": 1.7},
	"dino_felpa3d": {"dir": "res://assets/toon/dino_felpa_%s", "anims": ["walk"], "height": 1.65},
	# osito de dibujos animados en 3D horneado desde la cámara del juego (tools/toon/bake3d.gd);
	# el fotograma deja margen alrededor del oso, por eso mide más
	"oso3d": {"dir": "res://assets/toon/oso_%s", "anims": ["walk", "attack", "die"], "height": 1.75},
	"muneca3d": {"dir": "res://assets/toon/muneca_%s", "anims": ["walk", "die"], "height": 1.6},
	"conejo3d": {"dir": "res://assets/toon/conejo_%s", "anims": ["walk", "die"], "height": 1.45},
	# cascanueces zombi (ronda 11): algo más alto que la muñeca por el morrión
	"cascanueces3d": {"dir": "res://assets/toon/cascanueces_%s", "anims": ["walk", "die"], "height": 1.75},
	# soldadito: una hoja con cuatro filas (corre / dispara quieto, con fusil y con bazuca)
	"soldado3d": {"dir": "res://assets/toon/soldado_%s", "anims": ["run"], "height": 1.0},
	# soldados de rango (se ganan disparando a insignias): sargento y capitán
	"sargento3d": {"dir": "res://assets/toon/sargento_%s", "anims": ["run"], "height": 1.0},
	"capitan3d": {"dir": "res://assets/toon/capitan_%s", "anims": ["run"], "height": 1.0},
	# 7 dic (Pablo: «enemigos nuevos»): peluches de las hordas sacados de los modelos de IA
	"oso_pardo3d": {"dir": "res://assets/toon/oso_pardo_%s", "anims": ["walk", "die"], "height": 1.7},
	"conejo_gris3d": {"dir": "res://assets/toon/conejo_gris_%s", "anims": ["walk", "die"], "height": 1.6},
}
## Peluches de IA que salen en las hordas por turnos, además de los de siempre (7 dic)
const DIORAMA_HORDES := {
	"navidad": [
		"muneco_nieve",
		"reno",
		"duende"
	],
	"mercado": [
		"cascanueces",
		"duende",
		"jengibre"
	],
	"aldea": [
		"reno",
		"jengibre",
		"muneco_nieve"
	],
	"estacion": [
		"radiocontrol",
		"hojalata"
	],
	"japones": [
		"marioneta",
		"unicornio"
	],
	"relojero": [
		"hojalata",
		"platillos"
	],
	"museo": [
		"dino_felpa",
		"caballito"
	],
	"egipto": [
		"momiita",
		"marioneta"
	],
	"arcade": [
		"radiocontrol",
		"resorte"
	],
	"flotante": [
		"caballito",
		"hojalata"
	],
	"bosque_luz": [
		"unicornio",
		"dino_felpa"
	],
	"dulces": [
		"jengibre",
		"resorte"
	]
}
const TOY_NAMES := {
	"reno": "RENO DE PELUCHE",
	"jengibre": "MUÑECO DE JENGIBRE",
	"hojalata": "ROBOT DE HOJALATA",
	"resorte": "PAYASO DE RESORTE",
	"marioneta": "MARIONETA",
	"radiocontrol": "COCHE TELEDIRIGIDO",
	"platillos": "MONO DE LOS PLATILLOS",
	"caballito": "CABALLITO DE MADERA",
	"unicornio": "UNICORNIO DE PELUCHE",
	"dino_felpa": "DINOSAURIO DE PELUCHE"
}
const IA_HORDE := ["oso_pardo", "conejo_gris"]


## Definición de un conjunto de sprites: los de SPRITE_SETS y los de los enemigos propios de
## cada rincón ("<tipo>3d", hojas en assets/toon/<tipo>_walk y _die)
func _set_def(set_name: String) -> Dictionary:
	if SPRITE_SETS.has(set_name):
		return SPRITE_SETS[set_name]
	var k: String = set_name.trim_suffix("3d")
	return {"dir": "res://assets/toon/" + k + "_%s", "anims": ["walk", "die"], "height": float(Locales.def(k).get("height", 1.6))}


func _load_sprite_sets() -> void:
	var names: Array = SPRITE_SETS.keys()
	for k in Locales.all():
		names.append(String(k) + "3d")
	for set_name in names:
		var def: Dictionary = _set_def(set_name)
		var anims: Dictionary = {}
		for anim in def["anims"]:
			var base: String = String(def["dir"]) % anim
			if not ResourceLoader.exists(base + ".png") or not FileAccess.file_exists(base + ".json"):
				continue
			var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
			if typeof(meta) != TYPE_DICTIONARY:
				continue
			var m: Dictionary = meta
			# 7 dic (arranque rápido): la hoja no se carga aquí; la carga _anim_tex() la primera vez que hace falta,
			# y mientras tanto se van cargando todas en otros hilos (_preload_sheets). Cargarlas aquí eran 80 hojas
			# (216 megapíxeles) en el arranque: segundos de pantalla en blanco en el móvil.
			m["tex"] = null
			m["path"] = base + ".png"
			anims[anim] = m
		if not anims.is_empty():
			sprite_sets[set_name] = anims
	# En Android se calienta solo el reparto de la misión, no todos los atlas a la vez.
	if not OS.has_feature("mobile"):
		_preload_sheets.call_deferred()


## Pide en segundo plano (otros hilos) todas las hojas que aún no están cargadas, para que al salir un personaje
## nuevo en la partida no haya tirón.
func _release_unused_atlases(next_theme: String) -> void:
	var keep := Locales.for_theme(next_theme)
	keep.append_array(DIORAMA_HORDES.get(next_theme, []))
	for set_name in sprite_sets:
		var kind := String(set_name).trim_suffix("3d")
		if keep.has(kind) or (not Locales.has(kind) and not TOY_NAMES.has(kind)):
			continue
		for meta in (sprite_sets[set_name] as Dictionary).values():
			if meta.get("tex") != null:
				_sheet_cache.erase(meta["path"])
				meta["tex"] = null


var _pending_sheets: Dictionary = {}

func _exit_tree() -> void:
	for path in _pending_sheets:
		ResourceLoader.load_threaded_get(path)
	_pending_sheets.clear()

func _preload_sheets() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for set_name in sprite_sets:
		# Las hojas temáticas se cargan al aparecer en su misión.
		var kind := String(set_name).trim_suffix("3d")
		if Locales.has(kind) or TOY_NAMES.has(kind):
			continue
		for anim in sprite_sets[set_name]:
			var m: Dictionary = sprite_sets[set_name][anim]
			if m.get("tex") == null and m.has("path") and not _sheet_cache.has(m["path"]):
				if not _pending_sheets.has(m["path"]) and ResourceLoader.load_threaded_request(m["path"], "", true) == OK:
					_pending_sheets[m["path"]] = true


## Textura de una animación de sprite_sets; si aún no está, la carga (o recoge la que se cargó en otro hilo).
func _anim_tex(m: Dictionary) -> Texture2D:
	if m.get("tex") == null and m.has("path"):
		m["tex"] = _sheet_tex(m["path"])
	return m.get("tex")


## Hoja del cuerpo de élite que se lleva (y se sueltan las de los demás)
func _load_elite_set(key: String) -> void:
	for k in sprite_sets.keys():
		if String(k).begins_with("elite_") and k != "elite_" + key:
			sprite_sets.erase(k)
	for path in _sheet_cache.keys():
		if String(path).contains("/elite_") and not String(path).contains("/elite_%s_" % key):
			_sheet_cache.erase(path)
	var base: String = "res://assets/toon/elite_%s_run" % key
	if not ResourceLoader.exists(base + ".png") or not FileAccess.file_exists(base + ".json"):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if typeof(meta) != TYPE_DICTIONARY:
		return
	var m: Dictionary = meta
	m["tex"] = _sheet_tex(base + ".png")
	sprite_sets["elite_" + key] = {"run": m}


## Gurkhas: los mordiscos de las hordas se llevan un 25 % menos
func _bite_k() -> float:
	return 0.75 if corps == "gurkhas" else 1.0


func _corps_def(key: String) -> Dictionary:
	for c in CORPS:
		if String(c["key"]) == key:
			return c
	return {}


## Ventajas de los cuerpos: multiplicador del daño de cada impacto (no toca dps(), que sirve para
## calcular la vida de hordas y jefes: si lo tocara, la ventaja se anularía)
func _corps_dmg(tg: Dictionary) -> float:
	match corps:
		"sas":
			return 1.1
		"lanceros":
			return 1.2 if theme == "selva" or theme == "jardin" else 1.0
		"avispas":
			return 1.2 if tg.get("big", false) or tg.get("brute", false) or is_same(tg, boss) or tg.has("giant") else 1.0
	return 1.0


## Hojas de los juguetes horneados en 3D con mipmaps (ronda 11, más resolución): los fotogramas
## son 1,5 veces más grandes para que de cerca se vean nítidos, y de lejos, sin mipmaps, se
## dibujaban a un tercio de su tamaño con los bordes dentados y parpadeando.
static var _sheet_cache: Dictionary = {}


func _sheet_tex(path: String) -> Texture2D:
	if _sheet_cache.has(path):
		return _sheet_cache[path]
	var tex: Texture2D
	if _pending_sheets.erase(path):
		tex = ResourceLoader.load_threaded_get(path)
	else:
		tex = load(path)
	if tex == null or not path.begins_with("res://assets/toon/"):
		return tex
	# arranque más rápido (7 dic): las hojas de assets/toon/ se importan ya con mipmaps (mipmaps/generate=true en
	# sus .import, lo comprueba tests/test_arranque.gd), así que no se copian ni se les generan aquí
	_sheet_cache[path] = tex
	return tex


func _has_set(set_name: String, anim: String = "walk") -> bool:
	return sprite_sets.has(set_name) and sprite_sets[set_name].has(anim)


const FLOATING_ENEMIES := ["algodon", "astronauta", "fantasma", "murcielago"]
const HOPPING_ENEMIES := ["resorte", "conejo", "conejo_gris", "unicornio", "loro"]


func _apply_anim(sp: Sprite3D, set_name: String, anim: String) -> void:
	var m: Dictionary = sprite_sets[set_name][anim]
	sp.texture = _anim_tex(m)
	sp.hframes = int(m["cols"])
	sp.vframes = int(m["rows"])
	# altura fija por personaje (el nodo lleva además su escala); los pies en el suelo
	sp.pixel_size = float(_set_def(set_name)["height"]) / float(m["h"])
	var airborne := set_name.trim_suffix("3d") in FLOATING_ENEMIES
	sp.offset = Vector2(0, float(m["h"]) * 0.5 - (0.0 if airborne else float(m.get("bottom_margin", 0))))


func _sprite_for(set_name: String, anim: String) -> Sprite3D:
	var sp := Sprite3D.new()
	# billboard completo: los vídeos están grabados desde arriba, como nuestra cámara;
	# con FIXED_Y la cámara alta los aplastaba
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# con mipmaps, de lejos el borde negro se mezcla con el fondo transparente: con el corte en
	# 0,5 el contorno se comía y los juguetes se veían lavados
	sp.alpha_scissor_threshold = 0.3
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_apply_anim(sp, set_name, anim)
	return sp


func _build_bear_sprite(set_name: String) -> Dictionary:
	var root := Node3D.new()
	var sp := _sprite_for(set_name, "walk")
	root.add_child(sp)
	if zshadow_mesh == null:
		zshadow_mesh = MeshKit.cylinder(0.32, 0.01, 16)
		zshadow_mat = StandardMaterial3D.new()
		zshadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		zshadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		zshadow_mat.albedo_color = Color(0, 0, 0, 0.35)
	var shm := _mesh_inst(zshadow_mesh, zshadow_mat, Vector3(0, 0.02, 0), root, false)
	sp.visibility_range_end = 90.0
	shm.visibility_range_end = 60.0
	var kind := set_name.trim_suffix("3d")
	return {"root": root, "sprite": sp, "set": set_name, "anim": "walk", "frame_t": randf() * 10.0, "shadow": shm,
		"plant": kind not in FLOATING_ENEMIES and kind not in HOPPING_ENEMIES,
		"stomps": kind not in FLOATING_ENEMIES and kind not in ["radiocontrol", "esquiador", "camarera"]}


func _animate_bear_sprite(zb: Dictionary, delta: float, move: float) -> void:
	var p: Dictionary = zb["parts"]
	var sp: Sprite3D = p["sprite"]
	var set_name: String = p["set"]
	var want: String = "attack" if ((float(zb["lunge"]) > 0.0 or float(zb.get("eat", 0.0)) > 0.0) and _has_set(set_name, "attack")) else "walk"
	if want != String(p["anim"]):
		_apply_anim(sp, set_name, want)
		p["anim"] = want
		p["frame_t"] = 0.0
	var m: Dictionary = sprite_sets[set_name][want]
	var nf: int = int(m["frames"])
	var advance := float(zb["gait_cycles"]) * nf if want == "walk" else delta * float(m["fps"])
	var ft := float(p["frame_t"]) + advance
	# pisadas de los grandes: dos por ciclo de la animación, con polvo, temblor y golpe
	if zb["big"] and want == "walk" and zb.get("active", false) and p["stomps"]:
		var half: int = max(nf / 2, 1)
		if int(ft) / half != int(float(p["frame_t"])) / half:
			_stomp(zb, int(ft) / half % 2)
	p["frame_t"] = ft
	sp.frame = int(ft) % nf
	# Los bípedos mantienen la planta visible en la lona aunque cambie el encuadre
	# del fotograma. Conejos, resortes y voladores conservan su altura de salto.
	if m.has("contacts") and p["plant"]:
		sp.offset.y = float(m["h"]) * 0.5 - float(m["contacts"][sp.frame])
	var sq: float = float(zb["squash"]) * (.16 if zb.has("tstate") else 1.0)
	sp.scale = Vector3(1.0 + sq * 0.15, 1.0 - sq * 0.15, 1.0)
	var fl: float = max(float(zb["flash"]) - delta * 8.0, 0.0)
	zb["flash"] = fl
	var k: float = 1.0 + fl * (0.5 if zb["big"] else 1.2)
	var wt: float = clamp(float(zb.get("wet", 0.0)), 0.0, 1.0)   # empapado: azulado
	sp.modulate = Color(k * (1.0 - 0.42 * wt), k * (1.0 - 0.2 * wt), k * (1.0 + 0.3 * wt))
	zb["squash"] = max(sq - delta * 6.0, 0.0)


func _stomp(zb: Dictionary, foot: int) -> void:
	var node: Node3D = zb["node"]
	var sc: float = node.scale.x
	var fp: Vector3 = node.global_position
	zb["squash"] = 0.35
	var side := -1.0 if foot == 0 else 1.0
	var contact := node.to_global(Vector3(side * 0.25, 0.02, 0.15))
	fx.emit(contact, Fx.K_PUFF, [Color("#D9C2A0"), Color("#BFA886")], 4, 0.6, 2.2, 0.7, -0.5, 0.5, 0.35 * sc, 2.5)
	var d: float = Vector2(fp.x - squad_x, fp.z - squad_z).length()
	if d < 30.0:
		shake = max(shake, 0.25 * (1.0 - d / 30.0) * (sc / 4.0))
		sfx.play("thud", -2.0 - d * 0.3, visual_rng.randf_range(0.55, 0.7), 0.12)
		if d < 14.0:
			_vibrate(15)


func _sprite_death(zb: Dictionary) -> void:
	var node: Node3D = zb["node"]
	var p: Dictionary = zb["parts"]
	var set_name: String = p["set"]
	if _has_set(set_name, "die"):
		var sp := _sprite_for(set_name, "die")
		sp.offset = (p["sprite"] as Sprite3D).offset
		level_root.add_child(sp)
		sp.global_position = node.global_position
		sp.scale = node.scale
		var m: Dictionary = sprite_sets[set_name]["die"]
		var frames: int = int(m["frames"])
		var dur: float = float(frames) / max(float(m["fps"]), 1.0)
		var tw := sp.create_tween()
		tw.tween_method(func(v: float) -> void: sp.frame = clampi(int(v), 0, frames - 1), 0.0, float(frames - 1), dur * 0.7)
		# arde: se ennegrece mientras dura el fuego y se hunde en cenizas
		tw.tween_property(sp, "modulate", Color(0.22, 0.17, 0.14), 1.2)
		tw.tween_property(sp, "scale", sp.scale * Vector3(1.15, 0.03, 1.0), 0.45)
		tw.tween_callback(sp.queue_free)
		return
	# sin vídeo de muerte: el último fotograma revienta aplastándose contra el suelo
	var cur: Sprite3D = p["sprite"]
	var sp2 := _sprite_for(set_name, String(p["anim"]))
	sp2.frame = cur.frame
	level_root.add_child(sp2)
	sp2.global_position = node.global_position
	sp2.scale = node.scale
	sp2.modulate = Color(2.0, 2.0, 2.0)
	var tw2 := sp2.create_tween()
	tw2.tween_property(sp2, "scale", node.scale * Vector3(1.3, 0.55, 1.0), 0.1)
	# arde un par de segundos: se carboniza y se consume
	tw2.tween_property(sp2, "modulate", Color(0.22, 0.17, 0.14), 0.9)
	tw2.tween_property(sp2, "scale", node.scale * Vector3(1.2, 0.35, 1.0), 0.9)
	tw2.tween_property(sp2, "scale", node.scale * Vector3(1.1, 0.02, 1.0), 0.4)
	tw2.tween_callback(sp2.queue_free)


# ------------------------------------------------------------ bot (pruebas)

## Lo que vale cada lado de una puerta para el bot: un arma que llegue a abrir vale como
## un buen puñado de soldados (más fuego durante un rato); si no le da tiempo, nada.
func _bot_value(op: Dictionary, dz: float) -> int:
	if op["op"] != "w":
		return apply_op(count, op)
	var can: bool = op["open"] or float(op["hp"]) <= dps() * max(dz - 3.0, 0.0) / RUN_SPEED * 0.75
	return int(count * 1.5) + 6 if can else count


## Especiales del bot (solo pruebas de equilibrio, 4 dic): como haría un jugador, los gasta contra
## lo grande. Contra el jefe, todos los que tenga, uno de cada tipo a la vez; en el camino, el
## misil contra el oso grande y el tanque o el súper soldado cuando una horda para al pelotón.
func _bot_road_stock(key: String) -> int:
	var stock := int(specials.get(key, 0))
	# Una reserva real, no inventario extra: si peligra el pelotón, gastarla.
	if bot_reserve_boss and key in ["misil", "tanque", "super", "medico"] and count > maxi(10, int(peak_count * 0.25)):
		stock = maxi(0, stock - 1)
	return stock


func _bot_road_special(key: String) -> void:
	if _bot_road_stock(key) > 0:
		use_special(key)


func _bot_specials() -> void:
	var boss_on: bool = not boss.is_empty() and not boss["dead"] and boss["active"]
	if boss_on:
		for k in SPECIALS:
			if bot_reserve_boss:
				if k == "medico" and count >= int(peak_count * 0.75):
					continue
				if k in ["misil", "bolos", "bombardero", "fuegos"]:
					if t < _bot_next_burst or int(specials.get(k, 0)) <= 0 or not _special_on(k).is_empty():
						continue
					# Alternar los ataques explosivos para no desperdiciarlos en la misma ráfaga.
					_bot_next_burst = t + 2.2
			use_special(k)
		return
	if bot_specials_boss:
		return
	var big_near: bool = false
	var horde_near: bool = false
	for zb in zombies:
		if zb["dead"] or not zb["active"]:
			continue
		var ahead: float = squad_z - float((zb["pos"] as Vector3).z)
		if ahead < 0.0 or ahead > 22.0:
			continue
		if zb["big"]:
			big_near = true
		elif ahead < 9.0:
			horde_near = true
	if big_near:
		_bot_road_special("misil")
	if horde_near and horde_contact:
		_bot_road_special("tanque" if _bot_road_stock("tanque") > _bot_road_stock("super") else "super")
		for k in ["bolos", "fuegos", "bombardero"]:
			if int(specials.get(k, 0)) > 0:
				use_special(k)
				break
		# los que acompañan: uno cada vez que una horda para al pelotón
		for k in ["jeep", "heli", "perro", "dron", "ingeniero"]:
			if int(specials.get(k, 0)) > 0 and _special_on(k).is_empty():
				use_special(k)
				break
	if count < int(peak_count * 0.6):
		_bot_road_special("medico")


func _bot() -> void:
	if bot_specials:
		_bot_specials()
	var cands: Array = [-3.0, -1.5, 0.0, 1.5, 3.0]
	var scores: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var r: float = squad_radius()
	for g in gates:
		if g["used"]:
			continue
		var dz: float = squad_z - float(g["z"])
		if dz < 32.0:
			var a: int = _bot_value(g["left"], dz)
			var b: int = _bot_value(g["right"], dz)
			var left: bool = a >= b
			var key: String = str(g["z"])
			if not _bot_choice.has(key):
				_bot_choice[key] = left if _bot_roll(key) >= bot_error else not left
			left = _bot_choice[key]
			for k in cands.size():
				if (float(cands[k]) < 0.0) == left and absf(float(cands[k])) > 0.1:
					scores[k] += 100.0
		break
	for h in hazards:
		var dz2: float = squad_z - float(h["z"])
		if dz2 < 0.0 or dz2 > 16.0 or _bot_ignores("h" + str(h["z"])):
			continue
		var hx: float = _hazard_x(h, t + dz2 / RUN_SPEED)
		for k in cands.size():
			if absf(float(cands[k]) - hx) < float(h["r"]) + r * 0.7 + 0.3:
				scores[k] -= 50.0
	for pb in pballs:
		if pb["done"] or _bot_ignores("p" + str(pb["id"])):
			continue
		var dzp: float = squad_z - float(pb["pos"].z)
		if dzp < 0.0 or dzp > 24.0:
			continue
		for k in cands.size():
			var near: float = float(pb["r"]) + r * 0.5 + 0.3
			if absf(float(cands[k]) - float(pb["x"])) < near:
				scores[k] -= 80.0
	# grito de la muñeca: el centro del pelotón lejos del eje de la cuña roja (ronda 16)
	for cn in cones:
		if cn["hit"] or _bot_ignores("c" + str(cn["id"])):
			continue
		var cf: Vector3 = cn["from"]
		var cyaw: float = float(cn["yaw"])
		for k in cands.size():
			var px: float = float(cands[k]) - cf.x
			var pz: float = squad_z - cf.z
			var off: float = absf(px * cos(cyaw) - pz * sin(cyaw))
			if off < SCREAM_SAFE + 0.2:
				scores[k] -= 80.0 * (1.0 - off / (SCREAM_SAFE + 0.2)) + 20.0
	# ojo de botón del oso (ronda 16): el centro del pelotón fuera de donde marca el círculo
	for ey in eyes:
		if _bot_ignores("e" + str(ey["id"])):
			continue
		var ex: float = float((ey["to"] as Vector3).x)
		for k in cands.size():
			var eo: float = absf(float(cands[k]) - ex)
			if eo < EYE_SAFE + 0.2:
				scores[k] -= 80.0 * (1.0 - eo / (EYE_SAFE + 0.2)) + 20.0
	if titan != null:
		titan.bot_scores(cands, scores, r)
	# gigante de un lado a punto de golpear: a la otra mitad de la pista
	for gg in giants:
		if int(gg["state"]) != 1 or _bot_ignores("g" + str(gg["z"])):
			continue
		for k in cands.size():
			var c: float = float(cands[k]) * float(gg["side"])
			if c > 0.1:
				scores[k] -= 90.0
			elif c > -0.1:
				scores[k] -= 35.0
	# zarpazo cargando (ronda 15): a la otra mitad respecto al oso; láser: fuera de su carril
	var swipers: Array = []
	if not boss.is_empty() and not boss["dead"] and float(boss.get("sw_t", -1.0)) >= 0.0 and not bool(boss.get("sw_hit", true)):
		swipers.append(boss)
	for zb2 in zombies:
		if zb2["big"] and not zb2["dead"] and float(zb2.get("sw_t", -1.0)) >= 0.0 and not bool(zb2.get("sw_hit", true)):
			swipers.append(zb2)
	for sw in swipers:
		if _bot_ignores("w" + str(sw.get("sw_id", 0))):
			continue
		for k in cands.size():
			var cw: float = (float(cands[k]) - float(sw["sw_x"])) * float(sw["sw_side"])
			if cw > -0.3 - r * 0.8:
				scores[k] -= 90.0
	if not _lz.is_empty() and not boss.is_empty() and float(boss.get("lz_t", -1.0)) >= 0.0 and not bool(boss.get("lz_hit", true)) \
			and not _bot_ignores("l" + str(boss.get("lz_id", 0))):
		for k in cands.size():
			if absf(float(cands[k]) - float(boss["lz_x"])) < LASER_HALF + r * 0.8:
				scores[k] -= 90.0
	# jefes nuevos: fuera del carril de la embestida, fuera de la diana de la caja sorpresa y
	# debajo de los globos bomba para reventarlos
	if not boss.is_empty() and float(boss.get("ch_t", -1.0)) >= 0.0 and not bool(boss.get("ch_hit", true)) \
			and not _bot_ignores("c" + str(boss.get("ch_id", 0))):
		for k in cands.size():
			if absf(float(cands[k]) - float(boss["ch_x"])) < CHARGE_HALF + r * 0.8:
				scores[k] -= 90.0
	if boss.has("melt") and not boss.melt.hit and not _bot_ignores("snow" + str(boss.melt.id)):
		for k in cands.size():
			var distance := absf(float(cands[k]) - float(boss.melt.center.x))
			var clearance := float(boss.melt.radius) + r * 0.6
			scores[k] -= 90.0 * maxf(0.0, 1.0 - distance / clearance)
	for jk in jacks:
		if jk["node"] != null or _bot_ignores("j" + str(jk["id"])):
			continue
		for k in cands.size():
			var jo: float = absf(float(cands[k]) - float((jk["c"] as Vector3).x))
			if jo < JACK_RAD + r * 0.6:
				scores[k] -= 80.0 * (1.0 - jo / (JACK_RAD + r * 0.6)) + 20.0
	for cb in cbombs:
		if cb["dead"] or _bot_ignores("q" + str(cb["id"])):
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(cb["pos"].x)) < 1.4:
				scores[k] += 25.0
	# ataques del cielo: fuera de los círculos rojos y debajo del globo para reventarlo
	for dr in sky_drops:
		var dzs: float = squad_z - float(dr["z"])
		if dzs < -2.5 or dzs > 18.0 or _bot_ignores("s" + str(dr["z"]) + str(dr["x"])):
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(dr["x"])) < float(dr["rad"]) + r * 0.6:
				scores[k] -= 70.0
	for ro in rollers:
		if ro["dead"] or ro["hit"] or _bot_ignores("r" + str(ro["x0"])):
			continue
		var dzr: float = squad_z - float(ro["pos"].z)
		if dzr < -1.0 or dzr > 22.0:
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(ro["pos"].x)) < 1.0 + r * 0.6:
				scores[k] -= 70.0
	for bl in balloons:
		if int(bl["state"]) != 0 or _bot_ignores("b" + str(bl["x"])):
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(bl["pos"].x)) < 1.6:
				scores[k] += 30.0
	for tl in tiles:
		var dz3: float = squad_z - float(tl["z"])
		if dz3 < -3.0 or dz3 > 18.0 or _bot_ignores("t" + str(tl["z"])):
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(tl["x"])) < float(tl["half_x"]) + r * 0.3:
				scores[k] -= 40.0
	for bb in barrels:
		if bb["dead"]:
			continue
		var dz4: float = squad_z - float(bb["pos"].z)
		if dz4 < 0.0 or dz4 > 7.0:
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(bb["pos"].x)) < float(bb["r"]) + r * 0.75 + 0.3:
				scores[k] -= 120.0
	# apuntar: como los disparos van rectos, ponerse delante de barriles, osos y jefe
	for bb in barrels:
		if bb["dead"]:
			continue
		var dz6: float = squad_z - float(bb["pos"].z)
		if dz6 < 7.0 or dz6 > RANGE or _bot_ignores("a" + str(bb["pos"].z)):
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(bb["pos"].x)) < float(bb["r"]) + 0.6:
				scores[k] += 25.0
	for zb in zombies:
		if zb["dead"]:
			continue
		var dz7: float = squad_z - float(zb["pos"].z)
		if dz7 < -1.0 or dz7 > RANGE:
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(zb["pos"].x)) < float(zb["r"]) + r * 0.6 + 0.3:
				scores[k] += 6.0 if zb["big"] else 3.0
	if not boss.is_empty() and not boss["dead"] and squad_z - float(boss["pos"].z) < RANGE:
		for k in cands.size():
			if absf(float(cands[k]) - float(boss["pos"].x)) < float(boss["r"]) + 0.5:
				scores[k] += 30.0
	for c in crates:
		if c["taken"]:
			continue
		var dz5: float = squad_z - float(c["pos"].z)
		if dz5 < 0.0 or dz5 > 20.0:
			continue
		for k in cands.size():
			if absf(float(cands[k]) - float(c["pos"].x)) < 1.0:
				scores[k] += 20.0
	var best: int = 0
	for k in cands.size():
		var sk: float = float(scores[k]) - absf(float(cands[k]) - target_x) * 0.5
		var sb: float = float(scores[best]) - absf(float(cands[best]) - target_x) * 0.5
		if sk > sb:
			best = k
	target_x = cands[best]




# ------------------------------------------------------------ zarpazo lateral y láser (ronda 15)
# Pablo (4 dic): «el ataque de los jefes es un poco simple y el del oso intermedio también; se
# limita a mover los bracitos arriba y abajo. Podríamos incluir un movimiento de zarpazo lateral
# con ambas garras» y «al conejo le podemos meter un ataque extra que es el de rayos láser por los
# ojos». El aviso del zarpazo es el propio oso cargando las dos garras hacia un lado (sin zona
# roja: la quitó de los gigantes); el del láser, los ojos que se encienden y una mira roja en el
# suelo. Los dos se esquivan llevando el pelotón a otro sitio.

const SWIPE_WIND := [0.95, 0.85, 0.75, 0.68, 0.62]   # carga por dificultad (s)
const SWIPE_HIT := 0.16
const SWIPE_REC := 0.5
const SWIPE_K := 0.09                   # parte del pelotón que se lleva de lleno (× eat)
# 5 dic (Pablo: «¿qué pasó con los zarpazos del oso?»): solo los daba al tocar el pelotón, y con
# pelotones grandes el oso moría antes de llegar. Ahora empieza a cargar a unos metros y en el
# golpe se lanza hacia delante (solo el cuerpo: el golpe sigue barriendo media pista) y vuelve.
const SWIPE_RANGE := 6.0
const LASER_CHARGE := [1.05, 0.95, 0.85, 0.78, 0.72]
const LASER_FIRE := 0.8
const LASER_HALF := 0.8                 # medio ancho de la franja que quema
const LASER_K := 0.16
const EYE_POS := [Vector3(-0.09, 0.24, 0.215), Vector3(0.09, 0.24, 0.215)]
var _lz: Dictionary = {}
var _atk_n: int = 0   # número de zarpazo o láser (para los fallos del bot)
var _lz_mat: StandardMaterial3D
var _lz_core: StandardMaterial3D


## Avanza el zarpazo de un oso grande o de un jefe; si no hay ninguno en marcha y está pegado
## al pelotón, cuenta hasta el siguiente. Devuelve true mientras dura.
func _step_swipe(a: Dictionary, delta: float, gap: float) -> bool:
	var st: float = float(a.get("sw_t", -1.0))
	var boss_k: float = (1.0 + boss_rage) if is_same(a, boss) else 1.0
	if st < 0.0:
		if gap > SWIPE_RANGE:
			return false
		a["sw_cd"] = float(a.get("sw_cd", 1.6)) - delta * boss_k
		if float(a["sw_cd"]) > 0.0:
			return false
		_swipe_start(a)
		a["sw_gap"] = clampf(gap, 0.0, SWIPE_RANGE)
		return true
	st += delta
	a["sw_t"] = st
	var wind: float = float(a["sw_wind"])
	if not bool(a["sw_hit"]) and st >= wind + SWIPE_HIT * 0.6:
		a["sw_hit"] = true
		a["lunge"] = 0.35
		a["squash"] = 0.6
		_swipe_hit(a)
	if st >= wind + SWIPE_HIT + SWIPE_REC:
		a["sw_t"] = -1.0
		a["sw_cd"] = rng.randf_range(3.0, 4.2)
	return true


## Cuánto se adelanta el cuerpo durante el zarpazo: se agacha un poco al cargar, se lanza en el
## golpe hasta casi tocar el pelotón y vuelve a su sitio al recuperarse
func _swipe_dz(a: Dictionary) -> float:
	var st: float = float(a.get("sw_t", -1.0))
	var gap: float = float(a.get("sw_gap", 0.0))
	if st < 0.0 or gap <= 0.0:
		return 0.0
	var wind: float = float(a["sw_wind"])
	if st < wind:
		return -0.35 * clampf(st / wind, 0.0, 1.0)
	if st < wind + SWIPE_HIT:
		var k: float = (st - wind) / SWIPE_HIT
		return lerpf(-0.35, gap * 0.9, 1.0 - (1.0 - k) * (1.0 - k))
	var k3: float = clampf((st - wind - SWIPE_HIT) / SWIPE_REC, 0.0, 1.0)
	return gap * 0.9 * (1.0 - k3 * k3 * (3.0 - 2.0 * k3))


func _swipe_start(a: Dictionary) -> void:
	var p: Vector3 = a["pos"]
	var dx: float = squad_x - p.x
	var s: float = signf(dx) if absf(dx) > 0.35 else (-1.0 if rng.randf() < 0.5 else 1.0)
	_atk_n += 1
	a["sw_id"] = _atk_n
	a["sw_t"] = 0.0
	a["sw_side"] = s
	a["sw_x"] = p.x
	a["sw_hit"] = false
	var rage_k: float = (1.0 + boss_rage * 0.4) if is_same(a, boss) else 1.0
	a["sw_wind"] = float(SWIPE_WIND[_dl()]) / rage_k
	match String(a.get("look", "oso")):
		"conejo":
			_bunny_voice(-5.0)
		"muneca":
			sfx.play("growl2", -4.0, 1.25, 0.2)
		_:
			sfx.play("growl", -2.0, visual_rng.randf_range(0.66, 0.74), 0.2)
	# brillo en las garras al cargar
	var node: Node3D = a["node"]
	Fx.sparks(level_root, p + Vector3(s * node.scale.x * 0.35, node.scale.y * 0.75, 1.0), Color("#FFFFFF"), 14)


## El golpe: barre la mitad de la pista del lado de las garras (desde el centro del oso hacia
## fuera). Se lleva a los soldados del pelotón que estén en esa mitad.
func _swipe_hit(a: Dictionary) -> void:
	if a["dead"]:
		return
	var s: float = a["sw_side"]
	var bx: float = a["sw_x"]
	var r: float = squad_radius()
	var lo: float = squad_x - r * 0.8
	var hi: float = squad_x + r * 0.8
	var z0: float = minf(bx - s * 0.3, bx + s * 9.0)
	var z1: float = maxf(bx - s * 0.3, bx + s * 9.0)
	var f: float = clamp((minf(hi, z1) - maxf(lo, z0)) / maxf(hi - lo, 0.01), 0.0, 1.0)
	f *= _dodge_ratio(func(p: Vector3) -> bool: return p.x >= z0 and p.x <= z1)
	_swipe_fx(a)
	sfx.play("zarpazo", 0.0, visual_rng.randf_range(0.92, 1.05))
	shake = max(shake, 0.45)
	if f <= 0.05 or count <= 0:
		return
	var before: int = count
	var kill: int = maxi(2 if f > 0.3 else 1, int(ceil(float(count) * SWIPE_K * f * float(DIFF[_dl()]["eat"]))))
	count = max(count - kill, 0)
	_soldier_deaths(mini(before - count, 6))
	Fx.confetti(level_root, Vector3(squad_x + s * r * 0.4, 1.0, squad_z), Color("#3FBF3F"), 16)
	shake = max(shake, 0.8)
	fov_kick = max(fov_kick, 3.0)
	_vibrate(80)
	sfx.play("v_dolor", -3.0, visual_rng.randf_range(0.95, 1.1), 0.3)


## Estela de las tres garras (cintas blancas que se apagan) y tres zarpazos marcados en el suelo.
func _swipe_fx(a: Dictionary) -> void:
	var s: float = a["sw_side"]
	var bx: float = a["sw_x"]
	var node: Node3D = a["node"]
	var r: float = squad_radius()
	# por delante del cuerpo del oso, donde pasan las garras
	var zc: float = minf((a["pos"] as Vector3).z + float(a.get("sw_gap", 0.0)) * 0.9 + float(a["r"]) * 1.15, squad_z - r * 0.4)
	var top: float = clamp(node.scale.y * 0.62, 3.0, 7.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 18
	for k in 3:
		var dy: float = float(k) * 0.42
		var dz: float = float(k) * 0.3
		for i in segs:
			var u0: float = float(i) / float(segs)
			var u1: float = float(i + 1) / float(segs)
			var pts: Array = []
			for u in [u0, u1]:
				var x: float = bx + s * lerp(6.0, -1.2, u)
				var y: float = lerp(top, 0.7, pow(u, 0.8)) + dy
				var z: float = zc + sin(PI * u) * 1.2 + dz
				pts.append(Vector3(x, y, z))
			var w0: float = 0.05 + 0.4 * u0
			var w1: float = 0.05 + 0.4 * u1
			var c0 := Color(1.0, 0.97, 0.97, clampf(u0 * 1.6, 0.0, 1.0))
			var c1 := Color(1.0, 0.97, 0.97, clampf(u1 * 1.6, 0.0, 1.0))
			var p0: Vector3 = pts[0]
			var p1: Vector3 = pts[1]
			var quad: Array = [p0 + Vector3(0, w0, 0), p1 + Vector3(0, w1, 0), p1 - Vector3(0, w1, 0), p0 - Vector3(0, w0, 0)]
			var cols: Array = [c0, c1, c1, c0]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(cols[idx])
				st.add_vertex(quad[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	# estela blanca opaca (con mezcla aditiva no se veía sobre fondos claros)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.no_depth_test = true   # por delante del oso y del pelotón: si no, el cuerpo la tapaba
	m.render_priority = 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(mi)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.34).set_delay(0.08)
	tw.tween_callback(mi.queue_free)
	# zarpazos en el suelo: tres rayas paralelas a lo ancho de esa mitad
	var tint: Color = _road_look()["tint"]
	for k in 3:
		var gz: float = squad_z - r - 0.8 + float(k) * 0.55
		_road_decal("grieta_larga", 1, tint, Vector2(0.7, 5.5), Vector3(bx + s * 2.6, 0.045 + 0.002 * k, gz), -s * PI * 0.5, 0.12)


## Postura del zarpazo: las dos garras arriba hacia un lado (carga, temblando al final), barrido
## en diagonal hacia el centro (golpe) y vuelta. Va después de la postura normal y la pisa.
func _pose_swipe(a: Dictionary, arms: Array, hip: Node3D, neck: Node3D, jaw: Variant) -> void:
	var st: float = float(a.get("sw_t", -1.0))
	if st < 0.0:
		return
	var s: float = a["sw_side"]
	var wind: float = a["sw_wind"]
	var pitch: float
	var yaw: float
	var hy: float
	var lean: float
	var nk: float
	if st < wind:
		var k: float = ease(clamp(st / (wind * 0.7), 0.0, 1.0), 0.4)
		var tremble: float = sin(t * 38.0) * 0.05 * clamp((st - wind * 0.55) / (wind * 0.45), 0.0, 1.0)
		pitch = lerp(-1.7, -2.65, k) + tremble
		yaw = s * 0.85 * k
		hy = s * 0.5 * k
		lean = -0.14 * k
		nk = k
	elif st < wind + SWIPE_HIT:
		var k2: float = (st - wind) / SWIPE_HIT
		var e: float = 1.0 - (1.0 - k2) * (1.0 - k2)
		pitch = lerp(-2.65, -1.0, e)
		yaw = s * lerp(0.85, -0.3, e)
		hy = s * lerp(0.5, -0.28, e)
		lean = lerp(-0.14, 0.42, e)
		nk = 1.0 - e
	else:
		var k3: float = clamp((st - wind - SWIPE_HIT) / SWIPE_REC, 0.0, 1.0)
		var e3: float = k3 * k3 * (3.0 - 2.0 * k3)
		pitch = lerp(-1.0, -1.7, e3)
		yaw = s * lerp(-0.3, 0.0, e3)
		hy = s * lerp(-0.28, 0.0, e3)
		lean = lerp(0.42, 0.0, e3)
		nk = 0.0
	for i in 2:
		var arm: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		arm.rotation = Vector3(pitch, yaw + side * 0.12, side * 0.1)
	hip.rotation.y = hy
	hip.rotation.x += lean
	neck.rotation.y = s * 0.35 * nk
	if jaw is Node3D:
		(jaw as Node3D).rotation.x = maxf((jaw as Node3D).rotation.x, 0.25 + 0.6 * nk)


## Zarpazos alternos mientras muerde: cada garra sube por fuera, barre hacia dentro y baja, a
## destiempo de la otra (antes solo subían y bajaban los brazos).
func _pose_rake(arms: Array, hip: Node3D, ph0: float, rate: float) -> void:
	for i in 2:
		var a: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		var ph: float = fmod(t * rate + ph0 + float(i) * 0.5, 1.0)
		var pitch: float
		var yaw: float
		if ph < 0.4:
			var k: float = ph / 0.4
			k = k * k * (3.0 - 2.0 * k)
			pitch = lerp(-1.6, -2.45, k)
			yaw = side * lerp(0.2, 0.75, k)
		elif ph < 0.52:
			var k2: float = (ph - 0.4) / 0.12
			pitch = lerp(-2.45, -1.05, k2)
			yaw = side * lerp(0.75, -0.45, k2)
		else:
			var k3: float = (ph - 0.52) / 0.48
			k3 = k3 * k3 * (3.0 - 2.0 * k3)
			pitch = lerp(-1.05, -1.6, k3)
			yaw = side * lerp(-0.45, 0.2, k3)
		a.rotation = Vector3(pitch, yaw, side * 0.18)
	# el cuerpo gira hacia la garra que golpea
	hip.rotation.y += sin(TAU * (t * rate + ph0) - 2.9) * 0.16


func _laser_start() -> void:
	_laser_clear()
	_atk_n += 1
	boss["lz_id"] = _atk_n
	boss["lz_t"] = 0.0
	boss["lz_x"] = clamp(squad_x, -TRACK_HALF + LASER_HALF, TRACK_HALF - LASER_HALF)
	boss["lz_charge"] = float(LASER_CHARGE[_dl()])
	boss["lz_hit"] = false
	boss["lz_fx"] = 0.0
	_bunny_voice(-3.0)
	sfx.play("laser_carga", 0.0, 1.0)
	if _lz_mat == null:
		_lz_mat = StandardMaterial3D.new()
		_lz_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lz_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_lz_mat.albedo_color = Color(1.0, 0.12, 0.1)
		_lz_mat.disable_fog = true
		_lz_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lz_core = _lz_mat.duplicate()
		_lz_core.albedo_color = Color(1.0, 0.85, 0.8)
	var parts: Dictionary = boss["parts"]
	var neck: Node3D = parts["neck"]
	var eyes: Array = EYE_POS
	if parts.has("ia"):
		# conejo de IA: los ojos van pegados al hueso de la cabeza y la siguen al moverse
		neck = parts["head_at"]
		eyes = parts["eyes"]
	var glows: Array = []
	var beams: Array = []
	var cores: Array = []
	for e in eyes:
		var g := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 12
		sm.rings = 6
		g.mesh = sm
		g.material_override = _lz_mat
		g.position = e
		g.scale = Vector3.ONE * 0.2
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		neck.add_child(g)
		glows.append(g)
		for kind in [0, 1]:
			var b := MeshInstance3D.new()
			b.mesh = MeshKit.cylinder(1.0, 1.0, 10)
			b.material_override = _lz_mat if kind == 0 else _lz_core
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.visible = false
			level_root.add_child(b)
			(beams if kind == 0 else cores).append(b)
	# mira en el suelo: franja roja tenue con una raya brillante en el centro, por encima de todo
	var strip := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(LASER_HALF * 2.0, 1.0)
	strip.mesh = pm
	var sm2 := StandardMaterial3D.new()
	sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm2.albedo_color = Color(1.0, 0.1, 0.08, 0.0)
	sm2.no_depth_test = true
	sm2.disable_fog = true
	strip.material_override = sm2
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(strip)
	var line := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(0.12, 1.0)
	line.mesh = pm2
	var lm := sm2.duplicate()
	lm.albedo_color = Color(1.0, 0.2, 0.15, 0.0)
	line.material_override = lm
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(line)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.15, 0.1)
	light.omni_range = 14.0
	light.light_energy = 0.0
	light.position = Vector3(0, 0.24, 0.3)
	neck.add_child(light)
	_lz = {"owner": boss, "glows": glows, "beams": beams, "cores": cores, "strip": strip, "line": line,
		"strip_m": sm2, "line_m": lm, "light": light}


func _laser_clear() -> void:
	if _lz.is_empty():
		return
	for key in ["glows", "beams", "cores"]:
		for n in _lz[key]:
			if is_instance_valid(n):
				(n as Node).queue_free()
	for key2 in ["strip", "line", "light"]:
		var n2: Variant = _lz[key2]
		if is_instance_valid(n2):
			(n2 as Node).queue_free()
	_lz = {}


## Láser del conejo jefe: carga (ojos que se encienden y mira roja a lo largo de un carril),
## disparo (dos rayos que caen delante del conejo y recorren el carril hasta pasar el pelotón,
## quemando el suelo) y apagado. Devuelve true mientras dura (el conejo se queda quieto).
func _step_laser(delta: float) -> bool:
	if _lz.is_empty() or not is_same(_lz["owner"], boss) or boss["dead"]:
		if not _lz.is_empty():
			_laser_clear()
		return false
	var lt: float = float(boss.get("lz_t", -1.0))
	if lt < 0.0:
		_laser_clear()
		return false
	lt += delta
	boss["lz_t"] = lt
	var charge: float = boss["lz_charge"]
	var lx: float = boss["lz_x"]
	var bpos: Vector3 = boss["pos"]
	var r: float = squad_radius()
	var za: float = bpos.z + float(boss["r"]) * 0.8
	var zb: float = squad_z + r + 2.5
	var len_z: float = maxf(zb - za, 1.0)
	var strip: MeshInstance3D = _lz["strip"]
	var line: MeshInstance3D = _lz["line"]
	strip.position = Vector3(lx, 0.12, (za + zb) * 0.5)
	strip.scale = Vector3(1.0, 1.0, len_z)
	line.position = Vector3(lx, 0.13, (za + zb) * 0.5)
	line.scale = Vector3(1.0, 1.0, len_z)
	var light: OmniLight3D = _lz["light"]
	var glows: Array = _lz["glows"]
	var beams: Array = _lz["beams"]
	var cores: Array = _lz["cores"]
	var fire_end: float = charge + LASER_FIRE
	if lt < charge:
		var k: float = lt / charge
		var flick: float = 0.75 + 0.25 * sin(t * (20.0 + 40.0 * k))
		(_lz["strip_m"] as StandardMaterial3D).albedo_color.a = (0.08 + 0.17 * k) * flick
		(_lz["line_m"] as StandardMaterial3D).albedo_color.a = (0.35 + 0.6 * k) * flick
		for g in glows:
			(g as Node3D).scale = Vector3.ONE * lerp(0.3, 1.6, k) * flick
		light.light_energy = 2.5 * k * flick
		return true
	var hit_p := Vector3(lx, 0.1, za)
	if lt < fire_end:
		var u: float = (lt - charge) / LASER_FIRE
		var e: float = u * u * (3.0 - 2.0 * u)
		hit_p.z = lerp(za, zb, e)
		(_lz["strip_m"] as StandardMaterial3D).albedo_color.a = 0.12
		(_lz["line_m"] as StandardMaterial3D).albedo_color.a = 0.5
		light.light_energy = 3.5 + sin(t * 50.0) * 0.8
		for g in glows:
			(g as Node3D).scale = Vector3.ONE * (1.7 + sin(t * 60.0) * 0.2)
		for i in 2:
			var eye: Vector3 = (glows[i] as Node3D).global_position
			var tgt: Vector3 = hit_p + Vector3((float(i) - 0.5) * 0.35, 0.0, 0.0)
			_beam_place(beams[i], eye, tgt, 0.3 + sin(t * 70.0 + float(i)) * 0.04)
			_beam_place(cores[i], eye, tgt, 0.1)
		if float(boss.get("lz_fx", 0.0)) <= 0.0:
			boss["lz_fx"] = 0.05
			Fx.sparks(level_root, hit_p + Vector3(0, 0.3, 0), Color("#FF5A3A"), 10)
			_road_decal("socavon", 2, Color(0.15, 0.08, 0.06), Vector2(1.4, 1.4), Vector3(lx + visual_rng.randf_range(-0.2, 0.2), 0.05, hit_p.z), visual_rng.randf() * TAU, 0.05)
		else:
			boss["lz_fx"] = float(boss["lz_fx"]) - delta
		if lt - delta < charge:
			sfx.play("laser", 0.0, 1.0)
			shake = max(shake, 0.35)
		if not bool(boss["lz_hit"]) and hit_p.z >= squad_z - r * 0.6:
			boss["lz_hit"] = true
			_laser_hit(lx)
		return true
	# apagado
	var off: float = clamp((lt - fire_end) / 0.3, 0.0, 1.0)
	for b in beams + cores:
		(b as Node3D).visible = false
	for g in glows:
		(g as Node3D).scale = Vector3.ONE * lerp(1.6, 0.01, off)
	light.light_energy = 3.0 * (1.0 - off)
	(_lz["strip_m"] as StandardMaterial3D).albedo_color.a = 0.12 * (1.0 - off)
	(_lz["line_m"] as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - off)
	if off >= 1.0:
		boss["lz_t"] = -1.0
		_laser_clear()
		return false
	return true


## Coloca un rayo (cilindro de altura 1) entre el ojo y el punto del suelo.
func _beam_place(b: MeshInstance3D, from: Vector3, to: Vector3, rad: float) -> void:
	var d: Vector3 = to - from
	var ln: float = d.length()
	if ln < 0.01:
		return
	var y: Vector3 = d / ln
	var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y).normalized()
	b.global_transform = Transform3D(Basis(x * rad, y * ln, z * rad), (from + to) * 0.5)
	b.visible = true


func _laser_hit(lx: float) -> void:
	var r: float = squad_radius()
	var lo: float = squad_x - r * 0.8
	var hi: float = squad_x + r * 0.8
	var f: float = clamp((minf(hi, lx + LASER_HALF) - maxf(lo, lx - LASER_HALF)) / maxf(hi - lo, 0.01), 0.0, 1.0)
	if f <= 0.05 or count <= 0:
		return
	var before: int = count
	var kill: int = maxi(2 if f > 0.3 else 1, int(ceil(float(count) * LASER_K * f * float(DIFF[_dl()]["eat"]))))
	count = max(count - kill, 0)
	_soldier_deaths(mini(before - count, 6))
	Fx.sparks(level_root, Vector3(lx, 0.6, squad_z), Color("#FFB03A"), 24)
	Fx.smoke(level_root, Vector3(lx, 0.4, squad_z), 8)
	shake = max(shake, 0.6)
	_vibrate(70)
	sfx.play("v_grito", -5.0, visual_rng.randf_range(0.95, 1.1), 0.3)


# ------------------------------------------------------------ ojo-granada del oso jefe
## Ronda 16 (Pablo: «que el oso de peluche se arranque el ojo y lo tire como una granada. Causaría
## gran daño»). Se lleva la zarpa a la cara (aviso: aparece en el suelo el círculo de donde va a
## caer y sale «¡OJO!»), se arranca el ojo de botón de un tirón (sale relleno), echa el brazo atrás
## y lo lanza en parábola. Explota donde marcaba el círculo. Como el grito de la muñeca, el daño va
## por lo lejos que quede el centro del pelotón: centrado se lleva muchos; apartado EYE_SAFE m o más
## (cabe incluso con un pelotón que llena la pista), solo un par de los de delante.
const EYE_RIP := 0.55        # se lo arranca
const EYE_REL := 0.95        # lo suelta
const EYE_FLY := [1.05, 0.95, 0.85, 0.8, 0.74]
const EYE_SAFE := 0.9
const EYE_RING := 1.3        # radio de la diana de aviso (sacando de ella el centro del pelotón, a salvo)
const EYE_SCALE := 1.5       # el botón lanzado, más grande que en la cara para que se lea en vuelo
const EYE_K := [0.21, 0.26, 0.34, 0.39, 0.44]
const EYE_SOCKET := Vector3(-0.14, 0.33, 0.31)   # ojo de botón en la cabeza (MeshKit.toon_bear_parts)


func _eye_start(b: Dictionary) -> void:
	b["ey_t"] = 0.0
	b["ey_ripped"] = false
	_eye_id += 1
	b["ey_id"] = _eye_id
	var to := Vector3(clampf(squad_x, -TRACK_HALF + 1.0, TRACK_HALF - 1.0), 0.0, squad_z)
	if eye_ring_mat == null:
		# diana por encima de todo: un pelotón grande la taparía entera
		eye_ring_mat = ShaderMaterial.new()
		eye_ring_mat.shader = load("res://shaders/objetivo.gdshader")
		eye_ring_mat.render_priority = 10
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(EYE_RING * 2.0, EYE_RING * 2.0)
	ring.mesh = pm
	ring.material_override = eye_ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = Vector3(to.x, 0.08, to.z)
	eyes.append({"id": _eye_id, "owner": b, "ring": ring, "node": null, "to": to, "from": Vector3.ZERO, "t": -1.0,
		"dur": float(EYE_FLY[_dl()]), "smoke": 0.0, "done": false})
	sfx.play("growl", -1.0, 0.7, 0.2)
	var sp: Vector2 = _head_screen(b, float(b.get("head_h", 2.9)))
	if sp.x >= 0.0:
		var sx: float = 170.0 if sp.x < get_viewport().get_visible_rect().size.x * 0.5 else -170.0
		hud.float_text("¡OJO!", sp + Vector2(sx, 70), Hud.C_LOSS, Hud.F_H2)


func _eye_entry(id: int) -> Dictionary:
	for e in eyes:
		if int(e["id"]) == id:
			return e
	return {}


## Mano del brazo del lado del botón (en el mundo)
func _eye_hand(b: Dictionary) -> Vector3:
	var pp: Dictionary = b["parts"]
	if pp.has("ia") and pp.has("skel"):
		return BossMotion.hand(pp, 0, IA_HAND)
	var arms: Array = b["parts"].get("arms", [])
	if arms.is_empty():
		return (b["node"] as Node3D).global_position + Vector3(0, 5.0, 1.0)
	return BossMotion.hand(pp, 0, Vector3(0.0, -0.42, 0.06))


## Mientras se lo arranca, el jefe se queda quieto; devuelve true hasta que lo suelta
func _step_eye_windup(delta: float) -> bool:
	var et: float = float(boss.get("ey_t", -1.0))
	if et < 0.0:
		return false
	et += delta
	boss["ey_t"] = et
	var e: Dictionary = _eye_entry(int(boss["ey_id"]))
	if e.is_empty():
		boss["ey_t"] = -1.0
		return false
	if et >= EYE_RIP and not bool(boss["ey_ripped"]):
		boss["ey_ripped"] = true
		_eye_rip(boss, e)
	var held: Node3D = e["node"]
	if held != null and is_instance_valid(held):
		held.global_position = _eye_hand(boss)
		held.rotation.z += delta * 3.0
	if et >= EYE_REL:
		boss["ey_t"] = -1.0
		boss["ey_f"] = 0.3
		boss["lunge"] = 0.6
		e["from"] = _eye_hand(boss)
		e["t"] = 0.0
		sfx.play("whisper", -6.0, 0.8, 0.1)
		sfx.play("growl2", -2.0, 0.6, 0.2)
		return false
	return true


func _eye_rip(b: Dictionary, e: Dictionary) -> void:
	if eye_mesh == null:
		eye_mesh = MeshKit.merge([[[
			MeshKit.part(MeshKit.cylinder(0.72, 0.1, 26), Vector3.ZERO, Color("#FF3B24"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
			MeshKit.part(MeshKit.cylinder(0.62, 0.18, 22), Vector3.ZERO, Color("#3A3B46"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
			MeshKit.part(MeshKit.cylinder(0.52, 0.24, 22), Vector3.ZERO, Color("#22232A"), Vector3.ONE, Vector3(90, 0, 0)),
			MeshKit.part(MeshKit.cylinder(0.09, 0.3, 8), Vector3(-0.16, -0.16, 0), Color("#8C8A99"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
			MeshKit.part(MeshKit.cylinder(0.09, 0.3, 8), Vector3(0.16, -0.16, 0), Color("#8C8A99"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
			MeshKit.part(MeshKit.cylinder(0.09, 0.3, 8), Vector3(-0.16, 0.16, 0), Color("#8C8A99"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
			MeshKit.part(MeshKit.cylinder(0.09, 0.3, 8), Vector3(0.16, 0.16, 0), Color("#8C8A99"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
			MeshKit.part(MeshKit.box(Vector3(0.75, 0.07, 0.07)), Vector3(0, 0, 0.14), Color("#E8DCC0"), Vector3.ONE, Vector3(0, 0, 45), MeshKit.MATTE),
			MeshKit.part(MeshKit.box(Vector3(0.75, 0.07, 0.07)), Vector3(0, 0, -0.14), Color("#E8DCC0"), Vector3.ONE, Vector3(0, 0, -45), MeshKit.MATTE),
			MeshKit.part(MeshKit.capsule(0.03, 0.7), Vector3(0.2, -0.75, 0), Color("#E8DCC0"), Vector3.ONE, Vector3(0, 0, 15), MeshKit.MATTE),
			MeshKit.ellip(Vector3(0.25, -0.55, 0.05), Vector3(0.14, 0.12, 0.12), Color("#F4F1EA"), Vector3.ZERO, MeshKit.MATTE, 10),
		], MeshKit.PLASTIC, MeshKit.toy_mat()]])
	var node := MeshInstance3D.new()
	node.mesh = eye_mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(node)
	node.global_position = _eye_hand(b)
	node.scale = Vector3.ONE * EYE_SCALE
	e["node"] = node
	# la cuenca vacía, con relleno asomando y el hilo colgando
	var parts: Dictionary = b["parts"]
	var ia_eye: bool = parts.has("ia") and parts.has("head_at") and not (parts.get("eyes", []) as Array).is_empty()
	if parts.has("toon") and parts.has("neck") and (ia_eye or not parts.has("ia")):
		if eye_socket_mesh == null:
			eye_socket_mesh = MeshKit.merge([[[
				MeshKit.ellip(Vector3.ZERO, Vector3(0.095, 0.088, 0.03), Color("#140A16"), Vector3.ZERO, MeshKit.MATTE, 14),
				MeshKit.ellip(Vector3(-0.06, 0.05, 0.01), Vector3(0.035, 0.03, 0.03), Color("#F4F1EA"), Vector3.ZERO, MeshKit.MATTE, 8),
				MeshKit.ellip(Vector3(0.065, -0.03, 0.01), Vector3(0.03, 0.035, 0.03), Color("#F4F1EA"), Vector3.ZERO, MeshKit.MATTE, 8),
				MeshKit.ellip(Vector3(0.0, -0.075, 0.015), Vector3(0.04, 0.025, 0.025), Color("#F4F1EA"), Vector3.ZERO, MeshKit.MATTE, 8),
				MeshKit.part(MeshKit.capsule(0.008, 0.16), Vector3(0.02, -0.14, 0.02), Color("#E8DCC0"), Vector3.ONE, Vector3(0, 0, 8), MeshKit.MATTE),
			], MeshKit.PLASTIC, MeshKit.toy_mat()]])
		var old = b.get("ey_sock")
		if old != null and is_instance_valid(old):
			(old as Node).queue_free()
		var sock := MeshInstance3D.new()
		sock.mesh = eye_socket_mesh
		sock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ia_eye:
			# modelo de IA: la cuenca tapa el botón de la textura
			(parts["head_at"] as Node3D).add_child(sock)
			sock.position = (parts["eyes"][0] as Vector3) + Vector3(0, 0, 0.012)
			sock.scale = Vector3.ONE * 0.75
		else:
			(parts["neck"] as Node3D).add_child(sock)
			sock.position = EYE_SOCKET
		b["ey_sock"] = sock
		b["ey_sock_t"] = 4.0
	var hp: Vector3 = (node as Node3D).global_position
	Fx.confetti(level_root, hp, Color("#F4F1EA"), 22, 0.8)
	Fx.sparks(level_root, hp, Color("#FF5F3B"), 14)
	sfx.play("arranque", -2.0, visual_rng.randf_range(0.95, 1.05), 0.2)
	b["squash"] = 0.5
	shake = maxf(shake, 0.15)


## Ojos en vuelo: parábola girando, humo y chispas; al caer, explosión donde marcaba el círculo
func _step_eyes(delta: float) -> void:
	# la cuenca vuelve a tener botón al rato (es un peluche de dibujos)
	for b in bosses:
		var st: float = float(b.get("ey_sock_t", 0.0))
		if st > 0.0:
			st -= delta
			b["ey_sock_t"] = st
			if st <= 0.0:
				var sock = b.get("ey_sock")
				if sock != null and is_instance_valid(sock):
					(sock as Node).queue_free()
				b["ey_sock"] = null
	if eyes.is_empty():
		return
	var done: Array = []
	for e in eyes:
		var ring: MeshInstance3D = e["ring"]
		var owner: Dictionary = e["owner"]
		var ft: float = float(e["t"])
		if ft < 0.0:
			# todavía en la mano: si el jefe cae o se va al banquillo, se anula
			if owner.is_empty() or owner["dead"] or not is_same(owner, boss) or state != State.BOSS:
				done.append(e)
				if not owner.is_empty():
					owner["ey_t"] = -1.0
			elif is_instance_valid(ring):
				ring.scale = Vector3.ONE * (1.0 + 0.06 * sin(t * 16.0))
				ring.set_instance_shader_parameter("fill", 0.4 * clampf(float(owner.get("ey_t", 0.0)) / EYE_REL, 0.0, 1.0))
			continue
		ft += delta
		e["t"] = ft
		var k: float = clampf(ft / float(e["dur"]), 0.0, 1.0)
		var from: Vector3 = e["from"]
		var to: Vector3 = e["to"]
		var node: Node3D = e["node"]
		var p: Vector3 = from.lerp(to + Vector3(0, 0.5, 0), k) + Vector3(0, 6.0 * 4.0 * k * (1.0 - k), 0)
		if node != null and is_instance_valid(node):
			node.global_position = p
			# gira de canto a canto, pero sobre todo de cara a la cámara para que se vea el botón
			node.rotation = Vector3(-0.6 + 0.35 * sin(ft * 9.0), 0.5 * sin(ft * 6.0), ft * 11.0)
			node.scale = Vector3.ONE * EYE_SCALE * (1.0 + 0.4 * k)
		if is_instance_valid(ring):
			ring.scale = Vector3.ONE * (1.0 + 0.1 * sin(t * (16.0 + 30.0 * k)))
			ring.set_instance_shader_parameter("fill", 0.4 + 0.6 * k)
		var sm: float = float(e["smoke"]) - delta
		if sm <= 0.0:
			sm = 0.03
			# estela de humo oscuro con chispas rojas: se ve venir contra el decorado
			fx.emit(p, Fx.K_PUFF, [Color(0.3, 0.26, 0.3), Color(0.42, 0.36, 0.4)], 1, 0.2, 0.8, 0.35, 0.5, 0.4, 0.9, 2.0)
			fx.emit(p, Fx.K_SPARK, [Color(3.0, 0.6, 0.3), Color(3.0, 1.4, 0.4)], 2, 0.6, 2.5, 0.25, -2.0, 0.0, 1.0, 1.0)
		e["smoke"] = sm
		if k >= 1.0:
			done.append(e)
			_eye_blast(e)
	for e in done:
		_eye_free(e)
		eyes.erase(e)


func _eye_free(e: Dictionary) -> void:
	for k in ["ring", "node"]:
		var n = e.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()


func _eye_clear_all() -> void:
	for e in eyes:
		_eye_free(e)
	eyes.clear()


func _eye_blast(e: Dictionary) -> void:
	var to: Vector3 = e["to"]
	var p: Vector3 = to + Vector3(0, 0.6, 0)
	Fx.sparks(level_root, p, Color("#FFB03B"), 60)
	Fx.smoke(level_root, to, 18)
	Fx.confetti(level_root, p, Color("#F4F1EA"), 30, 1.4)
	# bola de fuego por encima del pelotón (a ras de suelo la tapaban los soldados)
	fx.emit(to + Vector3(0, 1.6, 0), Fx.K_PUFF, [Color(3.0, 1.5, 0.4), Color(2.6, 0.9, 0.2), Color(3.0, 2.2, 0.8)], 30, 3.0, 9.0, 0.55, -1.0, 0.8, 3.6, 3.0)
	fx.emit(to + Vector3(0, 2.6, 0), Fx.K_PUFF, [Color(0.35, 0.3, 0.32), Color(0.5, 0.44, 0.45)], 12, 1.5, 4.0, 1.1, -0.5, 1.0, 3.2, 2.0)
	_road_decal("socavon", 2, Color(0.2, 0.12, 0.1), Vector2(3.0, 3.0), Vector3(to.x, 0.05, to.z), visual_rng.randf() * TAU, 0.06)
	sfx.play("boom", 2.0, visual_rng.randf_range(0.7, 0.8), 0.05)
	shake = maxf(shake, 0.6)
	fov_kick = 4.0
	_vibrate(100)
	if count <= 0 or state != State.BOSS:
		return
	var off: float = Vector2(squad_x - to.x, 0.0).length()
	var power: float = 1.0 - smoothstep(0.2, EYE_SAFE, off)
	var sp: Vector2 = _screen(Vector3(squad_x, 1.5, squad_z))
	var r: float = squad_radius()
	if off > r + EYE_RING:
		if sp.x >= 0.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return
	var eye_r: float = EYE_RING + 0.2
	var ratio: float = _dodge_ratio(func(p: Vector3) -> bool: return Vector2(p.x - to.x, p.z - to.z).length() < eye_r)
	if ratio <= 0.0:
		last_eye_lost = 0
		if sp.x >= 0.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return
	power *= ratio
	var lost: int = mini(maxi(2, int(ceil(float(count) * power * float(EYE_K[_dl()])))), count)
	last_eye_lost = lost
	var before: int = count
	count = maxi(count - lost, 0)
	_soldier_deaths(mini(before - count, 10))
	if sp.x >= 0.0:
		if power < 0.05:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -40), Hud.C_CYAN, Hud.F_BODY, 70.0)
		hud.float_text("-%d" % (before - count), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	sfx.voice("dolor" if power > 0.3 else "oh", 2.0, 0.3)


## Postura del ojo arrancado: la zarpa del lado del botón sube a la cara, tirón hacia fuera, brazo
## atrás por encima de la cabeza y, al soltarlo, latigazo hacia delante (ey_f)
func _pose_eye(a: Dictionary, arms: Array, hip: Node3D, neck: Node3D) -> void:
	var et: float = float(a.get("ey_t", -1.0))
	var ef: float = float(a.get("ey_f", 0.0))
	if (et < 0.0 and ef <= 0.0) or arms.is_empty():
		return
	var arm: Node3D = arms[0]
	if et >= 0.0:
		if et < EYE_RIP:
			var k: float = smoothstep(0.0, EYE_RIP * 0.8, et)
			arm.rotation = Vector3(lerpf(-0.3, -2.45, k), lerpf(0.0, 0.55, k), 0.0)
			neck.rotation.x = lerpf(neck.rotation.x, 0.25, k)
			neck.rotation.y = 0.18 * k
			hip.rotation.x -= 0.1 * k
		elif et < EYE_RIP + 0.15:
			# el tirón
			var k2: float = (et - EYE_RIP) / 0.15
			arm.rotation = Vector3(lerpf(-2.45, -2.0, k2), lerpf(0.55, -0.45, k2), 0.0)
			neck.rotation.x = -0.35 * (1.0 - k2 * 0.5)
			neck.rotation.y = -0.3 * sin(k2 * PI)
		else:
			# brazo atrás, por encima de la cabeza
			var k3: float = smoothstep(EYE_RIP + 0.15, EYE_REL, et)
			arm.rotation = Vector3(lerpf(-2.0, -3.15, k3), lerpf(-0.45, 0.0, k3), 0.0)
			hip.rotation.x -= 0.18 * k3
			neck.rotation.x = -0.15
	else:
		ef = maxf(ef - get_process_delta_time(), 0.0)
		a["ey_f"] = ef
		var k4: float = 1.0 - ef / 0.3
		arm.rotation = Vector3(lerpf(-3.15, -1.1, smoothstep(0.0, 0.5, k4)), 0.0, 0.0)
		hip.rotation.x += 0.25 * sin(k4 * PI)



# ------------------------------------------------------------ jefes nuevos (5 dic, modelos de IA)
## Pablo (5 dic): «cada uno debe tener 2 ataques». Además de morder y del zarpazo al llegar:
## - Cascanueces: embestida en línea recta (abre la mandíbula, se marca su carril y tritura a
##   los soldados de esa franja) y nueces gigantes que ruedan hacia el pelotón.
## - Payaso: globos bomba que flotan hacia el pelotón (se revientan a tiros; si llegan, explotan)
##   y caja sorpresa (diana bajo el pelotón y sale un muelle con cabeza de payaso).
## - Robot de cuerda: se da cuerda y embiste en zigzag; ráfaga de tuercas en abanico.
## Todos se esquivan moviendo el pelotón, como el láser y el ojo-granada.

const CHARGE_WIND := [1.05, 0.95, 0.85, 0.78, 0.72]
const CHARGE_DASH := 0.34
const CHARGE_BACK := 0.7
const CHARGE_HALF := 1.1
const CHARGE_K := 0.15
const JACK_WARN := [1.3, 1.15, 1.0, 0.9, 0.84]
const JACK_RAD := 1.7
const CBOMB_TIME := [4.2, 3.8, 3.4, 3.1, 2.9]
const CBOMB_RAD := 1.5
var jacks: Array = []
var cbombs: Array = []
var _charge_strip: MeshInstance3D = null
var _charge_mat: StandardMaterial3D
var nut_mesh: ArrayMesh
var bolt_mesh: ArrayMesh
var jack_box_mesh: ArrayMesh
var jack_head_mesh: ArrayMesh
var cbomb_mesh: ArrayMesh


## Ataque a distancia de los jefes nuevos: alterna sus dos ataques
func _new_boss_attack(look: String) -> void:
	var alt: bool = bool(boss.get("alt", false))
	boss["alt"] = not alt
	if OS.has_environment("CA_DEBUG"):
		print("  ataque ", look, " alt=", alt, " t=", snappedf(t, 0.1))
	match look:
		"cascanueces":
			if alt:
				_prepare_ranged_gesture("nuez")
			else:
				_charge_start(false)
		"robot":
			if alt:
				_prepare_ranged_gesture("tuerca")
			else:
				_charge_start(true)
		"payaso":
			if alt:
				_jack_start()
			else:
				_prepare_ranged_gesture("globo")
		"ventrilocuo":
			if alt:
				_charge_start(false, true)
			else:
				_gaze_start()
		"mono_platillos":
			if alt:
				_clap_start()
			else:
				_prepare_ranged_gesture("disco")
		"pato":
			if alt:
				_duck_row()
			else:
				_bunny_leap_start("pato")
		"cascanueces_engranajes":
			if alt:
				_charge_start(false)
			else:
				_prepare_ranged_gesture("engranaje")


func _prepare_ranged_gesture(kind: String) -> void:
	boss["release_kind"] = kind
	boss["release_time"] = 0.0
	boss["released"] = 0
	boss["eat"] = 0.0


func _prepare_boss_toss(look: String) -> void:
	var mesh := preload("res://scripts/proyectiles_finalistas.gd").mesh_for(look)
	if mesh == null:
		return
	var prop := Node3D.new()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var bounds := mesh.get_aabb()
	var size_k := 2.3 / bounds.size[bounds.size.max_axis_index()]
	visual.scale = Vector3.ONE * size_k
	visual.position = -bounds.get_center() * size_k
	prop.add_child(visual)
	(boss.node as Node3D).add_child(prop)
	prop.global_basis = Basis.IDENTITY
	prop.global_position = _ranged_origin(look, 0)
	boss["held_prop"] = prop
	_prepare_ranged_gesture(look)


func _release_boss_toss(kind: String) -> void:
	var prop: Node3D = boss.held_prop
	prop.reparent(level_root, true)
	boss.erase("held_prop")
	var start := prop.position
	var x := clampf(squad_x + rng.randf_range(-1.8, 1.8), -TRACK_HALF + 1.1, TRACK_HALF - 1.1)
	var landing := Vector3(x, 0.55, squad_z)
	var speed := float(DIFF[_dl()]["ball_speed"]) * 0.65
	_pball_id += 1
	pballs.append({"node": prop, "pos": start, "from": start, "landing": landing,
		"duration": maxf(0.55, (landing.z - start.z) / speed), "age": 0.0,
		"x": x, "r": 1.15, "id": _pball_id, "kind": kind, "done": false})
	sfx.play("silbido", -8.0, 1.15, 0.1)


func _step_boss_toss(b: Dictionary, delta: float) -> bool:
	b.age += delta
	var u := minf(1.0, float(b.age) / float(b.duration))
	var start: Vector3 = b.from
	var pos := start.lerp(b.landing, u)
	pos.y += 4.0 * u * (1.0 - u) * clampf(float(b.duration) * 1.4, 1.4, 4.0)
	var prop: Node3D = b.node
	prop.position = pos
	prop.rotate_x(delta * 2.8)
	b.pos = pos
	if u < 1.0:
		return false
	_pball_hit(b)
	if b.kind == "huevo":
		fx.emit(pos, Fx.K_PUFF, [Color("#FFF0D0"), Color.WHITE], 9, 0.6, 2.0, 0.8, 0.0, 0.4, 0.6, 3.0)
		Fx.confetti(level_root, pos, Color("#FFC328"), 8)
	else:
		Fx.smoke(level_root, pos, 5)
	prop.queue_free()
	return true


func _ranged_origin(kind: String, index: int) -> Vector3:
	var parts: Dictionary = boss["parts"]
	var side := index % 2
	if kind == "burbuja" and parts.has("mouth"):
		return (parts["mouth"] as Node3D).global_position
	if parts.has("skel"):
		var hand := Vector3(IA_HAND.x if side == 0 else -IA_HAND.x, IA_HAND.y, IA_HAND.z)
		return BossMotion.hand(parts, side, hand)
	if kind == "burbuja" and parts.has("jaw"):
		return (parts.jaw as Node3D).to_global(Vector3(0, 0, 0.16))
	if parts.has("arms") and side < parts.arms.size():
		return BossMotion.hand(parts, side, Vector3(0, -0.30, 0.12))
	var sp: Sprite3D = parts.sprite
	var height := float(_set_def(parts["set"])["height"])
	return (boss.node as Node3D).to_global(sp.position + Vector3(-height * 0.16, height * 0.46, 0.16))


func _step_ranged_gesture(delta: float) -> void:
	var kind: String = boss.release_kind
	var elapsed := float(boss.release_time) + delta
	boss.release_time = elapsed
	var shots := 1
	if kind == "tuerca":
		shots = 5
	elif kind == "engranaje":
		shots = 2
	elif kind in ["globo", "disco"]:
		shots = 2 if _dl() < 2 else 3
	var end := 0.48 + 0.09 * (shots - 1)
	var load_arm := smoothstep(0.0, 0.34, elapsed) * (1.0 - smoothstep(0.36, 0.48, elapsed))
	var push := smoothstep(0.36, 0.48, elapsed) * (1.0 - smoothstep(end, end + 0.25, elapsed))
	_animate_bear(boss, delta, 0.0)
	var parts: Dictionary = boss.parts
	if kind == "burbuja" and parts.has("mouth"):
		# Se hincha el pecho, abre el pico y expulsa la pompa; cierra al recuperar.
		BossMotion.duck_release(parts, load_arm, elapsed)
		BossMotion.ground(parts, 0.0)
	elif parts.has("sprite"):
		var sp: Sprite3D = parts.sprite
		sp.scale *= Vector3(1.0 + load_arm * 0.055, 1.0 - load_arm * 0.08 + push * 0.04, 1)
	elif parts.has("hip"):
		(parts.hip as Node3D).rotation.x += -0.12 * load_arm + 0.16 * push
		for i in 2:
			if kind == boss.look and i == 0:
				_accent_joint(parts, 5, Vector3(0.9 * load_arm - 1.3 * push, 0, 0))
			else:
				_accent_joint(parts, 5 + i, Vector3(-0.65 * load_arm - 0.38 * push, 0, 0))
			BossMotion.bend(parts, 0, i, -0.10 - 0.60 * load_arm + 0.05 * push)
			BossMotion.bend(parts, 1, i, 0.06 + 0.16 * load_arm)
		if parts.has("skel"):
			_ground_boss_feet(parts, 0.0)
		elif boss.get("look", "") not in FLOATING_ENEMIES:
			BossMotion.ground(parts, 0.0)
	if boss.has("held_prop"):
		var origin := _ranged_origin(kind, 0)
		if parts.has("sprite"):
			origin += Vector3(-0.35 * load_arm, 0.65 * load_arm, 0.85 * push)
		(boss.held_prop as Node3D).global_position = origin
	while int(boss.released) < shots and elapsed >= 0.48 + 0.09 * int(boss.released):
		var index := int(boss.released)
		if boss.has("held_prop"):
			_release_boss_toss(kind)
		elif kind == "globo":
			_cbomb_launch(index)
		else:
			_boss_throw(kind, index)
		boss.released = index + 1
	if elapsed >= end + 0.25:
		boss.erase("release_kind")


# ---- embestida (cascanueces en línea recta, robot en zigzag)

func _charge_start(zig: bool, bite: bool = false) -> void:
	_atk_n += 1
	boss["ch_id"] = _atk_n
	boss["ch_t"] = 0.0
	boss["ch_x"] = clamp(squad_x, -TRACK_HALF + CHARGE_HALF, TRACK_HALF - CHARGE_HALF)
	boss["ch_zig"] = zig
	boss["ch_bite"] = bite
	boss["ch_hit"] = false
	boss["ch_wind"] = float(CHARGE_WIND[_dl()]) / (1.0 + boss_rage * 0.4)
	boss["ch_from"] = boss["pos"]
	if _charge_mat == null:
		_charge_mat = StandardMaterial3D.new()
		_charge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_charge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_charge_mat.albedo_color = Color(1.0, 0.12, 0.08, 0.3)
		_charge_mat.no_depth_test = true
		_charge_mat.disable_fog = true
		_charge_mat.render_priority = 9
	if _charge_strip == null or not is_instance_valid(_charge_strip):
		_charge_strip = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(CHARGE_HALF * 2.0, 1.0)
		_charge_strip.mesh = pm
		_charge_strip.material_override = _charge_mat
		_charge_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level_root.add_child(_charge_strip)
	_charge_strip.visible = true
	if bite:
		# ventrílocuo: castañetea la mandíbula antes de saltar a morder
		sfx.play("ventri_dentellada", -1.0, 1.0)
	elif zig:
		sfx.play("laser_carga", -2.0, 0.55)
		sfx.play("growl2", -4.0, 1.4, 0.2)
	elif String(boss.get("look", "")) == "cascanueces_engranajes":
		# se da cuerda: la llave gira con su carraca y luego sale disparado
		sfx.play("engr_cuerda", 0.0, 1.0)
	else:
		sfx.play("cascanueces", 0.0, 0.8)
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.6)))
	if sp.x >= 0.0:
		hud.float_text("¡DENTELLADA!" if bite else "¡CARGA!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)


## Devuelve true mientras dura (el jefe no hace otra cosa)
func _step_charge(delta: float) -> bool:
	var ct: float = float(boss.get("ch_t", -1.0))
	if ct < 0.0:
		return false
	ct += delta
	boss["ch_t"] = ct
	var wind: float = boss["ch_wind"]
	var node: Node3D = boss["node"]
	var from: Vector3 = boss["pos"]
	var lx: float = boss["ch_x"]
	var zig: bool = boss["ch_zig"]
	var bite: bool = bool(boss.get("ch_bite", false))
	var end := Vector3(lx, 0.0, squad_z - squad_radius() * 0.5 - 1.0)
	var move: float = 0.0
	var strip_a: float = 0.0
	if ct < wind:
		# se prepara: se echa atrás temblando (el robot gira sobre sí mismo al darse cuerda)
		var w: float = ct / wind
		node.position = from + Vector3(sin(ct * 45.0) * 0.1 * w, 0.0, -0.6 * w)
		if zig:
			node.rotation.y = sin(ct * 14.0) * 0.25 * w
		# ventrílocuo: la mandíbula suelta castañetea cada vez más rápido antes del salto
		if bite:
			boss["clack"] = w
		strip_a = 0.18 + 0.2 * absf(sin(ct * 12.0))
	elif ct < wind + CHARGE_DASH:
		var u: float = (ct - wind) / CHARGE_DASH
		var p: Vector3 = from.lerp(end, u)
		if zig:
			p.x += sin(u * PI * 3.0) * 1.4 * (1.0 - u)
		if bite:
			# salta con la boca abierta y cae encima de la fila
			p.y = sin(u * PI) * 2.6
			boss["clack"] = 0.0
			boss["bite_open"] = 1.0
		node.position = p
		node.rotation.y = 0.0
		move = 2.5
		strip_a = 0.4
		if not bool(boss["ch_hit"]) and u >= 0.8:
			boss["ch_hit"] = true
			_lane_hit(lx, CHARGE_HALF, CHARGE_K * (1.15 if bite else 1.0), "¡MORDIDOS!" if bite else ("¡TRITURADOS!" if not zig else "¡ARROLLADOS!"))
			shake = max(shake, 0.6)
			boss["squash"] = 0.8
			if bite:
				sfx.play("ventri_dentellada", 2.0, 1.25)
	elif ct < wind + CHARGE_DASH + CHARGE_BACK:
		var u2: float = (ct - wind - CHARGE_DASH) / CHARGE_BACK
		node.position = end.lerp(from, u2 * u2 * (3.0 - 2.0 * u2))
		move = 1.0
		if bite:
			boss["bite_open"] = 1.0 - u2
	else:
		node.position = from
		node.rotation.y = 0.0
		boss["ch_t"] = -1.0
		boss["clack"] = 0.0
		boss["bite_open"] = 0.0
		boss["throw_cd"] = max(float(boss.get("throw_cd", 0.0)), 1.0)
		if _charge_strip != null and is_instance_valid(_charge_strip):
			_charge_strip.visible = false
		return false
	if _charge_strip != null and is_instance_valid(_charge_strip):
		var len_z: float = maxf(squad_z + 1.5 - from.z, 1.0)
		_charge_strip.visible = strip_a > 0.0
		_charge_strip.position = Vector3(lx, 0.09, from.z + len_z * 0.5)
		_charge_strip.scale = Vector3(1.0, 1.0, len_z)
		_charge_mat.albedo_color.a = strip_a
	boss["eat"] = 1.0 if ct >= wind else 0.0
	_animate_bear(boss, delta, move)
	return true


## Golpe en un carril de ancho 2·half: se lleva la parte del pelotón que está dentro
func _lane_hit(lx: float, half: float, k: float, txt: String) -> void:
	var r: float = squad_radius()
	var lo: float = squad_x - r * 0.8
	var hi: float = squad_x + r * 0.8
	var f: float = clamp((minf(hi, lx + half) - maxf(lo, lx - half)) / maxf(hi - lo, 0.01), 0.0, 1.0)
	var sp: Vector2 = _screen(Vector3(squad_x, 1.5, squad_z))
	if f <= 0.05 or count <= 0:
		if sp.x >= 0.0:
			hud.float_text("¡ESQUIVADO!", sp + Vector2(0, -60), Hud.C_CYAN, Hud.F_BODY, 70.0)
		return
	var before: int = count
	var kill: int = maxi(2 if f > 0.3 else 1, int(ceil(float(count) * k * f * float(DIFF[_dl()]["eat"]))))
	count = max(count - kill, 0)
	_soldier_deaths(mini(before - count, 6))
	Fx.smoke(level_root, Vector3(lx, 0.4, squad_z), 10)
	Fx.confetti(level_root, Vector3(lx, 0.6, squad_z), Color("#3FBF3F"), 18)
	sfx.play("thud", 3.0, 0.7)
	sfx.play("squelch", -2.0, 0.9, 0.1)
	_vibrate(80)
	if sp.x >= 0.0:
		hud.float_text("%s -%d" % [tr(txt), before - count], sp + Vector2(0, -60), Hud.C_LOSS, Hud.F_H2, 70.0)
	sfx.voice("oh")


# ---- mono de platillos, pato descosido y cascanueces de cuerda (9 dic)

const CLAP_WIND := [1.0, 0.9, 0.8, 0.72]   # brazos abiertos antes del platillazo
const CLAP_POWER := 0.75                    # la onda tumba las filas delanteras (el rugido = 1)
const KEY_STUN := 2.4                       # segundos parado al quedarse sin cuerda
const KEY_DMG := 0.16                       # parte de la vida que hay que quitarle para pararlo
var cymbal_mesh: ArrayMesh
var gear_mesh: ArrayMesh
var duck_mesh: ArrayMesh


func _clap_start() -> void:
	boss["clap_t"] = 0.0
	boss["clap_hit"] = false
	sfx.play("mono_chillido", -2.0, visual_rng.randf_range(0.95, 1.05))
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.4)))
	if sp.x >= 0.0:
		hud.float_text("¡PLATILLAZO!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)


## Abre los brazos, choca los platillos y sale una onda en anillo. true mientras dura.
func _step_clap(delta: float) -> bool:
	var ct: float = float(boss.get("clap_t", -1.0))
	if ct < 0.0:
		return false
	ct += delta
	boss["clap_t"] = ct
	var wind: float = float(CLAP_WIND[_dl()]) / (1.0 + boss_rage * 0.4)
	if ct < wind:
		boss["clap"] = _ss01(ct / wind)
	elif ct < wind + 0.12:
		boss["clap"] = 1.0 - (ct - wind) / 0.12
		if not bool(boss["clap_hit"]):
			boss["clap_hit"] = true
			var c: Vector3 = boss["pos"]
			_spawn_wave(c, float(boss["r"]) * 0.6, false, CLAP_POWER)
			sfx.play("mono_platillazo", 2.0, visual_rng.randf_range(0.96, 1.04))
			Fx.sparks(level_root, c + Vector3(0, float(boss.get("head_h", 2.4)) * 1.6, 1.0), Color("#FFD23F"), 40)
			shake = maxf(shake, 0.7)
			fov_kick = 4.0
			_vibrate(100)
			boss["squash"] = 0.9
	elif ct < wind + 0.6:
		boss["clap"] = 0.0
	else:
		boss["clap_t"] = -1.0
		boss["clap"] = 0.0
		return false
	_animate_bear(boss, delta, 0.0)
	return true


## El mono va con cuerda: si le quitáis de golpe una buena parte de la vida, se le acaba y se
## queda parado un momento, con la llave girando despacio. true mientras está parado.
func _step_key_stun(delta: float) -> bool:
	if String(boss.get("look", "")) != "mono_platillos":
		return false
	var hp: float = boss["hp"]
	var mx: float = boss["max"]
	if not boss.has("key_hp"):
		boss["key_hp"] = hp
	var st: float = float(boss.get("key_stun", 0.0))
	if st > 0.0:
		st -= delta
		boss["key_stun"] = st
		boss["eat"] = 0.0
		boss["clap"] = 0.0
		if st <= 0.0:
			boss["key_hp"] = hp
			sfx.play("mono_chillido", -3.0, 1.1)
		_animate_bear(boss, delta, 0.0)
		return st > 0.0
	# ataque a medias o ya cargando: no se corta
	if float(boss.get("clap_t", -1.0)) >= 0.0:
		return false
	if float(boss["key_hp"]) - hp >= mx * KEY_DMG:
		boss["key_stun"] = KEY_STUN
		sfx.play("engr_cuerda", -1.0, 0.6)
		var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.4)))
		if sp.x >= 0.0:
			hud.float_text("¡SIN CUERDA!", sp + Vector2(0, 80), Hud.C_CYAN, Hud.F_H2)
		return true
	return false


## Fila de patitos de goma zombis que cruza el camino como bolos, con un hueco para escapar
func _duck_row() -> void:
	var lanes: Array = [-3.0, -1.5, 0.0, 1.5, 3.0]
	var gap: int = rng.randi() % lanes.size()
	# el hueco nunca cae justo donde está el pelotón: hay que moverse
	var mine: int = 0
	for i in lanes.size():
		if absf(float(lanes[i]) - squad_x) < absf(float(lanes[mine]) - squad_x):
			mine = i
	if gap == mine:
		gap = (gap + 2) % lanes.size()
	var k: int = 0
	for i in lanes.size():
		if i == gap:
			continue
		_boss_throw("patito", k)
		var b: Dictionary = pballs.back()
		if boss.parts.has("skel"):
			var sk: Skeleton3D = boss.parts.skel
			b.beak = level_root.to_local(sk.to_global(sk.get_bone_global_pose(1)*Vector3(0,.094,.305)))
			b.flight = 0.0
		var lx: float = float(lanes[i])
		b["x"] = lx
		var p: Vector3 = b["pos"]
		p.x = lx
		p.y = 0.7
		b["pos"] = p
		(b["node"] as Node3D).position = b.get("beak",p)
		k += 1
	boss["lunge"] = 0.5
	sfx.play("pato_patitos", 0.0, visual_rng.randf_range(0.95, 1.05))
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.5)))
	if sp.x >= 0.0:
		hud.float_text("¡PATITOS!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)


func _cymbal_mesh() -> ArrayMesh:
	if cymbal_mesh == null:
		var g := []
		# platillo de latón con la cúpula y el borde algo más oscuro
		g.append(MeshKit.part(MeshKit.cylinder(1.0, 0.05, 28), Vector3.ZERO, Color("#D9A93A"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		g.append(MeshKit.part(MeshKit.cylinder(0.98, 0.04, 28), Vector3(0, 0.035, 0), Color("#F2CF66"), Vector3(1, 1, 1), Vector3.ZERO, MeshKit.PLASTIC))
		g.append(MeshKit.ellip(Vector3(0, 0.06, 0), Vector3(0.3, 0.14, 0.3), Color("#B8862A"), Vector3.ZERO, MeshKit.PLASTIC, 16))
		g.append(MeshKit.part(MeshKit.cylinder(1.02, 0.03, 28), Vector3(0, -0.02, 0), Color("#8C6420"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		cymbal_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	return cymbal_mesh


func _gear_mesh() -> ArrayMesh:
	if gear_mesh == null:
		var g := []
		# rueda dentada de latón oxidado puesta de canto (gira sobre el eje X)
		g.append(MeshKit.part(MeshKit.cylinder(0.78, 0.32, 24), Vector3.ZERO, Color("#B98A3E"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC))
		g.append(MeshKit.part(MeshKit.cylinder(0.26, 0.4, 14), Vector3.ZERO, Color("#5A4128"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
		for k in 12:
			var a: float = float(k) * TAU / 12.0
			g.append(MeshKit.part(MeshKit.box(Vector3(0.3, 0.28, 0.24)), Vector3(0, cos(a) * 0.86, sin(a) * 0.86), Color("#A87A34"), Vector3.ONE, Vector3(rad_to_deg(-a), 0, 0), MeshKit.PLASTIC))
		for k in 4:
			var a2: float = float(k) * TAU / 4.0 + 0.4
			g.append(MeshKit.part(MeshKit.cylinder(0.12, 0.34, 10), Vector3(0, cos(a2) * 0.52, sin(a2) * 0.52), Color("#3E2E1E"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
		gear_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	return gear_mesh


func _rubber_duck_mesh() -> ArrayMesh:
	if duck_mesh == null:
		var g := []
		# patito de goma zombi: amarillo sucio, pico naranja abierto con dientes y un ojo rojo
		g.append(MeshKit.ellip(Vector3(0, 0.0, 0), Vector3(0.75, 0.55, 0.9), Color("#F2C230"), Vector3.ZERO, MeshKit.PLASTIC, 20))
		g.append(MeshKit.ellip(Vector3(0, 0.62, 0.38), Vector3(0.45, 0.45, 0.45), Color("#F5CC3A"), Vector3.ZERO, MeshKit.PLASTIC, 18))
		g.append(MeshKit.ellip(Vector3(0, 0.55, 0.85), Vector3(0.28, 0.1, 0.22), Color("#FF7A1F"), Vector3.ZERO, MeshKit.PLASTIC, 14))
		g.append(MeshKit.ellip(Vector3(0, 0.44, 0.83), Vector3(0.24, 0.08, 0.2), Color("#E0601A"), Vector3.ZERO, MeshKit.PLASTIC, 14))
		for k in 4:
			g.append(MeshKit.cone(Vector3(-0.12 + k * 0.08, 0.5, 0.95), 0.025, 0.07, Color("#F4ECD2"), Vector3(180, 0, 0), MeshKit.PLASTIC))
		g.append(MeshKit.ellip(Vector3(-0.2, 0.75, 0.72), Vector3(0.1, 0.1, 0.05), Color("#FFFFFF"), Vector3.ZERO, MeshKit.MATTE, 10))
		g.append(MeshKit.ellip(Vector3(-0.2, 0.75, 0.76), Vector3(0.05, 0.05, 0.03), Color("#111111"), Vector3.ZERO, MeshKit.MATTE, 8))
		g.append(MeshKit.ellip(Vector3(0.2, 0.75, 0.72), Vector3(0.11, 0.11, 0.05), Color("#FF2A3A"), Vector3.ZERO, MeshKit.GLOW, 10))
		g.append(MeshKit.ellip(Vector3(0, 0.15, -0.85), Vector3(0.3, 0.25, 0.2), Color("#E8B42A"), Vector3(30, 0, 0), MeshKit.PLASTIC, 12))
		g.append(MeshKit.ellip(Vector3(0.45, 0.05, 0.1), Vector3(0.12, 0.12, 0.12), Color("#E8C95A"), Vector3.ZERO, MeshKit.COTTON, 10))
		duck_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	return duck_mesh


# ---- mirada del ojo amarillo (ventrílocuo)

## Enfoca al pelotón con un cono de luz amarilla que lo persigue despacio: quien se quede dentro
## GAZE_LOCK segundos se queda tieso como un muñeco de madera. Se esquiva moviéndose de lado.
const GAZE_TIME := [2.6, 2.8, 3.0, 3.2, 3.35]     # lo que dura la mirada
const GAZE_LOCK := [1.9, 1.7, 1.5, 1.4, 1.3]     # segundos dentro del cono antes del castigo
const GAZE_RAD := 1.9                       # radio del círculo en el suelo
const GAZE_SPEED := 2.5                     # m/s con los que el foco sigue al pelotón
const GAZE_K := 0.21                        # parte del pelotón que se queda de madera
var _gz: Dictionary = {}


func _gaze_start() -> void:
	_gaze_clear()
	_atk_n += 1
	var parts: Dictionary = boss["parts"]
	var head: Node3D = parts["head_at"] if parts.has("ia") else parts["neck"]
	var eye: Vector3 = (parts["eyes"] as Array)[1] if parts.has("ia") and not (parts["eyes"] as Array).is_empty() else Vector3(0.1, 0.2, 0.2)
	var glow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 12
	sm.rings = 6
	glow.mesh = sm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.albedo_color = Color(1.0, 0.85, 0.2)
	gm.disable_fog = true
	glow.material_override = gm
	glow.position = eye
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(glow)
	# haz de luz: un cono muy abierto que va del ojo al suelo
	var beam := MeshInstance3D.new()
	beam.mesh = MeshKit.cylinder(1.0, 1.0, 14)
	var bm := gm.duplicate()
	bm.albedo_color = Color(0.9, 0.72, 0.12, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(beam)
	# círculo en el suelo que avisa de dónde cae la mirada
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = GAZE_RAD
	cm.bottom_radius = GAZE_RAD
	cm.height = 0.04
	cm.radial_segments = 32
	ring.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.85, 0.2, 0.3)
	rm.no_depth_test = true
	rm.render_priority = 9
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	var light := SpotLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.3)
	light.spot_range = 36.0
	light.spot_angle = 14.0
	light.light_energy = 2.4
	level_root.add_child(light)
	_gz = {"owner": boss, "glow": glow, "beam": beam, "beam_m": bm, "ring": ring, "ring_m": rm,
		"light": light, "x": boss["pos"].x, "t": 0.0, "lock": 0.0, "hits": 0}
	boss["gz_t"] = 0.0
	sfx.play("ventri_mirada", -2.0, 1.0)
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.5)))
	if sp.x >= 0.0:
		hud.float_text("¡TE MIRA!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)


func _gaze_clear() -> void:
	if _gz.is_empty():
		return
	for key in ["glow", "beam", "ring", "light"]:
		var n: Variant = _gz[key]
		if is_instance_valid(n):
			(n as Node).queue_free()
	_gz = {}


## Devuelve true mientras dura (el ventrílocuo se queda clavado mirando)
func _step_gaze(delta: float) -> bool:
	if _gz.is_empty() or not is_same(_gz["owner"], boss) or boss["dead"]:
		if not _gz.is_empty():
			_gaze_clear()
		return false
	var gt: float = float(_gz["t"]) + delta
	_gz["t"] = gt
	boss["gz_t"] = gt
	if gt >= float(GAZE_TIME[_dl()]):
		_gaze_clear()
		boss["gz_t"] = -1.0
		boss["throw_cd"] = maxf(float(boss.get("throw_cd", 0.0)), 0.9)
		return false
	# el foco persigue al pelotón, pero despacio: se escapa moviéndose de lado
	var gx: float = float(_gz["x"])
	gx = move_toward(gx, clampf(squad_x, -TRACK_HALF + 0.6, TRACK_HALF - 0.6), GAZE_SPEED * delta)
	_gz["x"] = gx
	var c := Vector3(gx, 0.0, squad_z)
	var ring: Node3D = _gz["ring"]
	ring.position = Vector3(gx, 0.1, squad_z)
	var glow: Node3D = _gz["glow"]
	var from: Vector3 = glow.global_position
	glow.scale = Vector3.ONE * (0.85 + 0.2 * sin(t * 14.0))
	_beam_place(_gz["beam"], from, c + Vector3(0, 0.1, 0), 0.34)
	var light: SpotLight3D = _gz["light"]
	light.position = from
	light.look_at_from_position(from, c, Vector3.UP)
	# cuánto del pelotón está dentro del círculo
	var n: int = mini(count, offs.size())
	var inside: int = 0
	for k in n:
		var o: Vector3 = offs[k]
		if Vector2(squad_x + o.x - gx, o.z).length() < GAZE_RAD:
			inside += 1
	var caught: bool = n > 0 and float(inside) / float(n) > 0.25
	var lock: float = float(_gz["lock"])
	lock = maxf(lock + (delta if caught else -delta * 1.6), 0.0)
	_gz["lock"] = lock
	var u: float = clampf(lock / float(GAZE_LOCK[_dl()]), 0.0, 1.0)
	# el círculo pasa de amarillo a rojo según se completa el conjuro
	var col := Color(1.0, lerpf(0.85, 0.15, u), lerpf(0.2, 0.1, u), 0.25 + 0.3 * u + 0.08 * sin(t * 12.0))
	(_gz["ring_m"] as StandardMaterial3D).albedo_color = col
	(_gz["beam_m"] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.22 + 0.2 * u)
	light.light_energy = 2.2 + 2.0 * u
	if lock >= float(GAZE_LOCK[_dl()]):
		_gz["lock"] = 0.0
		_gz["hits"] = int(_gz["hits"]) + 1
		_gaze_hit(c)
	_animate_bear(boss, delta, 0.0)
	return true


## Los soldados que seguían dentro del cono se quedan tiesos de madera
func _gaze_hit(c: Vector3) -> void:
	var lost: int = _crush_in_circle(c, GAZE_RAD, GAZE_K * float(DIFF[_dl()]["eat"]))
	Fx.sparks(level_root, c + Vector3(0, 0.8, 0), Color("#FFD23F"), 22)
	Fx.confetti(level_root, c + Vector3(0, 0.6, 0), Color("#9A6A3A"), 18)
	Fx.smoke(level_root, c + Vector3(0, 0.3, 0), 8)
	sfx.play("ventri_mirada", 1.0, 1.35)
	sfx.play("thud", -1.0, 0.8, 0.1)
	shake = maxf(shake, 0.45)
	_vibrate(70)
	var sp: Vector2 = _screen(c + Vector3(0, 1.6, 0))
	if sp.x >= 0.0:
		if lost <= 0:
			hud.float_text("¡ESQUIVADO!", sp, Hud.C_CYAN, Hud.F_BODY, 70.0)
		else:
			hud.float_text(tr("¡DE MADERA! -%d") % lost, sp, Hud.C_LOSS, Hud.F_H2, 70.0)


# ---- caja sorpresa del payaso

func _jack_start() -> void:
	_atk_n += 1
	var c := Vector3(clampf(squad_x, -TRACK_HALF + 1.0, TRACK_HALF - 1.0), 0.0, squad_z)
	if eye_ring_mat == null:
		eye_ring_mat = ShaderMaterial.new()
		eye_ring_mat.shader = load("res://shaders/objetivo.gdshader")
		eye_ring_mat.render_priority = 10
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(JACK_RAD * 2.0, JACK_RAD * 2.0)
	ring.mesh = pm
	ring.material_override = eye_ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level_root.add_child(ring)
	ring.position = Vector3(c.x, 0.08, c.z)
	jacks.append({"id": _atk_n, "c": c, "ring": ring, "t": 0.0, "warn": float(JACK_WARN[_dl()]), "node": null, "hit": false})
	boss["lunge"] = 0.5
	sfx.play("growl2", -2.0, 1.5, 0.2)
	var sp: Vector2 = _head_screen(boss, float(boss.get("head_h", 2.4)))
	if sp.x >= 0.0:
		hud.float_text("¡SORPRESA!", sp + Vector2(0, 80), Hud.C_LOSS, Hud.F_H2)


func _jack_meshes() -> void:
	if jack_box_mesh != null:
		return
	var box := []
	box.append(MeshKit.part(MeshKit.box(Vector3(1.6, 1.2, 1.6)), Vector3(0, 0.6, 0), Color("#E53935"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	for sx in [-1.0, 1.0]:
		box.append(MeshKit.part(MeshKit.box(Vector3(0.06, 1.22, 1.62)), Vector3(sx * 0.4, 0.6, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	box.append(MeshKit.part(MeshKit.box(Vector3(1.7, 0.12, 1.7)), Vector3(0, 1.22, 0), Color("#2B56C9"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	box.append(MeshKit.part(MeshKit.box(Vector3(1.6, 0.08, 1.6)), Vector3(0, 1.3, -0.8), Color("#2B56C9"), Vector3.ONE, Vector3(-70, 0, 0), MeshKit.PLASTIC))
	jack_box_mesh = MeshKit.merge([[box, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	var hd := []
	# muelle de espiras y cabeza de payaso con gorro de bufón y nariz roja
	for k in 7:
		hd.append(MeshKit.part(MeshKit.cylinder(0.32, 0.08, 14), Vector3(0, 0.15 + k * 0.25, 0), Color("#C9CED8"), Vector3.ONE, Vector3(0, 0, 8 if k % 2 == 0 else -8), MeshKit.PLASTIC))
	hd.append(MeshKit.ellip(Vector3(0, 2.25, 0), Vector3(0.55, 0.6, 0.55), Color("#F1E3CF"), Vector3.ZERO, MeshKit.MATTE, 18))
	hd.append(MeshKit.ellip(Vector3(0, 2.2, 0.55), Vector3(0.13, 0.13, 0.13), Color("#E53935"), Vector3.ZERO, MeshKit.PLASTIC, 12))
	for sx in [-1.0, 1.0]:
		hd.append(MeshKit.ellip(Vector3(sx * 0.2, 2.42, 0.46), Vector3(0.12, 0.13, 0.06), Color("#FFFFFF"), Vector3.ZERO, MeshKit.MATTE, 12))
		hd.append(MeshKit.ellip(Vector3(sx * 0.2, 2.42, 0.51), Vector3(0.07, 0.07, 0.03), Color("#FF2A3A"), Vector3.ZERO, MeshKit.GLOW, 10))
		hd.append(MeshKit.cone(Vector3(sx * 0.32, 2.85, 0), 0.25, 0.75, Color("#E53935") if sx < 0 else Color("#2B56C9"), Vector3(0, 0, sx * -40), MeshKit.MATTE))
		hd.append(MeshKit.ellip(Vector3(sx * 0.62, 3.1, 0), Vector3(0.11, 0.11, 0.11), Color("#FFD23F"), Vector3.ZERO, MeshKit.PLASTIC, 10))
	hd.append(MeshKit.ellip(Vector3(0, 1.98, 0.42), Vector3(0.32, 0.12, 0.1), Color("#3A0614"), Vector3.ZERO, MeshKit.MATTE, 14))
	for k in 6:
		hd.append(MeshKit.cone(Vector3(-0.22 + k * 0.088, 2.06, 0.5), 0.035, 0.11, Color("#F4ECD2"), Vector3(180, 0, 0), MeshKit.PLASTIC))
	jack_head_mesh = MeshKit.merge([[hd, MeshKit.PLASTIC, MeshKit.toy_mat()]])


func _step_jacks(delta: float) -> void:
	var i: int = jacks.size() - 1
	while i >= 0:
		var j: Dictionary = jacks[i]
		var jt: float = float(j["t"]) + delta
		j["t"] = jt
		var warn: float = j["warn"]
		var c: Vector3 = j["c"]
		if jt < warn:
			(j["ring"] as Node3D).scale = Vector3.ONE * (1.0 + sin(t * 16.0) * 0.05)
		elif j["node"] == null:
			# ¡sale de golpe! la caja brota del suelo y el muelle dispara la cabeza
			_jack_meshes()
			(j["ring"] as Node3D).queue_free()
			j["ring"] = null
			var root := Node3D.new()
			level_root.add_child(root)
			root.position = c
			var bx := MeshInstance3D.new()
			bx.mesh = jack_box_mesh
			root.add_child(bx)
			var hd := MeshInstance3D.new()
			hd.mesh = jack_head_mesh
			root.add_child(hd)
			j["node"] = root
			j["head"] = hd
			Fx.confetti(level_root, c + Vector3(0, 1.5, 0), Color("#FFD23F"), 30, 1.2)
			Fx.smoke(level_root, c + Vector3(0, 0.3, 0), 10)
			sfx.play("pop", 6.0, 0.7)
			sfx.play("boom", 0.0, 1.2)
			shake = max(shake, 0.5)
			if not bool(j["hit"]):
				j["hit"] = true
				var lost: int = 0
				if state == State.RUN or state == State.BOSS:
					lost = _crush_in_circle(c, JACK_RAD, float(DIFF[_dl()]["sky_hit"]) * 1.15)
				var sp: Vector2 = _screen(c + Vector3(0, 2.0, 0))
				if sp.x >= 0.0:
					hud.float_text("¡ESQUIVADO!" if lost == 0 else tr("¡SORPRESA! -%d") % lost, sp, Hud.C_CYAN if lost == 0 else Hud.C_LOSS, Hud.F_H2, 70.0)
		else:
			# el muelle se estira con rebote y luego todo se hunde en el suelo
			var u: float = jt - warn
			var root2: Node3D = j["node"]
			var hd2: Node3D = j["head"]
			var spring: float = 1.0 + 0.35 * exp(-u * 4.0) * sin(u * 22.0)
			hd2.scale = Vector3(1.0, spring, 1.0)
			hd2.rotation.z = sin(u * 9.0) * 0.25 * exp(-u * 2.0)
			root2.scale = Vector3.ONE * minf(u * 8.0, 1.0) * 1.9
			if u > 1.4:
				root2.position.y = -(u - 1.4) * 9.0
			if u > 2.0:
				root2.queue_free()
				jacks.remove_at(i)
		i -= 1


# ---- globos bomba del payaso

func _cbomb_launch(k: int) -> void:
	if cbomb_mesh == null:
		var g := []
		g.append(MeshKit.ellip(Vector3(0, 0.75, 0), Vector3(0.62, 0.75, 0.62), Color("#E53935"), Vector3.ZERO, MeshKit.PLASTIC, 20))
		g.append(MeshKit.cone(Vector3(0, -0.05, 0), 0.12, 0.2, Color("#B71C1C"), Vector3.ZERO, MeshKit.PLASTIC))
		g.append(MeshKit.part(MeshKit.capsule(0.015, 1.3), Vector3(0, -0.75, 0), Color("#F4F4F4"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		# la bomba que cuelga, con la mecha encendida
		g.append(MeshKit.ellip(Vector3(0, -1.55, 0), Vector3(0.34, 0.34, 0.34), Color("#22232A"), Vector3.ZERO, MeshKit.PLASTIC, 16))
		g.append(MeshKit.part(MeshKit.cylinder(0.04, 0.2, 6), Vector3(0, -1.15, 0), Color("#C9A26B"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		g.append(MeshKit.ellip(Vector3(0, -1.05, 0), Vector3(0.07, 0.07, 0.07), Color("#FFB03A"), Vector3.ZERO, MeshKit.GLOW, 8))
		g.append(MeshKit.ellip(Vector3(0.18, 1.1, 0.5), Vector3(0.12, 0.18, 0.06), Color("#FFFFFF"), Vector3.ZERO, MeshKit.GLOW, 10))
		cbomb_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	var n: int = 2 if _dl() < 2 else 3
	var lane: float = clamp(squad_x + (float(k) - float(n - 1) * 0.5) * 2.2 + rng.randf_range(-0.4, 0.4), -TRACK_HALF + 1.0, TRACK_HALF - 1.0)
	var node := MeshInstance3D.new()
	node.mesh = cbomb_mesh
	node.scale = Vector3.ONE * 1.25
	level_root.add_child(node)
	var p0 := level_root.to_local(_ranged_origin("globo", k)) + Vector3.UP * 1.1
	node.position = p0
	var hp: float = max(dps() * 0.35, 4.0)
	cbombs.append({"node": node, "from": p0, "x": lane, "pos": Vector3(p0.x, 0.0, p0.z), "t": 0.0,
		"dur": float(CBOMB_TIME[_dl()]) + float(k) * 0.35, "hp": hp, "max": hp, "r": 1.0, "dead": false, "big": false,
		"cbomb": true, "squash": 0.0, "flash": 0.0, "color": Color("#E53935"), "id": _atk_n * 10 + k})
	boss["lunge"] = 0.4
	sfx.play("pop", -4.0, 1.6, 0.2)


func _step_cbombs(delta: float) -> void:
	var i: int = cbombs.size() - 1
	while i >= 0:
		var b: Dictionary = cbombs[i]
		var node: Node3D = b["node"]
		if b["dead"]:
			node.queue_free()
			cbombs.remove_at(i)
			i -= 1
			continue
		b["t"] = float(b["t"]) + delta
		var u: float = clamp(float(b["t"]) / float(b["dur"]), 0.0, 1.0)
		var a: Vector3 = b["from"]
		var to := Vector3(float(b["x"]), 2.2, squad_z)
		var p: Vector3 = a.lerp(to, u)
		p.x += sin(float(b["t"]) * 2.1 + float(b["id"])) * 0.4 * (1.0 - u) * smoothstep(0.0, 0.12, u)
		p.y = lerp(a.y, to.y, u) + sin(float(b["t"]) * 3.0) * 0.15
		node.position = p
		node.rotation.z = sin(float(b["t"]) * 1.7) * 0.15
		b["pos"] = Vector3(p.x, 0.0, p.z)
		var fl: float = max(float(b["flash"]) - delta * 8.0, 0.0)
		b["flash"] = fl
		if u >= 1.0:
			# llega: explota encima del pelotón
			b["dead"] = true
			var c := Vector3(p.x, 0.0, squad_z)
			Fx.sparks(level_root, c + Vector3(0, 1.0, 0), Color("#FFB03A"), 30)
			Fx.smoke(level_root, c + Vector3(0, 0.6, 0), 14)
			sfx.play("boom", 4.0, 0.9)
			shake = max(shake, 0.5)
			var lost: int = _crush_in_circle(c, CBOMB_RAD, float(DIFF[_dl()]["sky_hit"]))
			var sp: Vector2 = _screen(c + Vector3(0, 2.0, 0))
			if sp.x >= 0.0 and lost > 0:
				hud.float_text(tr("¡BUM! -%d") % lost, sp, Hud.C_LOSS, Hud.F_H2, 70.0)
		i -= 1


## A tiros: el globo revienta y la bomba cae lejos del pelotón sin hacer daño
func _pop_cbomb(b: Dictionary) -> void:
	if b["dead"]:
		return
	b["dead"] = true
	var p: Vector3 = (b["node"] as Node3D).position
	fx.emit(p + Vector3(0, 0.9, 0), Fx.K_CONFETTI, [Color(2.4, 0.5, 0.4), Color(2.4, 2.2, 0.4), Color(0.5, 1.2, 2.6)], 30, 3.0, 8.0, 1.0, -8.0, 0.3, 1.2, 1.0)
	Fx.sparks(level_root, p, Color("#FFE23B"), 16)
	sfx.play("pop", 4.0, 0.9)
	kills += 1


func _nut_mesh() -> ArrayMesh:
	if nut_mesh == null:
		var g := []
		g.append(MeshKit.ellip(Vector3.ZERO, Vector3(0.95, 0.85, 0.85), Color("#9A6A3A"), Vector3.ZERO, MeshKit.MATTE, 20))
		# la cresta de la nuez y sus surcos
		g.append(MeshKit.part(MeshKit.cylinder(0.9, 0.07, 24), Vector3.ZERO, Color("#6E4626"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
		for k in 6:
			var a: float = float(k) * 30.0 - 75.0
			g.append(MeshKit.part(MeshKit.cylinder(0.84, 0.035, 20), Vector3(0, 0, 0), Color("#7A5030"), Vector3(1, 1, 0.98), Vector3(a, 0, 90), MeshKit.MATTE))
		g.append(MeshKit.cone(Vector3(0.95, 0, 0), 0.12, 0.2, Color("#5A3820"), Vector3(0, 0, -90), MeshKit.MATTE))
		nut_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	return nut_mesh


func _bolt_mesh() -> ArrayMesh:
	if bolt_mesh == null:
		var g := []
		# tuerca hexagonal con su agujero oscuro y un muelle saliendo
		g.append(MeshKit.part(MeshKit.cylinder(0.7, 0.32, 6), Vector3.ZERO, Color("#FFC93B"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.PLASTIC))
		g.append(MeshKit.part(MeshKit.cylinder(0.3, 0.34, 14), Vector3.ZERO, Color("#2A2D33"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
		g.append(MeshKit.part(MeshKit.cylinder(0.72, 0.06, 6), Vector3(0, 0, 0.13), Color("#8C5A2B"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
		bolt_mesh = MeshKit.merge([[g, MeshKit.PLASTIC, MeshKit.toy_mat()]])
	return bolt_mesh

func _record_training(k: String, data: Dictionary, skill: int) -> void:
	Service.training(self,k,data,skill)
