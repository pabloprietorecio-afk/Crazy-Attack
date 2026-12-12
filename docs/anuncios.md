# Publicidad de Toy Soldier Z

La base es A Chess Way 481 (d7191797e7e9f06b7fec9a224c7ddc3d80beb473). El flujo build-apk.yml instala Poing Studios 5.1.0 y verifica el commit y SHA-256 de la plantilla Android antes de activar el puente. Los tres identificadores de data/ads.json corresponden a Toy Soldier Z en Android.

Monetizacion mantiene el intersticial al salir del resultado cada tres misiones desde la tercera, separado al menos 120 segundos del último anuncio y desactivado tras una compra. Se conservan las recompensas voluntarias y el límite de doce diarias salvo entrenamientos. El combate bloquea ambos formatos. El rescate se ofrece con el combate detenido. Solo se entrega al cerrar con confirmación de recompensa.

La audiencia declarada en Play comienza en 13 años. El límite de contenido es T. Antes de inicializar AdMob se consulta UMP y se aplican las restricciones de la versión 481. Las opciones de privacidad se ofrecen en la tienda de botones cuando UMP lo requiere.

## Validación

Ejecutar godot --headless --import y luego godot --headless -s tests/test_ads.gd y godot --headless -s tests/anuncios_mision.gd. El flujo ejecuta tools/test_ads_bridge.gd tras instalar Poing y tools/check_mediation.py sobre cada binario. La firma de subida solo se utiliza en main.

Antes de considerar operativa cada red, verificar sus dos ubicaciones y asignaciones, estado de puja, mensaje europeo, política, ficha de datos y app-ads.txt. En un dispositivo de prueba registrado, usar Ad Inspector por fuente y formato. Comprobar la vuelta desde un vídeo cancelado y completado y el comportamiento sin red. Contrastar las impresiones con informes de cada red sin generar tráfico propio en anuncios reales.
