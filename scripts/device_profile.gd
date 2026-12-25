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
	var native := hardware_plugin()
	if native != null and native.has_method("deviceRamMb"):
		var native_ram := int(native.call("deviceRamMb"))
		if native_ram > 0:
			ram_mb = native_ram
	var out := classify(OS.get_name(), OS.get_processor_count(), ram_mb, gpu)
	out["os"] = OS.get_name()
	out["model"] = OS.get_model_name()
	out["cores"] = OS.get_processor_count()
	out["ram_mb"] = ram_mb
	out["gpu"] = gpu
	if native != null and native.has_method("isLowRamDevice") and bool(native.call("isLowRamDevice")):
		out["low"] = true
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

## Mismo presupuesto conservador que A Tank Story 0.2.101. No se toca el motor
## gráfico del dispositivo: la compatibilidad de otro juego no demuestra un fallo aquí.
const TIER_LOW := 0
const TIER_MEDIUM := 1
const TIER_UPPER := 2
const TIER_HIGH := 3

static func performance_tier(os_name: String, cores: int, ram_mb: int, gpu: String, compatibility: bool = false) -> int:
	if os_name != "Android":
		return TIER_HIGH
	if compatibility or (cores > 0 and cores <= 4) or (ram_mb > 0 and ram_mb < 3500):
		return TIER_LOW
	var name := gpu.to_lower().replace("(tm)", "").replace("(r)", "").replace("  ", " ").replace("mali ", "mali-")
	for weak in WEAK_GPU + ["adreno 505", "adreno 506", "adreno 509", "adreno 510", "adreno 610", "adreno 612", "adreno 613", "adreno 616", "adreno 618", "adreno 619", "adreno 710", "mali-g31", "mali-g51", "powervr"]:
		if name.contains(weak):
			return TIER_LOW
	if ram_mb < 5500 or cores < 7:
		return TIER_MEDIUM
	for fast in ["adreno 730", "adreno 740", "adreno 750", "adreno 830", "adreno 840", "immortalis-g715", "immortalis-g720", "immortalis-g925", "immortalis-g1"]:
		if name.contains(fast):
			return TIER_HIGH
	for upper in ["adreno 640", "adreno 650", "adreno 660", "adreno 720", "adreno 725", "adreno 732", "mali-g68", "mali-g77", "mali-g78", "mali-g610", "mali-g710", "mali-g715", "mali-g720"]:
		if name.contains(upper):
			return TIER_UPPER
	return TIER_MEDIUM

static func target_fps(tier: int, refresh: float) -> int:
	if tier == TIER_HIGH:
		return 60
	return 45 if tier == TIER_UPPER and absf(refresh - 90.0) < 3.0 else 30

static func mobile_initial_scale(tier: int, high: bool, learned: float) -> float:
	var budget: float = [0.65, 0.80, 0.90, 1.0][clampi(tier, TIER_LOW, TIER_HIGH)]
	return clampf(learned if learned > 0.0 else budget, MIN_SCALE, minf(scale_ceiling(high), budget))

## Una sola política para arranque, cambios de ajustes y reducción durante la misión.
static func render_budget(scale: float, high: bool, cut: bool) -> Dictionary:
	var detail := high and scale >= 0.75
	return {
		"msaa": Viewport.MSAA_DISABLED if cut or scale < 0.75 else (Viewport.MSAA_4X if high and scale >= 0.95 else Viewport.MSAA_2X),
		"detail": detail,
		"shadows": not cut and scale >= 0.65,
		"glow": not cut and scale >= 0.75,
		"lod": 2.0 if scale < 0.75 else 1.0,
		"shadow_distance": lerpf(20.0, 32.0, inverse_lerp(MIN_SCALE, 1.0, scale)),
		"particles": 1.0 if scale >= 0.95 and not cut else (0.55 if scale >= 0.75 and not cut else 0.3)
	}


static func hardware_plugin() -> Object:
	if OS.get_name() == "Android" and Engine.has_singleton("ToyGames"):
		return Engine.get_singleton("ToyGames")
	return null


static func pressure() -> Dictionary:
	var native := hardware_plugin()
	return {
		"thermal": int(native.call("thermalStatus")) if native != null and native.has_method("thermalStatus") else -1,
		"memory": bool(native.call("isMemoryPressure")) if native != null and native.has_method("isMemoryPressure") else false
	}


## No elevamos detalle por enfriarse en mitad de la partida. Solo impone un techo.
static func pressure_scale(scale: float, thermal: int, memory: bool) -> float:
	if memory or thermal >= 4:
		return minf(scale, MIN_SCALE)
	if thermal >= 3:
		return minf(scale, 0.65)
	return scale
