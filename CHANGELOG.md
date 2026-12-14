## v9.13.20 - CW Security Hardening 1.0 (revision, no publicado)
- CW Secure Package Validator 1.0: CI de revision calcula SHA-256 y exige firmas Authenticode validas del editor fijado; incluye validador de ZIP candidato sin ejecutar ni publicar su contenido. Pendientes certificado, paquete candidato y pruebas de Windows. Commits f1c04b19decb500329d8a73c7f263f958ccd1c34, e47fcb796520253ffbbb0d7fc80dca506e34d3cf, cd984cdada4823673fb189d7e9889064c64dd223.
- Smart Integrity Check: manifiesto SHA-256 de los cuatro archivos de compilacion, marcado como no aprobado para distribucion. Commit fe23fbffe7f073c746608cb9879c25ac3d9a3366. Pendiente prueba en Windows.
- Retira la ejecucion remota directa y la elevacion automatica del script.
- Bloquea la carga de bibliotecas externas de sensores sin verificar; puede reducir lecturas disponibles.
- Guarda la sesion cifrada con DPAPI mediante escritura temporal y reemplazo atomico; registra errores sin incluir credenciales.
- Pendientes: pruebas de arranque, sensores, inicio de sesion y actualizador; investigacion de la deteccion de Defender, firma digital y revision independiente. No distribuir esta revision como instalador.
- Commits: 9957df588c488de8456db5a2826eb3e3253f6766, 243cca1582300b3934f8280970d68fb9f61b176d, 42b9f3a2cce5f01637f99292c06f5134e7953a81

## v9.13.19 - Smart Update Notification 2.0 (2026-12-14)
- Solo Native Beta: marca el aviso como mostrado despues de solicitar su apertura correctamente, no antes; permite reintentar en comprobaciones posteriores si no hay ventana o bandeja disponible.
- Aviso Black & Gold persistente con version disponible; se cierra al revisar Update, elegir mas tarde, cerrar o detectar que ya esta actualizado. Conserva LED y evita duplicados durante la sesion.
- Si la ventana esta minimizada u oculta, solicita notificacion de Windows mediante la bandeja existente; al pulsarla restaura la ventana y abre Update. La visualizacion depende de las preferencias de notificaciones de Windows.
- No modifica descarga, validacion, TLS ni canal estable. Compilacion y prueba interactiva pendientes.
- Commit: ba979e71f5af13a2dc1ce4c204a68a23aa535150

## v9.13.18 - Native Beta Smart Language Menu (2026-12-14)
- Abre el selector Black & Gold con clic izquierdo o derecho en login y ventana principal; conserva opciones Automatico, Español e English.
- Cada opcion conserva contexto explicito de modo, ventana y control; encola la seleccion antes de cerrar el popup. Inicializa estado compartido y detiene el temporizador dentro de manejo de errores.
- Conserva guardado de preferencias y correcciones TLS anteriores. Prueba interactiva de seleccion y persistencia en Windows pendiente; main intacto.
- Commit: 37599a66e643a4e2b07e20e570d84db4f865e332

## v9.13.17 - Native Beta Secure Connection Engine (2026-12-14)
- Inicializa TLS 1.2 antes de validar el manifiesto en el host nativo, al iniciar el motor PowerShell y en el actualizador independiente. Mantiene validacion de certificados y HTTPS.
- Reintenta la validacion del manifiesto ante errores transitorios de conexion, sin reintentar errores de confianza de certificados. Registra tipo de excepcion y estado WebException del host en Updates/restart-status.log, sin credenciales.
- Conserva validacion de integridad y recuperacion anterior. El host antiguo puede requerir Setup nuevo; cambios al actualizador independiente llegan por Setup. Pruebas de compilacion y reinicio real pendientes; main intacto.
- Commits: 0327f578e19320c2c25fcb39a877b15f29297373, 451f92605fe603985bb5943a2265fb21f7e734c8, fbdd62818afce52639230c57d2e0b3871e016cb0

## v9.13.16 - Native Beta Language Event Isolation (2026-12-14)
- Solo Native Beta: difiere el cambio ES/EN al Dispatcher de WPF fuera del evento Click, evita solicitudes simultaneas y comprueba que el control siga cargado. Menu de idioma disponible con clic derecho.
- Login: actualiza etiquetas de controles compatibles y texto CAPTCHA en reposo sin reiniciar la verificacion; conserva datos y sesion. Causa exacta del cierre y prueba interactiva en Windows pendientes.
- Commit: 10387a2e6d9c1852717e0a38b9c57e2360a95e14

## v9.13.15 - CW Native Self-Updater 1.0 (2026-12-14)
- Solo Native Beta: incorpora CW-BetaUpdater.exe y paquetes ZIP independientes publicados como prereleases tras compilar y ejecutar las pruebas del host y actualizador.
- El boton Update puede actualizar el ejecutable, motor y logo de Native Beta sin ejecutar Setup manualmente. Descarga HTTPS limitada a GitHub, SHA-256, lista de archivos exacta, identidad y version Beta; conserva la aplicacion actual mientras prepara el paquete.
- Cierra la instancia mediante el flujo de reinicio, reemplaza los tres archivos con respaldo, comprueba la ventana nueva y revierte ante fallos detectados. Conserva datos de usuario. Una interrupcion de energia o fallo del propio mecanismo de respaldo puede requerir recuperacion manual.
- Requiere instalar una vez Setup v9.13.15 para incorporar el componente independiente. Cambios futuros del propio actualizador pueden requerir Setup. Canal estable intacto; prueba de actualizacion completa en PC real pendiente.
- Commits: 9b92cb3cd095a439b3ccf3e19f225c2ba306a08d, 90d289f0ce083e40884af97eaa9b22cfcaedfb51, 04b646570eb3e5ee4628c19790e41259da371ca0

## v9.13.14 - Native Beta Update Engine (2026-12-14)
- Canal Beta independiente: beta-update-manifest.json, deteccion automatica, novedades de la rama Beta, descarga con tamano y hash Git verificados, comprobacion de sintaxis y confirmacion del reinicio antes de reemplazar el motor.
- El host nativo comprueba por separado el manifiesto HTTPS Beta, version minima del ejecutable, commit, hash, tamano, marcador Beta y contexto del reinicio; conserva protecciones de Windows. No acepta el canal estable.
- Requiere instalar una vez el Setup v9.13.14. Actualizaciones futuras del script compatibles con el host se ofrecen dentro de la app; cambios del host requieren Setup nuevo.
- Flujo automatico de publicacion de manifiesto limitado a rama Beta. Prueba interactiva de actualizacion pendiente.
- Commits: eb3839816565747097408d4ba4b5a6517e55384e, 908beb6799097da60c803658839c204a19973853, 18c8e84ec63e988c432f2689e43626483d2b9ed3

## v9.13.13 - Native Beta Language Switch Fix (2026-12-14)
- Solo Native Engine 3.0 Beta: eventos de idioma WPF sin modulos de cierre dinamico, con contexto en el control, proteccion de reentrada, manejo de excepciones y registro local Diagnostics/language-switch.log.
- Click alterna ES/EN; mantener pulsado y soltar, o click derecho, abre menu de idioma. Conserva modo automatico, traducciones y preferencia guardada.
- Evita layout forzado durante evento y aisla actualizaciones de paneles. Actualiza version de motor y Setup Beta; main no modificado. Prueba interactiva pendiente.
- Commit: 97a07293e0fe02160e32cd1c7d2aaaf91d0a46ab

## v9.13.12 - Smart Sensor Engine 2.0 (2026-12-14)
- Agrega consultas de solo lectura a WMI/ACPI en segundo plano, sondas Win32 con identificacion explicita CPU y proveedor AIDA64 WMI solo si ya esta activo; conserva sensores LibreHardwareMonitor/OpenHardwareMonitor existentes.
- Elimina solicitud y boton de instalacion de PawnIO. No instala controladores. Identifica fuente de lectura y separa zonas termicas de temperaturas CPU, sin valores inventados. La disponibilidad depende del hardware y sus proveedores.
- Actualiza version visible, bandeja y Setup. Verificacion fisica en equipos afectados pendiente.
- Commit: 26f49ad56e73c35d996d8b724f60799547608e6e

## v9.13.11 - CPU Sensor Driver Setup (2026-12-14)
- Agrega boton Instalar controlador CPU en el panel de temperatura cuando falta la dependencia, con confirmacion explicita y WinGet interactivo (namazso.PawnIO); sitio oficial como alternativa sin WinGet.
- Detecta PawnIO en ambas vistas del registro, sin exigir que LibreHardwareMonitor este abierto. Reiniciar CW-WinOptimizer despues de instalar el controlador. No cambia protecciones de Windows.
- Actualiza version visible, bandeja y Setup; prueba fisica de temperaturas, instalacion del controlador y UI pendiente.
- Commit: f63e4e84ce0119852dd4a05e8b265c904b48db25

## v9.13.10 - CPU Sensor Compatibility / PawnIO Diagnostics (2026-12-14)
- Prioriza temperaturas reales Package, Tctl/Tdie y nucleos AMD/Intel; excluye limites termicos y lecturas invalidas, conserva exploracion de sensores secundarios y fallback CIM de LibreHardwareMonitor/OpenHardwareMonitor.
- Detecta disponibilidad de PawnIO mediante la biblioteca cuando expone su propiedad; muestra estado localizado, orientacion y diagnostico en el registro. Limita reintentos de inicializacion a 60 segundos.
- No instala controladores automaticamente ni altera protecciones de Windows; no inventa temperaturas. Verificacion fisica en los equipos afectados pendiente.
- Commits: 88f3882b0ddf3daa7b374f8dc75c9f5c57022a4b, 15907d0e4786e224b8de4ac11b240a67a60da6cb

## v9.13.10 - Early Restart Diagnostics / Portable Startup (2026-12-14)
- Distingue fallo de lanzamiento de entrada al script; el modo portable usa RemoteSigned solo para el proceso de la copia local validada. Conserva politica existente de Setup y prioridad de directivas de Windows.
- Captura stderr local del proceso PowerShell en Updates/restart-stderr-*.log e indica su nombre en restart-status.log cuando falla. No envia los registros a servicios externos.
- Conserva autenticacion, integridad y confirmacion de ventana. Causa exacta del exit=1 aun pendiente de confirmar con prueba en el equipo afectado.
- Commit: acdfc2e12a7902a64d40f5778e6f10eea3389092

## v9.13.10 - Smart Update Engine / Restart Compatibility (2026-12-14)
- Conserva la referencia a la ventana anterior durante el cierre del dialogo; captura idioma y host antes del callback y usa la ruta de Windows PowerShell del sistema.
- Informa cuando la nueva instancia requiere iniciar sesion, registra fases y codigo de salida en Updates/restart-status.log, sin credenciales; presenta error traducido y boton Cerrar.
- Conserva confirmacion de ventana, integridad y reemplazo atomico; no modifica autenticacion ni politica de ejecucion. Prueba interactiva en otro Windows pendiente; requiere nuevo Setup si el actualizador antiguo no consigue reiniciar. Canal Beta permanece separado.
- Commit: 8d305f7d53ad71a1fce7aab5acdcf58838db6ae5

## v9.13.10 - Windows Language / Startup Compatibility Fix (2026-12-14)
- Corrige NullArray en Get-CWWindowsLanguage al iniciar en equipos con preferencias regionales nulas o multiples; procesa etiquetas individuales y usa una coincidencia Regex explicita sin depender de $Matches.
- Conserva idioma manual, fallback en ingles, autenticacion, CAPTCHA y licencias. Prueba interactiva de login en otro equipo Windows pendiente; Beta Setup requiere nueva compilacion; canal estable permanece separado.
- Commit: 46439407fa28602597f9ee29d8d67b2ff923b962

## v9.13.10 - Native Engine 3.0 Beta Setup (experimental)
- Separa identidad, instalacion, accesos directos, mutex y carpetas de datos de la Beta.
- Bloquea temporalmente el canal de actualizacion estable en Beta; conserva el codigo para un futuro canal independiente.
- Agrega artefacto Setup y SHA256 en CI tras pruebas de compilacion, instalacion y desinstalacion. Pruebas interactivas pendientes. No modifica main.

## v9.13.10 - Native Engine 3.0 (rama experimental)
- Prototipo C# con PowerShell 5.1 alojado en el proceso CW-WinOptimizer.exe y runspace STA.
- Adapta reinicio de actualizacion instalada al host nativo, con nombre de archivo restringido e integridad Git blob. Conserva ruta portable.
- Pruebas CI aisladas; inicio real y actualizacion completa pendientes. No se publica en main.

## v9.13.10 - Taskbar Icon Fix (2026-12-14)
- Recurso ICO transparente con nombre independiente, utilizado por accesos directos y ventana instalada; asignacion nativa de iconos grande y pequeno.
- Corrige error de compilacion C# de Icon Clarity. Requiere nuevo Setup; comprobacion visual en escritorio pendiente.
- Commit: 75b90a2b34a02029872274ae1e081e9c0381e149

## v9.13.10 - Identidad visual de ventana (2026-12-14)
- Instala y utiliza el ICO transparente multirresolucion para login, ventana principal y barra de tareas en lugar del recurso antiguo de ProgramData.
- Simplifica titulo a CW-WinOptimizer | FREE o PRO. Requiere nuevo Setup para recibir el ICO; portable conserva el icono previo. Prueba visual de escritorio pendiente.
- Commit: c262914c7c16c3aca1c9677c9939a1d784f27286

## v9.13.10 - CW Native Launcher 2.0 (2026-12-14)
- Identidad de barra de tareas CWTech.CWWinOptimizer compartida por motor instalado, lanzador y accesos directos; icono CW en login.
- Conserva PowerShell como motor interno, actualizador y datos. Reinstalar Setup para renovar accesos directos; comprobacion visual de barra de tareas pendiente.
- Commit: b0afb0b4c7ff0637d71bb1badbd1f222c23c177e

## v9.13.10 - CW Smart Installer 1.0 (2026-12-14)
- Agrega proyecto Inno Setup, lanzador EXE local sin consola visible, accesos directos, desinstalador y compilacion de prueba en GitHub Actions.
- Adapta el actualizador instalado para validar el motor y sustituirlo de forma atomica en Program Files tras confirmar la nueva ventana. Mantiene modo portable y datos existentes.
- Instalador sin firma; pruebas de instalacion, arranque real, actualizacion y desinstalacion pendientes de verificar. No habilita inicio automatico.
- Commit: b62d25db51682c1f730e59306330ef1c75771455

## v9.13.10 - Smart Performance Monitor 2.0 / Real Time (2026-12-14)
- Agrega graficos CPU/RAM verde y dorado con hasta 60 segundos de historial real, escala adaptativa y reutilizacion de formas WPF.
- Lecturas y progreso de benchmark cada 1000 ms, indicador LIVE y estado de monitoreo; pausa al minimizar o salir de Configuracion, sin temporizador adicional.
- Conserva Smart Benchmark, referencias y comparacion; avisa si la frecuencia de muestreo de una referencia anterior difiere. Prueba WPF y medicion de sobrecarga pendientes.
- Commit: d8ec1bb743a25c766e35843268f93f241e1ee2cf

## v9.13.10 - Smart Benchmark / Black & Gold Cards (2026-12-14)
- Rediseña Rendimiento inteligente con tarjetas CPU/RAM separadas, valores grandes, promedio, minimo y maximo, botones redondeados y progreso de 120 segundos.
- Guarda ultima medicion y referencia local con fecha y revision; compara CPU/RAM por separado y muestra Mejoro, Empeoro, Sin cambios o Resultado mixto. Tolerancia de 0,05 puntos porcentuales de CPU y 2 MB de RAM.
- Mantiene temas, traducciones ES/EN, temporizador existente y modulos. Prueba visual WPF pendiente.
- Commit: c79bea9016b5e31eb02aa137e42425e11fda25e4

## v9.13.10 - Smart Performance Engine 2.0 (2026-12-14)
- Motor automatico de temporizadores visuales: suspende paneles no visibles y restaura su refresco al regresar; conserva actualizaciones, operaciones, historial y monitoreo de bandeja activo.
- Comparte lecturas de sensores durante 750 ms, reutiliza graficos y filas de sensores, evita escrituras de inventario y actualizaciones visuales identicas; sondeo de actualizaciones solo mientras hay un trabajo pendiente.
- Conserva interfaz, intervalos visibles y funciones existentes; sin limpieza forzada de RAM ni cambios de Windows. Prueba WPF y mediciones CPU/RAM pendientes.
- Commit: 6392732db1226df401574bcdba4b96469a15807c

## v9.13.10 - Smart System Tray 2.1 / Window State Fix (2026-12-14)
- Conserva el tamaño, la posición y el estado maximizado al seleccionar acciones de la bandeja; al restaurar desde minimizado, recupera el último estado no minimizado.
- Mantiene acceso desde la barra de tareas, diseño Black & Gold y versión actual. Prueba WPF en Windows pendiente.
- Commit: c2e3e7251ca71f0a2ca62fa0978d088370bae083

## v9.13.10 - Smart System Tray 2.0 (2026-12-14)
- Smart System Tray 2.0: menú WPF Black & Gold con encabezado, LED, iconos, hover y respaldo nativo.
- Commit: cbf07520ef133aca6a77108a8537f89d2133e98a

## v9.13.10 - Gold Live Tray (2026-12-14)
- Icono Gold Live de bandeja con aro dorado, iniciales CW y LED verde.
- Commit: 6ddc66870ce533e0d34b7cb399a5d5f026a792d8

## v9.13.10 - Restart dialog fix (2026-12-14)
- Corrige referencias NULL del temporizador de reinicio mediante contexto explícito; cierra ventana anterior después del diálogo modal.
- Commit: 008f3545d50392c868e2fa2505a77970a385d72a

## v9.13.10 - Update loop recovery (2026-12-14)
- Reconoce commit de lanzamiento tras descarga validada como respaldo de la huella; tipifica bytes.
- Commit: dee379c311c837322781d471a6d6826a40b6e2e9

## v9.13.10 - Smart System Tray 1.1 (2026-12-14)
- Conserva acceso desde barra de tareas al minimizar, icono alternativo y restauración con clic.
- Commit: 4b45fe8eb1aa7457105847bae3a030c19265f6fc

## v9.13.10 - Smart Update Detection 2.0 (2026-12-14)
- Compara huella Git del código ejecutado con manifiesto en comprobación manual y automática; no adopta commit remoto como instalado.
- Commit: 9c195ca4758363dca67a33ba57647e7871242684

## v9.13.10 - Smart Restart Engine 3.0 (2026-12-14)
- Confirmación redundante mediante archivo temporal y cierre directo. Prueba Windows pendiente.
- Commit: 43c7f4b143cdca5117c3b5b98fb381a6bda4de8d

## v9.13.10 - Restart null reference fix (2026-12-14)
- Evita referencia NULL al cerrar instancia anterior mediante delegado enlazado directamente a Window.Close; valida propietario. Prueba Windows pendiente.
- Commit: d6579d4582afd63d875e5137f4237df572e6eed7

## v9.13.10 - Smart Restart Engine 2.0 (2026-12-14)
- Autoriza cierre por recurso de la ventana anterior tras confirmar nueva instancia; desacopla indicadores visuales del cierre y lo encola en Dispatcher. Prueba Windows pendiente.
- Commit: 71b456f87d9a400338ee592f05a1e64de8bef983

## v9.13.10 - Update Center callback fix (2026-12-14)
- Sustituye llamadas indirectas a bloques de renderizado por funciones con argumentos explicitos para evitar error del operador & en eventos del actualizador. Prueba Windows pendiente.
- Commit: 4bbaacfc102ca81bd89f526a940cdefb72ba6fd5

## v9.13.10 - Global Gold Scrollbars 2.0 (2026-12-14)
- Extiende recursos Gold LED a 17 puntos de creacion de ventanas y popups personalizados; dialogos nativos de Windows conservan su estilo. Prueba WPF pendiente.
- Commit: f41094117822311d729a64dc282a9f3222b78d2f

## v9.13.10 - Global Gold Scrollbars (2026-12-14)
- Reutiliza el estilo del Gestor de Apps en ventana principal y centro de actualizaciones: barras de 10 px, brillo dorado y estados hover/arrastre. Conserva visibilidad y orientacion existentes. Dialogos independientes no cubiertos; prueba WPF pendiente.
- Commit: 29867e7306bcbcdfdddd17eb994825d504cc8143

## v9.13.10 - Smart System Tray 1.0 (2026-12-14)
- Minimiza a bandeja, restaura con doble clic y ofrece menu oscuro/dorado ES/EN con accesos y cierre normal. Reutiliza logo transparente existente con respaldo de icono generico.
- Conserva temporizador de actualizaciones; menu nativo WinForms, sin borde neon personalizado. Pruebas Windows pendientes.
- Commit: 00c4c11752d693aa87968ac0c1d1d89d0a07b350

## v9.13.10 - Live Download UI (2026-12-14)
- Panel Black & Gold durante descarga, porcentaje grande, indicador LIVE, tamaño, velocidad, ETA y cinco etapas reales; sin simulador. Prueba visual WPF pendiente.
- Commit: e9e57dbd4dd091f4ab564ec72721e66d2255554c

## v9.13.10 - Smart Live Download Progress 2.0 (2026-12-14)
- Progreso por bytes reales, velocidad media, tiempo restante estimado y tamaño descargado; refresco visual de 100 ms y brillo dorado.
- 100% solo al finalizar la descarga con tamaño esperado; conserva validacion y reinicio. Descargas rapidas pueden saltar porcentajes. Prueba WPF pendiente.
- Commit: 565cbfdee4df606ec4831026059401aa69b0ccae

