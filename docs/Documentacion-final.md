# ServiLink — Documentación final

Universidad Privada del Valle
Proyecto individual de Franz Villarroel
9 de diciembre de 2026

## 1. Resumen y alcance

ServiLink conecta a personas que necesitan un servicio con profesionales independientes. La aplicación Flutter se ejecuta en web y Android. El proyecto partió de seis funciones previstas en la Tarea 1: autenticación, perfil, publicaciones, búsqueda, mapa y solicitudes. La versión actual amplía ese alcance con cotizaciones, confirmación de citas, gestión de entregas, reseñas y seguimiento.

Accesos: [Aplicación web](https://akira1234545.github.io/servilink/?v=901ffd597b90) · [Código fuente](https://github.com/Akira1234545/servilink) · [Tablero de desarrollo](https://trello.com/b/fklFYf26/servilink-desarrollo).

## 2. Funciones y actores

| Módulo | Función en la entrega |
| --- | --- |
| Acceso y perfil | Registro, inicio de sesión y edición de perfil. La misma cuenta puede actuar como cliente o proveedor según la solicitud. |
| Publicaciones | Alta, consulta y edición. Borrador, publicación, pausa, reactivación y archivo. Eliminación cuando no existe historial asociado. |
| Catálogo y mapa | Búsqueda por nombre o zona, filtros por categoría y modalidad y selección sincronizada entre mapa y listado. |
| Portafolio | Selección y orden de hasta cinco imágenes, portada y enlaces HTTPS. |
| Solicitudes | Bandejas de recibidas y enviadas, expediente con mensajes y cotizaciones con historial. |
| Agenda | Propuesta y confirmación de citas, reprogramación, horario semanal y bloqueo de fechas. |
| Entrega | Inicio del trabajo, registro de entrega, ajustes y confirmación por el cliente. Una reseña por solicitud elegible. |
| Seguimiento | Panel de actividad, favoritos, historial con fechas y notificaciones dentro de la aplicación. |

## 3. Arquitectura y datos

Flutter comparte la interfaz y la lógica entre Android y web. Las vistas invocan operaciones del repositorio mediante el modelo de pantalla. El repositorio accede a Supabase Auth, PostgREST y Storage. El mapa utiliza OpenStreetMap. GitHub Pages aloja la compilación estática mediante la rama gh-pages.

- **Catálogo:** perfiles, categorías y servicios. Los estados de publicación regulan la visibilidad. El cliente conserva acceso a una ficha vinculada a su solicitud.
- **Contratación:** solicitudes con estado, horario confirmado e historial. Cotizaciones y mensajes se vinculan al expediente.
- **Operación:** horarios semanales y días bloqueados definen disponibilidad en hora de Bolivia. Las reseñas se vinculan a entregas confirmadas. Favoritos y notificaciones pertenecen a la cuenta.
- **Seguridad:** las políticas RLS limitan la lectura y escritura por identidad. Las funciones de base de datos validan actor, estado y reglas de transición. Storage restringe las cargas a la carpeta del usuario y sirve las imágenes del portafolio por enlace público.

Código relevante: [vistas](../lib/views), [modelo](../lib/viewmodels/dashboard_model.dart), [repositorio](../lib/repositories/servilink_repository.dart) y [migraciones](../supabase/migrations).

## 4. Manual breve de uso

1. Abre la web e inicia sesión. En Android, abre la app instalada.
2. Ve a **Explorar** o **Mapa** y abre una ficha. Usa el corazón para guardarla en favoritos o pulsa **Solicitar**.
3. Desde la cuenta proveedora, ve a **Solicitudes → Recibidas**, abre el expediente y envía una cotización.
4. Desde la cuenta cliente, revisa el importe en **Solicitudes → Enviadas** y acepta o pide ajustes.
5. El proveedor propone el horario. El cliente lo confirma y ambos pueden consultar la cita en **Calendario**.
6. El proveedor inicia el trabajo y registra la entrega. El cliente confirma o solicita ajustes y puede reseñar tras completar el flujo.
7. Para administrar servicios propios, abre **Mis servicios**. Usa **Perfil → Disponibilidad** para editar horarios y fechas bloqueadas.

## 5. Trazabilidad y evidencia

| ID | Criterio | Evidencia y alcance |
| --- | --- | --- |
| F01 | Autenticación y acceso a catálogo | La sesión autenticada cargó el catálogo desde la web pública tras corregir la relación de proveedores en PostgREST. |
| F02 | Publicación, mapa y detalle | Pruebas previas de publicación y marcador en web. La suite cubre búsqueda y apertura de una ficha. |
| F03 | Foto persistente | Carga de un PNG de prueba en web y comprobación al reabrir la ficha de iluminación. |
| F04 | Flujo básico entre dos cuentas | Solicitudes cruzadas creadas y completadas desde dos sesiones de navegador. |
| F05 | Cotización, agenda, entrega y reseña | Suite SQL reversible ejecutada en Supabase alojado. Verifica también permisos y restricciones de horario. |
| F06 | Android | Instalación por USB y arranque del APK actualizado. El flujo ampliado completo en Android queda en revisión. |
| F07 | Datos de demo | Ocho casos cargados y contados en Supabase con cotizaciones, mensajes, avisos y una reseña simulada. |

La suite Flutter se ejecuta con flutter test. Las comprobaciones SQL están en [flujo_servilink.sql](../supabase/tests/flujo_servilink.sql). La suite SQL se ejecuta tras aplicar las migraciones y revierte sus datos de prueba.

## 6. Guion de demostración

Abre el **Mapa** y selecciona un servicio del Centro de Cochabamba. Muestra la galería en «Diagnóstico de iluminación — prueba A». En **Solicitudes**, abre «Demo · Revisión de tablero eléctrico» y muestra la cotización, el horario, la corrección de entrega y la confirmación. En **Calendario**, muestra la cita activa de grifería y en **Notificaciones** el acceso a la solicitud correspondiente.

Los ocho casos incorporados se identifican como Demo y usan referencias geográficas de Cochabamba. Son operaciones simuladas, sin cobros. El [script de carga](../supabase/demo/servilink_cochabamba.sql) documenta sus recorridos.

## 7. Instalación, mantenimiento y límites

En otra PC basta un navegador con internet para usar la versión alojada. Para desarrollar, instala Flutter, ejecuta flutter pub get y arranca con flutter run -d chrome --dart-define-from-file=.servilink.local.json. Configura SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY en el archivo local excluido de Git. Mantén las claves administrativas fuera de la aplicación.

Las migraciones se aplican en orden. Para publicar web, compila con flutter build web --base-href /servilink/ y despliega los archivos generados a gh-pages. Para Android, usa flutter build apk --debug con la misma configuración y verifica el dispositivo con adb devices.

La presentación cubre una entrega académica funcional. Sigue en revisión la repetición desde ambas interfaces de todo el recorrido ampliado con dos cuentas. La aplicación registra el flujo de servicio y las cotizaciones. Los cobros y la adopción comercial quedan fuera del alcance demostrado.

## 8. Criterios de aprobación

La Tarea 1 establece el criterio «Proyecto creado, organización definida y herramientas de trabajo configuradas». Se cumple con el proyecto Flutter, la planificación en Trello y el código publicado en GitHub. La siguiente matriz propone criterios verificables para evaluar la entrega final.

| ID | Criterio verificable | Resultado y evidencia |
| --- | --- | --- |
| CA01 | El código, la planificación y los entregables se pueden consultar. | Cumple. GitHub contiene el código y los archivos finales. Trello enlaza la entrega. |
| CA02 | Una cuenta puede iniciar sesión y consultar el catálogo, el mapa y la ficha de un servicio. | Cumple. Se verificó la sesión web y la apertura de fichas. El mapa se probó desde el navegador. |
| CA03 | El proveedor puede gestionar una publicación y guardar una foto que aparezca al reabrir la ficha. | Cumple. Se verificó la carga persistente de una imagen de prueba. |
| CA04 | Dos cuentas pueden publicar y solicitar el servicio de la otra y consultar el historial. | Cumple para el flujo básico. Se completaron dos solicitudes cruzadas desde la web. |
| CA05 | La contratación registra cotización, cita, ajustes, entrega y reseña con permisos por cuenta. | Verificado en Supabase. Queda en revisión repetir el recorrido ampliado completo desde las pantallas con dos cuentas. |
| CA06 | La web pública carga mediante HTTPS y el APK arranca en Android. | Cumple. Se comprobó la web autenticada y se verificó el arranque después de instalar el APK por USB. |
| CA07 | La demostración ofrece casos diferenciados que se pueden consultar sin crear datos durante la exposición. | Cumple. Ocho casos simulados en Supabase, con solicitudes pendientes, aceptadas, completadas y rechazadas. |
