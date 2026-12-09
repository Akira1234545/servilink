# ServiLink

**Entrega final.** [Aplicación web](https://akira1234545.github.io/servilink/?v=901ffd597b90), [documentación técnica](docs/Documentacion-final.md), [presentación](docs/ServiLink-Presentacion-final.pdf) y [tablero de Trello](https://trello.com/b/fklFYf26/servilink-desarrollo).

Aplicación Flutter para Android y Web que conecta clientes con profesionales independientes.

## Configuración

La navegación principal usa `go_router` para Explorar, Mapa, Mis servicios, Solicitudes, Calendario y Perfil. El panel de actividad recupera las últimas fichas consultadas de una base Sembast por dispositivo. En web se guarda en IndexedDB y en Android se guarda en un archivo de datos de la aplicación. Supabase conserva el catálogo, los expedientes y los favoritos sincronizados.

Para usar Cloudinary con fotos nuevas, agrega `CLOUDINARY_CLOUD_NAME` y `CLOUDINARY_UPLOAD_PRESET` a `.servilink.local.json`. Usa el nombre público del entorno y un preset unsigned de imágenes configurado para la demo. El API Secret debe quedarse fuera del cliente y del repositorio. Con ambas variables vacías, el portafolio sigue usando Supabase Storage.

Las migraciones en `supabase/migrations/` crean y amplían perfiles, categorías, servicios y solicitudes con RLS. Aplícalas en orden de fecha. La migración `servilink_service_pages` añade características, enlaces de fotos e historial de solicitudes. Aplícala antes de guardar una publicación con esta versión.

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

## Calendario

El proveedor propone un horario desde Calendario o Solicitudes. El cliente confirma o pide otro horario en **Solicitudes → Enviadas**. Al reprogramar, se conserva la cita anterior hasta confirmar la propuesta nueva. Después de iniciar el trabajo, el proveedor registra la entrega y el cliente la confirma o solicita ajustes. Las acciones quedan fechadas en el historial de la solicitud.

En **Perfil → Disponibilidad**, el proveedor puede guardar una franja de atención por día de la semana y bloquear fechas concretas. Las reglas usan la hora de Bolivia y se verifican al proponer y al confirmar una cita. Los bloqueos se aplican a las citas futuras que aún no están confirmadas.

Después de confirmar una entrega, el cliente puede publicar o actualizar su reseña desde **Solicitudes → Enviadas**. La ficha muestra las reseñas y el promedio del servicio. Cada solicitud admite una sola reseña.

## Actividad y favoritos

La barra superior abre el **Panel de actividad** y **Notificaciones**. El panel muestra solicitudes recibidas y enviadas, citas de hoy y publicaciones fuera del catálogo. Los favoritos aparecen allí después de guardarlos con el corazón de la ficha. La bandeja muestra novedades de solicitudes, cotizaciones, mensajes, citas y entregas, y cada aviso lleva a la solicitud correspondiente. Pulsa **Actualizar** para consultar novedades de la otra cuenta.

La pestaña **Calendario** muestra los servicios con fecha acordada, tanto como cliente como proveedor. Las solicitudes aceptadas sin cita aparecen en **Por programar**. El proveedor puede fijar o cambiar una fecha futura desde la agenda o desde **Solicitudes → Recibidas**. Aplica la migración `20261207000017_servilink_calendar.sql` para guardar las citas en Supabase.

## Portafolio y mapa

En **Mis servicios → Editar publicación**, el portafolio admite hasta cinco fotos JPEG, PNG o WebP de hasta 5 MB cada una, además de enlaces HTTPS. Puedes ordenar las fotos para elegir la portada. Quitar una foto la retira de la ficha. Las fotos que se suben a Storage tienen un enlace público, así que deben ser propias o autorizadas para el catálogo.

En **Mapa**, la búsqueda acepta el nombre o la zona. El botón de filtros permite elegir categoría y modalidad, y aplica los mismos criterios a la lista y a los marcadores.

## Directorio de Cochabamba

En **Explorar** se muestran fichas de referencia con el negocio, sus servicios publicados, la dirección, el horario y un enlace al contacto oficial. Las fuentes son [Nilenium](https://nilenium.net/services/itsupport/), [SpartanTech](https://spartantech.store/?page_id=941) y [SoporteBo](https://www.sboti.net/#contacto). Las fichas del directorio abren el sitio del negocio. Las solicitudes se tramitan en ServiLink cuando el proveedor publica el servicio desde su propia cuenta.

## Trazabilidad y resultados de prueba

Verificación del 3 de diciembre de 2026. Las pruebas de interfaz automatizadas usan datos controlados. Las pruebas Web de extremo a extremo usan dos cuentas en Supabase y el servicio ficticio «Prueba técnica ServiLink».

| ID | Requisito | Evidencia y resultado |
| --- | --- | --- |
| AUTH-01 | Registro e inicio de sesión | Dos cuentas con sesión activa en Web. La suite Flutter comprueba el cambio de formulario y el rechazo local de correo inválido y contraseña corta. La confirmación de correo del proyecto está desactivada para las pruebas. |
| PERF-01 | Crear y editar el perfil propio | La suite SQL comprueba alta repetible, edición propia y bloqueo de edición ajena. |
| SERV-01 | Publicar un servicio con categoría y ubicación | Guardado en Web, visible en Mis servicios y en el mapa. |
| SERV-02 | Editar y eliminar un servicio propio | La suite SQL verifica edición, borrado sin solicitudes y bloqueo cuando hay historial. También verifica que el cliente no puede editar ni eliminar la publicación ajena. Flutter prueba el mensaje que explica la restricción de historial. |
| SERV-03 | Abrir una página de detalle con información comercial | Flutter verifica que el catálogo abre la página con la descripción, el encargado y la opción Solicitar. El formulario admite hasta cinco enlaces HTTPS de fotos autorizadas. |
| CAT-01 | Buscar por nombre, filtrar por categoría y abrir el detalle | La suite Flutter verifica búsqueda, combinación de criterios, restablecimiento de filtros, resultados vacíos y apertura de la ficha. |
| MAP-01 | Cargar OpenStreetMap, seleccionar un punto y abrir su marcador | Verificado en Web sobre Cochabamba. El marcador guardado abrió la ficha del servicio correcto. |
| MAP-02 | Ubicación actual y manejo del permiso | En Android 15, el usuario confirmó que «Mi ubicación» mostró correctamente su posición después de conceder el permiso. Quedan pendientes la ubicación real en Web y la denegación explícita del permiso en ambas plataformas. |
| SOL-01 | Enviar, recibir y aceptar una solicitud | Verificado en Web con ambas cuentas. El cliente vio el estado Aceptada al actualizar. |
| SOL-02 | Completar o rechazar y consultar los estados finales | Verificado en Web. Se completó la solicitud aceptada, se rechazó una segunda solicitud y el cliente vio ambos estados al actualizar. |
| SOL-03 | Consultar cuándo cambió cada estado | La suite SQL local verifica que se guardan las transiciones aceptada, completada y rechazada y que el cliente no puede editar el historial. Las solicitudes antiguas muestran los estados y fechas disponibles. |
| SEG-01 | Aislar las solicitudes y restringir las transiciones | La suite SQL verifica que un tercero no puede leer solicitudes ajenas, que el cliente no puede cambiar su estado, que se bloquean las transiciones inválidas y que el catálogo requiere sesión. |
| PLAT-01 | Adaptación y compilación Web y Android | El acceso se prueba a 390 px y se revisó en navegador. Web y APK de depuración compilan. El APK se instaló por USB en un NIC-LX3 con Android 15. ADB confirmó el arranque en frío y la actividad principal en primer plano. |
| DIR-01 | Consultar negocios reales y su fuente | Las tres fichas proceden de los sitios oficiales. Flutter comprueba que la ficha de directorio ofrece el enlace de contacto y protege el flujo interno de solicitudes. |
| CAL-01 | Consultar, programar y reprogramar servicios aceptados | Flutter verifica el filtro diario y el acceso a la programación. Una transacción reversible en Supabase comprobó la reprogramación por el proveedor, la visibilidad para el cliente y la conservación de la cita al completar el servicio. |

El 7 de diciembre se comprobó la migración de fichas e historial en el Supabase del proyecto. Una transacción con dos identidades de prueba confirmó la lectura de características y del enlace de foto, y registró ambos recorridos con fechas. El primero pasó de aceptada a completada y el segundo terminó en rechazada. Se revirtieron los registros de esa transacción.

Para repetir las pruebas Flutter ejecuta `flutter analyze` y `flutter test`. Para repetir las pruebas de datos, ejecuta [flujo_servilink.sql](supabase/tests/flujo_servilink.sql) como administrador en una base de desarrollo con la migración aplicada. El script usa roles anon y authenticated y revierte sus datos con `ROLLBACK`.

Con dos sesiones web, la cuenta cliente envió una solicitud ficticia desde Chrome y la cuenta proveedora la recibió, aceptó y completó desde el navegador integrado. El cliente actualizó **Solicitudes → Enviadas** y comprobó la secuencia Pendiente, Aceptada y Completada con la fecha y hora de cada estado. La solicitud «Prueba E2E web del historial de ServiLink» quedó asociada al servicio de prueba como evidencia.

En la prueba cruzada, la cuenta A publicó «Diagnóstico de iluminación — prueba A» y la cuenta B publicó «Revisión de grifería — prueba B». Cada cuenta solicitó el servicio publicado por la otra. Ambas solicitudes pasaron por Pendiente, Aceptada y Completada, y se verificó el estado final desde las dos sesiones solicitantes. Las fichas y solicitudes quedaron guardadas como evidencia de la simulación.