## v9.13.10 - Smart Update Restart (2026-12-14)
- Espera confirmacion de ventana nueva renderizada mediante evento de Windows antes de cerrar la anterior, sin dialogo de despedida.
- Si falla o no confirma en cinco minutos, conserva la anterior. Requiere que ambas revisiones admitan el protocolo. Pruebas WPF pendientes.
- Commit: 5937de6ac5510adfc03514ea84caa4da15d5ef88

## v9.13.10 - Smart Bilingual Changelog (2026-12-14)
- Selecciona el historial ES/EN al abrir Update Center. Archivo ingles con novedades recientes; historial anterior permanece en espanol. Prueba WPF pendiente.
- Commit: 8d9f9ebbdc7174d697e3c3e20542cc496802c3e7

## v9.13.10 - Smart Update Engine 3.0 (2026-12-14)
- Consulta cada 30 segundos mediante manifiesto JSON en GitHub Raw; elimina consultas REST del detector, menu y descarga.
- Descarga fijada al commit, validacion de blob y sintaxis conservadas. Publicacion automatica del manifiesto mediante GitHub Actions.
- La propagacion CDN y ejecucion del workflow pueden demorar la deteccion. Pruebas WPF y workflow pendientes.
- Commit: 6839a0c474af19f957833cb45a9b93b5fcc7040f

## v9.13.10 - Last Update Date (2026-12-14)
- Fecha y hora local de ultima actualizacion instalada en Update Center, ES/EN, estilo dorado.
- Registro persistente al alcanzar la inicializacion del actualizador tras reinicio; sin registro previo se muestra Sin registro. Pruebas WPF pendientes.
- Commit: de5ffb058ec7d072e02997b1e9fa53736ea2a8c3

## v9.13.10 - Smart Live Update Notification (2026-12-14)
- Comprobacion asincrona al iniciar y cada 30 segundos; conserva popup Black & Gold, ES/EN y aviso unico por commit.
- Pausa automatica ante limites de GitHub (403/429). Sin commit de arranque, la primera consulta establece una referencia de sesion para detectar cambios posteriores.
- No se cambia la version. Pruebas WPF en Windows pendientes.
- Commit: d7c03ea887da019625563d5c2d1baa620707bf9b

## v9.13.10 - Smart Changelog UI 2.0 (2026-12-14)
- Incorporado formato visual de novedades con iconos y categorias de color.
- Mejorado el historial desplegable con separadores y desplazamiento vertical.
- Eliminadas las marcas Markdown basicas y las lineas de commit de la vista.
- Clasificacion heuristica; fechas solo cuando figuran en el historial. Estilo de scrollbar y funcionamiento WPF pendientes de prueba.
- Commit: 4ef68465eb3cff26b95e61f0481ed07d4b7c220a

## v9.13.10 - Smart Changelog Engine 1.0
- Incorporado panel de novedades en Update Center, lectura de CHANGELOG.md en segundo plano y acceso al historial completo.
- Interfaz ES/EN; notas conservan idioma original del archivo. Se muestra la primera seccion del historial, no un diferencial entre commits. Pruebas WPF pendientes.
- Commit: 4eb6874c107a228fc4d0ae8a5614889d78748689

## v9.13.10 - Smart Update Progress 1.0
- Descarga y validacion en runspace independiente; porcentaje de bytes descargados y etapas de conexion, descarga, validacion y reinicio mediante DispatcherTimer. Conserva validacion Git y UTF-8.
- Pruebas de fluidez, cierre y reinicio en Windows pendientes. Descargas rapidas pueden completar entre ticks.
- Commit: 1e7ec11fabea18622491dc072111308574c641f6

## v9.13.10 - Smart Update Notification 1.0
- Popup Black & Gold inferior derecho, animacion Fade, cierre a los 15 segundos con barra de tiempo, botones Ver actualizacion y Mas tarde, ES/EN. Conserva aviso por commit y LED.
- Sonido opcional no implementado; posicion y animacion pendientes de prueba WPF.
- Commit: 9e4be9c9deb2b665e1702668c3d81e0aad54423d

## v9.13.10 - Smart Update LED 1.0 + Auto Detection
- LED de cinco estados, pulso dorado, consulta asincrona al iniciar y cada 15 minutos, aviso emergente una vez por commit por sesion. Instalacion manual.
- Sesiones sin CW_RUNNING_COMMIT quedan sin comprobar hasta actualizar manualmente. Pruebas WPF pendientes.
- Commit: 5f0eec24fdeab47486d840732e7cb4db26214158

## v9.13.10 - Smart Update UI 2.0
- Ventana Black & Gold sin marco nativo, esquinas redondeadas, encabezado desplazable, estados visuales, botones hover y barra de progreso indeterminada. Conserva motor y correccion UTF-8.
- Progreso porcentual y descarga asincrona no implementados; validacion WPF pendiente.
- Commit: 30cb899fa1781da6f47a5403a3382efb37804c79

## v9.13.10 - Smart Encoding Fix
- Validacion del blob original, decodificacion UTF-8 estricta, analisis de sintaxis sobre texto Unicode y escritura de copia local UTF-8 con BOM para PowerShell 5.1. El archivo publicado no recibe BOM adicional.
- Commit: c634b6977d6fe25a001a78341bf1708d0cbfccb6. Prueba de reinicio en Windows pendiente.

## v9.13.10 - Smart Update Engine 2.0
- Actualizador integrado por commit del script, descarga fijada al commit, comprobacion de hash Git y sintaxis PowerShell, intento de reinicio con consola oculta.
- Conserva archivos descargados anteriores; no incluye rollback automatico ni respaldo de sesiones iniciadas por iex. Primera consulta de una sesion sin identificador puede ofrecer la misma revision. Pruebas Windows pendientes; sujeto a politica de ejecucion local.
- Commit: 0167601ab83e3911c0f148b6c13a8ef768082b45

## v9.13.10 - Smart Responsive Grid 1.0
- Columnas proporcionales con mínimos, nombre adaptable con tooltip, barra horizontal automática Gold LED y barra vertical conservada.
- Commit: 7882e30c469a8f88964d5fbf7dcea917c81dd2e7. Validación visual y funcional WPF pendiente.

## v9.13.10 - Gold LED Scrollbar
- Barra vertical dorada con brillo, bordes redondeados y estados hover/arrastre; desplazamiento por píxeles y virtualización estándar de filas del Gestor de Apps.
- Validación WPF, fluidez y localizador desplegable pendientes en Windows. No incluye carga diferida de iconos ni adaptación específica al tema claro.
- Commit: 4de31e07e280b8ecbe1be0473c286bc13a94cb9e

## v9.13.10 - Smart Icon Detection 2.0
- Añade búsqueda de iconos EXE/ICO mediante accesos directos del menú Inicio de usuario y comunes, coincidencia de nombre en carpeta de instalación y reintento al detectar ruta.
- Índice de accesos directos por análisis. DLL con índices y carga en segundo plano pendientes; validación Windows pendiente.
- Commit: 05437c0ab801d5a4844a9e3647ad488ed2c706b7

## v9.13.10 - Iconos de aplicaciones
- Recupera iconos EXE/ICO registrados, con respaldo genérico. Extracción durante análisis, sin carga diferida todavía; pruebas Windows pendientes.
- Commit: 0547c1e5467fa6235e33dc845058345baa9ec016

## v9.13.10 - Modern App Manager
- Encabezado bilingüe, tarjetas dinámicas de aplicaciones, espacio y datos faltantes, filas ampliadas con borde dorado al pasar el cursor, icono genérico y versión bajo el nombre.
- Oculta columnas redundantes y conserva localizador y acciones existentes. Motor 1.1 al pie.
- Pendientes: iconos originales, filtros, botones diferenciados y validación visual/funcional en Windows.
- Commit: 59b057fa323b4164c1d8403216f2302c42149806

## v9.13.10 - Smart Universal Detection Engine 1.1
- Steam: estima archivos del cliente excluyendo juegos, datos de usuario y cachés; conserva resultados parciales identificados ante errores o límites.
- Clasifica Microsoft Windows Application Compatibility Fix Database como componente del sistema cuando no hay tamaño registrado, sin inventar fecha.
- Actualiza título ES/EN. Reconstrucción previa del script: 95a70aa6e14420ed33261b956b703beb7f470ec7.
- Commit: e9cb47ab51b91947bc092c035c52dae502eefd5b. Validación PowerShell/Windows pendiente.

## v9.13.10 - Smart Universal Detection Engine 1.0
- Amplía búsqueda por nombre exacto en carpetas de aplicaciones de unidades detectadas y variables de entorno del usuario; agrega registro HKCU WOW6432Node.
- Conserva análisis en segundo plano y traducción del título. Microsoft Store y complementos no registrados pendientes; pruebas Windows 10/11 pendientes.
- Commit: 3154d36cfdec26082e29e0103ccfeb646f6f72d3

## v9.13.10 - Localizador y fechas
- Reutiliza rutas detectadas por el analizador en el localizador, analiza rutas faltantes aunque existan peso y fecha, conserva rutas válidas y avisa si no se puede abrir una carpeta.
- Correcciones anteriores de fechas estimadas y Steam: 81e49c13a1b4d01f49e7ea20056b53f1ec3c6779 y dd5614acc9744e41c78cf776f45c630d2f0ed6db.
- Commit: aba20122a6aea9780f375ed0c7f155a3d4877bda. Validación Windows pendiente.

## v9.13.10 - Detección de fechas y aplicaciones
- Fecha con origen bilingüe debajo; estimación mediante creación de carpeta de instalación registrada, sin inventar fechas.
- Analiza filas sin fecha en segundo plano, añade rutas Steam desde registro y admite complementos registrados con ParentKeyName (excepto componentes ocultos).
- Microsoft Store y descubrimiento de complementos no registrados pendientes; validación Windows pendiente.
- Commit: 6e8bca16990ae88b6e209138dace1d788cc64713

## v9.13.10 - Diseño del localizador desplegable
- Título y etiqueta de ubicación, botones con iconos y texto ES/EN, bordes dorados redondeados y efecto hover. Prueba visual WPF pendiente.
- Commit: e681270ffacdb0afdf6e46362ed659c3cccb242d

## v9.13.10 - Alineación del Gestor de Apps
- Integra la flecha desplegable en la columna Programa junto al nombre, elimina la columna extra y conserva ordenamiento por nombre. Validación visual en Windows pendiente.
- Commit: 0b622b363699da336c26a3d748cd3ab248cc65a9

## v9.13.10 - Corrección de inicio XAML
- Elimina RowHeight="Auto" no válido en DataGrid WPF y conserva MinRowHeight="30" para permitir expansión. Validación en Windows pendiente.
- Commit: b12a0a18e60c603faa38ef211f5e9055bb3fc5d9

## v9.13.10 - Corrección de flecha desplegable
- Ajusta altura automática de filas, recepción de eventos manejados y actualización del layout al expandir detalles. Desactiva virtualización de filas del gestor para evitar reciclado de estados. Prueba WPF pendiente.
- Commit: 4eaa734c96e1a0f4504b171d8d4e6c2e2682ce49

## v9.13.10 - Localizador desplegable por fila
- Flecha dorada y detalles integrados debajo de cada programa; elimina apertura por doble clic y conserva el panel inferior oculto.
- Acciones mediante iconos con ayudas bilingües. Validación WPF en Windows pendiente.
- Commit: 6102d3f88ca2aaf16424a64b73adc8b5bdf15115

## v9.13.10 - Ventana de localización de aplicaciones
- Abre detalles mediante doble clic en una fila; oculta el panel inferior y conserva selección múltiple con clic simple.
- Ventana Black & Gold con rutas, apertura, copia, selección manual, cálculo y guardado. Validación WPF en Windows pendiente.
- Commit: 59fe564ff8f3b60f344a7c7ef7a0fc69248d0085

## v9.13.10 - Localizador manual de aplicaciones

## v9.13.10 — Localizador de aplicaciones (2026-12-14)
- Panel permanente debajo de la lista de Gestor de Apps, con estado de selección y botones habilitados según disponibilidad.
- Incorporado botón para copiar la ubicación y textos ES/EN.
- Commit de implementación: dbddeb0aac445376f3b2b8668e6ce4ecd791c85c.

- Panel contextual inferior al seleccionar una aplicacion, selector de carpeta, apertura, recalculo asincrono y guardado local de rutas por clave de registro. Traduccion ES/EN. Sin animacion; validacion Windows pendiente.
- Commit: ea36bb36732b0c58f89048fc7ae903b6b3662893

## v9.13.10 - Traduccion Smart Size Detection
- Localiza el titulo del modulo 2.0 en ES/EN mediante la actualizacion de idioma existente. Smart Performance ya dispone de traduccion en codigo. Validacion Windows pendiente.
- Commit: eaf023981e24b21bc75d946d63b80aefb2101dac

## v9.13.10 - Smart Size Detection 2.0 (rutas)
- Amplia deteccion mediante DisplayIcon, desinstalador y rutas AppData de Spotify/CapCut; aumenta limites de escaneo asincrono, evita solapamiento entre rutas estimadas y excluye steamapps/userdata del cliente Steam. Cache persistente pendiente. Validacion Windows pendiente.
- Commit: 0909988d694fdf412872a2aadb22bfd91f862aae

## v9.13.10 - Tooltip Gestor de Apps
- Limita el tooltip bilingue al encabezado lateral, evitando su aparicion en botones interiores. Validacion WPF en Windows pendiente.
- Commit: 6f3c69893be7eabd9b1711b6fb2fe3afa1166c07

## v9.13.10 - Gestor de Apps
- Renombra el menu lateral a Gestor de Apps / App Manager y adapta el tooltip bilingue. Conserva las funciones y el titulo interior existentes. Validacion visual en Windows pendiente.
- Commit: 7581e395315eedd28e2fed83705adfb67f5f70f4

## v9.13.10 - Menu Programas
- Acorta el nombre lateral a Programas / Programs y agrega tooltip Black & Gold con el nombre completo en ES/EN. Conserva el ancho del menu. Validacion visual en Windows pendiente.
- Commit: ed9b94a3d13792631c35db2fb2cd2ca3b9e44d4d

## v9.13.10 - Retiro del panel Smart Language Detection
- Se retira el panel opcional de Configuracion a pedido del usuario. Se conserva el selector de bandera y la deteccion anterior.
- Commit: 41c93a34ca0abe7f04dc6f644205d411d30c9e11

## v9.13.10 - Panel Smart Language Detection
- Agrega panel en Configuracion con selector ES/EN/auto, idioma detectado, formato regional, fuente y boton de redeteccion. Conserva guardado automatico. Prueba Windows pendiente.
- Commit: 0347e0257995e4c310e664e1b373777403a3b328

## v9.13.10 - Correccion idioma automatico
- Separa idioma de formato regional y traduce controles logicos de pestanas; evita modificar texto de entrada. Validacion Windows pendiente.
- Commit: eeb821128e0269d3f7d10e1e04ada15f4a6a5db9

## v9.13.10 - Smart Language Detection
- Prioriza idioma de visualizacion y preferencias de usuario; muestra idioma detectado y fuente en menu automatico. Prueba Windows pendiente.
- Commit: ee9e68be97c9dffecc93d37effc4a6426d71f810

## v9.13.10 - Traduccion Smart Size ES/EN
- Traduce buscador, encabezados, resumen, estado y origen al cambiar idioma. Prueba Windows pendiente.
- Commit: 310aa0742d4cd03bf09ee22bad88e18f908d3d9b

## v9.13.10 - Buscador de programas
- Agrega texto guia Buscar Programa... cuando el campo esta vacio, sin modificar el filtro. Prueba visual Windows pendiente.
- Commit: 3fb6c70d297823e3832fd502d3c4b22bc05fed6b

## v9.13.10 - Unidades de almacenamiento automaticas
- Formato B, KB, MB, GB y TB para total y pesos individuales; conserva orden numerico. Prueba Windows pendiente.
- Commit: 1e3793716111672b6585d2b30a5254a31e27682c

## v9.13.10 - Reparacion de bloque duplicado
- Elimina cola duplicada despues de ShowDialog; conserva Smart Size y controles redondeados. Validacion Windows pendiente.
- Commit: 4f1432ad6234895eee2a7041f87c69e7b0b2a6e6

## v9.13.10 - Correccion de inicio Smart Size
- Restaura bloque truncado de escaneo y declaracion de paleta; prueba PowerShell/Windows pendiente.
- Commit: 72385294124e0c9da46b4251422d247a33f4bac6

## v9.13.10 - Smart Size Detection
- Antes: controles cuadrados y peso solo del registro. Despues: plantillas redondeadas, resumen, origen y estimacion asincrona limitada de carpetas. Cache persistente y Store pendientes; prueba Windows pendiente.
- Commit: 6b6d239f9525414b47b96c8eedc73fa7fa296bbe


## v9.13.10 - Correccion de paleta Programas
- Antes: paleta dependiente del recorrido visual y retorno temprano del tema oscuro. Despues: aplica paleta por nombre al cargar la tabla y restaurar tema oscuro; recursos de seleccion y fondo propios. Pendiente prueba Windows.
- Commit: a5da7b4cfb8e61f58f7fec9dadeee6bcb88108ba

## v9.13.10 - Tema de programas instalados
- Paleta oscura para tabla, filas alternas, encabezados, buscador y botones; paleta clara al cambiar tema. Pendiente prueba Windows.
- Commit: e50b09883c9d2f02bd177c4c3b2e243b07ad2625

## v9.13.10 - Spinner sin escalado de layout
- Rotacion directa del trazado vectorial sobre lienzo fijo, radio 6 y centro (10,10). Pendiente prueba Windows.
- Commit: 645b2d8d7937f8dda82e81752ebf3a4b32a02589

## v9.13.10 - Centrado geometrico del spinner
- Arco vectorial de tres cuartos con radio uniforme y eje explicito (10,10). Pendiente prueba visual Windows.
- Commit: 340b8f270b2f58fa5674aa9a967636ab156df288

## v9.13.10 - Spinner circular de lectura
- Flecha fija en reposo, arco abierto giratorio durante lectura y confirmacion verde al completar. Pendiente prueba visual Windows.
- Commit: a40d3232a6604034971642be237fb4af3e8a3dac

## v9.13.10 - Icono Actualizar mas compacto
- Reduce el icono vectorial al 80% conservando giro y espacio del boton. Pendiente prueba visual Windows.
- Commit: e884c54447e56ca1394a01e5e131a68311e3e33e

## v9.13.10 - Icono vectorial de actualizacion
- Sustituye glifo por trazado circular con centro fijo y giro antihorario. Pendiente prueba visual Windows.
- Commit: da3ffb0acc145b700b565578afd9ab9627bfb1b3

## v9.13.10 - Giro antihorario de Actualizar
- Icono antihorario con caja fija y altura de linea uniforme; pendiente prueba visual Windows.
- Commit: 0b6cdfb003ded6c451070b0b7208fa584d2f9b3c

## v9.13.10 - Musica desactivada temporalmente
- Oculta reproductor y omite inicializacion, descarga y reproduccion musical mediante interruptor interno.
- Conserva codigo y recursos para reactivacion futura. Pendiente prueba Windows.
- Commit: 75bce38173c5bfe71a341bc1e468a096005974c9

## v9.13.10 - Correccion de actualizacion SMART
- Lecturas parciales con filas nuevas no se marcan como fallo total; errores de proveedores quedan en log.
- Icono de dimensiones fijas; evita reiniciar animacion al renderizar tarjetas.
- Manejo de fallo al iniciar lectura. Pendiente prueba Windows.
- Commit: a45d5d8c3d7c9a0af70acdfc8bc3530446d27cb3

## v9.13.10 - Tarjetas SMART compactas y vida util
- Tarjetas oscuras, Segoe UI, boton redondeado y estados de salud por color.
- Vida restante estimada a partir del desgaste disponible de Windows o NVMe SMART; N/D si no disponible. Smartmontools opcional; fallo SMART reportado prevalece.
- Umbrales orientativos 80/100% de desgaste; detalles expandibles. Pendiente prueba Windows.
- Commit: 32393769a8e69e89de3396f5c4d4b2d206899b6d

## v9.13.10 - Panel SMART Black & Gold
- Encabezado DISCOS, subtitulo SMART MONITORING, marco redondeado y separador horizontal.
- Estado de lectura alineado a la derecha; conserva tarjetas SMART completas y boton animado.
- Pendiente comprobacion visual en Windows.
- Commit: 3a4773f5c09f21b3d12f3e46d9bc9cf88946e370

## v9.13.10 - SMART Refresh animado
- Boton superior derecho Black & Gold junto a LIVE con LED pulsante independiente.
- Giro durante lectura manual, confirmacion verde o error durante dos segundos; actualizacion automatica sin animacion del boton.
- Conserva version y cuadricula de discos. Pendiente prueba en Windows.
- Commit: e0bd727cd30e3f48db49b67395c0045aea61f9ab

## v9.13.10 - Cuadricula adaptable de discos
- UniformGrid de dos columnas desde 720 unidades WPF disponibles, una columna por debajo; filas adicionales automaticas.
- Tarjetas de ancho uniforme, margenes y texto adaptable; conserva LIVE y lectura existente.
- Pendiente prueba visual Windows.
- Commit: 4d709ee13ef229afd40b8f690da5ea3db3c0074a

## v9.13.10 - LIVE nitido
- Texto LIVE sin sombra ni fondo; LED independiente con mayor contraste y ciclo de un segundo.
- Pendiente prueba visual Windows.
- Commit: 94ff93a48d58c17d6c3c6af1650aa1d11d13257a

