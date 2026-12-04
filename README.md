# ServiLink

Aplicación Flutter para Android y Web que conecta clientes con profesionales independientes.

## Configuración

La migración en `supabase/migrations/` crea perfiles, categorías, servicios y solicitudes con RLS. Ya está aplicada en el proyecto ServiLink. Para preparar una base nueva, aplica la migración una sola vez.

En el espacio de trabajo configurado, ejecuta `flutter run -d chrome --dart-define-from-file=.servilink.local.json`. Ese archivo local contiene la URL y la clave publicable, y está excluido de Git.

Para configurar otra copia del proyecto, usa la clave publicable del panel Supabase y ejecuta estos comandos en PowerShell desde la raíz:

```powershell
$servilinkKey = 'PEGA_LA_CLAVE_PUBLICABLE'
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define=SUPABASE_URL=https://ijhzxcwseoyaztnngueu.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=$servilinkKey
```

Usa `flutter devices` para obtener el ID del dispositivo Android y sustitúyelo por `chrome`. En Web, la geolocalización requiere HTTPS o localhost. Si la confirmación de correo está activada en Supabase, confirma la dirección antes de iniciar sesión y configura la URL de la aplicación en Auth.

El mapa consulta teselas de OpenStreetMap para la zona visible y muestra la atribución. Usa los controles del mapa para acercarte, alejarte y, con permiso del dispositivo, centrarte en tu ubicación. Para cambiar de proveedor compatible puedes definir `OSM_TILE_URL` al compilar.

En Windows, compila Android desde una ruta sin caracteres acentuados si Gradle rechaza la ruta del proyecto. Para generar un APK conectado, usa `flutter build apk --debug` con los mismos dos argumentos `--dart-define`.

## Prueba funcional

1. Crea dos cuentas y completa ambos perfiles.
2. Con una cuenta publica un servicio con categoría y ubicación. Prueba editarlo.
3. Con la otra cuenta búscalo, abre el marcador y envía una solicitud.
4. Verifica que el profesional puede aceptarla y completarla. Crea otra para probar el rechazo.
5. Verifica que el cliente ve el estado y que terceros no pueden acceder a la solicitud.
6. Prueba la ubicación actual y la denegación de permisos en Android y Web.

Una publicación con solicitudes asociadas se conserva para mantener el historial. Las coordenadas de una publicación son visibles a las cuentas autenticadas. El correo de inicio de sesión no forma parte del perfil público.

## Trazabilidad y resultados de prueba

Verificación del 3 de diciembre de 2026. Las pruebas de interfaz automatizadas usan datos controlados. Las pruebas Web de extremo a extremo usan dos cuentas en Supabase y el servicio ficticio «Prueba técnica ServiLink».

| ID | Requisito | Evidencia y resultado |
| --- | --- | --- |
| AUTH-01 | Registro e inicio de sesión | Dos cuentas con sesión activa en Web. La suite Flutter comprueba el cambio de formulario y el rechazo local de correo inválido y contraseña corta. La confirmación de correo del proyecto está desactivada para las pruebas. |
| PERF-01 | Crear y editar el perfil propio | La suite SQL comprueba alta repetible, edición propia y bloqueo de edición ajena. |
| SERV-01 | Publicar un servicio con categoría y ubicación | Guardado en Web, visible en Mis servicios y en el mapa. |
| SERV-02 | Editar y eliminar un servicio propio | La suite SQL verifica edición, borrado sin solicitudes y bloqueo cuando hay historial. También verifica que el cliente no puede editar ni eliminar la publicación ajena. Flutter prueba el mensaje que explica la restricción de historial. |
| CAT-01 | Buscar por nombre, filtrar por categoría y abrir el detalle | La suite Flutter verifica búsqueda, combinación de criterios, restablecimiento de filtros, resultados vacíos y apertura de la ficha. |
| MAP-01 | Cargar OpenStreetMap, seleccionar un punto y abrir su marcador | Verificado en Web sobre Cochabamba. El marcador guardado abrió la ficha del servicio correcto. |
| MAP-02 | Ubicación actual y manejo del permiso | En Android 15, el usuario confirmó que «Mi ubicación» mostró correctamente su posición después de conceder el permiso. Quedan pendientes la ubicación real en Web y la denegación explícita del permiso en ambas plataformas. |
| SOL-01 | Enviar, recibir y aceptar una solicitud | Verificado en Web con ambas cuentas. El cliente vio el estado Aceptada al actualizar. |
| SOL-02 | Completar o rechazar y consultar los estados finales | Verificado en Web. Se completó la solicitud aceptada, se rechazó una segunda solicitud y el cliente vio ambos estados al actualizar. |
| SEG-01 | Aislar las solicitudes y restringir las transiciones | La suite SQL verifica que un tercero no puede leer solicitudes ajenas, que el cliente no puede cambiar su estado, que se bloquean las transiciones inválidas y que el catálogo requiere sesión. |
| PLAT-01 | Adaptación y compilación Web y Android | El acceso se prueba a 390 px y se revisó en navegador. Web y APK de depuración compilan. El APK se instaló por USB en un NIC-LX3 con Android 15. ADB confirmó el arranque en frío y la actividad principal en primer plano. |

Para repetir las pruebas Flutter ejecuta `flutter analyze` y `flutter test`. Para repetir las pruebas de datos, ejecuta [flujo_servilink.sql](supabase/tests/flujo_servilink.sql) como administrador en una base de desarrollo con la migración aplicada. El script usa roles anon y authenticated y revierte sus datos con `ROLLBACK`.

Las dos solicitudes ficticias creadas desde la aplicación quedan asociadas al servicio de prueba para poder consultar su historial.
