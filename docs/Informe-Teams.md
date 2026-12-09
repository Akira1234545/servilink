# ServiLink — Informe de entrega para Teams

Universidad Privada del Valle. Proyecto Integrador Final Flutter.
Integrante único: Franz Villarroel. 9 de diciembre de 2026.

## Objetivo y producto

ServiLink permite encontrar servicios en Cochabamba, publicar ofertas y seguir una contratación desde la solicitud hasta la entrega. El cliente consulta el catálogo y el mapa, pide una cotización y confirma la cita. El proveedor gestiona sus fichas, responde solicitudes y registra la entrega. El expediente conserva mensajes, cotizaciones y cambios de estado. Hay ocho casos simulados para la defensa.

[Web publicada](https://akira1234545.github.io/servilink/?v=901ffd597b90) · [Repositorio](https://github.com/Akira1234545/servilink) · [Tablero Trello](https://trello.com/b/fklFYf26/servilink-desarrollo)

## Esquema de persistencia

Flutter organiza las pantallas, el modelo y el repositorio. Supabase Auth gestiona sesiones. PostgreSQL guarda perfiles, servicios, solicitudes, cotizaciones, citas, favoritos y reseñas. Sembast conserva las fichas consultadas por cuenta en el dispositivo. Las fotos existentes están en Supabase Storage. El código admite cargas nuevas a Cloudinary una vez configurado su entorno. El mapa usa OpenStreetMap con flutter_map.

## Aporte individual

| Integrante | Responsabilidad | Tarjeta Trello | Commit o PR | Resultado verificable |
| --- | --- | --- | --- | --- |
| Franz Villarroel | Planificación, desarrollo, integración y pruebas | [Entrega final](https://trello.com/c/ZeeLZL42/26-entrega-final-de-servilink) | [b241045](https://github.com/Akira1234545/servilink/commit/b2410455845de50eafa307e0a69e9865edad8048) | Web publicada, APK de prueba y ocho casos de demostración. |

## Tres pruebas con resultados

| Prueba | Evidencia y resultado |
| --- | --- |
| 1. Acceso web y catálogo | Con una sesión autenticada, el catálogo alojado cargó y se abrió una ficha de servicio. Aprobada. |
| 2. Carga y persistencia de foto | Se seleccionó un PNG, se guardó la ficha y se comprobó su imagen al reabrirla. Aprobada en Supabase Storage. |
| 3. Contratación y permisos | La prueba SQL reversible pasó en Supabase. Ejercitó cotización, cita, corrección de entrega, cierre y reseña respetando permisos por cuenta. |

## Contraste con la consigna oficial

| Criterio y puntaje | Estado y evidencia |
| --- | --- |
| Trello, 10 | Tablero e historial disponibles con las cinco listas requeridas. Falta completar responsable, criterio y enlace de las tarjetas históricas. |
| GitHub, 15 | Fuente y README en main. Los commits identifican el aporte del integrante. |
| MVVM y rutas, 10 | Estructura MVVM y seis rutas declaradas con go_router. |
| Base local y nube, 15 | Supabase verificado. Sembast conserva y recupera las fichas después de reabrir la base local. |
| Autenticación, 10 | Supabase Auth funciona. El apartado técnico admite otra opción. La rúbrica menciona Firebase y conviene confirmar cómo se calificará la equivalencia. |
| OSM y Cloudinary, 15 | OSM operativo. Integración de Cloudinary preparada. Falta configurar el entorno y verificar carga y visualización. |
| Asincronía, validaciones y errores, 10 | Operaciones asíncronas, formularios y mensajes de error implementados. |
| Pruebas, README e informe, 5 | Diez pruebas Flutter aprobadas. README e informe disponibles. |
| Presentación y defensa, 10 | Diapositivas y guion disponibles. Falta grabar y enlazar el video con participación del integrante. |

Fuente: consigna «Proyecto_Final_Flutter.docx». La entrega formal se presenta en Teams al cierre del sprint.