## v9.13.10 - LED LIVE independiente
- Punto LED pulsante independiente; texto LIVE y su resplandor permanecen fijos.
- Commit: 8da374b29468e8930f72812044702d45ec80e846

## v9.13.10 - LIVE neon fijo
- Eliminada la animacion del indicador LIVE de discos; resplandor verde fijo.
- Commit: 4f576f661a8eca05fa253ca019f1d651ce79aca0

## v9.13.10 - Progreso intermedio de inicio
- Etapas de construccion GUI al 50, 60, 68 y 82 por ciento; no son estimaciones de tiempo.
- Build-GUI sigue sincrono; pueden existir pausas entre etapas.
- Commit: 0cc83d78f63377ac04a852778668f6e189f749c3

## v9.13.10 - Altura de bienvenida
- Ventana Smart Startup con altura explicita de 300 para evitar recortes.
- Commit: 7f66af26b150968590ac1811f4601ac6bd6666e2

## v9.13.10 - Correccion visual Smart Startup
- Altura automatica con minimo de 260, texto adaptable y margen de barra de progreso para evitar recortes.
- Commit: 821e5eadc3a42f52d47a1281bdda3033843dd64f

## v9.13.10 - Smart Startup Engine
- Elimina espera artificial de 1700 ms y animacion de progreso fija.
- Bienvenida Black & Gold con etapas reales de autenticacion, catalogo, interfaz y primer render.
- Diagnostico PRO diferido hasta render de ventana principal; permisos intactos.
- Pendiente prueba Windows y medicion de tiempos; Build-GUI sigue siendo sincrono.
- Commit: a24cab5b7ba0a2f36d438b386bf4641a4e859912

## v9.13.10 - LIVE fijo
- Indicador LIVE con opacidad fija; solo pulsa el resplandor neon del indicador.
- Commit: 462a250d2eed257519b305c5643bf6a5607a1e9e

## v9.13.10 - LIVE neon pulsante
- Animacion de opacidad del indicador LIVE completo con resplandor verde neon, ciclo de 1.3 segundos.
- Pendiente prueba visual Windows; no modifica lectura SMART.
- Commit: 91a4cd3933de9eb1a43d2ef738968963509d1f7b

## v9.13.10 - Discos LED LIVE
- Tarjetas alineadas a izquierda, ancho 460 y resplandor verde pulsante en LIVE individual.
- Pendiente prueba visual Windows.
- Commit: 57d4b0dddd22a6cf66a376a03e83582a6096b46f

## v9.13.10 - Tarjetas de discos
- Tipos WPF explicitos para margenes, padding y esquinas; capacidad visible y error de render inicial en panel.
- Pendiente prueba Windows.
- Commit: 8bfc5d7b78e567f90bc7d339ef570d542a60cdc0

## v9.13.10 - Etiqueta Discos
- Nombre del menu: Discos en ES, Drives en EN, sin etiqueta combinada.
- Commit: 46035a4b03fcfb98de1e745b074a9a5a0ba49eb2

## v9.13.10 - Inventario independiente SMART
- Inventario CIM inicial independiente del worker SMART; conserva discos si lectura posterior vacia.
- Consulta CIM inicial sincrona con timeout solicitado de 5 segundos; pendiente prueba Windows.
- Commit: 20ab874f503fe151a537f56813c0a510773667df

## v9.13.10 - Idioma del panel Discos
- Traduccion directa antes del recorrido general; idioma explicito al renderizar tarjetas y reinicio de cache visual por ventana.
- Pendiente validacion WPF en Windows.
- Commit: c74d7b855a22eb991b0de90a6530b0af13f791cf

## v9.13.10 - Selector de idioma
- Clic rapido alterna ES/EN; pulsacion de 500 ms abre selector Auto/ES/EN en login y ventana principal.
- Conserva guardado de preferencia y estilo existente. Pendiente prueba de eventos WPF en Windows.
- Commit: bca916ea40ef603909ef2d81893eb758edfab1a2

## v9.13.10 - Recuperacion de inventario de discos
- Consulta inicial al cargar ventana y respaldo Win32_DiskDrive si Get-PhysicalDisk falla o no devuelve discos.
- No inventa valores SMART; registra errores de lectura y traduccion.
- Pendiente verificar en Windows.
- Commit: 6d8d07aa98d595500d556295e2772e299ad14490

## v9.13.10 - Smart Shutdown
- Solicita cancelacion asincrona de consultas SMART y diagnostico durante despedida; conserva Dispose final y no cancela instalaciones.
- Pendiente medir tiempo de cierre en Windows.
- Commit: 27e5021e9237fcd4554a3de7a631d196d65625aa

## v9.13.10 - Discos y cierre
- Estado de inventario vacio bilingue con opcion de reintentar; protege estado dinamico de traduccion general.
- Detiene temporizadores adicionales antes de despedida; conserva limpieza de recursos.
- Pendiente prueba Windows y medicion del cierre.
- Commit: dcdbce3340a7e6185cc26e1d9c746442abe383c7

## v9.13.10 - Inventario Debloat
- Cuenta identidades AppX unicas del catalogo contra paquetes del usuario actual.
- Conserva ultima lectura valida ante errores y al navegar; N/D si no hay lectura valida.
- No equivale al inventario completo Win32. Pendiente validacion Windows.
- Commit: 1e3fa59dc341de47cc8409dc71db81c028c24198

## v9.13.10 - Fast Diagnostics
- Precarga asincrona PRO antes de mostrar ventana principal; conserva ultimo resultado valido en memoria y al cambiar idioma.
- Evita repetir consulta al navegar; actualizacion manual y automatica conservadas.
- Primera lectura depende del hardware; pendiente prueba Windows.
- Commit: d704e674342447e82c600514dd174059e9d156a4

## v9.13.10 - Recuperacion de deteccion SMART
- Restablece inicio del temporizador y comprobacion adaptativa de seleccion; no consulta discos fuera de su pestaña.
- Pendiente comprobar deteccion en Windows.
- Commit: 1c2ba9f7651332b086e75f1483c90087d34adf92

## v9.13.10 - Despedida transparente
- Reutiliza logo con canal alfa, brillo dorado y texto final ES/EN.
- Detiene temporizadores de monitoreo antes de despedida al cerrar; conserva animacion y limpieza existente.
- Pendiente validacion Windows.
- Commit: b2070c0c3b87905215792a66661b5393b8eea994

## v9.13.10 - Indicadores y carga bajo demanda
- Seis indicadores dorados de modulos de rendimiento, bilingues; diagnostico gris para FREE.
- Temporizador SMART detenido fuera de Discos o con ventana minimizada; reactivacion al volver.
- Indicadores representan disponibilidad, no mediciones de rendimiento. Pendiente prueba Windows.
- Commit: e8158fae7c036840ab18f29330681ab12a7ed703

## v9.13.10 - Cache visual y traduccion
- Las tarjetas SMART existentes se actualizan sin crear controles WPF nuevos; construccion solo al cambiar inventario.
- Panel de rendimiento con traduccion inmediata ES/EN y descripcion de modulos existentes.
- Pendiente prueba Windows y mediciones.
- Commit: 11153a244f9294b935343bb45a4d6c9e95354ed4

## v9.13.10 - Despedida y diagnostico
- Despedida compartida entre cierre normal y cierre de sesion; cierre tras animacion original.
- Diagnostico PRO evita consultas duplicadas durante cinco segundos; refresco manual conserva prioridad.
- Pendiente validacion WPF en Windows.
- Commit: a9721bc7b54389b6bf7c1382f8dbc6959cf1502f

## v9.13.10 - Smart Performance (incremental)
- Panel de rendimiento en Configuracion para FREE y PRO, con CPU y RAM del proceso.
- Muestreo de metricas solo cuando el panel es visible; refresco SMART adaptativo de 3/10 segundos.
- Permisos existentes intactos; pruebas Windows pendientes.
- Commit: 86b8ce5d21bb2008279ae099bf27e0b856ca0d94


## v9.13.10 - Disk UI refinement
- Hidden the global CWDisksLiveBadge container; per-drive LIVE indicators remain unchanged.
- Language changes reuse existing disk cards instead of forcing a full rebuild.
- Source commit: 5a3b7c996f930d60d96168fd525983f6b09f6928
- Windows runtime and performance measurements pending.

## v9.13.9 — RKT Music Edition
- RKT - Cumbia como pista predeterminada, descarga inicial y cache local MP3.
- Cinco pistas, controles existentes, bucle y volumen inicial del 20%.
- Commit: 03f4b97d1f07e1c59235aac185214cf50c60a5bc.


## v9.13.8 — Despedida
- Pantalla Black & Gold tras cerrar la sesion local, con logo, barra de despedida de 2,8 segundos y cierre automatico.
- Informa si no se pudo confirmar el cierre remoto; sonido de sistema opcional.
- Commit: 32739009e3bf4620c84fea6c8d2e676e51d67406.


## v9.13.7 — Mi cuenta
- Ventana personalizada de cierre de sesión con logo, etiquetas FREE/PRO, licencia verificada y vencimiento ART.
- Temas claro/oscuro, bordes redondeados, iluminación hover y sonido de sistema opcional.
- Se conserva la lógica de cierre de sesión.
- Commit: 016f650c38faf496b45ac0e2743af94f21a5be82.


## v9.13.6 — Etiquetas de licencia
- Se elimina el texto redundante CW-WinOptimizer | FREE / PRO del login.
- Tras autenticar, se muestra FREE plateado o PRO dorado con corona según la licencia verificada.
- Commit: 374e5103f2c4ea3826b65ce303192b97fbddfcc1.


## v9.13.5 — Login Black & Gold
- Encabezado CW TECH con reflejo metálico animado cada 2,8 segundos.
- Línea divisoria dorada y subtítulo WINOPTIMIZER.
- Se conserva el logo original y su efecto existente, sin modificar la autenticación.
- Commit: e1dd126b965368851592d621a1372025c4f51ad4.

## v9.13.4 — Corrección de idioma SMART LIVE
- Reconstrucción de tarjetas de discos al alternar ES/EN y traducción del estado de análisis.
- Commit: `bc966fc202664ab438616b530f2b2d400fb52876`.

## v9.13.3 - LIVE individual por disco
- Cabecera verde bilingue con icono e indicador LIVE dentro de cada tarjeta SMART.
- Conserva actualizacion de valores sin reconstruir tarjetas. Pendiente prueba Windows.
- Commit: 75d7eb0933a20a85ada64ce58232e492f8c4310d.

## v9.13.3 - Cabecera SMART LIVE
- Cabecera verde bilingue de monitoreo en tiempo real con indicador LIVE tras lectura y OFF ante error.
- Conserva tarjetas y consultas existentes. Pendiente validacion visual Windows.
- Commit: 119cd7781d1bd95879274abcb93241b22302343a.

## v9.13.3 - SMART LIVE sin recarga visual
- Conserva tarjetas visibles y actualiza valores y etiquetas existentes; reconstruye solo al cambiar inventario.
- Evita alternar estado de analisis durante consultas automaticas.
- Pendiente validacion visual y rendimiento Windows.
- Commit: 51dff507d1d253a7360102c55cc54114934f13ab.

## v9.13.3 - Monitor SMART en vivo
- Intervalo de consulta de 1 segundo en pestaña Discos; comprobacion de finalizacion cada 200 ms.
- Conserva lectura real y evita consultas superpuestas. Pendiente prueba de rendimiento Windows.
- Commit: 5994c041f10aef025467050ea7dcad8de504b2b3.

## v9.13.3 - SMART NVMe nativo
- Consulta de solo lectura del registro de salud NVMe mediante IOCTL_STORAGE_QUERY_PROPERTY; temperatura, horas y desgaste.
- Identifica el disco por numero de serie y muestra la fuente de lectura. Conserva alternativas Windows y smartctl.
- Pendiente compilacion y prueba fisica en Windows.
- Commit: 36c861815228fa46d776389899d3ad8bcb885eae.

## v9.13.3 - SMART UI 2
- Tarjetas compactas alineadas a la izquierda y revision visible con hora de lectura.
- Temporizador condicionado a la seleccion de la pestaña Discos.
- Pendiente prueba Windows; no modifica la fuente de temperatura.
- Commit: 557f818419069c7097b879a28008427adfea1439.

## v9.13.3 - Correccion BOM
- Elimina el caracter BOM inicial del script para ejecucion mediante irm e iex.
- Commit: 79878f4444c9485b68fbb2baec5169b8399175e4.

## v9.13.3 - Diseno de tarjetas SMART
- Tarjetas redondeadas doradas de dos columnas, temperatura destacada, estado coloreado y hora de lectura por disco.
- Conserva consultas SMART y traduccion ES/EN. Pendiente validacion visual Windows.
- Commit: 1f0b5bf7fa9c5173c7ba827caf89410e11b1d8f6.

## v9.13.3 - Discos: icono y lectura SMART
- Restaura el icono lateral y agrega hora de ultima lectura y consulta al entrar al menu.
- Consulta SMART opcional mediante smartctl ya instalado, con coincidencia de numero de serie; conserva alternativa Windows.
- Pendiente validacion Windows y compatibilidad SN770.
- Commit: 8c1af7f47bb232df75c5a6f53c8e1fb5ed068ca8.

## v9.13.3 - Discos y cola Debloat
- Nueva pestaña Discos con consulta de inventario y contadores de fiabilidad en segundo plano, solo lectura.
- Cola secuencial de instalaciones WinGet seleccionadas, confirmacion conjunta y contador pendiente.
- Pendiente compilacion y pruebas Windows; SMART depende del controlador.
- Commit: f84ac90cc9aa1ab5853936bab28cd78064a9c123.

## v9.13.3 - Sincronizacion visual Debloat
- Excluye botones y estados dinamicos del cache de traducciones y refresca acciones al cambiar idioma.
- Pendiente validacion Windows.
- Commit: 3bef8bcf6654910ed2752b5951f34e46fc1a0ead.

## v9.13.3 - Etapas de progreso WinGet
- Interpreta mensajes de descarga e instalacion, cantidades transferidas y porcentajes reportados; elimina secuencias ANSI.
- Mantiene progreso indeterminado si no hay medicion. Pendiente prueba Windows.
- Commit: 6aa21e53378c9f7f3b5bfc503b5fcabe4fc01fc7.

## v9.13.3 - Panel visual de instalacion optimizada
- Cabecera Debloat con rayo dorado, estado activo y texto ES/EN.
- Indicador por operacion junto al progreso existente; conserva medicion real.
- Pendiente compilacion y validacion visual Windows.
- Commit: 12705e533e0e7d87c177d6825e1a9d7c96197f7b.

## v9.13.3 - Rendimiento Debloat (pruebas)
- Cache de ruta WinGet y reutilizacion de inventario AppX al ocultar indicadores finalizados.
- Evita releer salida de progreso sin cambios de longitud y registra duracion de operaciones.
- No cambia fuentes, verificaciones ni velocidad de red; pendiente prueba Windows.
- Commit: f3cfae34e098fbff6c433a88322483812889490b.

## v9.13.3 - Porcentaje visual Debloat
- Porcentaje medido de descarga alineado a la derecha; puntos suspensivos cuando no hay medicion y 100% al completar.
- Pendiente compilacion y prueba visual Windows.
- Commit: 433c3ee0e67e5afe6b872296a9da19394c65e892.

## v9.13.3 - Compatibilidad multimarcas (pruebas)
- Amplia seleccion de sensores GPU AMD Radeon, Intel y NVIDIA y proveedores WMI opcionales.
- Aisla errores de lectura por dispositivo. Conserva LibreHardwareMonitor 0.9.6 y NVIDIA-SMI.
- Pendiente compilacion y pruebas fisicas; no garantiza todos los modelos.
- Commit: 6d6c359c9e19ea00d28c61a27f69caa2faae178c.

## v9.13.3 - Lectura alternativa CPU (pruebas)
- Consulta opcional de sensores WMI existentes y deteccion de DLL en subcarpetas.
- No modifica protecciones de Windows ni cambia la biblioteca 0.9.6.
- Pendiente prueba en Ryzen 5 5500X3D y compilacion.
- Commit: f5598814056b5da21b044bb5c20a94716521ed9b.

## v9.13.3 - Compatibilidad de sensores (pruebas)
- Descarta temperaturas invalidas de CPU/GPU y agrega alternativa NVIDIA-SMI con limite de espera y cache de cinco segundos.
- Commit: 82d72eeb10f78c20a37e8eeae732ca4ca374fd1e.
- Pendiente validacion Windows; NVIDIA-SMI requiere controlador compatible.
- Correccion anterior Debloat: verificacion de paquete y detalle WinGet (40f75564109c1ab019e5dbe9c972266a6558105d).

## v9.13.3 - Progreso Debloat (pruebas)
- Captura salida WinGet y calcula porcentaje de descarga cuando informa bytes descargados y totales.
- Indicador indeterminado cuando no hay medicion, estado final y barra temporal de exito/error.
- Commit: 639b71dfaca79095bfab3d6e355b09a10a8b631d.
- Pendiente validar compilacion y salida real de WinGet en Windows.

## v9.13.3 - Revision visual Debloat
- Iconos nativos asignados explicitamente a las 40 aplicaciones (no logotipos oficiales).
- Tarjetas agrupadas y separadores internos; colores de acciones restaurados tras cambio de tema.
- Commits: 29793b9c4daf34a3ab2fa0c7568f25fdc12f3aea y 5d068737bb553bac67364152ac43fea5214344ba.
- Pendiente validacion visual y compilacion Windows.

## v9.13.3 - Recuperacion Debloat (pruebas)
- Recuperacion AppX si existe un manifiesto local de un paquete registrado en Windows.
- Reemplazos explicitos Outlook y Teams, estados y errores visibles; conserva hover y progreso.
- Pendiente compilacion y pruebas funcionales en Windows.
- Commit: 5cda265805dcfee9aa85f6a4c12f54ff8a3e2e9d.

## v9.13.3 - Revision de pruebas Debloat
- Amplia el catalogo de identificadores de reinstalacion de 18 a 28; disponibilidad y deteccion pendientes de pruebas Windows.
- Hover dorado dirigido al borde del boton, sin iluminar toda la fila; flecha de instalacion.
- Mantiene version fija v9.13.3.
- Commit: 36606e8c1808aeae428dd06d6a40ff6cf23c34f3.

## v9.13.3 - Paquetes Debloat
- Agrega identificadores para Teams, Outlook, Get Help y Office Hub; disponibilidad pendiente de comprobacion en Windows.
- Botones sin identificador muestran No disponible y explicacion.
- Commit: 42e99b1bf6b0202489a2d255a2a20c5c9e078b2f.

## v9.13.2 - Hover Debloat
- Resaltado dorado de botones al pasar el cursor y menor opacidad de botones deshabilitados.
- Pendiente validacion visual en Windows.
- Commit: 8d43d835c435cdaf0e11cf47d7cddb706c8b7ef4.

## v9.13.1 - Estilo Debloat
- Iconos diferenciados, botones redondeados y colores de acciones.
- Commit: ff8c32213e0c7fa758ae1402474338a581e72e58.
- Pendiente comprobacion visual en Windows.

## v9.13 - Nuevo formato Debloat
- Filas individuales con icono generico, estado, botones de instalar/desinstalar, resaltado dorado y progreso indeterminado.
- Instalacion WinGet para 14 IDs configurados; desinstalacion individual del usuario actual mediante Appx.
- Pendiente validacion visual y funcional en Windows.
- Commit: 81611f6e4aab65cd8e274abb2b492d901946e4f6.

## v9.12.2 - Diagnostico
- Manejo de resultados del trabajador de diagnostico y filas N/D como respaldo; registro de errores.
- Conserva Debloat WinGet. Pendiente prueba funcional en Windows.
- Commit: 2a6129396d42bde867aa76ea7ffef602a1bb0f95.

## En desarrollo (v9.11) - Contador de diagnostico
- Contador MM:SS, barra de progreso e indicador verde durante un segundo tras actualizar; reinicio manual y pausa fuera de Diagnostico (fa9579d).
- Pendiente validar interfaz y compilacion en Windows.

## En desarrollo (v9.11) - Auto Refresh
- Selector de actualizacion automatica: desactivado, 5/10/30 segundos, 1/5/10/20/30 minutos. Temporizador activo solo en Diagnostico (c8e39df).
- Correccion de identificacion de monitores y manejo de errores (d00311d).
- Pendiente validar interfaz, temas y rendimiento en Windows.

## En desarrollo (v9.11) - Modo BIOS
- Deteccion automatica del modo de arranque UEFI/Legacy mediante GetFirmwareType, con registro como respaldo (9c073f2).
- Consulta de solo lectura; pendiente validacion en Windows.

## En desarrollo (v9.11) - HAGS y diagnostico
- Consulta nativa WDDM 2.7 de HAGS, estados ES/EN y registro como evidencia secundaria (cfa4ef6).
- Tema inicial segun Windows y refresco del idioma (e691a18).
- Filas unificadas de monitores (af9d329).
- Correccion de sintaxis de colores (8e072a1).
- Pendiente validar en Windows y compilacion EXE.

## En desarrollo (v9.11) - Diagnostico avanzado
- Menu lateral con iconos y diagnostico de solo lectura (a5b8254).
- Filas de estado, colores, TPM y BIOS alternativa (564124c).
- Evidencia de recursos PCIe, nombres de monitores y diagnostico incluido en COPY SYSTEM INFO (838461c).
- ReBAR efectivo, frecuencia actual por monitor y traduccion completa pendientes de validacion e implementacion.

