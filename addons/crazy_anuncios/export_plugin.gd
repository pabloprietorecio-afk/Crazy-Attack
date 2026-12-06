@tool
extends EditorPlugin
## Mete en el APK/AAB (solo con exportación Gradle) el plugin de anuncios, sus dependencias de
## Google y el ID de la app de AdMob, que se lee de Ajustes del proyecto > monetizacion/admob_app_id.

var export_plugin: AnunciosExportPlugin


func _enter_tree() -> void:
	export_plugin = AnunciosExportPlugin.new()
	add_export_plugin(export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null


class AnunciosExportPlugin extends EditorExportPlugin:
	const AAR := "crazy_anuncios/bin/CrazyAnuncios-release.aar"
	# las mismas versiones que android_plugins/anuncios/build.gradle.kts
	const DEPS := ["com.google.android.gms:play-services-ads:25.5.0", "com.google.android.ump:user-messaging-platform:4.0.0"]
	# ID de app de PRUEBA de Google (con él solo salen anuncios de prueba)
	const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"

	func _get_name() -> String:
		return "CrazyAnuncios"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _has_aar() -> bool:
		return FileAccess.file_exists("res://addons/" + AAR)

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR]) if _has_aar() else PackedStringArray()

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPS) if _has_aar() else PackedStringArray()

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		if not _has_aar():
			return ""
		var app_id: String = str(ProjectSettings.get_setting("monetizacion/admob_app_id", ""))
		if app_id == "":
			app_id = TEST_APP_ID
		return "<meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"%s\"/>\n" % app_id
