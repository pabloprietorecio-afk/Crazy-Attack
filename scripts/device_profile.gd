class_name DeviceProfile
extends RefCounted
## Potencia del dispositivo, para adaptar los gráficos de Toy Soldier Z sin preguntar (15/12/2026:
## misma detección que A Chess Way tras la reseña de un Vivo gama baja). Solo se clasifica Android:
## en PC y web se asume gama alta, porque ahí el 3D no ha dado problemas y un falso positivo
## empeoraría la experiencia sin motivo.
##
## Criterio (puntos; gama baja desde 2): RAM física ≤ 3,5 GB suma 2 (los gama baja de 2-3 GB son
## los que sufren con Godot), ≤ 4,5 GB suma 1; ≤ 4 núcleos suma 1; GPU conocida débil suma 2
## (PowerVR GE8xxx, Mali-T, Adreno 5xx/610/612, Mali-G52/G57 de gama de entrada). Es heurístico:
## Godot no expone el SoC ni la frecuencia, y el nombre de GPU puede venir vacío en algunos
## Android; por eso ningún dato suelto de 1 punto clasifica solo, y el jugador puede forzar
## Gráficos ALTOS tras el aviso de Opciones.

const LOW_SCORE := 2
const WEAK_GPU := ["powervr ge8", "powervr rogue ge8", "mali-t", "adreno (tm) 5", "adreno 5", "adreno (tm) 610",
	"adreno (tm) 612", "mali-g52", "mali-g57"]
## Escala 3D inicial en gama baja con NORMALES y techo del adaptador en NORMALES.
const LOW_INITIAL_SCALE := 0.65
const NORMAL_CEILING := 0.8
const MIN_SCALE := 0.55


## Clasificación pura, para poder probarla sin un móvil: devuelve {low, score, reasons}.
static func classify(os_name: String, cores: int, ram_mb: int, gpu: String) -> Dictionary:
	var score := 0
	var reasons: Array[String] = []
	if os_name != "Android":
		return {"low": false, "score": 0, "reasons": reasons}
	if ram_mb > 0 and ram_mb <= 3584:
		score += 2
		reasons.append("ram<=3.5GB")
	elif ram_mb > 0 and ram_mb <= 4608:
		score += 1
		reasons.append("ram<=4.5GB")
	if cores > 0 and cores <= 4:
		score += 1
		reasons.append("cores<=4")
	var g := gpu.to_lower()
	for weak: String in WEAK_GPU:
		if g.contains(weak):
			score += 2
			reasons.append("gpu:" + weak)
			break
	return {"low": score >= LOW_SCORE, "score": score, "reasons": reasons}


## Lo que este dispositivo dice de sí mismo. La RAM física sale de OS.get_memory_info() (en bytes);
## si la plataforma no la da, queda 0 y no suma ni resta.
static func detect() -> Dictionary:
	var ram_mb := 0
	var mem: Dictionary = OS.get_memory_info()
	if mem.has("physical"):
		ram_mb = int(int(mem["physical"]) / 1048576)
	var gpu := RenderingServer.get_video_adapter_name()
	var out := classify(OS.get_name(), OS.get_processor_count(), ram_mb, gpu)
	out["os"] = OS.get_name()
	out["model"] = OS.get_model_name()
	out["cores"] = OS.get_processor_count()
	out["ram_mb"] = ram_mb
	out["gpu"] = gpu
	return out


## ¿Toca el recorte de gama baja? Solo con NORMALES: si el jugador fuerza ALTOS se respeta.
static func low_cut(low_end: bool, gfx_high: bool) -> bool:
	return low_end and not gfx_high


## Gráficos por defecto: la elección guardada manda siempre; sin elección, gama baja arranca en
## NORMALES y el resto en ALTOS (como hasta ahora).
static func default_gfx_high(low_end: bool, has_saved: bool, saved: bool) -> bool:
	return saved if has_saved else not low_end


## Los guardados antiguos no distinguían ALTOS por defecto de una elección explícita.
static func should_offer_normals(low_end: bool, config: ConfigFile) -> bool:
	return low_end and bool(config.get_value("s", "gfx_high", false)) \
		and not bool(config.get_value("s", "gfx_low_warned", false)) \
		and bool(config.get_value("s", "offer_normal_graphics", true))


## Techo de la resolución dinámica según el ajuste elegido.
static func scale_ceiling(gfx_high: bool) -> float:
	return 1.0 if gfx_high else NORMAL_CEILING


## Escala 3D con la que arranca la partida. Sin escala aprendida: 0,65 en gama baja con
## NORMALES, 0,70 en móvil modesto (≤4 núcleos o gl_compatibility, como hasta ahora) y el techo
## en el resto. Con escala aprendida de sesiones anteriores se arranca desde ella, acotada
## entre MIN_SCALE y el techo del ajuste actual.
static func initial_scale(low_end: bool, gfx_high: bool, modest: bool, saved_scale: float) -> float:
	if saved_scale > 0.0:
		return clampf(saved_scale, MIN_SCALE, scale_ceiling(gfx_high))
	if low_cut(low_end, gfx_high):
		return LOW_INITIAL_SCALE
	if modest:
		return 0.70
	return scale_ceiling(gfx_high)