## En desarrollo (v9.11) - Monitores y BIOS
- Enumeracion de monitores activos por EDID y frecuencia maxima anunciada, cuando disponible.
- Listado separado de pantallas principal/secundaria y resolucion.
- Consulta alternativa de BIOS mediante registro de Windows.
- Commit: f64ee71daf4d37f22972a6747afff997228a5f8c.

## En desarrollo (v9.11) - Copiar informacion del sistema
- Boton en INICIO para copiar CPU, GPU, driver, RAM, placa madre, BIOS, Windows y modo de pantalla disponible.
- Sin claves ni numeros de serie.
- Commit: e34c6e33a177237b4085fd6c1967b3d88e8eeb8b.

## En desarrollo (v9.11) - Correccion de temperaturas
- CPU y GPU seleccionan exclusivamente sensores Temperature.
- GPU prioriza el nucleo y no sustituye su temperatura por carga, frecuencia, memoria o hotspot.
- Si no hay sensor compatible se muestra no disponible.
- Commit: 1d6913361bb411fa1464768fa90a66ef96c3d70e.

## En desarrollo (v9.11) - Tarjeta de Windows
- Tarjeta compacta junto a la placa madre, con logo, activacion en color, canal de licencia, version y arquitectura.
- Commit: 2d4756d232202b97cfd4f56e51af3963009a3ff4.

## En desarrollo (v9.11) - Estado de Windows
- Consulta de estado de licencia de Windows mediante CIM, sin modificar la activacion.
- Informacion de producto y canal de licencia, con boton de consulta manual.
- Commit: 9ba1d95ac1fe7e5f78195d24b767d5fa5bd23836.

## v9.11 - Control de altura de sensores
- Deslizador Achicar/Agrandar vinculado a la altura del listado.
- Altura inicial de 340 unidades WPF; rango de 100 a 650.
- Se conserva el control de arrastre vertical.
- Commit: 34f7b655af96fd27eb10613c57ab685885fed17a.

## v9.10 - Panel de sensores ajustable
- Altura inicial de la lista de sensores ampliada de 150 a 240 unidades WPF.
- Control de arrastre vertical con limites de 100 y 650 unidades.
- Commit: 1569e3a1c2502dbf45a9d093b6470402e0874850.

## v9.9 - Barra de acciones contextual
- Botones inferiores visibles solo en Privacidad, Desbloat, Gaming y Servicios.
- Consola de actividad conservada en todas las pestanas.
- Commit: 396617d632f0a1c1b3f9a8721e52bdc16d2449e1.

## v9.8 - Reproductor centrado
- Barra superior con columnas laterales simetricas y controles de musica centrados.
- Reloj, idioma, actualizaciones y tema alineados a la derecha.
- Commit: 5a48a52c0168e3e1407b0b7500593fc1de7253b7.

## v9.7 - Interfaz adaptable y reproductor compacto
- Controles de musica compactos, pista anterior/siguiente y menu de volumen.
- Inicio maximizado y menor altura de consola y paneles termicos.
- Commit de implementacion: 8c1eca7b20d4fb11c35d02204dce48e9d9f6cfe2.

## v9.6.3 – Ventana de actualizaciones

- Dialogo WPF negro y dorado con versiones instalada y disponible.
- Distingue ausencia de Release (404) de otros errores de consulta.
- Botones y mensajes bilingues; apertura manual de GitHub.

## v9.6.2 – Reparacion de sintaxis

- Elimina el fragmento duplicado posterior al final del programa.
- Conserva el bloque principal y el comprobador de actualizaciones.
- Pendiente de validacion y compilacion Windows.

## v9.6.1 – Correccion de compilacion

- Restaura el bloque completo del comprobador de actualizaciones y la inicializacion del selector de tema.
- Mantiene la validacion de sintaxis antes de compilar.

## v9.6 – Consulta de actualizaciones

- Boton de consulta de versiones estables mediante GitHub Releases.
- Mensajes en espanol e ingles y apertura de la pagina oficial con confirmacion.
- No descarga ni ejecuta actualizaciones automaticamente.
- Pendiente de compilacion EXE y prueba en Windows.

## v9.5 – Restauracion del tema oscuro

- Conserva y restaura los colores originales al alternar temas.
- Evita modificar elementos internos de plantillas WPF.
- Mantiene las correcciones UTF-8 y sensores de v9.4.
- Pendiente de prueba visual en Windows.

## v9.4 – Correcciones visuales

- Guarda el script en UTF-8 con BOM para lectura desde archivo en Windows PowerShell 5.1.
- Corrige el estado del sensor CPU segun disponibilidad e idioma.
- Actualiza el mensaje de version del registro.
- Conserva diseno, banderas y reproductor. Pendiente de prueba Windows.

## v9.3 – Corrección de archivos multimedia

- Elimina referencias a MP3/M4A antiguos.
- Regenera pistas WAV ausentes o de tamaño incorrecto.
- Permite reintentar desde Play y elimina ventanas emergentes de error.
- Conserva las pistas anteriores; nuevos arreglos pendientes. Pendiente de prueba Windows.

## v9.2 – Corrección del selector de música

- Corrige el ámbito del evento Tracks eliminando GetNewClosure.
- Usa el botón emisor como PlacementTarget del menú.
- Conserva las cuatro pistas y el diseño. Pendiente de prueba en Windows.

## v9.1 – Reproductor uniforme

- Reproductor con controles alineados, botones oscuros y bordes dorados redondeados.
- Etiqueta Original en lugar de MP3 / M4A.
- Conserva selector de pistas y controles. Pendiente de prueba Windows.

## v9.0 – Selector de musica

- Boton Tracks con cuatro variantes instrumentales originales generadas localmente.
- Guarda la pista elegida y conserva volumen, pausa y repeticion.
- Sustituye el selector de archivos externos. Pendiente de prueba Windows.

## v8.9 – CW Arcane Ambient

- Genera una pista instrumental original WAV de 32 segundos en el primer inicio.
- No requiere archivos musicales externos ni distribuye la obra de FiftySounds.
- Mantiene el reproductor y la repeticion existentes. Pendiente de prueba Windows.

## v8.8 – Musica Arcane

- Detecta Arcane.mp3 en Descargas como musica predeterminada local.
- Conserva reproduccion automatica y controles existentes.
- No distribuye el archivo de audio. Pendiente de prueba Windows.

## v8.7 – Deteccion automatica de musica local

- Busca el archivo El Federal - La Mona Jimenez Y Gustavo Cordera.m4a en Downloads y lo copia a la carpeta local si falta.
- Conserva el reproductor integrado y el inicio automatico.
- No publica audio ni descarga canciones. Pendiente de prueba Windows.

## v8.6 – Audio local predeterminado

- Resuelve ruta absoluta del archivo multimedia antes de abrirlo.
- Busca El Federal.m4a en la carpeta local de la aplicacion al iniciar.
- No incluye audio en GitHub; requiere preparacion local una vez. Pendiente de pruebas Windows.

## v8.5 – Diagnostico de audio

- Muestra la excepcion de reproduccion en ventana y registro de errores.
- Recomienda probar MP3 estandar si falla el audio.
- No corrige aun la causa del fallo M4A; pendiente de prueba Windows.

## v8.4 – Audio M4A

- Admite seleccion local MP3 y M4A y conserva el nombre y formato para el siguiente inicio.
- Mantiene autoplay, repeticion, pausa, mute y volumen.
- No distribuye archivos musicales. Pendiente de prueba de codecs en Windows.

## v8.3 – Reproductor en encabezado central

- Reubica el panel musical entre el logo y los controles de idioma y horario.
- Reduce su ancho a 250 px y conserva los controles MP3 existentes.
- Pendiente de comprobacion visual en Windows.

## v8.2 – Reproductor compacto

- Panel negro y dorado con bordes redondeados, icono musical y controles en dos filas.
- Conserva reproductor MP3 local, autoplay y repeticion.
- Botones de texto Play/Pause y Mute/Unmute; pendiente de pruebas visuales en Windows.

## v8.1 – Musica de fondo

- Reproductor MP3 local con seleccion de archivo, autoplay, bucle, pausa, silencio y volumen inicial 20%.
- Guarda copia local del MP3 seleccionado para siguientes sesiones; no incluye canciones.
- Controles Play/Pause y Mute/Unmute en ingles; pendiente de pruebas Windows.

## v8.0 – Tooltip de estado

- Mensaje flotante oscuro sobre LED y texto, con título, descripción y estado en color.
- Traducción español/inglés y acceso al diagnóstico cuando hay errores.
- Pendiente de pruebas visuales en Windows.

## v7.9 – Estado operativo

- Nuevo texto verde: Todo funciona correctamente / Everything is working correctly.
- Conserva LED animado, detección y diagnóstico de errores.
- El estado indica ausencia de errores registrados por la aplicación, no una comprobación integral de Windows.
- Pendiente de pruebas en Windows.

## v7.8 – Diagnóstico de errores

- Clic en LED rojo o texto de error abre diagnóstico.
- Historial de hasta 100 eventos por sesión, fecha, gravedad, componente estimado y mensaje original.
- Copiar errores y cerrar; sin botones nuevos en encabezado.
- Pendiente de pruebas en Windows.

## v7.7 – Indicador de estado

- Eliminado el botón de prueba LED y la simulación de errores.
- Conservado el indicador animado y los estados reales en español e inglés.
- Pendiente de pruebas en Windows.

## v7.6 – Estado bilingüe

- Diferencia Error detectado / Error detected de Error simulado / Simulated error.
- Prioriza errores reales y conserva animación y estado normal.
- Pendiente de pruebas en Windows.

## v7.5 – Prueba LED

- Botón Probar LED / Test LED junto al estado.
- Simula el estado rojo y permite finalizar la prueba sin modificar Windows.
- Conserva errores reales y registra la simulación por separado.
- Pendiente de pruebas Windows.

## v7.4 – Logo circular

- Recorte circular WPF del logo del encabezado, con esquinas transparentes.
- Conserva imagen original y tamaño de 46 px; no modifica el archivo fuente ni el icono de ventana.
- Pendiente de pruebas visuales en Windows.

## v7.3 – Detección ampliada de errores

- Incluye avisos de sensores, dashboard, recursos, energía, historial e inventario según mensajes registrados.
- Registra códigos WinGet distintos de cero y excepciones de recuperación/desinstalación.
- Conserva estado rojo y detalle del último error durante la sesión.
- No distingue todos los códigos de cancelación ni detecta excepciones silenciadas; pendiente de pruebas Windows.

## v7.2 – Indicador de errores

- LED rojo y texto Error cuando Write-Log registra un mensaje rojo.
- Tooltip con el último error; conserva la animación.
- Estado persistente durante la sesión; reiniciar restablece el indicador salvo nuevos errores.
- No detecta todos los fallos de Windows ni excepciones no registradas. Pendiente de pruebas Windows.

## v7.1 – Estado debajo del nombre

- Aplica la opción 1: LED y estado debajo de la versión, alineados a la izquierda.
- Conserva animación WPF, idiomas y colores por tema.
- Pendiente de pruebas visuales en Windows.

## v7.0 – Animación LED

- Sustituye el parpadeo por una animación WPF de opacidad con transición sinusoidal de 850 ms por fase.
- Conserva el estado bilingüe y los colores por tema.
- La animación puede continuar durante bloqueos de interfaz; no es una prueba de respuesta del hilo principal.
- Pendiente de pruebas visuales en Windows.

## v6.9 – Estado de actividad

- Texto En funcionamiento / Running junto al LED verde intermitente.
- Color adaptado al tema claro y oscuro.
- Pendiente de pruebas visuales en Windows.

## v6.8 – CW WinUtil-Optimizer

- Nuevo nombre visible en encabezado y título de ventana.
- Conserva LED verde, nombre de archivo, repositorio y rutas de datos existentes.
- Pendiente de pruebas visuales en Windows.

## v6.7 – Indicador de actividad

- LED verde intermitente junto al título, con brillo y tooltip bilingüe.
- Alterna intensidad cada 750 ms mediante DispatcherTimer; se detiene al cerrar.
- Indica actividad de la interfaz, no tareas de optimización. Pendiente de pruebas Windows.

## v6.6 – Historial de reinstalaciones

- Elimina entradas coincidentes y duplicadas tras una instalación WinGet con código 0.
- Conserva entradas cuando WinGet falla o se cancela.
- Guarda una copia del historial y cierra la ventana para recargarla al abrir.
- No reconcilia instalaciones externas o locales; pendiente de pruebas Windows.

## v6.5 – Reinstalación de WinRAR

- Reconoce variantes del nombre registrado de WinRAR con versión y arquitectura.
- Conserva el identificador RARLab.WinRAR y el comando de instalación exacto.
- Pendiente de prueba en Windows.

## v6.4 – Referencia GitHub

- Reconoce el SHA-256 publicado para FACEIT Demo Auto Manager v1.1.0.
- Muestra coincidencia de integridad sin confundirla con una firma digital válida.
- Mantiene el bloqueo de instaladores sin firma; referencia fija, no consulta dinámica.
- Pendiente de pruebas Windows.

## v6.3 – Comparación SHA-256

- Calcula y muestra SHA-256 de instaladores bloqueados.
- Permite comparar con una referencia proporcionada por el usuario.
- No autentica la fuente del hash ni habilita ejecución sin firma válida.
- Pendiente de pruebas Windows.

## v6.2 – Diagnóstico de firma digital

- Ventana oscura con aviso amarillo, nombre del archivo y motivo de bloqueo en ES/EN.
- Detalles Authenticode con ruta, estado y mensaje de Windows.
- Conserva bloqueo de firmas ausentes o inválidas y confirmación verde para firmas válidas.
- Pendiente de pruebas Windows.

## v6.1 – Confirmación visual

- Ventana personalizada oscura con título dorado, ruta y firmante.
- Botón verde Instalar con flecha de descarga y botón Cancelar, en ES/EN.
- Conserva validación de firma digital; pendiente de pruebas Windows.

## v6.0 – Instalador local

- Abre instaladores EXE y MSI locales con firma Authenticode válida y confirmación del usuario.
- Muestra ruta y firmante; bloquea archivos sin firma válida.
- No verifica la correspondencia entre instalador y programa ni el resultado final de instalación.
- Pendiente de pruebas Windows.

## v5.9 – Reinstalación WinGet

- Botón Reinstalar con confirmación para siete nombres de programas asociados a identificadores WinGet conocidos.
- Conserva opciones de búsqueda para otros programas.
- Muestra resultado y código de salida; no verifica instalación ni cambia estado automáticamente.
- Pendiente: fuentes oficiales adicionales, ejecución de instaladores locales y pruebas Windows.

## v5.8 – Opciones de recuperación

- Búsqueda WinGet por nombre sin sufijo de versión.
- Búsqueda web de página oficial y selector de instalador local que abre su ubicación.
- Menú bilingüe; no ejecuta instaladores automáticamente ni verifica sitios oficiales.
- Pendiente de pruebas Windows y reinstalación directa.

## v5.7 – Corrección JSON

- Enumera individualmente los elementos de inventario e historial al leer JSON.
- Filtra registros con nombres no escalares y conserva una copia de seguridad antes de limpiar el historial.
- Pendiente de validación en Windows.

## v5.6 – Detección externa

- Inventario persistente de programas registrados en Windows.
- Comparación al iniciar y cada 60 segundos mientras la aplicación está abierta.
- Candidatos de desinstalación pendientes de verificar; deduplicación por nombre y versión.
- No detecta eliminaciones anteriores al primer inventario ni garantiza distinguir cambios de nombre durante actualizaciones.
- Pendiente de pruebas Windows.

## v5.5 – Diagnóstico de historial

- Inicializa el archivo JSON sin sobrescribir historial existente.
- Registra ruta y confirmación de guardado.
- Admite desaparición de la entrada original como señal adicional.
- Mensaje bilingüe para historial vacío.
- Pendiente de pruebas Windows; no recupera registros anteriores inexistentes.

## v5.4 – Corrección de historial

- Guarda resultados de desinstalación con códigos 0, 1641 y 3010 aunque permanezca la entrada original.
- Distingue registros verificados y pendientes de verificación.
- No recupera desinstalaciones previas no registradas; pendiente de pruebas Windows.

## v5.3 – Tarjetas de historial

- Diseño oscuro con tarjetas, icono genérico, nombre, peso, estado y fecha.
- Botón verde de búsqueda WinGet por programa y filtro de búsqueda.
- Pendiente: reinstalación directa, tema claro y validación Windows.

## v5.2 – Historial de desinstalaciones

- Historial JSON local para desinstalaciones con código cero y entrada original ausente.
- Ventana bilingüe con buscador y datos del programa.
- Consulta exacta de paquetes WinGet para revisión; no instala automáticamente.
- Pendiente: reinstalación directa, página oficial, temas y pruebas Windows.

## v5.1 – Leyenda bilingüe

- Ejemplos de peso junto a los cinco indicadores.
- Traducciones ES/EN integradas en Set-CWLanguage, con separadores decimales de los ejemplos adaptados.
- Pendiente de validación visual en Windows.

## v5.0 – Leyenda compacta

- Cinco indicadores compactos en español, sin rangos ni texto bilingüe duplicado.
- Pendiente de validación visual y traducción dinámica.

## v4.9 – Leyenda de peso

- Leyenda bilingüe de colores y rangos encima del buscador de programas.
- Pendiente de validar colores tras aplicar temas en Windows.

## v4.8 – Detalles de programas

- Unidades automáticas MB/GB y orden numérico por tamaño.
- Fecha dd/MM/yyyy y orden cronológico.
- Columna descripción basada en comentarios registrados, con nombre como alternativa.
- N/D para tamaños y fechas desconocidos.
- Pendiente de validación visual en Windows.

## v4.7 – Indicadores de peso

- Colores en la columna MB según tamaño estimado: verde oscuro <100 MB, verde claro <500 MB, amarillo <1000 MB, rojo desde 1000 MB.
- Tamaño desconocido sin estimación inventada.
- Pendiente de validación visual en Windows.

## v4.6 – Revision de carpetas

- Permite revisar y confirmar carpetas de instalación registradas cuyo nombre difiere del programa.
- Conserva restricciones de Program Files, componentes protegidos, enlaces y otras instalaciones registradas.
- Confirmación con No por defecto.
- Pendiente: escaneo AppData/ProgramData, ventana unificada y pruebas Windows.

## v4.5 – Diagnóstico de carpetas

- Detalla las comprobaciones de elegibilidad de carpetas residuales.
- Permite abrir carpetas elegibles para revisión manual sin relajar las restricciones de eliminación.
- Pendiente de validación en Windows.

## v4.4 – Limpieza de carpetas residuales

- Confirmación individual para mover a la Papelera carpetas elegibles tras desinstalación con código cero.
- Restricción a carpetas directas de Program Files con nombre exacto del programa, sin registros de instalación restantes ni enlaces detectados.
- Conserva revisión y respaldo de registros de v4.3.
- Pendiente de pruebas en Windows; no incluye una ventana unificada de residuos.

## v4.3 – Revision de residuos

- Revisión de la entrada exacta de desinstalación tras código de salida cero, excluyendo MSI y componentes protegidos.
- Confirmación individual y exportación REG antes de eliminar entradas sin subclaves.
- Aviso de carpeta de instalación restante, sin eliminación automática.
- Pendiente de pruebas en Windows; no es un escaneo integral de residuos.

## v4.2 – Corrección de sintaxis

- Reconstrucción del controlador de desinstalación desde v4.0; corrección de expresiones regulares y eliminación de código duplicado accidentalmente.
- Pendiente de validación en PowerShell de Windows.

# CW-WinOptimizer – Historial de actualizaciones

Este historial se genera automáticamente cada vez que publicás cambios en la rama `main`.

<!-- AUTO-CHANGELOG -->

<!-- commit:e5c091d88712e4d7bd6ffa6b197ce87df317cc16 -->
### **Document Taskbar Icon Fix (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e5c091d88712e4d7bd6ffa6b197ce87df317cc16)

<!-- commit:9c65748cf32a5ccf2d1a11628622fae563b7fc66 -->
### **Document Setup Icon Clarity (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/9c65748cf32a5ccf2d1a11628622fae563b7fc66)

<!-- commit:9a03cbf0eed721c7f068203bc9af557cdb7a587d -->
### **Preserve gold icon clarity using high-resolution master and proportional scaling**

- `~ .github/workflows/build-installer.yml` (+5 / -0)
- `~ installer/README.md` (+3 / -0)
- `~ installer/TransparentIcon.cs` (+86 / -48)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 3
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/9a03cbf0eed721c7f068203bc9af557cdb7a587d)

<!-- commit:b5aab0499ffc9d60a5ecc0e94e437476a67b68da -->
### **Document window visual identity (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b5aab0499ffc9d60a5ecc0e94e437476a67b68da)

<!-- commit:4226e3c235a7ccd7abf77962e356723296b58189 -->
### **Document Setup IconFix (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4226e3c235a7ccd7abf77962e356723296b58189)

<!-- commit:0824c0d37f70e006d2ee95ab052ba6d6da2bdcad -->
### **Verify transparent Explorer and Properties icons in compiled Setup and launcher (v9.13.10)**

- `~ .github/workflows/build-installer.yml` (+1 / -1)
- `~ installer/CW-WinOptimizer.iss` (+1 / -1)
- `~ installer/README.md` (+3 / -0)
- `~ installer/TransparentIcon.cs` (+58 / -1)
- `~ installer/build.ps1` (+4 / -2)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 5
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0824c0d37f70e006d2ee95ab052ba6d6da2bdcad)

<!-- commit:6d3fb5e6da8cd29b0fed044a73b44ea0bf77397b -->
### **Document transparent installer icon (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6d3fb5e6da8cd29b0fed044a73b44ea0bf77397b)

<!-- commit:4e8b80c3cdedc21264036317550611f522891b29 -->
### **Generate transparent gold CW installer and launcher icon (v9.13.10)**

- `~ installer/README.md` (+3 / -0)
- `+ installer/TransparentIcon.cs` (+65 / -0)
- `~ installer/build.ps1` (+5 / -1)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 3
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4e8b80c3cdedc21264036317550611f522891b29)

<!-- commit:f3b5f59a2780ae1b04ad7b908908a089cca52b78 -->
### **Document CW Native Launcher 2.0 (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f3b5f59a2780ae1b04ad7b908908a089cca52b78)

<!-- commit:9c515f3e43f0d6741d899335efc4dcdcdff39480 -->
### **Document CW Smart Installer 1.0 (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/9c515f3e43f0d6741d899335efc4dcdcdff39480)

<!-- commit:e7be2c6e4d2718c5f6e112f747b84b7807b2c422 -->
### **Document Smart Performance Monitor 2.0 Real Time (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e7be2c6e4d2718c5f6e112f747b84b7807b2c422)

<!-- commit:f475a9dcc7b029c4cc87c41024dea5deb0c2707a -->
### **Document Smart Benchmark Black & Gold cards (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f475a9dcc7b029c4cc87c41024dea5deb0c2707a)

<!-- commit:aa59df1e6c4a1f1eb6bc5731229574b308dc8b92 -->
### **Refresh update manifest for Smart Benchmark (v9.13.10)**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/aa59df1e6c4a1f1eb6bc5731229574b308dc8b92)

<!-- commit:e5589de81019df46d337385e96aa6e759d4f64c5 -->
### **Document Smart Performance Monitor and benchmark (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e5589de81019df46d337385e96aa6e759d4f64c5)

<!-- commit:f39dbece1776219e3e250ae9f4327e2a787b4838 -->
### **Add Smart Performance Monitor and baseline benchmark in Settings (v9.13.10)**

- `~ CW-WinOptimizer-2.4.ps1` (+127 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f39dbece1776219e3e250ae9f4327e2a787b4838)

<!-- commit:0f11b4cc1be64b80d30a638cdc12c84831d5fc3e -->
### **Document Smart Performance Engine 2.0 (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0f11b4cc1be64b80d30a638cdc12c84831d5fc3e)

<!-- commit:fccf932711212452ec5f9da31297dac136838d26 -->
### **Document Smart Tray Temperature 1.0 (EN)**

- `~ CHANGELOG.en.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fccf932711212452ec5f9da31297dac136838d26)

<!-- commit:7faf9861b8afa08cc29d7793ee79e0f9d314a77b -->
### **Add optional Smart Tray Temperature 1.0 with saved preference (v9.13.10)**

- `~ CW-WinOptimizer-2.4.ps1` (+116 / -6)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7faf9861b8afa08cc29d7793ee79e0f9d314a77b)

<!-- commit:48f54763e9b23d53d1dc413c942dec5fc241719e -->
### **Document Smart System Tray 2.1 window state fix (EN)**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/48f54763e9b23d53d1dc413c942dec5fc241719e)

<!-- commit:d42c43780f913755d8f29ff32c2d33dd98403472 -->
### **Publish Smart System Tray 2.0**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d42c43780f913755d8f29ff32c2d33dd98403472)

<!-- commit:f1cb29472c35d82d6c76d9c543586e78a5171843 -->
### **Document Gold Live tray icon**

- `~ CHANGELOG.en.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f1cb29472c35d82d6c76d9c543586e78a5171843)

<!-- commit:4e4f5fc4ecb07656fa2f739df3f6261eb77f7f62 -->
### **Document restart dialog fix**

- `~ CHANGELOG.en.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4e4f5fc4ecb07656fa2f739df3f6261eb77f7f62)

<!-- commit:7045cf076fa89cd064b34217a1fb1298bdd4e89b -->
### **Publish update loop recovery**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7045cf076fa89cd064b34217a1fb1298bdd4e89b)

<!-- commit:4d94864f939d0ad2b38caf6e460d8095165048ad -->
### **Publish update loop fix**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4d94864f939d0ad2b38caf6e460d8095165048ad)

<!-- commit:f2bc71481667d33577460bbd1dade601665c3e57 -->
### **Fix repeated updates: normalize local UTF-8 BOM before Git fingerprint**

- `~ CW-WinOptimizer-2.4.ps1` (+5 / -1)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f2bc71481667d33577460bbd1dade601665c3e57)

<!-- commit:024db222ed9b651087ff895ef72046bb333633ff -->
### **Document tray recovery fix**

- `~ CHANGELOG.en.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/024db222ed9b651087ff895ef72046bb333633ff)

<!-- commit:2eae0431c8df7a6a9a6deae1195d17648ed22831 -->
### **Publish detection fix**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/2eae0431c8df7a6a9a6deae1195d17648ed22831)

<!-- commit:145ce473a4fefb7829cc3cab43d682b6ff211a27 -->
### **Document Smart Restart Engine 3.0**

- `~ CHANGELOG.en.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/145ce473a4fefb7829cc3cab43d682b6ff211a27)

<!-- commit:3a375060e4219b1d308f3774c96ae6f816f694d0 -->
### **Publish restart null fix**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3a375060e4219b1d308f3774c96ae6f816f694d0)

<!-- commit:3feed8e70dc710347e6586c9fa5b48171f732b73 -->
### **Publish restart fix**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3feed8e70dc710347e6586c9fa5b48171f732b73)

<!-- commit:c1c146ac87175741ceee778436eabc4a1b152b71 -->
### **Publish global scrollbar manifest**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c1c146ac87175741ceee778436eabc4a1b152b71)

<!-- commit:f29693983bf25d5cdc50cf9f84affda1b4a8e1d1 -->
### **Document unified gold scrollbars**

- `~ CHANGELOG.en.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f29693983bf25d5cdc50cf9f84affda1b4a8e1d1)

<!-- commit:138abc4e0ea8c209ac2e3d4213144d49966a10bb -->
### **Document Smart System Tray**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/138abc4e0ea8c209ac2e3d4213144d49966a10bb)

<!-- commit:f15959c39fe66c8263b694f9743d6201fbf02e1c -->
### **Publish Live Download UI manifest**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f15959c39fe66c8263b694f9743d6201fbf02e1c)

<!-- commit:81c2883ca012da459242be8ab61736bb5d1f8328 -->
### **Document live download progress**

- `~ CHANGELOG.en.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/81c2883ca012da459242be8ab61736bb5d1f8328)

<!-- commit:46aaba4d690866eb2e59d71fc4f2f0f058de4c53 -->
### **Publish Smart Update Restart manifest**

- `~ update-manifest.json` (+3 / -3)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/46aaba4d690866eb2e59d71fc4f2f0f058de4c53)

<!-- commit:fffe6b95d4b30ff3ea157e21152258776252d71b -->
### **Document bilingual release notes**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fffe6b95d4b30ff3ea157e21152258776252d71b)

<!-- commit:6803f24804f421b8cb265e5817211527c7a32411 -->
### **Document Smart Update Engine 3.0**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6803f24804f421b8cb265e5817211527c7a32411)

<!-- commit:6839a0c474af19f957833cb45a9b93b5fcc7040f -->
### **Smart Update Engine 3.0: raw manifest polling and pinned blob validation**

- `~ CW-WinOptimizer-2.4.ps1` (+15 / -11)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6839a0c474af19f957833cb45a9b93b5fcc7040f)

<!-- commit:e4d57d5bd8efc38400981cfdb939085b9bbf016b -->
### **Document persistent update date**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e4d57d5bd8efc38400981cfdb939085b9bbf016b)

<!-- commit:5317d7f22f6ccb47767b6e2788f12eb16beb2d61 -->
### **Document Smart Live Update Notification in changelog**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5317d7f22f6ccb47767b6e2788f12eb16beb2d61)

<!-- commit:20a7797c9d1c31231346a052689a476c2b009068 -->
### **Document Smart Changelog UI 2.0**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/20a7797c9d1c31231346a052689a476c2b009068)

<!-- commit:a90528361cc6e77076762ff4fd62c57eac011697 -->
### **Document integrated changelog panel**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a90528361cc6e77076762ff4fd62c57eac011697)

<!-- commit:be793415b571a809577f5a0934be76faef51b75f -->
### **Document asynchronous update progress**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/be793415b571a809577f5a0934be76faef51b75f)

<!-- commit:1670577d98bb5b161247cd686c0b1872654a74f0 -->
### **Document premium update notification**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1670577d98bb5b161247cd686c0b1872654a74f0)

<!-- commit:32055dc636c00e770124cbf07161e00f2ab7cd08 -->
### **Document Smart Update LED and automatic detection**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/32055dc636c00e770124cbf07161e00f2ab7cd08)

<!-- commit:d2f3ece6dd631bed5473dbdc0fdd6eee193a0e53 -->
### **Document Smart Update UI 2.0**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d2f3ece6dd631bed5473dbdc0fdd6eee193a0e53)

<!-- commit:32a455934ea6b2255eb7bf0e18d7f09417e7fa20 -->
### **Document updater encoding fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/32a455934ea6b2255eb7bf0e18d7f09417e7fa20)

<!-- commit:8983acf48e78a70267c8d68f4a261f23120043d1 -->
### **Document integrated updater and validation limitations**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8983acf48e78a70267c8d68f4a261f23120043d1)

<!-- commit:e6136b897fae0ff3be7d53fdab78c53637e74ee1 -->
### **Document responsive app grid**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e6136b897fae0ff3be7d53fdab78c53637e74ee1)

<!-- commit:31dc0823b81e214e72b7b2300bfb26674460f4ac -->
### **Document Gold LED scrolling**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/31dc0823b81e214e72b7b2300bfb26674460f4ac)

<!-- commit:c7b82a87fc09c082cd6d98656b0dda441fcc79f5 -->
### **Document expanded icon detection**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c7b82a87fc09c082cd6d98656b0dda441fcc79f5)

<!-- commit:b38e3d5fb38c2e4298380e9e814c4a9db36c4177 -->
### **Document application icon extraction**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b38e3d5fb38c2e4298380e9e814c4a9db36c4177)

<!-- commit:368d33f0aa73c8feab19f8394c8aa35e5bb06b3c -->
### **Document Modern App Manager layout**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/368d33f0aa73c8feab19f8394c8aa35e5bb06b3c)

<!-- commit:dc51c72226af0b53d3fa27be11baf786d1828528 -->
### **Document universal detection 1.1 and reconstruction**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dc51c72226af0b53d3fa27be11baf786d1828528)

<!-- commit:95a70aa6e14420ed33261b956b703beb7f470ec7 -->
### **Rebuild universal detection from pre-regression script without duplicated application body**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -4111)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/95a70aa6e14420ed33261b956b703beb7f470ec7)

<!-- commit:15efbfe0a4539abe0799d33cd6cd7ca775a02ce8 -->
### **Repair truncated universal detection block and PowerShell syntax**

- `~ CW-WinOptimizer-2.4.ps1` (+14 / -4)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/15efbfe0a4539abe0799d33cd6cd7ca775a02ce8)

<!-- commit:eee2ac89c7f78a345f1f78bb491ef304a070d096 -->
### **Document universal detection foundation**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/eee2ac89c7f78a345f1f78bb491ef304a070d096)

<!-- commit:64a10ecaf326400450317da999edf34a06489000 -->
### **Document locator path reuse and previous date fixes**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/64a10ecaf326400450317da999edf34a06489000)

<!-- commit:dd5614acc9744e41c78cf776f45c630d2f0ed6db -->
### **Extend estimated folder dates to all detected application paths v9.13.10**

- `~ CW-WinOptimizer-2.4.ps1` (+2 / -2)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dd5614acc9744e41c78cf776f45c630d2f0ed6db)

<!-- commit:81e49c13a1b4d01f49e7ea20056b53f1ec3c6779 -->
### **Allow verified Steam folder creation date fallback v9.13.10**

- `~ CW-WinOptimizer-2.4.ps1` (+3 / -2)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/81e49c13a1b4d01f49e7ea20056b53f1ec3c6779)

<!-- commit:5bfd6c385920a895d89f45ee51cd9bb05531414f -->
### **Document date provenance and discovery improvements**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5bfd6c385920a895d89f45ee51cd9bb05531414f)

<!-- commit:0677df12aaab3dcf807d2db351669ec10914483f -->
### **Document inline locator visual redesign**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0677df12aaab3dcf807d2db351669ec10914483f)

<!-- commit:05098adfb333c0cf2a02797e3770ac953ca6310b -->
### **Document program column alignment fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/05098adfb333c0cf2a02797e3770ac953ca6310b)

<!-- commit:d518d2734c18f443beafba66247b2586e67197ff -->
### **Document WPF RowHeight startup fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d518d2734c18f443beafba66247b2586e67197ff)

<!-- commit:98271084e5fcacceb14dda3015f80c3573b3603b -->
### **Document expandable arrow correction**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/98271084e5fcacceb14dda3015f80c3573b3603b)

<!-- commit:0df243b67d7b638b53e8b745bb231605cbd5fba6 -->
### **Document inline application locator**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0df243b67d7b638b53e8b745bb231605cbd5fba6)

<!-- commit:42b56208a198909c7fc03afd9e858fdc987adf4b -->
### **Document application locator dialog v9.13.10**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/42b56208a198909c7fc03afd9e858fdc987adf4b)

<!-- commit:6e14f67a5dd93453f94732f8372ab491c4cc1d98 -->
### **Document application locator fix in v9.13.10**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6e14f67a5dd93453f94732f8372ab491c4cc1d98)

<!-- commit:da8155267495fc24f31d406adcc933c682062e3c -->
### **docs: record manual app path tools**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/da8155267495fc24f31d406adcc933c682062e3c)

<!-- commit:77afdb9c0ee49b8e0f2fd6162708333d1574807e -->
### **docs: record Smart Size title localization**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/77afdb9c0ee49b8e0f2fd6162708333d1574807e)

<!-- commit:ef6f7e432d6289b9f8e1cb4921fa77ea35a7ac3d -->
### **docs: record expanded size discovery**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ef6f7e432d6289b9f8e1cb4921fa77ea35a7ac3d)

<!-- commit:9d309aab1a33b1be85abcb12862cd731dcf5f1a2 -->
### **docs: record sidebar tooltip scope fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/9d309aab1a33b1be85abcb12862cd731dcf5f1a2)

<!-- commit:8d6dc26d3dc8e80b95b0f241fdf252a062c31835 -->
### **docs: record App Manager rename**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8d6dc26d3dc8e80b95b0f241fdf252a062c31835)

<!-- commit:8590a106dc07f1d554cf2769095f2dc7b4af26b8 -->
### **docs: record Programs sidebar tooltip**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8590a106dc07f1d554cf2769095f2dc7b4af26b8)

<!-- commit:ef988c502c94522fd5d1998894e1299f31ba19b9 -->
### **docs: record removal of language settings panel**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ef988c502c94522fd5d1998894e1299f31ba19b9)

<!-- commit:2632919adaa27584d42bfcf8cea7553f9ee57ebd -->
### **docs: record Smart Language settings panel**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/2632919adaa27584d42bfcf8cea7553f9ee57ebd)

<!-- commit:572a271d0e73fc0bab81e82ec4adda0c3417dc7f -->
### **docs: record automatic language repair**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/572a271d0e73fc0bab81e82ec4adda0c3417dc7f)

<!-- commit:975ba7f45b4c49561af083f18cf4e1df107bdd23 -->
### **docs: record smart language detection**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/975ba7f45b4c49561af083f18cf4e1df107bdd23)

<!-- commit:40773cf7aa86b620a5b6517ebdee0cd3d1c82f81 -->
### **docs: record Smart Size localization**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/40773cf7aa86b620a5b6517ebdee0cd3d1c82f81)

<!-- commit:c98d419b008fdfc1259ad2ce24494f637511e370 -->
### **docs: record search watermark**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c98d419b008fdfc1259ad2ce24494f637511e370)

<!-- commit:d9332da2fb3966f272cead8506dbe5422202712a -->
### **docs: record automatic size units**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d9332da2fb3966f272cead8506dbe5422202712a)

<!-- commit:1258dbe5e550e42b52c31ce4b9ad48208b9ac39e -->
### **docs: record duplicate tail repair**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1258dbe5e550e42b52c31ce4b9ad48208b9ac39e)

<!-- commit:07ecb9ad5a2727915dc8421216b52f9ac87f70d8 -->
### **docs: record Smart Size parser repair**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/07ecb9ad5a2727915dc8421216b52f9ac87f70d8)

<!-- commit:e685ce4e280be12942d5497f6cea6bbd1eae67ff -->
### **docs: record Smart Size Detection**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e685ce4e280be12942d5497f6cea6bbd1eae67ff)

<!-- commit:31046bb4e25754a48c8fc5e91a4096af1b8c7e7a -->
### **docs: record programs palette correction**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/31046bb4e25754a48c8fc5e91a4096af1b8c7e7a)

<!-- commit:eaed99594841a48dfbf1b7874dc34b53f8677b40 -->
### **docs: record programs theme**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/eaed99594841a48dfbf1b7874dc34b53f8677b40)

<!-- commit:1f005467550e4cbc7a095b23d5346c7b350eb216 -->
### **docs: record direct path rotation**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1f005467550e4cbc7a095b23d5346c7b350eb216)

<!-- commit:15100df08d347c9460fd9a32c15f505aa6f2ad68 -->
### **docs: record exact spinner center**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/15100df08d347c9460fd9a32c15f505aa6f2ad68)

<!-- commit:4d31d8f5c2ff47bfc2848a9f249b2875e33e65f3 -->
### **docs: record open circular spinner**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4d31d8f5c2ff47bfc2848a9f249b2875e33e65f3)

<!-- commit:53ca287fce1bd0f184b2a00d910ed566a01a4dd6 -->
### **docs: record smaller refresh icon**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/53ca287fce1bd0f184b2a00d910ed566a01a4dd6)

<!-- commit:98c8407c0059187200631f4cc6dfec464dd265d1 -->
### **docs: record vector refresh icon**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/98c8407c0059187200631f4cc6dfec464dd265d1)

<!-- commit:547f09da205d30392a5b1f707d2deed4b8ec02d9 -->
### **docs: record refresh icon direction**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/547f09da205d30392a5b1f707d2deed4b8ec02d9)

<!-- commit:6891a3b895a25985a09d4e0aaa47cd82f95f0676 -->
### **docs: record temporary music disable**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6891a3b895a25985a09d4e0aaa47cd82f95f0676)

<!-- commit:631a2db28656e27083fbdb262db6f4887bbd16df -->
### **docs: record SMART refresh fix**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/631a2db28656e27083fbdb262db6f4887bbd16df)

<!-- commit:4e525b4385b9fe10427a48650cacd4a276f2a359 -->
### **docs: record SMART wear cards**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4e525b4385b9fe10427a48650cacd4a276f2a359)

<!-- commit:e3b0c6f601c58b83f96b9790ffc963a9e360dea2 -->
### **docs: record SMART panel reference layout**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e3b0c6f601c58b83f96b9790ffc963a9e360dea2)

<!-- commit:021df31918d078f185d35cb8a67fb96a7e8c4708 -->
### **docs: record v9.13.10 SMART refresh toolbar**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/021df31918d078f185d35cb8a67fb96a7e8c4708)

<!-- commit:6e0f8f384ede0c32739a4403fb5f3458acd0b894 -->
### **Document responsive drive grid**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6e0f8f384ede0c32739a4403fb5f3458acd0b894)

<!-- commit:421a5bb54bd6698ae98e77af8790749d6943dcc9 -->
### **Document clean LIVE text and LED contrast**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/421a5bb54bd6698ae98e77af8790749d6943dcc9)

<!-- commit:839fcdc4fd93984c629e780ba060c99ecf809416 -->
### **Document independent LIVE dot**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/839fcdc4fd93984c629e780ba060c99ecf809416)

<!-- commit:e56798f19ccf7b5f7ce7937834b9991794d9d09b -->
### **Document static LIVE neon**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e56798f19ccf7b5f7ce7937834b9991794d9d09b)

<!-- commit:fe3ce6dadb666f50ce0f5727c48c4c6e6dce0c28 -->
### **Document intermediate startup milestones**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fe3ce6dadb666f50ce0f5727c48c4c6e6dce0c28)

<!-- commit:4f23077f0947df0dfa8ae3c2dc72f0c0730a361d -->
### **Document explicit welcome height**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4f23077f0947df0dfa8ae3c2dc72f0c0730a361d)

<!-- commit:dd35ea073a46d5c53e537429c5a0dc28f38dc822 -->
### **Document startup layout fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dd35ea073a46d5c53e537429c5a0dc28f38dc822)

<!-- commit:aa4830c845c55dce642fc10259e26a3ec40600f6 -->
### **Document Smart Startup Engine**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/aa4830c845c55dce642fc10259e26a3ec40600f6)

<!-- commit:3fbb5a5734474804f9ba19a49618b2431d77a36a -->
### **Document steady LIVE text**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3fbb5a5734474804f9ba19a49618b2431d77a36a)

<!-- commit:462a250d2eed257519b305c5643bf6a5607a1e9e -->
### **Keep LIVE text opacity steady and pulse only neon glow**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/462a250d2eed257519b305c5643bf6a5607a1e9e)

<!-- commit:4207e4e7f72bceb38abf78a1e724026d254e2938 -->
### **Document neon LIVE animation**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4207e4e7f72bceb38abf78a1e724026d254e2938)

<!-- commit:1aa17c3ad416d63c7d8bc0d1873b226304edd8fd -->
### **Document disk card alignment and LIVE glow**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1aa17c3ad416d63c7d8bc0d1873b226304edd8fd)

<!-- commit:06b70c0f98982deee2f14cab978f9fc289d32f73 -->
### **Document disk card rendering fix**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/06b70c0f98982deee2f14cab978f9fc289d32f73)

<!-- commit:489a1d8671d61c0c478221662f45b01bccc155c6 -->
### **Document disk tab label**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/489a1d8671d61c0c478221662f45b01bccc155c6)

<!-- commit:afd13fda93cd259388c6a0fabe7ab7beabd479c3 -->
### **Document independent disk inventory**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/afd13fda93cd259388c6a0fabe7ab7beabd479c3)

<!-- commit:31c2342973836059f70719e627ad343f44d5a340 -->
### **Document direct disk panel translation**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/31c2342973836059f70719e627ad343f44d5a340)

<!-- commit:3c124b6403586e46ec8bc4516d95d5293485ca2b -->
### **Document language selector gestures**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3c124b6403586e46ec8bc4516d95d5293485ca2b)

<!-- commit:d91c245dafa6c706a51db6ce2cb1156a3378a132 -->
### **Document disk inventory fallback**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d91c245dafa6c706a51db6ce2cb1156a3378a132)

<!-- commit:85548995f2a9a2174ccfe26e9e8e9c65d8bbbeaf -->
### **Document Smart Shutdown worker cancellation**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/85548995f2a9a2174ccfe26e9e8e9c65d8bbbeaf)

<!-- commit:f1ff33a2b37853f6f900a223058dbb96fe6a6d02 -->
### **Document disk localization and shutdown timer changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f1ff33a2b37853f6f900a223058dbb96fe6a6d02)

<!-- commit:a588ba79b81565e2c38b134a6113933986ca6499 -->
### **Document stable Debloat inventory counts**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a588ba79b81565e2c38b134a6113933986ca6499)

<!-- commit:d39a2ac056a7db5cd430e74db07f94cddd3a50ed -->
### **Document diagnostic preload and cache**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d39a2ac056a7db5cd430e74db07f94cddd3a50ed)

<!-- commit:936ae5a5e9b7cae27f54a2a71ec00e5a08c3b99b -->
### **Document SMART detection regression fix**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/936ae5a5e9b7cae27f54a2a71ec00e5a08c3b99b)

<!-- commit:54fda40c7f77f40667a5daa2efdbf03b745fb821 -->
### **Document transparent farewell and exit preparation**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/54fda40c7f77f40667a5daa2efdbf03b745fb821)

<!-- commit:8944b2e3f9bf032e61ca84dfca95747f092dfcc6 -->
### **Document performance LEDs and disk timer suspension**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8944b2e3f9bf032e61ca84dfca95747f092dfcc6)

<!-- commit:31f6b441850617861cc2678b79587b1c9336019f -->
### **Document disk visual cache and bilingual performance panel**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/31f6b441850617861cc2678b79587b1c9336019f)

<!-- commit:0fc1012cea32e70bfb1bcfdd7447a6c017af4979 -->
### **Document farewell and diagnostic changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0fc1012cea32e70bfb1bcfdd7447a6c017af4979)

<!-- commit:415cd7b9cda5da11fdc05d5af6644832e0f2169c -->
### **Document incremental Smart Performance changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/415cd7b9cda5da11fdc05d5af6644832e0f2169c)

<!-- commit:d7a0532958694995d19d85aaf641ba0a9a07aeaf -->
### **Document v9.13.10 disk UI changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-14
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d7a0532958694995d19d85aaf641ba0a9a07aeaf)

<!-- commit:0587356937f85731da364795ea49c4533a402671 -->
### **Verify installed package after WinGet reinstall and remove matching history entries even when already installed; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+15 / -3)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0587356937f85731da364795ea49c4533a402671)

<!-- commit:03679dd5ccdd07cb45164aa13c0ea1a083fb8832 -->
### **Resolve uninstall history path inside reinstall callback and validate before reading; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+4 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/03679dd5ccdd07cb45164aa13c0ea1a083fb8832)

<!-- commit:05ed8667d63023a2090a926b732b24b0146af003 -->
### **Remove leading invisible BOM characters from PowerShell script; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/05ed8667d63023a2090a926b732b24b0146af003)

<!-- commit:305816bc7d3439d462c6a1ed60e523f8f38917fc -->
### **Enable checkout preview dialog with three selectable payment methods; no real payments; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+42 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/305816bc7d3439d462c6a1ed60e523f8f38917fc)

<!-- commit:8c7118e6f967f304bec0442d2289614d14ee53b3 -->
### **Redesign premium page with compact gold cards and selectable monthly annual lifetime preview plans; no payments or version bump**

- `~ CW-WinOptimizer-2.4.ps1` (+13 / -27)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8c7118e6f967f304bec0442d2289614d14ee53b3)

<!-- commit:59f56bf82685548101c364f34634d79f12e0992b -->
### **Add PRO subscription preview tab and link from locked feature dialog; payments disabled pending configuration**

- `~ CW-WinOptimizer-2.4.ps1` (+40 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/59f56bf82685548101c364f34634d79f12e0992b)

<!-- commit:96129778dbf950d0d1d8d17dffecaf0cf5b5707e -->
### **Fix WPF Border single-child XAML error by wrapping navigation icon and gold lock in Grid; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/96129778dbf950d0d1d8d17dffecaf0cf5b5707e)

<!-- commit:8849f61e7c32bf53b67852b1b92fffae3f734156 -->
### **Polish PRO dialog and move gold locks to right while preserving original navigation icons**

- `~ CW-WinOptimizer-2.4.ps1` (+22 / -5)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8849f61e7c32bf53b67852b1b92fffae3f734156)

<!-- commit:f67128deae110a03e0974587be6a711655d6e4b6 -->
### **Keep FREE locked tab icons gold independently of hover and theme; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+4 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f67128deae110a03e0974587be6a711655d6e4b6)

<!-- commit:f6dd4e6238f029828dabf9173ba5ab29d2fab031 -->
### **Restrict Diagnostics Debloat Gaming Services to verified PRO plan; add locked tabs and bilingual dialog without version bump**

- `~ CW-WinOptimizer-2.4.ps1` (+53 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f6dd4e6238f029828dabf9173ba5ab29d2fab031)

<!-- commit:da907978506bb12a01fc8aae5f841470cc418ea9 -->
### **Remove duplicated trailing script introduced by CAPTCHA replacement; retain corrected hCaptcha login and version**

- `~ CW-WinOptimizer-2.4.ps1` (+0 / -369)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/da907978506bb12a01fc8aae5f841470cc418ea9)

<!-- commit:5c4ca53b1853986ff9f899edd6abdf44aba2035d -->
### **Fix malformed hCaptcha form regex and missing closing brace; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+2 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5c4ca53b1853986ff9f899edd6abdf44aba2035d)

<!-- commit:9492ef2e73bf13680153dfc2fdcc6446519738d1 -->
### **Integrate hCaptcha image challenge into login with bounded loopback POST and existing Supabase token flow; preserve version**

- `~ CW-WinOptimizer-2.4.ps1` (+377 / -4)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/9492ef2e73bf13680153dfc2fdcc6446519738d1)

<!-- commit:dca9a9b44d8014384a9ebd62f81bdad63396c011 -->
### **Add hCaptcha login callback page using loopback POST**

- `+ docs/hcaptcha-login.html` (+1 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dca9a9b44d8014384a9ebd62f81bdad63396c011)

<!-- commit:7c8674223f363be8f9c38dd3dff9809b8f461650 -->
### **Add isolated Black Gold hCaptcha challenge test**

- `+ docs/hcaptcha-test.html` (+1 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7c8674223f363be8f9c38dd3dff9809b8f461650)

<!-- commit:ed608096d657a3806fca166c0df863b68aacca34 -->
### **Connect GeeTest test page to server verification using publishable API key**

- `~ docs/geetest-test.html` (+1 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ed608096d657a3806fca166c0df863b68aacca34)

<!-- commit:0042e32f5b4b83802f44c7abf350a3efff9295b4 -->
### **Add GeeTest initialization timeout and error diagnostics; test English locale**

- `~ docs/geetest-test.html` (+1 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0042e32f5b4b83802f44c7abf350a3efff9295b4)

<!-- commit:68b7969a8325ed973688a8185bbf3206ed32254c -->
### **Add isolated GeeTest v4 visual integration test without changing authentication**

- `+ docs/geetest-test.html` (+1 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/68b7969a8325ed973688a8185bbf3206ed32254c)

<!-- commit:c9d654c94c5e414d23b01899b6c318f9493ba3cb -->
### **Use explicit CAPTCHA lifecycle and add non-sensitive diagnostic events**

- `~ CW-WinOptimizer-2.4.ps1` (+19 / -8)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c9d654c94c5e414d23b01899b6c318f9493ba3cb)

<!-- commit:e46191c8301a26a41935f09ffd94505b2815122d -->
### **Stop CAPTCHA polling immediately on successful callback and preserve verified indicator during sign-in**

- `~ CW-WinOptimizer-2.4.ps1` (+8 / -3)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e46191c8301a26a41935f09ffd94505b2815122d)

<!-- commit:56c995ddfe47371ce15d500cd19a963bde5233ad -->
### **Preserve CAPTCHA callback token across WPF event scopes and report callback errors**

- `~ CW-WinOptimizer-2.4.ps1` (+12 / -9)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/56c995ddfe47371ce15d500cd19a963bde5233ad)

<!-- commit:3c59bea93881c3b40d74fb9e4e39284aabee15fe -->
### **Replace native language menu with custom Black Gold popup**

- `~ CW-WinOptimizer-2.4.ps1` (+47 / -15)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3c59bea93881c3b40d74fb9e4e39284aabee15fe)

<!-- commit:0404a081d3a7b7a8770af678980eef3dc40df476 -->
### **Fix login language menu event scope and overlapping header controls**

- `~ CW-WinOptimizer-2.4.ps1` (+13 / -4)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0404a081d3a7b7a8770af678980eef3dc40df476)

<!-- commit:02aaf10820acdbce0fa8b8ee857c41b77f4480bb -->
### **Integrate browser-based Turnstile challenge into desktop login without version bump**

- `~ CW-WinOptimizer-2.4.ps1` (+74 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/02aaf10820acdbce0fa8b8ee857c41b77f4480bb)

<!-- commit:b331cd9009a7c3221da351553cc01d33ae97c00a -->
### **Add scoped loopback callback for desktop CAPTCHA**

- `~ docs/captcha.html` (+1 / -1)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b331cd9009a7c3221da351553cc01d33ae97c00a)

<!-- commit:bccdd6192e4cf9053e46b58b09eae0b347671768 -->
### **Add standalone Turnstile verification preview**

- `+ docs/captcha.html` (+1 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/bccdd6192e4cf9053e46b58b09eae0b347671768)

<!-- commit:e4ebb99d564f2ab4971a8585a451ee13e4ee94ab -->
### **Add Windows language detection and shared login and main language selectors**

- `~ CW-WinOptimizer-2.4.ps1` (+82 / -17)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e4ebb99d564f2ab4971a8585a451ee13e4ee94ab)

<!-- commit:5a9e38037e36136868c46f3b0d9b362f8eb8dd21 -->
### **Add Black & Gold exit confirmation and audio fade without version bump**

- `~ CW-WinOptimizer-2.4.ps1` (+69 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5a9e38037e36136868c46f3b0d9b362f8eb8dd21)

<!-- commit:de116c385e2d9f843d738505d36627a95cd6e7d6 -->
### **Keep only RKT in music player without changing version**

- `~ CW-WinOptimizer-2.4.ps1` (+9 / -68)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/de116c385e2d9f843d738505d36627a95cd6e7d6)

<!-- commit:ed97510a00909494a3041b239beb5d2e67d9c739 -->
### **docs: record v9.13.9 music update**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ed97510a00909494a3041b239beb5d2e67d9c739)

<!-- commit:b05fe2824b5a6ae05cdd81ee7c3cb6be1ce0c225 -->
### **Add files via upload**

- `+ Rkt.mp3` (+0 / -0)

- **Fecha:** 2026-12-13
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b05fe2824b5a6ae05cdd81ee7c3cb6be1ce0c225)

<!-- commit:a99e416d4e25fe94b0f45c78645e2a3f88fc629d -->
### **docs: record v9.13.8 farewell screen**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a99e416d4e25fe94b0f45c78645e2a3f88fc629d)

<!-- commit:50d526d25d6b0d1e66815cadfbe941240228e10a -->
### **docs: record v9.13.7 account dialog**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/50d526d25d6b0d1e66815cadfbe941240228e10a)

<!-- commit:0ea31fcc3b954c649f450da16523ba14158de074 -->
### **docs: record v9.13.6 license badges**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0ea31fcc3b954c649f450da16523ba14158de074)

<!-- commit:4d009f30984fabcdbf2051c07348ea30fb9e8b26 -->
### **docs: record v9.13.5 login design**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4d009f30984fabcdbf2051c07348ea30fb9e8b26)

<!-- commit:91149baf58163a1e92b2ade41d2568b0971e1c48 -->
### **Document metallic logo reflection**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/91149baf58163a1e92b2ade41d2568b0971e1c48)

<!-- commit:7700348324ee283fdf8e57f2048b29b4124c8f07 -->
### **Document perimeter LED**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7700348324ee283fdf8e57f2048b29b4124c8f07)

<!-- commit:a56a344dd3b1566c9223098377baec2fd0892b0d -->
### **Document login checkbox fix**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a56a344dd3b1566c9223098377baec2fd0892b0d)

<!-- commit:6e71e778bbf7b7b3968895b149590adc9b1954fa -->
### **Document login sound effects**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6e71e778bbf7b7b3968895b149590adc9b1954fa)

<!-- commit:331058c50760bd670431818beaf5fe94a53eb987 -->
### **Document stronger login backlight**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/331058c50760bd670431818beaf5fe94a53eb987)

<!-- commit:c27129e62b73279beed88660dc2e190930cffea7 -->
### **Document transparent login logo**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c27129e62b73279beed88660dc2e190930cffea7)

<!-- commit:396b6b26b287acefb433d76afb7079fc4f9b2af1 -->
### **Document login logo backlight**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/396b6b26b287acefb433d76afb7079fc4f9b2af1)

<!-- commit:580ea3290f6d90ddf4dda8d96b0f1e6ff785e4b9 -->
### **Document login HTTPS health indicator**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/580ea3290f6d90ddf4dda8d96b0f1e6ff785e4b9)

<!-- commit:30ba8ca566dd5814edc260dca6180efd3edaa8d4 -->
### **Document login hover LEDs**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/30ba8ca566dd5814edc260dca6180efd3edaa8d4)

<!-- commit:3d6fe724503cc154440b5f8228a442400b9cd8fd -->
### **Document login redesign**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3d6fe724503cc154440b5f8228a442400b9cd8fd)

<!-- commit:270c99c9b2d9224416ca0aba4a78bf6f391c3f58 -->
### **Document auto login and account controls**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/270c99c9b2d9224416ca0aba4a78bf6f391c3f58)

<!-- commit:8a42ed6045a27cc04762102b4720d456b2ba5f02 -->
### **Document welcome transition**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8a42ed6045a27cc04762102b4720d456b2ba5f02)

<!-- commit:180a9f542d90d8a95ea234db78216c56556a2fa2 -->
### **Document main license badge**

- `~ CHANGELOG.md` (+2 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/180a9f542d90d8a95ea234db78216c56556a2fa2)

<!-- commit:a90b6eb0fd80564cfcc62b35a5fe4476bfb6f654 -->
### **Document integrated login**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a90b6eb0fd80564cfcc62b35a5fe4476bfb6f654)

<!-- commit:311ffc1ba68a5688342b69f6e6a439df7782a21c -->
### **Document authentication preview and URL correction**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/311ffc1ba68a5688342b69f6e6a439df7782a21c)

<!-- commit:3ab61b552a526a8c7abfcee919b9478d39e35808 -->
### **Auth preview: distinguish login and license errors and normalize REST array**

- `~ CW-Auth-Preview.ps1` (+7 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3ab61b552a526a8c7abfcee919b9478d39e35808)

<!-- commit:5b213566ec8e00df262a6b3d7788a8bf9f305401 -->
### **v9.13.4 – Add standalone Supabase login and license preview**

- `+ CW-Auth-Preview.ps1` (+63 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5b213566ec8e00df262a6b3d7788a8bf9f305401)

<!-- commit:0aca00b5e8953b4357768d5f56eae5d3cdb40e0f -->
### **Document native audio and mute correction**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0aca00b5e8953b4357768d5f56eae5d3cdb40e0f)

<!-- commit:96fd2cfa341b6618629d78963f79dc02447154c4 -->
### **v9.13.4 – Replace WMP audio with native WAV playback**

- `~ CW-WinOptimizer-2.4.ps1` (+70 / -28)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/96fd2cfa341b6618629d78963f79dc02447154c4)

<!-- commit:94dfa911f4c38ae2b1372d127cd82e2709669581 -->
### **Document gaming power plan translation fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/94dfa911f4c38ae2b1372d127cd82e2709669581)

<!-- commit:67859faf052817b6edf63bfa6b2b0ab4faa4b0ca -->
### **Document Argentina language flag**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/67859faf052817b6edf63bfa6b2b0ab4faa4b0ca)

<!-- commit:8859200d587c7c54f3f3e95c4e1ce2541ef4978e -->
### **Document SMART LIVE language correction v9.13.4**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8859200d587c7c54f3f3e95c4e1ce2541ef4978e)

<!-- commit:6db285372d945ba32e10bda4a2692a1d3fafe0a9 -->
### **v9.13.4 – Hide global action bar and scope actions to each section**

- `~ CW-WinOptimizer-2.4.ps1` (+30 / -4)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6db285372d945ba32e10bda4a2692a1d3fafe0a9)

<!-- commit:434d916973930d5dac8f9ca78960c7247071542b -->
### **v9.13.4 – Add Debloat installed and missing application counters**

- `~ CW-WinOptimizer-2.4.ps1` (+52 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/434d916973930d5dac8f9ca78960c7247071542b)

<!-- commit:381c084105b9f4ee5dfdd2585c76e4134f8cca73 -->
### **v9.13.4 – Preserve UTF-8 BOM for Windows PowerShell 5.1 UI**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/381c084105b9f4ee5dfdd2585c76e4134f8cca73)

<!-- commit:2cd757707d054d387488688556f8656a66c7a8f9 -->
### **v9.13.4 – Fix SMART disk temperature and Spanish text encoding**

- `~ CW-WinOptimizer-2.4.ps1` (+7 / -7)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/2cd757707d054d387488688556f8656a66c7a8f9)

<!-- commit:b24a07e92b37eafc820c5d170723e7c38bcda0f4 -->
### **docs: record per-disk live headers**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b24a07e92b37eafc820c5d170723e7c38bcda0f4)

<!-- commit:3e662687369de5c0e5fb834bc15e70cc59eb232d -->
### **docs: record SMART LIVE header**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3e662687369de5c0e5fb834bc15e70cc59eb232d)

<!-- commit:fc1d4373659cde3e136f22944de9badaa6292828 -->
### **docs: record stable live SMART interface**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fc1d4373659cde3e136f22944de9badaa6292828)

<!-- commit:60cf8a620ee651167eddb0094fb2e5118e00d4a9 -->
### **docs: record live SMART polling**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/60cf8a620ee651167eddb0094fb2e5118e00d4a9)

<!-- commit:e8202ab1a074a744f016354bcdba7eb31d664c09 -->
### **docs: record native NVMe SMART reader**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e8202ab1a074a744f016354bcdba7eb31d664c09)

<!-- commit:ebd92c919c56f88e37f5a9221b17900b9f283ade -->
### **docs: record SMART UI 2 revision**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ebd92c919c56f88e37f5a9221b17900b9f283ade)

<!-- commit:685a56bc2f93bc0ef2ed740f2b437b93f83e22fe -->
### **docs: record BOM fix**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/685a56bc2f93bc0ef2ed740f2b437b93f83e22fe)

<!-- commit:4812af3b8319e1ddb4575d601538c08c2be3c22f -->
### **docs: record SMART card redesign**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4812af3b8319e1ddb4575d601538c08c2be3c22f)

<!-- commit:982460b2020cbbebac70213a4f3bbc4f1e619236 -->
### **docs: record disk SMART and sidebar fixes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/982460b2020cbbebac70213a4f3bbc4f1e619236)

<!-- commit:81fc0f00e8576d4776d0be3da8104e0b89a19868 -->
### **feat(disks): live reliability refresh and localized disk readings v9.13.3**

- `~ CW-WinOptimizer-2.4.ps1` (+39 / -9)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/81fc0f00e8576d4776d0be3da8104e0b89a19868)

<!-- commit:cc3f7e9520b4e6e5f364ae08cfecec8060b78211 -->
### **docs: record disk analyzer and install queue**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/cc3f7e9520b4e6e5f364ae08cfecec8060b78211)

<!-- commit:b18c13e8b1a34441ee0ac166a9dc628fc98ac79e -->
### **docs: record Debloat action label fix**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b18c13e8b1a34441ee0ac166a9dc628fc98ac79e)

<!-- commit:774fd5ce3b3d89229fcd6982addce56e73268143 -->
### **docs: record WinGet stage progress correction**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/774fd5ce3b3d89229fcd6982addce56e73268143)

<!-- commit:7370b85e9e1e74a0201a155c03cdd7edaff6c1f9 -->
### **docs: record optimized installation visual panel**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7370b85e9e1e74a0201a155c03cdd7edaff6c1f9)

<!-- commit:7feba1952d77316ccf26158675dc8537eadba676 -->
### **docs: record Debloat performance test revision**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7feba1952d77316ccf26158675dc8537eadba676)

<!-- commit:82a862df7fc6010011de7358c704527ed9b4267e -->
### **docs: record Debloat percentage layout**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/82a862df7fc6010011de7358c704527ed9b4267e)

<!-- commit:094cba45c339f5da0484a961ce43a66526a3b57b -->
### **docs: record multivendor sensor changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/094cba45c339f5da0484a961ce43a66526a3b57b)

<!-- commit:14ce4c70628edf6c6c892c9ef4aaaeeafa617942 -->
### **docs: record CPU sensor fallback**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/14ce4c70628edf6c6c892c9ef4aaaeeafa617942)

<!-- commit:ee16e42dcfd93a92f550e63a2f7463ef8195f841 -->
### **docs: record sensor compatibility and WinGet fixes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ee16e42dcfd93a92f550e63a2f7463ef8195f841)

<!-- commit:40f75564109c1ab019e5dbe9c972266a6558105d -->
### **fix(debloat): verify installed package and report WinGet exit details v9.13.3**

- `~ CW-WinOptimizer-2.4.ps1` (+17 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/40f75564109c1ab019e5dbe9c972266a6558105d)

<!-- commit:56eddfeffb397e8e3868815d4d50cac80db0e6c4 -->
### **docs: record measured Debloat download progress**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/56eddfeffb397e8e3868815d4d50cac80db0e6c4)

<!-- commit:896d1a5b3fadd61cef368ea4130182f809e107f5 -->
### **docs: record Debloat icon and layout revisions**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/896d1a5b3fadd61cef368ea4130182f809e107f5)

<!-- commit:5d068737bb553bac67364152ac43fea5214344ba -->
### **fix(debloat): unified group cards and preserve action colors after theme application v9.13.3**

- `~ CW-WinOptimizer-2.4.ps1` (+22 / -11)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5d068737bb553bac67364152ac43fea5214344ba)

<!-- commit:ac7c9fd87ec006af9bca7d30c6a94165f008de20 -->
### **docs: record AppX recovery test revision**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ac7c9fd87ec006af9bca7d30c6a94165f008de20)

<!-- commit:34dab3c75e51c2d3fab60798a683cc540317b1e0 -->
### **docs: record Debloat test revision without version bump**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/34dab3c75e51c2d3fab60798a683cc540317b1e0)

<!-- commit:36606e8c1808aeae428dd06d6a40ff6cf23c34f3 -->
### **fix(debloat): expand reinstall catalog and isolate hover to action button (v9.13.3)**

- `~ CW-WinOptimizer-2.4.ps1` (+14 / -4)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/36606e8c1808aeae428dd06d6a40ff6cf23c34f3)

<!-- commit:3bd4dd84a2bb2469f083646e441fbe82065db95b -->
### **docs: record Debloat package mappings v9.13.3**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3bd4dd84a2bb2469f083646e441fbe82065db95b)

<!-- commit:755b0f62eb9498978562f42385f3c381ce7c9ee5 -->
### **docs: record hover styling v9.13.2**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/755b0f62eb9498978562f42385f3c381ce7c9ee5)

<!-- commit:5ddae13f1d172a2728950a6df275bfe96c15448a -->
### **docs: record Debloat styling v9.13.1**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5ddae13f1d172a2728950a6df275bfe96c15448a)

<!-- commit:ff8c32213e0c7fa758ae1402474338a581e72e58 -->
### **style(debloat): rounded controls and distinct application glyphs v9.13.1**

- `~ CW-WinOptimizer-2.4.ps1` (+28 / -4)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ff8c32213e0c7fa758ae1402474338a581e72e58)

<!-- commit:0ecaac6f2d1d8bf6928558ede514bea3e0720c4d -->
### **docs: record Debloat v9.13**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0ecaac6f2d1d8bf6928558ede514bea3e0720c4d)

<!-- commit:e3ec25830f8b6d4f4d654053f6c8647c33df4540 -->
### **fix(diagnostics): keep visible text fallback when dynamic row rendering fails v9.12.3**

- `~ CW-WinOptimizer-2.4.ps1` (+22 / -4)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e3ec25830f8b6d4f4d654053f6c8647c33df4540)

<!-- commit:b75e35843a9adc3368589a580d4017c84a968f99 -->
### **docs: record diagnostics fix v9.12.2**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b75e35843a9adc3368589a580d4017c84a968f99)

<!-- commit:8806a77a30f3c81e1cc3964acc3fe8124a9327fa -->
### **fix(debloat): direct WinGet installation without Store UI v9.12.1**

- `~ CW-WinOptimizer-2.4.ps1` (+61 / -6)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8806a77a30f3c81e1cc3964acc3fe8124a9327fa)

<!-- commit:59b7cd29b5d114980cc7ebf952a4557bd85aadb0 -->
### **feat: per-app Microsoft Store reinstall shortcut in Debloat**

- `~ CW-WinOptimizer-2.4.ps1` (+25 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/59b7cd29b5d114980cc7ebf952a4557bd85aadb0)

<!-- commit:1800997557b61d29a294e4aed3bb0fa94a819171 -->
### **fix: restore working WPF audio backend pending compatible fallback**

- `~ CW-WinOptimizer-2.4.ps1` (+27 / -84)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1800997557b61d29a294e4aed3bb0fa94a819171)

<!-- commit:0431e12264bc150944e39aaee1b096318470c6bf -->
### **fix: optional native WAV playback without Windows Media Player**

- `~ CW-WinOptimizer-2.4.ps1` (+84 / -27)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0431e12264bc150944e39aaee1b096318470c6bf)

<!-- commit:161a03473c64001cd530ca1a7a8b9ec9d1b5fcea -->
### **fix: restrict sidebar hover to header border rather than tab content**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/161a03473c64001cd530ca1a7a8b9ec9d1b5fcea)

<!-- commit:dfaca848438b72b4ec66a774476086bbde21c218 -->
### **feat: diagnostic row gold LED hover in light and dark themes**

- `~ CW-WinOptimizer-2.4.ps1` (+39 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dfaca848438b72b4ec66a774476086bbde21c218)

<!-- commit:239ae683f03d4cee326a3e7d9826da7a937f20d4 -->
### **feat: gold LED hover and selected sidebar indicator**

- `~ CW-WinOptimizer-2.4.ps1` (+19 / -3)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/239ae683f03d4cee326a3e7d9826da7a937f20d4)

<!-- commit:6af05248ac9f77662e1fc1ef5d82c282375631fe -->
### **perf: move diagnostic queries off UI thread**

- `~ CW-WinOptimizer-2.4.ps1` (+179 / -32)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6af05248ac9f77662e1fc1ef5d82c282375631fe)

<!-- commit:47a6e8d717c2418de77d441448ab7621ebd87bfa -->
### **perf: cache hardware identity and suspend hidden dashboard polling**

- `~ CW-WinOptimizer-2.4.ps1` (+17 / -11)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/47a6e8d717c2418de77d441448ab7621ebd87bfa)

<!-- commit:d31a839c9ed1983d0b648f6f5f5336c03df1d0e6 -->
### **feat: optimized mode lightning toggle and cached static diagnostics**

- `~ CW-WinOptimizer-2.4.ps1` (+27 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d31a839c9ed1983d0b648f6f5f5336c03df1d0e6)

<!-- commit:c7c13b00a2a5bd8d01da06dea17839b7f67498de -->
### **docs: record diagnostic countdown**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/c7c13b00a2a5bd8d01da06dea17839b7f67498de)

<!-- commit:de45dc9a90dd4b6c7bd9864dd2c125b1ffb4dfcc -->
### **docs: record diagnostic auto refresh and monitor fix**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/de45dc9a90dd4b6c7bd9864dd2c125b1ffb4dfcc)

<!-- commit:d00311dd6d28fb626bb64407930076a060345e83 -->
### **fix: isolate monitor detection errors and match display interface IDs**

- `~ CW-WinOptimizer-2.4.ps1` (+23 / -13)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d00311dd6d28fb626bb64407930076a060345e83)

<!-- commit:eb8a8b0aa80afbf3c226c4f7cc5809b544a79ba4 -->
### **docs: record automatic firmware mode detection**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/eb8a8b0aa80afbf3c226c4f7cc5809b544a79ba4)

<!-- commit:e5a8ede2cbee6694a092447e37710f22958d2011 -->
### **docs: record HAGS and diagnostic updates**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e5a8ede2cbee6694a092447e37710f22958d2011)

<!-- commit:e691a1875b3fb494d631e2b91f47d3b2d8b136b6 -->
### **feat: follow Windows app theme at startup and refresh diagnostics on language switch**

- `~ CW-WinOptimizer-2.4.ps1` (+11 / -3)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e691a1875b3fb494d631e2b91f47d3b2d8b136b6)

<!-- commit:af9d3297110db4894f81ce8fe5882e0ef7bc8503 -->
### **feat: combine monitor identity and current mode in one diagnostic row**

- `~ CW-WinOptimizer-2.4.ps1` (+36 / -12)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/af9d3297110db4894f81ce8fe5882e0ef7bc8503)

<!-- commit:8e072a17418e7ea32d27b9055ead8df27b2825af -->
### **fix: restore diagnostic regex syntax without replacement expansion**

- `~ CW-WinOptimizer-2.4.ps1` (+1 / -1048)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8e072a17418e7ea32d27b9055ead8df27b2825af)

<!-- commit:f15d03a1caed587699d502c6ef4374b3f6c443bf -->
### **feat: provisional ReBAR partial evidence status and diagnostic colors**

- `~ CW-WinOptimizer-2.4.ps1` (+1052 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f15d03a1caed587699d502c6ef4374b3f6c443bf)

<!-- commit:e710294768c12696ac129a6dad3538050971c5de -->
### **feat: current display modes and Spanish diagnostic labels**

- `~ CW-WinOptimizer-2.4.ps1` (+34 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e710294768c12696ac129a6dad3538050971c5de)

<!-- commit:376b56408be2db6d0534eaf0bd457c2b301f4cfc -->
### **docs: record advanced diagnostics development**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/376b56408be2db6d0534eaf0bd457c2b301f4cfc)

<!-- commit:564124cb7ab75c364dffe48eb6fe3377f2c4e51f -->
### **feat: diagnostic rows with status colors and TPM BIOS fallback**

- `~ CW-WinOptimizer-2.4.ps1` (+32 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/564124cb7ab75c364dffe48eb6fe3377f2c4e51f)

<!-- commit:a5b825414c18e80e75d112b6c97122de07dbb84b -->
### **feat: sidebar icons and read-only system diagnostics**

- `~ CW-WinOptimizer-2.4.ps1` (+53 / -17)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a5b825414c18e80e75d112b6c97122de07dbb84b)

<!-- commit:03f71416e2e83c627902807998e506fc21a3acfa -->
### **docs: monitor and BIOS detection changes**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/03f71416e2e83c627902807998e506fc21a3acfa)

<!-- commit:96d01b52b39e4e0835b36a0ecdf2a0aad3020188 -->
### **docs: record system info clipboard feature**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/96d01b52b39e4e0835b36a0ecdf2a0aad3020188)

<!-- commit:e9c795c2719d156ae45e89541c074a9eb288c79e -->
### **docs: record temperature sensor correction**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e9c795c2719d156ae45e89541c074a9eb288c79e)

<!-- commit:d426a59a2cdf5179d5856eefe9ee0cade934a484 -->
### **docs: record compact Windows card**

- `~ CHANGELOG.md` (+4 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/d426a59a2cdf5179d5856eefe9ee0cade934a484)

<!-- commit:4b2b537d74ef81dd76a128d92282df7f2a6ed190 -->
### **docs: record Windows activation status feature**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4b2b537d74ef81dd76a128d92282df7f2a6ed190)

<!-- commit:63105845c3e2694fd611479adb80a078fe07aaac -->
### **docs: changelog v9.11**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/63105845c3e2694fd611479adb80a078fe07aaac)

<!-- commit:bcdc4531604a0ddaf779bc8e34bfd0e806d89c35 -->
### **docs: changelog v9.10**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/bcdc4531604a0ddaf779bc8e34bfd0e806d89c35)

<!-- commit:ff997da139492060ad3f74cc497188627782cb92 -->
### **docs: changelog v9.9**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ff997da139492060ad3f74cc497188627782cb92)

<!-- commit:f76a4037fe8f125df21ad9e49211fc453824b13e -->
### **docs: changelog v9.8**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f76a4037fe8f125df21ad9e49211fc453824b13e)

<!-- commit:b41cf12d0683dfa6ba5ebe00c73c21abd85f077b -->
### **docs: changelog v9.7**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b41cf12d0683dfa6ba5ebe00c73c21abd85f077b)

<!-- commit:ab510416d85e8ec6efc41208722870f622f625fd -->
### **ci: embed original CW icon into Windows executable**

- `~ .github/workflows/build-exe.yml` (+6 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ab510416d85e8ec6efc41208722870f622f625fd)

<!-- commit:df1ba45ac9f1d001940e76f5fef97cf8f454a3d5 -->
### **docs: register v9.6.3 update dialog**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/df1ba45ac9f1d001940e76f5fef97cf8f454a3d5)

<!-- commit:dffb2896b9838666ee2a3873ab2e745b1621d709 -->
### **docs: register v9.6.2 duplicate fragment repair**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/dffb2896b9838666ee2a3873ab2e745b1621d709)

<!-- commit:6872362b57b66e3a5dbe30c114c70ec84ea1864b -->
### **ci: report exact parser error line and column**

- `~ .github/workflows/build-exe.yml` (+6 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6872362b57b66e3a5dbe30c114c70ec84ea1864b)

<!-- commit:901cba51ef5e8a4a01e4faa875e64cd2fa290a83 -->
### **docs: register v9.6.1 syntax repair**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/901cba51ef5e8a4a01e4faa875e64cd2fa290a83)

<!-- commit:18d8215dafe1a8a2667261fcb5186260a44225ef -->
### **ci: build Windows executable for review**

- `+ .github/workflows/build-exe.yml` (+35 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/18d8215dafe1a8a2667261fcb5186260a44225ef)

<!-- commit:fc830e2fa4b55b2b725f4706642b69da4916aa55 -->
### **docs: register v9.6 update checker**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fc830e2fa4b55b2b725f4706642b69da4916aa55)

<!-- commit:ccc01c5258871aed64ea215ed8c2d927345108cc -->
### **docs: register v9.5 theme restoration**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ccc01c5258871aed64ea215ed8c2d927345108cc)

<!-- commit:058b8c60abb51b2757142ab71ba3a2abf75f1190 -->
### **docs: register v9.4 visual fixes**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/058b8c60abb51b2757142ab71ba3a2abf75f1190)

<!-- commit:6fc17bcdab28064f63c29e9aff8a6176df0f2a8e -->
### **docs: register v9.3 audio recovery fix**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6fc17bcdab28064f63c29e9aff8a6176df0f2a8e)

<!-- commit:7d4466c74cac3cb3ba57e9eafc4309163167e3c1 -->
### **docs: register v9.2 track selector fix**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7d4466c74cac3cb3ba57e9eafc4309163167e3c1)

<!-- commit:3c85beae1f03ed7e15d0eebe700c6db0cac715b2 -->
### **docs: record v9.1 player styling**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3c85beae1f03ed7e15d0eebe700c6db0cac715b2)

<!-- commit:a82f763484c448300aa28c5cc7ab62cd1cf93eab -->
### **docs: record v9.0 music selector**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a82f763484c448300aa28c5cc7ab62cd1cf93eab)

<!-- commit:7c0ea1214eb4ac06b4c3cfbc659d0f6febff9ff6 -->
### **docs: record v8.9 original soundtrack**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7c0ea1214eb4ac06b4c3cfbc659d0f6febff9ff6)

<!-- commit:3df2663cb23461684df285c60a8d915387a3bdcc -->
### **docs: record v8.8 Arcane local audio**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3df2663cb23461684df285c60a8d915387a3bdcc)

<!-- commit:77fb1bd002bef1555febdf212a29f502c2c7284c -->
### **docs: record v8.7 automatic local music setup**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/77fb1bd002bef1555febdf212a29f502c2c7284c)

<!-- commit:20f1b1af2825c9302486d59561affb7b68f0fee7 -->
### **docs: record v8.6 local default audio**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/20f1b1af2825c9302486d59561affb7b68f0fee7)

<!-- commit:fd0e508b860be749a8ccbf5631592a136b00d1fb -->
### **fix: v8.6 resolve local media path and auto-load default local track**

- `~ CW-WinOptimizer-2.4.ps1` (+9 / -2)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fd0e508b860be749a8ccbf5631592a136b00d1fb)

<!-- commit:ed1d798ff5a46a93e9cbadbb124fade678265fb2 -->
### **docs: record v8.5 audio diagnostics**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ed1d798ff5a46a93e9cbadbb124fade678265fb2)

<!-- commit:2bd152ca59fd500fc698ebceed99a6273ec9845e -->
### **docs: record v8.4 M4A support**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/2bd152ca59fd500fc698ebceed99a6273ec9845e)

<!-- commit:f07a43697f88ee01ee02bea7a976f3eb5f0386a8 -->
### **docs: record v8.3 header layout**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f07a43697f88ee01ee02bea7a976f3eb5f0386a8)

<!-- commit:5550a860c8385aeadec70cd732ad610c04d35d62 -->
### **docs: record v8.2 music panel**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5550a860c8385aeadec70cd732ad610c04d35d62)

<!-- commit:f8459e94881705740c79a01b77e9b393d5c2b5a9 -->
### **docs: record v8.1 local music player**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f8459e94881705740c79a01b77e9b393d5c2b5a9)

<!-- commit:4a7744be4d7c4ce7aa872cb0d2d95253f3b114de -->
### **docs: record v8.0 status tooltip**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4a7744be4d7c4ce7aa872cb0d2d95253f3b114de)

<!-- commit:a454e52828a3987c0d7aa1c7c581cac58dc330f3 -->
### **docs: record v7.9 status label**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a454e52828a3987c0d7aa1c7c581cac58dc330f3)

<!-- commit:e2d0e0e38f0d34338eae00540e3fe18949ed2f57 -->
### **docs: record v7.8 diagnostics**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e2d0e0e38f0d34338eae00540e3fe18949ed2f57)

<!-- commit:ffabb4909b67fbf8710f797411ace796aee4a582 -->
### **docs: record v7.7 removal of test button**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ffabb4909b67fbf8710f797411ace796aee4a582)

<!-- commit:981b04de23dd2c6799da02dd1261fd893ee576b1 -->
### **docs: record v7.6 bilingual activity status**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/981b04de23dd2c6799da02dd1261fd893ee576b1)

<!-- commit:3fb601eaa82ec8790da213e29d3cf975ddb538f0 -->
### **docs: record v7.5 LED test**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3fb601eaa82ec8790da213e29d3cf975ddb538f0)

<!-- commit:e0a4742e22223c9617e0d5c86ce5b36fceabdc91 -->
### **docs: record v7.4 circular logo**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e0a4742e22223c9617e0d5c86ce5b36fceabdc91)

<!-- commit:ed0bd00e60a43bcd7a90684099a9f9cff9face04 -->
### **docs: record v7.3 expanded error detection**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ed0bd00e60a43bcd7a90684099a9f9cff9face04)

<!-- commit:78b1b527b0ada5bf7deca7c104feb3f4b4f5625c -->
### **docs: record v7.2 error indicator**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/78b1b527b0ada5bf7deca7c104feb3f4b4f5625c)

<!-- commit:2b759af70ba45eed31e4bc4faa106a8de8ef51e1 -->
### **docs: record v7.1 header layout**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/2b759af70ba45eed31e4bc4faa106a8de8ef51e1)

<!-- commit:6f23f9805dd04e2aab2c9ab2c3fbaf0b24b5496b -->
### **docs: record v7.0 LED animation**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/6f23f9805dd04e2aab2c9ab2c3fbaf0b24b5496b)

<!-- commit:b6fd75d5188c81b2ec2dde3eeda2abeee7f00e05 -->
### **docs: record v6.9 running label**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b6fd75d5188c81b2ec2dde3eeda2abeee7f00e05)

<!-- commit:e32568d6bc84d92e9097d46cd0c2b5ef6b3a265e -->
### **docs: record v6.8 branding update**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e32568d6bc84d92e9097d46cd0c2b5ef6b3a265e)

<!-- commit:344597d0e10727b290115a675748a565dde07df1 -->
### **docs: record v6.7 activity LED**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/344597d0e10727b290115a675748a565dde07df1)

<!-- commit:648793c4aa13aa848756f86a2f4e9014c9b0947f -->
### **docs: record v6.6 history cleanup**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/648793c4aa13aa848756f86a2f4e9014c9b0947f)

<!-- commit:e2793442d7c729bb364b3f450f40809d2e5f4fbd -->
### **docs: record v6.5 WinRAR fix**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e2793442d7c729bb364b3f450f40809d2e5f4fbd)

<!-- commit:a8a4e4b52349d6455a6104124fa7adbde602d655 -->
### **docs: record v6.4 GitHub digest reference**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a8a4e4b52349d6455a6104124fa7adbde602d655)

<!-- commit:57671eda04adbdba306eb9b0cedacc9d792f35cc -->
### **docs: record v6.3 hash comparison**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/57671eda04adbdba306eb9b0cedacc9d792f35cc)

<!-- commit:5891ce7f918f48f9218cd5ed4a4843107bc9b93c -->
### **docs: record v6.2 signature diagnostics**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5891ce7f918f48f9218cd5ed4a4843107bc9b93c)

<!-- commit:3bdd1017651979aa223cd9d107de3b4f645d2e47 -->
### **docs: record v6.1 confirmation UI**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3bdd1017651979aa223cd9d107de3b4f645d2e47)

<!-- commit:f7d36cfb8105351e905ccd4be5c388b73701da67 -->
### **docs: record v6.0 local installer**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f7d36cfb8105351e905ccd4be5c388b73701da67)

<!-- commit:f9b140aa5ae41431e51d44c7f5dc88e686f42a8a -->
### **docs: record v5.9 reinstall**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f9b140aa5ae41431e51d44c7f5dc88e686f42a8a)

<!-- commit:a794fe3455a58ef1f11c7bf33741108383707d74 -->
### **docs: record v5.8 recovery options**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a794fe3455a58ef1f11c7bf33741108383707d74)

<!-- commit:deff1f5b211f979dae3a5c8deee9d207e8a32d5e -->
### **docs: record v5.7 JSON fix**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/deff1f5b211f979dae3a5c8deee9d207e8a32d5e)

<!-- commit:ec100f5789ad58de949c4473b46d8a2e2b87b81d -->
### **docs: record v5.6 inventory detection**

- `~ CHANGELOG.md` (+8 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ec100f5789ad58de949c4473b46d8a2e2b87b81d)

<!-- commit:98d72a53c4ef3c56013de21aba81b14f8149c1c6 -->
### **docs: record v5.5 history diagnostics**

- `~ CHANGELOG.md` (+8 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/98d72a53c4ef3c56013de21aba81b14f8149c1c6)

<!-- commit:848417d4e2260756b50296c0747ae143fe151de1 -->
### **docs: record v5.4 history fix**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/848417d4e2260756b50296c0747ae143fe151de1)

<!-- commit:56358f1c4771c7287aa2cfe205029c21117de757 -->
### **docs: record v5.3 history cards**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/56358f1c4771c7287aa2cfe205029c21117de757)

<!-- commit:0de78dd9c3875d11db0da40fee2ca656710c89c4 -->
### **docs: record v5.2 uninstall history**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0de78dd9c3875d11db0da40fee2ca656710c89c4)

<!-- commit:3dbf0b1af6296dfff4b0d8702021cfb53e4a0f05 -->
### **docs: record v5.1 bilingual legend**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3dbf0b1af6296dfff4b0d8702021cfb53e4a0f05)

<!-- commit:a2fb7eb92b8f325e142d5818da7b3a749bd734ca -->
### **docs: record v5.0 compact legend**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a2fb7eb92b8f325e142d5818da7b3a749bd734ca)

<!-- commit:7b15d39e0b7032b5e5bface22dc54a400e27d675 -->
### **docs: record v4.9 size legend**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7b15d39e0b7032b5e5bface22dc54a400e27d675)

<!-- commit:abf7881a5322e97051905d487e47462fe53c78e3 -->
### **docs: record v4.8 program details**

- `~ CHANGELOG.md` (+8 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/abf7881a5322e97051905d487e47462fe53c78e3)

<!-- commit:4ea08e730707f6f464ce284baa5b9254bdf14c20 -->
### **docs: record v4.7 size indicators**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/4ea08e730707f6f464ce284baa5b9254bdf14c20)

<!-- commit:afa44e97a99f1384068b20e52393693d1b9514fb -->
### **docs: record v4.6 folder review**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/afa44e97a99f1384068b20e52393693d1b9514fb)

<!-- commit:74e2eb8423a60c694f6d3663918e144e19d7649e -->
### **docs: record v4.5 folder diagnostics**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/74e2eb8423a60c694f6d3663918e144e19d7649e)

<!-- commit:129036431f3ab4432b75719f07dda420a11d50a7 -->
### **docs: record v4.4 folder cleanup**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/129036431f3ab4432b75719f07dda420a11d50a7)

<!-- commit:ae27c90a7f58a6b4b6933ac8470a765a0a0f5afb -->
### **docs: record v4.3 residual review**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ae27c90a7f58a6b4b6933ac8470a765a0a0f5afb)

<!-- commit:8dc9eeb7ff49d77130a8e6ced7b03dd5c98222dc -->
### **docs: record v4.2 parser fix**

- `~ CHANGELOG.md` (+5 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8dc9eeb7ff49d77130a8e6ced7b03dd5c98222dc)

<!-- commit:8f00702b42030951151a0edad24dcc4e94922baf -->
### **docs: record v4.1 direct uninstall**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8f00702b42030951151a0edad24dcc4e94922baf)

## v4.1 – Desinstalación directa

- Desinstalación individual y múltiple mediante comandos EXE/MSI compatibles registrados en Windows.
- Confirmación previa, punto de restauración y exclusión básica de componentes protegidos.
- Registro de códigos de salida y actualización del inventario.
- Pendiente: pruebas en Windows, análisis de residuos y acceso a ubicación.
- [Commit](https://github.com/chrisforj/CW-WinOptimizer/commit/dedf1e3c24273a72219c4a98137b69958dc9c226)


<!-- commit:b52d49fac270714014f52b53b7b4af12c5999636 -->
### **docs: record v4.0 installed programs inventory**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/b52d49fac270714014f52b53b7b4af12c5999636)

## v4.0 – Programas instalados

- Inventario de programas registrados en Windows (32/64 bits y usuario actual).
- Buscador, tabla ordenable, versión, fabricante, tamaño estimado y fecha cuando disponibles.
- Acceso a la interfaz oficial de Windows para desinstalar; sin ejecución directa de desinstaladores.
- Pendiente de validación visual en Windows.
- [Commit](https://github.com/chrisforj/CW-WinOptimizer/commit/ba9f99cec558696681f0103b076e026e2c2e8d6c)


<!-- commit:1e0603c7591aa08221f1215c1d373cea575f8925 -->
### **docs: record v3.9 Debloat UI fixes**

- `~ CHANGELOG.md` (+10 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1e0603c7591aa08221f1215c1d373cea575f8925)

## v3.9 – Debloat UI y selección

- Tarjetas redondeadas y columnas compactas de altura independiente.
- Barra de selección exclusiva de Debloat, detección de instaladas del usuario actual.
- Marcar/desmarcar todo limitado a la pestaña activa.
- Contraste de pestaña activa y confirmación de desinstalación.
- Pendiente de prueba WPF en Windows; reinstalación aún no implementada.
- [Commit](https://github.com/chrisforj/CW-WinOptimizer/commit/6975fc4b29b64ea40350a6a731ec1f0b69efd8e8)


<!-- commit:069372c146dc35b26ce7d31a01168f4afc28e116 -->
### **docs: record v3.8 initial Debloat implementation**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/069372c146dc35b26ce7d31a01168f4afc28e116)

## v3.8 – Advanced Debloat (primera etapa)

- Catálogo AppX ampliado y seis categorías en dos columnas.
- Encabezados bilingües y casillas individuales.
- Desinstalación masiva limitada a aplicaciones seleccionadas.
- Pendiente: botones específicos, reinstalación, detección de instaladas y validación visual en Windows.
- [Commit de implementación](https://github.com/chrisforj/CW-WinOptimizer/commit/adf56453218157cbba36c36c84edd6b12e6773fa)


<!-- commit:fffb5e321a7e8f0b0bb47acd5da0cded39c8cbab -->
### **fix: make elevated cache-bypass command robust**

- `~ CW-WinOptimizer-2.4.ps1` (+3 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/fffb5e321a7e8f0b0bb47acd5da0cded39c8cbab)

<!-- commit:7ee57b8ac0f54cc914208c5b59eb7d8e048702ca -->
### **docs: record v3.7 elevation cache fix**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/7ee57b8ac0f54cc914208c5b59eb7d8e048702ca)

## v3.7 – Corregir actualización al elevar permisos

- Se corrigió la autoelevación para volver a descargar el script con un parámetro `nocache` único y una solicitud sin caché.
- Se elimina el riesgo de que la ventana elevada vuelva a iniciar una copia anterior del optimizador.
- Se corrigió el mensaje de inicio para mostrar `$script:Version` correctamente.
- Se mantiene el archivo UTF-8 sin BOM.



<!-- commit:29d460e041a901b03bba491b114d42a900bc06ae -->
### **docs: record v3.6 BOM removal**

- `~ CHANGELOG.md` (+8 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/29d460e041a901b03bba491b114d42a900bc06ae)

## v3.6 – Eliminar carácter BOM al inicio del script

- Se guardó el archivo PowerShell en UTF-8 sin BOM para evitar que PowerShell interprete el carácter invisible antes del primer comentario como un comando.
- Se incrementó la versión interna del optimizador a 3.6.
- Se actualizaron los mensajes de versión correspondientes.



<!-- commit:11f79e00198e93b8532a001ee0460ce6a3e280f0 -->
### **docs: record CWTECH banner correction v3.5**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/11f79e00198e93b8532a001ee0460ce6a3e280f0)

## v3.5 – Corregir banner de consola CWTECH

- Se eliminó el bloque ASCII duplicado que se había insertado junto a la función del banner.
- Se conserva un único banner con seis letras en el orden correcto: C W T E C H.
- Se mantiene la W con diseño diferenciado para que no se confunda con una V.
- Se actualizó la versión interna del optimizador a 3.5.



<!-- commit:f83edf2b4c1ad48719d1c02cdcf98116e4f082dc -->
### **docs: record v3.4 CWTECH banner W correction**

- `~ CHANGELOG.md` (+8 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/f83edf2b4c1ad48719d1c02cdcf98116e4f082dc)

## v3.4 – Corregir la letra W del banner CWTECH

- Se rediseñó el banner con letras de bloque individuales para evitar que la W se confunda con una V.
- Se conserva el orden correcto: C W T E C H.
- Se mantienen el color celeste, la versión y la fecha/hora local.



<!-- commit:8701ec52a9c93cee7e8e1be86359116a03dc5b1b -->
### **docs: record v3.3 CWTECH ASCII banner**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8701ec52a9c93cee7e8e1be86359116a03dc5b1b)

## v3.3 – Banner ASCII CWTECH con letras grandes

- Se reemplazó el texto separado por un diseño ASCII de seis letras grandes.
- El banner ahora representa claramente C, W, T, E, C y H.
- Se conserva el color celeste y la información de versión y fecha/hora.

<!-- commit:212e61c366f924ea3d52ea8efeacc80a3e1be039 -->
### **docs: record v3.2 CWTech banner spacing**

- `~ CHANGELOG.md` (+6 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/212e61c366f924ea3d52ea8efeacc80a3e1be039)

## v3.2 – Aumentar separación del banner CWTech

- Se aumentó notablemente el espacio entre cada letra de «C W T E C H».
- Se eliminó el bloque ASCII duplicado que podía interferir con el inicio del script.
- Se mantiene el color celeste y la información de versión y fecha/hora.

<!-- commit:19ece03b94b9966b6c677bbca05569a966263c61 -->
### **docs: record v3.1 CWTech banner readability fix**

- `~ CHANGELOG.md` (+7 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/19ece03b94b9966b6c677bbca05569a966263c61)

## v3.1 – Mejorar legibilidad del banner CWTech

- Se reemplazó el dibujo poco legible por el texto «C  W   T  E  C  H» en celeste.
- Se separaron claramente las letras para que CWTech se identifique al iniciar.
- Se mantiene la versión y la fecha/hora debajo del nombre.



<!-- commit:32de3d1423fe74d6c0d854c25ff9b53347d07d5e -->
### **docs: add v3.0 CWTech banner to changelog**

- `~ CHANGELOG.md` (+9 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/32de3d1423fe74d6c0d854c25ff9b53347d07d5e)

## v3.0 – Banner CWTech en consola

- Se agregó un banner ASCII con el nombre CWTech al iniciar el optimizador.
- Se muestra en la consola de PowerShell antes de abrir la interfaz gráfica.
- Incluye la versión actual y la fecha/hora local de Windows.
- Los colores del banner son fijos y no cambian al alternar entre tema claro y oscuro.



<!-- commit:1cc7d8df32eeab9c6aed9356dcfea98d814dd99f -->
### **docs: document v2.9 JSON settings import and export**

- `~ CHANGELOG.md` (+11 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/1cc7d8df32eeab9c6aed9356dcfea98d814dd99f)

## v2.9 – Exportar e importar configuración JSON

- Se agregó la sección «Configuración» dentro de la aplicación.
- Se pueden exportar las preferencias a un archivo `.json`.
- Se pueden importar las preferencias desde un archivo JSON válido.
- Se guardan y recuperan el idioma, el tema claro/oscuro y las casillas seleccionadas.
- La importación valida el formato, la aplicación y la versión del esquema.
- Por seguridad, importar no ejecuta ni aplica automáticamente los ajustes de Windows; el usuario debe revisar y pulsar «Aplicar selección».



<!-- commit:0b201964777e93c314750dc224bcb57796383218 -->
### **feat: add JSON settings export and import (v2.9)**

- `~ CW-WinOptimizer-2.4.ps1` (+81 / -3)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0b201964777e93c314750dc224bcb57796383218)

<!-- commit:595feddafcef0931f28bf25ed92ce9f4183416c8 -->
### **docs: add v2.8 live clock and date to changelog**

- `~ CHANGELOG.md` (+11 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/595feddafcef0931f28bf25ed92ce9f4183416c8)

## v2.8 – Reloj y fecha en tiempo real

- Se agregó un reloj digital en la parte superior de la aplicación.
- La hora se muestra en formato de 24 horas y se actualiza automáticamente cada segundo.
- Se agregó la fecha completa junto al reloj.
- La fecha respeta el idioma activo: español de Argentina o inglés del Reino Unido.
- El reloj toma la hora local configurada en Windows.
- El reloj se mantiene integrado con los temas claro y oscuro.



<!-- commit:232f44976685b22fb81a3949acb991e119b3b0b0 -->
### **docs: document v2.7 language selector changes**

- `~ CHANGELOG.md` (+11 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/232f44976685b22fb81a3949acb991e119b3b0b0)

## v2.7 – Selector de idioma y banderas

- Se dejó una sola bandera visible en el botón de idioma.
- Se muestra la bandera de España cuando la interfaz está en español.
- Se muestra la bandera del Reino Unido cuando la interfaz está en inglés.
- Se eliminaron los controles duplicados de cambio rápido de idioma.
- Se mantienen los colores originales de las banderas al alternar entre tema claro y oscuro.
- Se conserva el cambio de idioma de toda la interfaz entre español e inglés.



<!-- commit:8c91417d03bd518705b18ec78d67d323b7576ba1 -->
### **Fix single language flag and preserve original flag colors**

- `~ CW-WinOptimizer-2.4.ps1` (+4 / -14)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/8c91417d03bd518705b18ec78d67d323b7576ba1)

<!-- commit:0e3d536c464e4cf1cef57aa5d844810940629757 -->
### **Fix language flag colors in light theme**

- `~ CW-WinOptimizer-2.4.ps1` (+8 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/0e3d536c464e4cf1cef57aa5d844810940629757)

<!-- commit:3f10815745e41769e3003eb962840ba76ef63592 -->
### **Keep language flag colors unchanged across themes**

- `~ CW-WinOptimizer-2.4.ps1` (+12 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/3f10815745e41769e3003eb962840ba76ef63592)

<!-- commit:5304f1900b4d3040fa6d677f1df87f3b00ac2be5 -->
### **Add mini English flag shortcut**

- `~ CW-WinOptimizer-2.4.ps1` (+17 / -6)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/5304f1900b4d3040fa6d677f1df87f3b00ac2be5)

<!-- commit:bf1ae39872584e286e48fa21917416c1a9fb190e -->
### **Expand README with PC optimizer overview and app features**

- `~ README.md` (+64 / -13)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/bf1ae39872584e286e48fa21917416c1a9fb190e)

<!-- commit:ab88c3221bfba6e0c47a1b156e1fb85c48250229 -->
### **Add README highlighting Spanish and English language support**

- `+ README.md` (+30 / -0)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/ab88c3221bfba6e0c47a1b156e1fb85c48250229)

<!-- commit:382c1a54885720fc220121b0bafe761c1a4e7972 -->
### **Add bilingual hint explaining language flag switch**

- `~ CW-WinOptimizer-2.4.ps1` (+2 / -1)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/382c1a54885720fc220121b0bafe761c1a4e7972)

<!-- commit:46a579c1ae0ed70369a1a7c93c1628abe133a50c -->
### **Replace emoji language flags with embedded WPF flag icons**

- `~ CW-WinOptimizer-2.4.ps1` (+68 / -13)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/46a579c1ae0ed70369a1a7c93c1628abe133a50c)

<!-- commit:a22abee5777d2e9a185a30590822a642093f4c9e -->
### **Fix language flag toggle state and rendering**

- `~ CW-WinOptimizer-2.4.ps1` (+19 / -9)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/a22abee5777d2e9a185a30590822a642093f4c9e)

<!-- commit:077209e74fb57ace465de222098ed7ff923ea0ec -->
### **ci: registrar archivos y detalles de cada commit**

- `~ .github/workflows/changelog.yml` (+29 / -23)

- **Fecha:** 2026-12-12
- **Archivos modificados:** 1
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/077209e74fb57ace465de222098ed7ff923ea0ec)

<!-- commit:e34b1bae47b8e1bd8d0ae5137b8d174ed41503c6 -->
### **ci: mejorar generación automática del historial**

- Actualización registrada.

- **Fecha:** 2026-12-12
- [Ver cambios completos](https://github.com/chrisforj/CW-WinOptimizer/commit/e34b1bae47b8e1bd8d0ae5137b8d174ed41503c6)


## v9.13.4 — Bandera argentina
- Icono vectorial argentino para español, conservando el icono inglés y los colores originales.
- Commit: `9a18ab914ad060c9cca334f3c39391302ce46e44`.

## v9.13.4 — Idioma del plan de energía
- Traducción explícita de la casilla PowerHighPerf sin cambiar su selección.
- Commit: `5ad2722231e9b99df5baf0ac474d8df3925b3570`.

## v9.13.4 — Audio nativo y silencio
- Reproducción WAV sin Windows Media Player; silencio mediante pausa y reanudación de la pista.
- Commit: `a3c125fe63ded64172930a804fafcabb9855df45`.

## v9.13.4 — Autenticación (prototipo)
- Login y registro con Supabase, consulta de licencia y diagnóstico de errores.
- Corrección de la URL del proyecto: `2e3731d534b073595a4a18276a3b609cf87fd37f`.
- Pendiente de pruebas en Windows e integración con el optimizador.

## v9.13.4 — Login integrado
- Apertura del optimizador tras validar licencia activa FREE o PRO; plan en título de ventana.
- Sin restricciones premium todavía; pendiente prueba Windows.
- Commit: `b5d743630771e324449b4180780c35ba615172e7`.

- Insignia de licencia verificada en cabecera principal: PRO dorada y FREE gris. Commit `20227e5056e8a4d341ae165bbc0ee143829238a2`. Pendiente prueba visual en Windows.

- Pantalla de bienvenida Black & Gold tras autenticación, licencia dinámica y barra animada de transición. Commit `b2080bfdfb1f4df73c75b5a4ed90955a3faa8c26`. Pendiente prueba Windows.

- Recordar cuenta, inicio automático con refresh token cifrado DPAPI CurrentUser, validación de licencia al iniciar y botón Mi cuenta con cierre de sesión. Pendiente pruebas Windows. Commit `0fc1c320704fbfd2d58a859db23c94d67bc8ea85`.

- Rediseño horizontal del login Black & Gold con bordes redondeados, casillas doradas y botones personalizados; conserva autenticación y autologin. Commit `1cd18529ab5e09f162b166bb129c94d02a3ce0d3`. Pendiente prueba visual Windows.

- LED dorado individual animado al pasar el cursor por los botones del login. Commit `c1971a63cc2ba01e0fad9f8c2c044d68ec532697`. Pendiente prueba visual Windows.

- Indicador HTTPS del login con escudo, tres estados y consulta asíncrona de salud de Supabase cada 30 segundos tras respuesta. Commit `eb70fa9756028280b1cd5e73489163063b4f317a`. Pendiente prueba Windows.

- Logo original en login con retroiluminación dorada pulsante, sin alterar colores. Commit `7e7128cd361d9059d8f8777ada009bcfda252ee0`. Pendiente prueba visual Windows.

- Login: transparencia del fondo oscuro conectado a los bordes del logo, conservando el archivo original y el pulso dorado. Commit `2fa7b77917f6b9ab45dc57c114eb43aeb6fbf022`. Pendiente prueba visual.

- Retroiluminación del login ampliada a 180 × 140 y pulso de intensidad 60–100 %. Commit `b939c35b29ccb3f93c6831f01cd3be942b0acf94`. Pendiente prueba Windows.

- Login: efectos digitales generados en memoria para hover, clic, éxito y error, con interruptor de sonido y amplitud del 20 %. Commit `269b341dd89fb1da0fbad977d3c0b5e03d701e59`. Pendiente prueba de audio Windows.

- Login: corregida superficie interactiva de los CheckBox con fondo transparente y área de clic ampliada. Commit `908f54410a560343081ef8cf20313036803afb68`. Pendiente prueba Windows.

- Login: LED perimetral dorado pulsante en lugar del halo difuso. Commit `4399bcddd43c44a52871cf7d3274459b00883ec9`. Pendiente ajuste visual en Windows.

- Login: reflejo metálico animado sobre píxeles dorados del logo original, sin LED exterior. Ciclo de 2,8 segundos. Commit `92716bcd7358b45674bdb11e81a961d3bee43841`. Pendiente prueba visual Windows.
